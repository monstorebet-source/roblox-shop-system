--[[
	ShopClient  (LocalScript)  ->  StarterPlayer > StarterPlayerScripts
	Edited by: ?Monstor_ebet?

	Builds the whole shop UI from code (nothing to set up by hand):
	- coin counter with count-up animation + Shop button
	- shop window with Shop / Inventory tabs and item cards
	- buy / equip buttons, toast messages, open/close and hover animations
	- scales down automatically on phones and small screens
]]

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local TweenService = game:GetService("TweenService")
local UserInputService = game:GetService("UserInputService")

local Config = require(ReplicatedStorage:WaitForChild("ShopConfig"))
local remotes = ReplicatedStorage:WaitForChild("ShopRemotes")
local GetData = remotes:WaitForChild("GetData") :: RemoteFunction
local Purchase = remotes:WaitForChild("Purchase") :: RemoteFunction
local Equip = remotes:WaitForChild("Equip") :: RemoteFunction
local DataChanged = remotes:WaitForChild("DataChanged") :: RemoteEvent

local player = Players.LocalPlayer

-- Theme ----------------------------------------------------------------------
local THEME = {
	Panel = Color3.fromRGB(20, 24, 40),
	Header = Color3.fromRGB(26, 31, 52),
	Card = Color3.fromRGB(32, 38, 62),
	CardHover = Color3.fromRGB(40, 47, 76),
	Stroke = Color3.fromRGB(58, 68, 108),
	Text = Color3.fromRGB(240, 243, 255),
	Muted = Color3.fromRGB(150, 158, 190),
	Accent = Color3.fromRGB(91, 140, 255),
	Green = Color3.fromRGB(43, 200, 130),
	Gold = Color3.fromRGB(255, 196, 51),
	Red = Color3.fromRGB(235, 80, 80),
	Disabled = Color3.fromRGB(60, 66, 92),
}
local FONT_BOLD = Enum.Font.GothamBold
local FONT = Enum.Font.GothamMedium

local QUICK = TweenInfo.new(0.15, Enum.EasingStyle.Quad, Enum.EasingDirection.Out)
local POP = TweenInfo.new(0.28, Enum.EasingStyle.Back, Enum.EasingDirection.Out)

-- Helpers ----------------------------------------------------------------------
local function make(className: string, props: { [string]: any }?, children: { Instance }?): any
	local inst = Instance.new(className)
	local parent = nil
	for key, value in pairs(props or {}) do
		if key == "Parent" then
			parent = value
		else
			(inst :: any)[key] = value
		end
	end
	for _, child in ipairs(children or {}) do
		child.Parent = inst
	end
	if parent then
		inst.Parent = parent
	end
	return inst
end

local function corner(radius: number)
	return make("UICorner", { CornerRadius = UDim.new(0, radius) })
end

local function stroke(color: Color3, thickness: number?)
	return make("UIStroke", {
		Color = color,
		Thickness = thickness or 1,
		ApplyStrokeMode = Enum.ApplyStrokeMode.Border,
	})
end

local function pad(px: number)
	return make("UIPadding", {
		PaddingTop = UDim.new(0, px),
		PaddingBottom = UDim.new(0, px),
		PaddingLeft = UDim.new(0, px),
		PaddingRight = UDim.new(0, px),
	})
end

local function tween(inst: Instance, info: TweenInfo, goal: { [string]: any })
	local t = TweenService:Create(inst, info, goal)
	t:Play()
	return t
end

local function formatNumber(n: number): string
	local s = tostring(math.floor(n))
	local formatted = s:reverse():gsub("(%d%d%d)", "%1,"):reverse()
	return (formatted:gsub("^,", ""))
end

-- Hover / press feel for any button
local function makeInteractive(button: GuiButton, baseColor: Color3, hoverColor: Color3)
	local scale = make("UIScale", { Parent = button })
	button.MouseEnter:Connect(function()
		tween(button, QUICK, { BackgroundColor3 = hoverColor })
		tween(scale, QUICK, { Scale = 1.04 })
	end)
	button.MouseLeave:Connect(function()
		tween(button, QUICK, { BackgroundColor3 = baseColor })
		tween(scale, QUICK, { Scale = 1 })
	end)
	button.MouseButton1Down:Connect(function()
		tween(scale, QUICK, { Scale = 0.95 })
	end)
	button.MouseButton1Up:Connect(function()
		tween(scale, QUICK, { Scale = 1 })
	end)
