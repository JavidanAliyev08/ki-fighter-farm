-- LocalScript: StarterPlayerScripts/EvolutionUI
-- King Kai Evolution pəncərəsi (açılış: workspace.KingKai "OpenEvolution" promptu):
--   Sol: evolve edə bilən fighterlər (hazır olanlar yuxarıda). Orta: FROM -> TO 3D önizləmə, yol seçimi (bir neçə forma varsa),
--   bütün forma yolu (zəncir), hazırlıq faizi, çatmayan tələbin yanında haradan alındığı.
--   lore, tələblər (boss item-ləri, Ki, Dragon Ball, Trait Shard, Lv, Zenkai, füzyon partnyoru), EVOLVE. Sağ: Evolution item-ləri.
-- Server: GameServer Actions.Evolve, effekt: Remotes.EvolutionDone.
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local TweenService = game:GetService("TweenService")
local CollectionService = game:GetService("CollectionService")

local player = Players.LocalPlayer
local Shared = ReplicatedStorage:WaitForChild("Shared")
local Config = require(Shared:WaitForChild("GameConfig"))
local EvolutionConfig = require(Shared:WaitForChild("EvolutionConfig"))
local FighterBuilder = require(Shared:WaitForChild("FighterBuilder"))
local RankConfig = require(Shared:WaitForChild("RankConfig"))
local ZenkaiConfig = require(Shared:WaitForChild("ZenkaiConfig"))
local WeaponConfig = require(Shared:WaitForChild("WeaponConfig"))
local TraitConfig = require(Shared:WaitForChild("TraitConfig"))
local ConfirmDialog = require(Shared:WaitForChild("ConfirmDialog"))
local okB, ButtonStyle = pcall(require, Shared:WaitForChild("ButtonStyle", 5))
local okP, PanelStyle = pcall(require, Shared:WaitForChild("PanelStyle", 5))
local Remotes = ReplicatedStorage:WaitForChild("Remotes")
local RequestFn = Remotes:WaitForChild("Request")
local DataEvent = Remotes:WaitForChild("DataUpdate")

local fmt = Config.FormatNumber
local fmtKi = Config.FormatKi or fmt -- Ki (pul) üçün; fmt = Power, say, XP
local CUR = Config.CurrencyName
local FONT = Enum.Font.FredokaOne
local PANEL = Color3.fromRGB(34, 40, 66)
local DARK = Color3.fromRGB(22, 26, 44)
local ACCENT = Color3.fromRGB(80, 150, 255)
local GOLD = Color3.fromRGB(255, 210, 80)
local GOOD = Color3.fromRGB(110, 255, 130)
local BAD = Color3.fromRGB(255, 110, 110)
local GREY = Color3.fromRGB(90, 92, 110)
local LEFT = Enum.TextXAlignment.Left
local RIGHT = Enum.TextXAlignment.Right

local state = { inventory = {}, placed = {}, coins = 0, balls = 0, shards = 0, evoItems = {} }
local selectedUid, selectedEvo = nil, nil
local busy = false

-- UI helpers ----------------------------------------------------------------
local function corner(p, r)
	local c = Instance.new("UICorner"); c.CornerRadius = UDim.new(0, r or 12); c.Parent = p
end
local function stroke(p, color, t)
	local s = Instance.new("UIStroke"); s.Color = color; s.Thickness = t or 2
	s.ApplyStrokeMode = Enum.ApplyStrokeMode.Border; s.Parent = p
	return s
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
	if okB and ButtonStyle then pcall(ButtonStyle.apply, b, color) else corner(b, 10) end
	local pad = Instance.new("UIPadding")
	pad.PaddingTop = UDim.new(0, 4); pad.PaddingBottom = UDim.new(0, 4)
	pad.PaddingLeft = UDim.new(0, 6); pad.PaddingRight = UDim.new(0, 6)
	pad.Parent = b
	return b
end
local function panel(parent, pos, size, color, line)
	local f = Instance.new("Frame")
	f.Position = pos; f.Size = size
	f.BackgroundColor3 = color or DARK
	f.Parent = parent
	corner(f, 12)
	stroke(f, line or GOLD, 2)
	return f
