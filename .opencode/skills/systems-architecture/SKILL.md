---
name: systems-architecture
description: Plan features and systems before code in Nuclide QuakeC or FTEQW engine C/C++ — placement, ownership, channels, milestones. Triggers: new system, new feature, architecture, plan this, gs-entbase, progs.src, config_fteqw.h, qclib.
---

# Systems Architecture

Plan a feature/system/entity/subsystem *before* code: placement, shape,
state ownership, communication channel, files and build inclusion, and
milestones with verification. The output is a plan someone can implement
without re-deciding the basics. Sibling skill `grill-me` attacks the plan
once drafted — offer it at the end; don't grill inside the plan itself.

Covers two hosts — detect which one(s) the plan touches, then apply that
host's annex; plan both sides when the feature crosses the seam:

- **Nuclide QuakeC** (this repo): `src/` SDK, `<game>/src/` glue,
  `src/gs-entbase/` entities. Pointers: `AGENTS.md`,
  `Documentation/CodingStyle.md`, `Documentation/Classes.md`,
  `Documentation/Progs.md`, `Documentation/Networking.md`,
  `Documentation/GettingStarted.md`, `Documentation/EntityGuide.md`,
  `base/` as the minimal working shape; sibling skill
  `nuclide-windows-build` for Windows builds.
- **FTEQW engine C/C++** (here `ThirdParty/fteqw/`, or a standalone
  FTEQW checkout): `engine/{common,client,server,qclib}/`, renderer
  backends `engine/{gl,vk,d3d,sw}/`, `plugins/`, `fteqtv/`, tools in
  `engine/qclib/` (fteqcc). Pointers: `documentation/Building.md`
  (repo layout, Make vs CMake, targets), `documentation/Dependencies.md`,
  `specs/` for file-format/QC details.

**Trust code over docs** in both trees — they drift (`NS*` vs `nc*`
prefixes here; feature/config names upstream). Grep for every API,
symbol and build list you put in the plan; point at the authoritative
files instead of restating them.

## Workflow

### 0. Frame it

Player/user-visible outcome in one sentence, non-goals, hard constraints
(single-player vs multiplayer, needs editor placement, needs save/load,
bots, affects menu/HUD — or on FTEQW: which configs/backends/targets,
protocol compatibility, platform support), and the acceptance test: the
concrete map/engine/runtime scenario that proves it works. Unanswered
framing questions are the plan's "Open decisions" (§11), each with a
recommendation.

### 1. Recon: what already exists

Grep for the nearest existing system and read its implementation before
designing anything new. Prefer extending/overriding it over a parallel
system. Note the local dialect of the files you'll touch — match them.
On a cross-host feature, recon both sides of the seam (e.g. the QC
caller *and* the engine builtin it calls).

### 2. Placement: which host, which module

| Choice | When |
|---|---|
| Nuclide `src/` | Reusable by all games; only SDK-wide changes |
| Nuclide `<game>/src/` (e.g. `base/src/`) | Game-specific behaviour — the default |
| Nuclide external `GAME=<dir>` checkout | A whole other game, not a feature |
| FTEQW `engine/common/` | Shared client+server (fs, net, cvars, protocol) |
| FTEQW `engine/client/` / `engine/server/` | Client presentation/input/rendering vs authoritative server logic |
| FTEQW `engine/qclib/` | QC compiler/VM internals (`pr_exec.c`, `pr_edict.c`, `qcc*.c`) |
| FTEQW `plugins/<name>/` | Optional feature behind the plugin API (`plugins/{plugin.h,engine.h,Makefile}`) |
| FTEQW `fteqtv/`, tools | QTV proxy; `qcc-`/`imgtool-`/`iqm-` tools |

Then the build variants it must live in:

- **Nuclide VM(s):** server `progs.dat` (SSQC, authoritative), client
  `csprogs.dat` (CSQC, presentation/prediction), shared (compiled into
  several VMs — guard with `#ifdef SERVER`/`CLIENT`/`MENU`), plus
  optional `menu.dat`, `hud.dat`, `progs/<rules>.dat`, `maps/<map>.dat`.
  Name every `progs.src` the feature touches.
- **FTEQW binaries/configs:** client (`m-`, per renderer `gl-`/`vk-`/
  `d3d-`/`mingl-`…), dedicated (`sv-`), master, QTV, tools, plugins —
  and the config headers in `engine/common/config_*.h`
  (`config_base.h`, `config_fteqw.h`, `config_minimal.h`,
  `config_nocompat.h`, `config_freecs.h`, …) plus `FTE_TARGET`
  (`win64`/`win32`/`linux64`/`SDL2`/`web`/…). Name every target the
  feature must compile for; a feature that only builds in the full
  config is a stated restriction, gate it in its config header.

### 3. Shape: pick the primary mechanism (hybrids name who owns state)