end

-- State ------------------------------------------------------------------------
local state = { Coins = 0, Owned = {} :: { [string]: boolean }, Equipped = nil :: string? }
local currentTab = "Shop"
local busy = false

-- Root -------------------------------------------------------------------------
local gui = make("ScreenGui", {
	Name = "ShopUI",
	ResetOnSpawn = false,
	IgnoreGuiInset = true,
	ZIndexBehavior = Enum.ZIndexBehavior.Sibling,
	Parent = player:WaitForChild("PlayerGui"),
})

local deviceScales = {}
local function addDeviceScale(target: GuiObject)
	local s = make("UIScale", { Parent = target })
	table.insert(deviceScales, s)
end

-- HUD (coins + shop button) ------------------------------------------------------
local hud = make("Frame", {
	Name = "HUD",
	AnchorPoint = Vector2.new(0, 0.5),
	Position = UDim2.new(0, 20, 0.5, 0),
	Size = UDim2.fromOffset(210, 128),
	BackgroundTransparency = 1,
	Parent = gui,
}, {
	make("UIListLayout", { Padding = UDim.new(0, 12), SortOrder = Enum.SortOrder.LayoutOrder }),
})
addDeviceScale(hud)

local coinPill = make("Frame", {
	LayoutOrder = 1,
	Size = UDim2.fromOffset(210, 56),
	BackgroundColor3 = THEME.Panel,
	Parent = hud,
}, { corner(28), stroke(THEME.Stroke) })

make("Frame", {
	AnchorPoint = Vector2.new(0, 0.5),
	Position = UDim2.new(0, 10, 0.5, 0),
	Size = UDim2.fromOffset(36, 36),
	BackgroundColor3 = THEME.Gold,
	Parent = coinPill,
}, {
	corner(18),
	make("TextLabel", {
		Size = UDim2.fromScale(1, 1),
		BackgroundTransparency = 1,
		Font = FONT_BOLD,
		Text = "C",
		TextSize = 20,
		TextColor3 = Color3.fromRGB(120, 80, 0),
	}),
})

local coinLabel = make("TextLabel", {
	Position = UDim2.fromOffset(56, 0),
	Size = UDim2.new(1, -66, 1, 0),
	BackgroundTransparency = 1,
	Font = FONT_BOLD,
	Text = "0",
	TextSize = 26,
	TextXAlignment = Enum.TextXAlignment.Left,
	TextColor3 = THEME.Text,
	Parent = coinPill,
})

local openButton = make("TextButton", {
	LayoutOrder = 2,
	Size = UDim2.fromOffset(210, 56),
	BackgroundColor3 = THEME.Accent,
	AutoButtonColor = false,
	Font = FONT_BOLD,
	Text = "SHOP",
	TextSize = 24,
	TextColor3 = THEME.Text,
	Parent = hud,
}, { corner(28) })
makeInteractive(openButton, THEME.Accent, THEME.Accent:Lerp(Color3.new(1, 1, 1), 0.15))

-- Coin count-up
local coinValue = make("NumberValue", { Value = 0 })
coinValue.Changed:Connect(function(v)
	coinLabel.Text = formatNumber(v)
end)

-- Window -------------------------------------------------------------------------
local window = make("CanvasGroup", {
	Name = "ShopWindow",
	AnchorPoint = Vector2.new(0.5, 0.5),
	Position = UDim2.fromScale(0.5, 0.5),
	Size = UDim2.fromOffset(780, 520),
	BackgroundColor3 = THEME.Panel,
	GroupTransparency = 1,
	Visible = false,
	Parent = gui,
}, { corner(22), stroke(THEME.Stroke, 1.5) })
addDeviceScale(window)

local header = make("Frame", {
	Size = UDim2.new(1, 0, 0, 76),
	BackgroundColor3 = THEME.Header,
	BorderSizePixel = 0,
	Parent = window,
})

