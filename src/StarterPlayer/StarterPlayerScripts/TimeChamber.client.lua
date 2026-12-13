-- LocalScript: StarterPlayerScripts/TimeChamber
-- Time Chamber-in içində (player attr InTimeChamber, TimeChamber.server.lua): ağ-parlaq ekran, sıx ağ duman,
-- ağır qravitasiya (yalnız öz personajın, x2.2) və yuxarıda HUD: "TIME CHAMBER", qapının bağlanmasına qalan vaxt.
-- Çıxanda hamısı əvvəlki halına qaytarılır.
local Players = game:GetService("Players")
local Lighting = game:GetService("Lighting")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local TweenService = game:GetService("TweenService")

local UserInputService = game:GetService("UserInputService")

local player = Players.LocalPlayer
local GRAVITY_MULT = 2.2
-- Roblox hotbar-ı (əldəki item / fighter Tool-ları) ekranın altını tutur (telefonda da, kompüterdə də) -> panellər onun üstünə qaldırılır
local LIFT = UserInputService.TouchEnabled and 78 or 70

-- əldə Tool varkən telefonda toxunuş Tool-a gedir və hotbar düymələri örtür -> seçimdən əvvəl əli boşalt
local function unequip()
	local hum = player.Character and player.Character:FindFirstChildOfClass("Humanoid")
	if hum then hum:UnequipTools() end
	player:SetAttribute("InvHeld", nil)
end

local gui = Instance.new("ScreenGui")
gui.Name = "TimeChamberHUD"
gui.ResetOnSpawn = false
gui.DisplayOrder = 8
gui.Enabled = false
gui.Parent = player:WaitForChild("PlayerGui")

local bar = Instance.new("Frame")
bar.AnchorPoint = Vector2.new(0.5, 1)
bar.Position = UDim2.new(0.5, 0, 1, -164 - LIFT) -- məşq panelinin üstündə (yuxarıda tutorial / HUD ilə üst-üstə düşməsin)
bar.Size = UDim2.fromOffset(470, 58)
bar.BackgroundColor3 = Color3.fromRGB(255, 250, 235)
bar.BackgroundTransparency = 0.15
bar.Parent = gui
do
	local c = Instance.new("UICorner"); c.CornerRadius = UDim.new(0, 12); c.Parent = bar
	local s = Instance.new("UIStroke"); s.Color = Color3.fromRGB(230, 185, 80); s.Thickness = 3; s.Parent = bar
end
local function text(y, h, color)
	local t = Instance.new("TextLabel")
	t.BackgroundTransparency = 1
	t.Position = UDim2.new(0, 10, 0, y)
	t.Size = UDim2.new(1, -20, 0, h)
	t.Font = Enum.Font.FredokaOne
	t.TextScaled = true
	t.TextColor3 = color
	t.Parent = bar
	return t
end
text(4, 28, Color3.fromRGB(200, 140, 30)).Text = "⏳ TIME CHAMBER  •  Gravity x10"
local sub = text(34, 22, Color3.fromRGB(110, 100, 85))

