# Coding Style & Best Practices {#codingstyle}

Conventions for writing Nuclide QuakeC, distilled from `src/` and the sample
game in `base/`. When in doubt, match the file you are editing — subsystems
(sdk classes, `gs-entbase` entities, game rules) each have their own local
dialect, and consistency with neighbouring code wins over uniformity.

## Guiding Principles

- **Customize by overriding, not by forking.** Games are built by overriding
  virtual methods of Nuclide system classes (e.g. `ncPlayer` physics) and by
  configuration — see @ref systemclasses. Avoid private APIs: they can break
  without notice (@ref systemclasses).
- **Prefer data over code.** Fine-tune objects with decl files
  (`<game>/decls/`, e.g. assigning a `spawnclass` in a player decl) instead
  of recompiling for every content variant (@ref gettingstarted).
- **Game code goes in the game, SDK code in `src/`.** Put game-specific
  behaviour in `<game>/src/`; only SDK-wide changes belong in `src/`.
- **Respect the server/client split.** Server (SSQC) is authoritative;
  client (CSQC) is presentation. Shared code (movement, weapons) exists so
  both sides predict identically — see @ref progs.

## File Layout & Compilation

- Compilation is **includelist-driven, not globbed**: a new `.qc`/`.h` does
  nothing until added to the relevant `*.src`/`include.src`, in dependency
  order. Each module's `progs.src` sets `#pragma target`, `progs_dat`, and
  every new file must land in the right list (client, server, shared, menus,
  rules, maps have separate lists).
- System classes (`src/client|server|shared|platform`) use a **`.h`/`.qc`
  pair**: the header holds the class declaration, virtuals, typedefs and the
  `/** @defgroup ... @{ */` documentation block; the `.qc` holds the
  `ClassName::Method()` implementations.
- `gs-entbase` entities are **single-file**: `<classname>.qc` contains the
  `/*!QUAKED` block, the class declaration and its implementation together.
  The filename *is* the entity classname (`ambient_generic.qc` →
  `ambient_generic`), spawned via the engine's `spawnfunc_<classname>`.
- `.h` files are not header-only in the C sense: they legitimately contain
  macros, typedefs and small inline helpers (see `src/common/common.h`,
  `src/shared/defs.h`). Include them early in the includelist.

## Naming

| Thing | Convention | Examples |
|---|---|---|
| System classes | `nc` + PascalCase | `ncEntity`, `ncPlayer`, `ncGameRules`, `ncTalkMonster` |
| Entity classnames/files | snake_case, file = classname | `ambient_generic`, `func_wall` |
| Methods | PascalCase verbs | `SpawnKey`, `Precache`, `Restore`, `ReceiveEntity` |
| Free functions | `Module_Function` or PascalCase per subsystem | `Camera_RunBob`, `DM_PlayerSpawn`, `GameLibrary_Init` |
| Member fields | `m_<type><Name>` | `m_flVolume`, `m_strActivePath`, `m_bToggle`, `m_vecPredictedVelocity`, `m_iCycle` |
| Globals | `g_` prefix | `g_grMode`, `g_seats`, `g_camBobVars` |
| Pointers | `p` prefix | `pSeat`, `pCamBob` |
| Cvars | `autocvar_*` | `autocvar_g_logLevel`, `autocvar(v_cambob, 1, "...")` |
| Constants / enum values | UPPER_SNAKE | `LOGLEVEL_DEBUG`, `SEARCH_NAMESORT` |
| Enum typedefs | trailing `_t` | `logLevel_t`, `searchFlags_t` |

Literals: floats carry the `f` suffix (`0.0f`, `330.0f`); `true`/`false` are
macros for `1`/`0` (`bool` is a float — see `src/common/common.h`); the null
string/entity is `__NULL__`, never `""`/`0` checks of your own invention.

## Formatting

- **Tabs** for indentation.
- Return type and function name on separate lines, opening brace on its own
  line for functions and class definitions; control-flow braces stay on the
  `if`/`switch` line:

