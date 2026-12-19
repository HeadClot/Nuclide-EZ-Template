# Nuclide

QuakeC game-logic SDK for the external FTEQW engine (not in this repo; cloned to
gitignored `ThirdParty/fteqw/`). Only in-tree game is `base/` (“Mass Melee”, see
`base/PROJECT`); other games are external checkouts dropped at the root
(gitignored names in `.gitignore`) and selected with `GAME=<dir>`.

## Asking questions

- **Ask instead of guessing when the answer changes the work.** If a
  request is ambiguous, underspecified, or admits two or more plausible
  interpretations with materially different outcomes (scope, target
  game/module, entity/cvar/API names, architecture, behaviour, assets, or
  build/run steps), ask the user before implementing — do not silently pick
  one interpretation and build on the guess. The same applies when the
  request conflicts with existing code, docs, or conventions in this file:
  surface the conflict and ask which wins rather than silently overriding
  either side.
- **Investigate first, ask second.** Check what the repo already answers —
  read the relevant files, `Documentation/`, `*.src` includelists, and
  `git status`/`git log` — before asking. Only ask about intent,
  preferences, trade-offs, or facts that cannot be determined locally.
- **Ask early and in one batch.** Group related questions together, offer
  concrete options with a recommended default where there is one, and say
  briefly why each answer matters. For blocking questions, wait for the
  reply before proceeding. For non-blocking details, state the assumption
  you are proceeding on, choose the reversible option, and flag it in your
  final reply so the user can correct it.
- **Ask before destructive or hard-to-reverse steps** — deleting or
  overwriting files or tracked artifacts, discarding uncommitted work,
  renaming/removing public entities, cvars, or keys, pushing or publishing,
  or changing remotes/history — unless the user already explicitly
  instructed that exact step.
- **Don't ask about routine reversible steps** the request already implies
  (reading files, running a focused compile) or about anything this file
  or the docs already prescribe. Don't use a question to delay when the
  evidence in the repo is clear.

## Build & verify

- No test suite, linter, or CI. Verification = a successful `fteqcc` compile of
  the touched module(s); do not invent test commands.
- POSIX build: GNU make + `sh` tools (`Tools/*.sh` use `cp/find/sed/awk/rsync`,
  `/tmp`). On Windows use a Git Bash/MSYS2/MinGW shell — PowerShell/`cmd` breaks it.
- First build (network): `make fteqcc` clones `fte-team/fteqw` into
  `ThirdParty/fteqw`, builds `qcc-rel`, installs `./fteqcc` at root — or
  download the Win64 zip from https://www.fteqcc.org and copy `fteqcc64.exe`
  to root as `./fteqcc.exe` (plus an extensionless `./fteqcc` copy).
- Full game: `make game GAME=base` — copies `src/cvar_defaults.cfg` to
  `base/default_cvar.cfg`, builds the game on the first line of
  `$(GAME)/DEPENDS` first if present, then `base/src/Makefile`
  (client, hud, server, menu, rules, maps), producing `base/progs.dat`,
  `csprogs.dat`, `menu.dat`, `hud.dat`, `progs/<rules>.dat`, `maps/<map>.dat`.
- Focused: `make client|server|menu|rules|hud|mapc GAME=base`, or one module,
  e.g. `make -C base/src/server QCC="$PWD/fteqcc"` (repo root, in `sh`).
  Gotcha: root `Makefile` hardcodes inconsistent QCC paths
  (`game`: `<root>/../../fteqcc`; `client`/`server`/…: `<root>/../../../fteqcc`)
  while `make fteqcc` installs `<root>/fteqcc` — pass `QCC=` explicitly if the
  compiler is “not found”.
- Run from repo root: `./fteqw +game base` (stock engine binary dropped at root;
  discovery via `base.fmf`/`base/liblist.gam`), or a branded build:
  `make engine GAME=base` copies `base/engine.h` to
  `ThirdParty/fteqw/engine/common/config_base.h` and writes e.g. `./MassMelee_x64`
  (`NAME` = first line of `$(GAME)/PROJECT`, spaces/`-` stripped, else `GAME`).
