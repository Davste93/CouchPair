# CouchPair for Dumpster Gang

Two raccoons, two controllers, one Windows PC. CouchPair adds horizontal split-screen to **Play Solo**. It uses one running Steam copy of Dumpster Gang, one shared save and two cameras. This unofficial mod is an experimental alpha.

[**Download the Windows alpha · v0.1.1-alpha**](https://github.com/Davste93/CouchPair/releases/download/v0.1.1-alpha/CouchPair-v0.1.1-alpha.zip) · [Release notes](https://github.com/Davste93/CouchPair/releases/tag/v0.1.1-alpha) · [Setup](#play) · [Exit and restore](#quit-and-restore) · [Known limits](#what-has-been-tested)

![Two raccoons approach opposite sides of the garden in Welcome to the Gang.](docs/garden.jpg)

**Solo only.** Stay out of Play With Friends while CouchPair is active. The launcher temporarily loads a third-party mod framework into the game. It does not disable multiplayer in the menus. Back up important saves before testing.

## What you need

- Windows 10 or 11 x64, Windows PowerShell 5.1 and the Steam version of Dumpster Gang. The launcher checks for **build 27175098** (menu version 1.0.1, 7165). Other builds stop before installation.
- Two XInput controllers, a keyboard for the split-screen shortcut and a mouse for menus. Try the default Steam Input settings first.
- A clean game installation with no existing `dwmapi.dll` or `ue4ss` folder in the game's Win64 directory. The current reader needs an ASCII-only game path.
- A working Steam install with the game already launched once. Finish any Steam updates, then close the game.

## Play

**New in v0.1.1-alpha.** Each player gets a separate stamina meter. The shared To Do list and Challenges panel use opposite halves of the screen. After a win, CouchPair attempts to return control to player one. This last change has only been tested in simulation.

**Upgrading from v0.1.0-alpha?** Close the game and let the old launcher finish cleanup. Extract the new ZIP into a fresh folder and use the launcher in that folder.

1. Download [**CouchPair-v0.1.1-alpha.zip**](https://github.com/Davste93/CouchPair/releases/download/v0.1.1-alpha/CouchPair-v0.1.1-alpha.zip) and its [SHA-256 checksum](https://github.com/Davste93/CouchPair/releases/download/v0.1.1-alpha/CouchPair-v0.1.1-alpha.zip.sha256). In PowerShell, run `Get-FileHash .\CouchPair-v0.1.1-alpha.zip -Algorithm SHA256` from the download folder and compare the hash with the checksum file. If they match, use **Properties → Unblock** on the ZIP if Windows offers it. Extract the entire folder outside Steam. Review the scripts before running them. The launcher scripts are unsigned. No administrator access is requested.
2. Connect both controllers and open Steam. Double-click **Play Solo Split Screen.cmd**. Keep the launcher window open. On first use, approve the download of [UE4SS v4.0.0](https://github.com/UE4SS-RE/RE-UE4SS/releases/tag/v4.0.0). The launcher checks the ZIP's SHA-256 before extraction.
3. Choose **Start Game → Play Solo**. Press **A** or **Space** to leave the burrow. Walk a few steps away.
4. Hold **Ctrl** and tap **Y** once. Wait several seconds for the view to split. Press **A** on the second controller to emerge. Try moving in opposite directions to check the controller order.
5. Pick a mission at the board. Take both raccoons to the burrow and press **X** on each controller. After loading, press **A** on both. Both can use the same burrow.
6. On the results screen, wait for the view to return to one player. Try **A** on controller one or click the visible **Next** or **Continue** button. CouchPair does not choose a result or skip rewards. Back in the hideout, press **Ctrl+Y** to rejoin if necessary. A failed mission uses a separate **Retry Mission** dialog and can leave both players joined.

| Control | Action |
| --- | --- |
| Left stick / right stick | Move / rotate camera |
| A | Jump, climb or leave a burrow |
| X | Interact. For a rescue, press X at **Free Raccoons** and stay still for about five seconds. |
| RT / LT | Pick up / sprint |
| Y | Bark |
| Ctrl+Y | Add player two, or reconnect the reader when split |
| Ctrl+U | Return to one player, including after a map change. On solo results, retry button focus |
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
- **Results stuck.** Wait for the results animation to finish. Press **Ctrl+U** once, then try the first controller or click the visible button with the mouse. Save **Ctrl+Y** for the hideout. Do not remove a player to fix an ordinary capture or rescue.
- **Wrong build or a pending update.** Do not edit the build check. This alpha uses game-specific input events and HUD widgets.
- **Download unavailable.** You can save the official `UE4SS_v4.0.0.zip` at `%LOCALAPPDATA%\CouchPair\Cache\UE4SS_v4.0.0.zip`. Its expected SHA-256 is `251ad0d1381a241750e036f5918cbf2b5d7ec58ebc608cb2dd09d459d0c81e45`. A mismatched archive is refused.
- [Report an issue](https://github.com/Davste93/CouchPair/issues) with your game build, controller models, mission and what each player did. Omit personal paths, account details and save files.

## What has been tested

On Windows 10, the public launcher found the Steam library, backed up the save, started the game and cleaned up after exit. A separate copy with a temporary test script drove both raccoons through **Welcome to the Gang** using simulated input. The garden and courtyard screenshots are from that mission. The automation script is excluded from the release.

In the original Windows setup, the two views, independent movement with simulated pad input, item handling, shared objective updates, interaction prompts and rescues worked in real missions. The controller reader detected two real Xbox pads. Independent play on two physical pads and a full mission win remain unverified. A prior automated run froze during a route to the mower. Its cause is unknown. Some prompts show keyboard icons. The first release could show overlapping tasks after a completion, put a player's hat and rescue messages in the other view and route A to a spectator during results.

CouchPair v0.1.1-alpha follows each controller, character and HUD to find the widgets for that player. It keeps menus full size, selects one task list as rows change and shows the clock and Challenges on the opposite half. The game can still create widgets outside those references or position artwork with fixed offsets. The Lua tests simulate an Office task rotating out, player-specific messages, map travel and focus on a delayed Continue button.

The game can give both HUDs to player one. CouchPair verifies that each controller has a distinct HUD and corrects the owner of P2's HUD and its embedded widgets. The stamina wheel also remembers a raccoon when it starts. If P2's wheel still points to P1, CouchPair directs it to P2's raccoon. The game continues to calculate stamina. This change leaves camera effects and markers in the game world alone. In a visible House test with simulated controller input, each player sprinted separately. The active player’s stamina bar showed 64% while the other stayed full in both directions.

On build 27175098, choosing **Play Solo** with two local players in the hideout gave us the six-task House mission, including **Steal a lawn mower**. In an offscreen test, a script positioned the raccoons at the shed. Simulated controller input made one raccoon lift the mower and receive the heavy-item prompt. Both then held and moved the same mower. Delivery and a full mission win remain unverified. One earlier attempt crashed during diagnostics. The cause is unknown.

A visible House run showed one task list, one separate clock and Challenges panel and the captured player's rescue prompt in the lower view. On two visible runs, a test script placed the raccoons by the plants and sent simulated inputs. **Wreck the garden** reached 100% and the task list dropped from six rows to five. Both players saw the shared completion notice. The Office case where one objective replaces another is covered by simulation.

In a House rescue test, the script positioned P1 by the lock after the Exterminator walked away. **Free Raccoons** and its progress bar appeared in the upper view while P2 saw **Awaiting Rescue** below. The game registered the rescue and opened the door. P2 walking out independently remains unverified.

**Known HUD issues in v0.1.1-alpha.** P1’s knockout timer can cross the split, and P2’s timer can be cut off at the bottom. In the hideout, Next Mission can cover the hat description. The rescue feed can show the same name for both players.

When both raccoons were caught, the test script activated the game's **No** button on **Retry Mission** and both returned to the hideout. The successful mission screen is different. Automatic removal and refocusing after a win have only been exercised in Lua simulations. Two physical pads still need testing on that screen.

## How it works

The launcher discovers Steam libraries, checks the game build and stages a hash-verified stock UE4SS release with only CouchPair enabled. `CouchPair/main.lua` requests a second Unreal local player in standalone play, routes input to each pawn and adjusts the HUD. `CouchPair/CouchPads.cs` compiles in memory and reads XInput slots 0 and 1 while the game has focus. It overwrites a single 36-byte local state file. No account credentials or network service are needed by the reader. The download and Steam launch require their normal connectivity.

The release contains the launcher and mod source. Obtain the game and UE4SS separately. This project has no affiliation with the game's developers, publisher, Valve or the UE4SS team.

### Checks for contributors

`CouchPair.ps1 -Mode Check` detects the local install and compiles the reader without launching or installing anything. In a fresh PowerShell process, run `./tests/Session.ps1 -Archive <path-to-UE4SS_v4.0.0.zip>` for isolated tests against a temporary Steam library. Close the game first. Run `lua tests/LocalPlayers.lua` with Lua 5.4 from the repository root to exercise input routing, standalone checks, HUD behavior and restoration using simulated game objects.
