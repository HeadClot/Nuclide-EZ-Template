# Building {#building}

## Preface

If you don't plan on modifying the engine, then you can grab binaries
from [FTE's website](https://www.fteqw.org) and move the binaries for your platform into the root
directory of Nuclide.

## Dependencies

![](application_osx_terminal.png) Nuclide is entirely game-logic oriented, so it only requires a working
QuakeC compiler. In our case [FTEQCC](https://www.fteqcc.org/). Which
you can also build with:

```
$ make fteqcc
```

The resulting binary `./fteqcc` will then be used to build the
game-logic related targets.

Besides a working **C** compiler, such as `gcc` or `clang`, the QuakeC compiler shouldn't need any other dependencies. [Click here for a full list of dependencies for the various optional components.](Documentation/Dependencies.md)

@note `make help` will always show a list of available targets, including their purpose.

## Keeping Up-To-Date

You can issue the following to check for updates of tools/dependencies:

```
$ make update
```

## Building Game-Logic {#build-game}

You can build games by running the following command:

```
$ make game GAME=base
```

Adjust the **GAME** argument to select which game you want to
build. The game `base` is the assumed, default target.

Usually, the resulting files are `progs.dat`, `csprogs.dat` and
(sometimes) `menu.dat`. Those are the libraries dealing with the
**Server**, **Client** and **Menu** aspect of the game respectively.

They are accompanied by name-matching `.lno` files. These contain
extra debugging information helpful to the engine. *They can be
stripped from a shipping build of your game.*

@note You do not need to rebuild the logic for each and every platform. The results will be identical, since QuakeC is not machine code!

## Building the Engine {#build-engine}

Issue the following to build a generic, non-branded version of the engine [FTE](https://www.fteqw.org/):

```
$ make fteqw
```

Which you can then use to run 'Test Game' with `./fteqw +game base`. [For more information on launching games, mods, check out the page on Launching](Documentation/Launching.md).

@note Some engine features are only available as a plugin. See the section on plugins for details.

### Building a Branded Build {#build-branded}

If you want to build a custom version of the engine,
with custom branding and the ability to strip unneeded
functionality out of the binary, you can make a copy of
`ThirdParty/fteqw/engine/common/config_fteqw.h`, adjust it and save
it under your game directory as `engine.h`. When issuing the command:

```
$ make engine GAME=yourgame
```

It will then look for `yourgame/engine.h`, and build a copy of FTEQW
against it.  The output will normally be something along the lines of
`yourgame_x64`.

@note The name can be changed by passing **NAME=YourGame** to the `make` program, or by placing a file named `PROJECT` in your game directory with a short name on the first line.

### Building on Windows with the .bat launchers {#build-windows-bat}

On Windows the branded builds above are wrapped by launchers in the
`bat\` folder at the repo root. Each one finds MSYS2 (`MSYS2_ROOT` or
`C:\msys64`) or Git Bash and runs the corresponding steps in
`Tools/build.sh` there (the Makefile needs a POSIX shell;
`cmd`/PowerShell alone cannot run it). They resolve the repo root as the
parent of their own folder, so they work from any cwd (double-click,
relative or full-path invocation alike):

- **`bat\setup.bat [win64|win32|linux64|linux32]`** — one-time bootstrap
  (default `win64`): MSYS2 packages for the OS (`gcc`/`pkg-config`, via
  `winget` if MSYS2 is missing entirely), the `ThirdParty/fteqw` clone,
  `fteqcc` at the root, and engine `makelibs`. Idempotent — safe to re-run.
- **`bat\build-debug.bat [engine|dedicated|all] [win64|win32|linux64|linux32] [debug] [game]`**
  and **`bat\build-release.bat [engine|dedicated|all] [win64|win32|linux64|linux32] [release] [game]`**
  — build the client engine **and** the dedicated server (`m-dbg`/`sv-dbg`
  resp. `m-rel`/`sv-rel`; `engine`/`dedicated` narrows to one binary),
  defaulting to `win64` and the `base` game. The game can also be given as
  `GAME=<game>`. Outputs land at the repo root as `<Name>_x64[.exe]` /
  `<Name>_x86[.exe]` (dedicated: `<Name>DS_...`), with `<Name>` from
  `<game>/PROJECT`; both build types use the same filenames, so a release
  build replaces the debug binaries. `NUCLIDE_BATCH_NOPAUSE=1` disables the
  pause when double-clicked (scripts/CI).
- **`bat\newproject.bat`** (no arguments) — scaffolds a new game project from
  the `base\` template. Run it and answer two prompts: the new folder name
  (plain name at the repo root) and the display name written to `PROJECT`
  etc. (blank = use the folder name; spaces allowed, e.g. `Mass Melee`).
  It refuses to overwrite an existing path, creates the content
  directories empty, and verification-builds the scaffold.

There is no longer a general-purpose `build.bat`: game logic, docs and
the other former targets are built with the `make` targets above (in a
POSIX shell on Windows, e.g. MSYS2/Git Bash) — `Tools/build.sh` still
accepts them when invoked directly with `NUCLIDE_TARGET` set. To rename
an *existing* game/engine binary instead of scaffolding a new one, just
edit the first line of `<game>/PROJECT`.

### Building plugins {#build-plugins}

You can build plugins for your game by specifying **NATIVE_PLUGINS** as an argument to the `make` command, like so:

```
make plugins GAME=base NATIVE_PLUGINS="ode ffmpeg"
```

However, once you've settled on a set of plugins for your game, you can list the contents of the **NATIVE_PLUGINS** string in a file named `PLUGINS` in your game directory.

@note For generic builds of **FTE** you can use the target **fteqw-plugins** instead of **plugins**. You shouldn't specify a **GAME** argument however.

## Building a dedicated server build {#build-dedicated}

![](server.png) If you want a minimal, dedicated server binary for your game that doesn't include all the code related to being a client, you can issue:

```
make dedicated GAME=yourgame
```

And it will, much like a branded build, compile a dedicated binary specific to your game configuration.


## Cleaning Build Outputs {#clean-outputs}

On Windows, cleaning is split in two (mirroring the Makefile's `clean-game` / `clean-engine` targets), and neither script needs MSYS2/Git Bash, GNU make or `fteqcc` — deleting files is plain cmd:

- **`bat\clean.bat`** removes compiled game logic: `bat\clean.bat` cleans all modules for `base\`; `bat\clean.bat <game>` or `bat\clean.bat <module> [game]` (`game`, `client`, `server`, `menu`, `hud`, `rules`, `maps`; `mapc` aliases `maps`) cleans one game/module, e.g. `bat\clean.bat client wastes`. Per module it removes the `.dat`/`.lno` outputs (`progs`, `csprogs`, `menu`, `hud`, plus `progs\*.dat` for rules and `maps\*.dat` for map progs — `.bsp`/`.mdl` content is untouched) and the matching QC core dumps.
- **`bat\clean-engine.bat`** removes the branded engine binaries `bat\build-debug.bat`/`bat\build-release.bat` copy to the repo root (`<Name>_x64[.exe]`, `<Name>_x86[.exe]`, dedicated `<Name>DS_...`, with `<Name>` from `<game>\PROJECT`). Plain `bat\clean-engine.bat` removes all variants for `base\`; `bat\clean-engine.bat engine|dedicated [win64|win32|linux64|linux32] [debug|release] [game]` narrows client/dedicated and architecture exactly as `bat\build-debug.bat`/`bat\build-release.bat` build them (the `debug`/`release` token is accepted but ignored — both land on the same filename).

Both take the game as a positional argument or in `GAME=<game>` form like `bat\build-debug.bat`, are idempotent (nothing present is success), and exit non-zero if a file cannot be deleted (e.g. the engine is running). Stock engine binaries at the root (`fteqw[.exe]`), `fteqcc[.exe]` and intermediates under `ThirdParty/fteqw/engine/debug|release` are left alone; clean the intermediates with `make -C ThirdParty/fteqw/engine clean` in a POSIX shell. Note the Makefile's `make clean-game` misses the `hud`, rules and map outputs — use `bat\clean.bat` for a complete game-logic clean.

## Building the Level Editor {#build-editor}

![](map_edit.png) See [the page dedicated to level editing](@ref radiant) for more information.
