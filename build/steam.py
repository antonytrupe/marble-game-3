import os
import re

from common import PROJECT_ROOT, resolve_executable, run_command


def increment_build_number():
    build_number_file = PROJECT_ROOT / "build_number.txt"
    if not build_number_file.is_file():
        raise SystemExit(f"Build number file not found: {build_number_file}")

    current_version = build_number_file.read_text(encoding="ascii").strip()
    if re.fullmatch(r"[0-9]+", current_version) is None:
        raise SystemExit(f"Invalid build number in {build_number_file}: {current_version}")

    new_version = int(current_version) + 1
    build_number_file.write_text(f"{new_version}\n", encoding="ascii")
    print(f"Build number incremented to {new_version}")


def main():
    steam_cmd = os.environ.get("STEAMCMD")
    if not steam_cmd:
        raise SystemExit("Set STEAMCMD to the SteamCMD executable before publishing.")
    steam_cmd = resolve_executable(steam_cmd, "SteamCMD")

    increment_build_number()
    app_vdf = PROJECT_ROOT / "build" / "steam" / "playtest_app.vdf"
    run_command(
        [steam_cmd, "+login", "marble_game_developer", "+run_app_build", str(app_vdf), "+quit"],
        "SteamCMD upload failed",
    )


if __name__ == "__main__":
    main()