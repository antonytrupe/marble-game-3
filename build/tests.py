from common import resolve_executable, run_command


def main():
    godot = resolve_executable("godot-mono", "Godot")
    run_command(
        [
            godot,
            "--headless",
            "--path",
            ".",
            "-s",
            "res://addons/gdUnit4/bin/GdUnitCmdTool.gd",
            "-a",
            "res://src",
            "-c",
            "--ignoreHeadlessMode",
        ],
        "GdUnit4 tests failed",
    )


if __name__ == "__main__":
    main()