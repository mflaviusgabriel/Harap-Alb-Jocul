"""Package an audited, self-contained Windows export with NSIS 3."""

import argparse
import hashlib
import os
import re
import shutil
import subprocess
import zipfile
from pathlib import Path
from datetime import datetime, timezone


HERE = Path(__file__).resolve().parent
REPO = HERE.parent


def digest(path):
    with path.open("rb") as stream:
        return hashlib.file_digest(stream, "sha256").hexdigest()


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("--version", required=True)
    parser.add_argument("--export", type=Path, required=True)
    parser.add_argument("--sha256", required=True)
    parser.add_argument("--nsis", type=Path, required=True)
    parser.add_argument("--out", type=Path, required=True)
    args = parser.parse_args()
    if not re.fullmatch(r"[0-9]+\.[0-9]+\.[0-9]+", args.version):
        parser.error("--version must have three numeric components")
    if digest(args.export) != args.sha256.lower():
        parser.error("export SHA-256 does not match the reviewed executable")

    output = args.out.resolve()
    output.mkdir(parents=True, exist_ok=False)
    payload = output / "windows"
    payload.mkdir()
    sources = {
        "Harap-Alb.exe": args.export,
        "Pornire.md": HERE / "Pornire.md",
        "CREDITS.md": REPO / "CREDITS.md",
        "Godot-LICENSE.txt": REPO / "Godot-LICENSE.txt",
        "Godot-COPYRIGHT.txt": REPO / "Godot-COPYRIGHT.txt",
    }
    for name, source in sources.items():
        shutil.copyfile(source, payload / name)
    (payload / ".itch.toml").write_text(
        '[[actions]]\nname = "Joacă"\npath = "Harap-Alb.exe"\n', encoding="utf-8"
    )

    installer = output / "Installer.exe"
    compiler = args.nsis.resolve()
    portable_compiler = compiler.parent / "Bin" / compiler.name
    if portable_compiler.is_file():
        compiler = portable_compiler
    command = [
        str(compiler),
        "/WX",
        "/INPUTCHARSET",
        "UTF8",
        f"/DGAME_VERSION={args.version}",
        f"/DPAYLOAD={payload}",
        f"/DOUTPUT_FILE={installer}",
        str(HERE / "Installer.nsi"),
    ]
    with subprocess.Popen(command) as process:
        started = datetime.now(timezone.utc).isoformat()
        print(
            f"{started} Harap-Alb installer: {compiler} "
            f"(PID {process.pid}, owner {os.getpid()})",
            flush=True,
        )
        try:
            status = process.wait(timeout=240)
            if status:
                raise subprocess.CalledProcessError(status, command)
        finally:
            if process.poll() is None:
                process.kill()
                process.wait(timeout=10)
            print(f"Installer compiler PID {process.pid} exited ({process.returncode})", flush=True)

    portable = output / f"Harap-Alb-{args.version}-Windows-x64-portabil.zip"
    with zipfile.ZipFile(portable, "w") as archive:
        for item in sorted(payload.iterdir()):
            info = zipfile.ZipInfo(item.name, (1980, 1, 1, 0, 0, 0))
            info.compress_type = zipfile.ZIP_DEFLATED
            info.external_attr = 0o644 << 16
            with item.open("rb") as source, archive.open(info, "w") as member:
                shutil.copyfileobj(source, member)
    with zipfile.ZipFile(portable) as archive:
        if sorted(archive.namelist()) != sorted([*sources, ".itch.toml"]) or any(
            item.compress_type != zipfile.ZIP_DEFLATED for item in archive.infolist()
        ):
            raise RuntimeError("Unexpected portable contents")
        with archive.open("Harap-Alb.exe") as stream:
            if hashlib.file_digest(stream, "sha256").hexdigest() != args.sha256.lower():
                raise RuntimeError("Portable executable differs from the reviewed export")

    manifest = "".join(f"{digest(path)}  {path.name}\n" for path in (installer, portable))
    (output / "SHA256SUMS.txt").write_text(manifest, encoding="ascii")
    print(manifest, end="")


if __name__ == "__main__":
    main()
