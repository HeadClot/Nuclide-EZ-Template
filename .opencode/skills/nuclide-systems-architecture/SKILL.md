---
name: nuclide-systems-architecture
description: Planning Nuclide features and systems before code — VM split, classes, entities, networking, decls, build. Triggers: new system, new feature, architecture, plan this, ncGameRules, gs-entbase, progs.src, entities.def.
---

# Nuclide Systems Architecture

Plan a feature/system/entity/gamemode *before* code: placement, shape, state
ownership, networking channel, files and includelists, and milestones with
verification. The output is a plan someone can implement without re-deciding
the basics. Sibling skill `nuclide-grill-me` attacks the plan once drafted —
offer it at the end; don't grill inside the plan itself.

Pointers (read the relevant ones, don't restate them): `AGENTS.md`,
`Documentation/CodingStyle.md` (principles: override don't fork, prefer data,
game code in the game, respect server/client split), `Documentation/Classes.md`,
`Documentation/Progs.md`, `Documentation/Networking.md`,
`Documentation/GettingStarted.md`, `Documentation/EntityGuide.md`, and the
`base/` sample game as the minimal working shape. **Trust code over docs** —
they drift (`NS*` vs `nc*` prefixes, networking file names); grep `src/` for
every API you put in the plan.

## Workflow

### 0. Frame it

Player/map-author-visible outcome in one sentence, non-goals, hard constraints
(single-player vs multiplayer, needs editor placement, needs save/load, bots,
affects menu/HUD?), and the acceptance test: the concrete map/engine scenario
that proves it works. Unanswered framing questions are the plan's "Open
decisions" (§11), each with a recommendation.

### 1. Recon: what already exists

Grep for the nearest existing system (`src/{common,shared,client,server}`,
`src/gs-entbase/shared/<entity>.qc`, `base/src/`) and read its implementation
before designing anything new. Prefer extending/overriding it over a parallel
system. Note the local dialect of the files you'll touch — match them.

### 2. Placement: where and which VM(s)

| Choice | When |
|---|---|
| `src/` (SDK) | Reusable by all games; only SDK-wide changes |
| `<game>/src/` (e.g. `base/src/`) | Game-specific behaviour — the default |
| External `GAME=<dir>` checkout | A whole other game, not a feature |

Then the VM(s): server `progs.dat` (SSQC, authoritative), client
`csprogs.dat` (CSQC, presentation/prediction), shared (compiled into several
VMs — guard with `#ifdef SERVER`/`CLIENT`/`MENU`), plus optional `menu.dat`,
`hud.dat`, `progs/<rules>.dat`, `maps/<map>.dat`. Mapping modules
(`base/src/{client,server,menu,hud}` + rules/maps) are separate includelists;
name every `progs.src` the feature touches.

### 3. Shape: pick the primary mechanism (hybrids name who owns state)

- **Override a system-class virtual** — the normal Nuclide path. Closest base:
  `ncEntity → ncRenderableEntity → ncSurfacePropEntity → ncPhysicsEntity`;
  `ncMonster → ncTalkMonster`; triggers `ncBrushTrigger`/`ncPointTrigger`;
  `ncPlayer` (usually via the `player` decl's `spawnclass`), `ncGameRules`
  (selected in `Game_InitRules`/`g_gametype`, global `g_grMode`), inventory
  `ncItem`/`ncWeapon`. Customise by overriding; call `super::` to extend hooks.
- **New `gs-entbase` entity** — map-placed behaviour: single file
  `shared/<classname>.qc` (snake_case; filename *is* the classname, spawned via
  `spawnfunc_<classname>`), class + `/*!QUAKED` block + implementation together.
- **Decl/data only** — content variants via `<game>/decls/` instead of code.
- **Runtime `.dat` module** — HudC / AddonC / MapC / RuleC for hot-pluggable
  feature injection against stable APIs (`Documentation/Progs.md`).
- **Menu/VGUI** — settings/UI only; presentation, never game authority.

### 4. State ownership & networking channel

Draw the flow in text: who owns each field, server decides, client predicts
(shared code must predict identically on both) or purely presents. Pick exactly
one channel per data flow:

| Data | Channel |
|---|---|
| Continuous entity state | `PREDICTED_*` fields (`src/shared/defs.h`) + `EvaluateEntity`/`SendEntity`/`ReceiveEntity`, `SENDENTITY_*`/`READENTITY_*` symmetric; new type ⇒ handler in `ClientGame_EntityUpdate` |
| One-shot event | `SVC_CGAMEPACKET` multicast with an `EV_*` id; parsed in `Event_Parse` / `ClientGame_EventParse` |
| Client→server request | `sendevent()` → server `CSEv_<Name>_<typesig>` (≤6 args; **validate everything** — spoofable, entity args are entnums only, check `.classname`) |
| Infrequent client command | `cmd` → `ncGameRules::ClientCommand(ncClient, string)` |
| Lobby/scoreboard/out-of-PVS | ServerInfo (`forceinfokey(world,…)`) / UserInfo (`*`-prefixed keys are server-owned) |

State explicitly what is *not* networked (client-only cosmetics) and why.

### 5. Entity/map contract (if applicable)

`/*!QUAKED name (color) (mins) (maxs) flags KEY…` accurate from day one;
`SpawnKey` converts strings (`stof()`/`ReadInt()`/`ReadFloat()`), handles
GoldSrc/Source aliases explicitly; `Precache` everything touched; constructor
initialises all members (`__NULL__` for strings/entities); `Save`/`Restore` a
matched pair with `default: super::Restore(...)`; register the file in the
correct `src/gs-entbase/{client,server,shared}.src`; regenerate
`make <game>/scripts/entities.def` (+ `make defs` to install) and verify the
entity appears — unregistered/un-DEFed entities cannot be placed in editors.

### 6. Files & includelists

Table: file (new/edit), VM list(s), position in dependency order. Compilation
is includelist-driven, **not globbed** — a new file not listed silently isn't
compiled. Pattern (`base/src/client/progs.src`): engine/common → shared defs →
game defs → `gs-entbase` → game shared → `main.qc` → SDK client/shared.
System classes are `.h`/`.qc` pairs (header: class/virtuals/`@defgroup`;
`.qc`: `ClassName::Method()` bodies); entities are single-file. `.h` files are
not header-only — they hold macros/typedefs/inline helpers, include early.

### 7. Config & content

Cvars declared `autocvar_*` (match the local form), defaults in
`src/cvar_defaults.cfg` — never `base/default_cvar.cfg` (`make game`
overwrites it). Prefer decls/cvars over recompiling for tuning variants. Reuse
existing material/model/sound-def systems; grep, don't invent a parallel
config format.

### 8. Docs deliverables

Doxygen (`@brief`/`@param`/`@return`/`@ingroup`, explain *why*) on new classes
and non-trivial functions; QUAKED keys/flags documented; update the matching
`Documentation/*.md` page in the same change (new pages must join `Doxyfile`
`INPUT` or they won't appear); touch `CodingStyle.md` only if conventions change.

### 9. Landmines checklist (verify each, don't assume)

Shared file compiled into multiple VMs without `#ifdef` guards · file missing
from its includelist · `bool` is a float, null is `__NULL__` (not `""`/`0`) ·
private SDK APIs (break without notice; override virtuals instead) · docs vs
code drift (code wins) · `sendevent` spoofing/entnum recycling · client-only
tuning breaking prediction · `Save` field with no `Restore` counterpart ·
entity compiles but absent from `entities.def` · rebuilt tracked
`base/**/*.dat` left dirty (`git status`, keep/revert deliberately) · root
`Makefile` QCC paths inconsistent — pass `QCC=` explicitly; on Windows use
MSYS2 (sibling skill `nuclide-windows-build`).

### 10. Milestones (vertical slice first, each independently verifiable)

1. **Skeleton compiles** — empty class/entity registered in the right `.src`
   list(s) + QUAKED block; compile the touched module, 0 warnings.
2. **Server behaviour in-engine** — single-player scenario from §0.
3. **Networked/predicted** (if applicable) — two-client check; no visible
   prediction divergence, no client-authoritative state.
4. **Editor/save/docs polish** — `entities.def` verified, save/load round-trip,
   docs updated.

Verification per milestone: exact compile command (`make -C base/src/server
QCC="$PWD/fteqcc"` shape, from a sh shell — see `AGENTS.md`), `grep` of
`entities.def`, named manual scenarios. There is no test suite/CI; don't
invent test commands.

### 11. Open decisions

Only owner-owned items (scope cuts, gameplay tuning, MP requirement), each with
a recommended default. Close by offering `nuclide-grill-me` on the plan.

## Output template

Goal & non-goals · Acceptance test · Recon findings (existing systems reused) ·
Placement & VM(s) · Shape/mechanism · State flow & networking channel ·
Entity contract (if any) · File/includelist table · Config/content · Docs ·
Risks/landmines · Milestones with verification · Open decisions.
