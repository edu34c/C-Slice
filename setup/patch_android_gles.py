#!/usr/bin/env python3
"""Patch the pinned Lime checkout for adaptive Android OpenGL ES contexts."""

from pathlib import Path
import subprocess
import sys

TAB = "\t"
NL = "\n"


def find_lime_root() -> Path:
    result = subprocess.run(
        ["haxelib", "path", "lime"],
        check=True,
        capture_output=True,
        text=True,
    )
    for line in result.stdout.splitlines():
        candidate_text = line.strip()
        if not candidate_text or candidate_text.startswith("-"):
            continue
        candidate = Path(candidate_text).expanduser()
        if candidate.is_dir() and (candidate / "project" / "Build.xml").is_file():
            return candidate.resolve()
    raise RuntimeError("Could not locate the installed Lime source; install Lime first.")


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
        (
            "#if defined (ANDROID)  || defined (RASPBERRYPI)" + NL + NL
            "#define LIME_GLES" + NL
            "//#include <GLES3/gl3.h>" + NL
            "//#define __gl2_h_" + NL
            "#include <GLES2/gl2.h>" + NL
            "#include <GLES2/gl2ext.h>" + NL
        ),
        (
            "#if defined (ANDROID)" + NL + NL
            "#define LIME_GLES" + NL
            "#define LIME_GLES3_API" + NL
            "#include <GLES3/gl32.h>" + NL
            "#include <GLES3/gl3ext.h>" + NL + NL
            "#elif defined (RASPBERRYPI)" + NL + NL
            "#define LIME_GLES" + NL
            "//#include <GLES3/gl3.h>" + NL
            "//#define __gl2_h_" + NL
            "#include <GLES2/gl2.h>" + NL
            "#include <GLES2/gl2ext.h>" + NL
        ),
        "Android GLES 3.2 headers and GLES3 bindings",
    )

    replace_once(
        lime / "project/Build.xml",
        (
            TAB * 4 + '<lib name="-lEGL" />' + NL
            + TAB * 4 + '<lib name="-lGLESv2" />' + NL
            + TAB * 4 + '<lib name="-lGLESv1_CM" />' + NL
        ),
        (
            TAB * 4 + '<lib name="-lEGL" />' + NL
            + TAB * 4 + '<lib name="-lGLESv3" />' + NL
            + TAB * 4 + '<lib name="-lGLESv2" />' + NL
            + TAB * 4 + '<lib name="-lGLESv1_CM" />' + NL
        ),
        "Android GLESv3 native link",
    )

    old_context = (
        TAB * 3 + "context = SDL_GL_CreateContext (sdlWindow);" + NL + NL
        + TAB * 3 + "if (context && SDL_GL_MakeCurrent (sdlWindow, context) == 0) {" + NL
    )
    new_context = (
        "#if defined (ANDROID)" + NL
        + TAB * 3 + "bool contextIsCurrent = false;" + NL
        + TAB * 3 + "const int contextVersions[][2] = {" + NL
        + TAB * 4 + "{ 3, 2 }," + NL
        + TAB * 4 + "{ 3, 1 }," + NL
        + TAB * 4 + "{ 3, 0 }," + NL
        + TAB * 4 + "{ 2, 0 }" + NL
        + TAB * 3 + "};" + NL + NL
        + TAB * 3 + "for (unsigned int versionIndex = 0;" + NL
        + TAB * 4 + "versionIndex < sizeof (contextVersions) / sizeof (contextVersions[0]);" + NL
        + TAB * 4 + "++versionIndex) {" + NL + NL
        + TAB * 4 + "SDL_GL_SetAttribute (SDL_GL_CONTEXT_PROFILE_MASK, SDL_GL_CONTEXT_PROFILE_ES);" + NL
        + TAB * 4 + "SDL_GL_SetAttribute (SDL_GL_CONTEXT_MAJOR_VERSION, contextVersions[versionIndex][0]);" + NL
        + TAB * 4 + "SDL_GL_SetAttribute (SDL_GL_CONTEXT_MINOR_VERSION, contextVersions[versionIndex][1]);" + NL + NL
        + TAB * 4 + "context = SDL_GL_CreateContext (sdlWindow);" + NL + NL
        + TAB * 4 + "if (context && SDL_GL_MakeCurrent (sdlWindow, context) == 0) {" + NL
        + TAB * 5 + "contextIsCurrent = true;" + NL
        + TAB * 5 + "break;" + NL
        + TAB * 4 + "}" + NL + NL
        + TAB * 4 + "if (context) {" + NL
        + TAB * 5 + "SDL_GL_DeleteContext (context);" + NL
        + TAB * 5 + "context = NULL;" + NL
        + TAB * 4 + "}" + NL
        + TAB * 3 + "}" + NL
        + "#else" + NL
        + TAB * 3 + "context = SDL_GL_CreateContext (sdlWindow);" + NL
        + TAB * 3 + "bool contextIsCurrent = context && SDL_GL_MakeCurrent (sdlWindow, context) == 0;" + NL
        + "#endif" + NL + NL
        + TAB * 3 + "if (context && contextIsCurrent) {" + NL
    )
    replace_once(
        lime / "project/src/backend/sdl/SDLWindow.cpp",
        old_context,
        new_context,
        "Android GLES 3.2 -> 3.1 -> 3.0 -> 2.0 context fallback",
    )

    old_diagnostics = (
        TAB * 4 + "OpenGLBindings::Init ();" + NL + NL
        + TAB * 4 + "#ifndef LIME_GLES" + NL
    )
    new_diagnostics = (
        TAB * 4 + "OpenGLBindings::Init ();" + NL + NL
        + "#if defined (ANDROID)" + NL
        + TAB * 4 + "const char* glVersion = (const char*)glGetString (GL_VERSION);" + NL
        + TAB * 4 + "const char* glRenderer = (const char*)glGetString (GL_RENDERER);" + NL
        + TAB * 4 + 'printf ("[Lime] Android GL_VERSION: %s | GL_RENDERER: %s\\n",' + NL
        + TAB * 5 + 'glVersion ? glVersion : "unknown",' + NL
        + TAB * 5 + 'glRenderer ? glRenderer : "unknown");' + NL
        + "#endif" + NL + NL
        + TAB * 4 + "#ifndef LIME_GLES" + NL
    )
    replace_once(
        lime / "project/src/backend/sdl/SDLWindow.cpp",
        old_diagnostics,
        new_diagnostics,
        "Android runtime GL version and renderer diagnostics",
    )

    old_cleanup = (
        TAB * 3 + "} else {" + NL + NL
        + TAB * 4 + "SDL_GL_DeleteContext (context);" + NL
        + TAB * 4 + "context = NULL;" + NL + NL
        + TAB * 3 + "}" + NL + NL
        + TAB * 2 + "}" + NL + NL
        + TAB * 2 + "if (!context) {" + NL
    )
    new_cleanup = (
        TAB * 3 + "} else {" + NL + NL
        + TAB * 4 + "if (context) {" + NL
        + TAB * 5 + "SDL_GL_DeleteContext (context);" + NL
        + TAB * 4 + "}" + NL
        + TAB * 4 + "context = NULL;" + NL + NL
        + TAB * 3 + "}" + NL + NL
        + TAB * 2 + "}" + NL + NL
        + TAB * 2 + "if (!context) {" + NL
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
