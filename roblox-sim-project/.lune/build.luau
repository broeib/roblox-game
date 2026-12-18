--!strict
-- Build the full game (place/Map.rbxl + src/) into build/MochiFrogs.rbxl.
-- Open that file in Studio to test exactly what `lune run publish` would ship.
local fs = require("@lune/fs")
local process = require("@lune/process")
local roblox = require("@lune/roblox")
local Place = require("./lib/place")

Place.requireProjectRoot()
if not fs.isFile(Place.MAP_PATH) then
	Place.fail(`{Place.MAP_PATH} is missing; run \`lune run pull\` first`)
end
fs.writeDir("build")
local rojo = process.exec("rojo", { "build", "default.project.json", "--output", "build/code.rbxl" }, { stdio = "inherit" })
if not rojo.ok then
	Place.fail("rojo build failed")
end

local map = roblox.deserializePlace(fs.readFile(Place.MAP_PATH))
local code = roblox.deserializePlace(fs.readFile("build/code.rbxl"))
Place.injectCode(map, code)

-- the built place must contain exactly the repo's code
local drift = Place.diffCode(Place.codeFromPlace(map), Place.codeFromRepo())
if #drift > 0 then
	Place.fail("built place does not match src/:\n  " .. table.concat(drift, "\n  "))
end

fs.writeFile("build/MochiFrogs.rbxl", roblox.serializePlace(map))
fs.removeFile("build/code.rbxl")
print("Built build/MochiFrogs.rbxl")
