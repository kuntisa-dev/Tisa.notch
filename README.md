<h1 align="center">Super Notch</h1>

<p align="center">Turns the MacBook notch into a small Dynamic Island: music controls, calendar, file shelf, clipboard history, a Photo Booth and a Khmer postage-stamp booth.</p>

Super Notch is made by kuntisa-dev, with a Liquid Glass look.

<p align="center"><img src="docs/screenshots/desktop.jpg" alt="Super Notch open on a MacBook, showing music, AI usage, fans and app shortcuts under the notch" width="900"></p>

[Sao Kuntisa’s portfolio](https://www.saokuntisa.com/)

## Screenshots

| Home | Edit Home |
| --- | --- |
| <img src="docs/screenshots/home.jpg" alt="Home tab with music, AI usage, CPU temperature, app shortcuts and quick buttons"> | <img src="docs/screenshots/edit-home.jpg" alt="Edit Home: drag to move, tap to change, drag the corner to resize tiles"> |
| **Add a tile** | **Fans** |
| <img src="docs/screenshots/add-tile.jpg" alt="Choosing a new Home tile with a live preview and size options"> | <img src="docs/screenshots/fans.jpg" alt="Fans tab with CPU and GPU temperature, fan speeds and Full Blast or Automatic mode"> |
| **AI Usage** | **Settings** |
| <img src="docs/screenshots/ai-usage.jpg" alt="AI Usage tab with Claude, Codex and Antigravity limits and reset times"> | <img src="docs/screenshots/settings.jpg" alt="Settings overview with Home, tabs, fan control and CPU status"> |
| **Themes** | |
| <img src="docs/screenshots/themes.jpg" alt="Theme picker with picture and glass themes"> | |

## Install on Mac

Use **macOS 15 Sequoia or later**. For the Apple silicon DMG, drag **Super Notch**
to **Applications** and open it there. The app starts in **Free** without a code.

Free includes music playback, battery information, HUDs, today's Khmer date and holidays,
a three-item shelf, three accent colors and two decorations. Choose **Khmer New Year**
or **Christmas** in **Settings → Themes**. Each Pro decoration has a 15-second preview.

For the full calendar, live lyrics, custom layouts, extra decorations, unlimited shelf
and all other locked tools, open **Settings → Super Notch Pro**. Contact the owner
via [Telegram](https://t.me/kuntisa12) or
[Facebook](https://www.facebook.com/share/1CeSTmVSgA/?mibextid=wwXIfr).
Paste your code and click **Unlock Pro**. You don’t need to send your Mac ID.
New licenses need an internet connection to activate. Choose **1 week**, **1 month** or **Lifetime**. Access starts when you redeem the code. Monthly and lifetime plans check online every seven days.

**2.7.8 private preview** — The online service is unpublished. New online codes
cannot be issued or redeemed yet. Existing offline licenses still work.
The owner can test code generation and redemption with the [private dashboard](docs/ACTIVATION.md#private-dashboard) and the separate local Mac preview. [Optional device status](docs/ACTIVATION.md#devices-and-optional-status-sharing) can be enabled in Super Notch Pro settings after activation.

### Building from source

The following steps are for authorized developers. See the [owner guide](docs/ACTIVATION.md)
for issuing codes and protecting the signing key.

> GitHub’s **Code → Download ZIP** button downloads the source code. Follow the steps below to build the app.

### Step 1: Get Xcode (one time)

1. Install **Xcode** (free) from the Mac App Store, then open it once and let it finish
   installing its extra parts.
2. In Xcode, go to **Xcode → Settings → Accounts**, click **+**, and sign in with your
   Apple ID. A free Apple ID is fine.
3. Still there, select your Apple ID → **Manage Certificates…** → **+** →
   **Apple Development**. Close the window.

### Step 2: Download and build the app

Open **Terminal** (press ⌘ + Space, type `Terminal`, press Enter), then paste these
lines one at a time and press Enter after each:

```bash
cd ~/Downloads
git clone https://github.com/kuntisa-dev/Tisa.notch.git
cd Tisa.notch
./Scripts/build-release.sh
```

The last command takes a few minutes. When it prints **Built …**, it's done.
If macOS asks to use your keychain, type your Mac password and click **Always Allow**.

### Step 3: Put it in Applications and open it

1. Quit any other notch app or older copy of Super Notch if one is running.
2. Paste this into Terminal to copy the app into Applications and open it:

   ```bash
   cp -R "build/Build/Products/Release/Super Notch.app" /Applications/
   open "/Applications/Super Notch.app"
   ```

3. Finish the welcome screen. The app now lives at the top of your screen and in the
   menu bar (sparkle icon). It doesn't need a Dock icon.

To start it automatically, open **sparkle icon → Settings → General** and turn on
**Launch at login**.

## Using it

Some steps below require Pro. Locked tabs and Settings pages show previews until you activate Pro.

- **Open the notch:** move the pointer onto the notch, or press **⌘ + Shift + I**.
- **Switch tabs:** click the icons along the top-left of the open notch.
  Hover over an icon to see its name.
- **Choose and reorder tabs:** **right-click** the tab bar → **Edit Tabs…**. Drag to
  reorder, **−** to remove, **+** to add. The tab bar fits itself to your notch, so it
  shows a few fewer tabs on a Mac with a wider notch.
- **Edit Home:** on the Home tab, click the pencil button at the top right.
- **Music:** play something in Apple Music, Spotify or another player. The controls
  appear in the notch.
- **Shelf:** drag files onto the notch to keep them handy.
- **Calendar:** pick a day to add notes or routines.
- **Health Monitor:** choose **sparkle icon → Health Monitor** to see CPU load, RAM use and pressure, and GPU utilization. The charts update every two seconds while the tab is open. You can pin it with **Edit Tabs…**.
- **Settings:** **sparkle icon → Settings**. Use **Home & Tabs** for tabs and tiles,
  and **Themes** for the look.
- **Quit:** **sparkle icon → Quit**.

Keyboard shortcuts (change them in **Settings → Shortcuts**):

| Action | Shortcut |
| --- | --- |
| Open or close the notch | ⌘ + Shift + I |
| Clipboard history | Control + Option + V |
| Mute or unmute the microphone | Control + Option + M |
| Photo Booth | Control + Option + P |
| Khmer stamp booth | Control + Option + K |

## Fan control (optional)

The **Fans** tab shows temperatures and fan speeds right away. To *change* fan speeds,
do this once:

1. Click the **sparkle icon in the menu bar → Super Notch Fan Studio**.
2. Go to **Settings → Fan Control** and click **Copy install command**.
3. Paste it into Terminal and press Enter. Type your Mac password when asked.
   Nothing appears while you type; that's normal.
4. Go back to Fan Studio and click **Reconnect**. The dot turns **green** when it works.

Fan speeds always stay within the range your Mac allows. When the app quits, your fans
go back to normal macOS control. To remove fan control later, click
**Copy removal command** on the same screen and run it in Terminal.

**Dot stays orange?** Fan control only works with the app built by
`build-release.sh` (Step 2) and opened from **Applications**. Copies started from
Xcode's ▶ Run button can't control fans.

## Permissions

macOS asks for each permission the first time you use the feature that needs it.
Click **Allow**:

| Permission | Used for |
| --- | --- |
| Camera | Mirror and Photo Booth |
| Calendars / Reminders | Your events and reminders |
| Notifications | Alerts and routine reminders |
| Automation | Controlling your music app |
| Screen & System Audio Recording | The music visualizer (restart the app after allowing) |

You can change these later in **System Settings → Privacy & Security**.

## Updating

Open Terminal and run:

```bash
cd ~/Downloads/Tisa.notch
git pull
./Scripts/build-release.sh
```

Quit the app, then repeat **Step 3**. Your settings stay. Fan control keeps working
without reinstalling. (Use this repository for updates; the app doesn't update itself yet.)

> **Cloned before 13 November 2026?** The repository history was cleaned up, so
> `git pull` will fail. Delete your old **Tisa.notch** folder and start again from Step 2.

## Troubleshooting

- **Nothing appears:** quit other notch apps, open Super Notch again, press
  **⌘ + Shift + I**, and check **Settings → General → Preferred display**.
- **A tab is missing:** turn the feature on in Settings, then add its tab with
  **right-click the tab bar → Edit Tabs…**.
- **`build-release.sh` says "No valid Apple Development certificate":** redo Step 1,
  part 3.
- **`xcodebuild` or `git` not found:** open Xcode once and let it finish installing,
  then run `sudo xcode-select -s /Applications/Xcode.app` in Terminal.
- **macOS blocks the app:** go to **System Settings → Privacy & Security** and click
  **Open Anyway**.

## Uninstall

1. If you set up fan control, run **Copy removal command** from Fan Studio first.
2. Quit the app (**sparkle icon → Quit**).
3. Drag **Super Notch** from **Applications** to the Trash.

### For developers

To run from Xcode instead, open **TisaDynamicIsland.xcodeproj**. Under
**Signing & Capabilities**, pick your own **Team** for **TisaDynamicIsland**,
**TisaDynamicIslandXPCHelper** and **TisaFanHelper**. Then choose the
**TisaDynamicIsland** scheme with **My Mac** and press **⌘R**. Debug builds can't
control fans.

## Features

Core features:

- Music controls with album art and a visualizer (Apple Music, Spotify, YouTube Music and more)
- Calendar and reminders
- File shelf with AirDrop
- Volume, brightness and keyboard-backlight HUD that replaces the macOS one
- Battery status and a camera mirror

More (details in [CUSTOM_FEATURES.md](CUSTOM_FEATURES.md)):

- Microphone mute shortcut (⌃⌥M)
- Clipboard history tab (⌃⌥V)
- Download progress for Safari, Chrome-based browsers and Firefox
- Photo Booth tab with 19 live effects (⌃⌥P)
- Khmer stamp booth that turns 3 or 4 photos into a Khmer Heritage postage stamp (⌃⌥K)
- Liquid Glass design for the open notch
- Visualizer that follows the music

## Requirements

- macOS 15 Sequoia or later to run the Mac app
- Xcode 26 or later and a macOS version supported by that Xcode release to build
- See [Install and use on Mac](#install-and-use-on-mac) above for the complete steps.

## License and credits

Copyright © 2026 kuntisa-dev. All rights reserved. See [LICENSE](LICENSE).

## GitHub automation

Builds run with Xcode 26. Code scanning and updater hosting are optional: configure the corresponding GitHub service, then set the repository Actions variable `ENABLE_CODEQL` or `ENABLE_PAGES` to `true` to enable its workflow. Code scanning and Pages availability depend on the repository plan and visibility.