end
local function rarityColor(r: string?): Color3
	local rr = Config.RarityById[r or ""]
	return rr and rr.color or Color3.new(1, 1, 1)
end

-- Window --------------------------------------------------------------------
local gui = Instance.new("ScreenGui")
gui.Name = "EvolutionUI"
gui.ResetOnSpawn = false
gui.ZIndexBehavior = Enum.ZIndexBehavior.Sibling
gui.DisplayOrder = 5
gui.Parent = player:WaitForChild("PlayerGui")

local win = Instance.new("Frame")
win.AnchorPoint = Vector2.new(0.5, 0.5)
win.Position = UDim2.fromScale(0.5, 0.53)
win.Size = UDim2.fromOffset(880, 570)
win.BackgroundColor3 = PANEL
win.Visible = false
win.Parent = gui
local header
if okP and PanelStyle then
	header = PanelStyle.window(win, ACCENT, "King Kai • Evolution", "⚡")
	PanelStyle.shadow(win, 10, 0.5)
else
	corner(win, 14)
	stroke(win, GOLD, 3)
	header = Instance.new("Frame")
	header.Size = UDim2.new(1, 0, 0, 50)
	header.BackgroundColor3 = ACCENT
	header.Parent = win
	corner(header, 14)
	label(header, "⚡ King Kai • Evolution", UDim2.new(1, -120, 1, -10), UDim2.fromOffset(16, 5))
end
local closeBtn = button(header, "X", UDim2.new(0, 42, 0, 40), UDim2.new(1, -48, 0, 4), Color3.fromRGB(230, 70, 70))
local winScale = Instance.new("UIScale"); winScale.Parent = win
local function fit()
	local cam = workspace.CurrentCamera
	if cam then
		local vp = cam.ViewportSize
		winScale.Scale = math.clamp(math.min(vp.X / 940, vp.Y / 640), 0.4, 1)
	end
end
fit()
workspace.CurrentCamera:GetPropertyChangedSignal("ViewportSize"):Connect(fit)

-- sol: fighter siyahısı
label(win, "Your Fighters", UDim2.fromOffset(210, 26), UDim2.fromOffset(14, 66), GOLD)
local list = Instance.new("ScrollingFrame")
list.Position = UDim2.fromOffset(14, 96)
list.Size = UDim2.fromOffset(210, 460)
list.BackgroundColor3 = DARK
list.BorderSizePixel = 0
list.ScrollBarThickness = 6
list.AutomaticCanvasSize = Enum.AutomaticSize.Y
list.CanvasSize = UDim2.new()
list.Parent = win
corner(list, 12)
do
	local ll = Instance.new("UIListLayout"); ll.Padding = UDim.new(0, 6); ll.SortOrder = Enum.SortOrder.LayoutOrder; ll.Parent = list
	local lp = Instance.new("UIPadding")
	lp.PaddingTop = UDim.new(0, 6); lp.PaddingBottom = UDim.new(0, 6); lp.PaddingLeft = UDim.new(0, 6); lp.PaddingRight = UDim.new(0, 12)
	lp.Parent = list
end

-- orta: yol seçimi + FROM -> TO kartı
local paths = Instance.new("Frame")
paths.BackgroundTransparency = 1
paths.Position = UDim2.fromOffset(236, 62)
paths.Size = UDim2.fromOffset(410, 33)
paths.Parent = win
do
	local l = Instance.new("UIListLayout"); l.FillDirection = Enum.FillDirection.Horizontal; l.Padding = UDim.new(0, 6); l.Parent = paths
end

local card = panel(win, UDim2.fromOffset(236, 98), UDim2.fromOffset(410, 236), Color3.fromRGB(26, 34, 64))
local cardScale = Instance.new("UIScale"); cardScale.Parent = card

local function newViewport(x)
	local vp = Instance.new("ViewportFrame")
	vp.Size = UDim2.fromOffset(150, 150)
	vp.Position = UDim2.fromOffset(x, 8)
	vp.BackgroundColor3 = Color3.fromRGB(16, 20, 40)
	vp.Ambient = Color3.fromRGB(170, 170, 190)
	vp.LightColor = Color3.fromRGB(255, 255, 255)
	vp.LightDirection = Vector3.new(-1, -1, -1)
	vp.Parent = card
	corner(vp, 10)
	local cam = Instance.new("Camera")
	cam.FieldOfView = 40
	cam.Parent = vp
	vp.CurrentCamera = cam
	return vp, cam
