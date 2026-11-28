#!/usr/bin/env bash
#
# gaming.sh - Steam + Heroic as Flatpaks with tight sandboxes.
#
#   ./gaming.sh --install|-i     Install both, move data to the games drive, restrict
#   ./gaming.sh --heroic-online  Let Heroic use the network until you confirm the lock
#   ./gaming.sh --heroic-offline Lock Heroic offline now (safety net)
#   ./gaming.sh [--help|-h]      Show this help
#
# Layout:  $GAMING_DIR/<Client>/Games     games (Steam steamapps symlink / Heroic install path)
#          $GAMING_DIR/<Client>/Configs   the app's whole ~/.var/app/<id> (symlinked back)
# Sandbox: only $GAMING_DIR/<Client>, ~/.var/app/<id>, theming and runtime sockets.
#          Heroic has no network unless --heroic-online is running.
set -euo pipefail

SCRIPT_DIR="$(cd -- "$(dirname -- "${BASH_SOURCE[0]}")" && pwd)"
# shellcheck source=lib/common.sh
source "$SCRIPT_DIR/lib/common.sh"

GAMING_DIR="${GAMING_DIR:-/mnt/Entertainment/Gaming}"
STEAM=com.valvesoftware.Steam
HEROIC=com.heroicgameslauncher.hgl

# Grants left alone: theming/overlay config (read-only), runtime sockets, controllers.
KEEP_RE='^(xdg-config/(gtk-[34]\.0|Kvantum|MangoHud)|xdg-data/icons|~/\.icons|xdg-run/.*|/run/udev)$'

is_running() { flatpak ps --columns=application 2>/dev/null | grep -qx "$1"; }

lock_heroic() {
    flatpak override --user --unshare=network "$HEROIC"
    # A running Heroic keeps its network until it exits.
    if is_running "$HEROIC"; then
        flatpak kill "$HEROIC" || true
    fi
    ok "Heroic is offline."
}

case "${1:-}" in
    --heroic-offline)
        lock_heroic
        exit 0
        ;;
    --heroic-online)
        trap lock_heroic EXIT
        trap 'exit 130' INT TERM HUP
        flatpak override --user --share=network "$HEROIC"
        if is_running "$HEROIC"; then
            flatpak kill "$HEROIC" || true
        fi
        ok "Heroic can use the network. Start it now (download GE-Proton/umu, etc.)."
        warn "Locking closes Heroic and any game it is running."
        while true; do
            read -r -p "Lock Heroic offline again? [y/N] " answer || break
            [[ "$answer" == [yY] ]] && break
        done
        exit 0
        ;;
    --install|-i) ;;
    ""|--help|-h)
        # Help = the header comment, minus the leading "# ".
        sed -n '3,/^set -euo/{/^set -euo/d; s/^# \{0,1\}//; p}' "$0"
        exit 0
        ;;
    *) die "Unknown option: $1 (try $0 --help)" ;;
esac

# ---------------------------------------------------------------------------
# Install
# ---------------------------------------------------------------------------

require_cmd flatpak mountpoint
mountpoint -q /mnt/Entertainment || die "/mnt/Entertainment is not mounted."

info "Installing Steam and Heroic..."
flatpak_install "$STEAM" "$HEROIC"

# link_data <id> <Client> - ~/.var/app/<id> -> $GAMING_DIR/<Client>/Configs
link_data() {
    local id="$1" src="$HOME/.var/app/$1" dst="$GAMING_DIR/$2/Configs"

    mkdir -p -- "$GAMING_DIR/$2/Games"

    if [[ -L "$src" ]]; then
        [[ "$(readlink -- "$src")" == "$dst" ]] || die "$src is a symlink to somewhere else; fix it by hand."
    elif [[ -d "$src" ]]; then
        [[ -e "$dst" ]] && die "Both $src and $dst exist. Merge them by hand; nothing was changed."
        is_running "$id" && die "$id is running; close it first."
        info "Moving $src -> $dst"
        mv -- "$src" "$dst"
        # Flatpak recreates this as a symlink once the app dir is one; a leftover
        # real dir makes bwrap fail ("destination exists and is not a symlink").
        rmdir -- "$dst/.var/app/$id" 2>/dev/null || true
    fi

    mkdir -p -- "$dst" "$HOME/.var/app"
    [[ -L "$src" ]] || ln -s -- "$dst" "$src"
    ok "$src -> $dst"
}