- **Nuclide — override a system-class virtual** (the normal path).
  Closest bases: `ncEntity → ncRenderableEntity → ncSurfacePropEntity
  → ncPhysicsEntity`; `ncMonster → ncTalkMonster`; triggers
  `ncBrushTrigger`/`ncPointTrigger`; `ncPlayer` (usually via the
  `player` decl's `spawnclass`), `ncGameRules` (selected in
  `Game_InitRules`/`g_gametype`, global `g_grMode`), inventory
  `ncItem`/`ncWeapon`. Customise by overriding; call `super::` to
  extend hooks.
- **Nuclide — new `gs-entbase` entity**: single file
  `shared/<classname>.qc` (snake_case; filename *is* the classname,
  spawned via `spawnfunc_<classname>`), class + `/*!QUAKED` block +
  implementation together.
- **Nuclide — decl/data only**: content variants via `<game>/decls/`
  instead of code. **Runtime `.dat` module**: HudC/AddonC/MapC/RuleC
  for hot-pluggable injection against stable APIs
  (`Documentation/Progs.md`). **Menu/VGUI**: settings/UI only,
  presentation, never game authority.
- **FTEQW — extend an engine subsystem** in the matching
  `engine/{common,client,server}/` directory; renderer work goes
  through the abstraction (`engine/client/{render.h,renderer.c,
  renderque.*}`) and lands in every backend it claims to support, or
  is gated per backend/config.
- **FTEQW — new/changed QC builtin or VM behaviour**: engine side in
  `pr_csqc.c`/`pr_menu.c` (client), `pr_cmds.c` (server) or
  `engine/qclib/` (VM/compiler), *and* the Nuclide/game side
  (decl/def, call sites, prediction symmetry) planned in the same
  document — neither side alone ships.
- **FTEQW — plugin**: if the feature is optional or third-party,
  prefer `plugins/<name>/` behind `plugins/plugin.h` over core edits;
  name the engine API surface it needs. **File-format support**: follow
  `specs/`; parsers of external data are trust boundaries (see §9).

### 4. State ownership & channel/compatibility

Draw the flow in text: who owns each field, who is authoritative, who
predicts (shared/prediction code must behave identically on both
sides) or purely presents. Pick exactly one channel per data flow and
state what is *not* sent/networked/changed, and why.

- **Nuclide channels:** continuous entity state via `PREDICTED_*`
  fields (`src/shared/defs.h`) + `EvaluateEntity`/`SendEntity`/
  `ReceiveEntity` (symmetric `SENDENTITY_*`/`READENTITY_*`; new type
  ⇒ handler in `ClientGame_EntityUpdate`); one-shot events via
  `SVC_CGAMEPACKET` + `EV_*` id parsed in `Event_Parse`/
  `ClientGame_EventParse`; client→server via `sendevent()` →
  server `CSEv_<Name>_<typesig>` (≤6 args; **validate everything** —
  spoofable, entity args are entnums only, check `.classname`);
  infrequent commands via `cmd` → `ncGameRules::ClientCommand`;
  lobby/scoreboard/out-of-PVS via ServerInfo (`forceinfokey(world,…)`)
  / UserInfo (`*`-prefixed keys are server-owned).
- **FTEQW channels:** wire protocol in `engine/common/protocol.h`
  with send/parse pairs (`engine/server/sv_send.c` ↔
  `engine/client/cl_parse.c`, channel layer `common/net_chan.c`);
  prediction/movement in `common/pmove.c` + `engine/client/cl_pred.c`;
  QC↔engine calls through the `pr_*.c` builtin tables. Name the
  compatibility story explicitly: protocol/config break, gated by
  `config_nocompat.h`-style defines, or backward-compatible — and
  which peers (dedicated, QTV, older clients) must still interop.

### 5. Files & build inclusion

Table: file (new/edit), host list(s)/target(s), position in dependency
order. Compilation is manifest-driven, **not globbed** — a new file not
listed silently isn't compiled.

- **Nuclide:** name every `*.src` it joins and where.
  Pattern (`base/src/client/progs.src`): engine/common → shared defs →
  game defs → `gs-entbase` → game shared → `main.qc` → SDK
  client/shared. System classes are `.h`/`.qc` pairs (header:
  class/virtuals/`@defgroup`; `.qc`: `ClassName::Method()` bodies);
  entities are single-file. `.h` files are not header-only — they hold
  macros/typedefs/inline helpers, include early.
- **FTEQW:** name the `engine/Makefile` object lists it joins
  (`COMMON_OBJS` and the per-target `*_OBJECTS`) or the CMake source
  lists in the root `CMakeLists.txt`; plugins join
  `plugins/Makefile` (`plugins-rel`, `NATIVE_PLUGINS=`). New
  dependencies go through `make makelibs` / `documentation/Dependencies.md`,
  never a vendored surprise.

### 6. Config & content

- **Nuclide:** cvars declared `autocvar_*` (match the local form),
  defaults in `src/cvar_defaults.cfg` — never `base/default_cvar.cfg`
  (`make game` overwrites it). Prefer decls/cvars over recompiling for
  tuning variants. Reuse existing material/model/sound-def systems;
  grep, don't invent a parallel config format.
