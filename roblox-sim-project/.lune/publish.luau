--!strict
-- Publish build/MochiFrogs.rbxl to the live game through Open Cloud (no Studio needed).
--
--   lune run publish -- --confirm
--
-- Safety checks, in order:
--   1. Builds the place from place/Map.rbxl + src/.
--   2. Downloads the latest saved version and refuses if its map differs from
--      place/Map.rbxl, because publishing would wipe those unpulled Studio edits.
--      (--force skips this.)
--   3. Refuses if the place has instance types the API can't publish
--      (SurfaceAppearance etc.) unless --allow-studio-only-types is passed.
--      Roblox docs: those must be published from Studio after they change.
--
-- Needs ROBLOX_API_KEY with universe:publish (and legacy-asset:manage for step 2).
local fs = require("@lune/fs")
local net = require("@lune/net")
local process = require("@lune/process")
local roblox = require("@lune/roblox")
local serde = require("@lune/serde")
local task = require("@lune/task")
local Place = require("./lib/place")

Place.requireProjectRoot()
local args = Place.args()
if not args.confirm then
	Place.fail("this publishes to the live game; rerun with --confirm")
end
local key = Place.apiKey()
local cfg = Place.config()

local build = process.exec("lune", { "run", "build" }, { stdio = "inherit" })
if not build.ok then
	Place.fail("build failed")
end
local bytes = fs.readFile("build/MochiFrogs.rbxl")

if not args.force then
	local live = roblox.deserializePlace(Place.download(nil))
	if not Place.sameMap(live, roblox.deserializePlace(fs.readFile(Place.MAP_PATH))) then
		Place.fail("Studio has map edits that are not in place/Map.rbxl. Run `lune run pull`, commit, then publish (or pass --force to discard them).")
	end
end

local STUDIO_ONLY = { "SurfaceAppearance", "PartOperation", "EditableMesh", "EditableImage", "BaseWrap" }
local found: { [string]: number } = {}
for _, d in roblox.deserializePlace(bytes):GetDescendants() do
	for _, cls in STUDIO_ONLY do
		if d:IsA(cls) then
			found[cls] = (found[cls] or 0) + 1
		end
	end
end
if next(found) and not args["allow-studio-only-types"] then
	local parts = {}
	for cls, n in found do
		table.insert(parts, `{n} {cls}`)
	end
	Place.fail(
		"place contains "
			.. table.concat(parts, ", ")
			.. ", which the Open Cloud publish API does not update. Publish from Studio instead, or pass --allow-studio-only-types if none of them changed."
	)
end

local boundary = "----mochifrogs" .. tostring(math.random(1e9))
local request = serde.encode("json", { assetId = tonumber(cfg.placeId), assetType = "Place", published = true })
local body = table.concat({
	`--{boundary}\r\nContent-Disposition: form-data; name="request"\r\n\r\n{request}\r\n`,
	`--{boundary}\r\nContent-Disposition: form-data; name="fileContent"; filename="MochiFrogs.rbxl"\r\nContent-Type: application/octet-stream\r\n\r\n`,
	bytes,
	`\r\n--{boundary}--\r\n`,
})
local res = net.request({
	url = "https://apis.roblox.com/assets/v1/assets/" .. cfg.placeId,
	method = "PATCH",
	headers = { ["x-api-key"] = key, ["content-type"] = "multipart/form-data; boundary=" .. boundary },
	body = body,
})
if not res.ok then
	Place.fail(`publish returned {res.statusCode}: {res.body}`)
end
local op = serde.decode("json", res.body).path
print("Upload accepted: " .. op)

for _ = 1, 60 do
	task.wait(2)
	local poll = net.request({ url = "https://apis.roblox.com/assets/v1/" .. op, method = "GET", headers = { ["x-api-key"] = key } })
	local status = serde.decode("json", poll.body)
	if status.done then
		if status.error then
			Place.fail("publish failed: " .. serde.encode("json", status.error))
		end
		print(`Published version {status.response.revisionId}.`)
		print("Team Create note: open Studio sessions keep their own copy; reopen the place before saving again.")
		process.exit(0)
	end
end
Place.fail("timed out waiting for " .. op)
