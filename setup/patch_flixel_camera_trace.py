from pathlib import Path
import re
import sys

root = Path(".haxelib")
if not root.is_dir():
    raise SystemExit("ERROR: .haxelib was not found; Flixel camera tracing was not installed.")

matches = [
    path for path in root.rglob("CameraFrontEnd.hx")
    if path.as_posix().endswith("/flixel/system/frontEnds/CameraFrontEnd.hx")
]

if len(matches) != 1:
    raise SystemExit(
        "ERROR: expected exactly one Flixel CameraFrontEnd.hx, "
        f"found {len(matches)}: {[str(path) for path in matches]}"
    )

path = matches[0]
content = path.read_text(encoding="utf-8")

marker = "[CAMERA-TRACE] invalid camera removal"
if marker in content:
    print(f"Camera removal tracing is already installed in {path}.")
    sys.exit(0)

pattern = re.compile(
    r'(?P<indent>^[ \t]*)else[ \t]*\n(?P=indent)\{[ \t]*\n'
    r'(?P=indent)[ \t]*FlxG\.log\.warn\("FlxG\.cameras\.remove\(\): '
    r'The camera you attempted to remove is not a part of the game\."\);',
    re.MULTILINE,
)

def replace(match):
    indent = match.group("indent")
    return (
        f"{indent}else\n"
        f"{indent}{{\n"
        f'{indent}\tFlxG.log.warn("[CAMERA-TRACE] invalid camera removal");\n'
        f'{indent}\tFlxG.log.warn("[CAMERA-TRACE] cameraClass=" + '
        f'(Camera == null ? "null" : Type.getClassName(Type.getClass(Camera))) + '
        f'" cameraID=" + (Camera == null ? "null" : Std.string(Camera.ID)));\n'
        f'{indent}\tFlxG.log.warn("[CAMERA-TRACE] listIndex=" + index + '
        f'" cameraCount=" + list.length);\n'
        f'{indent}\tFlxG.log.warn("[CAMERA-TRACE] state=" + '
        f'(FlxG.state == null ? "null" : Type.getClassName(Type.getClass(FlxG.state))));\n'
        f'{indent}\tFlxG.log.warn("[CAMERA-TRACE] stack:\\n" + '
        f'haxe.CallStack.toString(haxe.CallStack.callStack()));\n'
        f'{indent}\tFlxG.log.warn("FlxG.cameras.remove(): The camera you attempted to remove is not a part of the game.");'
    )

patched, count = pattern.subn(replace, content, count=1)
if count != 1:
    raise SystemExit(
        "ERROR: Flixel's expected CameraFrontEnd.remove() warning block was not found. "
        "No dependency file was changed."
    )

path.write_text(patched, encoding="utf-8")
print(f"Installed precise camera-removal diagnostics in {path}.")