make("TextLabel", {
	Position = UDim2.fromOffset(28, 0),
	Size = UDim2.new(0, 220, 1, 0),
	BackgroundTransparency = 1,
	Font = FONT_BOLD,
	Text = "Trail Shop",
	TextSize = 28,
	TextXAlignment = Enum.TextXAlignment.Left,
	TextColor3 = THEME.Text,
	Parent = header,
})

-- Tabs
local tabBar = make("Frame", {
	AnchorPoint = Vector2.new(0.5, 0.5),
	Position = UDim2.fromScale(0.5, 0.5),
	Size = UDim2.fromOffset(264, 44),
	BackgroundColor3 = THEME.Panel,
	Parent = header,
}, { corner(22), pad(4) })

local tabHighlight = make("Frame", {
	Size = UDim2.new(0.5, 0, 1, 0),
	BackgroundColor3 = THEME.Accent,
	Parent = tabBar,
}, { corner(18) })

local tabButtons = {}
for i, name in ipairs({ "Shop", "Inventory" }) do
	tabButtons[name] = make("TextButton", {
		Position = UDim2.fromScale((i - 1) * 0.5, 0),
		Size = UDim2.fromScale(0.5, 1),
		BackgroundTransparency = 1,
		Font = FONT_BOLD,
		Text = name,
		TextSize = 18,
		TextColor3 = THEME.Text,
		ZIndex = 2,
		Parent = tabBar,
	})
end

local closeButton = make("TextButton", {
	AnchorPoint = Vector2.new(1, 0.5),
	Position = UDim2.new(1, -20, 0.5, 0),
	Size = UDim2.fromOffset(44, 44),
	BackgroundColor3 = THEME.Card,
	AutoButtonColor = false,
	Font = FONT_BOLD,
	Text = "X",
	TextSize = 20,
	TextColor3 = THEME.Muted,
	Parent = header,
}, { corner(22) })
makeInteractive(closeButton, THEME.Card, THEME.Red)

local list = make("ScrollingFrame", {
	Position = UDim2.fromOffset(24, 96),
	Size = UDim2.new(1, -48, 1, -116),
	BackgroundTransparency = 1,
	BorderSizePixel = 0,
	ScrollBarThickness = 6,
	ScrollBarImageColor3 = THEME.Stroke,
	CanvasSize = UDim2.new(),
	AutomaticCanvasSize = Enum.AutomaticSize.Y,
	Parent = window,
}, {
	make("UIGridLayout", {
		CellSize = UDim2.fromOffset(170, 218),
		CellPadding = UDim2.fromOffset(16, 16),
		SortOrder = Enum.SortOrder.LayoutOrder,
		HorizontalAlignment = Enum.HorizontalAlignment.Center,
	}),
	make("UIPadding", { PaddingTop = UDim.new(0, 4), PaddingBottom = UDim.new(0, 8) }),
})

local emptyLabel = make("TextLabel", {
	Position = UDim2.fromOffset(24, 96),
	Size = UDim2.new(1, -48, 1, -116),
	BackgroundTransparency = 1,
	Font = FONT,
	Text = "No trails yet. Buy one in the Shop tab!",
	TextSize = 20,
	TextColor3 = THEME.Muted,
	Visible = false,
	Parent = window,
})

-- Toasts ---------------------------------------------------------------------------
local toastHolder = make("Frame", {
	AnchorPoint = Vector2.new(0.5, 0),
	Position = UDim2.new(0.5, 0, 0, 70),
	Size = UDim2.fromOffset(420, 300),
	BackgroundTransparency = 1,
	Parent = gui,
}, {
	make("UIListLayout", {
		Padding = UDim.new(0, 8),
		HorizontalAlignment = Enum.HorizontalAlignment.Center,
		SortOrder = Enum.SortOrder.LayoutOrder,
	}),
})
addDeviceScale(toastHolder)

