"""Build the committed game in an empty directory. Python 3.11+, Windows x64."""
import argparse
import csv
import hashlib
import mmap
import os
from pathlib import Path
import re
import shutil
import struct
import subprocess
import time
import zipfile

from pack import digest

ROOT = Path(__file__).resolve().parents[1]
TOOL = "b8dda19cd775798beeca7b4bf6fe2d27580d38d7d8c833ea173f7a1ba529d9cb"
INTRO = "sound/V9.wav"
INTRO_SHA = "06338df1397d780e91dcb6458c1f133e7c20e5120c1c213a1b619b6cd1947c6a"


def require(ok, message):
    if not ok:
        raise ValueError(message)


def media(repo):
    files = set()
    with (repo / "MEDIA.csv").open(encoding="utf-8-sig", newline="") as stream:
        for row in csv.DictReader(stream):
            path = repo / row["File"]
            name = path.relative_to(repo / "game").as_posix()
            require(not re.search(r"(?i)(^|/)(voice|private|tests|tools|V9\.wav)(/|$)", name)
                    and ".." not in path.parts and name not in files, name)
            require(path.stat().st_size == int(row["Bytes"]) and digest(path) == row["SHA256"], name)
            files.add(name)
    require(files, "Empty media inventory")
    return files


def inspect(exe, expected):
    with exe.open("rb") as stream, mmap.mmap(stream.fileno(), 0, access=mmap.ACCESS_READ) as data:
        size, trailer = struct.unpack_from("<Q4s", data, len(data)-12)
        start = len(data)-12-size
        require(start > 0 and trailer == b"GDPC", "No embedded PCK")
        magic, version, major, minor, patch, flags, base, index = struct.unpack_from("<4sIIIIIQQ", data, start)
        require((magic, version, major, minor, patch, flags) == (trailer, 3, 4, 6, 3, 2), "Unexpected PCK")
        base += start
        index += start
        require(start < base < index < len(data)-12, "Invalid PCK offsets")
        count, = struct.unpack_from("<I", data, index)
        pos = index + 4
        seen = set()
        for _ in range(count):
            length, = struct.unpack_from("<I", data, pos)
            pos += 4
            require(0 < length < 2048 and pos+length+36 <= len(data)-12, "Invalid directory")
            name = data[pos:pos+length].rstrip(b"\0").decode().removeprefix("res://")
            pos += length
            offset, length, checksum, flags = struct.unpack_from("<QQ16sI", data, pos)
            pos += 36
            begin = base + offset
            require(not flags and begin+length <= index and name not in seen, name)
            require(hashlib.md5(data[begin:begin+length]).digest() == checksum, "PCK checksum " + name)
            seen.add(name)
        exe.with_suffix(".inventory.txt").write_text("\n".join(sorted(seen))+"\n", encoding="utf8")
        require(seen == expected, f"PCK extra {seen-expected}, missing {expected-seen}")
        print("Verified PCK", len(seen), digest(exe))


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("engine", type=Path, help="Godot 4.6.3 portable .exe, with editor_data/export_templates")
    parser.add_argument("rcedit", type=Path, help="rcedit@4.0.1 package/bin/rcedit-x64.exe")
    parser.add_argument("output", type=Path)
    narration = parser.add_mutually_exclusive_group(required=True)
    narration.add_argument("--intro-voice", type=Path, help="Authorized v0.9.6 V9.wav master")
    narration.add_argument("--preview", action="store_true", help="Private subtitle-only QA, cannot approve release")
    args = parser.parse_args()
    if args.intro_voice and digest(args.intro_voice) != INTRO_SHA:
        parser.error("The provided WAV does not match the v0.9.6 V9 master")
    out = args.output.resolve()
    out.mkdir(parents=True, exist_ok=False)
    def git(*args):
        return subprocess.check_output(["git", *args], cwd=ROOT, text=True).strip()
    require(not git("status", "--porcelain"), "Commit changes first")
    sha = git("rev-parse", "HEAD")
    (out/"commit.txt").write_text(sha+"\n")
    git("archive", "--format=zip", "-o", str(out/"source.zip"), sha)
    repo = out/"checkout"
    with zipfile.ZipFile(out/"source.zip") as archive:
        archive.extractall(repo)
    game = repo/"game"
    files = media(repo)
    if args.intro_voice:
        shutil.copyfile(args.intro_voice, game/INTRO)
        files.add(INTRO)
    engine = Path(shutil.copyfile(args.engine, out/"godot.exe"))
    (out/"._sc_").touch()
    template = Path("editor_data/export_templates/4.6.3.stable/windows_release_x86_64.exe")
    (out/template).parent.mkdir(parents=True)
    shutil.copyfile(args.engine.parent/template, out/template)
    require(digest(args.rcedit) == TOOL, "Unexpected rcedit")
    name = "Harap-Alb — Drumul încercărilor"
    subprocess.run([args.rcedit.resolve(), out/template, "--set-icon", repo/"distributie/Filament.ico",
                    "--set-version-string", "CompanyName", "Filament Studios",
                    "--set-version-string", "FileDescription", name, "--set-version-string", "ProductName", name,
                    "--set-file-version", "1.0.0.0", "--set-product-version", "1.0.0.0"],
                   check=True, timeout=30, creationflags=subprocess.CREATE_NO_WINDOW)

    def run(label, *options):
        log = out/(label+".log")
        env = dict(os.environ, APPDATA=str(out/"profile"), LOCALAPPDATA=str(out/"local"))
        for key in ["APPDATA", "LOCALAPPDATA"]:
            Path(env[key]).mkdir(exist_ok=True)
        cmd = [engine, "--headless", "--audio-driver", "Dummy", "--path", game, "--log-file", log, *options]
        with subprocess.Popen(cmd, cwd=out, env=env, creationflags=subprocess.CREATE_NO_WINDOW) as p:
            print(time.time(), os.getpid(), p.pid, engine, sha, label, flush=True)
            try:
                status = p.wait(timeout=180)
            finally:
                if p.poll() is None:
                    p.kill()
                    p.wait()
            text = log.read_text(encoding="utf8")
            require(not status and text and not re.search("SCRIPT ERROR|ERROR:|Parse Error|resources still in use", text),
                    label+" "+text[-600:])
    run("import", "--import")
    run("startup", "--quit-after", "5")
    tests = sorted((game/"tests").glob("test_*.gd"))
    require("test_score" in [t.stem for t in tests], "Missing voice test")
    for test in tests:
        flag = ["--", "--require-v9"] if test.stem == "test_score" and not args.preview else []
        run(test.stem, "--script", "res://tests/"+test.name, *flag)
    exe = out/"Harap-Alb.exe"
    run("export", "--export-release", "Windows Desktop", exe)
    expected = set((repo/"distributie/runtime.txt").read_text().splitlines())
    for name in files:
        if name.endswith(".ogv"):
            expected.add(name)
        else:
            expected.add(name+".import")
            config = (game/(name+".import")).read_text(encoding="utf8")
            target, = re.findall(r'^path="res://(\.godot/imported/[^"/]+)"', config, re.M)
            expected.add(target)
    inspect(exe, expected)


if __name__ == "__main__":
    main()
