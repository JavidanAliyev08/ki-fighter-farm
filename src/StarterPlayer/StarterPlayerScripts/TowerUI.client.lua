-- LocalScript: StarterPlayerScripts/TowerUI
-- Infinity Tower pəncərəsi: 4 fighter seç -> Start -> server nəticəni hesablayır -> burada döyüş animasiyası.
-- Açılış: ClientUI-dəki "Tower" düyməsi (KiFighterFarmUI.SideButtons.TowerButton).
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local TweenService = game:GetService("TweenService")
local CollectionService = game:GetService("CollectionService")

local player = Players.LocalPlayer
local Shared = ReplicatedStorage:WaitForChild("Shared")
local Config = require(Shared:WaitForChild("GameConfig"))
local RankConfig = require(Shared:WaitForChild("RankConfig"))
local TowerConfig = require(Shared:WaitForChild("TowerConfig"))
local TraitConfig = require(Shared:WaitForChild("TraitConfig"))
local BossDrops = require(Shared:WaitForChild("BossDrops"))
local BossDropsUI = require(Shared:WaitForChild("BossDropsUI"))
local FighterBuilder = require(Shared:WaitForChild("FighterBuilder"))
local ButtonStyle = require(Shared:WaitForChild("ButtonStyle"))
local PanelStyle = require(Shared:WaitForChild("PanelStyle"))
local GameAudio = require(Shared:WaitForChild("GameAudio"))
local Remotes = ReplicatedStorage:WaitForChild("Remotes")
local RequestFn = Remotes:WaitForChild("Request")
local DataEvent = Remotes:WaitForChild("DataUpdate")

local fmt = Config.FormatNumber
local fmtKi = Config.FormatKi or fmt -- Ki (pul) üçün; fmt = Power, say, XP
local FONT = Enum.Font.FredokaOne
local PANEL = Color3.fromRGB(40, 37, 58)
local CARD = Color3.fromRGB(28, 26, 40)
local ACCENT = Color3.fromRGB(230, 70, 90)
local MAX = TowerConfig.MaxFloor
local SIZE = TowerConfig.TeamSize

local state = {
	cycle = 1,
	inventory = {},
	downed = {}, -- [uid] = bərpa vaxtı (os.time): KO fighter-lər döyüşə çıxa bilmir
	highest = 0,
	best = 0, -- bu dövrdə ən yüksək keçilmiş (uduzanda highest 0 olur, best qalır)
	team = {}, -- [1..4] = uid
	floor = 1,
	auto = true,
	fighting = false,
}

-- UI helpers ----------------------------------------------------------------
local function corner(p, r)
	local c = Instance.new("UICorner"); c.CornerRadius = UDim.new(0, r or 10); c.Parent = p
end
local function label(parent, text, size, pos, color)
	local l = Instance.new("TextLabel")
	l.BackgroundTransparency = 1; l.Font = FONT; l.TextScaled = true
	l.Text = text; l.Size = size; l.Position = pos or UDim2.new()
	l.TextColor3 = color or Color3.new(1, 1, 1)
	l.Parent = parent
	local st = Instance.new("UIStroke"); st.Thickness = 1.5; st.Parent = l
	return l
end
local function button(parent, text, size, pos, color)
	local b = Instance.new("TextButton")
	b.AutoButtonColor = true; b.Font = FONT; b.TextScaled = true
	b.Text = text; b.Size = size; b.Position = pos or UDim2.new()
	b.BackgroundColor3 = color
	b.TextColor3 = Color3.new(1, 1, 1)
	b.Parent = parent
	ButtonStyle.apply(b, color)
	local pad = Instance.new("UIPadding")
	pad.PaddingTop = UDim.new(0, 4); pad.PaddingBottom = UDim.new(0, 4)
	pad.PaddingLeft = UDim.new(0, 6); pad.PaddingRight = UDim.new(0, 6)
	pad.Parent = b
	return b
end
local function frame(parent, size, pos, color, transparency)
	local f = Instance.new("Frame")
	f.Size = size; f.Position = pos or UDim2.new()
	f.BackgroundColor3 = color or CARD
	f.BackgroundTransparency = transparency or 0
	f.BorderSizePixel = 0
	f.Parent = parent
	return f
end

local function itemOf(uid)
	return uid and state.inventory[uid]
end

local AuraConfig = require(Shared:WaitForChild("AuraConfig"))
state.auraPower = 1 -- taxılan auranın Power bonusu (serverdə də tətbiq olunur)

local function teamPower(): number
	local total = 0
	for i = 1, SIZE do
		total += TowerConfig.ItemPower(itemOf(state.team[i]), TowerConfig.Bosses[state.floor] ~= nil)
	end
	return math.floor(total * state.auraPower)
end

local function difficulty(power: number, enemy: number)
	local r = enemy > 0 and power / enemy or 0
	if r >= 1.5 then return "Easy", Color3.fromRGB(110, 255, 120) end
	if r >= 1 then return "Medium", Color3.fromRGB(255, 225, 80) end
	if r >= 0.6 then return "Hard", Color3.fromRGB(255, 150, 50) end
	return "Impossible", Color3.fromRGB(255, 70, 70)
end

-- Fighter modeli (ViewportFrame üçün): tag və baş üstü panel silinir
local function buildModel(id, level, variant, rank, cf)
	local ok, m = pcall(FighterBuilder.Build, id, level, cf or CFrame.new(), variant, rank)
	if not ok or not m then return nil end
	CollectionService:RemoveTag(m, "KFF_Fighter")
	FighterBuilder.Pose(m)
	local info = m:FindFirstChild("Info")
	if info then info:Destroy() end
	return m
end

