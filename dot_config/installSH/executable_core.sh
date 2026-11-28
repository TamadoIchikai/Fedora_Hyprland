#!/usr/bin/env bash
# Core system: Hyprland (pinned) + base tooling shared by later steps.
set -euo pipefail

SCRIPT_DIR="$(cd -- "$(dirname -- "${BASH_SOURCE[0]}")" && pwd)"
# shellcheck source=lib/common.sh
source "$SCRIPT_DIR/lib/common.sh"
# Shared version pins (HYPRLAND_EVR, VERSIONLOCK, ...). Env vars win over the
# file defaults; see versions.env for the bump workflow.
# shellcheck source=versions.env
source "$SCRIPT_DIR/versions.env"

# --- Base tooling (later steps rely on these) ---
dnf_install \
  git wget curl unzip jq \
  gcc gcc-c++ make meson cmake ninja-build \
  vim neovim fastfetch \
  flatpak
flatpak remote-add --system --if-not-exists flathub https://dl.flathub.org/repo/flathub.flatpakrepo

# --- Hyprland ecosystem ---
copr_enable lionheartp/Hyprland
# quickshell runs ~/.config/quickshell/quickshell_modules (alt-tab + Wi-Fi menu)
dnf_install hyprlock hyprshutdown hyprland-guiutils wlsunset swaybg quickshell

# Fedora 45 made kmscon the text console. kmscon keeps the GPU (DRM master)
# open, so Hyprland started from tty1 can't take it (aquamarine fails -> crash).
# Use the classic getty console instead; kmscon isn't needed for Hyprland.
if rpm -q kmscon >/dev/null 2>&1; then
  sudo systemctl disable kmsconvt@.service >/dev/null 2>&1 || true
  sudo rm -f /etc/systemd/system/autovt@.service
  sudo systemctl enable getty@tty1.service
  sudo systemctl daemon-reload
fi

# Install hyprland at the pinned EVR; fall back to latest when the COPR has
# dropped the old build (it only keeps the newest in its repodata).
if [[ -n "$HYPRLAND_EVR" ]]; then
  if ! dnf_install "hyprland-${HYPRLAND_EVR}" "hyprland-devel-${HYPRLAND_EVR}"; then
    warn "hyprland-${HYPRLAND_EVR} is no longer available in the COPR; installing the latest build instead."
    warn "Update HYPRLAND_EVR in versions.env to a current EVR (dnf list --showduplicates hyprland)."
    dnf_install hyprland hyprland-devel
  fi
else
  dnf_install hyprland hyprland-devel
fi

# Lock the pair so routine upgrades cannot break the plugin ABI.
if [[ "$VERSIONLOCK" == "1" ]]; then
  # shellcheck disable=SC2086  # intentional word splitting of the list
  sudo dnf versionlock add $HYPR_LOCK_PKGS hyprland-devel
  echo "🔒 $HYPR_LOCK_PKGS hyprland-devel locked to the installed EVR (dnf versionlock list)."
  echo "👉 To bump later: see BUMP WORKFLOW in versions.env"
fi

Hyprland --version | head -n1

# --- Swap Esc <-> CapsLock in the kernel (all keyboards) ---
# Below Hyprland so games that read physical key codes (Heroic/GE-Proton) get
# it too; hyprland.lua must not swap again (kb_options stays empty).
sudo tee /etc/udev/hwdb.d/90-swap-esc-capslock.hwdb >/dev/null <<'HWDB'
# Built-in laptop keyboard
evdev:atkbd:*
 KEYBOARD_KEY_3a=esc
 KEYBOARD_KEY_01=capslock

# USB and Bluetooth keyboards (HID usage codes)
evdev:input:b0003*
evdev:input:b0005*
 KEYBOARD_KEY_70039=esc
 KEYBOARD_KEY_70029=capslock
HWDB
sudo systemd-hwdb update
sudo udevadm trigger --subsystem-match=input --action=change