- Docs: `make docs` (doxygen at root) → `Documentation/html/index.html`.
- Avoid casual `make update|all|tools|radiant|netradiant*|vmap|vvmtool|dist`:
  they clone/pull large external repos and build the whole engine/editors.

## Architecture

- `src/` = reusable SDK (`common/`, `shared/`, `client/`, `server/`, `platform/`,
  `nav/`, `botlib/`, `vgui/`, `menu-fn/` (default menu; `menu-vgui/` is the
  alternative), `gs-entbase/` = base entity classes). `base/src/` = sample-game
  glue (`main.qc`, `defs.h`, `rules/`, `maps/`). Put game-specific changes in
  `base/src/`; touch `src/` only for SDK-wide changes.
- Several QC VMs: server `progs.dat` (`SERVER`/`QWSSQC`), client `csprogs.dat`
  (`CLIENT`/`CSQC`), menu `menu.dat` (`MENU`), plus hud/rules/maps `.dat`s.
  Each module’s `progs.src` sets `#pragma target fte_5768`, `progs_dat`,
  `forcecrc`. Shared files compile into multiple VMs — guard side-specific
  code with `#ifdef CLIENT/SERVER/MENU` (pattern in `src/common/common.h`).
- Compilation is includelist-driven, not globbed: a new `.qc`/`.h` does nothing
  until added to the right `*.src`/`include.src`, in dependency order (e.g.
  `base/src/client/progs.src`: common → shared/client `defs.h` → game `defs.h`
  → `gs-entbase` → game shared → `main.qc` → SDK client/shared). List
  `gs-entbase` entities in `src/gs-entbase/{client,server,shared}.src`.
- `.h` files are not header-only: they often hold macros, typedefs and bodies
  (`src/common/common.h` defines `bool` as `float`, `printf`, `ncLog*`).
  Class convention: `Foo.h` (class/virtual declarations) paired with `Foo.qc`.
- Entities: file/class name = entity classname (`src/gs-entbase/shared/<name>.qc`),
  spawned via `spawnfunc_<classname>` (`CallSpawnfuncByName` in `common.h`).
  The `/*!QUAKED name (color) (mins) (maxs) flags … */` block is machine-read
  by `Tools/make_mapdef.sh` to generate `$(GAME)/scripts/entities.def` for
  Radiant — keep it accurate, regenerate via `make base/scripts/entities.def`
  and don’t hand-edit the generated file (gitignored).
- After creating a new entity, set it up for map editors: add its file to the
  correct `gs-entbase` list (`client`/`server`/`shared.src`), write an accurate
  `/*!QUAKED` block (name, colour, mins/maxs, spawnflags, KEYS), compile, then
  regenerate the editor definitions (`make <game>/scripts/entities.def`, and
  `make defs` to install into Radiant/NetRadiant gamepacks) and verify the
  entity appears in `entities.def`. An entity that compiles but isn’t in
  `entities.def` is not discoverable in editors.
- Style: tabs; PascalCase classes (e.g. `ncTalkMonster`), snake_case entity
  classnames/files; `autocvar_*` for cvars; log via
  `ncLog`/`ncWarning`/`ncError`/`NSAssert` (gated by `autocvar_g_logLevel`,
  set `g_logLevel 3` to debug). New sources carry the Vera Visions ISC header
  (`COPYING`). Full conventions/best practices: `Documentation/CodingStyle.md`
  (also in the Doxygen manual) — read it before writing new classes/entities.
- Document and comment code: every new/changed class, entity, and non-trivial
  function gets a Doxygen comment (`@brief`/`@param`/`@return`, `@ingroup`
  where applicable); entity `/*!QUAKED` blocks must document keys/spawnflags;
  comments explain *why*, not what. Keep comments accurate when code changes
  — stale comments are bugs.
- Artifacts: `base/**/*.dat` and `base/default_cvar.cfg` are *tracked* prebuilt
  files despite `*.dat` in `.gitignore` — a rebuild dirties them, so check
  `git status` and keep/revert deliberately. Edit `src/cvar_defaults.cfg`, not
  `base/default_cvar.cfg` (`make game` overwrites it). `make clean-game` /
  `make vacuum` remove generated game files; `ThirdParty/`, `build/`,
  `Documentation/html/`, `*core.txt`, `*.lno` are ignorable build output.
