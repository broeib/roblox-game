--!strict
-- Shared helpers for the Studio <-> repo sync scripts (pull, check, build, publish).
--
-- Ownership split:
--   * Code lives in src/ and is the only copy that matters. Rojo (default.project.json)
--     mirrors it into Studio, and build.luau injects it into the place file.
--   * Everything else (Workspace, Lighting, ServerStorage, Remotes, Assets, ...) is the
--     "map". It is edited in Studio and snapshotted to place/Map.rbxl by pull.luau.
--
-- Run every script from roblox-sim-project/ (the folder with default.project.json).
local fs = require("@lune/fs")
local net = require("@lune/net")
local process = require("@lune/process")
local roblox = require("@lune/roblox")
local serde = require("@lune/serde")
local stdio = require("@lune/stdio")

local M = {}

M.MAP_PATH = "place/Map.rbxl"
M.SRC_DIR = "src"

-- Code roots: { place path, repo dir, clearWholeContainer }.
-- A "container" root (ServerScriptService, StarterPlayerScripts) is owned entirely by the repo;
-- ReplicatedStorage.Shared is owned as one folder, so Remotes/Assets beside it stay in the map.
type Root = { service: string, child: string?, dir: string }
local ROOTS: { Root } = {
	{ service = "ReplicatedStorage", child = "Shared", dir = "ReplicatedStorage/Shared" },
	{ service = "ServerScriptService", child = nil, dir = "ServerScriptService" },
	{ service = "StarterPlayer", child = "StarterPlayerScripts", dir = "StarterPlayer/StarterPlayerScripts" },
}
M.ROOTS = ROOTS

function M.fail(msg: string): never
	stdio.ewrite("error: " .. msg .. "\n")
	process.exit(1)
	error(msg)
end

function M.requireProjectRoot()
	if not fs.isFile("default.project.json") then
		M.fail("run this from roblox-sim-project/ (the folder with default.project.json)")
	end
end

function M.config(): { universeId: string, placeId: string }
	return serde.decode("json", fs.readFile("place/place.json"))
end

-- Parses "--flag value" and "--switch" style arguments.
function M.args(): { [string]: string | boolean }
	local out: { [string]: string | boolean } = {}
	local argv = process.args
	local i = 1
	while i <= #argv do
		local a = argv[i]
		if a == "--" then
			i += 1
			continue
		end
		local key = string.match(a, "^%-%-(.+)$")
		if not key then
			M.fail("unexpected argument " .. a)
		end
		local nxt = argv[i + 1]
		if nxt and not string.match(nxt, "^%-%-") then
			out[key :: string] = nxt
			i += 2
		else
			out[key :: string] = true
			i += 1
		end
	end
	return out
end

function M.apiKey(): string
	local key = process.env.ROBLOX_API_KEY
	if not key or key == "" then
		M.fail("set ROBLOX_API_KEY (Open Cloud key; see docs/SYNC.md for the scopes it needs)")
	end
	return key :: string
end

local ZSTD_MAGIC = "\x28\xB5\x2F\xFD"
local GZIP_MAGIC = "\x1F\x8B"

-- Downloads the place file Roblox has stored (the latest saved version, or `version`).
function M.download(version: string?): string
	local cfg = M.config()
	local url = "https://apis.roblox.com/asset-delivery-api/v1/assetId/" .. cfg.placeId
	if version then
		url ..= "/version/" .. version
	end
	local meta = net.request({ url = url, method = "GET", headers = { ["x-api-key"] = M.apiKey() } })
	if not meta.ok then
		M.fail(`asset delivery returned {meta.statusCode}: {meta.body}`)
	end
	local location = serde.decode("json", meta.body).location
	local file = net.request({ url = location, method = "GET", options = { decompress = false } })
	if not file.ok then
		M.fail(`place download returned {file.statusCode}`)
	end
	local body = file.body
	if string.sub(body, 1, 4) == ZSTD_MAGIC then
		body = serde.decompress("zstd", body)
	elseif string.sub(body, 1, 2) == GZIP_MAGIC then
		body = serde.decompress("gzip", body)
	end
	return body
end

-- --file <path.rbxl> reads a local place file (File > Save to File in Studio);
-- otherwise the latest saved version is downloaded (needs ROBLOX_API_KEY).
function M.loadLive(args: { [string]: string | boolean }): (roblox.DataModel, string)
	local file = args.file
	if type(file) == "string" then
		return roblox.deserializePlace(fs.readFile(file)), file
	end
	local version = if type(args.version) == "string" then args.version else nil
	return roblox.deserializePlace(M.download(version)), if version then `Roblox version {version}` else "latest saved version on Roblox"
end

local function rootInstance(game: roblox.DataModel, root: Root): roblox.Instance?
	local svc = game:GetService(root.service)
	if root.child then
		return svc:FindFirstChild(root.child)
	end
	return svc
end

local function suffix(inst: roblox.Instance): string
	if inst.ClassName == "Script" then
		return ".server.luau"
	elseif inst.ClassName == "LocalScript" then
		return ".client.luau"
	end
	return ".luau"
end

