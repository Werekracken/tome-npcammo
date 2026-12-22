-- ToME runs addons on LuaJIT (Lua 5.1).
std = "luajit"
codes = true
max_line_length = false

exclude_files = {
  ".luarocks",
  ".install",
  "tests/vendor",
}

-- Game callbacks get arguments fixed by the game that are often unused.
unused_args = false

-- Extensions provided by the T-Engine4 environment.
read_globals = {
  table = { fields = { "clone", "get" } },
  "_t", "util", "rng", "core", "game", "engine",
}

-- init.lua declares the addon by setting these globals; any other global there
-- (for example a typo such as `superloads = true`) is reported.
files["init.lua"] = {
  globals = {
    "long_name", "short_name", "for_module", "version", "addon_version",
    "weight", "author", "tags", "homepage", "description",
    "superload",
  },
}

-- Superloaded files extend the game's file with loadPrevious.
files["superload/"] = {
  read_globals = { "loadPrevious" },
}
