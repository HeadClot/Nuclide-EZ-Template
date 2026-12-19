# Changelog

## [Unreleased]

### Added

- `.opencode/skills/systems-architecture/SKILL.md`
  (`systems-architecture`): general planning skill replacing
  `nuclide-systems-architecture` (see Removed). Same plan-before-code
  workflow (frame, recon, placement, shape, state ownership/channel,
  build inclusion, config, docs, landmines, vertical-slice milestones,
  open decisions, closing offer of `grill-me`), generalised over two
  hosts with per-host annexes applied only when the target matches:
  Nuclide QuakeC (placement `src/` vs `<game>/src/` vs external
  `GAME=`, VM(s)/`progs.src` includelists, `PREDICTED_*`/`sendevent`
  channel table, `/*!QUAKED`/`entities.def` contract, `autocvar_*`/
  decls) and FTEQW engine C/C++ (placement in
  `engine/{common,client,server,qclib}`/`plugins/`/`fteqtv/`, targets
  and `engine/common/config_*.h` configs/`FTE_TARGET` variants, builtin
  and plugin mechanisms, `protocol.h` send/parse compatibility,
  `engine/Makefile` `*_OBJECTS`/CMake inclusion, GPL2 engine licence).
  Cross-host features must plan both sides of the seam (e.g. engine
  builtin plus its Nuclide caller) in one document.
- `.opencode/skills/grill-me/SKILL.md` (`grill-me`): general-purpose
  adversarial review skill replacing `nuclide-grill-me` (see Removed).
  Keeps the evidence-led method (inspect-first recon, Fact/Inference/
  Opinion/Unknown labels, findings-then-questions output shape,
  3–5 owner questions per round with a recommended answer, decision
  log, grilling ≠ fixing) and six universal attack passes (intent &
  fit, correctness, trust boundaries, state/data/contracts,
  performance & sync, build/docs/ship), with host-specific recon
  annexes applied only when the target matches: Nuclide QuakeC in this
  repo (VMs/`*.src` includelists, networking trio, `/*!QUAKED`/
  `entities.def` contract — pointing at `AGENTS.md` and the sibling
  `systems-architecture`/`nuclide-windows-build` skills instead
  of restating them) and FTEQW engine C/C++ (`engine/{common,client,
  server,qclib}`, renderer backends, `engine/Makefile`/CMake,
  `documentation/`/`specs/`). Verification is each host repo's own
  prescribed check, named per finding.
- `bat\clean.bat` and `bat\clean-engine.bat`: Windows cleaners for build
  outputs, split like the Makefile's `clean-game`/`clean-engine`. Unlike
  `build.bat` they are pure cmd (no MSYS2/Git Bash, GNU make or `fteqcc`
  needed) and mirror its argument forms (`GAME=<dir>`, module/game
  positionals, `NUCLIDE_BATCH_NOPAUSE=1`). `clean.bat` removes a game's
  compiled logic per module (`game` default, `client|server|menu|hud|rules|maps`,
  alias `mapc`): `<game>\{progs,csprogs,menu,hud}.dat/.lno` (+ QC core dumps),
  `progs\*.dat/.lno` (rules) and `maps\*.dat/.lno` (map progs) — fixing
  `build.bat clean`/`make clean-game`, which missed `hud.dat`, rules and
  maps. `clean-engine.bat` removes the branded root binaries
  (`<Name>_x64[.exe]`/`_x86[.exe]`, `<Name>DS_...`) with `build.bat
  engine|dedicated`-style narrowing (`[win64|win32|linux64|linux32]
  [debug|release]`, `<Name>` from `<game>/PROJECT` like
  `Tools/get-name.sh`); plain `clean-engine.bat` removes all variants.
  Both refuse non-plain game dirs, are idempotent, and exit non-zero on
  locked files. Stock `fteqw` binaries, `fteqcc` and `ThirdParty/`
  intermediates are left untouched.