# restrict <id> <Client> - rebuild the per-user override from scratch.
restrict() {
    local id="$1" entry path
    local -a args=(--nofilesystem=host --nofilesystem=home)

    flatpak override --user --reset "$id"

    while IFS= read -r entry; do
        [[ -n "$entry" ]] || continue
        path="${entry%%:*}"
        [[ "$path" =~ $KEEP_RE ]] && continue
        args+=("--nofilesystem=$path")
    done < <(flatpak info --show-metadata "$id" | sed -n 's/^filesystems=//p' | tr ';' '\n')

    args+=("--filesystem=$GAMING_DIR/$2")
    flatpak override --user "${args[@]}" "$id"
}

# verify <id> <Client> - fail if the effective sandbox grants anything else.
verify() {
    local id="$1" entry path
    local perms
    perms="$(flatpak info --show-permissions "$id")"

    while IFS= read -r entry; do
        [[ -n "$entry" && "$entry" != '!'* ]] || continue
        path="${entry%%:*}"
        [[ "$path" =~ $KEEP_RE || "$path" == "$GAMING_DIR/$2" ]] && continue
        die "$id still has filesystem access to: $entry"
    done < <(sed -n 's/^filesystems=//p' <<< "$perms" | tr ';' '\n')

    if [[ "$id" == "$HEROIC" ]] && grep -Eq '^shared=(.*;)?network(;|$)' <<< "$perms"; then
        die "Heroic still has network access."
    fi
    ok "$id sandbox verified."
}

# configure_heroic - point Heroic's default paths at the games drive.
configure_heroic() {
    local data="$GAMING_DIR/Heroic"
    local cfg="$data/Configs/config/heroic/config.json"

    if is_running "$HEROIC"; then
        warn "Heroic is running; close it and re-run to set its paths."
        return 0
    fi

    mkdir -p -- "$data/Prefixes" "$(dirname -- "$cfg")"
    [[ -s "$cfg" ]] || echo '{"defaultSettings":{},"version":"v0"}' > "$cfg"

    jq --arg games "$data/Games" --arg prefixes "$data/Prefixes" '
        .defaultSettings += {
            defaultInstallPath:   $games,
            defaultWinePrefixDir: $prefixes,
            defaultWinePrefix:    $prefixes,
            winePrefix:           ($prefixes + "/shared"),
            defaultSteamPath:     "",
            analyticsOptIn:       false
        }
        # Queue 1 frame instead of DXVK'"'"'s default 3: less input lag (each frame ~16 ms at 60 fps).
        | .defaultSettings.enviromentOptions =
            ([(.defaultSettings.enviromentOptions // [])[] | select(.key != "DXVK_CONFIG")]
             + [{key: "DXVK_CONFIG", value: "dxgi.maxFrameLatency = 1; d3d9.maxFrameLatency = 1"}])
        ' "$cfg" > "$cfg.tmp" && mv -- "$cfg.tmp" "$cfg"

    # Old default (~/Games/Heroic) got created inside the app dir; drop it if empty.
    rmdir -- "$data/Configs/Games/Heroic" "$data/Configs/Games" 2>/dev/null || true
    ok "Heroic: games -> $data/Games, prefixes -> $data/Prefixes"
}

# configure_steam - make Steam's default library *be* $GAMING_DIR/Steam/Games.
configure_steam() {
    local apps="$GAMING_DIR/Steam/Configs/.local/share/Steam/steamapps"

    if [[ -L "$apps" ]]; then
        ok "Steam: library -> $(readlink -- "$apps")"
    elif [[ -e "$apps" ]]; then
        warn "Steam already has a real library at $apps; left alone."
        warn "Add $GAMING_DIR/Steam/Games in Steam -> Settings -> Storage and make it the default."
    else
        mkdir -p -- "$(dirname -- "$apps")"
        ln -s -- "$GAMING_DIR/Steam/Games" "$apps"
        ok "Steam: library -> $GAMING_DIR/Steam/Games"
    fi
}

link_data "$STEAM" Steam
link_data "$HEROIC" Heroic

restrict "$STEAM" Steam
restrict "$HEROIC" Heroic
flatpak override --user --unshare=network "$HEROIC"

verify "$STEAM" Steam
verify "$HEROIC" Heroic

require_cmd jq
configure_steam
configure_heroic

cat <<EOF

Left to do: run '$0 --heroic-online' once to download GE-Proton in Heroic,
then pick it as the default Wine version.
EOF
