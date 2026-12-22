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

- [Godot 4.8](https://godotengine.org/) (with .NET support)
- [.NET 10.0 SDK](https://dotnet.microsoft.com/download/dotnet/10.0)
- [Steamworks SDK](https://partner.steamgames.com/) (optional for development, required for Steam features)
- [Jolt Physics](https://github.com/godot-jolt/godot-jolt) (Godot plugin)

### Installing Godot via Scoop (Windows)

```powershell
scoop bucket add extras
scoop install godot-mono
```

For an existing Scoop installation, update it with `scoop update godot-mono`.

## Setup

1.  **Godot Editor**: Install the export templates matching the Godot .NET version selected by `GODOT_BIN` (**Editor > Manage Export Templates**).
2.  **Steam Integration (optional)**: Install the [Steamworks SDK](https://partner.steamgames.com/) for Steam features. Steam publishing also requires SteamCMD and a Steam account with permission to publish this app; configure it when running the build as described below.
3.  **Build environment**: Install Git for Windows to get Git Bash. Clear any stale `GODOT_BIN` value so the build script can find Godot from `PATH`:
    ```bash
    unset GODOT_BIN
    ```
    For a Scoop installation, you can explicitly select and verify its Godot .NET shim:
    ```bash
    export GODOT_BIN="$(command -v godot-mono.exe)"
    test -x "$GODOT_BIN" && "$GODOT_BIN" --version
    ```

## Running the Game

### From Godot Editor

1.  Open the project in Godot.
2.  Press **F5** (or the Play button) to start the game.
3.  The main scene is `res://src/game/game.tscn`.
4.  Use the **Start Server** button to host a lobby. A server instance is simply a game client that hosts the session.

### Running from Command Line

To run the game (or multiple instances for testing) from the command line:

```powershell
& $env:GODOT_BIN --path .
```

## Testing

The project uses [GdUnit4](https://github.com/Mike-Exner/gdUnit4) for testing.

### Running Tests via CLI

Set `GODOT_BIN` to the Godot .NET console executable, then run the GdUnit4 runner from the project root. For example, in PowerShell:

```powershell
& $env:GODOT_BIN --headless --path . -s res://addons/gdUnit4/bin/GdUnitCmdTool.gd -a res://src -c --ignoreHeadlessMode
```

The `--ignoreHeadlessMode` option bypasses GdUnit4's headless-mode guard; tests that require UI input may not work correctly in headless mode. To run tests for a specific directory, replace `res://src` with its path, for example `res://src/axe`.

Use the direct command above for routine test runs. The bundled `runtest.cmd` and `runtest.sh` helpers add a separate `dotnet build --debug` and start Godot with its debugger; `build/build.sh` uses the direct headless runner to avoid that extra work.

### Running Tests with Coverage

Coverage is opt-in so normal test runs stay fast. In the Godot editor, set up the matching coverage runner from **Project > Tools > GdUnit4 Coverage > Setup Coverage Runner**, then use **Project > Tools > GdUnit4 Coverage > Run Tests with Coverage**. The coverage run records GDScript line, function, and branch coverage and exports an LCOV report.

#### Test report and coverage output

GdUnit4 writes its HTML test reports under `reports/report_<n>/` by default. There is one saved report in this working copy: `reports/report_1/index.html`, with its machine-readable JUnit results in the adjacent `results.xml`. That report contains 269 test cases across 48 suites, with 3 skipped, no failures, and no orphan nodes. The `reports/` directory is ignored by Git, so this local report is not included in a clone.

These HTML reports summarize test results; they do not contain code coverage. Coverage is collected by the editor coverage runner above and exported as LCOV to `user://coverage/coverage.lcov`. In this checkout, that file is in Godot's per-project user-data directory (`%APPDATA%\Godot\app_userdata\Marble Game 3\coverage\coverage.lcov` on Windows), outside the project tree and not included in a clone.

## Building and Deploying

The repository includes a manually run build script, `build/build.sh`; there is no configured CI workflow. Run it from the project root in Git Bash (or another Bash environment). It requires Godot 4.8, using a compatible `GODOT_BIN` environment variable if set or searching `PATH` for a Godot 4.8 executable. Older versions are skipped; if no compatible executable is found, the script stops before running tests or exports. Clear stale overrides with `unset GODOT_BIN` or set `GODOT_BIN` explicitly to the Godot 4.8 executable.

```bash
cd /path/to/marble-game-3
./build/build.sh
```

The script runs the GdUnit4 tests first; a test failure stops the build. After tests pass, it exports all three presets:

- Windows: `build/godot/exports/win-64/marblegame.exe`
- Linux: `build/godot/exports/linux-x64/marblegame.x86_64`
- macOS: `build/godot/exports/macOS/marblegame.app`

Tests run before export, but the desktop presets exclude `.test.gd` suites and their UID sidecars, `src/test_*` fixtures, the GdUnit4/coverage and unused tile-instances addons, test reports, previous build outputs, and unreferenced marketing artwork from game packages.

The macOS export is unsigned and not notarized; sign and notarize it on macOS before public distribution.

These export files are ignored by Git. To publish to Steam as well, set `STEAMCMD` in the same Git Bash session to the SteamCMD executable and run the script:

```bash
export STEAMCMD="/c/path/to/steamcmd.exe"
./build/build.sh
```

With `STEAMCMD` set, the script increments `build_number.txt` after tests pass, creates the exports, and uploads using `build/steam/playtest_app.vdf`. That configuration targets the `unstable` Steam branch for app `4041750`; verify the branch and account permissions before publishing. The script currently logs in as `marble_game_developer`, so SteamCMD must be able to authenticate that account. If `STEAMCMD` is not set, tests and exports still run, but Steam publishing is skipped.

## Project Structure

- `src/`: Core game logic and assets.
    - `src/character/`: Character movement and interaction.
    - `src/server/`: Server-side logic and persistence.
    - `src/client/`: Client-side UI and networking.
    - `src/world/`: World generation and environment.
    - `src/axe/`, `src/tree/`, `src/stone/`, etc.: Specific game entities.
- `addons/`: Godot plugins (GdUnit4, Godot-SQLite, GodotSteam).
- `build/`: Build and deployment scripts.
