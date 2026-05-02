#!/bin/bash
set -e

SCRIPT_DIR="$(cd "$(dirname "$0")" && pwd)"
BIN_DIR="$HOME/.local/bin"

echo "Installing waybar-power-profile-cycle..."

mkdir -p "$BIN_DIR"

cp "$SCRIPT_DIR/bin/power-profile-cycle"   "$BIN_DIR/"
cp "$SCRIPT_DIR/bin/power-profile-waybar"  "$BIN_DIR/"
cp "$SCRIPT_DIR/bin/power-profile-set-tdp" "$BIN_DIR/"
cp "$SCRIPT_DIR/bin/waybar-cpu-stats"      "$BIN_DIR/"

chmod +x "$BIN_DIR/power-profile-cycle"
chmod +x "$BIN_DIR/power-profile-waybar"
chmod +x "$BIN_DIR/power-profile-set-tdp"
chmod +x "$BIN_DIR/waybar-cpu-stats"

echo "Scripts installed to $BIN_DIR"
echo ""
echo "Next steps:"
echo "  1. Set up passwordless sudo for ryzenadj:"
echo "     sudo cp sudoers/ryzenadj-nopasswd /etc/sudoers.d/ryzenadj-nopasswd"
echo "     sudo sed -i \"s/YOUR_USERNAME/$USER/\" /etc/sudoers.d/ryzenadj-nopasswd"
echo "     sudo chmod 440 /etc/sudoers.d/ryzenadj-nopasswd"
echo ""
echo "  2. Edit $BIN_DIR/waybar-cpu-stats — verify HWMON_APU and BAT_PATH"
echo "     Find your amdgpu hwmon: grep -l amdgpu /sys/class/hwmon/hwmon*/name"
echo ""
echo "  3. Edit $BIN_DIR/power-profile-set-tdp — adjust TDP values for your CPU"
echo ""
echo "  4. Merge waybar/config.jsonc into ~/.config/waybar/config.jsonc"
echo "  5. Merge waybar/style.css into ~/.config/waybar/style.css"
echo "  6. Restart waybar: omarchy-restart-waybar (or killall waybar && waybar &)"
echo ""
echo "Done!"
