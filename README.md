<h1 align="center">PawHerd 🐾</h1>

<p align="center"><strong>Turn the Mac apps and AI coding agents you use every day into pixel pets that play and grow with you.</strong></p>

<p align="center">
  <strong>English</strong> · <a href="docs/README.zh-CN.md">简体中文</a> · <a href="docs/README.ja.md">日本語</a> · <a href="CHANGE.md">Changelog</a> · <a href="https://github.com/shinnnn65/pawherd/releases"><strong>Download</strong></a>
</p>

<p align="center">macOS 13+ · Native Swift / AppKit · MIT · 1.2.9</p>

![PawHerd desktop preview with two pixel companions beside their cabin](docs/assets/preview.png)

PawHerd is a native macOS pixel-art desktop pet app. Everyday apps and the coding agents on your machine become tiny companions with distinct personalities. You start with one starter pet, and as you use your favorite tools or kick off new coding sessions, more companions appear organically for you to meet and adopt into your herd.

## Highlights

- **Expressive Companions on Your Windows**: Pets walk, climb, hang from window edges, jump across gaps, stack on top of each other, and can be dragged across displays. With 12 subtle expressions and live gaze tracking, they squint happily when petted, look startled or pouty when picked up, and follow your cursor and fellow companions.
- **Desktop Toybox: Laser Pointer & Window Hide-and-Seek**:
  - **Laser Pointer**: Summon a pixel laser dot from the menu bar or cabin—pets sprint, scale window edges, flank, brake sharply, and squash with spinning stars if they bump into walls or each other.
  - **Window Hide-and-Seek**: A 20-second full-desktop search challenge. Pets hide behind open windows, Stage Manager strips, or pixel grass and cedar cover, peeking out subtly. Dragging or minimizing a window catches them off guard and sends them scurrying for a second spot, complete with 3 streak difficulty tiers and achievements.
- **2.5D Pixel Cabin & Desktop Weather**: Visit Pet Space for a 2.5D pixel cabin with synchronized **Forest Cabin** and **Winter Holiday** themes, dynamic day-night lighting, and clear, rain, wind, or snow skies. Enable desktop weather to let companions splash in puddles, chase blowing leaves, or start snowball fights right on your screen.
- **Slow-Paced Encounters & Leveling**: Earn active days from foreground app use or new coding agent sessions. Pets grow steadily over time without ever losing levels, and supported agents display local session and token stats in the Pet Dex. Manage who roams or rests at home anytime from the cabin, menu bar paw, or right-click menu.
- **Trilingual UI (`English` / `简体中文` / `日本語`)**: Automatically follows your macOS language preference, or switch anytime in **Settings → Language**.

## Supported Apps

- **Selected Everyday Apps**: Covers a curated roster of popular Mac tools and daily utilities (such as Chrome, Obsidian, Figma, Notes, WeChat, and more)—with additional companions kept as surprises to discover naturally as you use your Mac.
- **Coding Agents**: Supports mainstream AI coding assistants including Claude, Codex, Cursor, and more. Supported agents report local session and token counts, while others grow via active sessions or foreground usage.

## Native Performance & Local Privacy

- **Built Native & Power-Conscious**: Written in Swift / AppKit and Metal with adaptive 4–60Hz frame pacing that throttles down or skips rendering when idle or occluded.
- **Strict Read-Only & Zero Telemetry**: Foreground usage and your pet roster never leave your Mac. Supported agent directories are read strictly in read-only mode (never modifying third-party files or creating SQLite `-wal` / `-shm` sidecars), extracting only metadata such as session counts, timestamps, and numeric token totals—never code, chat logs, paths, or secrets.
- **Offline by Default**: Zero analytics or background tracking. PawHerd only contacts GitHub Releases when you manually check for updates or explicitly enable update checks.

## Download & Install

Prebuilt releases require **Apple silicon** and **macOS 13 Ventura or later**.

1. Download the latest stable `.dmg` from [GitHub Releases](https://github.com/shinnnn65/pawherd/releases).
2. Open the disk image and drag `PawHerd.app` into **Applications**.
3. Launch PawHerd. Left-click the menu bar paw for the pet panel (Pet Dex, Toybox, and roaming controls; closes automatically when you click outside), or right-click it for Pet Space, update checks, and Settings.

GitHub builds use ad-hoc signing and lack Apple notarization. If macOS cannot verify the developer, confirm the download came from the GitHub Releases page above, then follow Apple's instructions to choose **Open Anyway** in **System Settings → Privacy & Security** ([Apple Support](https://support.apple.com/en-us/102445)).

All pets, interactions, and artwork ship directly from this repository. In **Settings → Updates**, you can check manually or enable launch / daily update checks (both off by default).

## Build from Source

Requires Xcode Command Line Tools with Swift 5.9 or later.

```bash
git clone https://github.com/shinnnn65/pawherd.git
cd pawherd
swift test
./scripts/build.sh
open dist/PawHerd.app
```

Run `./scripts/package-release.sh` to build the `.dmg` installer and the `.zip` archive for in-app updates. See the [project documentation](docs/README.md) for architecture notes, interaction specs, growth rules, and the release process.

## Inspiration & Credits

- Ambient sounds use [CC0 field recordings](Sources/PawHerd/Resources/Sounds/Ambient/CREDITS.md) and original synthesized effects.
- [obsidian-prism](https://github.com/RMvdesi/obsidian-prism) inspired the pixel companions and cozy scenes. PawHerd's code, shaders, and sprites are independently implemented.
- [claude-web](https://github.com/claudenoshujin/claude-web) inspired mascot stacking.
- [Tauri Updater](https://v2.tauri.app/plugin/updater/) and [Sparkle](https://sparkle-project.org/documentation/publishing/) inspired the static update manifest used when the GitHub API is unavailable.
- The custom pet workflow in Codex inspired Motion Lab's offline animation previews and frame checks.
- [agentpet](https://github.com/ntd4996/agentpet) inspired tying pet growth to local coding activity.
- [OpenPets](https://github.com/OpenPetsHQ/openpets) and [Clyde](https://github.com/QingJ01/Clyde) informed the local-first approach and pet reactions to app activity.
- Shimeji desktop pets inspired window and screen-edge climbing. The Pokémon series inspired encounters, collecting, and growth.

## License & Contributions

PawHerd is released under the [MIT License](LICENSE), and releases are built directly from this repository. App names and brand marks belong to their respective owners.

Feedback, ideas, and pull requests are welcome via [Issues](https://github.com/shinnnn65/pawherd/issues). Please read [AGENTS.md](AGENTS.md) and run `swift test` before submitting.
