-- LocalScript: StarterPlayerScripts/TraitUI
-- Trait Shop pəncərəsi (Rankings ilə eyni düzülüş):
--   Sol: fighter siyahısı (trait loqosu + ad + Ki/s), altında Trait Shard sayı.
--   Orta: seçilmiş fighterin trait kartı (böyük loqo, ad, tier, bonuslar) + Auto Roll / Roll.
--   Aşağı: fighterə özəl pity zolaqları (Legendary+, Mythic). Sağ: Auto Stop + Grades (tier şansları).
-- Açılış: xəritədəki TraitShop stendinin "OpenTraitShop" promptu.
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local TweenService = game:GetService("TweenService")

local player = Players.LocalPlayer
local Shared = ReplicatedStorage:WaitForChild("Shared")
local Config = require(Shared:WaitForChild("GameConfig"))
local TraitConfig = require(Shared:WaitForChild("TraitConfig"))
local RankConfig = require(Shared:WaitForChild("RankConfig"))
local WeaponConfig = require(Shared:WaitForChild("WeaponConfig"))
local ConfirmDialog = require(Shared:WaitForChild("ConfirmDialog"))
local ButtonStyle = require(Shared:WaitForChild("ButtonStyle"))
local PanelStyle = require(Shared:WaitForChild("PanelStyle"))
local Remotes = ReplicatedStorage:WaitForChild("Remotes")
local RequestFn = Remotes:WaitForChild("Request")
local DataEvent = Remotes:WaitForChild("DataUpdate")

local fmt = Config.FormatNumber
local fmtKi = Config.FormatKi or fmt -- Ki (pul) üçün; fmt = Power, say, XP
local CUR = Config.CurrencyName
local FONT = Enum.Font.FredokaOne
local PANEL = Color3.fromRGB(40, 37, 58)
local DARK = Color3.fromRGB(28, 26, 40)
local ACCENT = Color3.fromRGB(150, 80, 255)
local GOLD_LINE = Color3.fromRGB(255, 210, 80)
local SHARD = Color3.fromRGB(190, 120, 255)
local LEFT = Enum.TextXAlignment.Left
local RIGHT = Enum.TextXAlignment.Right

local state = {
	traits = { Shards = 0 },
	inventory = {},
	placed = {},
}
local selectedUid = nil
local autoRolling = false
local busy = false
local autoStop = {}
for _, id in ipairs(TraitConfig.AutoStop) do autoStop[id] = true end

-- UI helpers ----------------------------------------------------------------
local function corner(p, r)
	local c = Instance.new("UICorner"); c.CornerRadius = UDim.new(0, r or 12); c.Parent = p
	return c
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
	ButtonStyle.apply(b, color)
	local pad = Instance.new("UIPadding")
	pad.PaddingTop = UDim.new(0, 4); pad.PaddingBottom = UDim.new(0, 4)
	pad.PaddingLeft = UDim.new(0, 6); pad.PaddingRight = UDim.new(0, 6)
	pad.Parent = b
	return b
end
local function panel(parent, pos, size, color)
	local f = Instance.new("Frame")
	f.Position = pos; f.Size = size
	f.BackgroundColor3 = color or DARK
	f.Parent = parent
	corner(f, 12)
	stroke(f, GOLD_LINE, 2)
	return f
end

-- Mythic: fırlanan rainbow
local rainbowGrads = setmetatable({}, { __mode = "k" })
local function tierPaint(lbl, tierId)
	local t = TraitConfig.TierById[tierId or ""]
	lbl.TextColor3 = t and t.color or Color3.fromRGB(170, 170, 185)
	local g = lbl:FindFirstChild("Rainbow")
	if t and t.rainbow and not g then
		g = Instance.new("UIGradient"); g.Name = "Rainbow"
		local keys = {}
		for i = 0, 6 do table.insert(keys, ColorSequenceKeypoint.new(i / 6, Color3.fromHSV(i / 6, 0.75, 1))) end
		g.Color = ColorSequence.new(keys)
		g.Parent = lbl
		rainbowGrads[g] = true
	elseif not (t and t.rainbow) and g then
		g:Destroy()
	end
end
RunService.RenderStepped:Connect(function()
	local off = (os.clock() * 0.35) % 2 - 1
	for g in pairs(rainbowGrads) do
		if g.Parent then g.Offset = Vector2.new(off, 0) end
	end
end)

