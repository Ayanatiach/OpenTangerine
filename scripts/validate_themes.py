#!/usr/bin/env python3
"""Validate OpenTangerine theme packs (Themes/*.otheme).

Usage:
    python3 scripts/validate_themes.py
    python3 scripts/validate_themes.py --themes-dir path/to/Themes
    python3 scripts/validate_themes.py --compare-builtins DIR

Requires the jsonschema package:  python3 -m pip install jsonschema

Every entry of the themes directory whose name ends in ".otheme" is checked:
folder and file layout (theme packs are data only), theme.json size, encoding
and schema (Themes/schema/otheme-v1.schema.json), unique ids, reserved ids for
the built-in themes, preview.png and onAccent contrast (warning only).

--compare-builtins DIR takes a folder written by
`OpenTangerine --export-builtin-themes DIR` and checks that every exported
<slug>.otheme/theme.json equals Themes/<slug>.otheme/theme.json (ignoring the
top-level "$schema" key).

Exit status: 0 when no errors, 1 on any error, 2 when jsonschema is missing.
"""

import argparse
import json
import os
import struct
import sys
from pathlib import Path

try:
    from jsonschema import Draft202012Validator
except ImportError:
    print("Install it with: python3 -m pip install jsonschema")
    sys.exit(2)

REPO_ROOT = Path(__file__).resolve().parent.parent
SCHEMA_PATH = Path("schema") / "otheme-v1.schema.json"

MAX_MANIFEST_BYTES = 64 * 1024  # ThemeRegistry.maxManifestBytes
MAX_PREVIEW_BYTES = 1024 * 1024
MAX_PREVIEW_DIMENSION = 1024
ALLOWED_FILES = {"theme.json", "preview.png", "README.md", "LICENSE", "LICENSE.md", "LICENSE.txt"}
IGNORED_FILES = {".DS_Store"}
RESERVED_PREFIX = "io.github.ayanatiach."
BUILTIN_SLUGS = ["tangerine", "liquid-glass", "cyber-cyan", "neon-violet", "emerald-mint", "solar-gold", "monochrome"]
MIN_ON_ACCENT_CONTRAST = 3.0  # ThemeColor.minimumOnAccentContrast
PNG_SIGNATURE = b"\x89PNG\r\n\x1a\n"


def json_path(error):
    path = "$"
    for part in error.absolute_path:
        path += f"[{part}]" if isinstance(part, int) else f".{part}"
    return path


def luminance(hex_color):
    """WCAG relative luminance, same formula as ThemeColor.relativeLuminance."""
    digits = hex_color[1:7]
    channels = [int(digits[i:i + 2], 16) / 255 for i in (0, 2, 4)]
    r, g, b = [c / 12.92 if c <= 0.03928 else ((c + 0.055) / 1.055) ** 2.4 for c in channels]
    return 0.2126 * r + 0.7152 * g + 0.0722 * b


def contrast(first, second):
    a, b = luminance(first), luminance(second)
    return (max(a, b) + 0.05) / (min(a, b) + 0.05)


def is_hex_color(value):
    return (
        isinstance(value, str)
        and len(value) in (7, 9)
        and value.startswith("#")
        and all(c in "0123456789abcdefABCDEF" for c in value[1:])
    )


def check_layout(pack, problems):
    """Directory and file layout. Returns False when the pack cannot be read further."""
    if pack.is_symlink():
        problems.append("is a symlink; theme packs must be real folders")
        return False
    if not pack.is_dir():
        problems.append("is not a folder")
        return False
    for current, dirs, files in os.walk(pack, followlinks=False):
        current_path = Path(current)
        for name in dirs + files:
            full = current_path / name
            rel = full.relative_to(pack).as_posix()
            # Finder writes .DS_Store into any folder you open; it's ignored by git and by the app.
            if name in IGNORED_FILES and full.is_file() and not full.is_symlink():
                continue
            if full.is_symlink():
                problems.append(f"{rel} is a symlink; symlinks are not allowed in theme packs")
            elif full.is_dir():
                problems.append(f"{rel}/ is a folder; theme packs are data only (allowed files: {', '.join(sorted(ALLOWED_FILES))})")
            elif current_path != pack or name not in ALLOWED_FILES:
                problems.append(f"{rel} is not allowed; theme packs are data only (allowed files: {', '.join(sorted(ALLOWED_FILES))})")
    return True


