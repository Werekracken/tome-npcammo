-- Reads ToME's own Lua from the installed game, for the integration tests. ToME's archives
-- (.team, .teae, .teaac) are zip files, which Windows' own tar can read. Nothing is unpacked to disk.
-- Set TOME_DIR if ToME isn't in the default Steam folder.

local lu = require "vendor.luaunit"

local M = {}

local game_dir = (os.getenv("TOME_DIR") or [[C:\Program Files (x86)\Steam\steamapps\common\TalesMajEyal]]).."\\game\\"
local tar = (os.getenv("SystemRoot") or [[C:\Windows]])..[[\System32\tar.exe]]

local function exists(path)
	local f = io.open(path, "rb")
	if f then f:close() end
	return f ~= nil
end

local function run(command)
	local pipe = assert(io.popen('"'..command..'"', "rb")) -- cmd strips the outer quotes
	local output = pipe:read("*a")
	pipe:close()
	return (output:gsub("\r\n", "\n"))
end

local archives = {
	tome = "modules\\tome.team",
	ashes = "dlcs\\ashes-urhrok.teaac",
	cults = "dlcs\\cults.teaac",
	orcs = "dlcs\\orcs.teaac",
}

--- Fail the current test unless ToME, and any DLCs named, are installed. It doesn't skip: a check
-- that quietly didn't run looks the same as one that passed.
function M.need(...)
	for _, name in ipairs{"tome", ...} do
		local path = game_dir..archives[name]
		if not exists(path) then lu.fail("Can't find "..path..". Set TOME_DIR if ToME is in another folder.") end
	end
end

local cache = {}
local function read(archive, path)
	local key = archive..":"..path
	if not cache[key] then
		cache[key] = run(('"%s" -xOf "%s" "%s"'):format(tar, game_dir..archive, path))
		assert(cache[key] ~= "", "nothing at "..path.." in "..archive)
	end
	return cache[key]
end

--- The text of a file in ToME or a DLC. For a folder, the text of every file in it.
function M.tome(path) return read(archives.tome, path) end
function M.dlc(name, path) return read(archives[name], path) end

--- The text of a file in the engine.
function M.engine(path)
	archives.engine = archives.engine or "engines\\"..assert(
		run(('dir /b "%sengines\\te4-*.teae"'):format(game_dir)):match("[^\n]+"), "no engine found in "..game_dir)
	return read(archives.engine, path)
end

--- The paths of all files in a DLC.
function M.list(name) return run(('"%s" -tf "%s"'):format(tar, game_dir..archives[name])) end

--- The source of a method defined as function _M:name(...), and its parameters.
function M.source(text, name)
	local source, params = ("\n"..text):match("\n(function _M:"..name.."%(([^)]*)%).-\nend)\n")
	return assert(source, "ToME no longer defines "..name), params
end

--- Check that some of ToME's text contains expected (plain text, not a pattern). Use this instead of
-- LuaUnit's assertStrContains, which can take minutes to report a failure in a large file.
function M.assertHas(text, expected, where)
	if not text:find(expected, 1, true) then lu.fail((where or "ToME").." no longer has: "..expected) end
end

--- Compile the named methods from a file's text, to run in env. Returns them by name.
function M.functions(text, names, env)
	local methods = {}
	for _, name in ipairs(names) do
		local chunk = assert(loadstring("local _M = ...\n"..M.source(text, name), "="..name))
		setfenv(chunk, env)(methods)
	end
	return methods
end

return M
