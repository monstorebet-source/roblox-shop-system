--[[
	ShopServer  (Script)  ->  ServerScriptService
	Edited by: ?Monstor_ebet?

	- Loads / saves coins, owned items and the equipped item with DataStore
	- Validates every purchase and equip on the server (the client is never trusted)
	- Gives coins over time, shows Coins in the leaderboard
	- Puts the equipped trail on the character
]]

local Players = game:GetService("Players")
local DataStoreService = game:GetService("DataStoreService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Config = require(ReplicatedStorage:WaitForChild("ShopConfig"))

-- Remotes ----------------------------------------------------------------
local remotes = Instance.new("Folder")
remotes.Name = "ShopRemotes"
remotes.Parent = ReplicatedStorage

local function newRemote(className: string, name: string)
	local remote = Instance.new(className)
	remote.Name = name
	remote.Parent = remotes
	return remote
end

local GetData = newRemote("RemoteFunction", "GetData") :: RemoteFunction
local Purchase = newRemote("RemoteFunction", "Purchase") :: RemoteFunction
local Equip = newRemote("RemoteFunction", "Equip") :: RemoteFunction
local DataChanged = newRemote("RemoteEvent", "DataChanged") :: RemoteEvent

-- DataStore --------------------------------------------------------------
local store: DataStore? = nil
do
	local ok, err = pcall(function()
		store = DataStoreService:GetDataStore(Config.DataStoreName)
	end)
	if not ok then
		warn("[Shop] DataStore unavailable, progress will NOT be saved:", err)
	end
end

type PlayerData = {
	Coins: number,
	Owned: { [string]: boolean },
	Equipped: string?,
	LoadFailed: boolean,
}

local sessions: { [Player]: PlayerData } = {}
local lastRequest: { [Player]: number } = {}

local function keyFor(player: Player): string
	return "player_" .. player.UserId
end

local function serialize(data: PlayerData)
	local owned = {}
	for id in pairs(data.Owned) do
		table.insert(owned, id)
	end
	return { Coins = data.Coins, Owned = owned, Equipped = data.Equipped }
end

local function loadData(player: Player): PlayerData
	local data: PlayerData = { Coins = Config.StartingCoins, Owned = {}, Equipped = nil, LoadFailed = false }
	if not store then
		return data
	end

	local saved, loaded = nil, false
	for attempt = 1, 3 do
		local ok, result = pcall(function()
			return (store :: DataStore):GetAsync(keyFor(player))
		end)
		if ok then
			saved, loaded = result, true
			break
		end
		warn(("[Shop] Load failed for %s (attempt %d): %s"):format(player.Name, attempt, tostring(result)))
		task.wait(attempt)
	end

	if not loaded then
		-- Never overwrite real progress with defaults after a failed load
		data.LoadFailed = true
		return data
	end

	if type(saved) == "table" then
		if type(saved.Coins) == "number" then
			data.Coins = math.max(0, math.floor(saved.Coins))
		end
		if type(saved.Owned) == "table" then
			for _, id in ipairs(saved.Owned) do
				if type(id) == "string" and Config.GetItem(id) then
					data.Owned[id] = true
				end
			end
		end
		if type(saved.Equipped) == "string" and data.Owned[saved.Equipped] then
			data.Equipped = saved.Equipped
		end
	end
	return data
end

local function saveData(player: Player)
	local data = sessions[player]
	if not data or not store or data.LoadFailed then
		return
	end
	local payload = serialize(data)
	for attempt = 1, 3 do
		local ok, err = pcall(function()
			(store :: DataStore):UpdateAsync(keyFor(player), function()
				return payload
			end)
		end)
		if ok then
			return
		end
		warn(("[Shop] Save failed for %s (attempt %d): %s"):format(player.Name, attempt, tostring(err)))
		task.wait(attempt)
	end
end

-- Sync to client + leaderboard --------------------------------------------
local function push(player: Player)
	local data = sessions[player]
	if not data then
		return
	end
	local leaderstats = player:FindFirstChild("leaderstats")
	local coins = leaderstats and leaderstats:FindFirstChild("Coins")
	if coins then
		(coins :: IntValue).Value = data.Coins
	end
	DataChanged:FireClient(player, serialize(data))
end

-- Trails -------------------------------------------------------------------
local function applyTrail(player: Player)
	local character = player.Character
	local root = character and character:FindFirstChild("HumanoidRootPart")
	if not root then
		return
	end

	for _, name in ipairs({ "ShopTrail", "ShopTrailA0", "ShopTrailA1" }) do
		local old = root:FindFirstChild(name)
		if old then
			old:Destroy()
		end
	end

	local data = sessions[player]
	local item = data and data.Equipped and Config.GetItem(data.Equipped)
	if not item then
		return
	end

	local a0 = Instance.new("Attachment")
	a0.Name = "ShopTrailA0"
	a0.Position = Vector3.new(0, 0.9, 0)
	a0.Parent = root

	local a1 = Instance.new("Attachment")
	a1.Name = "ShopTrailA1"
	a1.Position = Vector3.new(0, -0.9, 0)
	a1.Parent = root

	local trail = Instance.new("Trail")
	trail.Name = "ShopTrail"
	trail.Attachment0 = a0
	trail.Attachment1 = a1
	trail.Lifetime = 0.6
	trail.LightEmission = 0.6
	trail.FaceCamera = true
	trail.Transparency = NumberSequence.new(0.15, 1)
	trail.Color = if item.Rainbow then Config.RainbowSequence() else ColorSequence.new(item.Color)
	trail.Parent = root
end

-- Anti-spam ------------------------------------------------------------------
local function allowRequest(player: Player): boolean
	local now = os.clock()
	if lastRequest[player] and now - lastRequest[player] < 0.25 then
		return false
	end
	lastRequest[player] = now
	return true
end

-- Remote handlers ------------------------------------------------------------
GetData.OnServerInvoke = function(player: Player)
	local waited = 0
	while not sessions[player] and waited < 15 and player.Parent do
		waited += task.wait(0.2)
	end
	local data = sessions[player]
	return data and serialize(data) or nil
end

Purchase.OnServerInvoke = function(player: Player, itemId: any)
	if typeof(itemId) ~= "string" then
		return false, "Invalid item"
	end
	if not allowRequest(player) then
		return false, "Slow down!"
	end
	local data = sessions[player]
	if not data then
		return false, "Your data is still loading"
	end
	local item = Config.GetItem(itemId)
	if not item then
		return false, "Item not found"
	end
	if data.Owned[itemId] then
		return false, "You already own this"
	end
	if data.Coins < item.Price then
		return false, ("Not enough coins (need %d more)"):format(item.Price - data.Coins)
	end

	data.Coins -= item.Price
	data.Owned[itemId] = true
	data.Equipped = itemId -- auto-equip the new item
	applyTrail(player)
	push(player)
	return true, ("Purchased %s!"):format(item.Name)
end

Equip.OnServerInvoke = function(player: Player, itemId: any)
	if typeof(itemId) ~= "string" then
		return false, "Invalid item"
	end
	if not allowRequest(player) then
		return false, "Slow down!"
	end
	local data = sessions[player]
	if not data then
		return false, "Your data is still loading"
	end
	if not data.Owned[itemId] then
		return false, "You don't own this item"
	end

	local item = Config.GetItem(itemId)
	if data.Equipped == itemId then
		data.Equipped = nil
		applyTrail(player)
		push(player)
		return true, ("Unequipped %s"):format(item.Name)
	end

	data.Equipped = itemId
	applyTrail(player)
	push(player)
	return true, ("Equipped %s"):format(item.Name)
end

-- Players --------------------------------------------------------------------
local function onPlayerAdded(player: Player)
	local data = loadData(player)
	if not player.Parent then
		return -- left while loading
	end
	sessions[player] = data

	local leaderstats = Instance.new("Folder")
	leaderstats.Name = "leaderstats"
	local coins = Instance.new("IntValue")
	coins.Name = "Coins"
	coins.Value = data.Coins
	coins.Parent = leaderstats
	leaderstats.Parent = player

	player.CharacterAdded:Connect(function(character)
		character:WaitForChild("HumanoidRootPart", 10)
		applyTrail(player)
	end)
	if player.Character then
		applyTrail(player)
	end

	if data.LoadFailed then
		warn(("[Shop] %s's data failed to load; saving is disabled this session to protect it"):format(player.Name))
	end
	push(player)
end

Players.PlayerAdded:Connect(onPlayerAdded)
for _, player in ipairs(Players:GetPlayers()) do
	task.spawn(onPlayerAdded, player)
end

Players.PlayerRemoving:Connect(function(player)
	saveData(player)
	sessions[player] = nil
	lastRequest[player] = nil
end)

game:BindToClose(function()
	local pending = 0
	for player in pairs(sessions) do
		pending += 1
		task.spawn(function()
			saveData(player)
			pending -= 1
		end)
	end
	local started = os.clock()
	while pending > 0 and os.clock() - started < 25 do
		task.wait(0.1)
	end
end)

-- Passive income -------------------------------------------------------------
task.spawn(function()
	while true do
		task.wait(Config.IncomeInterval)
		for player, data in pairs(sessions) do
			data.Coins += Config.IncomeAmount
			push(player)
		end
	end
end)

-- Autosave -------------------------------------------------------------------
task.spawn(function()
	while true do
		task.wait(Config.AutosaveInterval)
		for player in pairs(sessions) do
			task.spawn(saveData, player)
		end
	end
end)