local function toast(message: string, color: Color3)
	local frame = make("CanvasGroup", {
		Size = UDim2.fromOffset(0, 48),
		AutomaticSize = Enum.AutomaticSize.X,
		BackgroundColor3 = THEME.Panel,
		GroupTransparency = 1,
		Parent = toastHolder,
	}, {
		corner(24),
		stroke(color, 2),
		make("UIPadding", { PaddingLeft = UDim.new(0, 22), PaddingRight = UDim.new(0, 22) }),
		make("TextLabel", {
			Size = UDim2.new(0, 0, 1, 0),
			AutomaticSize = Enum.AutomaticSize.X,
			BackgroundTransparency = 1,
			Font = FONT_BOLD,
			Text = message,
			TextSize = 18,
			TextColor3 = THEME.Text,
		}),
	})
	tween(frame, QUICK, { GroupTransparency = 0 })
	task.delay(2.2, function()
		tween(frame, QUICK, { GroupTransparency = 1 }).Completed:Wait()
		frame:Destroy()
	end)
end

-- Cards ------------------------------------------------------------------------------
local function clearCards()
	for _, child in ipairs(list:GetChildren()) do
		if child:IsA("GuiObject") then
			child:Destroy()
		end
	end
end

local function onCardAction(item)
	if busy then
		return
	end
	busy = true
	local remote = if state.Owned[item.Id] then Equip else Purchase
	local ok, success, message = pcall(remote.InvokeServer, remote, item.Id)
	busy = false
	if not ok then
		toast("Connection error, try again", THEME.Red)
	elseif message then
		toast(message, if success then THEME.Green else THEME.Red)
	end
end

local function buildCard(item, order: number)
	local owned = state.Owned[item.Id] == true
	local equipped = state.Equipped == item.Id
	local affordable = state.Coins >= item.Price

	local card = make("Frame", {
		LayoutOrder = order,
		BackgroundColor3 = THEME.Card,
		Parent = list,
	}, { corner(16), stroke(if equipped then THEME.Green else THEME.Stroke, if equipped then 2 else 1), pad(12) })

	local preview = make("Frame", {
		Size = UDim2.new(1, 0, 0, 78),
		BackgroundColor3 = item.Color,
		Parent = card,
	}, { corner(12) })
	if item.Rainbow then
		make("UIGradient", { Color = Config.RainbowSequence(), Parent = preview })
	else
		make("UIGradient", {
			Transparency = NumberSequence.new({
				NumberSequenceKeypoint.new(0, 0),
				NumberSequenceKeypoint.new(1, 0.35),
			}),
			Rotation = 90,
			Parent = preview,
		})
	end

	make("TextLabel", {
		Position = UDim2.fromOffset(0, 88),
		Size = UDim2.new(1, 0, 0, 24),
		BackgroundTransparency = 1,
		Font = FONT_BOLD,
		Text = item.Name,
		TextSize = 18,
		TextXAlignment = Enum.TextXAlignment.Left,
		TextColor3 = THEME.Text,
		TextTruncate = Enum.TextTruncate.AtEnd,
		Parent = card,
	})

	make("TextLabel", {
		Position = UDim2.fromOffset(0, 112),
		Size = UDim2.new(1, 0, 0, 34),
		BackgroundTransparency = 1,
		Font = FONT,
		Text = item.Description,
		TextSize = 14,
		TextWrapped = true,
		TextXAlignment = Enum.TextXAlignment.Left,
		TextYAlignment = Enum.TextYAlignment.Top,
		TextColor3 = THEME.Muted,
		Parent = card,
	})

	local text, color
	if equipped then
		text, color = "EQUIPPED", THEME.Green
	elseif owned then
		text, color = "EQUIP", THEME.Accent
	elseif affordable then
		text, color = formatNumber(item.Price) .. " C", THEME.Gold
	else
		text, color = formatNumber(item.Price) .. " C", THEME.Disabled
	end

	local button = make("TextButton", {
		AnchorPoint = Vector2.new(0, 1),
		Position = UDim2.fromScale(0, 1),
		Size = UDim2.new(1, 0, 0, 40),
		BackgroundColor3 = color,
		AutoButtonColor = false,
		Font = FONT_BOLD,
		Text = text,
		TextSize = 17,
		TextColor3 = if color == THEME.Gold then Color3.fromRGB(60, 40, 0) else THEME.Text,
		Parent = card,
	}, { corner(12) })
	makeInteractive(button, color, color:Lerp(Color3.new(1, 1, 1), 0.15))
	button.Activated:Connect(function()
		onCardAction(item)
	end)

	card.MouseEnter:Connect(function()
		tween(card, QUICK, { BackgroundColor3 = THEME.CardHover })
	end)
	card.MouseLeave:Connect(function()
		tween(card, QUICK, { BackgroundColor3 = THEME.Card })
	end)
