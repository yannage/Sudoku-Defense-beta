#!/usr/bin/env python3
"""Build the isolated full-game Hard Siege Steam review payload (never for default)."""
from __future__ import annotations

import argparse
import hashlib
import json
import os
from pathlib import Path
import shutil
import subprocess
import sys
import tempfile

ROOT = Path(__file__).resolve().parents[1]
SOURCE = ROOT / "godot"
sys.path.insert(0, str(SOURCE / "scripts"))
from build_exports import EXPECTED_VERSION, archive_directory, bootstrap_extension_cache
from desktop_package import (LIBRARIES, notice_sources, locked_native_sources, require_clean_source)

TARGETS = {"linux": ("Linux", "sudoku-defense"),
           "windows": ("Windows", "SudokuDefense.exe")}


def checked(godot: str, project: Path, commands: list[str]) -> None:
    result = subprocess.run([godot, "--headless", "--path", str(project), *commands],
                            capture_output=True, text=True, encoding="utf-8", errors="replace", timeout=240)
    log = result.stdout + result.stderr
    if result.returncode or "ERROR:" in log:
        raise RuntimeError(log)


def main() -> None:
    cli = argparse.ArgumentParser(description=__doc__)
    cli.add_argument("--godot", required=True)
    cli.add_argument("--output", required=True, type=Path)
    cli.add_argument("--targets", choices=list(TARGETS), nargs="+", default=list(TARGETS))
    args = cli.parse_args()
    if not subprocess.check_output([args.godot, "--version"], text=True).startswith(EXPECTED_VERSION + ".stable"):
        cli.error("Use the same official Godot release as the base game")
    commit = require_clean_source(SOURCE)
    version = next(row.split('"')[1] for row in (SOURCE / "project.godot").read_text().splitlines()
                   if row.startswith('config/version="'))
    with tempfile.TemporaryDirectory(prefix="sudoku-hard-siege-full-") as tmp:
        base = Path(tmp)
        staged = base / "project"
        shutil.copytree(SOURCE, staged, ignore=shutil.ignore_patterns(".godot", "build", "tests", "__pycache__"))
        cfg = staged / "project.godot"
        project_text = cfg.read_text(encoding="utf-8")
        assert project_text.count("[application]") == 1
        assert "config/use_custom_user_dir" not in project_text and "config/custom_user_dir_name" not in project_text
        cfg.write_text(project_text.replace("[application]", '[application]\nconfig/use_custom_user_dir=true\nconfig/custom_user_dir_name="Sudoku Defense Hard Siege Beta"'), encoding="utf-8")
        presets = staged / "export_presets.cfg"
        content = presets.read_text()
        for target in dict.fromkeys(args.targets):
            label, _exe = TARGETS[target]
            marker = f'name="{label}"'
            position = content.index(marker)
            before, branch = content[:position], content[position:]
            content = before + branch.replace('custom_features=""', 'custom_features="hard_siege_review"', 1)
        presets.write_text(content)
        bootstrap_extension_cache(staged)
        checked(args.godot, staged, ["--editor", "--import"])
        depot = base / "depot"
        depot.mkdir()
        for name, source in notice_sources(SOURCE).items():
            shutil.copyfile(source, depot / name)
        for target in dict.fromkeys(args.targets):
            label, exe = TARGETS[target]
            payload = base / target
            payload.mkdir()
            checked(args.godot, staged, ["--export-release", label, str(payload / exe)])
            libraries = locked_native_sources(SOURCE, target)
            if {p.name for p in payload.iterdir()} != {exe, *libraries}:
                raise RuntimeError(f"{label} output missing executable or dependencies: {list(payload.iterdir())}")
            for filename, expected in libraries.items():
                if (payload / filename).read_bytes() != expected:
                    raise RuntimeError(f"Native dependency differs from the source: {filename}")
            executable = payload / exe
            with executable.open("rb") as fp:
                if not fp.read(6).startswith(b"MZ" if target == "windows" else b"\x7fELF\x02\x01"):
                    raise RuntimeError(f"{label} is not the expected executable")
            if (os.name == "nt" and target == "windows") or (sys.platform.startswith("linux") and target == "linux"):
                checks_env = {**os.environ, **{name: str(base / "profile" / name) for name in
                              ("APPDATA", "LOCALAPPDATA", "XDG_DATA_HOME", "XDG_CONFIG_HOME", "XDG_CACHE_HOME")}}
                log_path = base / "full-smoke.log"
                result = subprocess.run([str(executable), "--headless", "--audio-driver", "Dummy", "--quit-after", "8",
                                         "--log-file", str(log_path), "--", "--smoke-test"],
                                        cwd=payload, env=checks_env, capture_output=True, text=True, encoding="utf-8",
                                        errors="replace", timeout=60)
                log = result.stdout + result.stderr + (log_path.read_text(encoding="utf-8") if log_path.exists() else "")
                if result.returncode or "ERROR:" in log or f"SUDOKU_DEFENSE_READY version={version}" not in log or "HARD_SIEGE_ISOLATED_PROFILE_READY" not in log:
                    raise RuntimeError(f"{label} boot/profile validation failed:\n{log}")
                print(f"{label} isolated packaged boot passed", flush=True)
            for filename in [exe, *libraries]:
                shutil.copyfile(payload / filename, depot / filename)
            metadata = {"game_version": version, "source_commit": commit, "platform": target,
                        "variant": "private hard_siege_review", "files": {filename: {
                            "bytes": (payload / filename).stat().st_size,
                            "sha256": hashlib.sha256((payload / filename).read_bytes()).hexdigest()}
                            for filename in [exe, *libraries]}}
            (depot / f"BUILD-METADATA-{target}.json").write_text(json.dumps(metadata, indent=2) + "\n", encoding="utf-8")
        args.output.parent.mkdir(parents=True, exist_ok=True)
        archive_directory(depot, args.output, executable_names={"sudoku-defense", *LIBRARIES["linux"]} if "linux" in args.targets else None)
        print(args.output, flush=True)


if __name__ == "__main__":
    main()
