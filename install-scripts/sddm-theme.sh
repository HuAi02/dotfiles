#!/bin/bash
set -euo pipefail

# Installs Keyitdev's SDDM Astronaut theme (interactive selector by default).
# See: https://github.com/Keyitdev/sddm-astronaut-theme
sh -c "$(curl -fsSL https://raw.githubusercontent.com/keyitdev/sddm-astronaut-theme/master/setup.sh)"