def load_manifest(pack, problems):
    manifest = pack / "theme.json"
    if manifest.is_symlink() or not manifest.is_file():
        problems.append("theme.json is missing")
        return None
    size = manifest.stat().st_size
    if size > MAX_MANIFEST_BYTES:
        problems.append(f"theme.json is {size} bytes; the limit is {MAX_MANIFEST_BYTES} (64 KB)")
        return None
    try:
        text = manifest.read_bytes().decode("utf-8")
    except UnicodeDecodeError as exc:
        problems.append(f"theme.json is not valid UTF-8: {exc}")
        return None
    try:
        data = json.loads(text)
    except json.JSONDecodeError as exc:
        problems.append(f"theme.json is not valid JSON: {exc}")
        return None
    if not isinstance(data, dict):
        problems.append("theme.json must contain a JSON object")
        return None
    return data


def check_preview(pack, problems):
    preview = pack / "preview.png"
    if preview.is_symlink() or not preview.is_file():
        return
    size = preview.stat().st_size
    if size > MAX_PREVIEW_BYTES:
        problems.append(f"preview.png is {size} bytes; the limit is {MAX_PREVIEW_BYTES} (1 MB)")
    with preview.open("rb") as handle:
        header = handle.read(24)
    if len(header) < 24 or header[:8] != PNG_SIGNATURE or header[12:16] != b"IHDR":
        problems.append("preview.png is not a valid PNG file")
        return
    width, height = struct.unpack(">II", header[16:24])
    if width > MAX_PREVIEW_DIMENSION or height > MAX_PREVIEW_DIMENSION:
        problems.append(f"preview.png is {width}x{height}; the maximum is {MAX_PREVIEW_DIMENSION}x{MAX_PREVIEW_DIMENSION}")


def diff_json(left, right, path="$"):
    """Yield (path, description) for every difference between two parsed JSON values."""
    if isinstance(left, dict) and isinstance(right, dict):
        for key in sorted(set(left) | set(right)):
            child = f"{path}.{key}"
            if key not in right:
                yield child, f"only in exported theme ({json.dumps(left[key])})"
            elif key not in left:
                yield child, f"only in Themes/ ({json.dumps(right[key])})"
            else:
                yield from diff_json(left[key], right[key], child)
    elif isinstance(left, list) and isinstance(right, list) and len(left) == len(right):
        for index, (a, b) in enumerate(zip(left, right)):
            yield from diff_json(a, b, f"{path}[{index}]")
    elif left != right or type(left) is not type(right):
        yield path, f"exported {json.dumps(left)} but Themes/ has {json.dumps(right)}"