end
local fromVP, fromCam = newViewport(12)
local toVP, toCam = newViewport(248)
local toStroke = stroke(toVP, GOLD, 3)
local arrow = label(card, "➜", UDim2.fromOffset(70, 60), UDim2.fromOffset(170, 50), GOLD)
local arrowSub = label(card, "", UDim2.fromOffset(86, 20), UDim2.fromOffset(162, 108), Color3.fromRGB(190, 210, 255))
local fromName = label(card, "", UDim2.fromOffset(170, 22), UDim2.fromOffset(2, 160))
local fromInfo = label(card, "", UDim2.fromOffset(170, 18), UDim2.fromOffset(2, 182), Color3.fromRGB(200, 205, 230))
local toName = label(card, "", UDim2.fromOffset(170, 22), UDim2.fromOffset(238, 160))
local toInfo = label(card, "", UDim2.fromOffset(170, 18), UDim2.fromOffset(238, 182), GOOD)
local lore = label(card, "", UDim2.new(1, -20, 0, 34), UDim2.fromOffset(10, 200), Color3.fromRGB(225, 225, 240))
lore.TextWrapped = true
lore.Font = Enum.Font.GothamMedium
local emptyHint = label(card, "Hey there! Pick a fighter on the left.\nI'll help them reach their next form!", UDim2.new(1, -30, 0, 80), UDim2.fromOffset(15, 70), Color3.fromRGB(200, 220, 255))
emptyHint.TextWrapped = true

-- tələblər
local reqPanel = panel(win, UDim2.fromOffset(236, 342), UDim2.fromOffset(410, 154), Color3.fromRGB(24, 28, 48), Color3.fromRGB(90, 130, 220))
local reqGrid = Instance.new("Frame")
reqGrid.BackgroundTransparency = 1
reqGrid.Position = UDim2.fromOffset(10, 8)
reqGrid.Size = UDim2.new(1, -20, 1, -16)
reqGrid.Parent = reqPanel
do
	local g = Instance.new("UIGridLayout")
	g.CellSize = UDim2.new(0.5, -4, 0, 32)
	g.CellPadding = UDim2.fromOffset(8, 3)
	g.SortOrder = Enum.SortOrder.LayoutOrder
	g.Parent = reqGrid
end

local evolveBtn = button(win, "EVOLVE", UDim2.fromOffset(410, 54), UDim2.fromOffset(236, 504), GREY)
local statusLabel = label(win, "", UDim2.fromOffset(410, 20), UDim2.fromOffset(236, 474), BAD)
statusLabel.Visible = false

-- sağ: item-lər
local itemsPanel = panel(win, UDim2.fromOffset(658, 64), UDim2.fromOffset(208, 494), Color3.fromRGB(26, 28, 46))
label(itemsPanel, "Evolution Items", UDim2.new(1, -16, 0, 26), UDim2.fromOffset(8, 6), GOLD)
local itemList = Instance.new("ScrollingFrame")
itemList.BackgroundTransparency = 1
itemList.BorderSizePixel = 0
itemList.Position = UDim2.fromOffset(6, 36)
itemList.Size = UDim2.new(1, -12, 1, -42)
itemList.ScrollBarThickness = 5
itemList.AutomaticCanvasSize = Enum.AutomaticSize.Y
itemList.CanvasSize = UDim2.new()
itemList.Parent = itemsPanel
do
	local ll = Instance.new("UIListLayout"); ll.Padding = UDim.new(0, 5); ll.SortOrder = Enum.SortOrder.LayoutOrder; ll.Parent = itemList
end

local function setStatus(text, good)
	statusLabel.Text = text or ""
	statusLabel.TextColor3 = good and GOOD or BAD
	statusLabel.Visible = text ~= nil and text ~= ""
	if text and text ~= "" then
		task.delay(3.5, function()
			if statusLabel.Text == text then statusLabel.Visible = false end
		end)
	end
