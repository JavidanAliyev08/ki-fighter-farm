-- LocalScript: StarterPlayer/StarterPlayerScripts/FusionUI
-- Fusion Dance (ExtrasConfig.Fusion): Kami's Lookout-da Piccolo-nun promptu ("PiccoloFusion") -> panel.
-- Öyrənilməyibsə LEARN (Actions.FusionLearn, learnCost Ki). Sonra: 1) host seç, 2) eyni rarity-li partner seç,
-- 3) FU-SION-HA -> Actions.FusionDance(host, part). Aktiv olanda sol aşağıda kiçik taymer. Data: Remotes.DataUpdate.
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local TweenService = game:GetService("TweenService")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Config = require(Shared:WaitForChild("GameConfig"))
local TowerConfig = require(Shared:WaitForChild("TowerConfig"))
local X = require(Shared:WaitForChild("ExtrasConfig"))
local Remotes = ReplicatedStorage:WaitForChild("Remotes")
local RequestFn = Remotes:WaitForChild("Request")
local DataEvent = Remotes:WaitForChild("DataUpdate")

local player = Players.LocalPlayer
local FC = X.Fusion
local FONT = Enum.Font.FredokaOne
local GOLD = Color3.fromRGB(255, 210, 80)
local TEAL = Color3.fromRGB(90, 220, 200)

local state = { inventory = {}, fusion = {}, learned = false }
local pickHost, pickPart = nil, nil

local function corner(p, r) local c = Instance.new("UICorner"); c.CornerRadius = UDim.new(0, r or 10); c.Parent = p end
local function label(parent, text, size, pos, color)
	local l = Instance.new("TextLabel")
	l.BackgroundTransparency = 1; l.Font = FONT; l.TextScaled = true
	l.Text = text; l.Size = size; l.Position = pos or UDim2.new()
	l.TextColor3 = color or Color3.new(1, 1, 1)
	l.Parent = parent
	local s = Instance.new("UIStroke"); s.Thickness = 1.5; s.Parent = l
	return l
end

local gui = Instance.new("ScreenGui")
gui.Name = "FusionUI"
gui.ResetOnSpawn = false
gui.DisplayOrder = 6
gui.Parent = player:WaitForChild("PlayerGui")

---------------------------------------------------------------- aktiv fusion taymeri (sol aşağı, kiçik; düymə yoxdur — pəncərə Piccolo-da açılır)
local timer = label(gui, "", UDim2.fromOffset(260, 24), UDim2.new(0, 140, 1, -180), TEAL)
timer.AnchorPoint = Vector2.new(0, 1) -- BeerusUI bonus yazısının (1,-150) üstündə
timer.TextXAlignment = Enum.TextXAlignment.Left
timer.Visible = false

---------------------------------------------------------------- panel
local panel = Instance.new("Frame")
panel.AnchorPoint = Vector2.new(0.5, 0.5)
panel.Position = UDim2.fromScale(0.5, 0.5)
panel.Size = UDim2.fromOffset(560, 430)
panel.BackgroundColor3 = Color3.fromRGB(28, 26, 40)
panel.Visible = false
panel.Parent = gui
corner(panel, 16)
do local s = Instance.new("UIStroke"); s.Color = TEAL; s.Thickness = 3; s.Parent = panel end
do local c = Instance.new("UISizeConstraint"); c.MaxSize = Vector2.new(560, 430); c.Parent = panel end

label(panel, "🕺 FUSION DANCE", UDim2.new(1, -70, 0, 32), UDim2.fromOffset(16, 10), TEAL).TextXAlignment = Enum.TextXAlignment.Left
local hint = label(panel, "", UDim2.new(1, -32, 0, 34), UDim2.fromOffset(16, 46), Color3.fromRGB(215, 215, 235))
hint.TextXAlignment = Enum.TextXAlignment.Left
hint.TextWrapped = true
local close = Instance.new("TextButton")
close.AnchorPoint = Vector2.new(1, 0); close.Position = UDim2.new(1, -10, 0, 10); close.Size = UDim2.fromOffset(32, 32)
close.BackgroundColor3 = Color3.fromRGB(200, 50, 60); close.Font = FONT; close.TextScaled = true; close.TextColor3 = Color3.new(1, 1, 1); close.Text = "X"
close.Parent = panel
corner(close, 16)