local cc, saved
local function apply(on: boolean)
	gui.Enabled = on
	if on then
		unequip()
		if saved then return end
		saved = { gravity = workspace.Gravity, fogEnd = Lighting.FogEnd, fogStart = Lighting.FogStart, fogColor = Lighting.FogColor }
		local atm = Lighting:FindFirstChildOfClass("Atmosphere")
		if atm then
			saved.atm = { Density = atm.Density, Color = atm.Color, Decay = atm.Decay, Haze = atm.Haze, Glare = atm.Glare }
			atm.Density, atm.Color, atm.Decay, atm.Haze, atm.Glare = 0.45, Color3.fromRGB(255, 252, 240), Color3.fromRGB(255, 245, 225), 2.5, 0
		end
		Lighting.FogColor = Color3.fromRGB(252, 250, 242)
		Lighting.FogStart = 40
		Lighting.FogEnd = 520
		workspace.Gravity = saved.gravity * GRAVITY_MULT
		cc = Instance.new("ColorCorrectionEffect")
		cc.Name = "TimeChamberCC"
		cc.Brightness = 0.25
		cc.Contrast = -0.1
		cc.Saturation = -0.3
		cc.TintColor = Color3.fromRGB(255, 250, 235)
		cc.Parent = Lighting
		TweenService:Create(cc, TweenInfo.new(1.5), { Brightness = 0.06 }):Play()
	elseif saved then
		workspace.Gravity = saved.gravity
		Lighting.FogEnd, Lighting.FogStart, Lighting.FogColor = saved.fogEnd, saved.fogStart, saved.fogColor
		local atm = Lighting:FindFirstChildOfClass("Atmosphere")
		if atm and saved.atm then
			for k, v in pairs(saved.atm) do atm[k] = v end
		end
		if cc then cc:Destroy() cc = nil end
		saved = nil
	end
end

player:GetAttributeChangedSignal("InTimeChamber"):Connect(function()
	apply(player:GetAttribute("InTimeChamber") == true)
end)
apply(player:GetAttribute("InTimeChamber") == true)

-- Məşq paneli (aşağıda): 2 fighter (lore: eyni vaxtda 2 nəfər), il irəliləyişi, seçim siyahısı -----------
local Shared = ReplicatedStorage:WaitForChild("Shared")
local Config = require(Shared:WaitForChild("GameConfig"))
local TowerConfig = require(Shared:WaitForChild("TowerConfig"))
local TC = require(Shared:WaitForChild("TimeChamberConfig"))
local Remotes = ReplicatedStorage:WaitForChild("Remotes")
local RequestFn = Remotes:WaitForChild("Request")
local DataEvent = Remotes:WaitForChild("DataUpdate")

local FONT = Enum.Font.FredokaOne
local INK = Color3.fromRGB(90, 70, 40)
local GOLD = Color3.fromRGB(230, 185, 80)
local data = { inventory = {}, chamber = {} }

local function round(p, r) local c = Instance.new("UICorner"); c.CornerRadius = UDim.new(0, r or 10); c.Parent = p end
local function lbl(parent, txt, size, pos, color)
	local t = Instance.new("TextLabel")
	t.BackgroundTransparency = 1
	t.Font = FONT
	t.TextScaled = true
	t.Text = txt
	t.Size = size
	t.Position = pos or UDim2.new()
	t.TextColor3 = color or INK
	t.Parent = parent
	return t
end
local function btn(parent, txt, size, pos, color)
	local b = Instance.new("TextButton")
	b.Font = FONT
	b.TextScaled = true
	b.Text = txt
	b.Size = size
	b.Position = pos or UDim2.new()
	b.BackgroundColor3 = color
	b.TextColor3 = Color3.new(1, 1, 1)
	b.AutoButtonColor = true
	b.Parent = parent
	round(b, 8)
	local s = Instance.new("UIStroke"); s.Thickness = 1.5; s.Color = Color3.fromRGB(60, 40, 10); s.ApplyStrokeMode = Enum.ApplyStrokeMode.Contextual; s.Parent = b
	return b
end

