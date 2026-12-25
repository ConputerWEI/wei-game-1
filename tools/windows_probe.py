"""Build a separate Windows game that runs the ferry suite before entering the title screen."""
from pathlib import Path
import os
import shutil
import subprocess
import tempfile
import uuid

if __package__:
    from .pack_windows import verify_windows_exe
    from .sync_data import ROOT, sync
else:
    from pack_windows import verify_windows_exe
    from sync_data import ROOT, sync


def build():
    godot = os.getenv("GODOT") or shutil.which("godot") or "/Applications/Godot.app/Contents/MacOS/Godot"
    out = ROOT / "builds/codex"
    out.mkdir(parents=True, exist_ok=True)
    tag = uuid.uuid4().hex[:10]
    with tempfile.TemporaryDirectory(dir=out) as temp:
        work = Path(temp)
        game = shutil.copytree(ROOT / "game", work / "game",
                               ignore=shutil.ignore_patterns(".godot", "generated"))
        sync(target=game / "generated/data")
        project = game / "project.godot"
        config = project.read_text(encoding="utf8").splitlines()
        name = f"wei_test_{tag}"
        cfg = "\n".join(f'config/name="{name}"' if line.startswith('config/name=') else
                        'run/main_scene="res://probe.tscn"' if line.startswith('run/main_scene=') else line
                        for line in config)
        if name not in cfg or "probe.tscn" not in cfg or "config/use_custom_user_dir=true" in cfg:
            raise ValueError("QA build requires an isolated project and probe entry point")
        project.write_text(cfg + "\n", encoding="utf8")
        for script in ("windows_probe.gd", "ferry_scenarios.gd", "town_scenarios.gd"):
            shutil.copyfile(ROOT / "tests" / script, game / script)
        (game / "probe.tscn").write_text(
            '[gd_scene load_steps=2 format=3]\n\n'
            '[ext_resource type="Script" path="res://windows_probe.gd" id="1"]\n\n'
            '[node name="Probe" type="Node"]\nscript = ExtResource("1")\n', encoding="utf8")
        folder = work / ("雁回渡QA-" + tag)
        folder.mkdir()
        pack = folder / "YanhuiQA.pck"

        def check(project_dir, args, marker=""):
            result = subprocess.run([godot, "--headless", "--path", str(project_dir), *map(str, args)],
                                    env=(dict(os.environ, HOME=temp, XDG_DATA_HOME=temp, APPDATA=temp,
                                              LOCALAPPDATA=temp) if "--main-pack" in args else None),
                                    timeout=180, encoding="utf8", errors="replace",
                                    stdout=subprocess.PIPE, stderr=subprocess.STDOUT)
            if result.returncode or "ERROR:" in result.stdout or marker not in result.stdout or "QA_FAIL" in result.stdout:
                raise RuntimeError(result.stdout[-4000:])
            if marker:
                print(next(line for line in result.stdout.splitlines() if marker in line))

        check(game, ["--editor", "--quit"])
        check(game, ["--export-release", "Windows Desktop", pack.with_suffix(".exe")])
        verify_windows_exe(pack.with_suffix(".exe"))
        empty = work / "empty"
        empty.mkdir()
        (empty / "project.godot").write_text("config_version=5\n", encoding="utf8")
        check(empty, ["--script", ROOT / "tools/inspect_pack.gd", "--", pack,
                      game / "generated/data", folder / "Godot-LICENSE.txt"], "PACK_CHECK_PASS")
        for marker in ("first launch", "restart checked"):
            check(empty, ["--main-pack", pack], marker)
        dest = folder.rename(out / folder.name)
        print("Isolated test only:", dest)


if __name__ == "__main__":
    build()