- **FTEQW:** feature gates in the `engine/common/config_*.h` headers,
  runtime tuning via cvars (`engine/common/cvar.c`), build variants via
  `FTE_TARGET` and Makefile/CMake options. Engine contributions are
  GPL2 (plugins: GPL-compatible) — check licence compatibility for any
  borrowed code before planning around it (FTEQW `README.md`).

### 7. Entity/map contract (Nuclide, if applicable)

`/*!QUAKED name (color) (mins) (maxs) flags KEY…` accurate from day
one; `SpawnKey` converts strings (`stof()`/`ReadInt()`/`ReadFloat()`),
handles GoldSrc/Source aliases explicitly; `Precache` everything
touched; constructor initialises all members (`__NULL__` for
strings/entities); `Save`/`Restore` a matched pair with
`default: super::Restore(...)`; register the file in the correct
`src/gs-entbase/{client,server,shared}.src`; regenerate
`make <game>/scripts/entities.def` (+ `make defs` to install) and
verify the entity appears — unregistered/un-DEFed entities cannot be
placed in editors.

### 8. Docs deliverables

- **Nuclide:** Doxygen (`@brief`/`@param`/`@return`/`@ingroup`, explain
  *why*) on new classes and non-trivial functions; QUAKED keys/flags
  documented; update the matching `Documentation/*.md` page in the same
  change (new pages must join `Doxyfile` `INPUT` or they won't appear);
  touch `CodingStyle.md` only if conventions change.
- **FTEQW:** update `documentation/` (and `specs/` for formats/protocols)
  in the same change; cvars/help text discoverable in-engine, not just
  in a header comment.

### 9. Landmines checklist (verify each, don't assume)

Universal: file missing from its build manifest · docs vs code drift
(code wins) · matched pair half-implemented (save/restore,
send/parse, register/unregister) · rebuilt tracked artifacts left
dirty (`git status`, keep/revert deliberately) · parser of external
data without bounds/limits.

Nuclide: shared file compiled into multiple VMs without `#ifdef`
guards · `bool` is a float, null is `__NULL__` (not `""`/`0`) ·
private SDK APIs (break without notice; override virtuals instead) ·
`sendevent` spoofing/entnum recycling · client-only tuning breaking
prediction · `Save` field with no `Restore` counterpart · entity
compiles but absent from `entities.def` · root `Makefile` QCC paths
inconsistent — pass `QCC=` explicitly; on Windows use MSYS2 (sibling
skill `nuclide-windows-build`).

FTEQW: feature compiles in one config/backend/target but not others
(minimal/nocompat configs, gl/vk/d3d/sw, client/dedicated/web) ·
renderer-abstraction leak (backend-only API used from shared code) ·
protocol/config incompatibility not gated · platform variants missed
(`sys_*`, `in_*`, `snd_*` per-OS files) · new dependency not in
`makelibs`/`Dependencies.md` · dirty `engine/debug|release` outputs or
stale objects from a mixed-toolchain build (clean-rebuild in one shell;
in *this* repo follow `nuclide-windows-build`, whose MSYS2 flow
supersedes upstream `Building.md`'s MSYS2 warning for wrapper builds).

### 10. Milestones (vertical slice first, each independently verifiable)

1. **Skeleton builds** — empty class/entity/subsystem/plugin registered
   in the right manifest(s) (+ QUAKED block / config gate); build the
   touched target(s), 0 warnings.
2. **Core behaviour in-engine** — single-player/local scenario from §0
   on the primary host (both sides if cross-host).
3. **Networked/predicted/compatible** (if applicable) — two-client or
   client+dedicated check; no prediction divergence, no
   client-authoritative state, no unplanned protocol break.
4. **Editor/save/docs polish** — `entities.def` verified (Nuclide),
   save/load round-trip, docs updated; remaining configs/backends/
   targets built.

Verification per milestone: exact build command from the host's own
docs — Nuclide: `make -C base/src/server QCC="$PWD/fteqcc"` shape from
a sh shell (see `AGENTS.md`), `grep` of `entities.def`; FTEQW:
`make <target>-rel FTE_TARGET=…` / CMake per
`documentation/Building.md` (in this repo via the
`nuclide-windows-build` wrapper shapes). Plus named manual scenarios.
Don't invent test commands either tree doesn't have.

### 11. Open decisions

Only owner-owned items (scope cuts, gameplay tuning, MP requirement,
config/backend/protocol-compat commitments), each with a recommended
default. Close by offering `grill-me` on the plan.

## Output template

Goal & non-goals · Acceptance test · Host(s) & recon findings (existing
systems reused) · Placement & VM(s)/target(s)/config(s) · Shape/mechanism
· State flow & channel/compatibility · Entity contract (if any) ·
File/build-inclusion table · Config/content · Docs · Risks/landmines ·
Milestones with verification · Open decisions.
