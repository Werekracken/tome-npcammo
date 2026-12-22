# Testing

How this addon is tested and why. The approach comes from the [Gnomes addon](https://github.com/Werekracken/tome-gnomes/blob/main/TESTING.md), which also explains how to use it in other Tales of Maj'Eyal (ToME) addons.

## Intent

The most coverage and impact from a small number of tests. Each test should protect something that matters to players, ideally several things at once, and cost little to keep up to date. Cover what the addon is for first, then what could spoil a game, such as errors or lost items. Skip rare cases with little effect, and anything another test already covers.

- **Test behavior:** an enemy gets an item that fits, once, without losing what it had, and nobody else gets anything.
- **Don't test data:** which gem or quiver comes out of ToME's lists is up to ToME.
- **Leave to playtesting:** whether enemies then use their talents well, and balance.

## Running the checks

Run them before committing **and after every ToME update**.

| Check | What it catches | Windows | Linux | CI (Linux) |
|---|---|---|---|---|
| Luacheck | Typos in names, unused code | Yes | Yes | Yes |
| Unit tests | Bugs in the addon's own logic | Yes | Yes | Yes |
| Integration tests | ToME changing something the addon relies on | Yes, needs ToME and Embers of Rage | No | No |

### Windows

Install LuaJIT with `winget install DEVCOM.LuaJIT`, and put [`luacheck.exe`](https://github.com/lunarmodules/luacheck/releases) in a folder on your PATH. Then this runs everything:

```powershell
powershell -ExecutionPolicy Bypass -File ./Tools/Check.ps1
```

The integration tests look for ToME in the default Steam folder. If yours is elsewhere, set `TOME_DIR` to the folder that contains `t-engine.exe`. If ToME or Embers of Rage (for its steamguns) isn't found, they fail. Without the game, add `-SkipIntegration` to run everything else.

### Linux

Install LuaJIT and Luacheck, for example from your distribution's packages or LuaRocks. Then, from the repo's root folder:

```bash
luacheck .
luajit tests/run.lua unit
```

The integration tests are Windows only: `tests/support/gamecode.lua` uses Windows paths and Windows' own `tar`.

## Approach

**Load the real addon file.** `tests/support/engine.lua` supplies small stand-ins for what `Actor.lua` expects from ToME, such as `loadPrevious` and `game`. The addon's code isn't rearranged to suit the tests. Using a global with no stub is an error, not a silent `nil`.

**Run the same scenarios twice.** The danger with stubs is that ToME changes, they don't, and the tests keep passing. So the scenarios in `tests/cases/quiver_behavior.lua` are written once and run on two worlds from `tests/support/worlds.lua`:

- `simple` (unit): a short imitation of ToME's quiver checks, inventory and object lists.
- `real` (integration): ToME's own quiver checks, inventory, stacking and item selection code, with its real gems, ammunition and launchers, including steamguns. Some of ToME's code around these stays stubbed, such as weighing rarity by level, adding egos and the effects of wearing an item.

If the imitation goes stale, the two disagree. `tests/cases/game_assumptions.lua` checks the few remaining things the addon takes for granted, such as `no_drop` items not being dropped.

**Read the game's files, don't start the game.** ToME's archives (`.team`, `.teae`, `.teaac`) are zip files. `tests/support/gamecode.lua` reads single files from them with Windows' own `tar`, and can compile individual ToME functions to run in a test. No game code is copied into this repo.

**Fail quickly and say what broke.** Check ToME's text with `gamecode.assertHas`, not LuaUnit's own text checks such as `assertStrContains`. Those put the whole text in the failure message, and with a large file can take minutes to report it, which looks like a hang.

## Decisions

| Decision | Why |
|---|---|
| LuaJIT, not Lua 5.3 or later | ToME embeds LuaJIT 2.0.2 (Lua 5.1). Lua 5.3 and later accept code that breaks in the game. |
| LuaUnit, not busted | LuaUnit is one Lua file, kept in `tests/vendor`. busted needs LuaRocks and compiled modules, which is awkward on Windows. |
| Integration tests don't run on CI | They need ToME and its DLCs, which can't be put on a public server. |
| Integration tests fail, not skip, when ToME isn't found | A check that quietly didn't run looks the same as one that passed. |
| `tests/`, `Tools/` and this file stay out of the released addon | Players don't need them. ToME loads only `init.lua` and `superload`, so copy just those. |

## Adding a test

1. Add a scenario to `tests/cases/quiver_behavior.lua`, and it runs in both suites. For something ToME's files must contain, add to `tests/cases/game_assumptions.lua` and check it with `gamecode.assertHas`. Put a new test file in `tests/cases`, say at the top which suites it runs in, and add it to them in `tests/run.lua`.
2. If it needs a new stub, keep it to a few lines, and add ToME's real function to `real`.
3. **Break the addon on purpose and check that the test fails.** For a bug fix, check that it fails without the fix.

If an integration test fails after a ToME update, a `game_assumptions` failure names what changed. A `quiver_behavior` failure that the unit suite doesn't have means ToME's code no longer behaves like the imitation, or now uses something the tests don't stub. Fix the addon and its stub together, then playtest that feature.
