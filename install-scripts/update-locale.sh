#!/bin/bash
set -euo pipefail

# Define source and destination for locale.gen
SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
LOCALE_SRC="$SCRIPT_DIR/../locale/locale.gen"
LOCALE_DEST="/etc/locale.gen"

# Check if the locale.gen file exists in the source
if [ ! -f "$LOCALE_SRC" ]; then
    echo "Error: $LOCALE_SRC not found!"
    exit 1
fi

echo "Copying $LOCALE_SRC to $LOCALE_DEST..."
sudo cp "$LOCALE_SRC" "$LOCALE_DEST"
echo "✅ locale.gen copied successfully!"

# Run locale-gen
echo "Running locale-gen..."
sudo locale-gen
echo "✅ locale-gen completed successfully!"

# Dual-boot compatibility: keep RTC in UTC (fixes wrong Windows time)
timedatectl set-local-rtc 0
