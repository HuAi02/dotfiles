#!/bin/bash
set -euo pipefail

echo "🔧 Enabling SDDM service..."
sudo systemctl enable sddm.service

echo "ℹ️  SDDM enabled. It will start on next boot (or run: sudo systemctl start sddm.service)."
