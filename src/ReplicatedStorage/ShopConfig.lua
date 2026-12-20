--[[
	ShopConfig  (ModuleScript)  ->  ReplicatedStorage
	Edited by: ?Monstor_ebet?

	All shop settings in one place. Add a new item by adding one line to Items.
]]

local ShopConfig = {}

-- Economy
ShopConfig.StartingCoins = 100
ShopConfig.IncomeAmount = 10 -- coins every player gets...
ShopConfig.IncomeInterval = 5 -- ...every N seconds (demo income)

-- Saving
ShopConfig.DataStoreName = "ShopData_v1"
ShopConfig.AutosaveInterval = 60

-- Items (trails). Id must be unique and never change after release.
ShopConfig.Items = {
	{ Id = "trail_ocean", Name = "Ocean Trail", Price = 50, Description = "Calm blue wave.", Color = Color3.fromRGB(77, 140, 255) },
	{ Id = "trail_toxic", Name = "Toxic Trail", Price = 120, Description = "Glowing green goo.", Color = Color3.fromRGB(43, 217, 120) },
	{ Id = "trail_lava", Name = "Lava Trail", Price = 250, Description = "Hot on your heels.", Color = Color3.fromRGB(255, 122, 61) },
	{ Id = "trail_void", Name = "Void Trail", Price = 500, Description = "Straight from the void.", Color = Color3.fromRGB(182, 109, 255) },
	{ Id = "trail_gold", Name = "Golden Trail", Price = 1000, Description = "For the rich ones.", Color = Color3.fromRGB(255, 204, 51) },
	{ Id = "trail_rainbow", Name = "Rainbow Trail", Price = 2500, Description = "Every color at once.", Color = Color3.fromRGB(255, 255, 255), Rainbow = true },
}

local byId = {}
for _, item in ipairs(ShopConfig.Items) do
	byId[item.Id] = item
end

function ShopConfig.GetItem(id: string)
	return byId[id]
end

function ShopConfig.RainbowSequence(): ColorSequence
	return ColorSequence.new({
		ColorSequenceKeypoint.new(0.00, Color3.fromRGB(255, 80, 80)),
		ColorSequenceKeypoint.new(0.20, Color3.fromRGB(255, 180, 60)),
		ColorSequenceKeypoint.new(0.40, Color3.fromRGB(255, 240, 80)),
		ColorSequenceKeypoint.new(0.60, Color3.fromRGB(80, 230, 120)),
		ColorSequenceKeypoint.new(0.80, Color3.fromRGB(80, 160, 255)),
		ColorSequenceKeypoint.new(1.00, Color3.fromRGB(190, 100, 255)),
	})
end

return ShopConfig