end

-- Hesablar ------------------------------------------------------------------
local TowerConfig = require(Shared:WaitForChild("TowerConfig"))
-- evo verilibsə: bu evolution-dan SONRAKI nüsxə (id = to, kiId/kiMult/evoP server düsturu ilə)
local function evolved(item, evo)
	if not evo then return item end
	local c = table.clone(item)
	c.kiId = item.kiId or evo.from
	c.kiMult = (tonumber(item.kiMult) or 1) * EvolutionConfig.KiGrowth
	c.evoP = (tonumber(item.evoP) or 1) * EvolutionConfig.PowerBonus
	c.id = evo.to
	return c
end
local function incomeOf(item, evo): number
	local it = evolved(item, evo)
	return Config.ItemBaseIncome(it) * RankConfig.Mult(it.rank)
		* ZenkaiConfig.FighterIncomeMult(it.zk) * WeaponConfig.KiMult(it.weapon) * TraitConfig.KiMult(it.trait)
end
local function powerOf(item, evo): number
	return TowerConfig.ItemPower(evolved(item, evo))
end

local function fighterName(id, variant): string
	local ok, name = pcall(Config.DisplayName, id, variant)
	local f = Config.FighterById[id]
	return (ok and name) or (f and f.name) or tostring(id)
end

local function partnerAvailable(partnerId: string, exceptUid: string): boolean
	for u, it in pairs(state.inventory) do
		if u ~= exceptUid and it.id == partnerId then return true end
	end
	return false
end

-- yalnız əldə olan fighterlərin yolları: füzyon yolu partnyor nüsxəsi varsa görünür
local function evosOf(uid, item)
	local out = {}
	for _, e in ipairs(EvolutionConfig.ByFrom[item.id] or {}) do
		if not e.partner or partnerAvailable(e.partner, uid) then table.insert(out, e) end
	end
	return #out > 0 and out or nil
end

