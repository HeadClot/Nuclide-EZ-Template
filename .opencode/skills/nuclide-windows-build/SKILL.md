---
name: nuclide-windows-build
description: Building Nuclide/fteqcc on Windows — MSYS2 MINGW64, space-in-path landmines, FTE_TARGET=win64. Triggers: fteqcc, makelibs, MINGW64, "C:/Program:", large-address-aware, QCC.
---

# Nuclide Windows build

Pointers: build targets in root `Makefile` (`make help`), general rules in
`AGENTS.md`, engine build in `ThirdParty/fteqw/engine/Makefile`. This file is
only the Windows-specific landmines.

## Preferred shell: MSYS2 MINGW64 (space-free toolchain paths)

```sh
# from PowerShell: & 'C:\msys64\usr\bin\bash.exe' -lc 'export MSYSTEM=MINGW64; export PATH=/mingw64/bin:/usr/bin:/bin:$HOME/bin; cd /f/Git/QuakeDev/FTEQW/Nuclide-SRC/nuclide; ...'
```

MINGW64 provides `make`, `gcc` *and* `cc`, `wget`, `curl`, `pkg-config` — all
under `C:\msys64\...` (no spaces). That avoids every landmine below.

## Getting fteqcc into the root

- Prebuilt: Win64 zip linked from https://www.fteqcc.org → copy its
  `fteqcc64.exe` to repo root as both `./fteqcc.exe` and extensionless
  `./fteqcc` (the name `Makefile` recipes invoke; both gitignored via
  `fteqcc*` in `.gitignore`).
- From source: `make fteqcc FTE_TARGET=win64` clones FTEQW to
  `ThirdParty/fteqw` and builds `qcc-rel`, but its install step expects
  `engine/release/fteqcc` while a win64 build emits `fteqcc64.exe` — the
  `-install` failure is ignored (leading `-`); copy the `.exe` manually.

## Build the game (verified shape)

```sh
cp src/cvar_defaults.cfg base/default_cvar.cfg
make -C base/src QCC="$PWD/fteqcc"   # expect "Done. 0 warnings" per module
```

Or just double-click / run one of the `.bat` launchers in the `bat\`
folder at the repo root (`bat\setup.bat`, `bat\build-debug.bat`,
`bat\build-release.bat`, `bat\newproject.bat`;
the former general `build.bat` was split into the first three and removed,
with `newproject` restored as the prompts-only fourth) — each finds MSYS2
(`MSYS2_ROOT` or `C:\msys64`) or Git Bash, checks for GNU `make`/`fteqcc`,
passes `NUCLIDE_TARGET`/`NUCLIDE_OS`/`NUCLIDE_BUILDTYPE`/`NUCLIDE_LAUNCHER`,
and `exec sh Tools/build.sh` (the logic lives there; an inline snippet
exceeds cmd's 8191-char line limit and batch quoting/`%` expansion mangle
it). Only `setup`/`engine`/`dedicated`/`newproject` are reachable from the
`.bat`s now; `game`/modules/`fteqcc`/`defs`/`docs`/`clean` remain in
`Tools/build.sh` for direct `NUCLIDE_TARGET=... sh Tools/build.sh`
invocation, and in the Makefile. Game dir as a positional arg or `GAME=x`
(cmd splits args on `=`, so `GAME=x` arrives as two args and is rejoined).
`NUCLIDE_BATCH_NOPAUSE=1` disables the double-click `pause`.

`bat\newproject.bat` (no arguments at all — prompts for folder + display name,
blank display = folder name; any argument is a usage error; it locates the
shell *before* prompting so a shell-less machine is sent to `bat\setup.bat`
first; the former `build.bat newproject <dir> [Name]` with
`--name`/interactive prompts underneath is the `NUCLIDE_TARGET=newproject`
branch of `Tools/build.sh`)
scaffolds a game from `base/`: copies `src/scripts/decls` + configs,
empty content dirs, renames branding (`PROJECT`, `engine.h`
`GAME_BASEGAMES`, `liblist.gam`, `default_<dir>.cfg`), refuses overwrite,
then verification-builds `<dir>/src`. In `bat\newproject.bat` both names come
from `set /p` prompts (folder validated plain; display spaces allowed,
blank defaults to the folder) and become `NUCLIDE_GAME`/`NUCLIDE_PROJECTNAME`.
(`set /p` reads piped stdin, so a test can pipe the two answers in; with no
stdin the folder prompt comes back empty and the bat stops at validation
instead of hanging.)

`bat\setup.bat [win64|win32]` (the former `build.bat setup`) bootstraps a fresh machine: installs MSYS2
via `winget install --id MSYS2.MSYS2` if no shell exists at all, then
`pacman -S --needed git unzip mingw-w64-x86_64-gcc
mingw-w64-x86_64-pkg-config` (+ `mingw-w64-i686-*` for win32), clones or
updates `ThirdParty/fteqw`, fetches `fteqcc` (scrapes the current dated
Win64 zip URL from fteqcc.org; falls back to `make fteqcc`), and runs
engine `makelibs`. Never `pacman -Sy` + partial installs: synced DBs
against an older installed base fail dependency resolution — the fallback
is a full `-Syu`, which may abort on msys2-runtime self-termination and
simply needs `setup` re-run (idempotent).

Cleaning on Windows: `bat\clean.bat` (game logic: per-module `.dat`/`.lno`
for `<game>\` — `client|server|menu|hud|rules|maps`, default all/`base\`;
more complete than the former `build.bat clean`/`make clean-game`, which
miss `hud`/rules/maps) and `bat\clean-engine.bat` (branded root binaries
`<Name>_x64[.exe]` etc., narrowed like
`bat\build-debug.bat`/`bat\build-release.bat`;
`<Name>` from `<game>/PROJECT`). Both are pure cmd — no MSYS2/Git Bash,
make, or fteqcc needed — mirror the build launchers' args (`GAME=x`,
`NUCLIDE_BATCH_NOPAUSE=1`), and are idempotent. Landmine: capture
`%~dp0` *before* the arg loop, because `shift` also shifts `%0`
(the former `build.bat` captured it after the loop and only worked from
the repo root by accident; the current `.bat`s capture it before) — and
then resolve its *parent* (`for %%I in ("%SCRIPT_DIR%..") do set
"SCRIPT_DIR=%%~fI\"`), since the launchers live in `bat\` under the root,
not at the root `%~dp0` used to be.

