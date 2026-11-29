"""Build a local Windows x64 folder with split Godot 4.8.beta3 content.

Only run with media you have the right to use. Outputs are never uploaded.
"""
import argparse
import contextlib
from dataclasses import dataclass
import hashlib
import json
import os
from pathlib import Path
import shutil
import struct
import subprocess
import tempfile

from check_local_assets import missing

HERE = Path(__file__).resolve().parents[1]
TITLE = "\u9752\u7483\u6740Godot"
VERSION = "0.1.0.62"
MAGIC, FORMAT, FLAGS = b"GDPC", 4, 2
HEADER = struct.Struct("<4sIIIIIQQ64s")
DIRECTORY = struct.Struct("<QQ16sI")
NATIVE = Path("assets/local/original_pc/spine36")
BRIDGE = ("pc_spine36.gdextension", "qingli_spine36_events_064.dll")
SKIP_NATIVE = {".dll", ".gdextension", ".tmp"}

PRESET = '''[preset.0]

name="Windows local"
platform="Windows Desktop"
runnable=true
advanced_options=false
export_filter="all_resources"
include_filter="assets/local/*"
exclude_filter="tests/*,tools/*,*.dll,*.gdextension,*.tmp"
export_path=""
script_export_mode=0
encrypt_pck=false
encrypt_directory=false

[preset.0.options]

custom_template/debug=""
custom_template/release={template}
binary_format/architecture="x86_64"
binary_format/embed_pck=false
application/modify_resources=false
'''

@dataclass(frozen=True)
class Entry:
    path: str
    file: Path
    start: int
    count: int
    md5: bytes = b""

def read_pack(pck):
    result = {}
    with pck.open("rb") as f:
        magic, fmt, major, minor, patch, flags, base, directory, _ = HEADER.unpack(f.read(HEADER.size))
        if (magic, fmt, major, minor, flags) != (MAGIC, FORMAT, 4, 8, FLAGS):
            raise ValueError("Expected a plain Godot 4.8 PCK v4")
        end = pck.stat().st_size
        if not HEADER.size <= base <= directory <= end - 4:
            raise ValueError("Invalid PCK bounds")
        f.seek(directory)
        count, = struct.unpack("<I", f.read(4))
        if not 0 < count < 250_000:
            raise ValueError("Invalid record count")
        for _ in range(count):
            width, = struct.unpack("<I", f.read(4))
            if not 0 < width <= 4096:
                raise ValueError("Invalid resource path length")
            path = f.read(width).rstrip(b"\0").decode("utf-8").removeprefix("res://")
            offset, size, digest, row_flags = DIRECTORY.unpack(f.read(DIRECTORY.size))
            if (row_flags or not path or path in result or path.startswith(("/", "\\")) or
                    "\\" in path or ".." in path.split("/") or base + offset + size > directory):
                raise ValueError(f"Unsupported PCK record: {path}")
            result[path] = Entry(path, pck, base + offset, size, digest)
    return patch, result

def padding(f, alignment):
    f.write(b"\0" * (-f.tell() % alignment))

def write_pack(target, patch, entries, one_input):
    saved = []
    with target.open("xb") as out, one_input.open("rb") as original:
        out.write(b"\0" * HEADER.size)
        padding(out, 32)
        base = out.tell()
        for item in sorted(entries.values(), key=lambda x: x.path.encode("utf-8")):
            pos = out.tell()
            source = contextlib.nullcontext(original) if item.file == one_input else item.file.open("rb")
            with source as stream:
                stream.seek(item.start)
                left = item.count
                md5 = hashlib.md5()
                while left:
                    data = stream.read(min(left, 1024 * 1024))
                    if not data:
                        raise ValueError(f"Short read: {item.path}")
                    left -= len(data)
                    md5.update(data)
                    out.write(data)
            digest = md5.digest()
            if item.md5 and item.md5 != digest:
                raise ValueError(f"PCK data mismatch: {item.path}")
            saved.append((item.path.encode("utf-8"), pos - base, item.count, digest))
            padding(out, 32)
        directory = out.tell()
        out.write(struct.pack("<I", len(saved)))
        for name, offset, size, digest in saved:
            width = len(name) + (-len(name) % 4)
            out.write(struct.pack("<I", width))
            out.write(name.ljust(width, b"\0"))
            out.write(DIRECTORY.pack(offset, size, digest, 0))
        out.seek(0)
        out.write(HEADER.pack(MAGIC, FORMAT, 4, 8, patch, FLAGS, base, directory, b"\0" * 64))

