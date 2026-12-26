from pathlib import Path
import os
import shutil
import subprocess


BUILD_DIR = Path(__file__).resolve().parent
PROJECT_ROOT = BUILD_DIR.parent


def resolve_executable(name, description):
    executable_name = name
    if (
        os.name == "nt"
        and len(name) > 3
        and name[0] == "/"
        and name[2] == "/"
        and name[1].isalpha()
    ):
        windows_path = name[3:].replace("/", "\\")
        executable_name = f"{name[1].upper()}:\\{windows_path}"

    executable = shutil.which(executable_name)
    if executable is None:
        raise SystemExit(f"{description} executable not found in PATH: {name}")
    return executable


def run_command(command, failure_message):
    result = subprocess.run(command, cwd=PROJECT_ROOT)
    if result.returncode != 0:
        raise SystemExit(f"{failure_message} (exit code {result.returncode}).")