local trainPanel = Instance.new("Frame")
trainPanel.AnchorPoint = Vector2.new(0.5, 1)
trainPanel.Position = UDim2.new(0.5, 0, 1, -24 - LIFT)
trainPanel.Size = UDim2.fromOffset(470, 132)
trainPanel.BackgroundColor3 = Color3.fromRGB(255, 250, 235)
trainPanel.BackgroundTransparency = 0.1
trainPanel.Parent = gui
round(trainPanel, 12)
do local s = Instance.new("UIStroke"); s.Color = GOLD; s.Thickness = 3; s.Parent = trainPanel end
lbl(trainPanel, "Training Partners (max " .. TC.Slots .. ")  •  Zenkai XP + Time Chamber years", UDim2.new(1, -20, 0, 20), UDim2.fromOffset(10, 6))
local yearBg = Instance.new("Frame")
yearBg.Position = UDim2.fromOffset(10, 30)
yearBg.Size = UDim2.new(1, -20, 0, 16)
yearBg.BackgroundColor3 = Color3.fromRGB(225, 215, 190)
yearBg.Parent = trainPanel
round(yearBg, 8)
local yearFill = Instance.new("Frame")
yearFill.Size = UDim2.fromScale(0, 1)
yearFill.BackgroundColor3 = GOLD
yearFill.BorderSizePixel = 0
yearFill.Parent = yearBg
round(yearFill, 8)
local yearText = lbl(yearBg, "", UDim2.fromScale(1, 1), nil, Color3.fromRGB(70, 50, 20))

local slotUI = {}
for i = 1, TC.Slots do
	local card = Instance.new("Frame")
	card.Position = UDim2.new((i - 1) / TC.Slots, 10, 0, 54)
	card.Size = UDim2.new(1 / TC.Slots, -15, 0, 70)
	card.BackgroundColor3 = Color3.fromRGB(245, 238, 220)
	card.Parent = trainPanel
	round(card, 10)
	local name = lbl(card, "", UDim2.new(1, -78, 0, 24), UDim2.fromOffset(8, 6))
	name.TextXAlignment = Enum.TextXAlignment.Left
	local info = lbl(card, "", UDim2.new(1, -78, 0, 20), UDim2.fromOffset(8, 36), Color3.fromRGB(150, 110, 40))
	info.TextXAlignment = Enum.TextXAlignment.Left
	local pick = btn(card, "Pick", UDim2.fromOffset(62, 28), UDim2.new(1, -68, 0, 6), Color3.fromRGB(230, 160, 40))
	local clear = btn(card, "Remove", UDim2.fromOffset(62, 24), UDim2.new(1, -68, 0, 40), Color3.fromRGB(200, 90, 80))
	slotUI[i] = { name = name, info = info, pick = pick, clear = clear }
end

-- seçim siyahısı (panelin üstündə)
local picker = Instance.new("ScrollingFrame")
picker.AnchorPoint = Vector2.new(0.5, 1)
picker.Position = UDim2.new(0.5, 0, 1, -230 - LIFT)
picker.Size = UDim2.fromOffset(470, 260)
picker.BackgroundColor3 = Color3.fromRGB(255, 250, 235)
picker.ScrollBarThickness = 6
picker.AutomaticCanvasSize = Enum.AutomaticSize.Y
picker.CanvasSize = UDim2.new()
picker.Visible = false
picker.Parent = gui
round(picker, 12)
do
	local s = Instance.new("UIStroke"); s.Color = GOLD; s.Thickness = 3; s.Parent = picker
	local l = Instance.new("UIListLayout"); l.Padding = UDim.new(0, 4); l.SortOrder = Enum.SortOrder.LayoutOrder; l.Parent = picker
	local p = Instance.new("UIPadding"); p.PaddingTop = UDim.new(0, 6); p.PaddingLeft = UDim.new(0, 6); p.PaddingRight = UDim.new(0, 14); p.PaddingBottom = UDim.new(0, 6); p.Parent = picker
end
local pickIndex = nil

local function nameOf(item)
	local ok, n = pcall(Config.DisplayName, item.id, item.variant)
	return ok and n or item.id
end

local function request(index, uid)
	local ok, res = pcall(RequestFn.InvokeServer, RequestFn, "ChamberSet", index, uid or "")
	if ok and type(res) == "table" and res.ok then
		for k, u in pairs(data.chamber) do
			if u == uid then data.chamber[k] = nil end
		end
		data.chamber[tostring(index)] = uid
	end
end