def split_pack(exported, project, output):
    patch, whole = read_pack(exported)
    asset, core = {}, {}
    for path, data in whole.items():
        if (path == ".godot/extension_list.cfg" or Path(path).suffix.lower() in SKIP_NATIVE
                or path.endswith(".gdextension.uid") or Path(path).name.startswith("~")):
            continue
        is_content = path.startswith("assets/local/") or (
            path.startswith(".godot/imported/") and not path.rsplit("/", 1)[-1].startswith("qingli-app.png-"))
        (asset if is_content else core)[path] = data
    if "project.binary" not in core or "developer/boot.tscn" not in core:
        raise ValueError("Missing exported project or bootstrap")
    # Godot normally exports only the imported form of media. Some game adapters
    # intentionally use FileAccess/Image/ZIPReader by the original filename.
    for f in (project / "assets/local").rglob("*"):
        if (not f.is_file() or f.suffix.lower() in (SKIP_NATIVE | {".import", ".uid"})
                or f.name.startswith((".", "~"))):
            continue
        name = f.relative_to(project).as_posix()
        asset.setdefault(name, Entry(name, f, 0, f.stat().st_size))
    if "assets/local/original_pc/front/lobby/t186-hall.jpg.import" not in asset:
        raise ValueError("Missing imported retail front asset")
    write_pack(output / (TITLE + ".pck"), patch, core, exported)
    write_pack(output / "assets/game-assets.pck", patch, asset, exported)
    return {"core_files": len(core), "asset_files": len(asset)}

def run(args, log, env):
    with log.open("xb") as f:
        result = subprocess.run([str(i) for i in args], stdout=f, stderr=subprocess.STDOUT, env=env)
    lines = log.read_bytes().splitlines()
    hard = [x for x in lines if b"SCRIPT ERROR:" in x or b"Parse Error" in x or x.startswith(b"ERROR:")]
    if result.returncode or hard:
        raise RuntimeError(f"Command did not pass: {args[0]} (see {log})")

def sha256(path):
    digest = hashlib.sha256()
    with path.open("rb") as f:
        for chunk in iter(lambda: f.read(1024*1024), b""):
            digest.update(chunk)
    return digest.hexdigest()

