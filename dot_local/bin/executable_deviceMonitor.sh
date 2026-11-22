#!/usr/bin/env bash
set -euo pipefail

# Paths to default system sounds
SOUND_ADD="${HOME}/.local/share/sounds/USB_Connect.mp3"
SOUND_REMOVE="${HOME}/.local/share/sounds/USB_Disconnect.mp3"

# The command to play the audio
PLAYER="paplay --volume=65536"

# One sound per burst (e.g. a hub bringing several devices at once)
COOLDOWN=2

last_add=0
last_remove=0

# Device name and /dev nodes per DEVPATH, remembered on connect for the disconnect message.
declare -A NAMES=() NODES=()

# --- Initialization & Checks ---
HAS_NOTIFY=0
if command -v notify-send >/dev/null 2>&1; then
    HAS_NOTIFY=1
else
    echo "Warning: 'notify-send' command not found. Desktop notifications are disabled."
fi

# --- Safe Exit Handler ---
cleanup() {
    echo ""
    echo "Shutting down USB monitor"
    exit 0
}

trap cleanup SIGINT SIGTERM

# --- Device info (from the udev event properties in P) ---
device_name() {
    local vendor="${P[ID_VENDOR]:-}" model="${P[ID_MODEL]:-}"
    # The device's own strings; the database names are sometimes wrong.
    if [[ -z "$model" || "$model" =~ ^[0-9a-f]{4}$ ]]; then
        vendor="${P[ID_VENDOR_FROM_DATABASE]:-$vendor}"
        model="${P[ID_MODEL_FROM_DATABASE]:-$model}"
    fi
    local name="${vendor} ${model}"
    name="${name//_/ }"
    name="${name#"${name%%[! ]*}"}"
    [[ -n "${name// /}" ]] || name="Unknown device (${P[PRODUCT]:-?})"
    printf '%s' "$name"
}

# "Bus 1 · Port 2.3 · USB 2.0 (480 Mb/s)"; speed only while the device exists.
device_port() {
    local node="${P[DEVPATH]##*/}" speed label=""   # e.g. 1-2.3
    local out="Bus ${node%%-*} · Port ${node#*-}"
    if speed="$(cat "/sys${P[DEVPATH]}/speed" 2>/dev/null)"; then
        case "$speed" in
            1.5|12) label="USB 1.1" ;;
            480)    label="USB 2.0" ;;
            5000)   label="USB 3.0" ;;
            10000)  label="USB 3.1" ;;
            20000)  label="USB 3.2" ;;
            *)      label="USB" ;;
        esac
        out+=" · ${label} (${speed} Mb/s)"
    fi
    printf '%s' "$out"
}

# /dev nodes the device brought (serial ports of boards, USB disks):
# "/dev/ttyACM0, /dev/sdb". Any /sys/class entry that lives under this device.
device_nodes() {
    local dev="/sys${P[DEVPATH]}/" e out=()
    for e in /sys/class/tty/ttyACM* /sys/class/tty/ttyUSB* /sys/class/block/sd*[!0-9]; do
        [[ -e "$e" && "$(readlink -f "$e")/" == "$dev"* ]] && out+=("/dev/${e##*/}")
    done
    (( ${#out[@]} )) || return 0
    local list; list="$(printf '%s, ' "${out[@]}")"
    printf '%s' "${list%, }"
}

# --- Event handler (one udev event, properties in P) ---
handle_event() {
    local action="${P[ACTION]:-}" path="${P[DEVPATH]:-}" now name
    [[ -n "$path" ]] || return 0
    now=$(date +%s)

    if [[ "$action" == "add" ]]; then
        name="$(device_name)"
        NAMES[$path]="$name"
        if (( now - last_add >= COOLDOWN )); then
            $PLAYER "$SOUND_ADD" &
            last_add=$now
        fi
        # The tty/disk nodes appear a moment after the device: look for at most
        # ~200 ms, only for interface classes that make one (02/0a CDC serial,
        # 08 storage, ff vendor e.g. FTDI/CH340). None found = notify without.
        NODES[$path]=""
        if [[ "${P[ID_USB_INTERFACES]:-}" =~ :(02|0a|08|ff) ]]; then
            local i
            for ((i = 0; i < 4; i++)); do
                sleep 0.05
                NODES[$path]="$(device_nodes)"
                [[ -z "${NODES[$path]}" ]] || break
            done
        fi
        (( HAS_NOTIFY )) && notify-send -e -u low -t 2000 -i device_usb \
            "USB Connected" "${name}"$'\n'"$(device_port)${NODES[$path]:+$'\n'${NODES[$path]}}" &
    elif [[ "$action" == "remove" ]]; then
        name="${NAMES[$path]:-$(device_name)}"
        local nodes="${NODES[$path]:-}"
        unset 'NAMES[$path]' 'NODES[$path]'
        if (( now - last_remove >= COOLDOWN )); then
            $PLAYER "$SOUND_REMOVE" &
            last_remove=$now
        fi
        (( HAS_NOTIFY )) && notify-send -e -u low -t 2000 -i mkusb \
            "USB Disconnected" "${name}"$'\n'"$(device_port)${nodes:+$'\n'$nodes}" &
    fi
    return 0
}

# Read `udevadm monitor --property` output: KEY=value lines, blank line ends an event.
read_events() {
    declare -gA P=()
    local line
    while IFS= read -r line; do
        if [[ -z "$line" ]]; then
            handle_event
            P=()
        elif [[ "$line" == *=* ]]; then
            P[${line%%=*}]="${line#*=}"
        fi
    done
}

if [[ "${BASH_SOURCE[0]}" == "$0" ]]; then
    echo "Listening for USB connect/disconnect events... (Press Ctrl+C to stop)"
    # udev events only (no raw kernel noise), whole devices only (no interfaces)
    udevadm monitor --udev --property --subsystem-match=usb/usb_device | read_events
fi
