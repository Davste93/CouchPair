# CouchPair for Dumpster Gang

Two raccoons, two controllers, one Windows PC. CouchPair adds horizontal split-screen to **Play Solo**. It uses one running Steam copy of Dumpster Gang, one shared save and two cameras. This unofficial mod is an experimental alpha.

[**Download the Windows alpha**](https://github.com/Davste93/CouchPair/releases/tag/v0.1.0-alpha) · [Setup](#play) · [Exit and restore](#quit-and-restore) · [Known limits](#what-has-been-tested)

![Two raccoons approach opposite sides of the garden in Welcome to the Gang.](docs/garden.jpg)

**Solo only.** Stay out of Play With Friends while CouchPair is active. The launcher temporarily loads a third-party mod framework into the game. It does not disable multiplayer in the menus. Back up important saves before testing.

## What you need

- Windows 10 or 11 x64, Windows PowerShell 5.1 and the Steam version of Dumpster Gang. The launcher checks for **build 27175098** (menu version 1.0.1, 7165). Other builds stop before installation.
- Two XInput controllers, a keyboard for the split-screen shortcut and a mouse for menus. Try the default Steam Input settings first.
- A clean game installation with no existing `dwmapi.dll` or `ue4ss` folder in the game's Win64 directory. The current reader needs an ASCII-only game path.
- A working Steam install with the game already launched once. Finish any Steam updates, then close the game.

## Play

1. Download [**CouchPair-v0.1.0-alpha.zip**](https://github.com/Davste93/CouchPair/releases/download/v0.1.0-alpha/CouchPair-v0.1.0-alpha.zip) from [Releases](https://github.com/Davste93/CouchPair/releases/tag/v0.1.0-alpha), check the published SHA-256 and extract the whole folder somewhere outside Steam. Review the scripts before running them. If Windows marks the download as blocked, confirm the checksum before using the ZIP's **Properties → Unblock** option and extracting again. The launcher scripts are unsigned. No administrator access is requested.
2. Connect both controllers and open Steam. Double-click **Play Solo Split Screen.cmd**. Keep the launcher window open. On first use, approve the download of [UE4SS v4.0.0](https://github.com/UE4SS-RE/RE-UE4SS/releases/tag/v4.0.0). The launcher checks the ZIP's SHA-256 before extraction.
3. Choose **Start Game → Play Solo**. Press **A** or **Space** to leave the burrow. Walk a few steps away.
4. Hold **Ctrl** and tap **Y** once. Wait several seconds for the view to split. Press **A** on the second controller to emerge. Try moving in opposite directions to check the controller order.
5. Pick a mission at the board. Take both raccoons to the burrow and press **X** on each controller. After loading, press **A** on both. Both can use the same burrow.

| Control | Action |
| --- | --- |
| Left stick / right stick | Move / rotate camera |
| A | Jump, climb or leave a burrow |
| X | Interact. For a rescue, press X at **Free Raccoons** and stay still for about five seconds. |
| RT / LT | Pick up / sprint |
| Y | Bark |
| Ctrl+Y | Add player two, or reconnect the reader when split |
| Ctrl+U | Remove the tracked second player in the original lobby |
| Ctrl+F8 | Write player diagnostics to the local UE4SS log |

## In the game

| [Two views of the courtyard](docs/courtyard.jpg) | [Separate interaction prompts](docs/split-screen.jpg) |
| --- | --- |
| ![One raccoon faces the house while the other looks toward the fence](docs/courtyard.jpg) | ![The top raccoon can eat food while the bottom raccoon can enter the burrow](docs/split-screen.jpg) |
| Both players contribute to the same To Do list. | Each player sees their action in their own half. |

## Quit and restore

Choose **Quit to Main Menu → Quit to Desktop → Confirm**. Wait for the launcher to finish. Launch the unmodified game from Steam for online play.

If the launcher closed early or your PC restarted, close the game, then run **Restore Original.cmd**. The restore command checks the session markers and loader checksum. It still works after a Steam build change. If it reports an ownership or hash mismatch, leave the files in place for inspection and stay offline. Restore removes the temporary loader and mod. It leaves game progress alone.

The launcher backs up existing `SaveGames` and `Config` directories from `%LOCALAPPDATA%\RaccoonGame\Saved` before installing. Backups, cached UE4SS and session logs stay under `%LOCALAPPDATA%\CouchPair`. Backups accumulate per launch. Keep wanted backups before deleting this folder. Uninstall by restoring first, then deleting the extracted CouchPair folder.

## If something goes wrong

- **No split.** Focus the game, unpause, exit the burrow, wait a few seconds and try Ctrl+Y again.
- **Both controllers move the same raccoon.** Check that both pads are awake, the game has focus and the launcher is still running. Tap Ctrl+Y with both views visible. If needed, exit completely and start again.
- **Wrong build or a pending update.** Do not edit the build check. This alpha uses game-specific input events and HUD widgets.
- **Download unavailable.** You can save the official `UE4SS_v4.0.0.zip` at `%LOCALAPPDATA%\CouchPair\Cache\UE4SS_v4.0.0.zip`. Its expected SHA-256 is `251ad0d1381a241750e036f5918cbf2b5d7ec58ebc608cb2dd09d459d0c81e45`. A mismatched archive is refused.
- [Report an issue](https://github.com/Davste93/CouchPair/issues) with your game build, controller models, mission and what each player did. Omit personal paths, account details and save files.

## What has been tested

On Windows 10, the public launcher found the Steam library, backed up the save, started the game and cleaned up after exit. A separate copy with a temporary test script drove both raccoons through **Welcome to the Gang** using simulated input. The garden and courtyard screenshots are from that mission. The automation script is excluded from the release.

In the original Windows setup, the two views, independent movement with simulated pad input, item handling, shared objective updates, interaction prompts and rescues worked in real missions. The controller reader detected two real Xbox pads. Independent play on two physical pads and a full mission win remain unverified. A prior automated run froze during a route to the mower. Its cause is unknown. Status messages can still appear in the lower view and some prompts show keyboard icons.

## How it works

The launcher discovers Steam libraries, checks the game build and stages a hash-verified stock UE4SS release with only CouchPair enabled. `CouchPair/main.lua` requests a second Unreal local player in standalone play, routes input to each pawn and adjusts the HUD. `CouchPair/CouchPads.cs` compiles in memory and reads XInput slots 0 and 1 while the game has focus. It overwrites a single 36-byte local state file. No account credentials or network service are needed by the reader. The download and Steam launch require their normal connectivity.

The release contains the launcher and mod source. Obtain the game and UE4SS separately. This project has no affiliation with the game's developers, publisher, Valve or the UE4SS team.

### Checks for contributors

`CouchPair.ps1 -Mode Check` detects the local install and compiles the reader without launching or installing anything. In a fresh PowerShell process, run `./tests/Session.ps1 -Archive <path-to-UE4SS_v4.0.0.zip>` for isolated tests against a temporary Steam library. Close the game first. Run `lua tests/LocalPlayers.lua` with Lua 5.4 from the repository root to exercise input routing, standalone checks, HUD behavior and restoration using simulated game objects.
