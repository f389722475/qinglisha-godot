"""Build a local Windows x64 folder with loose Godot 4.8.beta3 content.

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
VERSION = "0.1.0.63"
MAGIC, FORMAT, FLAGS = b"GDPC", 4, 2
HEADER = struct.Struct("<4sIIIIIQQ64s")
DIRECTORY = struct.Struct("<QQ16sI")
NATIVE = Path("assets/local/original_pc/spine36")
BRIDGE = ("pc_spine36.gdextension", "qingli_spine36_events_064.dll")
SKIP_NATIVE = {".dll", ".gdextension", ".tmp"}
# ClientPrefs and VisualLoads are initialized before the launcher scene can mount
# the sparse index. Keep their appearance dependencies in the core pack.
EARLY = {
    "presentation/visual_loads.gd",
    "appearance/pc_skin_catalog.gd",
    "appearance/local_resources.gd",
}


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

def materialize(entry, dest, original):
    dest.parent.mkdir(parents=True, exist_ok=True)
    source = contextlib.nullcontext(original) if entry.file == Path(original.name) else entry.file.open("rb")
    with source as stream, dest.open("xb") as out:
        stream.seek(entry.start)
        left = entry.count
        md5 = hashlib.md5()
        while left:
            data = stream.read(min(left, 4 * 1024 * 1024))
            if not data:
                raise ValueError(f"Short read: {entry.path}")
            out.write(data)
            md5.update(data)
            left -= len(data)
        if entry.md5 and entry.md5 != md5.digest():
            raise ValueError(f"PCK data mismatch: {entry.path}")


def split_pack(exported, project, output):
    patch, whole = read_pack(exported)
    loose, core = {}, {}
    for path, data in whole.items():
        if (path == ".godot/extension_list.cfg" or Path(path).suffix.lower() in SKIP_NATIVE
                or path.endswith(".gdextension.uid") or Path(path).name.startswith("~")):
            continue
        is_media = path.startswith("assets/local/") or (
            path.startswith(".godot/imported/") and not path.rsplit("/", 1)[-1].startswith("qingli-app.png-"))
        is_front = path.startswith(("presentation/", "appearance/")) and path.removesuffix(".uid") not in EARLY
        (loose if is_media or is_front else core)[path] = data
    if not {"project.binary", "developer/boot.tscn", "developer/loose_media.gd", *EARLY} <= core.keys():
        raise ValueError("Missing core project, bootstrap or early autoload dependencies")
    # Keep the original filenames alongside Godot's per-file import sidecars:
    # FileAccess, Image and ZIPReader also open some resources in raw form.
    for f in (project / "assets/local").rglob("*"):
        if (not f.is_file() or f.suffix.lower() in (SKIP_NATIVE | {".import", ".uid"})
                or f.name.startswith((".", "~"))):
            continue
        name = f.relative_to(project).as_posix()
        loose.setdefault(name, Entry(name, f, 0, f.stat().st_size))
    if not {"assets/local/original_pc/front/lobby/t186-hall.jpg.import",
            "presentation/original_pc/front/front_shell.tscn"} <= loose.keys():
        raise ValueError("Missing loose retail scene or imported front asset")
    # Godot resolves the Windows sparse res:// paths relative to the engine root.
    write_pack(output / "qingli-runtime.pck", patch, core, exported)
    with exported.open("rb") as original:
        for key, entry in sorted(loose.items()):
            materialize(entry, output / key, original)
    (output / "assets/resource-layout.txt").write_text(
        "".join(key + "\n" for key in sorted(loose)), encoding="utf-8", newline="\n")
    return {"core_files": len(core), "loose_files": len(loose)}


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
    csc = (a.csc or Path(os.environ.get("WINDIR", r"C:\\Windows")) /
           "Microsoft.NET/Framework64/v4.0.30319/csc.exe").resolve()
    if not csc.is_file():
        raise ValueError("Windows .NET Framework csc.exe is required; pass --csc")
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
    exe = output / "qingli-runtime.exe"
    shutil.copyfile(template, exe)
    run([rcedit, exe, "--set-icon", stage / "branding/qingli-app.ico",
         "--set-version-string", "ProductName", TITLE, "--set-version-string", "FileDescription", TITLE,
         "--set-version-string", "OriginalFilename", exe.name, "--set-version-string", "InternalName", TITLE,
         "--set-file-version", VERSION, "--set-product-version", VERSION], logdir / "branding.log", env)
    launcher = output / (TITLE + ".exe")
    run([csc, "/nologo", "/target:winexe", "/platform:x64", "/optimize+", "/codepage:65001",
         "/reference:System.Windows.Forms.dll", "/win32icon:" + str(stage / "branding/qingli-app.ico"),
         "/out:" + str(launcher), HERE / "tools/windows_launcher.cs"], logdir / "launcher.log", env)
    shutil.copyfile(HERE / "LICENSE", output / "licenses/Qinglisha-GPLv3.txt")
    for name in ("LICENSE.txt", "COPYRIGHT.txt"):
        shutil.copyfile(a.godot_notices / name, output / ("licenses/Godot-" + name))
    (output / "mods/README.txt").write_text(
        "Reserved for future support. This revision does not discover or load external mods.\n", encoding="utf-8")
    shutil.copyfile(HERE / "docs/资源目录.md", output / "assets/README.md")
    (output / "assets/overrides").mkdir()
    (output / "assets/overrides/README.txt").write_text(
        "Place supported images or audio here using the relative path under assets/local. Restart the game.\n",
        encoding="utf-8")
    (output / "README.txt").write_text(
        TITLE + "\n\nWindows x64 / D3D12 / offline local preview.\n"
        "Run the branded launcher, not qingli-runtime.exe. Keep the full directory tree.\n"
        "The resource index is regenerated on launch; it contains no media. See assets/README.md.\n"
        "The native animation bridge uses the Microsoft Visual C++ x64 v14 runtime.\n"
        "Player data: %APPDATA%\\QinglishaGodot. Third-party media is not licensed by the source repository.\n",
        encoding="utf-8")
    info["files"] = {path.relative_to(output).as_posix(): {"bytes": path.stat().st_size, "sha256": sha256(path)}
                     for path in sorted(output.rglob("*")) if path.is_file()}
    (output / "SHA256.json").write_text(json.dumps(info, ensure_ascii=False, indent=2) + "\n", encoding="utf-8")
    print("Built", launcher, info["core_files"], "core files,", info["loose_files"], "loose files", flush=True)

if __name__ == "__main__":
    p = argparse.ArgumentParser(description=__doc__)
    p.add_argument("--engine", type=Path, required=True, help="Matching Windows Godot editor console executable")
    p.add_argument("--template", type=Path, required=True, help="Official windows_release_x86_64.exe")
    p.add_argument("--rcedit", type=Path, required=True)
    p.add_argument("--csc", type=Path, help="Windows .NET Framework csc.exe; defaults to the system x64 compiler")
    p.add_argument("--project", type=Path, default=HERE / "game")
    p.add_argument("--output", type=Path, required=True, help="Must not already exist")
    p.add_argument("--work", type=Path, help="New directory to retain logs and intermediate pack")
    p.add_argument("--godot-notices", type=Path, required=True, help="Godot source directory containing LICENSE.txt and COPYRIGHT.txt")
    p.add_argument("--prepared-project", action="store_true",
                   help="Use a disposable, already-isolated project; modifies its editor cache and preset")
    build(p.parse_args())