local function newViewport(parent, size, pos)
	local vp = Instance.new("ViewportFrame")
	vp.Size = size; vp.Position = pos or UDim2.new()
	vp.BackgroundTransparency = 1
	vp.Ambient = Color3.fromRGB(170, 170, 185)
	vp.LightColor = Color3.new(1, 1, 1)
	vp.LightDirection = Vector3.new(-1, -1, 1)
	vp.Parent = parent
	local cam = Instance.new("Camera")
	cam.FieldOfView = 40
	cam.Parent = vp
	vp.CurrentCamera = cam
	return vp, cam
end

-- Bir modeli ViewportFrame-də öndən göstərir (model irəli = -Z)
local function showModel(vp, cam, m)
	m.Parent = vp
	local cf, sz = m:GetBoundingBox()
	local h = math.max(sz.Y, 4)
	local focus = cf.Position
	cam.CFrame = CFrame.lookAt(focus + Vector3.new(0, h * 0.1, -h * 1.55), focus)
end

-- Window --------------------------------------------------------------------
local gui = Instance.new("ScreenGui")
gui.Name = "TowerUI"
gui.ResetOnSpawn = false
gui.ZIndexBehavior = Enum.ZIndexBehavior.Sibling
gui.DisplayOrder = 5
gui.Parent = player:WaitForChild("PlayerGui")

local win = Instance.new("Frame")
win.AnchorPoint = Vector2.new(0.5, 0.5)
win.Position = UDim2.fromScale(0.5, 0.53)
win.Size = UDim2.fromScale(0.82, 0.8)
win.BackgroundColor3 = PANEL
win.Visible = false
win.Parent = gui
do
	local c = Instance.new("UISizeConstraint")
	c.MinSize = Vector2.new(380, 300)
	c.MaxSize = Vector2.new(1000, 580)
	c.Parent = win
end
local header = PanelStyle.window(win, ACCENT, "Tenkaichi Budokai", "🥋")
PanelStyle.shadow(win, 10, 0.5)
local closeBtn = button(header, "X", UDim2.new(0, 42, 0, 40), UDim2.new(1, -48, 0, 4), Color3.fromRGB(230, 70, 70))
-- Senzu Bean: KO fighterləri sağaldır (bean yoxdursa Korin-dən Ki ilə alınır)
local senzuBtn = button(header, "🫘 Senzu", UDim2.new(0, 190, 0, 40), UDim2.new(1, -246, 0, 4), Color3.fromRGB(60, 150, 70))
state.senzu, state.income = 0, 0

-- Sol: döyüş hazırlığı
local main = frame(win, UDim2.new(0.72, -18, 1, -80), UDim2.new(0, 12, 0, 68), CARD, 0.2)
corner(main, 12)

local prevBtn = button(main, "<", UDim2.new(0.1, 0, 0.13, 0), UDim2.new(0.02, 0, 0.02, 0), Color3.fromRGB(90, 90, 120))
local nextBtn = button(main, ">", UDim2.new(0.1, 0, 0.13, 0), UDim2.new(0.88, 0, 0.02, 0), Color3.fromRGB(90, 90, 120))
local floorTitle = label(main, "Floor 1", UDim2.new(0.74, 0, 0.13, 0), UDim2.new(0.13, 0, 0.02, 0), Color3.fromRGB(255, 255, 255))
local zoneLabel = label(main, "", UDim2.new(0.6, 0, 0.065, 0), UDim2.new(0.2, 0, 0.155, 0))
local enemyLabel = label(main, "", UDim2.new(0.94, 0, 0.075, 0), UDim2.new(0.03, 0, 0.225, 0))
local powerLabel = label(main, "", UDim2.new(0.94, 0, 0.06, 0), UDim2.new(0.03, 0, 0.305, 0), Color3.fromRGB(255, 230, 120))

local slotsRow = frame(main, UDim2.new(0.96, 0, 0.44, 0), UDim2.new(0.02, 0, 0.38, 0), CARD, 1)
do
	local l = Instance.new("UIListLayout")
	l.FillDirection = Enum.FillDirection.Horizontal
	l.HorizontalAlignment = Enum.HorizontalAlignment.Center
	l.Padding = UDim.new(0.015, 0)
	l.Parent = slotsRow
end

local bestBtn = button(main, "Equip Best", UDim2.new(0.3, 0, 0.12, 0), UDim2.new(0.03, 0, 0.855, 0), Color3.fromRGB(60, 170, 90))
local startBtn = button(main, "Start", UDim2.new(0.34, 0, 0.12, 0), UDim2.new(0.35, 0, 0.855, 0), Color3.fromRGB(240, 170, 40))
local autoBtn = button(main, "Auto: OFF", UDim2.new(0.27, 0, 0.12, 0), UDim2.new(0.705, 0, 0.855, 0), Color3.fromRGB(90, 90, 120))

-- Sağ: mükafatlar
local side = frame(win, UDim2.new(0.28, -12, 1, -80), UDim2.new(0.72, 0, 0, 68), CARD, 0.2)
corner(side, 12)
local rewardTitle = label(side, "Floor 1", UDim2.new(0.9, 0, 0.1, 0), UDim2.new(0.05, 0, 0.02, 0))
local rewardStatus = label(side, "", UDim2.new(0.9, 0, 0.06, 0), UDim2.new(0.05, 0, 0.12, 0), Color3.fromRGB(110, 255, 120))
local rewardList = Instance.new("ScrollingFrame") -- boss mərtəbəsində drop siyahısı uzundur: sürüşür
rewardList.Size = UDim2.new(0.94, 0, 0.6, 0)
rewardList.Position = UDim2.new(0.05, 0, 0.2, 0)
rewardList.BackgroundTransparency = 1
rewardList.BorderSizePixel = 0
rewardList.ScrollBarThickness = 5
rewardList.ScrollBarImageColor3 = Color3.fromRGB(150, 150, 190)
rewardList.AutomaticCanvasSize = Enum.AutomaticSize.Y
rewardList.CanvasSize = UDim2.new()
rewardList.Parent = side
do
	local pad = Instance.new("UIPadding")
	pad.PaddingTop, pad.PaddingBottom = UDim.new(0, 2), UDim.new(0, 2)
	pad.PaddingLeft, pad.PaddingRight = UDim.new(0, 2), UDim.new(0, 10)
	pad.Parent = rewardList
	local l = Instance.new("UIListLayout")
	l.Padding = UDim.new(0, 6)
	l.SortOrder = Enum.SortOrder.LayoutOrder
	l.Parent = rewardList
