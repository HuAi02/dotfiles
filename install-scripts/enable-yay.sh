#!/bin/bash
set -euo pipefail

# Check if yay is installed
if command -v yay &> /dev/null; then
    echo "✅ yay is already installed."
    exit 0
fi

echo "📦 yay not found, installing yay..."

tmpdir="$(mktemp -d)"
cleanup() { rm -rf "$tmpdir"; }
trap cleanup EXIT

git clone https://aur.archlinux.org/yay.git "$tmpdir/yay"
cd "$tmpdir/yay"
makepkg -si --noconfirm