Root `Makefile` hardcodes inconsistent QCC paths (`game`:
`<root>/../../fteqcc`, `client`/`server`/…: `<root>/../../../fteqcc`), so
pass `QCC=` explicitly instead of trusting `make game` on Windows.
A rebuild dirties tracked `base/**/*.dat` — `git checkout -- base` to undo.

## Engine libraries / branded engine (Windows)

```sh
make makelibs FTE_TARGET=win64            # MUST precede engine build (png.h etc.)
make engine GAME=base FTE_TARGET=win64    # -> ThirdParty/fteqw/engine/debug/base64.exe
make dedicated GAME=base FTE_TARGET=win64 # -> ThirdParty/fteqw/engine/debug/basesv64.exe
```

`bat\build-debug.bat`/`bat\build-release.bat`
`[engine|dedicated|all] [win64|win32|linux64|linux32] [debug|release] [GAME]`
(any order; defaults: both binaries, win64, `base`; the matching type
token is accepted, the opposite is a usage error) wrap these (with `-j8`, `MAKE=make`,
per-OS `CC`/`CXX`/`PKGCONFIG`/`ARCH`, and the `DEBUG_LDFLAGS` override on
Windows debug) and copies the outputs to `./<Name>_x64[.exe]` /
`./<Name>DS_x64[.exe]` (win32: `_x86`). Output names by OS: win64
`base64.exe`/`basesv64.exe`, win32 `base.exe`/`basesv.exe`, linux64
`base64`/`base-sv64`, linux32 `base32`/`base-sv32`, in `debug/` or
`release/` (the `../` in `M_EXE_NAME`/`SV_EXE_NAME` escapes the object
dir). The root `Makefile` install step expects `debug/<game>` /
`debug/<game>-sv`, which a win64 build never produces, so that step fails
ignored; copy manually like `Tools/build.sh` does. Verified: win64 debug +
release, client + dedicated. win32 options exist (i686 toolchain installs
via `bat\setup.bat`/pacman) but the win32 compile is unverified; linux64/linux32
from Windows correctly refuse without a `*-linux-gnu-gcc` cross compiler —
build those on a Linux host (`make engine-lin64` etc.).

## Landmines (space in `C:\Users\<...>` paths — why MSYS2 above)

- Scoop MinGW `make.exe` under a spaced home dir expands `$(MAKE)` to the full
  spaced path; sub-make recipes word-split it (`C:/Users/Ben: syntax error`).
  Invoke that make via its 8.3 short path (`BENSTA~1`), use MSYS2 make, or
  override the variable: `make MAKE=make ...` (recipes then resolve bare
  `make` via `PATH`). `Tools/build.sh` (via the `.bat` launchers) does this.
- Autotools `configure` in `makelibs` writes `LD = C:/Users/Ben<newline>Stanley/…`
  (split at the space) → generated Makefile “missing separator”. Override with
  `LD=<space-free>/ld.exe` (e.g. a `C:\mingw64` junction to the toolchain) or
  use MSYS2 gcc, whose `-print-prog-name=ld` is space-free.
- MSYS make expands `$(SHELL)` in recipes to
  `C:/Program Files/Git/usr/bin/sh.exe` unquoted; multi-line recipes then die
  with `/usr/bin/sh: line 2: C:/Program: No such file or directory`.
  `SHELL=` overrides get re-translated to that path — don’t fight it, switch
  shell (MSYS2 `sh` resolves to a space-free path).
- Without `FTE_TARGET=win64`, Windows-host builds default to `win32`, adding
  `-Wl,--large-address-aware`, which x86_64 `ld` rejects at link time.
- Binutils 2.46 `ld` dropped `--no-dynamicbase` (now `--[disable-]dynamicbase`),
  so `m-dbg`/`sv-dbg` links die with "unrecognized option '--no-dynamicbase'".
  Pass `DEBUG_LDFLAGS=-Wl,--disable-dynamicbase` (propagates to the engine
  sub-make). Release (`m-rel`) uses `--dynamicbase`, which still exists.
- Stale `*.o.d` depfiles from a mixed-toolchain attempt (Scoop/Git Bash, then
  MSYS2) corrupt the build: `debug/m_mgw64/cd_win.o.d: *** missing separator`.
  `rm -rf ThirdParty/fteqw/engine/debug/m_mgw64 ThirdParty/fteqw/engine/debug/sv_mingw64`
  and rebuild in one shell.
- Scoop MinGW ships `gcc` but no `cc` alias (FTE Makefile defaults to `cc`):
  pass `CC=gcc CXX=g++`, or use MSYS2 MINGW64 which has both.
- Git Bash has no `wget`/`pkg-config` (`makelibs` recipes `wget` tarballs);
  a curl-backed `~/bin/wget` shim works, MSYS2 MINGW64 needs neither shim.
- PowerShell/`cmd` cannot run the root `Makefile` (POSIX `sh`, `cp`, `sed`,
  `/tmp` in `Tools/*.sh`) — always build from a bash shell.