end
local nextBossLabel = label(side, "", UDim2.new(0.9, 0, 0.12, 0), UDim2.new(0.05, 0, 0.84, 0), Color3.fromRGB(255, 120, 140))

local statusLabel = label(win, "", UDim2.new(0.6, 0, 0, 22), UDim2.new(0.2, 0, 1, -24), Color3.fromRGB(255, 120, 120))

-- Slot kartları ----------------------------------------------------------------
local slotCards = {}
local openPicker -- forward

local function renderSlot(i)
	local card = slotCards[i]
	for _, c in ipairs(card:GetChildren()) do
		if not c:IsA("UICorner") and not c:IsA("UIStroke") and not c:IsA("UIGradient") then c:Destroy() end
	end
	local item = itemOf(state.team[i])
	local f = item and Config.FighterById[item.id]
	if not f then
		card.Text = "+\nSelect a Fighter"
		return
	end
	card.Text = ""
	local vp, cam = newViewport(card, UDim2.new(1, 0, 0.66, 0), UDim2.new(0, 0, 0.02, 0))
	local m = buildModel(item.id, item.level, item.variant, item.rank)
	if m then showModel(vp, cam, m) end
	local r = Config.RarityById[f.rarity]
	label(card, f.name, UDim2.new(0.94, 0, 0.12, 0), UDim2.new(0.03, 0, 0.68, 0), r and r.color)
	label(card, "Lv" .. (item.level or 1) .. "  [" .. (item.rank or "E") .. "]", UDim2.new(0.94, 0, 0.09, 0), UDim2.new(0.03, 0, 0.8, 0), Color3.fromRGB(210, 210, 225))
	label(card, "⚡ " .. fmt(TowerConfig.ItemPower(item)), UDim2.new(0.94, 0, 0.09, 0), UDim2.new(0.03, 0, 0.89, 0), Color3.fromRGB(255, 230, 120))
end

for i = 1, SIZE do
	local card = Instance.new("TextButton")
	card.Size = UDim2.new(0.235, 0, 1, 0)
	card.BackgroundColor3 = Color3.fromRGB(22, 20, 32)
	card.AutoButtonColor = true
	card.Font = FONT
	card.TextScaled = true
	card.TextColor3 = Color3.fromRGB(200, 200, 215)
	card.Text = ""
	card.LayoutOrder = i
	card.Parent = slotsRow
	corner(card, 12)
	local st = Instance.new("UIStroke"); st.Color = Color3.fromRGB(70, 66, 95); st.Thickness = 2
	st.ApplyStrokeMode = Enum.ApplyStrokeMode.Border; st.Parent = card
	slotCards[i] = card
	card.Activated:Connect(function()
		if not state.fighting then openPicker(i) end
	end)
end

-- Mükafat kartı
local function rewardCard(order, icon, text, color)
	local c = frame(rewardList, UDim2.new(1, 0, 0, 44), nil, Color3.fromRGB(22, 20, 32))
	c.LayoutOrder = order
	corner(c, 10)
	local st = Instance.new("UIStroke"); st.Color = color; st.Thickness = 2; st.Parent = c
	label(c, icon, UDim2.new(0, 34, 1, -8), UDim2.fromOffset(6, 4))
	local t = label(c, text, UDim2.new(1, -50, 1, -10), UDim2.fromOffset(44, 5), color)
	t.TextXAlignment = Enum.TextXAlignment.Left
end

local function rewardText(r)
	if r.kind == "Ki" then return "💰", "+" .. fmtKi(r.amount) .. " Ki", Color3.fromRGB(120, 255, 140) end
	if r.kind == "DragonBalls" then return "🟠", "+" .. r.amount .. " Dragon Balls", Color3.fromRGB(255, 170, 50) end
	local cube = Config.CapsuleById[r.id]
	if r.kind == "Senzu" then return "🫘", "+" .. r.amount .. " Senzu Bean" .. (r.amount > 1 and "s" or ""), Color3.fromRGB(110, 230, 110) end
	return "💊", (cube and cube.name or tostring(r.id)), (cube and cube.color) or Color3.new(1, 1, 1)
end

-- Boss / mini-boss mərtəbəsinin drop şansları (server TowerFight qaydası: ilk keçid zəmanətli, Wrath 2 cəhd, Scavenger)
local function bossDrops(floor: number)
	local items = {}
	for _, uid in pairs(state.team) do
		if state.inventory[uid] then table.insert(items, state.inventory[uid]) end
	end
	local wrath = os.time() < (tonumber(player:GetAttribute("WrathUntil")) or 0)
	return BossDrops.Tower(floor, TowerConfig.Enemy(floor, state.cycle).kind, floor > (state.best or 0), wrath, TraitConfig.DropLuck(items))
end

local function nextBossFrom(floor: number)
	for f = floor, MAX do
		local b = TowerConfig.Bosses[f]
		if b and b.kind == "boss" then return f, b end
	end
	return nil
end

