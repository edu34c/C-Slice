#!/usr/bin/env python3
"""Apply the Android GLES 3.2 + backward-compatible context patch to the pinned Lime checkout."""

from pathlib import Path
import subprocess
import sys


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
    raise RuntimeError(
        "Could not locate the installed Lime source. Run 'haxelib git lime ...' first."
    )


def replace_once(path: Path, old: str, new: str, description: str) -> bool:
    content = path.read_text(encoding="utf-8")
    if new in content:
        print(f"[GLES] Already applied: {description}")
        return False
    if old not in content:
        raise RuntimeError(
            f"Unexpected Lime source in {path}: could not find patch anchor for {description}"
        )
    path.write_text(content.replace(old, new, 1), encoding="utf-8")
    print(f"[GLES] Applied: {description}")
    return True


def main() -> int:
    lime = find_lime_root()

    # Compile the Android bindings against the NDK's complete GLES 3.2 API.
    replace_once(
        lime / "project/src/graphics/opengl/OpenGL.h",
        """#if defined (ANDROID)  || defined (RASPBERRYPI)

#define LIME_GLES
//#include <GLES3/gl3.h>
//#define __gl2_h_
#include <GLES2/gl2.h>
#include <GLES2/gl2ext.h>
""",
        """#if defined (ANDROID)

#define LIME_GLES
#define LIME_GLES3_API
#include <GLES3/gl32.h>
#include <GLES3/gl3ext.h>

#elif defined (RASPBERRYPI)

#define LIME_GLES
//#include <GLES3/gl3.h>
//#define __gl2_h_
#include <GLES2/gl2.h>
#include <GLES2/gl2ext.h>
""",
        "Android GLES 3.2 headers and GLES3 bindings",
    )

    # Link the NDK GLES 3.x entry points while retaining GLES2 for the fallback path.
    replace_once(
        lime / "project/Build.xml",
        """\t\t\t\t<lib name="-lEGL" />
\t\t\t\t<lib name="-lGLESv2" />
\t\t\t\t<lib name="-lGLESv1_CM" />
""",
        """\t\t\t\t<lib name="-lEGL" />
\t\t\t\t<lib name="-lGLESv3" />
\t\t\t\t<lib name="-lGLESv2" />
\t\t\t\t<lib name="-lGLESv1_CM" />
""",
        "Android GLESv3 native link",
    )

    # Ask SDL/EGL for the newest supported context, descending safely to GLES2.
    replace_once(
        lime / "project/src/backend/sdl/SDLWindow.cpp",
        """\t\t\tcontext = SDL_GL_CreateContext (sdlWindow);

\t\t\tif (context && SDL_GL_MakeCurrent (sdlWindow, context) == 0) {
""",
        """#if defined (ANDROID)
\t\t\tbool contextIsCurrent = false;
\t\t\tconst int contextVersions[][2] = {
\t\t\t\t{ 3, 2 },
\t\t\t\t{ 3, 1 },
\t\t\t\t{ 3, 0 },
\t\t\t\t{ 2, 0 }
\t\t\t};

\t\t\tfor (unsigned int versionIndex = 0;
\t\t\t\tversionIndex < sizeof (contextVersions) / sizeof (contextVersions[0]);
\t\t\t\t++versionIndex) {

\t\t\t\tSDL_GL_SetAttribute (SDL_GL_CONTEXT_PROFILE_MASK, SDL_GL_CONTEXT_PROFILE_ES);
\t\t\t\tSDL_GL_SetAttribute (SDL_GL_CONTEXT_MAJOR_VERSION, contextVersions[versionIndex][0]);
\t\t\t\tSDL_GL_SetAttribute (SDL_GL_CONTEXT_MINOR_VERSION, contextVersions[versionIndex][1]);

\t\t\t\tcontext = SDL_GL_CreateContext (sdlWindow);

\t\t\t\tif (context && SDL_GL_MakeCurrent (sdlWindow, context) == 0) {
\t\t\t\t\tcontextIsCurrent = true;
\t\t\t\t\tbreak;
\t\t\t\t}

\t\t\t\tif (context) {
\t\t\t\t\tSDL_GL_DeleteContext (context);
\t\t\t\t\tcontext = NULL;
\t\t\t\t}
\t\t\t}
#else
\t\t\tcontext = SDL_GL_CreateContext (sdlWindow);
\t\t\tbool contextIsCurrent = context && SDL_GL_MakeCurrent (sdlWindow, context) == 0;
#endif

\t\t\tif (context && contextIsCurrent) {
""",
        "Android GLES 3.2 -> 3.1 -> 3.0 -> 2.0 context fallback",
    )

    replace_once(
        lime / "project/src/backend/sdl/SDLWindow.cpp",
        """\t\t\t\tOpenGLBindings::Init ();

\t\t\t\t#ifndef LIME_GLES
""",
        """\t\t\t\tOpenGLBindings::Init ();

#if defined (ANDROID)
\t\t\t\tconst char* glVersion = (const char*)glGetString (GL_VERSION);
\t\t\t\tconst char* glRenderer = (const char*)glGetString (GL_RENDERER);
\t\t\t\tprintf ("[Lime] Android GL_VERSION: %s | GL_RENDERER: %s\\n",
\t\t\t\t\tglVersion ? glVersion : "unknown",
\t\t\t\t\tglRenderer ? glRenderer : "unknown");
#endif

\t\t\t\t#ifndef LIME_GLES
""",
        "Android runtime GL version and renderer diagnostics",
    )

    replace_once(
        lime / "project/src/backend/sdl/SDLWindow.cpp",
        """\t\t\t} else {

\t\t\t\tSDL_GL_DeleteContext (context);
\t\t\t\tcontext = NULL;

\t\t\t}

\t\t}

\t\tif (!context) {
""",
        """\t\t\t} else {

\t\t\t\tif (context) {
\t\t\t\t\tSDL_GL_DeleteContext (context);
\t\t\t\t}
\t\t\t\tcontext = NULL;

\t\t\t}

\t\t}

\t\tif (!context) {
""",
        "Safe cleanup after all Android context attempts fail",
    )

    print("[GLES] Lime Android GLES patch is ready.")
    return 0


if __name__ == "__main__":
    try:
        raise SystemExit(main())
    except Exception as error:
        print(f"[GLES] ERROR: {error}", file=sys.stderr)
        raise SystemExit(1)
