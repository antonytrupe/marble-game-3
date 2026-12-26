from pathlib import Path
import shutil
import tempfile

from common import PROJECT_ROOT, resolve_executable, run_command


PRESETS = ("Windows Desktop", "Linux", "macOS")


def remove_path(path):
    if path.is_symlink() or path.is_file():
        path.unlink()
    elif path.exists():
        shutil.rmtree(path)


def export_preset(godot, preset):
    print(f"Starting Godot {preset} export...", flush=True)
    if preset != "macOS":
        run_command(
            [godot, "--headless", "--path", ".", "--export-release", preset],
            f"Godot export failed for preset '{preset}'",
        )
    else:
        export_directory = PROJECT_ROOT / "build" / "godot" / "exports" / "macOS"
        with tempfile.TemporaryDirectory(prefix="marble-game-3-") as temporary_directory:
            staged_app = Path(temporary_directory) / "marblegame.app"
            staged_launcher = Path(temporary_directory) / "marblegame.command"
            run_command(
                [
                    godot,
                    "--headless",
                    "--path",
                    ".",
                    "--export-release",
                    preset,
                    str(staged_app),
                ],
                f"Godot export failed for preset '{preset}'",
            )
            if not staged_app.exists() or not staged_launcher.is_file():
                raise SystemExit("Godot did not generate the expected macOS app and launcher.")

            export_directory.mkdir(parents=True, exist_ok=True)
            remove_path(export_directory / staged_app.name)
            remove_path(export_directory / staged_launcher.name)
            shutil.move(str(staged_app), str(export_directory))
            shutil.move(str(staged_launcher), str(export_directory))

    print(f"Godot {preset} export succeeded.")


def main():
    godot = resolve_executable("godot-mono", "Godot")
    for preset in PRESETS:
        export_preset(godot, preset)


if __name__ == "__main__":
    main()