-- Refresh -------------------------------------------------------------------
local function refresh()
	local floor = state.floor
	local enemy = TowerConfig.Enemy(floor, state.cycle)
	local zone = TowerConfig.ZoneOf(floor)
	local power = teamPower()

	floorTitle.Text = "Floor " .. floor .. " / " .. MAX .. (state.cycle > 1 and ("  •  Cycle " .. state.cycle) or "")
	local diff, dColor = difficulty(power, enemy.power)
	zoneLabel.Text = zone.name .. "  •  " .. diff
	zoneLabel.TextColor3 = dColor

	if enemy.kind == "boss" then
		enemyLabel.Text = "👑 BOSS: " .. enemy.name .. (enemy.title and ("  - " .. enemy.title) or "")
		enemyLabel.TextColor3 = Color3.fromRGB(255, 80, 100)
	elseif enemy.kind == "mini" then
		enemyLabel.Text = "💀 Mini-Boss: " .. enemy.name
		enemyLabel.TextColor3 = Color3.fromRGB(255, 160, 60)
	else
		enemyLabel.Text = "VS  " .. enemy.name
		enemyLabel.TextColor3 = zone.color
	end
	powerLabel.Text = "Your Power ⚡ " .. fmt(power) .. "   vs   Enemy ⚡ " .. fmt(enemy.power)

	prevBtn.Visible = floor > 1
	nextBtn.Visible = floor < math.min(state.highest + 1, MAX)

	rewardTitle.Text = "Floor " .. floor .. " Rewards"
	-- mükafatlar hər qələbədə verilir; ilk keçid Trait Shard-ı ikiqat edir
	local first = floor > math.max(state.best, state.highest)
	if first then
		rewardStatus.Text = "Every win  •  First clear: x" .. TraitConfig.Shards.FirstClearMult .. " Shards!"
		rewardStatus.TextColor3 = Color3.fromRGB(110, 255, 120)
	else
		rewardStatus.Text = "Every win ✓"
		rewardStatus.TextColor3 = Color3.fromRGB(150, 200, 255)
	end
	for _, c in ipairs(rewardList:GetChildren()) do
		if c:IsA("Frame") then c:Destroy() end
	end
	local rewards = TowerConfig.Rewards(floor, state.cycle)
	for i, r in ipairs(rewards) do
		rewardCard(i, rewardText(r))
	end
	local shards = (TraitConfig.Shards[enemy.kind] or TraitConfig.Shards.grunt) * (first and TraitConfig.Shards.FirstClearMult or 1)
	rewardCard(#rewards + 1, "🔮", "+" .. shards .. " Trait Shard" .. (shards > 1 and "s" or ""), Color3.fromRGB(190, 120, 255))
	for i, d in ipairs(bossDrops(floor)) do
		rewardCard(#rewards + 1 + i, d.icon, BossDrops.Percent(d.chance) .. "  " .. d.name, d.color)
	end
	local bf, b = nextBossFrom(floor)
	nextBossLabel.Text = bf and ("Next Boss: Floor " .. bf .. "\n" .. b.name) or "Budokai complete!"

	autoBtn.Text = state.auto and "Auto: ON" or "Auto: OFF"
	autoBtn.BackgroundColor3 = state.auto and Color3.fromRGB(60, 170, 90) or Color3.fromRGB(90, 90, 120)
	startBtn.Text = state.highest >= MAX and floor == MAX and "Replay" or "Start"
end

local function refreshSlots()
	for i = 1, SIZE do renderSlot(i) end
	refresh()
end

-- Komandadan satılmış/silinmiş fighterləri çıxarır
local function cleanTeam()
	local changed = false
	for i = 1, SIZE do
		if state.team[i] and not state.inventory[state.team[i]] then
			state.team[i] = nil
			changed = true
		end
	end
	return changed
end

local function isDown(uid: string): boolean
	local t = state.downed[uid]
	return t ~= nil and t > os.time()
end

local function equipBest()
	local list = {}
	for uid, item in pairs(state.inventory) do
		if not isDown(uid) then table.insert(list, { uid = uid, p = TowerConfig.ItemPower(item) }) end
	end
	table.sort(list, function(a, b) return a.p > b.p end)
	state.team = {}
	for i = 1, math.min(SIZE, #list) do state.team[i] = list[i].uid end
	refreshSlots()
end

-- Picker --------------------------------------------------------------------
local picker = frame(win, UDim2.new(1, -24, 1, -80), UDim2.new(0, 12, 0, 68), Color3.fromRGB(18, 16, 28), 0.05)
picker.Visible = false
picker.ZIndex = 5
corner(picker, 12)
local pickTitle = label(picker, "Select a Fighter", UDim2.new(0.5, 0, 0, 34), UDim2.new(0.02, 0, 0, 6))
pickTitle.TextXAlignment = Enum.TextXAlignment.Left
local pickRemove = button(picker, "Remove", UDim2.new(0, 110, 0, 34), UDim2.new(1, -230, 0, 6), Color3.fromRGB(200, 90, 60))
local pickClose = button(picker, "Back", UDim2.new(0, 100, 0, 34), UDim2.new(1, -112, 0, 6), Color3.fromRGB(90, 90, 120))
local pickScroll = Instance.new("ScrollingFrame")
pickScroll.BackgroundTransparency = 1
pickScroll.BorderSizePixel = 0
pickScroll.Position = UDim2.new(0, 8, 0, 48)
pickScroll.Size = UDim2.new(1, -16, 1, -56)
pickScroll.AutomaticCanvasSize = Enum.AutomaticSize.Y
pickScroll.CanvasSize = UDim2.new()
pickScroll.ScrollBarThickness = 8
pickScroll.Parent = picker
local pickGrid = Instance.new("UIGridLayout")
pickGrid.CellSize = UDim2.new(0.25, -8, 0, 92)
pickGrid.CellPadding = UDim2.fromOffset(8, 8)
pickGrid.SortOrder = Enum.SortOrder.LayoutOrder
pickGrid.Parent = pickScroll

local pickSlot = 1

openPicker = function(slot)
	pickSlot = slot
	pickRemove.Visible = state.team[slot] ~= nil
	for _, c in ipairs(pickScroll:GetChildren()) do
		if c:IsA("GuiObject") then c:Destroy() end
	end
	local used = {}
	for i = 1, SIZE do
		if i ~= slot and state.team[i] then used[state.team[i]] = true end
	end
	local list = {}
	for uid, item in pairs(state.inventory) do
		if not used[uid] and Config.FighterById[item.id] and not isDown(uid) then
			table.insert(list, { uid = uid, item = item, p = TowerConfig.ItemPower(item) })
		end
	end
	table.sort(list, function(a, b) return a.p > b.p end)
	for i, e in ipairs(list) do
		local f = Config.FighterById[e.item.id]
		local r = Config.RarityById[f.rarity]
		local b = Instance.new("TextButton")
		b.LayoutOrder = i
		b.Text = ""
		b.BackgroundColor3 = state.team[slot] == e.uid and Color3.fromRGB(50, 80, 60) or Color3.fromRGB(34, 31, 50)
		b.AutoButtonColor = true
		b.Parent = pickScroll
		corner(b, 10)
		local st = Instance.new("UIStroke"); st.Color = r and r.color or Color3.new(1, 1, 1); st.Thickness = 2
		st.ApplyStrokeMode = Enum.ApplyStrokeMode.Border; st.Parent = b
		label(b, f.name, UDim2.new(0.94, 0, 0.32, 0), UDim2.new(0.03, 0, 0.05, 0), r and r.color)
		local variant = e.item.variant ~= "Normal" and (e.item.variant .. " • ") or ""
		label(b, variant .. "Lv" .. (e.item.level or 1) .. " • [" .. (e.item.rank or "E") .. "]", UDim2.new(0.94, 0, 0.24, 0), UDim2.new(0.03, 0, 0.4, 0), Color3.fromRGB(210, 210, 225))
		label(b, "⚡ " .. fmt(e.p), UDim2.new(0.94, 0, 0.26, 0), UDim2.new(0.03, 0, 0.68, 0), Color3.fromRGB(255, 230, 120))
		b.Activated:Connect(function()
			state.team[pickSlot] = e.uid
			picker.Visible = false
			renderSlot(pickSlot)
			refresh()
		end)
	end
	if #list == 0 then
		local l = label(pickScroll, "No fighters available", UDim2.new(1, 0, 0, 40), nil, Color3.fromRGB(200, 200, 215))
		l.LayoutOrder = 1
	end
	picker.Visible = true
end

pickRemove.Activated:Connect(function()
	state.team[pickSlot] = nil
	picker.Visible = false
	renderSlot(pickSlot)
	refresh()
end)
pickClose.Activated:Connect(function() picker.Visible = false end)

-- Battle (Rankings üslubu) ---------------------------------------------------
-- Tam ekran: sol = bizim fighter, sağ = düşmən. Fighterlər ən güclüdən ən zəifə sıra ilə çıxır.
-- "Hide" -> döyüş arxa planda davam edir, ekranın altında FLOOR nişanı (kliklə geri açılır).
local HITS = TowerConfig.HitsPerFighter

local bGui = Instance.new("ScreenGui")
bGui.Name = "TowerBattle"
bGui.ResetOnSpawn = false
bGui.IgnoreGuiInset = true
bGui.ZIndexBehavior = Enum.ZIndexBehavior.Sibling
bGui.DisplayOrder = 6
bGui.Enabled = false
bGui.Parent = player.PlayerGui

frame(bGui, UDim2.fromScale(1, 1), nil, Color3.new(0, 0, 0), 0.55)

local floorTitleB = label(bGui, "Floor 1", UDim2.fromScale(0.4, 0.11), UDim2.fromScale(0.3, 0.04))
floorTitleB:FindFirstChildOfClass("UIStroke").Thickness = 4
local resultLabel = label(bGui, "", UDim2.fromScale(0.3, 0.1), UDim2.fromScale(0.35, 0.38), Color3.fromRGB(255, 80, 80))
resultLabel:FindFirstChildOfClass("UIStroke").Thickness = 4
resultLabel.ZIndex = 5

local function fighterCard(xCenter: number, stroke: Color3, top: Color3, bottom: Color3)
	local holder = Instance.new("Frame")
	holder.AnchorPoint = Vector2.new(0.5, 0)
	holder.Position = UDim2.fromScale(xCenter, 0.13)
	holder.Size = UDim2.fromScale(0.28, 0.62)
	holder.BackgroundColor3 = Color3.new(1, 1, 1)
	holder.BorderSizePixel = 0
	holder.Parent = bGui
	local ar = Instance.new("UIAspectRatioConstraint"); ar.AspectRatio = 0.72; ar.Parent = holder
	corner(holder, 18)
	local st = Instance.new("UIStroke"); st.Color = stroke; st.Thickness = 4
	st.ApplyStrokeMode = Enum.ApplyStrokeMode.Border; st.Parent = holder
	local g = Instance.new("UIGradient"); g.Rotation = 90; g.Color = ColorSequence.new(top, bottom); g.Parent = holder
	local vp, cam = newViewport(holder, UDim2.fromScale(1, 0.8), UDim2.fromScale(0, 0.04))
	local power = label(holder, "", UDim2.fromScale(0.8, 0.1), UDim2.fromScale(0.1, 0.86))
	local order = label(holder, "", UDim2.fromScale(0.22, 0.07), UDim2.fromScale(0.04, 0.03), Color3.fromRGB(220, 220, 235))
	-- HP bar (kartın altında)
	local bar = frame(holder, UDim2.new(1.02, 0, 0.075, 0), UDim2.new(-0.01, 0, 1, 14), Color3.fromRGB(20, 18, 26))
	corner(bar, 100)
	local bst = Instance.new("UIStroke"); bst.Thickness = 3; bst.Color = Color3.fromRGB(15, 15, 20)
	bst.ApplyStrokeMode = Enum.ApplyStrokeMode.Border; bst.Parent = bar
	local fill = frame(bar, UDim2.fromScale(1, 1), nil, Color3.fromRGB(60, 200, 90))
	corner(fill, 100)
	local hpText = label(bar, "", UDim2.fromScale(0.9, 0.8), UDim2.fromScale(0.05, 0.1))
	hpText.ZIndex = 2
	return { holder = holder, vp = vp, cam = cam, power = power, order = order, fill = fill, hp = hpText, x = xCenter }
end

local teamCard = fighterCard(0.23, Color3.fromRGB(245, 245, 250), Color3.fromRGB(30, 26, 32), Color3.fromRGB(120, 118, 125))
local enemyCard = fighterCard(0.77, Color3.fromRGB(235, 50, 70), Color3.fromRGB(45, 18, 24), Color3.fromRGB(150, 45, 60))
enemyCard.fill.BackgroundColor3 = Color3.fromRGB(230, 60, 80)

-- Boss bar-ının altında drop plitələri (yalnız boss / mini-boss)
local dropRow = Instance.new("Frame")
dropRow.Name = "Drops"
dropRow.BackgroundTransparency = 1
dropRow.AnchorPoint = Vector2.new(0.5, 0)
dropRow.Position = UDim2.fromScale(0.77, 0.85)
dropRow.Size = UDim2.fromScale(0.42, 0.1)
dropRow.Parent = bGui
local dropStrip = BossDropsUI.new(dropRow)

local function roundBtn(b)
	local c = b:FindFirstChildOfClass("UICorner") or Instance.new("UICorner")
	c.CornerRadius = UDim.new(1, 0)
	c.Parent = b
end
local hideBtn = button(bGui, "Hide", UDim2.fromOffset(84, 84), UDim2.new(0.5, -42, 0.74, -42), Color3.fromRGB(150, 40, 60))
roundBtn(hideBtn)
local exitBtn = button(bGui, "Exit", UDim2.fromScale(0.13, 0.075), UDim2.fromScale(0.355, 0.86), Color3.fromRGB(150, 40, 60))
local bAutoBtn = button(bGui, "Auto: Off", UDim2.fromScale(0.13, 0.075), UDim2.fromScale(0.515, 0.86), Color3.fromRGB(150, 40, 60))

-- Arxa plan nişanı: FLOOR N
local badge = Instance.new("TextButton")
badge.AnchorPoint = Vector2.new(0.5, 1)
badge.Position = UDim2.new(0.5, 0, 1, -96) -- above the ClientUI bottom dock
badge.Size = UDim2.fromOffset(104, 104)
badge.BackgroundColor3 = Color3.fromRGB(40, 55, 75)
badge.BackgroundTransparency = 0.15
badge.AutoButtonColor = true
badge.Text = ""
badge.Visible = false
badge.Parent = gui
roundBtn(badge)
local badgeStroke = Instance.new("UIStroke"); badgeStroke.Thickness = 3; badgeStroke.Color = Color3.fromRGB(110, 200, 255)
badgeStroke.ApplyStrokeMode = Enum.ApplyStrokeMode.Border; badgeStroke.Parent = badge
local badgeTop = label(badge, "FLOOR", UDim2.fromScale(0.64, 0.18), UDim2.fromScale(0.18, 0.2))
local badgeNum = label(badge, "1", UDim2.fromScale(0.7, 0.36), UDim2.fromScale(0.15, 0.42))

local battleToken = 0
local function alive(tok) return tok == battleToken end
-- Gizlədilmiş döyüş bir az sürətli gedir
local function bwait(tok, t)
	task.wait(t * (bGui.Enabled and 1 or 0.6))
	return alive(tok)
end

local function setModel(card, m)
	for _, c in ipairs(card.vp:GetChildren()) do
		if not c:IsA("Camera") then c:Destroy() end
	end
	if m then showModel(card.vp, card.cam, m) end
end

local function setHp(card, hp: number, max: number)
	local k = max > 0 and math.clamp(hp / max, 0, 1) or 0
	card.fill.Visible = k > 0
	TweenService:Create(card.fill, TweenInfo.new(0.15), { Size = UDim2.fromScale(k, 1) }):Play()
	card.hp.Text = "❤️ " .. fmt(math.max(0, hp)) .. "/" .. fmt(max)
end

local function hitFx(card, dmg: number)
	if not bGui.Enabled then return end
	GameAudio.sfx("punch", { vol = 0.6 })
	local p = label(card.holder, "-" .. fmt(dmg), UDim2.fromScale(0.8, 0.12), UDim2.fromScale(0.1, 0.12), Color3.fromRGB(255, 70, 70))
	p.ZIndex = 4
	p.Rotation = math.random(-12, 12)
	local ti = TweenInfo.new(0.6)
	TweenService:Create(p, ti, { Position = UDim2.fromScale(0.1, -0.02), TextTransparency = 1 }):Play()
	TweenService:Create(p:FindFirstChildOfClass("UIStroke"), ti, { Transparency = 1 }):Play()
	task.delay(0.65, function() p:Destroy() end)
	local base = UDim2.fromScale(card.x, 0.13)
	card.holder.Position = base + UDim2.fromOffset(math.random(-8, 8), math.random(-6, 6))
	TweenService:Create(card.holder, TweenInfo.new(0.12), { Position = base }):Play()
end

local function refreshBattleAuto()
	bAutoBtn.Text = state.auto and "Auto: On" or "Auto: Off"
	bAutoBtn.BackgroundColor3 = state.auto and Color3.fromRGB(60, 170, 90) or Color3.fromRGB(150, 40, 60)
end

-- Bir mərtəbənin döyüşü; nəticə serverdən artıq gəlib (res). false = dayandırıldı (Exit)
local function playBattle(res, tok): boolean
	local enemy = TowerConfig.Enemy(res.floor, res.cycle)
	bGui:SetAttribute("Kind", enemy.kind) -- MusicDirector: boss floors have their own song
	floorTitleB.Text = "Floor " .. res.floor .. ((res.cycle or 1) > 1 and ("  •  Cycle " .. res.cycle) or "")
	badgeNum.Text = tostring(res.floor)
	resultLabel.Text = ""

	-- ən güclüdən ən zəifə
	local order = {}
	for _, uid in ipairs(res.team) do
		local item = state.inventory[uid]
		if item then table.insert(order, { item = item, p = TowerConfig.ItemPower(item) }) end
	end
	table.sort(order, function(a, b) return a.p > b.p end)
	-- serverin gücü (aura bonusu daxil) ilə uyğunlaşdır
	local raw = 0
	for _, e in ipairs(order) do raw += e.p end
	if raw > 0 and res.power then
		local k = res.power / raw
		for _, e in ipairs(order) do e.p = math.floor(e.p * k) end
	end

	local eModel = buildModel(enemy.look, 1, "Normal", "E")
	setModel(enemyCard, eModel)
	enemyCard.power.Text = "⚔️ " .. fmt(res.enemyPower)
	enemyCard.order.Text = enemy.kind == "boss" and "👑" or (enemy.kind == "mini" and "💀" or "")
	-- ən nadir 6 əşya (telefonda oxunsun); tam siyahı Budokai pəncərəsinin mükafat siyahısındadır
	dropStrip.set(table.move(res.drops or {}, 1, 6, 1, {}))
	local eMax = res.enemyPower * HITS
	local eHp = eMax
	setHp(enemyCard, eHp, eMax)

	for i, e in ipairs(order) do
		setModel(teamCard, buildModel(e.item.id, e.item.level, e.item.variant, e.item.rank))
		teamCard.power.Text = "⚔️ " .. fmt(e.p)
		teamCard.order.Text = i .. "/" .. #order
		local max = e.p * HITS
		local hp = max
		setHp(teamCard, hp, max)
		if not bwait(tok, 0.35) then return false end
		for h = 1, HITS do
			eHp -= e.p
			-- serverin nəticəsi ilə uyğunluq (güc yuvarlaqlaşdırması)
			if res.win and i == #order and h == HITS then eHp = math.min(eHp, 0) end
			if not res.win then eHp = math.max(eHp, eMax * 0.01) end
			hitFx(enemyCard, e.p)
			setHp(enemyCard, eHp, eMax)
			if eHp <= 0 then break end
			if not bwait(tok, 0.22) then return false end
			hp -= e.p
			hitFx(teamCard, e.p)
			setHp(teamCard, hp, max)
			if not bwait(tok, 0.22) then return false end
		end
		if eHp <= 0 then break end
	end
	if res.win and eHp > 0 then setHp(enemyCard, 0, eMax) end

	resultLabel.Text = res.win and ("VICTORY!" .. ((res.traitShards or 0) > 0 and ("  +" .. res.traitShards .. " 🔮") or "")) or "DEFEAT"
	if bGui.Enabled then
		if res.win then GameAudio.sfx(enemy.kind == "boss" and "victory" or "ding") else GameAudio.sfx("gong", { pitch = 0.7 }) end
	end
	resultLabel.TextColor3 = res.win and Color3.fromRGB(110, 255, 120) or Color3.fromRGB(255, 80, 80)
	return bwait(tok, res.win and 0.5 or 1.6)
end

local function endBattle()
	battleToken += 1
	state.fighting = false
	bGui.Enabled = false
	badge.Visible = false
	setModel(teamCard, nil)
	setModel(enemyCard, nil)
end

-- Start / Auto Climb ---------------------------------------------------------
local function setStatus(text)
	statusLabel.Text = text or ""
	if text and text ~= "" then
		task.delay(3, function()
			if statusLabel.Text == text then statusLabel.Text = "" end
		end)
	end
end

local function fight()
	if state.fighting then return end
	local team = {}
	for i = 1, SIZE do
		if state.team[i] then table.insert(team, state.team[i]) end
	end
	if #team == 0 then
		setStatus("Pick your fighters first (or press Equip Best)")
		return
	end
	state.fighting = true
	battleToken += 1
	local tok = battleToken
	picker.Visible = false
	win.Visible = false
	bGui.Enabled = true
	badge.Visible = false
	badgeTop.Text = "FLOOR"
	badgeStroke.Color = Color3.fromRGB(110, 200, 255)
	refreshBattleAuto()

	local lastCall = 0
	local lastRes
	while alive(tok) do
		local waitFor = TowerConfig.FightCooldown + 0.1 - (os.clock() - lastCall)
		if waitFor > 0 then task.wait(waitFor) end
		lastCall = os.clock()
		local drops = bossDrops(state.floor) -- döyüşdən əvvəlki şanslar (cavabdan sonra best artıq yenilənir)
		local ok, res = pcall(RequestFn.InvokeServer, RequestFn, "TowerFight", team, state.floor)
		if not alive(tok) then return end
		if not ok or type(res) ~= "table" or not res.ok then
			endBattle()
			state.auto = false
			win.Visible = true
			setStatus(ok and type(res) == "table" and res.msg or "Request failed")
			refreshSlots()
			return
		end
		state.highest = res.highest or 0
			if not res.win then state.floor = 1 end -- uduzanda həmişə 1-ci mərtəbə (server Highest-i 0 edir)
			-- bu döyüşdə yıxılanlar: dərhal KO işarəsi (server DataUpdate ilə də təsdiqləyir)
			for _, uid in ipairs(res.knocked or {}) do
				state.downed[uid] = os.time() + TowerConfig.KORecoverSeconds
			end
		lastRes = res
		res.drops = drops
		if not playBattle(res, tok) then return end
		local nextFloor = res.win
			if res.win and res.cycled then
				state.cycle = (res.cycle or state.cycle) + 1
				state.floor = 1
			elseif res.win then
				state.floor += 1
				else
					state.floor = 1 -- uduzanda climb 1-ci mərtəbədən yenidən başlayır
			end
		
		if not (nextFloor and state.auto) then break end
		refresh()
	end
	if not alive(tok) then return end

	local shown = bGui.Enabled
	if lastRes and not lastRes.win then state.auto = false end
	endBattle()
	refresh()
	if shown then
		win.Visible = true
		refreshSlots()
	else
		-- gizli ikən bitdi: nişan qısa müddət nəticəni göstərir
		refresh()
		local lost = lastRes and not lastRes.win
		badgeTop.Text = lost and "DEFEAT" or "DONE"
		badgeStroke.Color = lost and Color3.fromRGB(255, 80, 80) or Color3.fromRGB(110, 255, 120)
		badge.Visible = true
		local tokNow = battleToken
		task.delay(3, function()
			if battleToken == tokNow and not state.fighting then badge.Visible = false end
		end)
	end
end

-- Döyüş arxa planda gedəndə FLOOR nişanı həmişə görünsün (pəncərə bağlı olsa belə)
local function syncBadge()
	badge.Visible = state.fighting and not bGui.Enabled
end

hideBtn.Activated:Connect(function()
	bGui.Enabled = false
	syncBadge()
end)
badge.Activated:Connect(function()
	if state.fighting then
		win.Visible = false
		bGui.Enabled = true
		badge.Visible = false
	else
		badge.Visible = false
		win.Visible = true
		refreshSlots()
	end
end)
exitBtn.Activated:Connect(function()
	state.auto = false
	endBattle()
	win.Visible = true
	refreshSlots()
end)
bAutoBtn.Activated:Connect(function()
	state.auto = not state.auto
	refreshBattleAuto()
	refresh()
end)

prevBtn.Activated:Connect(function()
	if state.fighting then return end
	state.floor = math.max(1, state.floor - 1)
	refresh()
end)
nextBtn.Activated:Connect(function()
	if state.fighting then return end
	state.floor = math.min(math.min(state.highest + 1, MAX), state.floor + 1)
	refresh()
end)
bestBtn.Activated:Connect(function()
	if not state.fighting then equipBest() end
end)
startBtn.Activated:Connect(function() task.spawn(fight) end)
autoBtn.Activated:Connect(function()
	state.auto = not state.auto
	refreshBattleAuto()
	refresh()
end)

local function openTower()
	if state.fighting then
		-- döyüş arxa planda gedir: döyüş ekranını göstər
		bGui.Enabled = true
		syncBadge()
		return
	end
	win.Visible = true
	picker.Visible = false
	if not state.fighting then
		state.floor = math.min(state.highest + 1, MAX)
		local empty = true
		for i = 1, SIZE do if state.team[i] then empty = false end end
		if empty then equipBest() else refreshSlots() end
	end
end
closeBtn.Activated:Connect(function()
	win.Visible = false
	if state.fighting then syncBadge() end
end)

-- Senzu Bean ------------------------------------------------------------------
local function refreshSenzu()
	local now, n = os.time(), 0
	for uid, t in pairs(state.downed) do
		if t > now and state.inventory[uid] then n += 1 end
	end
	if state.senzu > 0 then
		senzuBtn.Text = "🫘 Senzu x" .. state.senzu .. (n > 0 and ("  (" .. n .. " KO)") or "")
	else
		senzuBtn.Text = "🫘 Buy Senzu " .. fmtKi(TowerConfig.SenzuCost(state.income))
	end
	senzuBtn.BackgroundColor3 = n > 0 and Color3.fromRGB(60, 170, 80) or Color3.fromRGB(70, 90, 75)
end

senzuBtn.Activated:Connect(function()
	local ok, res = pcall(RequestFn.InvokeServer, RequestFn, "SenzuUse")
	if ok and type(res) == "table" then
		if res.ok then state.downed = {} end
		setStatus(res.msg)
		refreshSenzu()
		if win.Visible and not state.fighting then refreshSlots() end
	end
end)

-- Data ----------------------------------------------------------------------
DataEvent.OnClientEvent:Connect(function(d)
	if type(d) ~= "table" then return end
	state.inventory = d.Inventory or {}
	state.downed = d.TowerDowned or {}
	state.senzu = tonumber(d.Senzu) or 0
	state.income = tonumber(d.Income) or 0
	refreshSenzu()
	state.auraPower = AuraConfig.Stat(type(d.Auras) == "table" and d.Auras.Equipped or nil, "power")
	if type(d.Tower) == "table" then
		state.highest = tonumber(d.Tower.Highest) or 0
		state.best = tonumber(d.Tower.Best) or state.highest
		state.cycle = tonumber(d.Tower.Cycle) or 1
	end
	if not state.fighting then
		state.floor = math.clamp(state.floor, 1, math.min(state.highest + 1, MAX))
	end
	if win.Visible and not state.fighting then
		if cleanTeam() then refreshSlots() else refresh() end
	else
		cleanTeam()
	end
end)

-- Xəritədəki qüllənin qapısı (_build/InfinityTower.build.lua)
game:GetService("ProximityPromptService").PromptTriggered:Connect(function(prompt)
	if prompt.Name == "OpenTower" and not win.Visible then
		openTower()
	end
end)

-- HUD düyməsi (ClientUI yaradır)
task.spawn(function()
	local hud = player.PlayerGui:WaitForChild("KiFighterFarmUI", 30)
	local sideButtons = hud and hud:WaitForChild("SideButtons", 30)
	local towerBtn = sideButtons and sideButtons:WaitForChild("TowerButton", 30)
	if towerBtn then
		-- Tower düyməsi qüllənin qapısının qarşısına teleport edir (pəncərə qapıdakı "Enter" ilə açılır)
		local teleport = Remotes:WaitForChild("Teleport", 30)
		towerBtn.Activated:Connect(function()
			if win.Visible then
				win.Visible = false
				if state.fighting then syncBadge() end
			elseif teleport then
				teleport:FireServer("Tower")
			else
				openTower()
			end
		end)
	else
		warn("[TowerUI] TowerButton tapılmadı")
	end
	-- menyuda başqa düymə basılanda Tower pəncərəsi bağlanır
	if sideButtons then
		sideButtons:GetAttributeChangedSignal("ActiveSeq"):Connect(function()
			if sideButtons:GetAttribute("ActiveButton") ~= "TowerButton" and win.Visible then
				win.Visible = false
				if state.fighting then syncBadge() end
			end
		end)
	end
end)
