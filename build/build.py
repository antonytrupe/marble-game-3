import argparse
import sys

from common import BUILD_DIR, run_command


def main():
    parser = argparse.ArgumentParser(description="Run the game build workflow.")
    parser.add_argument(
        "--skip-steam-publish",
        action="store_true",
        help="run tests and Godot exports without publishing to Steam",
    )
    arguments = parser.parse_args()

    stages = ["tests.py", "godot.py","steam.py"]

    for stage in stages:
        run_command([sys.executable, str(BUILD_DIR / stage)], f"Build stage '{stage}' failed")

    print("All builds completed successfully.")


if __name__ == "__main__":
    main()