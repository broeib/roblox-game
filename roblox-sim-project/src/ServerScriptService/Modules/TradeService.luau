-- Player-to-player frog trading (server authoritative).
-- Flow: request -> accept -> both build offers -> both READY -> short review -> both CONFIRM -> atomic swap.
-- Any offer change clears READY/CONFIRM, so nobody can swap items out at the last second.
-- Frogs can come from Robux-bought luck/coins, so both players need PolicyService IsPaidItemTradingAllowed
-- (set as the TradeAllowed attribute by MonetizationService).
local AnalyticsService = game:GetService("AnalyticsService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local ServerScriptService = game:GetService("ServerScriptService")

local GameConfig = require(ReplicatedStorage.Shared.GameConfig)
local DataService = require(ServerScriptService.Modules.DataService)
local PlotService = require(ServerScriptService.Modules.PlotService)
local GameService = require(ServerScriptService.Modules.GameService)

local Remotes = ReplicatedStorage:WaitForChild("Remotes")
local TradeUpdate = Remotes:WaitForChild("TradeUpdate") :: RemoteEvent
local Notify = Remotes:WaitForChild("Notify") :: RemoteEvent

local MAX_ITEMS = 9
local REQUEST_TTL = 20
local REVIEW_SECONDS = 3
local REQUEST_COOLDOWN = 3
local OFFER_COOLDOWN = 0.1

type Trade = {
	a: Player,
	b: Player,
	offers: { [Player]: { number } },
	ready: { [Player]: boolean },
	confirmed: { [Player]: boolean },
	phase: string, -- "offer" | "review"
	reviewAt: number,
}

local TradeService = {}
local tradeOf: { [Player]: Trade } = {}
local requests: { [Player]: { [Player]: number } } = {} -- target -> sender -> expiry (os.clock)
local lastRequest: { [Player]: number } = {}
local lastOffer: { [Player]: number } = {}

local function partner(t: Trade, p: Player): Player
	return if t.a == p then t.b else t.a
end

-- multiset subset: every code in offer is backed by a distinct owned, UNLOCKED frog
local function hasAll(units: { number }, offer: { number }, locked: { [string]: number }?): boolean
	local counts: { [number]: number } = {}
	for _, c in units do
		counts[c] = (counts[c] or 0) + 1
	end
	if locked then
		for k, n in locked do
			local c = tonumber(k)
			if c and counts[c] then
				counts[c] = math.max(0, counts[c] - n)
			end
		end
	end
	for _, c in offer do
		if (counts[c] or 0) <= 0 then
			return false
		end
		counts[c] -= 1
	end
	return true
end

local function canTrade(p: Player): (boolean, string?)
	if not p.Parent then
		return false, "left the game"
	end
	if p:GetAttribute("Ready") ~= true then
		return false, "is still loading"
	end
	if p:GetAttribute("TradeAllowed") ~= true then
		return false, "can't trade (not available in their region)"
	end
	return true
end

local function payload(t: Trade, p: Player)
	local o = partner(t, p)
	return {
		partnerId = o.UserId,
		partnerName = o.DisplayName,
		mine = t.offers[p],
		theirs = t.offers[o],
		myReady = t.ready[p] == true,
		theirReady = t.ready[o] == true,
		myConfirm = t.confirmed[p] == true,
		theirConfirm = t.confirmed[o] == true,
		phase = t.phase,
		reviewAt = t.reviewAt,
	}
end

local function push(t: Trade)
	for _, p in { t.a, t.b } do
		if p.Parent then
			TradeUpdate:FireClient(p, "state", payload(t, p))
		end
	end
end

local function close(t: Trade, reason: string, by: Player?)
	if tradeOf[t.a] ~= t then
		return
	end
	tradeOf[t.a] = nil
	tradeOf[t.b] = nil
	for _, p in { t.a, t.b } do
		if p.Parent then
			TradeUpdate:FireClient(p, "closed", if by == p then "You cancelled the trade" else reason)
		end
	end
end

local function resetReady(t: Trade)
	t.ready = {}
	t.confirmed = {}
	t.phase = "offer"
	t.reviewAt = 0
end

-- Simulate both sides (including auto-merges) so nobody ends over the plot cap or with zero frogs.
local function validate(t: Trade): (boolean, string?)
	if #t.offers[t.a] + #t.offers[t.b] == 0 then
		return false, "Add at least one frog first"
	end
	for _, p in { t.a, t.b } do
		local d = DataService.Get(p)
		local o = partner(t, p)
		if not d then
			return false, "Trade failed - try again"
		end
		if not hasAll(d.Units, t.offers[p], d.Locked) then
			return false, p.DisplayName .. " no longer has those unlocked frogs"
		end
		local sim = table.clone(d.Units)
		for _, c in t.offers[p] do
			table.remove(sim, table.find(sim, c) :: number)
		end
		for _, c in t.offers[o] do
			table.insert(sim, c)
		end
		GameService.ApplyMerges(sim)
		local cap = GameService.UnitCap(p)
		if #sim > cap then
			return false, string.format("%s's plot would go over %d frogs", p.DisplayName, cap)
		end
		if #sim < 1 then
			return false, p.DisplayName .. " has to keep at least 1 frog"
		end
	end
	return true
end

local function execute(t: Trade)
	local ok, why = validate(t)
	if not ok then
		resetReady(t)
		push(t)
		for _, p in { t.a, t.b } do
			Notify:FireClient(p, "error", why)
		end
		return
	end
	-- both sides validated above; the swap below never yields, so it is atomic on this server
	local results = {}
	for _, p in { t.a, t.b } do
		local d = DataService.Get(p)
		local o = partner(t, p)
		for _, c in t.offers[p] do
			table.remove(d.Units, table.find(d.Units, c) :: number)
		end
		local newCodes = {}
		local function discover(c: number)
			local eggIdx = GameConfig.Decode(c)
			local egg = GameConfig.Eggs[eggIdx]
			if egg and not GameService.EggAvailable(d, egg) then
				return -- ADR-0002: soft-capped traded frog doesn't grant Index bonus until Egg Family is unlocked
			end
			for _, k in { c, c % 100 } do -- mutated frogs also fill their base Index entry
				if not d.Index[tostring(k)] then
					d.Index[tostring(k)] = true
					if k == c then
						table.insert(newCodes, c)
					end
				end
			end
		end
		for _, c in t.offers[o] do
			table.insert(d.Units, c)
			discover(c)
		end
		local merges = GameService.ApplyMerges(d.Units)
		for _, m in merges do
			discover(m[2])
		end
		d.TradesDone = (d.TradesDone or 0) + 1
		if (tonumber(d.Buddy) or 0) > 0 and not table.find(d.Units, d.Buddy) and not table.find(d.Sanctuary or {}, d.Buddy) then
			d.Buddy = 0
		end
		results[p] = { gave = t.offers[p], got = t.offers[o], merges = merges, newCodes = newCodes, partnerName = o.DisplayName }
	end
	tradeOf[t.a] = nil
	tradeOf[t.b] = nil
	for _, p in { t.a, t.b } do
		local d = DataService.Get(p)
		PlotService.RenderUnits(p, d.Units)
		GameService.Sync(p)
		TradeUpdate:FireClient(p, "done", results[p])
		task.spawn(DataService.SaveNow, p) -- persist both sides right away
		pcall(function()
			AnalyticsService:LogCustomEvent(p, "TradeCompleted", 1)
		end)
		GameService.CheckTutorial(p)
	end
end

local function start(a: Player, b: Player)
	local t: Trade = {
		a = a,
		b = b,
		offers = { [a] = {}, [b] = {} },
		ready = {},
		confirmed = {},
		phase = "offer",
		reviewAt = 0,
	}
	tradeOf[a] = t
	tradeOf[b] = t
	if requests[a] then
		requests[a][b] = nil
	end
	if requests[b] then
		requests[b][a] = nil
	end
	push(t)
end

function TradeService.Action(player: Player, action: any, arg: any)
	if typeof(action) ~= "string" then
		return
	end
	local now = os.clock()
	if action == "request" then
		local target = typeof(arg) == "number" and Players:GetPlayerByUserId(arg) or nil
		if not target or target == player or tradeOf[player] then
			return
		end
		if now - (lastRequest[player] or 0) < REQUEST_COOLDOWN then
			Notify:FireClient(player, "error", "Wait a moment before sending another request")
			return
		end
		for _, p in { player, target } do
			local ok, why = canTrade(p)
			if not ok then
				Notify:FireClient(player, "error", (if p == player then "You " else p.DisplayName .. " ") .. (why :: string))
				return
			end
		end
		if tradeOf[target] then
			Notify:FireClient(player, "error", target.DisplayName .. " is already trading")
			return
		end
		lastRequest[player] = now
		-- they already asked us: just open the trade
		local mine = requests[player]
		if mine and mine[target] and mine[target] > now then
			start(target, player)
			return
		end
		requests[target] = requests[target] or {}
		requests[target][player] = now + REQUEST_TTL
		TradeUpdate:FireClient(target, "request", { fromId = player.UserId, fromName = player.DisplayName, ttl = REQUEST_TTL })
		Notify:FireClient(player, "info", "Trade request sent to " .. target.DisplayName)
	elseif action == "respond" then
		if typeof(arg) ~= "table" or typeof(arg.fromId) ~= "number" then
			return
		end
		local from = Players:GetPlayerByUserId(arg.fromId)
		local list = requests[player]
		local expiry = from and list and list[from]
		if not from or not expiry then
			return
		end
		list[from] = nil
		if arg.accept ~= true then
			Notify:FireClient(from, "info", player.DisplayName .. " declined your trade")
			return
		end
		if expiry < now then
			Notify:FireClient(player, "error", "That trade request expired")
			return
		end
		if tradeOf[player] or tradeOf[from] then
			Notify:FireClient(player, "error", "Someone is already in a trade")
			return
		end
		for _, p in { player, from } do
			if not canTrade(p) then
				Notify:FireClient(player, "error", "Trade unavailable right now")
				return
			end
		end
		start(from, player)
	else
		local t = tradeOf[player]
		if not t then
			return
		end
		if action == "offer" then
			if typeof(arg) ~= "table" or #arg > MAX_ITEMS or now - (lastOffer[player] or 0) < OFFER_COOLDOWN then
				return
			end
			lastOffer[player] = now
			local list = {}
			for i = 1, #arg do
				local c = arg[i]
				if typeof(c) ~= "number" or c ~= math.floor(c) then
					return
				end
				table.insert(list, c)
			end
			local d = DataService.Get(player)
			if not d or not hasAll(d.Units, list, d.Locked) then
				Notify:FireClient(player, "error", "Unlock a frog in My Frogs before trading it")
				return
			end
			t.offers[player] = list
			resetReady(t)
			push(t)
		elseif action == "ready" then
			if t.phase ~= "offer" then
				return
			end
			if arg == true then
				local ok, why = validate(t)
				if not ok then
					Notify:FireClient(player, "error", why)
					return
				end
			end
			t.ready[player] = arg == true
			if t.ready[t.a] and t.ready[t.b] then
				t.phase = "review"
				t.reviewAt = workspace:GetServerTimeNow() + REVIEW_SECONDS
			end
			push(t)
		elseif action == "confirm" then
			if t.phase ~= "review" or workspace:GetServerTimeNow() < t.reviewAt - 0.25 then
				return
			end
			t.confirmed[player] = true
			if t.confirmed[t.a] and t.confirmed[t.b] then
				execute(t)
			else
				push(t)
			end
		elseif action == "cancel" then
			close(t, player.DisplayName .. " cancelled the trade", player)
		end
	end
end

function TradeService.Cleanup(player: Player)
	local t = tradeOf[player]
	if t then
		close(t, player.DisplayName .. " left the game")
	end
	requests[player] = nil
	for _, list in requests do
		list[player] = nil
	end
	lastRequest[player] = nil
	lastOffer[player] = nil
end

-- Studio QA: is this player mid-trade?
function TradeService.Debug(player: Player)
	local t = tradeOf[player]
	return t and payload(t, player) or nil
end

return TradeService
