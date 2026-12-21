<h1 align="center">PawHerd 🐾</h1>

<p align="center"><strong>Turn your everyday Mac apps and AI coding assistants into pixel pets.</strong></p>

<p align="center">
  <strong>English</strong> · <a href="docs/README.zh-CN.md">简体中文</a> · <a href="docs/README.ja.md">日本語</a> · <a href="CHANGE.md">Changelog</a> · <a href="https://pawherd.xyz/">Website</a> · <a href="https://github.com/shinnnn65/pawherd/releases/latest"><strong>Download for Mac</strong></a>
</p>

<p align="center">
  <img src="https://img.shields.io/badge/macOS-13%2B-333333" alt="macOS 13+">
  <img src="https://img.shields.io/badge/Swift-AppKit-F05138" alt="Swift / AppKit">
  <a href="LICENSE"><img src="https://img.shields.io/badge/license-MIT-287A55" alt="MIT"></a>
  <a href="https://github.com/shinnnn65/pawherd/releases/latest"><img src="https://img.shields.io/github/v/release/shinnnn65/pawherd" alt="Latest release"></a>
</p>

<p align="center">
  <img src="docs/assets/pet-pinball.gif" width="820" alt="Pet Pinball on a sample desktop. A pet bounces off windows and lands on a moving trampoline."><br>
  <sub>Pet Pinball · Offscreen demo with sample windows · <a href="docs/assets/preview.png">Static desktop preview</a></sub>
</p>

You start with one pet. As you use supported apps or start new coding sessions, watch for an exclamation mark above the cabin. Click it to meet a new companion and decide whether to adopt it.

## Play on your desktop

Right-click the cabin and open **Toybox**. Your windows become part of the game.

**Pet Pinball** · Move the mouse to catch pets on the trampoline. In **All-Hands**, one drop ends the run. In **Last Paw**, a long combo can bring a pet back.

<details>
<summary><strong>Slingshot Defense</strong> · Launch a pet to save the snacks (Watch demo)</summary>

Pull back on the rooftop slingshot and release to defend three snacks. Option-click mid-flight for a special move.

<img src="docs/assets/slingshot-defense.gif" width="820" alt="A pet launches from the cabin roof, hits an approaching monster and runs back.">

</details>

<details>
<summary><strong>Window Hide &amp; Seek</strong> · Spot the pet peeking out from behind a window (Watch demo)</summary>

Find the pets in 20 seconds. Move a window and a pet hiding behind it might dash for another spot.

<img src="docs/assets/window-hide-and-seek.gif" width="820" alt="The cursor finds one pet behind a window and another in the grass.">

</details>

<details>
<summary><strong>Laser Pointer</strong> · Lead two pets on a chase (Watch demo)</summary>

Guide the red dot along a window edge. Watch some pets climb straight up while others race around the corner.

<img src="docs/assets/laser-pointer.gif" width="820" alt="Two pets chase a red dot along the bottom edges of two windows.">

</details>

Open **?** during a mini-game for controls and rules. Check your records in **Games** and earn up to 40 medals in **Achievements** by playing, meeting pets, and helping them grow.

## Life between games

- **Meet and raise pets.** The roster includes Notes, Chrome, Obsidian, Figma, WeChat, Claude, Codex, and Cursor. Active days help pets grow. They never lose levels. The Pet Dex shows local session and token counts for supported coding assistants.
- **Play with them.** Pets climb, hang, jump, and stack up. Drag them between displays, pet them, or watch their eyes follow your cursor and other pets. They have 12 expressions.
- **Visit the cabin.** Forest Cabin and Winter Holiday change with the time of day. Turn on desktop weather to see pets splash in puddles, chase leaves, or throw snowballs.

## Download and install

The prebuilt app requires **Apple silicon and macOS 13 Ventura or later**. Official builds have been signed with Developer ID and notarized by Apple since 1.3.2.

1. Download the **.dmg** from the [latest release](https://github.com/shinnnn65/pawherd/releases/latest). Open it and drag PawHerd into Applications.
2. Launch PawHerd. Click the paw in the menu bar for the Pet Dex, toys, and roaming controls. Right-click it for Pet Space, updates, and settings.
3. The interface follows macOS. Switch between English, Simplified Chinese, and Japanese in **Settings → Language** without restarting.

## Performance and privacy

PawHerd uses Swift, AppKit, and Metal. Rendering adapts to activity (4–60 Hz) and can skip frames when idle or obscured.

- No telemetry. App activity and the roster stay on your Mac. PawHerd reads supported agent directories in read-only mode to extract counts and timestamps. It does not store or upload conversations, code, paths, or keys.
- Update checks are manual by default. You can turn on launch or daily checks separately in **Settings → Updates**. Releases are built from this repository.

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