local list = Instance.new("ScrollingFrame")
list.Position = UDim2.fromOffset(16, 88)
list.Size = UDim2.new(1, -32, 1, -170)
list.BackgroundColor3 = Color3.fromRGB(20, 18, 30)
list.BorderSizePixel = 0
list.ScrollBarThickness = 6
list.AutomaticCanvasSize = Enum.AutomaticSize.Y
list.CanvasSize = UDim2.new()
list.Parent = panel
corner(list, 10)
do local l = Instance.new("UIListLayout"); l.Padding = UDim.new(0, 4); l.SortOrder = Enum.SortOrder.LayoutOrder; l.Parent = list end
do local p = Instance.new("UIPadding"); p.PaddingTop = UDim.new(0, 4); p.PaddingLeft = UDim.new(0, 4); p.PaddingRight = UDim.new(0, 10); p.Parent = list end

local result = label(panel, "", UDim2.new(1, -200, 0, 28), UDim2.new(0, 16, 1, -70), GOLD)
result.TextXAlignment = Enum.TextXAlignment.Left
local fuseBtn = Instance.new("TextButton")
fuseBtn.AnchorPoint = Vector2.new(1, 1); fuseBtn.Position = UDim2.new(1, -16, 1, -16); fuseBtn.Size = UDim2.fromOffset(170, 50)
fuseBtn.BackgroundColor3 = Color3.fromRGB(40, 170, 150); fuseBtn.Font = FONT; fuseBtn.TextScaled = true; fuseBtn.TextColor3 = Color3.new(1, 1, 1)
fuseBtn.Text = "FU-SION-HA!"
fuseBtn.Parent = panel
corner(fuseBtn, 12)
local status = label(panel, "", UDim2.new(1, -200, 0, 22), UDim2.new(0, 16, 1, -38), Color3.fromRGB(255, 130, 120))
status.TextXAlignment = Enum.TextXAlignment.Left

---------------------------------------------------------------- məlumat
local function fmt(n) return Config.FormatNumber(math.floor(n)) end
local function nameOf(item)
	return item and Config.DisplayName(item.id, item.variant) or "?"
end
local function rarityOf(item)
	local f = item and Config.FighterById[item.id]
	return f and f.rarity or "?"
end
local function active(): boolean
	return state.fusion.untilT ~= nil and workspace:GetServerTimeNow() < state.fusion.untilT
end
local function cooldownLeft(): number
	return math.max(0, (state.fusion.cdUntil or 0) - workspace:GetServerTimeNow())
end
-- fusion çarpanı olmadan güc (seçim üçün)
local function basePower(item)
	local copy = table.clone(item)
	copy.fuseUntil, copy.fuseRole = nil, nil
	return TowerConfig.ItemPower(copy)
end