-- Every script under the code roots, keyed by its path under src/ (Rojo's naming rules).
-- `unsupported` lists non-script, non-folder instances there, which Rojo would delete.
function M.codeFromPlace(game: roblox.DataModel): ({ [string]: string }, { string })
	local files: { [string]: string } = {}
	local unsupported: { string } = {}
	local function walk(parent: roblox.Instance, dir: string)
		for _, c in parent:GetChildren() do
			if c:IsA("LuaSourceContainer") then
				local kids = c:GetChildren()
				if #kids > 0 then
					files[`{dir}/{c.Name}/init{suffix(c)}`] = (c :: any).Source
					walk(c, `{dir}/{c.Name}`)
				else
					files[`{dir}/{c.Name}{suffix(c)}`] = (c :: any).Source
				end
			elseif c.ClassName == "Folder" then
				walk(c, `{dir}/{c.Name}`)
			else
				table.insert(unsupported, c:GetFullName() .. " (" .. c.ClassName .. ")")
			end
		end
	end
	for _, root in M.ROOTS do
		local inst = rootInstance(game, root)
		if inst then
			walk(inst, root.dir)
		end
	end
	return files, unsupported
end

-- Every file under the code roots in src/, keyed the same way as codeFromPlace.
function M.codeFromRepo(): { [string]: string }
	local files: { [string]: string } = {}
	local function walk(dir: string)
		local full = M.SRC_DIR .. "/" .. dir
		if not fs.isDir(full) then
			return
		end
		for _, name in fs.readDir(full) do
			local rel = dir .. "/" .. name
			if fs.isDir(M.SRC_DIR .. "/" .. rel) then
				walk(rel)
			elseif string.match(name, "%.luau?$") then
				files[rel] = fs.readFile(M.SRC_DIR .. "/" .. rel)
			end
		end
	end
	for _, root in M.ROOTS do
		walk(root.dir)
	end
	return files
end

-- Compares two code sets. Returns sorted lines like "changed: X", "only in live: Y".
function M.diffCode(live: { [string]: string }, repo: { [string]: string }): { string }
	local lines = {}
	for path, src in live do
		if repo[path] == nil then
			table.insert(lines, "only in Studio: src/" .. path)
		elseif repo[path] ~= src then
			table.insert(lines, "different:      src/" .. path)
		end
	end
	for path in repo do
		if live[path] == nil then
			table.insert(lines, "only in repo:   src/" .. path)
		end
	end
	table.sort(lines)
	return lines
end

-- Removes the code (owned by src/) and Studio-only noise so the rest can be compared and committed.
function M.stripToMap(game: roblox.DataModel)
	for _, root in M.ROOTS do
		local inst = rootInstance(game, root)
		if inst then
			if root.child and root.service == "ReplicatedStorage" then
				inst:Destroy()
			else
				for _, c in inst:GetChildren() do
					c:Destroy()
				end
			end
		end
	end
	-- the editor camera moves every time someone looks around; Roblox recreates it at runtime
	local cam = game:GetService("Workspace"):FindFirstChildOfClass("Camera")
	if cam then
		cam:Destroy()
	end
end

-- Serialized map bytes for writing place/Map.rbxl (call stripToMap first).
function M.mapBytes(game: roblox.DataModel): string
	M.stripToMap(game)
	return roblox.serializePlace(game)
end

-- What the map *means*, for drift comparison: the stripped place as XML with UniqueId values
-- removed. Studio regenerates UniqueIds on some engine-owned instances (AvatarSettings rules,
-- PermissionsService, LuaWebService) on every save, so raw bytes differ even when nothing changed.
-- Both sides go through one binary save/load first: the binary format snaps near-identity
-- rotations (e.g. -4e-8 -> 0), so a stored Map.rbxl never byte-matches a fresh download.
function M.mapFingerprint(game: roblox.DataModel): string
	M.stripToMap(game)
	local canonical = roblox.deserializePlace(roblox.serializePlace(game))
	local xml = roblox.serializePlace(canonical, true)
	return (string.gsub(xml, "<UniqueId name=\"UniqueId\">%x*</UniqueId>", ""))
end

-- True when two places have the same map, ignoring code and save-to-save noise.
function M.sameMap(a: roblox.DataModel, b: roblox.DataModel): boolean
	return M.mapFingerprint(a) == M.mapFingerprint(b)
end

-- Moves the Rojo-built code into a map place, producing the full game.
function M.injectCode(map: roblox.DataModel, code: roblox.DataModel)
	for _, root in M.ROOTS do
		local from = rootInstance(code, root)
		if not from then
			continue
		end
		if root.child and root.service == "ReplicatedStorage" then
			local old = map:GetService(root.service):FindFirstChild(root.child)
			if old then
				old:Destroy()
			end
			from.Parent = map:GetService(root.service)
		else
			local to = rootInstance(map, root)
			if not to then
				M.fail("map is missing " .. root.service .. (if root.child then "." .. root.child else ""))
			end
			for _, c in (to :: roblox.Instance):GetChildren() do
				c:Destroy()
			end
			for _, c in from:GetChildren() do
				c.Parent = to
			end
		end
	end
end

return M
