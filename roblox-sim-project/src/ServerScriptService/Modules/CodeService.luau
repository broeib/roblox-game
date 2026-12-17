-- Promo codes (server-only). One code per TikTok so installs can be attributed.
-- Each code: 500 coins + 1 free Rare Egg, once per player.
-- Tracking: AnalyticsService custom event "PromoCodeRedeemed" broken down by CustomField01 = code
-- (Creator Hub > Analytics > Custom Events) + an exact running tally in DataStore "PromoCodeTally".
local AnalyticsService = game:GetService("AnalyticsService")
local DataStoreService = game:GetService("DataStoreService")
local ServerScriptService = game:GetService("ServerScriptService")

local DataService = require(ServerScriptService.Modules.DataService)
local GameService = require(ServerScriptService.Modules.GameService)

local CodeService = {}

CodeService.Codes = {
	FROGLUCK = { Coins = 150, FreeRareEggs = 1, LuckMinutes = 10, Source = "TikTok Video 1" },
	SECRETFROG = { Coins = 150, FreeRareEggs = 1, LuckMinutes = 10, Source = "TikTok Video 2" },
	MOCHIWIN = { Coins = 150, FreeRareEggs = 1, LuckMinutes = 10, Source = "TikTok Video 3" },
}

local tally: DataStore? = nil
pcall(function()
	tally = DataStoreService:GetDataStore("PromoCodeTally")
end)

local lastAttempt: { [Player]: number } = {}

function CodeService.Redeem(player: Player, raw: any): (boolean, string)
	if typeof(raw) ~= "string" or #raw > 40 then
		return false, "Invalid code"
	end
	local now = os.clock()
	if now - (lastAttempt[player] or 0) < 1 then
		return false, "Slow down!"
	end
	lastAttempt[player] = now
	local code = string.upper((raw:gsub("%s+", "")))
	local reward = CodeService.Codes[code]
	if not reward then
		return false, "Invalid code"
	end
	local data = DataService.Get(player)
	if not data then
		return false, "Still loading, try again"
	end
	if data.RedeemedCodes[code] then
		return false, "Already redeemed"
	end
	data.RedeemedCodes[code] = os.time()
	data.Coins += reward.Coins
	data.FreeRareEggs = (data.FreeRareEggs or 0) + reward.FreeRareEggs
	if reward.LuckMinutes and reward.LuckMinutes > 0 then
		data.LuckBoostUntil = math.max(os.time(), data.LuckBoostUntil or 0) + reward.LuckMinutes * 60
	end
	GameService.Sync(player)

	pcall(function()
		AnalyticsService:LogCustomEvent(player, "PromoCodeRedeemed", 1, {
			[Enum.AnalyticsCustomFieldKeys.CustomField01.Name] = code,
		})
	end)
	if tally then
		task.spawn(function()
			pcall(function()
				(tally :: DataStore):IncrementAsync(code, 1)
			end)
		end)
	end
	print(string.format("[Codes] %d redeemed %s (%s)", player.UserId, code, reward.Source))
	return true, string.format("+%d Coins + %d FREE Rare Egg + %dm 2x Luck!", reward.Coins, reward.FreeRareEggs, reward.LuckMinutes or 0)
end

-- Read current totals (e.g. from the command bar in a live server or Studio with API access)
function CodeService.GetTallies(): { [string]: number }
	local out = {}
	for code in CodeService.Codes do
		local ok, v = pcall(function()
			return tally and (tally :: DataStore):GetAsync(code)
		end)
		out[code] = ok and v or -1
	end
	return out
end

function CodeService.Cleanup(player: Player)
	lastAttempt[player] = nil
end

return CodeService