```
void
ambient_generic::SpawnKey(string strKey, string setValue)
{
	switch (strKey) {
	case "message":
		m_strSpawnPath = setValue;
		break;
	}
}
```

- Comments: `/* ... */` blocks; `/** ... */` for Doxygen (`@brief`, `@param`,
  `@return`, `@ingroup`, `<` trailing member docs); `/*!QUAKED ... */` only
  for the machine-read entity definition (below).
- Every new source file starts with the ISC license header from `COPYING`
  (`Copyright (c) <years> Vera Visions LLC`).

## Classes

- Inherit the closest fitting base: `ncEntity` → `ncRenderableEntity` →
  `ncSurfacePropEntity` → `ncPhysicsEntity`; `ncMonster` → `ncTalkMonster`
  (@ref systemclasses). Customise by overriding virtuals; call `super::` when
  extending a framework hook (e.g. `super::Save(handle)`).
- Constructor is named after the class
  (`void ambient_generic::ambient_generic(void)`) and initialises every
  member, strings/entities to `__NULL__`.
- Declare internals under `private:`; expose behaviour through virtuals.
- Replicated/predicted fields use the macros from `src/shared/defs.h`
  (`PREDICTED_FLOAT(m_flVolume)`, `NETWORKED_STRING(...)`) instead of
  hand-rolled `*_net` field pairs.
- Guard side-specific code with `#ifdef SERVER` / `#ifdef CLIENT` /
  `#ifdef MENU` — shared files compile into multiple VMs. Server-only hooks
  (`Save`, `Restore`, `SpawnKey`, `Precache`) and client-only hooks
  (`ReceiveEntity`, `Draw`) follow this pattern in `gs-entbase` entities.

## Entities

- The `/*!QUAKED name (color) (mins) (maxs) flags ... */` block is
  **machine-read** by `Tools/make_mapdef.sh` to generate the Radiant
  `entities.def` — it is documentation and editor contract in one. Keep the
  KEYS/SPAWNFLAGS sections accurate when keys change; regenerate with
  `make <game>/scripts/entities.def`, never hand-edit the generated file.
- **New entities must be set up for map editors** before they are done: add
  the file to the correct `gs-entbase` list (`client.src`/`server.src`/
  `shared.src`), write the `/*!QUAKED` block, compile, regenerate
  `entities.def` (plus `make defs` to install into Radiant/NetRadiant
  gamepacks), and verify the entity appears in `entities.def`. An entity
  that compiles but is not in `entities.def` cannot be placed in editors.
- Map keys arrive via `SpawnKey(string key, string value)` as strings:
  convert with `stof()`/`ReadInt()`/`ReadFloat()` rather than caching raw
  strings, and handle GoldSrc/Source legacy aliases explicitly where the
  entity historically supported them.
- `Save(float handle)` / `Restore(string key, string value)` are a matched
  pair (server-only): **every** persisted field must appear in both, and
  `Restore` must end in `default: super::Restore(...)`.

## Cvars & Logging

- Declare cvars as `var <type> autocvar_<name> = <default>;` (the dominant
  form) or the older call form `autocvar(name, default, "description")`
  where surrounding code uses it; match the local file.
- Log through `ncLog`/`ncWarning`/`ncError`/`NSAssert` from
  `src/common/common.h` (gated by `autocvar_g_logLevel`; set `g_logLevel 3`
  for debug output) instead of raw `print()`. Wrap initialisation routines
  in `InitStart()`/`InitEnd()`.

## Before You Submit

- Compile the touched module and require **0 warnings** (see @ref building);
  a new file that isn't in any includelist silently isn't compiled at all.
- `base/**/*.dat` outputs are tracked prebuilt artifacts — a rebuild dirties
  them; check `git status` and keep or revert deliberately.
- New manual pages must be added to the `INPUT` list in `Doxyfile`.
- Contributions must be your own original code (@ref contributing).
