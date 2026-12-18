--!strict
-- Fail (exit 1) if the game on Roblox does not match this checkout:
--   * every script in Studio must equal its file in src/, and
--   * the map (everything but code) must equal place/Map.rbxl.
--
--   lune run check                  -- latest saved version on Roblox (needs ROBLOX_API_KEY)
--   lune run check -- --file X.rbxl -- a local place file instead
--   lune run check -- --code-only   -- skip the map comparison
local fs = require("@lune/fs")
local process = require("@lune/process")
local roblox = require("@lune/roblox")
local Place = require("./lib/place")

Place.requireProjectRoot()
local args = Place.args()
local live, label = Place.loadLive(args)
local problems = 0

local liveCode, unsupported = Place.codeFromPlace(live)
local drift = Place.diffCode(liveCode, Place.codeFromRepo())
if #drift > 0 then
	problems += 1
	print(`CODE DRIFT between {label} and src/:`)
	for _, line in drift do
		print("  " .. line)
	end
	print("  Fix: connect Rojo in Studio (repo wins), or `lune run pull -- --code` (Studio wins).")
end
for _, u in unsupported do
	problems += 1
	print("UNSUPPORTED instance inside a code folder: " .. u)
end

if not args["code-only"] then
	if not fs.isFile(Place.MAP_PATH) then
		problems += 1
		print(`MAP MISSING: {Place.MAP_PATH} does not exist. Run \`lune run pull\`.`)
	elseif not Place.sameMap(live, roblox.deserializePlace(fs.readFile(Place.MAP_PATH))) then
		problems += 1
		print(`MAP DRIFT: the world in {label} differs from {Place.MAP_PATH}.`)
		print("  Fix: `lune run pull` and commit place/Map.rbxl (or revert the Studio edit).")
	end
end

if problems > 0 then
	process.exit(1)
end
print(`In sync: {label} matches src/` .. (if args["code-only"] then "." else ` and {Place.MAP_PATH}.`))