-- Window (Rankings ölçüsü: 880x570, kiçik ekranda kiçilir) --------------------
local gui = Instance.new("ScreenGui")
gui.Name = "TraitUI"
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
local header = PanelStyle.window(win, ACCENT, "Trait Shop", "🔮")
PanelStyle.shadow(win, 10, 0.5)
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
local list = Instance.new("ScrollingFrame")
list.Position = UDim2.fromOffset(14, 74)
list.Size = UDim2.fromOffset(200, 330)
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

-- sol aşağı: Trait Shard sayı
local shardBox = Instance.new("Frame")
shardBox.Position = UDim2.fromOffset(14, 412)
shardBox.Size = UDim2.fromOffset(200, 52)
shardBox.BackgroundColor3 = Color3.fromRGB(60, 34, 96)
shardBox.Parent = win
corner(shardBox, 10)
stroke(shardBox, SHARD, 2)
local shardLabel = label(shardBox, "", UDim2.new(1, -12, 0, 26), UDim2.fromOffset(6, 4), SHARD)
label(shardBox, "Budokai wins • Bosses • Raids", UDim2.new(1, -12, 0, 16), UDim2.fromOffset(6, 31), Color3.fromRGB(200, 190, 225))

-- orta: trait kartı
local card = panel(win, UDim2.fromOffset(226, 74), UDim2.fromOffset(272, 330), Color3.fromRGB(44, 28, 74))
local cardStroke = card:FindFirstChildOfClass("UIStroke")
cardStroke.Thickness = 4
local cardScale = Instance.new("UIScale"); cardScale.Parent = card
local badgeHolder = Instance.new("Frame")
badgeHolder.BackgroundTransparency = 1
badgeHolder.Size = UDim2.fromOffset(92, 92)
badgeHolder.Position = UDim2.fromOffset(12, 10)
badgeHolder.Parent = card
local cardTier = label(card, "", UDim2.fromOffset(150, 30), UDim2.new(1, -162, 0, 18)); cardTier.TextXAlignment = RIGHT
local cardChance = label(card, "", UDim2.fromOffset(150, 22), UDim2.new(1, -162, 0, 52), Color3.fromRGB(220, 220, 235)); cardChance.TextXAlignment = RIGHT
local cardTrait = label(card, "", UDim2.new(1, -24, 0, 36), UDim2.fromOffset(12, 108))
local cardBonus = label(card, "", UDim2.new(1, -24, 0, 58), UDim2.fromOffset(12, 148), Color3.fromRGB(255, 230, 120))
cardBonus.TextWrapped = true
local cardName = label(card, "Select a fighter", UDim2.new(1, -24, 0, 34), UDim2.fromOffset(12, 214))
local cardIncome = label(card, "", UDim2.new(1, -24, 0, 30), UDim2.fromOffset(12, 252), Color3.fromRGB(90, 255, 120))
local cardInfo = label(card, "", UDim2.new(1, -24, 0, 22), UDim2.fromOffset(12, 290), Color3.fromRGB(200, 200, 220))

local autoBtn = button(win, "Auto Roll", UDim2.fromOffset(130, 52), UDim2.fromOffset(226, 414), Color3.fromRGB(120, 90, 200))
local rollBtn = button(win, "Roll", UDim2.fromOffset(134, 52), UDim2.fromOffset(364, 414), ACCENT)

