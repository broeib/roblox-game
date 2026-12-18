-- Game passes, developer products (idempotent ProcessReceipt) and paid-random-item policy.
local AnalyticsService = game:GetService("AnalyticsService")
local HttpService = game:GetService("HttpService")
local MarketplaceService = game:GetService("MarketplaceService")
local PolicyService = game:GetService("PolicyService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local ServerScriptService = game:GetService("ServerScriptService")

local GameConfig = require(ReplicatedStorage.Shared.GameConfig)
local MonetizationConfig = require(ReplicatedStorage.Shared.MonetizationConfig)
local DataService = require(ServerScriptService.Modules.DataService)
local PlotService = require(ServerScriptService.Modules.PlotService)
local GameService = require(ServerScriptService.Modules.GameService)

local Remotes = ReplicatedStorage:WaitForChild("Remotes")
local Notify = Remotes:WaitForChild("Notify") :: RemoteEvent

local MonetizationService = {}

local MAX_RECEIPTS = 50

-- productId -> handler(player, data) ; handler returns true when granted
local productHandlers: { [number]: (Player, any) -> boolean } = {}

local function applyPassPerks(player: Player)
	player:SetAttribute("CashPassMultiplier", player:GetAttribute("OwnsCash2x") and 2 or 1)
	player:SetAttribute("AutoCollect", player:GetAttribute("OwnsAutoCollect") == true)
	GameService.Sync(player)
end

local function ownsPass(player: Player, passId: number): boolean
	if passId == 0 then
		return false
	end
	local ok, owns = pcall(function()
		return MarketplaceService:UserOwnsGamePassAsync(player.UserId, passId)
	end)
	return ok and owns == true
end

function MonetizationService.SetupPlayer(player: Player)
	-- Paid random items policy (eggs can be bought with Robux-bought coins; luck boost changes odds)
	local restricted = false
	local tradeAllowed = false
	local ok, policy = pcall(function()
		return PolicyService:GetPolicyInfoForPlayerAsync(player)
	end)
	if ok and policy then
		restricted = policy.ArePaidRandomItemsRestricted == true
		-- frogs can come from Robux-bought luck/coins, so trading follows the paid-item policy
		tradeAllowed = policy.IsPaidItemTradingAllowed == true
	else
		restricted = true -- fail closed
	end
	player:SetAttribute("PaidRandomRestricted", restricted)
	player:SetAttribute("TradeAllowed", tradeAllowed)

	player:SetAttribute("OwnsCash2x", ownsPass(player, MonetizationConfig.Passes.Cash2x.Id))
	player:SetAttribute("OwnsAutoCollect", ownsPass(player, MonetizationConfig.Passes.AutoCollect.Id))
	player:SetAttribute("OwnsPlotSlots", ownsPass(player, MonetizationConfig.Passes.PlotSlots.Id))
	player:SetAttribute("OwnsHatch8x", ownsPass(player, MonetizationConfig.Passes.Hatch8x.Id))
	applyPassPerks(player)
end

-- Client asks to buy something; server validates and opens the Roblox purchase prompt.
function MonetizationService.Prompt(player: Player, kind: any, key: any)
	if typeof(kind) ~= "string" or typeof(key) ~= "string" then
		return
	end
	if kind == "pass" then
		local pass = MonetizationConfig.Passes[key]
		if pass and pass.Offered == false then
			Notify:FireClient(player, "info", "That pass has left the shop.")
			return
		end
		if pass and pass.Id ~= 0 then
			MarketplaceService:PromptGamePassPurchase(player, pass.Id)
		else
			Notify:FireClient(player, "info", "Coming soon!")
		end
	elseif kind == "product" then
		local product = MonetizationConfig.Products[key]
		if product and product.Offered == false then
			Notify:FireClient(player, "info", "That item has left the shop.")
			return
		end
		if not product or product.Id == 0 then
			Notify:FireClient(player, "info", "Coming soon!")
			return
		end
		if product.PaidRandomRelated and player:GetAttribute("PaidRandomRestricted") then
			Notify:FireClient(player, "error", "Not available in your region")
			return
		end
		local data = DataService.Get(player)
		if product.OneTime and data and data.OneTimeProducts and data.OneTimeProducts[key] then
			Notify:FireClient(player, "info", "You already own the " .. product.Name)
			return
		end
		MarketplaceService:PromptProductPurchase(player, product.Id)
	elseif kind == "skin" then
		local skin = MonetizationConfig.SkinByKey(key)
		local data = DataService.Get(player)
		if not skin or not data then
			return
		end
		if data.OwnedSkins[key] then
			Notify:FireClient(player, "info", "You already own " .. key)
			return
		end
		if skin.Id == 0 then
			Notify:FireClient(player, "info", "Coming soon!")
			return
		end
		MarketplaceService:PromptProductPurchase(player, skin.Id)
	end
end

function MonetizationService.EquipSkin(player: Player, key: any)
	local data = DataService.Get(player)
	if not data or typeof(key) ~= "string" then
		return
	end
	if key ~= "" and not data.OwnedSkins[key] then
		return
	end
	data.EquippedSkin = (data.EquippedSkin == key) and "" or key -- tap again to unequip
	GameService.Sync(player)
	PlotService.RenderUnits(player, data.Units)
	PlotService.RenderSanctuary(player, data.Sanctuary or {})
end

local function registerHandlers()
	local P = MonetizationConfig.Products
	local function incomeCoins(player: Player, data: any, seconds: number): number
		local floor = MonetizationConfig.CoinPackBase * GameConfig.Multiplier(data.Rebirths)
		local rate = math.max(GameService.IncomePerSecond(player), data.PeakIncomeThisRebirth or 0)
		return math.floor(math.max(floor, rate * seconds))
	end
	if P.CoinPack.Id ~= 0 then
		productHandlers[P.CoinPack.Id] = function(player, data)
			data.Coins += incomeCoins(player, data, MonetizationConfig.CoinPackSeconds)
			return true
		end
	end
	if P.MegaCoinPack.Id ~= 0 then
		productHandlers[P.MegaCoinPack.Id] = function(player, data)
			data.Coins += incomeCoins(player, data, MonetizationConfig.MegaCoinPackSeconds)
			return true
		end
	end
	if MonetizationConfig.RetiredStarterPackId ~= 0 then
		-- Coins only. No luck boost and no rare egg, even if the purchase already went through.
		productHandlers[MonetizationConfig.RetiredStarterPackId] = function(player, data)
			data.StarterPack = true
			data.Coins += incomeCoins(player, data, MonetizationConfig.CoinPackSeconds)
			return true
		end
	end
	if P.LuckBoost.Id ~= 0 then
		productHandlers[P.LuckBoost.Id] = function(player, data)
			data.LuckBoostUntil = math.max(os.time(), data.LuckBoostUntil or 0) + MonetizationConfig.LuckBoostSeconds
			return true
		end
	end
	if P.SuperLuck and P.SuperLuck.Id ~= 0 then
		productHandlers[P.SuperLuck.Id] = function(player, data)
			data.SuperLuckUntil = math.max(os.time(), data.SuperLuckUntil or 0) + MonetizationConfig.SuperLuckSeconds
			return true
		end
	end
	for _, skin in MonetizationConfig.Skins do
		if skin.Id ~= 0 then
			productHandlers[skin.Id] = function(player, data)
				data.OwnedSkins[skin.Key] = true
				data.EquippedSkin = skin.Key
				PlotService.RenderUnits(player, data.Units)
				PlotService.RenderSanctuary(player, data.Sanctuary or {})
				return true
			end
		end
	end
end

local function productSku(productId: number): string
	for key, product in MonetizationConfig.Products do
		if product.Id == productId then
			return key
		end
	end
	if productId == MonetizationConfig.RetiredStarterPackId then
		return "StarterPack"
	end
	for _, skin in MonetizationConfig.Skins do
		if skin.Id == productId then
			return "Skin_" .. skin.Key
		end
	end
	return tostring(productId)
end

local function restore(data: any, snap: any)
	table.clear(data)
	for k, v in snap do
		data[k] = v
	end
end

local function processReceipt(receipt)
	local player = Players:GetPlayerByUserId(receipt.PlayerId)
	if not player or not DataService.IsPlayable(player) then
		return Enum.ProductPurchaseDecision.NotProcessedYet
	end
	local data = DataService.Get(player)
	if not data then
		return Enum.ProductPurchaseDecision.NotProcessedYet
	end
	if table.find(data.ProcessedReceipts, receipt.PurchaseId) then
		return Enum.ProductPurchaseDecision.PurchaseGranted -- saved on an earlier attempt
	end
	local handler = productHandlers[receipt.ProductId]
	if not handler then
		warn("[Monetization] no handler for product", receipt.ProductId)
		return Enum.ProductPurchaseDecision.NotProcessedYet
	end
	local encoded, snap = pcall(function()
		return HttpService:JSONDecode(HttpService:JSONEncode(data))
	end)
	if not encoded then
		warn("[Monetization] could not snapshot profile", snap)
		return Enum.ProductPurchaseDecision.NotProcessedYet
	end
	local coinsBefore = data.Coins
	local ok, granted = pcall(handler, player, data)
	if not ok or not granted then
		restore(data, snap)
		GameService.Sync(player)
		PlotService.RenderUnits(player, data.Units)
		warn("[Monetization] grant failed", receipt.ProductId, granted)
		return Enum.ProductPurchaseDecision.NotProcessedYet
	end
	table.insert(data.ProcessedReceipts, receipt.PurchaseId)
	while #data.ProcessedReceipts > MAX_RECEIPTS do
		table.remove(data.ProcessedReceipts, 1)
	end
	GameService.Sync(player)
	if not DataService.SaveNow(player) then
		restore(data, snap)
		GameService.Sync(player)
		PlotService.RenderUnits(player, data.Units)
		return Enum.ProductPurchaseDecision.NotProcessedYet
	end
	local gained = data.Coins - coinsBefore
	if gained > 0 then
		pcall(function()
			AnalyticsService:LogEconomyEvent(player, Enum.AnalyticsEconomyFlowType.Source, "Coins", gained, data.Coins, Enum.AnalyticsEconomyTransactionType.IAP.Name, productSku(receipt.ProductId))
		end)
	end
	Notify:FireClient(player, "info", "Thanks for your purchase!")
	return Enum.ProductPurchaseDecision.PurchaseGranted
end

function MonetizationService.Start()
	registerHandlers()
	MarketplaceService.ProcessReceipt = processReceipt
	if game:GetService("RunService"):IsStudio() then
		MonetizationService.TestReceipt = processReceipt -- Studio QA only (StudioDebug "receipt" op)
	end
	MarketplaceService.PromptGamePassPurchaseFinished:Connect(function(player, passId, purchased)
		if not purchased then
			return
		end
		if passId == MonetizationConfig.Passes.Cash2x.Id then
			player:SetAttribute("OwnsCash2x", true)
		elseif passId == MonetizationConfig.Passes.AutoCollect.Id then
			player:SetAttribute("OwnsAutoCollect", true)
		elseif passId == MonetizationConfig.Passes.PlotSlots.Id then
			player:SetAttribute("OwnsPlotSlots", true)
		elseif passId == MonetizationConfig.Passes.Hatch8x.Id and passId ~= 0 then
			player:SetAttribute("OwnsHatch8x", true)
		end
		applyPassPerks(player)
	end)
end

return MonetizationService
