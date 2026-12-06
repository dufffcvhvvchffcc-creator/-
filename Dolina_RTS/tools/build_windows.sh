#!/usr/bin/env bash
# Build the Windows ZIP from the existing project using Godot 4.7.2 on Linux.
set -euo pipefail
project="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
out="${1:-$PWD/dist}"
mkdir -p "$out"
out="$(cd "$out" && pwd)"
godot="${GODOT:-godot}"
version="$(tr -d '[:space:]' < "$project/VERSION")"
engine=4.7.2
[[ "$("$godot" --version)" == "$engine".* ]] || { echo "Expected Godot $engine" >&2; exit 1; }
template="${XDG_DATA_HOME:-$HOME/.local/share}/godot/export_templates/$engine.stable/windows_release_x86_64.exe"
if [[ ! -s "$template" ]]; then
  python3 "$project/tools/fetch_windows_template.py" "$engine" "$template"
fi
work="$(mktemp -d)"
trap 'rm -rf "$work"' EXIT
"$godot" --headless --path "$project" --editor --import --quit
"$godot" --headless --path "$project" --script res://tests/playtest.gd > "$work/TEST-RESULTS.txt"
"$godot" --headless --path "$project" --export-release "Windows Desktop" "$work/Dolina.exe"
for f in LICENSE COPYRIGHT; do
  curl -fsSL --retry 2 "https://raw.githubusercontent.com/godotengine/godot/$engine-stable/$f.txt" -o "$work/GODOT-$f.txt"
done
cp "$project/START.txt" "$work/"
python3 - "$project" "$work" "$out/Dolina_RTS_Windows_v$version.zip" <<'PY'
from pathlib import Path
import sys, zipfile
project, work, dest = map(Path, sys.argv[1:])
with zipfile.ZipFile(dest, "w", zipfile.ZIP_DEFLATED, compresslevel=5) as z:
    for file in sorted(work.iterdir()):
        z.write(file, file.name)
    for file in sorted(project.rglob("*")):
        rel = file.relative_to(project)
        if file.is_file() and set(rel.parts).isdisjoint({".godot", ".git", "dist", "__pycache__"}):
            z.write(file, "Source/" + rel.as_posix())
with zipfile.ZipFile(dest) as z:
    if z.testzip() is not None:
        raise RuntimeError("ZIP integrity failure")
print(dest)
PY
