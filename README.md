# Marble Game 3

A multiplayer survival and crafting game built with Godot 4.8 and C#/.NET 10.0.

## Overview

Marble Game 3 is a multiplayer survival game that combines resource gathering, crafting, and unique turn-based logic with a "warp speed" mechanic. Players can explore a 3D world, interact with objects like trees and stones, and survive against monsters and environmental challenges.

### Key Features

- **Multiplayer**: Integrated with Steamworks for lobby management and P2P networking. Fallback to ENet for non-Steam environments.
- **Survival Mechanics**: Includes health, hunger, and aging systems.
- **Resource Gathering**: Chop trees for logs, sticks, and apples; mine stones; gather items.
- **Warp Speed**: A unique mechanic that affects game time and interaction.
- **Persistence**: Game state is saved using a SQLite database.
- **Testing**: Robust test suite using GdUnit4.

## Prerequisites

- Godot 4.8 with .NET support, available as `godot-mono` in `PATH`
- [.NET 10.0 SDK](https://dotnet.microsoft.com/download/dotnet/10.0)
- Python 3.8 or newer (required for build scripts)
- [Steamworks SDK](https://partner.steamgames.com/) (optional for development, required for Steam features)
- SteamCMD and an account with permission to publish this app (required for release builds)
- [Jolt Physics](https://github.com/godot-jolt/godot-jolt) (Godot plugin)

## Setup

1. **Godot export templates**: Install the templates matching your Godot version in **Editor > Manage Export Templates**.
2. **Steam integration (optional)**: Install the [Steamworks SDK](https://partner.steamgames.com/) for Steam features. Steam publishing also requires SteamCMD and an account with permission to publish this app.

## Running the Game

### From Godot Editor

1.  Open the project in Godot.
2.  Press **F5** (or the Play button) to start the game.
3.  The main scene is `res://src/game/game.tscn`.
4.  Use the **Start Server** button to host a lobby. A server instance is simply a game client that hosts the session.

### Running from Command Line

To run the game (or multiple instances for testing) from the command line:

```powershell
godot-mono --path .
```

## Testing

The project uses [GdUnit4](https://github.com/Mike-Exner/gdUnit4) for testing.

### Running Tests via CLI

Run the GdUnit4 runner from the project root in PowerShell:

```powershell
godot-mono --headless --path . -s res://addons/gdUnit4/bin/GdUnitCmdTool.gd -a res://src -c --ignoreHeadlessMode
```

The `--ignoreHeadlessMode` option bypasses GdUnit4's headless-mode guard; tests that require UI input may not work correctly in headless mode. To run tests for a specific directory, replace `res://src` with its path, for example `res://src/axe`.

Run the standalone test script from the project root with `python build/tests.py`. The full-build script also runs tests before exporting the game.

### Running Tests with Coverage

Coverage is opt-in so normal test runs stay fast. In the Godot editor, set up the matching coverage runner from **Project > Tools > GdUnit4 Coverage > Setup Coverage Runner**, then use **Project > Tools > GdUnit4 Coverage > Run Tests with Coverage**. The coverage run records GDScript line, function, and branch coverage and exports an LCOV report.

#### Test report and coverage output

GdUnit4 writes its HTML test reports under `reports/report_<n>/` by default. There is one saved report in this working copy: `reports/report_1/index.html`, with its machine-readable JUnit results in the adjacent `results.xml`. That report contains 269 test cases across 48 suites, with 3 skipped, no failures, and no orphan nodes. The `reports/` directory is ignored by Git, so this local report is not included in a clone.

These HTML reports summarize test results; they do not contain code coverage. Coverage is collected by the editor coverage runner above and exported as LCOV to `user://coverage/coverage.lcov`. In this checkout, that file is in Godot's per-project user-data directory (`%APPDATA%\Godot\app_userdata\Marble Game 3\coverage\coverage.lcov` on Windows), outside the project tree and not included in a clone.

## Building and Deploying

Build stages can be run separately from the project root with Python:

```text
python build/tests.py
python build/godot.py
```

Set `STEAMCMD` to the SteamCMD executable before running the publishing stage. In PowerShell:

```powershell
$env:STEAMCMD = 'C:\path\to\steamcmd.exe'
python build/steam.py
```

From a POSIX shell, use `STEAMCMD=/path/to/steamcmd python build/steam.py`. The Steam script publishes the exports produced by the Godot script and increments `build_number.txt`. The full-build script runs tests, exports the Windows, Linux, and macOS presets, and publishes to Steam by default. Set `STEAMCMD` in the environment first, then run:

```text
python build/build.py
```

To run the full workflow without publishing, use `python build/build.py --skip-steam-publish`. The scripts use the native filesystem on each platform; the macOS app bundle stays in the existing Steam depot layout, though Windows exports may still warn that Unix executable permissions or framework symlinks cannot be preserved.

The exported files are:

- Windows: `build/godot/exports/win-64/marblegame.exe`
- Linux: `build/godot/exports/linux-x64/marblegame.x86_64`
- macOS: `build/godot/exports/macOS/marblegame.app`

The desktop presets exclude `.test.gd` suites and their UID sidecars, `src/test_*` fixtures, the GdUnit4/coverage and unused tile-instances addons, test reports, previous build outputs, and unreferenced marketing artwork from game packages.

The macOS export is unsigned and not notarized; sign and notarize it on macOS before public distribution.

These export files are ignored by Git. Publishing increments `build_number.txt` and uploads using `build/steam/playtest_app.vdf`. That configuration targets the `unstable` Steam branch for app `4041750`; verify the branch and account permissions before publishing. SteamCMD must be able to authenticate the `marble_game_developer` account.

## Project Structure

- `src/`: Core game logic and assets.
    - `src/character/`: Character movement and interaction.
    - `src/server/`: Server-side logic and persistence.
    - `src/client/`: Client-side UI and networking.
    - `src/world/`: World generation and environment.
    - `src/axe/`, `src/tree/`, `src/stone/`, etc.: Specific game entities.
- `addons/`: Godot plugins (GdUnit4, Godot-SQLite, GodotSteam).
- `build/`: Build and deployment scripts.
