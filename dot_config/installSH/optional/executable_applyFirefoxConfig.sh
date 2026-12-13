#!/usr/bin/env bash
set -euo pipefail

INPUT_PREFIX="/mnt/sda2"
INPUT_BROWSER="AA_Zen"
OUTPUT_BROWSER="zen"
# ---- INPUT VARIABLES ----
INPUT_PROFILE="${INPUT_PREFIX}/Customization/AA_Browsers/${INPUT_BROWSER}/profile folder"
INPUT_PROFILE_FOLDER="${INPUT_PREFIX}/Customization/AA_Browsers/${INPUT_BROWSER}/Default_Linux/uz741yoe.Default (release)"

# ---- OUTPUT TEST BOUNDARIES ----
# The script will ONLY search for the target folders inside these directories.
# Resolve the symlink: the profile lives on the SSD (/var/home/<user>/zen-config,
# set up by apps_zen.sh) and `find` below does not follow a symlinked start path.
INIT_OUTPUT_PROFILE="$(readlink -f "$HOME/.config/${OUTPUT_BROWSER}")"

# =====================================================================
# 1. VERIFY INPUT FOLDERS
# =====================================================================
echo "INPUT_PROFILE: $INPUT_PROFILE"
echo "INPUT_PROFILE_FOLDER: $INPUT_PROFILE_FOLDER"
echo ""

if [[ ! -d "$INPUT_PROFILE" ]]; then
    echo "⚠️  WARNING: INPUT_PROFILE directory does not exist!"
fi
if [[ ! -d "$INPUT_PROFILE_FOLDER" ]]; then
    echo "⚠️  WARNING: INPUT_PROFILE_FOLDER directory does not exist!"
fi

read -p "Are these input paths correct [y/N]: " confirm_inputs
if [[ ! "$confirm_inputs" =~ ^[Yy]$ ]]; then
    echo "Aborted by user."
    exit 0
fi

# =====================================================================
# 2. FULL PROFILE FOLDER COPY (NEW)
# =====================================================================
SKIP_PROFILE_FILES=false

if [[ -d "$INPUT_PROFILE_FOLDER" ]]; then
    echo ""
    read -p "INPUT_PROFILE_FOLDER detected, do you want to apply profile folder to .config/${OUTPUT_BROWSER}? [y/N]: " confirm_full_prof

    if [[ "$confirm_full_prof" =~ ^[Yy]$ ]]; then
        echo "🚀 Copying entire profile folder..."

        # Ensure the destination parent directory exists
        mkdir -p "$INIT_OUTPUT_PROFILE"

        # Copy the whole folder (including the folder name itself)
        cp -a "$INPUT_PROFILE_FOLDER" "$INIT_OUTPUT_PROFILE/"

        echo "✅ Successfully copied $(basename "$INPUT_PROFILE_FOLDER") to $INIT_OUTPUT_PROFILE/"

        # Flag to skip the next section
        SKIP_PROFILE_FILES=true
    else
        echo "⏭️  Skipping full folder copy. Falling back to individual file sync."
    fi
fi

# =====================================================================
# 3. SEARCH AND COPY INDIVIDUAL PROFILE FILES
# =====================================================================
if [[ "$SKIP_PROFILE_FILES" == false ]]; then
    echo ""
    echo "🔍 Searching for actual Profile inside $INIT_OUTPUT_PROFILE..."

    OUTPUT_PROFILE=""
    if [[ -d "$INIT_OUTPUT_PROFILE" ]]; then
        # Look ONLY in the specified test directory for the profile ending in .Default (release)
        OUTPUT_PROFILE=$(find "$INIT_OUTPUT_PROFILE" -type d -name "*.Default (release)" 2>/dev/null | head -n 1)
    fi

    if [[ -n "$OUTPUT_PROFILE" ]]; then
        echo "✅ Found OUTPUT_PROFILE: $OUTPUT_PROFILE"
        read -p "Copy profile configs to this directory? [y/N]: " confirm_prof

        if [[ "$confirm_prof" =~ ^[Yy]$ ]]; then
            files_to_copy=(
                "places.sqlite"
                "storage.sqlite"
                "search.json.mozlz4"
                "sessionstore.jsonlz4"
                "zen-sessions.jsonlz4"
                "zen-space-routing.jsonlz4"
                "containers.json"
                "extension-preferences.json"
                "extension-settings.json"
                "extensions.json"
                "sessionCheckpoints.json"
                "zen-keyboard-shortcuts.json"
                "user.js"
                "prefs.js"
            )

            folder_to_copy=("extensions")

            for f in "${files_to_copy[@]}"; do
                if [[ -f "$INPUT_PROFILE/$f" ]]; then
                    cp "$INPUT_PROFILE/$f" "$OUTPUT_PROFILE/"
                    echo "  -> Copied $f"
                else
                    echo "  -> ⚠️ Skipped $f (Not found in INPUT_PROFILE)"
                fi
            done

            for folder in "${folder_to_copy[@]}"; do
                if [[ -z "$folder" ]]; then
                    continue
                fi
                if [[ -d "$INPUT_PROFILE/$folder" ]]; then
                    cp -a "$INPUT_PROFILE/$folder" "$OUTPUT_PROFILE/"
                    echo "  -> Copied folder $folder"
                else
                    echo "  -> ⚠️ Skipped folder $folder (Not found in INPUT_PROFILE)"
                fi
            done
        else
            echo "⏭️  Skipping OUTPUT_PROFILE copy."
        fi
    else
        echo "❌ OUTPUT_PROFILE (*.Default (release)) not found in $INIT_OUTPUT_PROFILE. Skipping."
    fi
else
    echo ""
    echo "⏭️  Skipping individual profile files search (Full profile folder was already applied)."
fi

echo ""
echo "🎉 Script finished!"