-- { {text, ok}, ... } + hamısı ödənirmi
local function requirements(uid, item, evo)
	local toDef = Config.FighterById[evo.to]
	local cost = EvolutionConfig.CostOf(evo, toDef and toDef.rarity)
	local rows, all, sum = {}, true, 0
	-- have / need = irəliləyiş, where = haradan alınır (çatmayanda yazılır)
	local function add(text, have, need, where)
		local ok = have >= need
		table.insert(rows, { text = text, ok = ok, where = where })
		sum += need > 0 and math.clamp(have / need, 0, 1) or 1
		if not ok then all = false end
	end
	local ids = {}
	for id in pairs(cost.items) do table.insert(ids, id) end
	table.sort(ids, function(a, b) return EvolutionConfig.ItemById[a].order < EvolutionConfig.ItemById[b].order end)
	for _, id in ipairs(ids) do
		local it = EvolutionConfig.ItemById[id]
		local have = state.evoItems[id] or 0
		add(("%s %d/%d %s"):format(it.icon, have, cost.items[id], it.name), have, cost.items[id], it.source)
	end
	if cost.partner then
		local p = Config.FighterById[cost.partner]
		add("🤝 Partner: " .. (p and p.name or cost.partner), partnerAvailable(cost.partner, uid) and 1 or 0, 1, "Hatch from capsules")
	end
	add("💰 " .. fmtKi(cost.ki) .. " " .. CUR, state.coins, cost.ki, "Pads • Tower wins")
	add("🐉 " .. cost.balls .. " Dragon Balls (" .. state.balls .. ")", state.balls, cost.balls, "Find on the map • Dragon Radar")
	add("🔮 " .. cost.shards .. " Trait Shards (" .. fmt(state.shards) .. ")", state.shards, cost.shards, "Tower bosses • Events")
	add("⭐ Level " .. cost.level .. " (Lv " .. (item.level or 1) .. ")", item.level or 1, cost.level, "Upgrade this fighter")
	if cost.zk > 0 then
		add("⚡ Zenkai " .. cost.zk .. " (" .. (item.zk or 0) .. ")", item.zk or 0, cost.zk, "Tower • Training Yard")
	end
	if cost.years > 0 then
		add(("⏳ %d/%d Time Chamber years"):format(item.htcY or 0, cost.years), item.htcY or 0, cost.years, "Train inside the Time Chamber")
	end
	-- 100% yalnız hamısı ödənəndə
	return rows, all, cost, all and 1 or math.min(sum / #rows, 0.99)
end

-- ən yaxın yolun hazırlığı (0..1, 1 = hazırdır)
local function readiness(uid, item): number
	local best = 0
	for _, evo in ipairs(evosOf(uid, item) or {}) do
		local _, _, _, pct = requirements(uid, item, evo)
		best = math.max(best, pct)
	end
	return best
end

-- 3D önizləmə ---------------------------------------------------------------
local models = {} -- [vp] = { model, sig }
local function showModel(vp, cam, id, variant, sig)
	local cur = models[vp]
	if cur and cur.sig == sig then return end
	if cur and cur.model then cur.model:Destroy() end
	models[vp] = { sig = sig }
	if not id then return end
	local ok, m = pcall(FighterBuilder.Build, id, 1, CFrame.new(), variant or "Normal")
	if not ok or not m then return end
	CollectionService:RemoveTag(m, "KFF_Fighter")
	pcall(FighterBuilder.Pose, m)
	local info = m:FindFirstChild("Info")
	if info then info:Destroy() end
	for _, d in ipairs(m:GetDescendants()) do
		if d:IsA("Script") or d:IsA("LocalScript") or d:IsA("BillboardGui") then d:Destroy() end
	end
	m.Parent = vp
	local cf, sz = m:GetBoundingBox()
	local h = math.max(sz.Y, 4)
	cam.CFrame = CFrame.lookAt(cf.Position + Vector3.new(0, h * 0.1, -h * 1.55), cf.Position)
	models[vp] = { sig = sig, model = m, base = m:GetPivot(), center = cf.Position }
end
RunService.RenderStepped:Connect(function()
	if not win.Visible then return end
	local a = os.clock() * 0.6
	for _, e in pairs(models) do
		if e.model and e.model.Parent then
			local c = e.center
			e.model:PivotTo(CFrame.new(c) * CFrame.Angles(0, math.sin(a) * 0.6, 0) * CFrame.new(-c) * e.base)
		end
	end
end)

-- Render --------------------------------------------------------------------
local reqSig = ""
local function renderItems()
	for _, c in ipairs(itemList:GetChildren()) do
		if c:IsA("Frame") then c:Destroy() end
	end
	for i, it in ipairs(EvolutionConfig.Items) do
		local n = state.evoItems[it.id] or 0
		local row = Instance.new("Frame")
		row.LayoutOrder = (n > 0 and 0 or 100) + i
		row.Size = UDim2.new(1, -6, 0, 46)
		row.BackgroundColor3 = n > 0 and Color3.fromRGB(44, 46, 74) or Color3.fromRGB(32, 33, 50)
		row.Parent = itemList
		corner(row, 8)
		stroke(row, n > 0 and it.color or Color3.fromRGB(60, 62, 80), 1.5)
		local ic = label(row, it.icon, UDim2.fromOffset(30, 30), UDim2.fromOffset(4, 8))
		ic.TextTransparency = n > 0 and 0 or 0.5
		local nm = label(row, it.name, UDim2.new(1, -78, 0, 18), UDim2.fromOffset(38, 4), n > 0 and it.color or Color3.fromRGB(150, 150, 170))
		nm.TextXAlignment = LEFT
		local src = label(row, it.source, UDim2.new(1, -44, 0, 14), UDim2.fromOffset(38, 26), Color3.fromRGB(170, 175, 200))
		src.TextXAlignment = LEFT
		src.Font = Enum.Font.GothamMedium
		local cnt = label(row, "x" .. n, UDim2.fromOffset(36, 20), UDim2.new(1, -40, 0, 3), n > 0 and GOOD or Color3.fromRGB(130, 130, 150))
		cnt.TextXAlignment = RIGHT
	end
end

local function shortName(name: string): string
	local s = name:gsub("%s*%b()", ""):gsub("Mastered Ultra Instinct", "MUI"):gsub("Super Saiyan Blue", "SSB")
		:gsub("Super Saiyan God", "SSG"):gsub("Super Saiyan", "SSJ")
	return s
end

local function renderCard(pop: boolean?)
	local item = selectedUid and state.inventory[selectedUid]
	local evos = item and evosOf(selectedUid, item)
	for _, c in ipairs(paths:GetChildren()) do
		if c:IsA("GuiObject") then c:Destroy() end
	end
	for _, c in ipairs(reqGrid:GetChildren()) do
		if c:IsA("GuiObject") then c:Destroy() end
	end
	if not item or not evos then
		emptyHint.Visible = true
		fromName.Text, fromInfo.Text, toName.Text, toInfo.Text, lore.Text, arrowSub.Text = "", "", "", "", "", ""
		arrow.Visible = false
		showModel(fromVP, fromCam, nil, nil, "none")
		showModel(toVP, toCam, nil, nil, "none")
		evolveBtn.Text = "EVOLVE"
		evolveBtn.BackgroundColor3 = GREY
		return
	end
	emptyHint.Visible = false
	arrow.Visible = true
	local valid = false
	for _, e in ipairs(evos) do
		if e == selectedEvo then valid = true end
	end
	if not valid then selectedEvo = evos[1] end
	local evo = selectedEvo
	-- yol düymələri (yalnız bir neçə forma varsa)
	if #evos > 1 then
		for _, e in ipairs(evos) do
			local d = Config.FighterById[e.to]
			local sel = e == evo
			local short = shortName(d and d.name or e.to)
			local b = button(paths, short, UDim2.new(1 / #evos, -6, 1, 0), nil, sel and ACCENT or Color3.fromRGB(60, 64, 96))
			if sel then stroke(b, GOLD, 2) end
			b.MouseButton1Click:Connect(function()
				selectedEvo = e
				renderCard(true)
			end)
		end
	else
		-- bütün yol: keçilmiş formalar solğun, indiki göy, növbəti qızılı çərçivə
		local chain = EvolutionConfig.ChainOf(item.id)
		local at = table.find(chain, item.id) or 1
		for i, id in ipairs(chain) do
			local def = Config.FighterById[id]
			local chip = Instance.new("Frame")
			chip.LayoutOrder = i
			chip.Size = UDim2.new(1 / #chain, -6 + 6 / #chain, 1, 0)
			chip.BackgroundColor3 = i == at and ACCENT or i == at + 1 and Color3.fromRGB(74, 62, 34) or DARK
			chip.Parent = paths
			corner(chip, 8)
			stroke(chip, i == at + 1 and GOLD or rarityColor(def and def.rarity), i == at + 1 and 2 or 1)
			local n = label(chip, (i < at and "✔ " or "") .. shortName(def and def.name or id), UDim2.new(1, -8, 1, -8), UDim2.fromOffset(4, 4),
				i == at and Color3.new(1, 1, 1) or rarityColor(def and def.rarity))
			n.TextWrapped = true
			if i < at then n.TextTransparency = 0.35 end
		end
	end
	local fromDef, toDef = Config.FighterById[evo.from], Config.FighterById[evo.to]
	showModel(fromVP, fromCam, evo.from, item.variant, evo.from .. (item.variant or ""))
	showModel(toVP, toCam, evo.to, item.variant, evo.to .. (item.variant or ""))
	fromName.Text = fighterName(evo.from, item.variant)
	fromName.TextColor3 = rarityColor(fromDef.rarity)
	fromInfo.Text = "⚔️ " .. fmt(powerOf(item)) .. "  •  " .. fmtKi(incomeOf(item)) .. "/s"
	toName.Text = fighterName(evo.to, item.variant)
	toName.TextColor3 = rarityColor(toDef.rarity)
	toInfo.Text = "⚔️ " .. fmt(powerOf(item, evo)) .. "  •  " .. fmtKi(incomeOf(item, evo)) .. "/s"
	toStroke.Color = rarityColor(toDef.rarity)
	local p0 = powerOf(item)
	arrowSub.Text = ("x%.1f Power"):format(p0 > 0 and powerOf(item, evo) / p0 or 1)
	lore.Text = "\"" .. evo.lore .. "\""

	local rows, all, _, pct = requirements(selectedUid, item, evo)
	for i, r in ipairs(rows) do
		local cell = Instance.new("Frame")
		cell.BackgroundTransparency = 1
		cell.LayoutOrder = i
		cell.Parent = reqGrid
		local l = label(cell, (r.ok and "✔ " or "✖ ") .. r.text, UDim2.new(1, 0, 0, r.ok and 32 or 18), nil, r.ok and GOOD or BAD)
		if not r.ok then
			local w = label(cell, "→ " .. r.where, UDim2.new(1, -18, 0, 13), UDim2.fromOffset(18, 18), Color3.fromRGB(175, 185, 215))
			w.TextXAlignment = LEFT
			w.TextScaled = false
			w.TextSize = 12
			w.Font = Enum.Font.GothamMedium
			w.TextTruncate = Enum.TextTruncate.AtEnd
		end
		l.TextXAlignment = LEFT
		l.TextScaled = false
		l.TextSize = 17
		l.TextTruncate = Enum.TextTruncate.AtEnd
	end
	evolveBtn.Text = all and "⚡ EVOLVE" or ("EVOLVE  •  %d%% ready"):format(math.floor(pct * 100))
	evolveBtn.BackgroundColor3 = all and Color3.fromRGB(255, 170, 40) or GREY
	if pop then
		cardScale.Scale = 0.9
		TweenService:Create(cardScale, TweenInfo.new(0.25, Enum.EasingStyle.Back, Enum.EasingDirection.Out), { Scale = 1 }):Play()
	end
end

local listSig = ""
local buildList
buildList = function(force: boolean?)
	local placed = {}
	for _, uid in pairs(state.placed) do placed[uid] = true end
	local entries = {}
	for uid, item in pairs(state.inventory) do
		if evosOf(uid, item) then
			local pct = readiness(uid, item)
			table.insert(entries, { uid = uid, item = item, ready = pct >= 1, pct = math.floor(pct * 20) * 5, placed = placed[uid] == true,
				order = Config.RarityById[Config.FighterById[item.id].rarity].order, income = incomeOf(item) })
		end
	end
	table.sort(entries, function(a, b)
		if a.ready ~= b.ready then return a.ready end
		if a.placed ~= b.placed then return a.placed end
		if a.income ~= b.income then return a.income > b.income end
		return (tonumber(a.uid) or 0) < (tonumber(b.uid) or 0)
	end)
	if selectedUid and not (state.inventory[selectedUid] and evosOf(selectedUid, state.inventory[selectedUid])) then selectedUid = nil end
	if not selectedUid and entries[1] then selectedUid = entries[1].uid end
	local sig = tostring(selectedUid)
	for _, e in ipairs(entries) do sig ..= "|" .. e.uid .. e.item.id .. e.pct .. (e.item.level or 1) .. "s" .. EvolutionConfig.Stars(e.item) .. tostring(e.placed) end
	if sig == listSig and not force then return end
	listSig = sig
	for _, c in ipairs(list:GetChildren()) do
		if c:IsA("GuiButton") or c:IsA("TextLabel") then c:Destroy() end
	end
	if #entries == 0 then
		local hint = label(list, "None of your fighters can evolve yet.", UDim2.new(1, 0, 0, 90), nil, Color3.fromRGB(200, 210, 240))
		hint.TextWrapped = true
	end
	for i, e in ipairs(entries) do
		local def = Config.FighterById[e.item.id]
		local selected = e.uid == selectedUid
		local b = Instance.new("TextButton")
		b.LayoutOrder = i
		b.Size = UDim2.new(1, 0, 0, 50)
		b.Text = ""
		b.AutoButtonColor = true
		b.BackgroundColor3 = selected and Color3.fromRGB(50, 80, 150) or Color3.fromRGB(40, 44, 70)
		b.Parent = list
		corner(b, 8)
		stroke(b, selected and GOLD or rarityColor(def.rarity), selected and 2 or 1)
		local n = label(b, (EvolutionConfig.Stars(e.item) > 0 and string.rep("★", EvolutionConfig.Stars(e.item)) .. " " or "") .. fighterName(e.item.id, e.item.variant), UDim2.new(1, -12, 0, 20), UDim2.fromOffset(6, 4), rarityColor(def.rarity))
		n.TextXAlignment = LEFT
		local sub = label(b, "Lv " .. (e.item.level or 1) .. "  •  " .. def.rarity .. (e.placed and "  •  on pad" or ""), UDim2.new(1, -70, 0, 15), UDim2.fromOffset(6, 28), Color3.fromRGB(190, 195, 220))
		sub.TextXAlignment = LEFT
		local r = label(b, e.ready and "READY" or e.pct .. "%", UDim2.fromOffset(56, 16), UDim2.new(1, -60, 0, 28), e.ready and GOOD or Color3.fromRGB(150, 160, 190))
		r.TextXAlignment = RIGHT
		b.MouseButton1Click:Connect(function()
			selectedUid = e.uid
			selectedEvo = nil
			buildList(true)
			renderCard(true)
		end)
	end
end

local function renderAll(force: boolean?)
	buildList(force)
	local item = selectedUid and state.inventory[selectedUid]
	local sig = Config.KiMult() .. "x" .. tostring(selectedUid) .. tostring(selectedEvo and selectedEvo.id) .. (item and (item.id .. (item.level or 1) .. (item.zk or 0) .. "y" .. (item.htcY or 0)) or "")
		.. math.floor(math.log10(state.coins + 1) * 40) .. "|" .. state.balls .. "|" .. state.shards
	for id, n in pairs(state.evoItems) do sig ..= id .. n end
	if sig ~= reqSig or force then
		reqSig = sig
		renderCard(false)
		renderItems()
	end
end

-- Evolve --------------------------------------------------------------------
local function doEvolve()
	if busy then return end
	local item = selectedUid and state.inventory[selectedUid]
	local evo = selectedEvo
	if not item or not evo then return end
	local _, all, cost = requirements(selectedUid, item, evo)
	if not all then
		setStatus("King Kai: \"You're not ready yet! Check the requirements.\"")
		return
	end
	local fromN, toN = fighterName(evo.from, item.variant), fighterName(evo.to, item.variant)
	local msg = ("Evolve %s into %s?\nCosts %s %s, %d Dragon Balls, %d Trait Shards and the boss items."):format(fromN, toN, fmtKi(cost.ki), CUR, cost.balls, cost.shards)
	if cost.partner then
		local p = Config.FighterById[cost.partner]
		msg ..= "\nOne " .. (p and p.name or cost.partner) .. " will fuse in (consumed)."
	end
	local uid = selectedUid
	ConfirmDialog.ask(msg, function()
		busy = true
		local ok, res = pcall(RequestFn.InvokeServer, RequestFn, "Evolve", uid, evo.id)
		busy = false
		if not ok or type(res) ~= "table" then setStatus("Request failed") return end
		if not res.ok then setStatus(res.msg or "Failed") return end
		local it = state.inventory[uid]
		if it then it.id = res.to end
		selectedEvo = nil
		renderAll(true)
	end)
end
evolveBtn.MouseButton1Click:Connect(doEvolve)

-- Evolution effekti: EvolutionCutscene.client.lua (Remotes.EvolutionDone)

-- Açılış ---------------------------------------------------------------------
closeBtn.Activated:Connect(function()
	win.Visible = false
end)

game:GetService("ProximityPromptService").PromptTriggered:Connect(function(prompt)
	if prompt.Name == "OpenKaioken" then win.Visible=false return end
 if prompt.Name == "OpenEvolution" and not win.Visible then
		win.Visible = true
		renderAll(true)
	end
end)

DataEvent.OnClientEvent:Connect(function(d)
	if type(d) ~= "table" then return end
	if type(d.Inventory) == "table" then state.inventory = d.Inventory end
	if type(d.Placed) == "table" then state.placed = d.Placed end
	state.coins = tonumber(d.Coins) or state.coins
	state.balls = tonumber(d.DragonBalls) or state.balls
	if type(d.Traits) == "table" then state.shards = tonumber(d.Traits.Shards) or state.shards end
	if type(d.EvoItems) == "table" then state.evoItems = d.EvoItems end
	if win.Visible then renderAll(false) end
end)
