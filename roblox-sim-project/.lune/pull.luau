--!strict
-- Snapshot the Studio map into place/Map.rbxl so it is versioned in git.
--
--   lune run pull                  -- latest saved version on Roblox (needs ROBLOX_API_KEY)
--   lune run pull -- --file X.rbxl -- a place file saved from Studio (File > Save to File)
--   lune run pull -- --version 87  -- a specific saved version
--   lune run pull -- --code        -- ALSO overwrite src/ with the scripts in Studio.
--                                     Only for recovering edits someone made in Studio
--                                     instead of the repo; normally code flows repo -> Studio.
local fs = require("@lune/fs")
local roblox = require("@lune/roblox")
local Place = require("./lib/place")

Place.requireProjectRoot()
local args = Place.args()
local live, label = Place.loadLive(args)

local liveCode, unsupported = Place.codeFromPlace(live)
local drift = Place.diffCode(liveCode, Place.codeFromRepo())

if args.code then
	for _, line in drift do
		local path = string.match(line, "src/(.+)$") :: string
		if string.find(line, "only in repo", 1, true) then
			fs.removeFile(Place.SRC_DIR .. "/" .. path)
		else
			local dir = string.match(Place.SRC_DIR .. "/" .. path, "^(.*)/[^/]+$") :: string
			fs.writeDir(dir)
			fs.writeFile(Place.SRC_DIR .. "/" .. path, liveCode[path])
		end
		print("pulled " .. line)
	end
elseif #drift > 0 then
	print("Studio scripts differ from src/ (not touched; Rojo will overwrite Studio with src/):")
	for _, line in drift do
		print("  " .. line)
	end
	print("If the Studio side is the one you want, rerun with --code.")
end
for _, u in unsupported do
	print("warning: non-script instance inside a code folder (Rojo would delete it): " .. u)
end

-- only rewrite the snapshot when the map really changed, so saves that just reshuffle
-- engine UniqueIds don't produce a new binary to commit
if fs.isFile(Place.MAP_PATH) and Place.sameMap(live, roblox.deserializePlace(fs.readFile(Place.MAP_PATH))) then
	print(`Map unchanged ({label}).`)
else
	local bytes = Place.mapBytes(live)
	fs.writeDir("place")
	fs.writeFile(Place.MAP_PATH, bytes)
	print(`Wrote {Place.MAP_PATH} from {label} ({#bytes} bytes). Commit it.`)
end
