#!/bin/bash
set -euo pipefail

ROOT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
cd "$ROOT_DIR"

echo "==> Making scripts executable..."
chmod +x ./install-scripts/* ./scripts/* 2>/dev/null || true

echo "==> Installing yay (if missing)..."
./install-scripts/enable-yay.sh

echo "==> Installing packages..."
./install-scripts/install-packages.sh

echo "==> Installing SDDM Astronaut theme..."
./install-scripts/set-sddm-theme.sh

echo "==> Installing Fluent KDE theme..."
./install-scripts/install-fluent-kde.sh

echo "==> Copying/symlinking configs into ~/.config..."
./install-scripts/copy-configs.sh

echo "==> Updating locale..."
./install-scripts/update-locale.sh

echo "==> Enabling services / finishing up..."
./install-scripts/completion.sh

echo "✅ All scripts executed!"