local renderSlots
local function openPicker(index)
	pickIndex = index
	for _, c in ipairs(picker:GetChildren()) do
		if c:IsA("TextButton") then c:Destroy() end
	end
	local list = {}
	for uid, item in pairs(data.inventory) do
		table.insert(list, { uid = uid, item = item, p = TowerConfig.ItemPower(item) })
	end
	table.sort(list, function(a, b) return a.p > b.p end)
	for i, e in ipairs(list) do
		local f = Config.FighterById[e.item.id]
		local r = f and Config.RarityById[f.rarity]
		local b = btn(picker, "", UDim2.new(1, 0, 0, 34), nil, Color3.fromRGB(250, 244, 228))
		b.LayoutOrder = i
		local n = lbl(b, nameOf(e.item), UDim2.new(0.55, -8, 1, -8), UDim2.fromOffset(8, 4), r and r.color or INK)
		n.TextXAlignment = Enum.TextXAlignment.Left
		local st = Instance.new("UIStroke"); st.Thickness = 1; st.Parent = n
		local s = lbl(b, ("Lv %d • Zenkai %d • %d yrs"):format(e.item.level or 1, e.item.zk or 0, e.item.htcY or 0), UDim2.new(0.45, -8, 1, -10), UDim2.new(0.55, 0, 0, 5), Color3.fromRGB(150, 110, 40))
		s.TextXAlignment = Enum.TextXAlignment.Right
		b.Activated:Connect(function()
			picker.Visible = false
			request(pickIndex, e.uid)
			renderSlots()
		end)
	end
	picker.Visible = true
end

renderSlots = function()
	for i, ui in ipairs(slotUI) do
		local uid = data.chamber[tostring(i)]
		local item = uid and data.inventory[uid]
		if item then
			local f = Config.FighterById[item.id]
			ui.name.Text = nameOf(item)
			ui.name.TextColor3 = (f and Config.RarityById[f.rarity] or {}).color or INK
			ui.info.Text = ("Zenkai %d  •  ⏳ %d years"):format(item.zk or 0, item.htcY or 0)
			ui.clear.Visible = true
			ui.pick.Text = "Swap"
		else
			ui.name.Text = "Empty slot"
			ui.name.TextColor3 = Color3.fromRGB(160, 150, 130)
			ui.info.Text = "Pick a fighter to train"
			ui.clear.Visible = false
			ui.pick.Text = "Pick"
		end
	end
end
for i, ui in ipairs(slotUI) do
	ui.pick.Activated:Connect(function()
		unequip()
		if picker.Visible and pickIndex == i then picker.Visible = false else openPicker(i) end
	end)
	ui.clear.Activated:Connect(function()
		request(i, nil)
		data.chamber[tostring(i)] = nil
		renderSlots()
	end)
end

DataEvent.OnClientEvent:Connect(function(d)
	if type(d) ~= "table" then return end
	if type(d.Inventory) == "table" then data.inventory = d.Inventory end
	if type(d.Chamber) == "table" then data.chamber = d.Chamber end
	if gui.Enabled then renderSlots() end
end)
gui:GetPropertyChangedSignal("Enabled"):Connect(function()
	picker.Visible = false
	if gui.Enabled then renderSlots() end
end)

local state = ReplicatedStorage:WaitForChild("EventState", 30)
task.spawn(function()
	while true do
		if gui.Enabled then
			if state then
				local left = math.max(0, (state:GetAttribute("RiftAt") or 0) - workspace:GetServerTimeNow())
				sub.Text = ("1 day outside = 1 year inside  •  door closes in %d:%02d"):format(left // 60, math.floor(left % 60))
			end
			local p = math.clamp(tonumber(player:GetAttribute("ChamberYear")) or 0, 0, 1)
			TweenService:Create(yearFill, TweenInfo.new(0.45), { Size = UDim2.fromScale(p, 1) }):Play()
			yearText.Text = ("Next year: %d s"):format(math.ceil((1 - p) * TC.YearSeconds))
		end
		task.wait(0.5)
	end
end)