local rows = {}
local function render()
	for _, r in ipairs(rows) do r:Destroy() end
	rows = {}
	local now = workspace:GetServerTimeNow()
	if active() then
		local h, p = state.inventory[state.fusion.host], state.inventory[state.fusion.part]
		hint.Text = ("%s + %s are fused! %d:%02d left."):format(nameOf(h), nameOf(p), (state.fusion.untilT - now) // 60, math.floor((state.fusion.untilT - now) % 60))
		result.Text = h and ("Fusion Power: " .. fmt(TowerConfig.ItemPower(h))) or ""
		fuseBtn.Visible = false
		return
	end
	fuseBtn.Visible = true
	if not state.learned then
		hint.Text = "Piccolo: \"Want to learn the Fusion Dance? Prove your dedication first.\" (" .. fmt(FC.learnCost) .. " Ki)"
		fuseBtn.Text = "LEARN (" .. fmt(FC.learnCost) .. ")"
		result.Text = "Fusion = two fighters of the same rarity become one: x" .. FC.powerMult .. " Power & x" .. (FC.incomeMult or 1) .. " Ki for " .. FC.duration // 60 .. " min"
		return
	end
	fuseBtn.Text = "FU-SION-HA!"
	local cd = cooldownLeft()
	if cd > 0 then
		hint.Text = ("Your fighters are worn out. Next fusion in %d min."):format(math.ceil(cd / 60))
	elseif not pickHost then
		hint.Text = "1) Pick the fighter who leads the fusion (Lv " .. FC.minLevel .. "+). Fusion = x" .. FC.powerMult .. " Power & x" .. (FC.incomeMult or 1) .. " Ki for " .. FC.duration // 60 .. " min."
	else
		hint.Text = "2) Pick a partner of the SAME rarity (" .. rarityOf(state.inventory[pickHost]) .. "). The partner hides inside the fusion."
	end
	-- güclüdən zəifə, ən çox 40
	local items = {}
	for uid, it in pairs(state.inventory) do
		if Config.FighterById[it.id] then table.insert(items, { uid = uid, it = it, p = basePower(it) }) end
	end
	table.sort(items, function(a, b) return a.p > b.p end)
	local hostRar = pickHost and state.inventory[pickHost] and rarityOf(state.inventory[pickHost])
	for i = 1, math.min(40, #items) do
		local e = items[i]
		local ok = (e.it.level or 1) >= FC.minLevel and (not hostRar or rarityOf(e.it) == hostRar)
		local b = Instance.new("TextButton")
		b.LayoutOrder = i
		b.Size = UDim2.new(1, 0, 0, 34)
		b.Font = FONT
		b.TextScaled = true
		b.TextXAlignment = Enum.TextXAlignment.Left
		b.TextColor3 = ok and Color3.new(1, 1, 1) or Color3.fromRGB(120, 120, 135)
		local sel = e.uid == pickHost and "  [LEAD]" or (e.uid == pickPart and "  [PARTNER]" or "")
		b.Text = ("  %s  •  %s  •  Lv %d  •  ⚔ %s%s"):format(nameOf(e.it), rarityOf(e.it), e.it.level or 1, fmt(e.p), sel)
		b.BackgroundColor3 = (e.uid == pickHost or e.uid == pickPart) and Color3.fromRGB(40, 120, 110) or Color3.fromRGB(45, 42, 64)
		b.Parent = list
		corner(b, 8)
		b.Activated:Connect(function()
			if not ok then return end
			if not pickHost or e.uid == pickHost then
				pickHost = (pickHost == e.uid) and nil or e.uid
				pickPart = nil
			else
				pickPart = (pickPart == e.uid) and nil or e.uid
			end
			render()
		end)
		table.insert(rows, b)
	end
	local h = pickHost and state.inventory[pickHost]
	result.Text = (h and pickPart) and ("Fusion Power: " .. fmt(basePower(h) * FC.powerMult)) or ""
end

fuseBtn.Activated:Connect(function()
	if not state.learned then
		local ok, res = pcall(RequestFn.InvokeServer, RequestFn, "FusionLearn")
		if ok and type(res) == "table" and res.ok then
			state.learned = true
			status.Text = ""
			render()
		else
			status.Text = (ok and type(res) == "table" and res.msg) or "Request failed"
		end
		return
	end
	if not pickHost or not pickPart then status.Text = "Pick a lead and a partner first" return end
	local ok, res = pcall(RequestFn.InvokeServer, RequestFn, "FusionDance", pickHost, pickPart)
	if ok and type(res) == "table" and res.ok then
		status.Text = ""
		pickHost, pickPart = nil, nil
		-- rəqs: panel parlayır
		local flash = Instance.new("Frame")
		flash.Size = UDim2.fromScale(1, 1); flash.BackgroundColor3 = Color3.fromRGB(255, 255, 220); flash.BorderSizePixel = 0; flash.ZIndex = 10
		flash.Parent = panel
		corner(flash, 16)
		TweenService:Create(flash, TweenInfo.new(0.9), { BackgroundTransparency = 1 }):Play()
		task.delay(1, function() flash:Destroy() end)
	else
		status.Text = (ok and type(res) == "table" and res.msg) or "Request failed"
	end
end)

-- Kami's Lookout-da Piccolo-nun promptu (KamiLookout.server.lua) pəncərəni açır
game:GetService("ProximityPromptService").PromptTriggered:Connect(function(prompt)
	if prompt.Name == "PiccoloFusion" then
		panel.Visible = true
		status.Text = ""
		render()
	end
end)
close.Activated:Connect(function() panel.Visible = false end)
-- Piccolo-dan uzaqlaşanda pəncərə bağlanır
task.spawn(function()
	while true do
		task.wait(0.5)
		if panel.Visible then
			local L = workspace:FindFirstChild("KamiLookout")
			local spot = L and L:FindFirstChild("PiccoloSpot")
			local root = player.Character and player.Character:FindFirstChild("HumanoidRootPart")
			if not spot or not root or (root.Position - spot.Position).Magnitude > FC.piccoloRange + 10 then panel.Visible = false end
		end
	end
end)

DataEvent.OnClientEvent:Connect(function(d)
	if type(d) ~= "table" then return end
	if d.Inventory then state.inventory = d.Inventory end
	if d.Fusion then state.fusion = d.Fusion end
	if d.FusionLearned ~= nil then state.learned = d.FusionLearned == true end
	if pickHost and not state.inventory[pickHost] then pickHost = nil end
	if pickPart and not state.inventory[pickPart] then pickPart = nil end
end)

-- aktiv fusion taymeri + açıq paneli yenilə
task.spawn(function()
	while true do
		task.wait(1)
		if active() then
			local left = state.fusion.untilT - workspace:GetServerTimeNow()
			local h = state.inventory[state.fusion.host]
			timer.Text = ("🕺 Fusion: %s  %d:%02d"):format(h and nameOf(h) or "?", left // 60, math.floor(left % 60))
			timer.Visible = true
			if panel.Visible then render() end
		else
			timer.Visible = false
		end
	end
end)
