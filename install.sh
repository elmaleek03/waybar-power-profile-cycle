#!/bin/bash
set -euo pipefail

SCRIPT_DIR="$(cd "$(dirname "$0")" && pwd)"
BIN_DIR="$HOME/.local/bin"
HYPR_CONFIG_DIR="$HOME/.config/hypr"
WAYBAR_CONFIG_DIR="$HOME/.config/waybar"

# ── Hyprland version detection ──────────────────────────────────
get_hyprland_version() {
  if command -v hyprctl &>/dev/null; then
    hyprctl version 2>/dev/null | grep -oP 'v\K[0-9]+\.[0-9]+' | head -1
  else
    echo "0"
  fi
}

version_gte() {
  # Returns 0 if $1 >= $2 (compares major.minor)
  local IFS=.
  local i ver1=($1) ver2=($2)
  # Compare major
  if (( ${ver1[0]:-0} > ${ver2[0]:-0} )); then return 0; fi
  if (( ${ver1[0]:-0} < ${ver2[0]:-0} )); then return 1; fi
  # Same major, compare minor
  if (( ${ver1[1]:-0} >= ${ver2[1]:-0} )); then return 0; fi
  return 1
}

HYPR_VERSION=$(get_hyprland_version)
HYPR_USE_LUA=false

if [ -n "$HYPR_VERSION" ] && version_gte "$HYPR_VERSION" "0.55"; then
  HYPR_USE_LUA=true
fi

echo "Installing waybar-power-profile-cycle..."
echo "Detected Hyprland v${HYPR_VERSION:-unknown} (lua config: $HYPR_USE_LUA)"
echo ""

# ── Install scripts ─────────────────────────────────────────────
mkdir -p "$BIN_DIR"

cp "$SCRIPT_DIR/bin/power-profile-cycle"   "$BIN_DIR/"
cp "$SCRIPT_DIR/bin/power-profile-waybar"  "$BIN_DIR/"
cp "$SCRIPT_DIR/bin/power-profile-set-tdp" "$BIN_DIR/"
cp "$SCRIPT_DIR/bin/waybar-cpu-stats"      "$BIN_DIR/"
cp "$SCRIPT_DIR/bin/power-profile-monitor" "$BIN_DIR/"

chmod +x "$BIN_DIR/power-profile-cycle"
chmod +x "$BIN_DIR/power-profile-waybar"
chmod +x "$BIN_DIR/power-profile-set-tdp"
chmod +x "$BIN_DIR/waybar-cpu-stats"
chmod +x "$BIN_DIR/power-profile-monitor"

echo "Scripts installed to $BIN_DIR"

# ── Install waybar config ───────────────────────────────────────
mkdir -p "$WAYBAR_CONFIG_DIR"

# Merge waybar modules into config.jsonc (idempotent)
WAYBAR_CONFIG="$WAYBAR_CONFIG_DIR/config.jsonc"
if [ -f "$WAYBAR_CONFIG" ]; then
  # Check for module definition (not just reference in modules-right)
  if grep -q '"custom/power-profile":' "$WAYBAR_CONFIG" 2>/dev/null; then
    echo "Waybar power-profile module already present in config.jsonc"
  else
    echo "Appending power-profile modules to $WAYBAR_CONFIG"
    # Strip comments from template and merge with jq
    TEMPLATE=$(cat "$SCRIPT_DIR/waybar/config.jsonc" | grep -v '^\s*//' | grep -v '^\s*$')
    jq -s '.[0] * .[1]' "$WAYBAR_CONFIG" <(echo "$TEMPLATE") > "$WAYBAR_CONFIG.tmp" && mv "$WAYBAR_CONFIG.tmp" "$WAYBAR_CONFIG"
  fi
else
  cp "$SCRIPT_DIR/waybar/config.jsonc" "$WAYBAR_CONFIG"
  echo "Created $WAYBAR_CONFIG"
fi

# Merge waybar style.css (idempotent)
WAYBAR_STYLE="$WAYBAR_CONFIG_DIR/style.css"
if [ -f "$WAYBAR_STYLE" ]; then
  # Check for actual style rules (not just the selector in existing rules)
  if grep -q '#custom-power-profile.power-saver' "$WAYBAR_STYLE" 2>/dev/null; then
    echo "Waybar power-profile style already present in style.css"
  else
    echo "Appending power-profile styles to $WAYBAR_STYLE"
    echo "" >> "$WAYBAR_STYLE"
    cat "$SCRIPT_DIR/waybar/style.css" >> "$WAYBAR_STYLE"
  fi
else
  cp "$SCRIPT_DIR/waybar/style.css" "$WAYBAR_STYLE"
  echo "Created $WAYBAR_STYLE"
fi

# ── Handle Hyprland config format ───────────────────────────────
if [ "$HYPR_USE_LUA" = true ]; then
  # Hyprland v0.5.5+ uses .lua config
  AUTOSTART_LUA="$HYPR_CONFIG_DIR/autostart.lua"
  
  # Create autostart.lua if missing
  if [ ! -f "$AUTOSTART_LUA" ]; then
    cat > "$AUTOSTART_LUA" << 'LUAEOF'
-- Extra autostart processes.
-- o.launch_on_start("my-service")
LUAEOF
    echo "Created $AUTOSTART_LUA"
  fi
  
  # Note: waybar is managed by Omarchy's autostart by default.
  # No need to add duplicate waybar launch here.
  echo "Hyprland lua config detected — waybar managed by Omarchy autostart."
else
  # Hyprland < 0.5.5 uses .conf format
  echo "Hyprland conf config detected."
fi

# ── Install systemd services ─────────────────────────────────────
SYSTEMD_DIR="$HOME/.config/systemd/user"
mkdir -p "$SYSTEMD_DIR"

cp "$SCRIPT_DIR/systemd/power-profile-monitor.service" "$SYSTEMD_DIR/"
cp "$SCRIPT_DIR/systemd/power-profile-sleep-hook.service" "$SYSTEMD_DIR/"

systemctl --user daemon-reload 2>/dev/null || true
systemctl --user enable power-profile-monitor.service 2>/dev/null || true
systemctl --user start power-profile-monitor.service 2>/dev/null || true

# Enable sleep hook for lid close/suspend
sudo systemctl enable power-profile-sleep-hook.service 2>/dev/null || true

echo "Systemd services installed and started"

# ── Install udev rule for instant AC detection ──────────────────
UDEV_RULE="$SCRIPT_DIR/udev/99-power-profile.rules"
if [ -f "$UDEV_RULE" ]; then
    sudo cp "$UDEV_RULE" /etc/udev/rules.d/99-power-profile.rules 2>/dev/null || true
    sudo udevadm control --reload-rules 2>/dev/null || true
    echo "Udev rule installed for instant AC adapter detection"
fi

# ── Done ────────────────────────────────────────────────────────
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
echo "  4. Restart waybar: omarchy-restart-waybar (or killall waybar && waybar &)"
echo ""
echo "Done!"