def build(a):
    engine, template, rcedit, project, output = map(
        Path.resolve, (a.engine, a.template, a.rcedit, a.project, a.output))
    if not (project / "project.godot").is_file() or output.exists() or output.is_relative_to(project):
        raise ValueError("Source project or new output path is invalid")
    if not all(x.is_file() for x in (engine, template, rcedit)):
        raise ValueError("Pinned Godot binary, Windows template and rcedit are required")
    if not all((a.godot_notices / name).is_file() for name in ("LICENSE.txt", "COPYRIGHT.txt")):
        raise ValueError("Godot license and component notices are required")
    if missing(project / "assets/local"):
        raise ValueError("Missing expected local media; run check_local_assets.py")
    if a.work:
        work = a.work.resolve()
        work.mkdir(parents=True, exist_ok=False)
    else:
        work = Path(tempfile.mkdtemp(prefix="qingli-win-"))
    print("Build work:", work, flush=True)
    logdir = work / "logs"
    logdir.mkdir()
    env = dict(os.environ)
    for key in ("APPDATA", "LOCALAPPDATA"):
        (work / key).mkdir()
        env[key] = str(work / key)
    if a.prepared_project:
        stage = project
    else:
        stage = work / "project"
        shutil.copytree(project, stage, ignore=shutil.ignore_patterns(".godot", "__pycache__"))
    preset = stage / "export_presets.cfg"
    if preset.exists():
        (work / "export-presets.before.cfg").write_bytes(preset.read_bytes())
        if a.prepared_project:
            raise ValueError("Prepared project must not contain a preset; original not modified")
    preset.write_text(PRESET.format(template=json.dumps(template.as_posix())), encoding="utf-8")
    exported = work / "godot-original.pck"
    run([engine, "--headless", "--editor", "--path", stage, "--import"], logdir / "import.log", env)
    run([engine, "--headless", "--path", stage, "--export-pack", "Windows local", exported],
        logdir / "export.log", env)
    output.mkdir()
    (output / "assets").mkdir()
    (output / "mods").mkdir()
    (output / "licenses").mkdir()
    info = split_pack(exported, stage, output)
    native = output / "bin/native"
    native.mkdir(parents=True)
    for name in BRIDGE:
        shutil.copyfile(stage / NATIVE / name, native / name)
    exe = output / (TITLE + ".exe")
    shutil.copyfile(template, exe)
    run([rcedit, exe, "--set-icon", stage / "branding/qingli-app.ico",
         "--set-version-string", "ProductName", TITLE, "--set-version-string", "FileDescription", TITLE,
         "--set-version-string", "OriginalFilename", exe.name, "--set-version-string", "InternalName", TITLE,
         "--set-file-version", VERSION, "--set-product-version", VERSION], logdir / "branding.log", env)
    shutil.copyfile(HERE / "LICENSE", output / "licenses/Qinglisha-GPLv3.txt")
    for name in ("LICENSE.txt", "COPYRIGHT.txt"):
        shutil.copyfile(a.godot_notices / name, output / ("licenses/Godot-" + name))
    (output / "mods/README.txt").write_text(
        "Reserved for future support. This revision does not discover or load external mods.\n", encoding="utf-8")
    (output / "assets/README.txt").write_text(
        "game-assets.pck is local media for this build. Keep it beside the runtime layout. Do not redistribute without permission.\n",
        encoding="utf-8")
    (output / "README.txt").write_text(
        TITLE + "\n\nWindows x64 / D3D12 / offline local preview.\n"
        "Keep the EXE, adjacent core PCK, assets/game-assets.pck and bin/native together.\n"
        "The native animation bridge uses the Microsoft Visual C++ x64 v14 runtime.\n"
        "Player data: %APPDATA%\\QinglishaGodot. Third-party media is not licensed by the source repository.\n",
        encoding="utf-8")
    info["files"] = {path.relative_to(output).as_posix(): {"bytes": path.stat().st_size, "sha256": sha256(path)}
                     for path in sorted(output.rglob("*")) if path.is_file()}
    (output / "SHA256.json").write_text(json.dumps(info, ensure_ascii=False, indent=2) + "\n", encoding="utf-8")
    print("Built", exe, info["core_files"], "core files,", info["asset_files"], "content files", flush=True)

if __name__ == "__main__":
    p = argparse.ArgumentParser(description=__doc__)
    p.add_argument("--engine", type=Path, required=True, help="Matching Windows Godot editor console executable")
    p.add_argument("--template", type=Path, required=True, help="Official windows_release_x86_64.exe")
    p.add_argument("--rcedit", type=Path, required=True)
    p.add_argument("--project", type=Path, default=HERE / "game")
    p.add_argument("--output", type=Path, required=True, help="Must not already exist")
    p.add_argument("--work", type=Path, help="New directory to retain logs and intermediate pack")
    p.add_argument("--godot-notices", type=Path, required=True, help="Godot source directory containing LICENSE.txt and COPYRIGHT.txt")
    p.add_argument("--prepared-project", action="store_true",
                   help="Use a disposable, already-isolated project; modifies its editor cache and preset")
    build(p.parse_args())