end

local function render()
	clearCards()
	local shown = 0
	for i, item in ipairs(Config.Items) do
		if currentTab == "Shop" or state.Owned[item.Id] then
			buildCard(item, i)
			shown += 1
		end
	end
	emptyLabel.Visible = shown == 0
end

-- Tabs logic -------------------------------------------------------------------------
local function selectTab(name: string)
	currentTab = name
	tween(tabHighlight, QUICK, { Position = UDim2.fromScale(if name == "Shop" then 0 else 0.5, 0) })
	for tabName, btn in pairs(tabButtons) do
		btn.TextColor3 = if tabName == name then THEME.Text else THEME.Muted
	end
	list.CanvasPosition = Vector2.zero
	render()
end
for name, btn in pairs(tabButtons) do
	btn.Activated:Connect(function()
		selectTab(name)
	end)
end

-- Open / close ------------------------------------------------------------------------
local isOpen = false
local function setOpen(open: boolean)
	if open == isOpen then
		return
	end
	isOpen = open
	if open then
		render()
		window.Visible = true
		window.Position = UDim2.new(0.5, 0, 0.5, 40)
		tween(window, POP, { Position = UDim2.fromScale(0.5, 0.5), GroupTransparency = 0 })
	else
		local t = tween(window, QUICK, { Position = UDim2.new(0.5, 0, 0.5, 30), GroupTransparency = 1 })
		t.Completed:Connect(function()
			if not isOpen then
				window.Visible = false
			end
		end)
	end
end

openButton.Activated:Connect(function()
	setOpen(not isOpen)
end)
closeButton.Activated:Connect(function()
	setOpen(false)
end)
UserInputService.InputBegan:Connect(function(input, processed)
	if processed then
		return
	end
	if input.KeyCode == Enum.KeyCode.B then
		setOpen(not isOpen)
	end
end)

-- Device scaling -------------------------------------------------------------------------
local function updateScale()
	local camera = workspace.CurrentCamera
	if not camera then
		return
	end
	local viewport = camera.ViewportSize
	local scale = math.clamp(math.min(viewport.X / 1280, viewport.Y / 760), 0.5, 1)
	for _, s in ipairs(deviceScales) do
		s.Scale = scale
	end
end
updateScale()
workspace:GetPropertyChangedSignal("CurrentCamera"):Connect(updateScale)
if workspace.CurrentCamera then
	workspace.CurrentCamera:GetPropertyChangedSignal("ViewportSize"):Connect(updateScale)
end

-- Data ---------------------------------------------------------------------------------
local lastSignature = ""
local function applyData(data)
	if type(data) ~= "table" then
		return
	end
	state.Coins = data.Coins or 0
	state.Equipped = data.Equipped
	state.Owned = {}
	for _, id in ipairs(data.Owned or {}) do
		state.Owned[id] = true
	end
	tween(coinValue, TweenInfo.new(0.4, Enum.EasingStyle.Quad), { Value = state.Coins })

	-- Rebuild cards only when something on them changes (not on every coin tick)
	local parts = { tostring(state.Equipped) }
	for _, item in ipairs(Config.Items) do
		table.insert(parts, (state.Owned[item.Id] and "o" or "-") .. (state.Coins >= item.Price and "a" or "-"))
	end
	local signature = table.concat(parts, "|")
	if signature ~= lastSignature then
		lastSignature = signature
		if isOpen then
			render()
		end
	end
end

DataChanged.OnClientEvent:Connect(applyData)
task.spawn(function()
	local ok, data = pcall(GetData.InvokeServer, GetData)
	if ok then
		applyData(data)
	end
end)

selectTab("Shop")