-- aşağı: pity zolaqları (yuxarıda Legendary+, aşağıda Mythic)
local pityBars = {}
for i, p in ipairs(TraitConfig.Pity) do
	local y = 474 + (#TraitConfig.Pity - i) * 30
	local bg = Instance.new("Frame")
	bg.Position = UDim2.fromOffset(14, y)
	bg.Size = UDim2.fromOffset(484, 24)
	bg.BackgroundColor3 = Color3.fromRGB(20, 18, 30)
	bg.Parent = win
	corner(bg, 12)
	local fill = Instance.new("Frame")
	fill.Size = UDim2.fromScale(0, 1)
	fill.BackgroundColor3 = TraitConfig.TierById[p.tier].color
	fill.BorderSizePixel = 0
	fill.Parent = bg
	corner(fill, 12)
	local txt = label(bg, "", UDim2.fromScale(1, 1))
	pityBars[p.tier] = { fill = fill, txt = txt, every = p.every }
end

-- sağ: Auto Stop qutuları
label(win, "Auto Stop", UDim2.fromOffset(150, 36), UDim2.fromOffset(512, 74))
for i, id in ipairs(TraitConfig.AutoStop) do
	local y = 120 + (i - 1) * 58
	local box = button(win, autoStop[id] and "✓" or "", UDim2.fromOffset(46, 46), UDim2.fromOffset(514, y), Color3.fromRGB(40, 36, 58))
	local l = label(win, id, UDim2.fromOffset(100, 40), UDim2.fromOffset(568, y + 3))
	l.TextXAlignment = LEFT
	tierPaint(l, id)
	box.MouseButton1Click:Connect(function()
		autoStop[id] = not autoStop[id]
		box.Text = autoStop[id] and "✓" or ""
	end)
end
label(win, "Rolls replace the\ncurrent trait.", UDim2.fromOffset(150, 44), UDim2.fromOffset(512, 300), Color3.fromRGB(180, 175, 205))

-- sağ: Grades (ən nadir yuxarıda) + hər tierin trait loqoları
local gradeChance = {} -- [tierId] = TextLabel
local gradesTitle
do
	local grades = panel(win, UDim2.fromOffset(672, 74), UDim2.fromOffset(196, 474), Color3.fromRGB(30, 28, 44))
	gradesTitle = label(grades, "Grades", UDim2.new(1, -16, 0, 32), UDim2.fromOffset(8, 6))
	label(grades, "Trait Odds", UDim2.new(1, -16, 0, 20), UDim2.fromOffset(8, 38), SHARD)
	local rowH = 64
	for i = #TraitConfig.Tiers, 1, -1 do
		local t = TraitConfig.Tiers[i]
		local idx = #TraitConfig.Tiers - i
		local row = Instance.new("Frame")
		row.Position = UDim2.fromOffset(8, 64 + idx * (rowH + 4))
		row.Size = UDim2.new(1, -16, 0, rowH)
		row.BackgroundColor3 = Color3.fromRGB(20, 18, 30)
		row.Parent = grades
		corner(row, 8)
		stroke(row, t.color, 2)
		local a = label(row, t.id, UDim2.new(0.6, 0, 0, 24), UDim2.fromOffset(6, 3))
		a.TextXAlignment = LEFT
		tierPaint(a, t.id)
		local c = label(row, string.format("%g%%", math.floor(TraitConfig.TierChance(t.id) * 100 + 0.5) / 100), UDim2.new(0.38, 0, 0, 22), UDim2.new(0.6, -6, 0, 4))
		c.TextXAlignment = RIGHT
		gradeChance[t.id] = c
		local x = 6
		for _, tr in ipairs(TraitConfig.List) do
			if tr.tier == t.id then
				TraitConfig.Badge(row, tr.id, UDim2.fromOffset(32, 32), UDim2.fromOffset(x, 29))
				x += 36
			end
		end
	end
end

-- Gods' Blessing "1.5x Trait Luck": Grades faizləri artırılmış (yaşıl) göstərilir
local BlessingConfig = require(Shared:WaitForChild("BlessingConfig"))
local function traitLuck(): number
	return BlessingConfig.Mult("traitLuck", workspace:GetServerTimeNow())
end
local function renderGrades()
	local luck = traitLuck()
	local from = TraitConfig.TierById[TraitConfig.LuckFrom].order
	for id, lbl in pairs(gradeChance) do
		lbl.Text = string.format("%.3g%%", TraitConfig.TierChanceLuck(id, luck))
		lbl.TextColor3 = (luck > 1 and TraitConfig.TierById[id].order >= from) and Color3.fromRGB(90, 255, 120) or Color3.new(1, 1, 1)
	end
	gradesTitle.Text = luck > 1 and ("Grades  ✨x" .. luck) or "Grades"
	gradesTitle.TextColor3 = luck > 1 and SHARD or Color3.new(1, 1, 1)
end
renderGrades()
task.spawn(function()
	local last = traitLuck()
	while true do
		task.wait(1)
		local now = traitLuck()
		if now ~= last then
			last = now
			renderGrades()
		end
	end
end)

local statusLabel = label(win, "", UDim2.fromOffset(340, 22), UDim2.fromOffset(512, 350), Color3.fromRGB(255, 120, 120))
statusLabel.Size = UDim2.fromOffset(150, 60)
statusLabel.TextWrapped = true
local function setStatus(text, good)
	statusLabel.Text = text or ""
	statusLabel.TextColor3 = good and Color3.fromRGB(110, 255, 120) or Color3.fromRGB(255, 120, 120)
	if text and text ~= "" then
		task.delay(3, function()
			if statusLabel.Text == text then statusLabel.Text = "" end
		end)
	end
end

-- Hesablar ------------------------------------------------------------------
local ZenkaiConfig = require(Shared:WaitForChild("ZenkaiConfig"))
local function fighterIncome(item): number
	return Config.ItemBaseIncome(item) * RankConfig.Mult(item.rank)
		* ZenkaiConfig.FighterIncomeMult(item.zk) * WeaponConfig.KiMult(item.weapon) * TraitConfig.KiMult(item.trait)
end

local function fighterName(item): string
	local f = Config.FighterById[item.id]
	local ok, name = pcall(Config.DisplayName, item.id, item.variant)
	return (ok and name) or (f and f.name) or tostring(item.id)
end

local function costOf(item): number
	local def = item and Config.FighterById[item.id]
	return TraitConfig.Cost(def and def.rarity)
end

-- Render --------------------------------------------------------------------
local function renderShards()
	shardLabel.Text = "🔮 " .. fmt(state.traits.Shards or 0) .. " Shards"
end

local spinning = false
-- Roll animasiyası: kartda trait loqoları fırlanır, yavaşlayır, sonra nəticə açılır
local function spinSigns(total: number)
	local all = TraitConfig.List
	local t0 = os.clock()
	local last
	while os.clock() - t0 < total do
		local p = (os.clock() - t0) / total
		local tr
		repeat tr = all[math.random(#all)] until tr ~= last or #all < 2
		last = tr
		for _, c in ipairs(badgeHolder:GetChildren()) do c:Destroy() end
		TraitConfig.Badge(badgeHolder, tr.id, UDim2.fromScale(1, 1))
		cardTier.Text = tr.tier
		tierPaint(cardTier, tr.tier)
		cardChance.Text = ""
		cardTrait.Text = tr.name
		tierPaint(cardTrait, tr.tier)
		cardBonus.Text = "🔮 Rolling..."
		cardStroke.Color = TraitConfig.TierColor(tr.id)
		cardScale.Scale = 0.95
		TweenService:Create(cardScale, TweenInfo.new(0.07), { Scale = 1 }):Play()
		task.wait(0.045 + 0.2 * p * p)
	end
end

local function renderCard(pop: boolean?)
	if spinning then return end
	local item = selectedUid and state.inventory[selectedUid]
	for _, c in ipairs(badgeHolder:GetChildren()) do c:Destroy() end
	if not item then
		cardTier.Text = ""; cardChance.Text = ""; cardTrait.Text = ""; cardBonus.Text = ""
		cardName.Text = "Select a fighter"; cardIncome.Text = ""; cardInfo.Text = ""
		rollBtn.Text = "Roll"
		return
	end
	local f = Config.FighterById[item.id]
	local tr = TraitConfig.Get(item.trait)
	TraitConfig.Badge(badgeHolder, item.trait, UDim2.fromScale(1, 1))
	cardTier.Text = tr and tr.tier or "No Trait"
	tierPaint(cardTier, tr and tr.tier)
	cardChance.Text = tr and (string.format("%g", math.floor(TraitConfig.TierChance(tr.tier) * 100 + 0.5) / 100) .. "% tier") or ""
	cardTrait.Text = tr and tr.name or "Roll to get a trait!"
	tierPaint(cardTrait, tr and tr.tier)
	cardBonus.Text = tr and TraitConfig.BonusText(tr) or ""
	cardName.Text = fighterName(item)
	cardIncome.Text = "+" .. fmtKi(fighterIncome(item)) .. " " .. CUR .. "/s"
	cardInfo.Text = "Lv." .. (item.level or 1) .. "  -  " .. (f and f.rarity or "")
	cardStroke.Color = tr and TraitConfig.TierColor(tr.id) or GOLD_LINE
	local cost = costOf(item)
	rollBtn.Text = "Roll  🔮 " .. cost
	rollBtn.BackgroundColor3 = (state.traits.Shards or 0) >= cost and ACCENT or Color3.fromRGB(90, 90, 100)
	if pop then
		cardScale.Scale = 0.85
		TweenService:Create(cardScale, TweenInfo.new(0.25, Enum.EasingStyle.Back, Enum.EasingDirection.Out), { Scale = 1 }):Play()
	end
end

local function renderPity()
	local item = selectedUid and state.inventory[selectedUid]
	-- pity seçilmiş fighterə özəldir: barda onun adı yazılır
	local tp = item and TraitConfig.PityOf(item) or {}
	local who = item and (fighterName(item) .. "  •  ") or ""
	for tier, b in pairs(pityBars) do
		local n = math.min(tonumber(tp[tier]) or 0, b.every)
		b.fill.Size = UDim2.fromScale(math.clamp(n / b.every, 0, 1), 1)
		b.txt.Text = who .. tier .. "+  " .. n .. "/" .. b.every
	end
end

local listSig = ""
local buildList
buildList = function(force: boolean?)
	-- yalnız pad-da olan (equipped) fighterlər
	local placed = {}
	for _, uid in pairs(state.placed) do placed[uid] = true end
	local entries = {}
	for uid, item in pairs(state.inventory) do
		if placed[uid] then
			table.insert(entries, { uid = uid, item = item, income = fighterIncome(item) })
		end
	end
	table.sort(entries, function(a, b)
		if a.income ~= b.income then return a.income > b.income end
		return (tonumber(a.uid) or 0) < (tonumber(b.uid) or 0)
	end)
	if selectedUid and not (state.inventory[selectedUid] and placed[selectedUid]) then selectedUid = nil end
	if not selectedUid and entries[1] then selectedUid = entries[1].uid end
	local sig = tostring(selectedUid) .. "x" .. Config.KiMult()
	for _, e in ipairs(entries) do sig ..= "|" .. e.uid .. ":" .. tostring(e.item.trait) .. ":" .. math.floor(e.income) end
	if (sig == listSig and not force) or spinning then return end
	listSig = sig
	for _, c in ipairs(list:GetChildren()) do
		if c:IsA("GuiButton") or c:IsA("TextLabel") then c:Destroy() end
	end
	if #entries == 0 then
		label(list, "Place fighters on your pads first", UDim2.new(1, 0, 0, 30))
	end
	for i, e in ipairs(entries) do
		local tr = TraitConfig.Get(e.item.trait)
		local selected = e.uid == selectedUid
		local b = Instance.new("TextButton")
		b.LayoutOrder = i
		b.Size = UDim2.new(1, 0, 0, 48)
		b.Text = ""
		b.AutoButtonColor = true
		b.BackgroundColor3 = selected and Color3.fromRGB(90, 60, 140) or Color3.fromRGB(45, 40, 66)
		b.Parent = list
		corner(b, 8)
		if selected then stroke(b, GOLD_LINE, 2) end
		TraitConfig.Badge(b, e.item.trait, UDim2.fromOffset(40, 40), UDim2.fromOffset(4, 4))
		local n = label(b, fighterName(e.item), UDim2.new(1, -54, 0, 20), UDim2.fromOffset(50, 4))
		n.TextXAlignment = LEFT
		local t = label(b, tr and tr.name or ("+" .. fmtKi(e.income) .. "/s"), UDim2.new(1, -54, 0, 16), UDim2.fromOffset(50, 27),
			tr and nil or Color3.fromRGB(90, 255, 120))
		t.TextXAlignment = LEFT
		if tr then tierPaint(t, tr.tier) end
		b.MouseButton1Click:Connect(function()
			if autoRolling then return end
			selectedUid = e.uid
			buildList(true)
			renderCard(true)
			renderPity()
		end)
	end
end

local function renderAll(force: boolean?)
	renderShards()
	buildList(force)
	renderCard(false)
	renderPity()
end

-- Roll ----------------------------------------------------------------------
local setAuto
local function rollOnce(confirmed: boolean?)
	if busy then return nil end
	if not selectedUid or not state.inventory[selectedUid] then
		setStatus("Select a fighter first")
		return nil
	end
	busy = true
	local uid = selectedUid
	local ok, res = pcall(RequestFn.InvokeServer, RequestFn, "TraitReroll", uid, confirmed == true)
	if ok and type(res) == "table" and res.ok and win.Visible and selectedUid == uid then
		spinning = true
		pcall(spinSigns, autoRolling and 0.6 or 1.4)
		spinning = false
	end
	busy = false
	if not ok or type(res) ~= "table" then setStatus("Request failed") return nil end
	if res.confirm then
		if autoRolling then setAuto(false) end
		ConfirmDialog.ask(res.msg or "Replace current trait?", function()
			rollOnce(true)
		end)
		return res
	end
	if not res.ok then
		if res.msg ~= "Slow down!" then setStatus(res.msg or "Failed") end
		return res
	end
	local item = state.inventory[uid]
	if item then
		item.trait = res.trait
		if res.tp then item.tp = res.tp end
	end
	local tr = TraitConfig.Get(res.trait)
	if tr and TraitConfig.TierOrder(res.trait) >= TraitConfig.TierById.Legendary.order then
		setStatus((res.pity and "PITY! " or "") .. tr.tier .. ": " .. tr.name .. "!", true)
	end
	buildList(true)
	renderCard(true)
	renderPity()
	return res
end

function setAuto(on)
	autoRolling = on
	autoBtn.Text = on and "Stop" or "Auto Roll"
	autoBtn.BackgroundColor3 = on and Color3.fromRGB(210, 70, 70) or Color3.fromRGB(120, 90, 200)
end

rollBtn.MouseButton1Click:Connect(function()
	if not autoRolling then rollOnce() end
end)

autoBtn.MouseButton1Click:Connect(function()
	if autoRolling then
		setAuto(false)
		return
	end
	setAuto(true)
	task.spawn(function()
		while autoRolling do
			-- cari trait-in tier-i Auto Stop-da işarəsizdirsə, onu əvəz etmək üçün təsdiq soruşulmur (auto davam edir)
			local cur = selectedUid and state.inventory[selectedUid]
			local curTr = cur and TraitConfig.Get(cur.trait)
			local res = rollOnce(curTr ~= nil and autoStop[curTr.tier] ~= true)
			if not res or not res.ok then
				if res and res.msg == "Slow down!" then task.wait(0.3) else break end
			else
				local tr = TraitConfig.Get(res.trait)
				-- hər qutu yalnız öz tier-ini idarə edir: işarəsiz tier keçir, işarəli tier dayandırır
				local stop = tr ~= nil and autoStop[tr.tier] == true
				if stop then
					setStatus("Auto Stop: " .. tr.tier .. " - " .. tr.name, true)
					break
				end
			end
			task.wait(TraitConfig.RollInterval)
		end
		setAuto(false)
	end)
end)

-- Açılış ---------------------------------------------------------------------
closeBtn.Activated:Connect(function()
	win.Visible = false
end)

-- Pəncərə bağlı olsa da Auto Roll davam edir: kiçik göstərici (klik ilə dayandırılır)
do
	local Players = game:GetService("Players")
	local miniGui = Instance.new("ScreenGui")
	miniGui.Name = "TraitAutoRollMini"
	miniGui.ResetOnSpawn = false
	miniGui.DisplayOrder = 30
	miniGui.Parent = Players.LocalPlayer:WaitForChild("PlayerGui")
	local mini = Instance.new("TextButton")
	mini.AnchorPoint = Vector2.new(0.5, 0)
	mini.Position = UDim2.new(0.5, 0, 0, 70)
	mini.Size = UDim2.fromOffset(280, 36)
	mini.BackgroundColor3 = Color3.fromRGB(120, 90, 200)
	mini.BorderSizePixel = 0
	mini.Font = Enum.Font.FredokaOne
	mini.TextScaled = true
	mini.TextColor3 = Color3.new(1, 1, 1)
	mini.Text = "Trait Auto Roll… (click to stop)"
	mini.Visible = false
	mini.Parent = miniGui
	local mc = Instance.new("UICorner")
	mc.CornerRadius = UDim.new(0, 10)
	mc.Parent = mini
	mini.MouseButton1Click:Connect(function()
		setAuto(false)
	end)
	task.spawn(function()
		while true do
			mini.Visible = autoRolling and not win.Visible
			task.wait(0.25)
		end
	end)
end

game:GetService("ProximityPromptService").PromptTriggered:Connect(function(prompt)
	if prompt.Name == "OpenTraitShop" and not win.Visible then
		win.Visible = true
		renderAll(true)
	end
end)

-- Data ----------------------------------------------------------------------
DataEvent.OnClientEvent:Connect(function(d)
	if type(d) ~= "table" then return end
	if type(d.Inventory) == "table" then state.inventory = d.Inventory end
	if type(d.Placed) == "table" then state.placed = d.Placed end
	if type(d.Traits) == "table" then state.traits = d.Traits end
	if win.Visible then renderAll(false) end
end)
