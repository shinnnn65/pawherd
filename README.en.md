<h1 align="center">PawHerd 🐾</h1>

<p align="center"><strong>Turn the Mac apps you use into pixel pets that grow with you.</strong></p>

<p align="center">
  <a href="README.md">简体中文</a> · <strong>English</strong> · <a href="CHANGE.md">Changelog</a> · <a href="https://github.com/shinnnn65/pawherd/releases"><strong>Download</strong></a>
</p>

<p align="center">macOS 13+ · Native Swift / AppKit · MIT · 1.2.7</p>

![PawHerd desktop preview with two pixel companions beside their cabin](docs/assets/preview.png)

PawHerd is a pixel-art desktop pet app for macOS. Everyday apps such as Chrome, WeChat, Notes, and Obsidian can become companions alongside coding agents such as Claude, Codex, and Cursor. Start with one companion, meet more as you use your apps, and adopt them in the Pet Dex.

## Features

- **Meet and adopt pets.** Use apps from the built-in roster to discover pets in the Pet Dex. New local session activity can also trigger encounters for supported coding agents. A marker on the desktop cabin lets you know when a pet is waiting to be adopted or skipped.
- **Grow together.** Using a pet's app or starting a new coding session can earn an active day. Longer use adds a small XP bonus. Pets grow over time and keep their levels. The Pet Dex also shows session and token counts for agents that support them.
- **Roam the desktop.** Pets walk, climb, hang from window edges, jump across gaps, and can be dragged between displays. They also nap, greet each other, and stack. Use the cabin, the menu bar, or a pet's right-click menu to send pets out or bring them home. Up to five pets can roam at once by default, with an adjustable limit.
- **Visit the cabin.** Pet Space is a 2.5D pixel room with day and night lighting, clear skies, rain, wind, and snow. Enable desktop weather to bring the effects out of the room and choose how they interact with app windows.

The app interface is currently in Simplified Chinese.

## Supported apps

- **Selected everyday apps** include Chrome, Obsidian, WeChat, WeCom, Feishu, Notes, Photos, Calendar, Weather, Clock, Reminders, and Stocks, as well as Gemini and DeepSeek. Encounters draw from the built-in roster.
- **Coding agents** include Claude, Codex, Antigravity, Cursor, CodeBuddy, WorkBuddy, and Trae. Claude, Codex, CodeBuddy, and WorkBuddy report local sessions and token counts. Antigravity reports sessions and estimated tokens. Cursor reports sessions. Trae uses foreground app activity.

## Download and install

The prebuilt installer requires **Apple silicon** and **macOS 13 Ventura or later**.

1. Download a published `.dmg` from [GitHub Releases](https://github.com/shinnnn65/pawherd/releases).
2. Open the disk image and drag `PawHerd.app` into Applications.
3. Open PawHerd. Left-click the menu bar paw for the pet actions panel, which closes when you click outside it. Right-click it for the system menu with Pet Space, the non-clickable app version, update check, Settings, and Quit. Debug builds also include a Debug submenu. The Pet Dex and roaming actions are in the left-click panel.

GitHub builds use ad-hoc signing and lack Apple notarization. If macOS cannot verify the developer, confirm the download came from the GitHub Releases page above, then follow Apple's instructions to choose **Open Anyway** in **System Settings → Privacy & Security**. [Apple Support](https://support.apple.com/en-us/102445)

All pets, interactions, and artwork are included in this repository and ship with the app. In Settings → Updates, check manually or enable checks at launch, daily, or both. Both options are off by default. Automatic checks show release notes for new stable versions. After you confirm, PawHerd downloads the update from GitHub Releases, verifies it, and restarts.

## Local privacy

Foreground usage time and the pet roster stay on your Mac. PawHerd accesses supported agent directories in read-only mode and extracts statistics such as session counts, modification times, and numeric token counts. PawHerd has no telemetry and runs offline by default. It contacts GitHub Releases when you check for updates or enable automatic checks.

## Build from source

Install Xcode Command Line Tools with Swift 5.9 or later.

```bash
git clone https://github.com/shinnnn65/pawherd.git
cd pawherd
swift test
./scripts/build.sh
open dist/PawHerd.app
```

Run `./scripts/package-release.sh` to build the installer `.dmg` and the in-app update `.zip`. See the [project documentation](docs/README.md) for development, interaction specs, growth rules, and the release process.

## Inspiration & Credits

- [obsidian-prism](https://github.com/RMvdesi/obsidian-prism) inspired the pixel companions and cozy scenes. PawHerd's code, shaders, and sprites are independently implemented.
- [claude-web](https://github.com/claudenoshujin/claude-web) inspired mascot stacking.
- [Tauri Updater](https://v2.tauri.app/plugin/updater/) and [Sparkle](https://sparkle-project.org/documentation/publishing/) inspired the static update manifest used when the GitHub API is unavailable.
- The custom pet workflow in Codex inspired Motion Lab’s offline animation previews and frame checks.
- [agentpet](https://github.com/ntd4996/agentpet) inspired tying pet growth to local coding activity.
- [OpenPets](https://github.com/OpenPetsHQ/openpets) and [Clyde](https://github.com/QingJ01/Clyde) informed the local-first approach and pet reactions to app activity.
- Shimeji desktop pets inspired window and screen-edge climbing. The Pokémon series inspired encounters, collecting, and growth.

## License and contributions

PawHerd uses the [MIT License](LICENSE). Releases are built directly from this repository. App names and brand marks belong to their respective owners.

Feedback and ideas are welcome in [Issues](https://github.com/shinnnn65/pawherd/issues), and pull requests are welcome. Read [AGENTS.md](AGENTS.md) and run `swift test` before submitting.