- `build.bat newproject <dir> [Name]` target (aliases `new`, `project`,
  `init`): scaffolds a new Nuclide game project at `<dir>` from the `base/`
  template, as `Documentation/CodeOverview.md` prescribes ("a minimal basis
  you can copy and paste can be found under `./base/`"). Copies `src/`,
  `scripts/`, `decls/`, `engine.h`, `liblist.gam`, `PLUGINS`, `quake.rc`,
  `settings.scr` and the default configs; creates the content directories
  (`maps/`, `models/`, `textures/`, ...) empty rather than copying `base/`'s
  147 MB of assets; writes a generated `README.md` with next steps. Branding
  is renamed to `[Name]` (default: `<dir>`): `PROJECT`, `engine.h`
  `GAME_BASEGAMES`, `liblist.gam` title/gamedir, and
  `default_mayhem.cfg`/`quake.rc` become `default_<dir>.cfg`. Refuses to
  overwrite an existing path, then verifies the scaffold by building it
  (`<dir>/src` via `MAKE=make` and a relative `QCC`, like the `game`
  target); a failed verification build exits non-zero and leaves the
  scaffold in place for debugging. The display name may be the positional
  `[Name]`, `--name <Name>`/`--name=<Name>`, or prompted interactively
  (folder name and display name, skipped under `NUCLIDE_BATCH_NOPAUSE=1`);
  quoted multi-word names work (`--name "Cool Game"` → `PROJECT` contains
  `Cool Game`, derived binary name `CoolGame`).
- `build.bat setup` target: bootstraps everything needed to build Nuclide.
  Installs the MSYS2 packages the build needs (`git`, `unzip`,
  `mingw-w64-x86_64-gcc`, `mingw-w64-x86_64-pkg-config`, plus the
  `mingw-w64-i686-*` pair when the OS argument is `win32`) with `pacman
  --needed`, falling back to a full `pacman -Syu` upgrade when the local
  databases cannot satisfy the transaction (partial upgrades are unsupported
  by MSYS2; a runtime upgrade may require re-running `setup`, which is
  idempotent). It then clones (shallow) or updates `ThirdParty/fteqw`,
  fetches `fteqcc` (current Win64 zip URL scraped from
  <https://www.fteqcc.org>, falling back to building it from source via
  `make fteqcc`) as both `fteqcc.exe` and an extensionless `fteqcc` copy,
  and runs engine `makelibs` for the selected OS. When no MSYS2/Git Bash
  exists at all, `setup` first tries installing MSYS2 via
  `winget install --id MSYS2.MSYS2`. With Git Bash instead of MSYS2 the
  toolchain step is skipped with a warning and the project steps still run.
- OS and build-type selection for the `build.bat` `engine`/`dedicated`
  targets: `build.bat engine|dedicated [win64|win32|linux64|linux32]
  [debug|release] [game]` in any argument order (defaults `win64` + `debug`,
  so plain `build.bat engine` is unchanged). Debug builds target
  `m-dbg`/`sv-dbg` and release builds `m-rel`/`sv-rel` in the FTE engine
  `Makefile`; outputs are copied to `<Name>_x64[.exe]`,
  `<Name>_x86[.exe]` (dedicated: `<Name>DS_...`) at the repo root. Each OS
  probes for its compiler first and fails with the exact package/host
  needed (`mingw-w64-x86_64-gcc`, `mingw-w64-i686-gcc`, or a Linux host /
  `*-linux-gnu-gcc` cross compiler for `linux64`/`linux32`).
- `build.bat` (repo root): Windows build wrapper for Nuclide. The root
  `Makefile` needs a POSIX shell, so `build.bat` locates MSYS2 (`MSYS2_ROOT`
  or `C:\msys64`) or Git Bash, verifies GNU `make` and `fteqcc`, and runs the
  build there. Targets mirror the `Makefile`: `game` (default), `client`,
  `server`, `menu`, `hud`, `rules`, `maps`, `fteqcc`, `engine`, `dedicated`,
  `defs`, `docs`, `clean`, with the game directory as an optional second
  argument or in `GAME=<dir>` form. It calls `<game>\src` directly with an
  explicit relative `QCC` and `MAKE=make`, because the root `Makefile`'s
  hardcoded `fteqcc` paths are wrong for this checkout on Windows and spaced
  profile paths word-split `$(MAKE)` in sub-makes. `NUCLIDE_BATCH_NOPAUSE=1`
  disables the pause intended for double-click use.

### Fixed

- `build.bat` (repo root): invoked by full path from another directory
  (e.g. `C:\path\to\nuclide\build.bat` run from `C:\`), it resolved the repo
  root to the caller's cwd instead of its own folder and built/cleaned the
  wrong checkout. Cause: `%~dp0` was read for the `cd` and
  `NUCLIDE_ROOT_WIN` only after the argument loop's `shift`s, and `shift`
  moves `%0`, so `%~dp0` derived from the first argument/cwd. Fixed by
  capturing `SCRIPT_DIR=%~dp0` before `:arg_loop` (as
  `clean.bat`/`clean-engine.bat` already do) and using it for both; running
  from inside the checkout (double-click / `.\build.bat`) was and remains
  unaffected. Verified with a relocated copy at a different drive/path with
  spaces, invoked by full path from `C:\`.
- `build.bat` `engine` and `dedicated` targets produced no usable binary on
  Windows. Two causes, both fixed in the wrapper: (1) the debug builds
  (`m-dbg`/`sv-dbg`) link with `-Wl,--no-dynamicbase`, which binutils 2.46's
  `ld` rejects ("unrecognized option") — the targets now pass
  `DEBUG_LDFLAGS=-Wl,--disable-dynamicbase`, the renamed equivalent, via
  command-line propagation to the engine sub-make; (2) the root `Makefile`
  install step copies from `ThirdParty/fteqw/engine/debug/<game>`, but a
  `FTE_TARGET=win64` build emits `debug/<game>64.exe` (client) and
  `debug/<game>sv64.exe` (dedicated), so the install silently failed — the
  targets now copy those outputs to `<Name>_x64.exe` and `<Name>DS_x64.exe`
  at the repo root, with `<Name>` derived from `<game>/PROJECT` via
  `Tools/get-name.sh` (e.g. `Mayhem_x64.exe`, `MayhemDS_x64.exe` for `base`).

### Changed

- `AGENTS.md`: added an **Asking questions** section instructing agents to
  ask the user instead of guessing when a request is ambiguous,
  underspecified, or conflicts with existing code/docs/conventions and the
  answer would change the work. Investigate the repo first and only ask
  about intent, preferences, or trade-offs not determinable locally; batch
  related questions with options and a recommended default, wait on
  blocking questions, and state assumptions for non-blocking details; ask
  before destructive or hard-to-reverse steps (deleting/overwriting tracked
  files, discarding uncommitted work, renaming/removing public
  entities/cvars/keys, pushing/publishing, changing remotes/history)
  unless explicitly instructed; don't ask about routine reversible steps
  or anything the docs already prescribe.
- Git remotes + `AGENTS.md`: completed the hard fork from Vera Visions
  Nuclide in git config (the fork itself was declared when the LLM ban was
  removed from `Documentation/Contributing.md`, but `origin` still pointed
  at Vera Visions with a live push URL and `master` still tracked it).
  `origin` is now MassBattle (`https://github.com/HeadClot/MassBattle.git`)
  and the local branch was renamed `master` → `main` tracking
  `origin/main`, so a plain `git push` can only reach MassBattle. Vera
  Visions is retained solely as the fetch-only `upstream` remote with its
  push URL disabled (`git push upstream` must never be used). `AGENTS.md`
  gains a **Git & milestones** section recording this, plus the rule to
  commit after every milestone (a verified piece of work with docs and
  changelog already updated) before starting the next one.
- `Documentation/Contributing.md` Rule #1: removed the sentence stating
  code generated by a large language model or similar technology is not
  welcome. MassBattle is a hard fork and no longer submits to upstream
  contribution policies; the "code must be yours" requirement itself is
  unchanged.
- The six Windows launchers (`setup.bat`, `build-debug.bat`,
  `build-release.bat`, `newproject.bat`, `clean.bat`, `clean-engine.bat`)
  moved from the repo root into a new `bat\` folder, to declutter the
  root (invocation is now e.g. `bat\build-debug.bat win64 wastes`). Each
  launcher now resolves the repo root as the parent of its script dir
  (`for %%I in ("%SCRIPT_DIR%..") do set "SCRIPT_DIR=%%~fI\"`, likewise
  `ROOT_WIN` in the cleaners) instead of assuming `%~dp0` is the root, so
  all paths (`Tools/build.sh`, game dirs, branded root binaries) are
  unchanged and the scripts still work double-clicked, by relative path,
  or by full path from any cwd. `Tools/build.sh` hints/generated README,
  `Documentation/Building.md` and the `nuclide-windows-build` skill updated
  to the `bat\` paths; launcher self-name message prefixes (`setup.bat:`
  etc., via `NUCLIDE_LAUNCHER`) are unchanged.
- `bat\newproject.bat`: interactive prompts-only launcher for
  scaffolding a new game project, restoring the former
  `build.bat newproject` flow that the `build.bat` split below dropped.
  It takes **no arguments** (any argument is a usage error) and prompts
  for the new folder name (validated as a plain folder name at the repo
  root — no separators, spaces, wildcards or parent refs) and the display
  name (blank = folder name; spaces allowed, stripped only for the derived
  binary name), then locates MSYS2/Git Bash and runs the unchanged
  `newproject` branch of `Tools/build.sh` with
  `NUCLIDE_LAUNCHER=newproject.bat`. The bash lookup happens before the
  prompts, so a machine without a shell is told to run `setup.bat` first
  without answering anything.
- `build.bat` split into three launchers and removed: `setup.bat` (the
  former `build.bat setup [os]` bootstrap, including the winget MSYS2
  fallback), `build-debug.bat`, and `build-release.bat`. The latter two
  each build the client engine **and** the dedicated server
  (`engine`+`dedicated` via `Tools/build.sh`) for one OS/build type —
  defaults `win64` + `base`, narrowing tokens
  `[engine|dedicated|all] [win64|win32|linux64|linux32] [debug|release]
  [GAME]` in any order like the former `build.bat engine|dedicated`
  (the matching type token is accepted, the opposite one is a usage
  error pointing at the other script), landing on the same
  `<Name>_x64[.exe]`/`<Name>DS_...` root filenames as before. All three
  keep the MSYS2/Git-Bash locating launcher logic and pass
  `NUCLIDE_TARGET`/`NUCLIDE_OS`/`NUCLIDE_BUILDTYPE` plus the new
  `NUCLIDE_LAUNCHER` (used by `Tools/build.sh` for its `build.bat:`
  message prefixes, now e.g. `build-debug.bat:`) to the unchanged steps
  in `Tools/build.sh`. Consequence: the generic `build.bat` targets
  (`game`, modules, `fteqcc`, `defs`, `docs`, `clean`)
  have no `.bat` wrapper any more (`newproject` got the prompts-only
  `newproject.bat` above) — use the Makefile targets in a POSIX
  shell, or invoke `Tools/build.sh` directly with `NUCLIDE_TARGET` set
  (the branches are retained). `Documentation/Building.md` (new
  “Building on Windows with the .bat launchers” section, cleaning
  references), `clean.bat`/`clean-engine.bat` header comments, and the
  `nuclide-windows-build` skill were updated to the new names.
- `base/PROJECT`: branded engine name changed from `Mayhem` to `Mass Melee`,
  so the `NAME` derivation in the root `Makefile`, `Tools/get-name.sh`,
  `build-debug.bat`/`build-release.bat`/`Tools/build.sh` and
  `clean-engine.bat` (first line of
  `<game>/PROJECT`, spaces/dashes stripped) now yields `MassMelee`: future
  branded builds land as `MassMelee_x64[.exe]`/`MassMelee_x86[.exe]`
  (dedicated `MassMeleeDS_...`) instead of `Mayhem_...`, and
  `clean-engine.bat` cleans the `MassMelee` names. The existing root
  `Mayhem_x64.exe`/`MayhemDS_x64.exe` were removed with `clean-engine.bat`
  before the rename (afterwards the cleaner would look for `MassMelee` and
  miss them). Only the binary name changed — in-game branding
  (`base/liblist.gam` title, `base/default_mayhem.cfg` hostname, `mayhem_*`
  entity defs) is untouched.
- `.gitignore` binary-files section expanded from `*_x86*`/`*_x64*`/`*.dll`
  to compiled executables, libraries, objects, debug symbols, installers
  and archives (`*.exe`, `*.so`/`*.so.*`, `*.dylib`, `*.a`/`*.lib`,
  `*.o`/`*.obj`, `*.pdb`, `*.msi`/`*.dmg`/`*.deb`/`*.rpm`, `*.zip`/`*.7z`/
  `*.tar.gz`, `*.jar`/`*.class`, `*.wasm`, `__pycache__/`, …), so dropped-in
  tool/engine binaries no longer show as untracked. Tracked game asset
  formats (`.mdl`, `.bsp`, `.png`, `.wav`, …) and the ambiguous
  `*.bin`/`*.scr` (tracked `boombox.bin`, `settings.scr`/`user.scr`) remain
  unignored; force-add (`git add -f`) any of the new patterns if a binary
  ever needs committing deliberately.
- `build.bat` build logic moved from an inline batch snippet to
  `Tools/build.sh`, passed `NUCLIDE_ROOT_WIN`/`NUCLIDE_GAME`/
  `NUCLIDE_TARGET`/`NUCLIDE_OS`/`NUCLIDE_BUILDTYPE` in the environment.
  cmd.exe's 8191-char command-line limit was exceeded by the snippet and
  batch quoting mangled nested quotes (inner `"..."` assignments split the
  argument at the cmd/MSYS2 CRT layer; a literal `%` is eaten by batch
  percent expansion), so `build.bat` is now a thin launcher that finds the
  shell, parses arguments, and runs `exec sh <root>/Tools/build.sh`.

### Removed

- `.opencode/skills/nuclide-grill-me/SKILL.md` (`nuclide-grill-me`):
  removed, superseded by the general-purpose `grill-me` skill (see
  Added). Its Nuclide-specific attack passes now live as a conditional
  annex in `grill-me` so the method also applies outside Nuclide (e.g.
  FTEQW engine work). The two references in
  `.opencode/skills/nuclide-systems-architecture/SKILL.md` now point at
  `grill-me`.
- `.opencode/skills/nuclide-systems-architecture/SKILL.md`
  (`nuclide-systems-architecture`): removed, superseded by the
  general-purpose `systems-architecture` skill (see Added). Its
  Nuclide placement/VM/channel/entity/build guidance now lives as the
  Nuclide annex in `systems-architecture`, alongside the new FTEQW
  annex; the reference in `.opencode/skills/grill-me/SKILL.md` and the
  sibling name in the `grill-me` entry above now point at
  `systems-architecture`.
