#!/bin/bash
set -euo pipefail

# Installs Fluent KDE theme into a temp dir to avoid cluttering the repo.
tmpdir="$(mktemp -d)"
cleanup() { rm -rf "$tmpdir"; }
trap cleanup EXIT

git clone --depth=1 https://github.com/vinceliuice/Fluent-kde.git "$tmpdir/Fluent-kde"
cd "$tmpdir/Fluent-kde"
chmod +x install.sh
./install.sh
