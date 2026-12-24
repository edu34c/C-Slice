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

flixel_path = matches[0]
flixel_content = flixel_path.read_text(encoding="utf-8")

marker = "[CAMERA-TRACE] invalid camera removal"
if marker not in flixel_content:
    pattern = re.compile(
        r'(?P<indent>^[ \t]*)else[ \t]*\n(?P=indent)\{[ \t]*\n'
        r'(?P=indent)[ \t]*FlxG\.log\.warn\("FlxG\.cameras\.remove\(\): '
        r'The camera you attempted to remove is not a part of the game\."\);',
        re.MULTILINE,
    )

    def replace_invalid_removal(match):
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

    patched, count = pattern.subn(replace_invalid_removal, flixel_content, count=1)
    if count != 1:
        raise SystemExit(
            "ERROR: Flixel's expected CameraFrontEnd.remove() warning block was not found. "
            "No dependency file was changed."
        )
    flixel_path.write_text(patched, encoding="utf-8")
    print(f"Installed invalid-removal tracing in {flixel_path}.")
else:
    print(f"Invalid-removal tracing already exists in {flixel_path}.")

source_path = Path("source/backend/MusicBeatState.hx")
if not source_path.is_file():
    raise SystemExit("ERROR: source/backend/MusicBeatState.hx was not found.")

source = source_path.read_text(encoding="utf-8")
source_marker = "[CAMERA-TRACE] caller=MusicBeatState"

if source_marker not in source:
    touch_old = """\t\tif(tpadCam != null)
\t\t{
\t\t\tFlxG.cameras.remove(tpadCam);"""
    touch_new = """\t\tif(tpadCam != null)
\t\t{
\t\t\tFlxG.log.warn("[CAMERA-TRACE] caller=MusicBeatState.removeTouchPad camera=tpadCam id=" + tpadCam.ID + " listIndex=" + FlxG.cameras.list.indexOf(tpadCam) + " cameraCount=" + FlxG.cameras.list.length);
\t\t\tFlxG.cameras.remove(tpadCam);"""

    hitbox_old = """\t\tif(camControls != null)
\t\t{
\t\t\tFlxG.cameras.remove(camControls);"""
    hitbox_new = """\t\tif(camControls != null)
\t\t{
\t\t\tFlxG.log.warn("[CAMERA-TRACE] caller=MusicBeatState.removeHitbox camera=camControls id=" + camControls.ID + " listIndex=" + FlxG.cameras.list.indexOf(camControls) + " cameraCount=" + FlxG.cameras.list.length);
\t\t\tFlxG.cameras.remove(camControls);"""

    destroy_old = """\toverride function destroy()
\t{
\t\tremoveTouchPad();
\t\tremoveHitbox();"""
    destroy_new = """\toverride function destroy()
\t{
\t\tFlxG.log.warn("[CAMERA-TRACE] caller=MusicBeatState.destroy touchPadCamera=" + (tpadCam == null ? "null" : Std.string(tpadCam.ID)) + " hitboxCamera=" + (camControls == null ? "null" : Std.string(camControls.ID)) + " cameraCount=" + FlxG.cameras.list.length);
\t\tremoveTouchPad();
\t\tremoveHitbox();"""

    for label, old, new in (
        ("removeTouchPad", touch_old, touch_new),
        ("removeHitbox", hitbox_old, hitbox_new),
        ("destroy", destroy_old, destroy_new),
    ):
        count = source.count(old)
        if count != 1:
            raise SystemExit(
                f"ERROR: expected exactly one {label} insertion point in MusicBeatState.hx, found {count}. "
                "The source file was not changed."
            )
        source = source.replace(old, new, 1)

    source_path.write_text(source, encoding="utf-8")
    print(f"Installed caller-level camera tracing in {source_path}.")
else:
    print(f"Caller-level camera tracing already exists in {source_path}.")


# Trace every direct camera-removal callsite in the engine source. The stack trace
# may be empty in release builds, so source path + line number is recorded here.
callsite_count = 0
for path in Path("source").rglob("*.hx"):
    if path == source_path:
        continue
    text = path.read_text(encoding="utf-8")
    lines = text.splitlines(keepends=True)
    offset = 0
    patched_lines = []
    changed = False
    for line_number, line in enumerate(lines, 1):
        match = re.match(r"^(?P<indent>[ \\t]*)(?P<call>FlxG\\.cameras\\.remove\\((?P<arg>[^;\\n]*)\\);)", line)
        if match:
            indent = match.group("indent")
            call = match.group("call")
            arg = match.group("arg").strip()
            patched_lines.append(
                indent + 'FlxG.log.warn("[CAMERA-CALLSITE] ' + str(path).replace("\\\\", "/")
                + ':' + str(line_number) + ' arg=' + arg.replace('"', '\\\\"')
                + ' camerasBefore=" + FlxG.cameras.list.length);\\n'
            )
            callsite_count += 1
            changed = True
        patched_lines.append(line)
        offset += len(line)
    if changed:
        path.write_text("".join(patched_lines), encoding="utf-8")

print(f"Installed source callsite tracing for {callsite_count} camera-removal calls.")

print("Precise camera-removal diagnostics installed successfully.")
