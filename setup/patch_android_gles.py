#!/usr/bin/env python3
"""Patch the pinned Lime checkout for adaptive Android OpenGL ES contexts."""

from pathlib import Path
import subprocess
import sys

TAB = "\t"
NL = "\n"


def lines(*items: str) -> str:
    return NL.join(items) + NL


def find_lime_root() -> Path:
    result = subprocess.run(
        ["haxelib", "path", "lime"],
        check=True,
        capture_output=True,
        text=True,
    )

    # Haxelib versions differ in whether they print a raw path or "-cp <path>".
    for line in result.stdout.splitlines():
        candidate_text = line.strip()
        if candidate_text.startswith("-cp "):
            candidate_text = candidate_text[4:].strip()
        if not candidate_text or candidate_text.startswith("-"):
            continue

        candidate = Path(candidate_text).expanduser()
        for base in (candidate, *candidate.parents):
            if (base / "project" / "Build.xml").is_file():
                return base.resolve()

    # GitHub Actions restores the haxelib repository under the project-local .haxelib.
    # Search the configured repository as a fallback for git-installed libraries.
    config = subprocess.run(
        ["haxelib", "config"],
        check=True,
        capture_output=True,
        text=True,
    )
    roots = [Path(".haxelib"), Path(config.stdout.strip()).expanduser()]
    for root in roots:
        if not root.is_dir():
            continue
        for build_file in root.rglob("Build.xml"):
            lime_root = build_file.parent.parent
            if (
                build_file.parent.name == "project"
                and (lime_root / "src" / "lime").is_dir()
                and (lime_root / "templates" / "android" / "template" / "build.gradle").is_file()
            ):
                return lime_root.resolve()

    raise RuntimeError(
        "Could not locate the installed Lime source. "
        f"haxelib path output was: {result.stdout!r}"
    )


def replace_once(path: Path, old: str, new: str, description: str) -> None:
    content = path.read_text(encoding="utf-8")
    if new in content:
        print(f"[GLES] Already applied: {description}")
        return
    if old not in content:
        raise RuntimeError(f"Unexpected Lime source in {path}: missing anchor for {description}")
    path.write_text(content.replace(old, new, 1), encoding="utf-8")
    print(f"[GLES] Applied: {description}")


