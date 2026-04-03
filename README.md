<p align="center">
  <img src="SpankApp/assets/AppIcon.png" alt="Spank My Mac" width="180">
</p>

<h1 align="center">Spank My Mac</h1>

<p align="center">
  <strong>Slap your MacBook. It yells back.</strong><br>
  A native macOS menu bar app that detects physical hits on your laptop and plays audio responses.
</p>

<p align="center">
  <img src="https://img.shields.io/badge/platform-macOS-black?style=flat-square" alt="Platform">
  <img src="https://img.shields.io/badge/chip-Apple_Silicon-orange?style=flat-square" alt="Apple Silicon">
  <img src="https://img.shields.io/badge/license-MIT-blue?style=flat-square" alt="License">
</p>

<p align="center">
  <a href="https://github.com/sponsors/07-Ansh"><img src="https://img.shields.io/badge/Sponsor-♥-ea4aaa?style=for-the-badge&logo=github-sponsors" alt="GitHub Sponsors"></a>
  <a href="https://buymeacoffee.com/07ansh"><img src="https://img.shields.io/badge/Buy_Me_A_Coffee-FFDD00?style=for-the-badge&logo=buy-me-a-coffee&logoColor=black" alt="Buy Me a Coffee"></a>
</p>

---

## How It Works

Your MacBook has a built-in accelerometer (Bosch BMI286 IMU). Spank My Mac reads it in real time via IOKit HID and runs vibration detection algorithms. When it detects a hit — it plays a sound.

That's it. Slap laptop, laptop responds.

## Install

### Download the App

Grab **Spank My Mac.app** from the [latest release](https://github.com/07-Ansh/spank/releases/latest).

> **macOS will block it** on first launch (unsigned app). Fix it:
> ```bash
> xattr -d com.apple.quarantine "Spank My Mac.app"
> ```

### Build from Source

```bash
git clone https://github.com/07-Ansh/spank.git
cd spank
bash SpankApp/build.sh
open "SpankApp/build/Spank My Mac.app"
```

Requires **Xcode Command Line Tools** and **Go 1.26+**.

## Requirements

| | |
|---|---|
| **macOS** | 13 Ventura or later |
| **Chip** | Apple Silicon (M2, M3, M4, or M1 Pro) |
| **Password** | Once, during first-time setup |

## The App

Spank My Mac lives in your **menu bar** — no Dock icon, no windows. Click it to open the control panel.

### First Launch

On first open, you'll see a **one-time setup** screen. Click **Install Helper**, enter your password once, and you're done. The app installs a small binary to `/usr/local/bin/spank` and a sudoers rule so it never asks for your password again.

### Controls

| Control | What it does |
|---------|-------------|
| **Mode** | Switch between Pain, Spicy, Halo, or Custom sounds |
| **Custom** | Browse to any folder of MP3s — your own sounds |
| **Sensitivity** | How hard you need to hit (lower = more sensitive) |
| **Cooldown** | Minimum time between responses |
| **Speed** | Playback speed — 0.5x deep & slow, 2.0x chipmunk |
| **Fast Mode** | 4ms polling, 350ms cooldown, higher sensitivity |
| **Volume Scaling** | Harder hits play louder |
| **Start / Stop** | One click, no password |
| **Uninstall Helper** | Removes the binary and sudoers rule cleanly |

## Sound Modes

| Mode | Behavior |
|------|----------|
| **Pain** | Random "ow!" from 11 embedded clips |
| **Spicy** | 60 levels of escalation — slap more, sounds escalate |
| **Halo** | Random Halo death sounds |
| **Custom** | Your own MP3 files from any folder |

## Custom Sounds

1. Select **Custom** mode in the app
2. Click **Browse** and pick a folder with `.mp3` files
3. Hit **Start**

The app plays random files from that folder on each slap. Great for custom voice lines, meme sounds, or anything you want.

## CLI Usage

The app bundles a CLI tool. After installing the helper, you can use it directly:

```bash
sudo spank                         # Pain mode (default)
sudo spank --spicy                 # Escalating responses
sudo spank --halo                  # Halo death sounds
sudo spank --custom ~/my-sounds    # Your own MP3 folder
sudo spank --fast                  # Faster detection
sudo spank --min-amplitude 0.1     # Adjust sensitivity
sudo spank --cooldown 600          # Adjust cooldown (ms)
sudo spank --speed 0.7             # Slower playback
sudo spank --volume-scaling        # Hit-proportional volume
```

## How Detection Works

1. Reads raw accelerometer data via IOKit HID
2. Processes samples through multiple detection algorithms (STA/LTA, CUSUM, kurtosis, peak/MAD)
3. Classifies hit severity: **Light**, **Moderate**, **Hard**, **Extreme**
4. Plays audio with 750ms cooldown (configurable)

## Running as a LaunchDaemon

To auto-start the CLI at boot:

```bash
sudo tee /Library/LaunchDaemons/com.07ansh.spank.plist > /dev/null << 'EOF'
<?xml version="1.0" encoding="UTF-8"?>
<!DOCTYPE plist PUBLIC "-//Apple//DTD PLIST 1.0//EN"
  "http://www.apple.com/DTDs/PropertyList-1.0.dtd">
<plist version="1.0">
<dict>
    <key>Label</key>
    <string>com.07ansh.spank</string>
    <key>ProgramArguments</key>
    <array>
        <string>/usr/local/bin/spank</string>
    </array>
    <key>RunAtLoad</key>
    <true/>
    <key>KeepAlive</key>
    <true/>
    <key>StandardOutPath</key>
    <string>/tmp/spank.log</string>
    <key>StandardErrorPath</key>
    <string>/tmp/spank.err</string>
</dict>
</plist>
EOF

sudo launchctl load /Library/LaunchDaemons/com.07ansh.spank.plist
```

## Uninstalling

### From the app
Click **Uninstall Helper** at the bottom of the control panel. This removes `/usr/local/bin/spank` and the sudoers rule.

### Manually
```bash
sudo rm /usr/local/bin/spank /etc/sudoers.d/spankmymac
```

## Project Structure

```
spank/
├── main.go                  # CLI — all Go code in one file
├── stdin_test.go            # Unit tests for stdio IPC
├── audio/
│   ├── pain/                # "Ow!" sounds (11 MP3s)
│   ├── spicy/               # Escalating sounds (60 MP3s)
│   └── halo/                # Halo death sounds (9 MP3s)
├── SpankApp/
│   ├── Sources/
│   │   ├── SpankApp.swift       # App entry point
│   │   ├── AppDelegate.swift    # Menu bar setup
│   │   ├── ContentView.swift    # All UI
│   │   └── SpankManager.swift   # Process & state management
│   ├── assets/
│   │   ├── AppIcon.png          # App icon
│   │   ├── Icon-16x16.png       # Menu bar icon
│   │   └── Icon-32x32.png       # Menu bar icon @2x
│   ├── Info.plist
│   └── build.sh                 # One-command build script
├── go.mod
├── go.sum
└── LICENSE
```

## License

MIT — see [LICENSE](LICENSE).

---

<p align="center">Made with ❤️ by <a href="https://github.com/07-Ansh">Ansh Sharma</a></p>
