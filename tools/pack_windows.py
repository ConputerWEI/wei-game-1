"""Export the playable prologue and first chapter and verify the release zip on the build host."""
from pathlib import Path
import os
import shutil
import struct
import subprocess
import tempfile
import zipfile

if __package__:
    from .sync_data import ROOT, sync
else:
    from sync_data import ROOT, sync


def verify_windows_exe(exe: Path):
    with exe.open("rb") as stream:
        if stream.read(2) != b"MZ":
            raise ValueError("Missing Windows executable header")
        stream.seek(60)
        stream.seek(struct.unpack("<I", stream.read(4))[0])
        if stream.read(6) != b"PE\0\0\x64\x86":
            raise ValueError("Not a Windows x86_64 executable")



def run():
    godot = os.getenv("GODOT") or shutil.which("godot") or "/Applications/Godot.app/Contents/MacOS/Godot"
    out = ROOT / "builds/codex"
    out.mkdir(parents=True, exist_ok=True)
    sync()
    with tempfile.TemporaryDirectory(dir=out) as work:
        base = Path(work)
        package = base / "Yanhui-Win64"
        package.mkdir()
        exe = package / "JianghuQunxia.exe"
        pack = exe.with_suffix(".pck")
        project = ROOT / "game"

        def check(path, *args, marker=None):
            result = subprocess.run([godot, "--headless", "--path", str(path), *map(str, args)],
                                    stdout=subprocess.PIPE, stderr=subprocess.STDOUT, timeout=180,
                                    encoding="utf8", errors="replace")
            if result.returncode or "ERROR:" in result.stdout or (marker and marker not in result.stdout):
                raise SystemExit(result.stdout + f"\nFailed: {args}")

        check(project, "--editor", "--quit")
        check(project, "--export-release", "Windows Desktop", exe)
        verify_windows_exe(exe)

        empty = base / "empty"
        empty.mkdir()
        (empty / "project.godot").write_text("config_version=5\n", encoding="utf8")
        check(empty, "--script", ROOT / "tools/inspect_pack.gd", "--", pack,
              project / "generated/data", package / "Godot-LICENSE.txt", marker="PACK_CHECK_PASS")
        # Use the build host's Godot binary to boot the exported assets only.
        check(empty, "--main-pack", pack, "--quit-after", "8")
        shutil.copyfile(ROOT / "tools/试玩说明.txt", package / "README_Windows.txt")
        archive = base / "Yanhui-Win64.zip"
        with zipfile.ZipFile(archive, "w", zipfile.ZIP_DEFLATED) as z:
            for path in sorted(package.rglob("*")):
                if path.is_file():
                    z.write(path, path.relative_to(base))
        with zipfile.ZipFile(archive) as z:
            if z.testzip() is not None:
                raise ValueError("Corrupt ZIP")
        archive.replace(out / archive.name)
        print(f"PASS x86_64 header, PCK scenes and 9 tables, host boot, ZIP: {out / archive.name}")


if __name__ == "__main__":
    run()