- `Documentation/*.md` are Doxygen sources (`Doxyfile`: `qc=C++` mapping,
  explicit `INPUT` list) — add a new manual page to `Doxyfile` `INPUT` or it
  won’t appear. Online manual: https://developer.vera-visions.com.
- **Keep docs updated after every milestone** — when a change alters
  behaviour, entities/keys, cvars, build steps, or conventions, update the
  matching `Documentation/*.md` page (and `CodingStyle.md` if conventions
  changed) in the same piece of work, then re-run `doxygen` to verify it
  still builds with no new warnings from your pages. Docs must not lag code.
- Upstream contribution policy (`Documentation/Contributing.md`): code must be
  the author’s own — see **Git & milestones** below: this fork no longer
  submits upstream, so that policy does not gate work here.

## Git & milestones

- **This is a hard fork of Vera Visions Nuclide.** `origin` is MassBattle
  (`https://github.com/HeadClot/MassBattle.git`, branch `main`); Vera Visions
  is kept only as the fetch-only `upstream` remote
  (`https://github.com/VeraVisions/nuclide.git`) with its push URL disabled.
  Never `git push upstream` and never prepare upstream contributions/PRs.
  If `git remote -v` or `git config branch.main.remote` ever point a push at
  Vera Visions again, fix the remotes/tracking before pushing — a plain
  `git push` must only ever reach MassBattle.
- **Commit after every milestone.** A milestone is a piece of work that
  verifies (successful `fteqcc` compile of the touched module(s)) with its
  docs and `CHANGELOG.md` entries already updated in the same piece of work.
  Commit it before starting the next milestone — do not let several
  milestones pile up uncommitted, and do not commit half-finished or
  unverified work just to satisfy this rule. Check `git status`/`git diff`
  first: tracked `*.dat`/`default_cvar.cfg` artifacts dirtied by a rebuild
  are kept or reverted deliberately, never swept into a milestone commit
  by accident.

## Changelog

- Keep a detailed changelog in `CHANGELOG.md` at the repo root. Update it in
  the same piece of work as the code change — never rely on a later pass,
  commit messages, or `git log` to reconstruct what changed. Verify the
  entries against the actual diff (`git diff`) before finishing.
- Record what was **Added**, what was **Fixed**, and what was **Changed**,
  grouped under `### Added` / `### Fixed` / `### Changed` beneath
  `## [Unreleased]` (newest changes first; add `Removed` / `Deprecated` /
  `Security` subsections only when such a change actually occurs). Cut a
  dated/versioned section only when a release is cut; do not rewrite released
  entries, only correct them.
- Every entry must be specific enough to stand alone: name the class, entity,
  file, cvar, key/spawnflag, or build target affected (in backticks) and the
  behavioural effect — not vague lines like “misc fixes” or “various changes”.
  One bullet per distinct change; keep the *why* where it isn’t obvious.
- Cover user-visible behaviour, entities/keys/spawnflags, cvars, build steps,
  and conventions, as well as notable internal refactors. Purely mechanical
  churn (reformatting, regenerated artifacts like `.dat` output) needs no
  entry.

## Skills (project-local only)

- When you figure something out that cost real investigation to rediscover — a
  landmine/gotcha, a build/run/debug workflow, or a recurring pattern — make a
  skill for it (or update the existing one) instead of leaving the knowledge
  only in the chat. Routine facts already obvious from the source or
  `Documentation/` do not warrant a skill.
- Keep skills in the project: `.opencode/skills/<kebab-case-name>/SKILL.md` at
  the repo root, tracked with the repo. Check that directory first and update
  an existing skill rather than creating a duplicate. A skill needs
  `name`/`description` frontmatter; keep `description` to one short sentence
  naming when it applies, with distinctive triggers (file/class/command names).
- Do **not** install skills globally for now — never write to
  `~/.config/opencode/skills/`, `~/.claude/skills/`, `~/.agents/skills/`, or any
  other user-home location unless the user explicitly asks you to lift this.
- Keep skills lean: point at the authoritative source files/docs instead of
  restating them, state landmines in full, and omit transient progress/state.
  Report any skill you create or update in your final reply.
