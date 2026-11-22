#!/usr/bin/env bash
# Extract RAR archives from Thunar without a terminal (Fedora's 7z/PeaZip has no RAR codec).
# Usage: thunar-unrar.sh here|pick <archive.rar>...
#   here  extract next to each archive
#   pick  ask for a destination directory with zenity

mode="$1"
shift

dest=""
if [[ $mode == pick ]]; then
  dest=$(zenity --file-selection --directory --title="Extract RAR to..." \
    --filename="$(dirname "$1")/") || exit 0  # cancelled
fi

for f in "$@"; do
  out="${dest:-$(dirname "$f")}/"
  name=$(basename "$f")
  # -p- : never prompt on stdin (there is none); -o- : never overwrite
  err=$(unrar x -o- -p- -inul "$f" "$out" 2>&1)
  rc=$?
  # 11 = bad/missing password (RAR5), 3 = CRC error, which is also how RAR4 reports a wrong password
  if [[ $rc == 11 || $rc == 3 ]]; then
    # shortcut: password goes on unrar's command line (visible in ps while it runs); fine on a single-user box
    pw=$(zenity --password --title="Password for $name") || continue
    err=$(unrar x -o- -p"$pw" -inul "$f" "$out" 2>&1)
    rc=$?
  fi
  if [[ $rc == 0 ]]; then
    notify-send -e -t 1000 -i peazip "Extracted $name" "→ $out"
  else
    zenity --error --no-markup --title="Extract failed" --text="$name (unrar exit $rc)\n\n$err" &
  fi
done