def main():
    parser = argparse.ArgumentParser(description="Validate OpenTangerine theme packs.")
    parser.add_argument("--themes-dir", type=Path, default=REPO_ROOT / "Themes",
                        help="folder that holds the .otheme packs (default: Themes/ in the repo)")
    parser.add_argument("--compare-builtins", type=Path, metavar="DIR",
                        help="folder written by OpenTangerine --export-builtin-themes; must match Themes/")
    args = parser.parse_args()

    themes_dir = args.themes_dir
    if not themes_dir.is_dir():
        print(f"✗ themes folder not found: {themes_dir}")
        return 1

    schema_file = themes_dir / SCHEMA_PATH
    if not schema_file.is_file():
        schema_file = REPO_ROOT / "Themes" / SCHEMA_PATH
    try:
        schema = json.loads(schema_file.read_text(encoding="utf-8"))
        Draft202012Validator.check_schema(schema)
    except (OSError, ValueError) as exc:
        print(f"✗ cannot load schema {schema_file}: {exc}")
        return 1
    validator = Draft202012Validator(schema)

    errors = 0
    packs = sorted(
        (entry for entry in themes_dir.iterdir() if entry.name.lower().endswith(".otheme")),
        key=lambda entry: entry.name,
    )
    ids = {}

    def report(folder, message, warning=False):
        nonlocal errors
        label = "warning: " if warning else ""
        print(f"{folder}: {label}{message}")
        if not warning:
            errors += 1

    for pack in packs:
        folder = pack.name
        slug = folder[: -len(".otheme")]
        problems = []
        readable = check_layout(pack, problems)
        for problem in problems:
            report(folder, problem)
        if not readable:
            continue

        problems = []
        data = load_manifest(pack, problems)
        for problem in problems:
            report(folder, problem)

        problems = []
        check_preview(pack, problems)
        for problem in problems:
            report(folder, problem)

        if data is None:
            continue

        for error in sorted(validator.iter_errors(data), key=lambda e: [str(p) for p in e.absolute_path]):
            report(folder, f"{json_path(error)}: {error.message}")

        pack_id = data.get("id")
        if isinstance(pack_id, str):
            if pack_id in ids:
                report(folder, f"$.id: id {pack_id} is already used by {ids[pack_id]}")
            else:
                ids[pack_id] = folder
            expected = RESERVED_PREFIX + slug
            if slug in BUILTIN_SLUGS:
                if pack_id != expected:
                    report(folder, f"$.id: built-in folder {folder} must have id {expected}")
            elif pack_id.startswith(RESERVED_PREFIX):
                report(folder, f"$.id: ids starting with {RESERVED_PREFIX} are reserved for built-in themes")

        colors = data.get("colors")
        if isinstance(colors, dict):
            accent, on_accent = colors.get("accent"), colors.get("onAccent")
            if is_hex_color(accent) and is_hex_color(on_accent):
                ratio = contrast(on_accent, accent)
                if ratio < MIN_ON_ACCENT_CONTRAST:
                    report(folder,
                           f"$.colors.onAccent: contrast {ratio:.2f} against accent is below "
                           f"{MIN_ON_ACCENT_CONTRAST:.1f}; the app will ignore it and use white or black",
                           warning=True)

    if args.compare_builtins is not None:
        exported_root = args.compare_builtins
        if not exported_root.is_dir():
            report(str(exported_root), "export folder not found")
        else:
            exported = sorted(e.name for e in exported_root.iterdir() if e.name.endswith(".otheme"))
            for slug in BUILTIN_SLUGS:
                if f"{slug}.otheme" not in exported:
                    report(f"{slug}.otheme", "built-in theme missing from the app export")
            for folder in exported:
                local_file = themes_dir / folder / "theme.json"
                if not (themes_dir / folder).is_dir() or not local_file.is_file():
                    report(folder, f"exported by the app but missing from {themes_dir}")
                    continue
                try:
                    exported_data = json.loads((exported_root / folder / "theme.json").read_text(encoding="utf-8"))
                    local_data = json.loads(local_file.read_text(encoding="utf-8"))
                except (OSError, ValueError) as exc:
                    report(folder, f"cannot compare: {exc}")
                    continue
                if isinstance(exported_data, dict):
                    exported_data.pop("$schema", None)
                if isinstance(local_data, dict):
                    local_data.pop("$schema", None)
                for path, description in diff_json(exported_data, local_data):
                    report(folder, f"{path}: {description}")

    if errors:
        print(f"✗ {errors} error{'s' if errors != 1 else ''} in {len(packs)} theme packs")
        return 1
    print(f"✓ {len(packs)} theme packs valid")
    return 0


if __name__ == "__main__":
    sys.exit(main())
