#!/bin/bash

HYPR_DEST="$HOME/.config/hypr"
SRC_DIR="$HOME/dotfiles"

# Check if destination files exist
hypr_exists=false
hypr_lua_exists=false

[ -f "$HYPR_DEST/hyprland.conf" ] && hypr_exists=true
[ -f "$HYPR_DEST/hyprland.lua" ] && hypr_lua_exists=true

# Function to copy/symlink hypr configs
copy_configs() {
    echo "Checking for hypr config files in $HYPR_DEST..."
    mkdir -p "$HYPR_DEST"

    # Copy hyprland.conf if not exists (legacy hyprlang, kept as fallback)
    if [ -f "$HYPR_DEST/hyprland.conf" ]; then
        echo "Existing hyprland.conf found. Skipping copy."
    else
        echo "Copying hyprland.conf..."
        cp "$SRC_DIR/res/hyprland.conf" "$HYPR_DEST/hyprland.conf" && echo "✅ hyprland.conf copied!"
    fi

    # Symlink hyprland.lua (lua config takes precedence over .conf on >=0.55)
    if [ -f "$HYPR_DEST/hyprland.lua" ]; then
        echo "Existing hyprland.lua found. Skipping symlink."
    else
        echo "Creating symlink for hyprland.lua..."
        ln -s "$SRC_DIR/hypr/hyprland.lua" "$HYPR_DEST/hyprland.lua" && echo "✅ hyprland.lua symlinked!"
    fi

    # Symlink other hypr configs
    for file in hypridle.conf hyprlock.conf hyprpaper.conf hyprsunset.conf xdg-portal-hyprland; do
        if [ -f "$HYPR_DEST/$file" ]; then
            echo "Existing $file found. Skipping symlink."
        else
            echo "Creating symlink for $file..."
            ln -s "$SRC_DIR/hypr/$file" "$HYPR_DEST/$file" && echo "✅ $file symlinked!"
        fi
    done
}

# Function to create symlinks
copy_symlinks() {
    echo "Creating symlinks for other configs..."

    # Map repo dir -> config dest dir
    declare -A dirs=(
        ["alacritty"]="$HOME/.config/alacritty"
        ["dunst"]="$HOME/.config/dunst"
        ["fastfetch"]="$HOME/.config/fastfetch"
        ["gtk/gtk-3.0"]="$HOME/.config/gtk-3.0"
        ["gtk/gtk-4.0"]="$HOME/.config/gtk-4.0"
        ["kitty"]="$HOME/.config/kitty"
        ["kvantum"]="$HOME/.config/Kvantum"
        ["mpv"]="$HOME/.config/mpv"
        ["qt5ct"]="$HOME/.config/qt5ct"
        ["qt6ct"]="$HOME/.config/qt6ct"
        ["rofi"]="$HOME/.config/rofi"
        ["tofi"]="$HOME/.config/tofi"
        ["waybar"]="$HOME/.config/waybar"
        ["wlogout"]="$HOME/.config/wlogout"
    )

    for dir in "${!dirs[@]}"; do
        src="$SRC_DIR/$dir"
        dest="${dirs[$dir]}"

        if [ ! -d "$src" ]; then
            echo "Source $src not found. Skipping."
            continue
        fi

        if [ -d "$dest" ] && [ "$(ls -A "$dest" 2>/dev/null)" ]; then
            echo "Existing files found in $dest. Skipping symlink creation for $dir."
        else
            echo "Creating symlinks for $dir..."
            mkdir -p "$dest"
            cp -rsf "$src/." "$dest/" 2>/dev/null || cp -s "$src/"* "$dest/" 2>/dev/null || true
            echo "✅ Symlinks for $dir created!"
        fi
    done
}

# If neither file exists, just copy and exit
if ! $hypr_exists && ! $hypr_lua_exists; then
    echo "No existing configs found. Creating and copying new configs..."
    copy_configs
    copy_symlinks
    exit 0
fi

# If one or both files exist, prompt user
echo "Existing config(s) detected:"
$hypr_exists && echo "- hyprland.conf"
$hypr_lua_exists && echo "- hyprland.lua"

echo ""
echo "What would you like to do?"
echo "1) Update configs (overwrite existing)"
echo "2) Skip copying"
read -p "Choose [1/2]: " choice

case $choice in
    1)
        echo "Updating configs..."
        copy_configs
        copy_symlinks
        ;;
    2)
        echo "Skipped config update."
        ;;
    *)
        echo "Invalid option. Exiting."
        exit 1
        ;;
esac
