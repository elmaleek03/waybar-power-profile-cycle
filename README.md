# waybar-power-profile-cycle

Power profile cycling for AMD laptops on Hyprland/Wayland with Waybar integration.

Click the Waybar icon to cycle through **Power Saver → Balanced → Performance**. Each profile sets both the kernel power profile (via `power-profiles-daemon`) and hardware TDP limits (via `ryzenadj`).

Includes a companion **CPU stats module** that shows live APU wattage in the bar with a rich tooltip (battery draw, CPU wattage, RAM usage, CPU clock).

## Tested On

| Component | Version |
|-----------|---------|
| OS | CachyOS (Arch-based) with [Omarchy](https://omarchy.org/) |
| Kernel | 7.0.2-1-cachyos |
| Compositor | Hyprland 0.54.3 / 0.55.1 |
| Bar | Waybar 0.15.0 |
| CPU | AMD Ryzen 7 8840HS w/ Radeon 780M |
| Packages | `power-profiles-daemon` 0.30, `ryzenadj` 0.17.0 |

> **Hyprland v0.5.5+ support**: The installer auto-detects Hyprland version and handles both `.conf` and `.lua` config formats.

## What It Looks Like

**Power Profile icon** (color-coded):
- 󰌪 Green — Power Saver (12W STAPM / 15W fast)
- 󰛲 Yellow — Balanced (17W STAPM / 20W fast)
- 󱐋 Red — Performance (28W STAPM / 35W fast)

**CPU Stats module**: `󰍛 16.1W`

**CPU Stats tooltip on hover**:
```
Battery: 11.3W ↓ (Discharging)
CPU/APU: 16.1W
RAM: 17853/31373MB (57%)
CPU Avg: 1856 MHz
```

## Files

```
bin/
  power-profile-cycle      # Cycles profiles on click, sets TDP, notifies
  power-profile-waybar     # Waybar JSON output (icon + class + tooltip)
  power-profile-set-tdp    # Sets AMD TDP via ryzenadj
  power-profile-monitor    # Monitors AC adapter changes, signals waybar
  waybar-cpu-stats         # Waybar JSON: APU wattage + tooltip stats
systemd/
  power-profile-monitor.service    # User service for AC monitoring
  power-profile-sleep-hook.service # Re-applies TDP after sleep
udev/
  99-power-profile.rules           # Instant AC detection via udev
waybar/
  config.jsonc             # Module definitions to merge
  style.css                # CSS rules to merge
sudoers/
  ryzenadj-nopasswd        # Sudoers rule for passwordless ryzenadj
install.sh                 # Copies scripts to ~/.local/bin
```

## Dependencies

```bash
sudo pacman -S power-profiles-daemon ryzenadj
sudo systemctl enable --now power-profiles-daemon
```

Verify they work:

```bash
powerprofilesctl get
# Should print: balanced (or power-saver/performance)

sudo ryzenadj --info
# Should print current TDP values
```

## Install

### 1. Run the installer

```bash
git clone https://github.com/YOUR_USER/waybar-power-profile-cycle.git
cd waybar-power-profile-cycle
chmod +x install.sh
./install.sh
```

The installer will:
- Detect your Hyprland version (v0.5.5+ uses `.lua` config, older uses `.conf`)
- Copy scripts to `~/.local/bin`
- Merge waybar module config into `~/.config/waybar/config.jsonc`
- Merge waybar styles into `~/.config/waybar/style.css`

### 2. Set up passwordless sudo for ryzenadj

`power-profile-set-tdp` calls `sudo ryzenadj`. To avoid password prompts:

```bash
sudo cp sudoers/ryzenadj-nopasswd /etc/sudoers.d/ryzenadj-nopasswd
sudo sed -i "s/YOUR_USERNAME/$USER/" /etc/sudoers.d/ryzenadj-nopasswd
sudo chmod 440 /etc/sudoers.d/ryzenadj-nopasswd
```

Verify: `sudo ryzenadj --info` should run without asking for a password.

### 3. Configure for your hardware

**CPU Stats** — edit `~/.local/bin/waybar-cpu-stats`:

```bash
# Find your amdgpu hwmon number:
grep -l "amdgpu" /sys/class/hwmon/hwmon*/name
# e.g. /sys/class/hwmon/hwmon4/name → set HWMON_APU="/sys/class/hwmon/hwmon4"

# Find your battery path:
ls /sys/class/power_supply/
# e.g. BAT1 → set BAT_PATH="/sys/class/power_supply/BAT1"
```

**TDP values** — edit `~/.local/bin/power-profile-set-tdp`:

The default values are tuned for AMD Ryzen 7 8840HS. Adjust for your CPU:

| Profile | STAPM | Fast | Slow | Temp |
|---------|-------|------|------|------|
| Power Saver | 12W | 15W | 12W | 75°C |
| Balanced | 17W | 20W | 17W | 90°C |
| Performance | 28W | 35W | 28W | 100°C |

### 4. Add the Waybar modules (optional — installer handles this)

Edit `~/.config/waybar/config.jsonc`:

Add to your `modules-right` array:

```jsonc
"modules-right": [
  ...
  "custom/cpu-stats",
  "custom/power-profile",
  "battery",
  ...
]
```

Add the module definitions:

```jsonc
"custom/cpu-stats": {
  "exec": "waybar-cpu-stats",
  "return-type": "json",
  "interval": 3,
  "on-click": "omarchy-launch-or-focus-tui btop",
  "on-click-right": "alacritty"
},
"custom/power-profile": {
  "exec": "power-profile-waybar",
  "return-type": "json",
  "interval": 5,
  "signal": 11,
  "on-click": "power-profile-cycle",
  "tooltip": true
}
```

> **Note**: The `on-click` for `cpu-stats` uses `omarchy-launch-or-focus-tui btop` (Omarchy-specific). For non-Omarchy setups, change to `alacritty -e btop` or your preferred terminal.

### 5. Add the CSS (optional — installer handles this)

Append to `~/.config/waybar/style.css`:

```css
#custom-cpu-stats,
#custom-power-profile {
  min-width: 12px;
  margin: 0 7.5px;
}

#custom-power-profile.power-saver {
  color: #a6e3a1;
}

#custom-power-profile.balanced {
  color: #f9e2af;
}

#custom-power-profile.performance {
  color: #f38ba8;
}
```

### 6. Restart Waybar

```bash
# Omarchy:
omarchy-restart-waybar

# Generic:
killall waybar && waybar &
```

## Usage

| Action | How |
|--------|-----|
| Cycle profile | Click the power icon in Waybar |
| Check current profile | `powerprofilesctl get` |
| Set specific profile | `powerprofilesctl set performance` |
| Open btop | Click the wattage number in Waybar |
| Check TDP values | `sudo ryzenadj --info` |

## How It Works

1. `power-profile-cycle` reads the current profile from state file, advances to the next one, sets both the kernel profile and hardware TDP, sends a notification, and signals Waybar (RTMIN+11)
2. `power-profile-waybar` outputs JSON with a color-coded icon so Waybar can style each profile differently
3. `power-profile-set-tdp` calls `ryzenadj` to set STAPM/fast/slow limits and temperature target — this controls the actual hardware power budget
4. `power-profile-monitor` watches AC adapter state and signals waybar instantly when charger connects/disconnects
5. `power-profile-sleep-hook.service` re-applies the saved TDP profile after waking from sleep
6. `99-power-profile.rules` provides instant udev-based AC detection (faster than polling)

### AC Adapter & Sleep Handling

The installer sets up:
- **User service** (`power-profile-monitor.service`) — polls AC state every second, signals waybar on change
- **udev rule** — instant kernel-level AC detection, signals waybar immediately
- **Sleep hook** — re-applies your saved TDP profile 2 seconds after resume

## Adapting for Intel

Replace `ryzenadj` with Intel-specific tools (e.g., `intel-undervolt` or writing to MSR directly). The `power-profiles-daemon` part works on both AMD and Intel. The `waybar-cpu-stats` script would need adjustment — Intel exposes CPU power through RAPL (`/sys/class/powercap/intel-rapl:0/`) instead of amdgpu hwmon.

## License

MIT