def main() -> int:
    lime = find_lime_root()

    replace_once(
        lime / "project/src/graphics/opengl/OpenGL.h",
        lines(
            "#if defined (ANDROID)  || defined (RASPBERRYPI)",
            "",
            "#define LIME_GLES",
            "//#include <GLES3/gl3.h>",
            "//#define __gl2_h_",
            "#include <GLES2/gl2.h>",
            "#include <GLES2/gl2ext.h>",
        ),
        lines(
            "#if defined (ANDROID)",
            "",
            "#define LIME_GLES",
            "#define LIME_GLES3_API",
            "#include <GLES3/gl32.h>",
            "#include <GLES3/gl3ext.h>",
            "",
            "#elif defined (RASPBERRYPI)",
            "",
            "#define LIME_GLES",
            "//#include <GLES3/gl3.h>",
            "//#define __gl2_h_",
            "#include <GLES2/gl2.h>",
            "#include <GLES2/gl2ext.h>",
        ),
        "Android GLES 3.2 headers and GLES3 bindings",
    )

    replace_once(
        lime / "project/Build.xml",
        lines(
            TAB * 4 + '<lib name="-lEGL" />',
            TAB * 4 + '<lib name="-lGLESv2" />',
            TAB * 4 + '<lib name="-lGLESv1_CM" />',
        ),
        lines(
            TAB * 4 + '<lib name="-lEGL" />',
            TAB * 4 + '<lib name="-lGLESv3" />',
            TAB * 4 + '<lib name="-lGLESv2" />',
            TAB * 4 + '<lib name="-lGLESv1_CM" />',
        ),
        "Android GLESv3 native link",
    )

    old_context = lines(
        TAB * 3 + "context = SDL_GL_CreateContext (sdlWindow);",
        "",
        TAB * 3 + "if (context && SDL_GL_MakeCurrent (sdlWindow, context) == 0) {",
    )
    new_context = lines(
        "#if defined (ANDROID)",
        TAB * 3 + "bool contextIsCurrent = false;",
        TAB * 3 + "const int contextVersions[][2] = {",
        TAB * 4 + "{ 3, 2 },",
        TAB * 4 + "{ 3, 1 },",
        TAB * 4 + "{ 3, 0 },",
        TAB * 4 + "{ 2, 0 }",
        TAB * 3 + "};",
        "",
        TAB * 3 + "for (unsigned int versionIndex = 0;",
        TAB * 4 + "versionIndex < sizeof (contextVersions) / sizeof (contextVersions[0]);",
        TAB * 4 + "++versionIndex) {",
        "",
        TAB * 4 + "SDL_GL_SetAttribute (SDL_GL_CONTEXT_PROFILE_MASK, SDL_GL_CONTEXT_PROFILE_ES);",
        TAB * 4 + "SDL_GL_SetAttribute (SDL_GL_CONTEXT_MAJOR_VERSION, contextVersions[versionIndex][0]);",
        TAB * 4 + "SDL_GL_SetAttribute (SDL_GL_CONTEXT_MINOR_VERSION, contextVersions[versionIndex][1]);",
        "",
        TAB * 4 + "context = SDL_GL_CreateContext (sdlWindow);",
        "",
        TAB * 4 + "if (context && SDL_GL_MakeCurrent (sdlWindow, context) == 0) {",
        TAB * 5 + "contextIsCurrent = true;",
        TAB * 5 + "break;",
        TAB * 4 + "}",
        "",
        TAB * 4 + "if (context) {",
        TAB * 5 + "SDL_GL_DeleteContext (context);",
        TAB * 5 + "context = NULL;",
        TAB * 4 + "}",
        TAB * 3 + "}",
        "#else",
        TAB * 3 + "context = SDL_GL_CreateContext (sdlWindow);",
        TAB * 3 + "bool contextIsCurrent = context && SDL_GL_MakeCurrent (sdlWindow, context) == 0;",
        "#endif",
        "",
        TAB * 3 + "if (context && contextIsCurrent) {",
    )
    replace_once(
        lime / "project/src/backend/sdl/SDLWindow.cpp",
        old_context,
        new_context,
        "Android GLES 3.2 -> 3.1 -> 3.0 -> 2.0 context fallback",
    )

    # Older runs inserted printf diagnostics here, which only reached Android Logcat.
    # Remove that block from cached Lime checkouts as well as fresh ones.
    diagnostic_block = lines(
        TAB * 4 + "const char* glVersion = (const char*)glGetString (GL_VERSION);",
        TAB * 4 + "const char* glRenderer = (const char*)glGetString (GL_RENDERER);",
        TAB * 4 + r'printf (\"[Lime] Android GL_VERSION: %s | GL_RENDERER: %s\\n\",',
        TAB * 5 + 'glVersion ? glVersion : "unknown",',
        TAB * 5 + 'glRenderer ? glRenderer : "unknown");',
    )
    diagnostics_path = lime / "project/src/backend/sdl/SDLWindow.cpp"
    diagnostics_content = diagnostics_path.read_text(encoding="utf-8")
    if diagnostic_block in diagnostics_content:
        diagnostics_path.write_text(diagnostics_content.replace(diagnostic_block, "", 1), encoding="utf-8")
        print("[GLES] Removed Android GL diagnostics from Logcat")
    else:
        print("[GLES] No old Logcat diagnostics found")


    old_cleanup = lines(
        TAB * 3 + "} else {",
        "",
        TAB * 4 + "SDL_GL_DeleteContext (context);",
        TAB * 4 + "context = NULL;",
        "",
        TAB * 3 + "}",
        "",
        TAB * 2 + "}",
        "",
        TAB * 2 + "if (!context) {",
    )
    new_cleanup = lines(
        TAB * 3 + "} else {",
        "",
        TAB * 4 + "if (context) {",
        TAB * 5 + "SDL_GL_DeleteContext (context);",
        TAB * 4 + "}",
        TAB * 4 + "context = NULL;",
        "",
        TAB * 3 + "}",
        "",
        TAB * 2 + "}",
        "",
        TAB * 2 + "if (!context) {",
    )
    replace_once(
        lime / "project/src/backend/sdl/SDLWindow.cpp",
        old_cleanup,
        new_cleanup,
        "Safe cleanup after all Android context attempts fail",
    )

    print("[GLES] Android Lime patch is ready.")
    return 0


if __name__ == "__main__":
    try:
        raise SystemExit(main())
    except Exception as error:
        print(f"[GLES] ERROR: {error}", file=sys.stderr)
        raise SystemExit(1)
