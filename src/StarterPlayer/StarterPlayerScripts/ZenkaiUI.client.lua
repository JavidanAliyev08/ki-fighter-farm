-- src-managed: Zenkai pəncərəsi (yan düymə "Zenkai").
--  * Zenkai Boost: yalnız Ki sıfırlanır, Zenkai Point + ümumi Ki bonusu verir (iki dəfə basmaqla təsdiq).
--  * Skill Tree: pointlərlə multiplier-lər (ZenkaiConfig.Skills, tələblər kilid kimi göstərilir).
--  * Fighter Zenkai barları: Tower döyüşləri doldurur, dolanda fighter avtomatik Zenkai +1 olur.
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local TweenService = game:GetService("TweenService")

local player = Players.LocalPlayer
local Shared = ReplicatedStorage:WaitForChild("Shared")
local Config = require(Shared:WaitForChild("GameConfig"))
local Zenkai = require(Shared:WaitForChild("ZenkaiConfig"))
local ButtonStyle = require(Shared:WaitForChild("ButtonStyle"))
local PanelStyle = require(Shared:WaitForChild("PanelStyle"))
local Remotes = ReplicatedStorage:WaitForChild("Remotes")
local Request = Remotes:WaitForChild("Request")
local DataUpdate = Remotes:WaitForChild("DataUpdate")

local fmt = Config.FormatNumber
local fmtKi = Config.FormatKi or fmt -- Ki (pul) üçün; fmt = Power, say, XP
local CUR = Config.CurrencyName
local FONT = Enum.Font.FredokaOne
local PANEL = Color3.fromRGB(40, 37, 58)
local CARD = Color3.fromRGB(52, 48, 74)
local GOLD = Color3.fromRGB(255, 200, 70)
local RGB = Color3.fromRGB

local state = { Coins = 0, Rebirths = 0, Inventory = {}, RankPoints = 0, Zenkai = { Points = 0, Earned = 0, Tree = {} } }

---------------------------------------------------------------------------
-- UI köməkçiləri
---------------------------------------------------------------------------
local function corner(p, r)
	local c = Instance.new("UICorner")
	c.CornerRadius = UDim.new(0, r or 10)
	c.Parent = p
	return c
end

local function label(parent, text, size, pos, color, align)
	local l = Instance.new("TextLabel")
	l.BackgroundTransparency = 1
	l.Font = FONT
	l.TextScaled = true
	l.Text = text
	l.Size = size
	l.Position = pos or UDim2.new()
	l.TextColor3 = color or Color3.new(1, 1, 1)
	l.TextXAlignment = align or Enum.TextXAlignment.Left
	l.Parent = parent
	local st = Instance.new("UIStroke")
	st.Thickness = 1.5
	st.Parent = l
	return l
end

local function button(parent, text, size, pos, color)
	local b = Instance.new("TextButton")
	b.AutoButtonColor = true
	b.Font = FONT
	b.TextScaled = true
	b.Text = text
	b.Size = size
	b.Position = pos or UDim2.new()
	b.BackgroundColor3 = color
	b.TextColor3 = Color3.new(1, 1, 1)
	b.Parent = parent
	ButtonStyle.apply(b, color)
	local pad = Instance.new("UIPadding")
	pad.PaddingTop = UDim.new(0, 4)
	pad.PaddingBottom = UDim.new(0, 4)
	pad.PaddingLeft = UDim.new(0, 6)
	pad.PaddingRight = UDim.new(0, 6)
	pad.Parent = b
	return b
end

local function frame(parent, size, pos, color)
	local f = Instance.new("Frame")
	f.Size = size
	f.Position = pos or UDim2.new()
	f.BackgroundColor3 = color or CARD
	f.BorderSizePixel = 0
	f.Parent = parent
	corner(f, 10)
	return f
end

local function bar(parent, size, pos, color)
	local bg = frame(parent, size, pos, RGB(25, 23, 36))
	local fill = frame(bg, UDim2.fromScale(0, 1), nil, color)
	return bg, fill
end

local busy = false
local function ask(action, ...)
	if busy then return nil end
	busy = true
	local ok, res = pcall(function(...) return Request:InvokeServer(action, ...) end, ...)
	busy = false
	return ok and res or nil
end

---------------------------------------------------------------------------
-- Pəncərə
---------------------------------------------------------------------------
local mainGui = player:WaitForChild("PlayerGui"):WaitForChild("KiFighterFarmUI")
local gui = Instance.new("ScreenGui")
gui.Name = "ZenkaiUI"
gui.ResetOnSpawn = false
gui.ZIndexBehavior = Enum.ZIndexBehavior.Sibling
gui.DisplayOrder = 5
gui.Parent = player.PlayerGui

local win = Instance.new("Frame")
win.AnchorPoint = Vector2.new(0.5, 0.5)
win.Position = UDim2.fromScale(0.5, 0.53)
win.Size = UDim2.fromScale(0.62, 0.76)
win.BackgroundColor3 = PANEL
win.Visible = false
win.Parent = gui
do
	local c = Instance.new("UISizeConstraint")
	c.MinSize = Vector2.new(340, 300)
	c.MaxSize = Vector2.new(860, 620)
	c.Parent = win
end
local header = PanelStyle.window(win, GOLD, "Skill Tree", "🌳")
PanelStyle.shadow(win, 10, 0.5)
local close = button(header, "X", UDim2.new(0, 42, 0, 40), UDim2.new(1, -48, 0, 4), RGB(230, 70, 70))
close.MouseButton1Click:Connect(function() win.Visible = false end)

local body = Instance.new("ScrollingFrame")
body.BackgroundTransparency = 1
body.BorderSizePixel = 0
body.Position = UDim2.new(0, 12, 0, 68)
body.Size = UDim2.new(1, -24, 1, -80)
body.ScrollBarImageColor3 = GOLD
body.ScrollBarThickness = 8
body.AutomaticCanvasSize = Enum.AutomaticSize.Y
body.CanvasSize = UDim2.new()
body.Parent = win
local list = Instance.new("UIListLayout")
list.Padding = UDim.new(0, 10)
list.SortOrder = Enum.SortOrder.LayoutOrder
list.Parent = body

local function section(order, text)
	local l = label(body, text, UDim2.new(1, -10, 0, 30), nil, GOLD)
	l.LayoutOrder = order
	return l
end

-- 0) Özət: rank, Zenkai nöqtəsi, tələblər ------------------------------------
local zenTop -- Ki-nin üstündə Zenkai sayı (FX blokunda yaradılır)
local playZenkaiFx -- forward: FX blokunda təyin olunur
local sumCard = frame(body, UDim2.new(1, -10, 0, 100), nil, CARD)
sumCard.LayoutOrder = 0
PanelStyle.card(sumCard, RGB(190, 90, 255), 3)
local rankLbl = label(sumCard, "", UDim2.new(1, -28, 0, 30), UDim2.fromOffset(14, 8), RGB(230, 170, 255))
local zenLbl = label(sumCard, "", UDim2.new(1, -28, 0, 26), UDim2.fromOffset(14, 42), GOLD)
local reqLbl = label(sumCard, "", UDim2.new(1, -28, 0, 22), UDim2.fromOffset(14, 72), RGB(225, 225, 240))

local function refreshSummary()
	local z = state.Zenkai or {}
	local tree = z.Tree or {}
	local rp = state.RankPoints or 0
	local need = Zenkai.RankNeeded(tree)
	rankLbl.Text = ("🏅 Rank: %s  •  %d rank pts"):format(Zenkai.RankTitle(rp), rp)
	zenLbl.Text = ("🔥 Zenkai Points: %d"):format(z.Points or 0)
	reqLbl.Text = ("Next skill needs: Rank %d (you: %d) • Zenkai Point • %s"):format(need, rp, CUR)
	reqLbl.TextColor3 = rp >= need and RGB(150, 255, 160) or RGB(255, 140, 140)
	if zenTop then zenTop.Text = "🔥 Zenkai: " .. fmt(z.Points or 0) end
end
-- 1) Zenkai Boost paneli ----------------------------------------------------
local boostCard = frame(body, UDim2.new(1, -10, 0, 150), nil, CARD)
boostCard.LayoutOrder = 1
PanelStyle.card(boostCard, GOLD, 3)
local boostTitle = label(boostCard, "", UDim2.new(1, -220, 0, 34), UDim2.fromOffset(14, 10), GOLD)
local boostInfo = label(boostCard, "", UDim2.new(1, -220, 0, 24), UDim2.fromOffset(14, 48), RGB(225, 225, 240))
local boostNote = label(boostCard, "Only your " .. CUR .. " resets. Fighters, slots and upgrades stay!", UDim2.new(1, -220, 0, 20), UDim2.fromOffset(14, 78), RGB(150, 255, 160))
local pointsLbl = label(boostCard, "", UDim2.new(1, -220, 0, 26), UDim2.fromOffset(14, 110), RGB(255, 140, 220))
local boostBtn = button(boostCard, "ZENKAI BOOST", UDim2.fromOffset(190, 64), UDim2.new(1, -204, 0, 18), RGB(255, 150, 40))
ButtonStyle.addShine(boostBtn)
local boostCost = label(boostCard, "", UDim2.fromOffset(190, 26), UDim2.new(1, -204, 0, 92), RGB(255, 230, 140), Enum.TextXAlignment.Center)
local boostBar, boostFill = bar(boostCard, UDim2.fromOffset(190, 12), UDim2.new(1, -204, 0, 124), GOLD)
local _ = boostBar
local _n = boostNote

-- 2) Skill Tree ------------------------------------------------------------
section(2, "🌳 Skill Tree  (costs Zenkai Points + " .. CUR .. ")")
local treeFrame = Instance.new("Frame")
treeFrame.BackgroundTransparency = 1
treeFrame.Size = UDim2.new(1, -10, 0, 0)
treeFrame.AutomaticSize = Enum.AutomaticSize.Y
treeFrame.LayoutOrder = 3
treeFrame.Parent = body
local treeGrid = Instance.new("UIGridLayout")
treeGrid.CellSize = UDim2.new(0.5, -6, 0, 128)
treeGrid.CellPadding = UDim2.fromOffset(10, 10)
treeGrid.SortOrder = Enum.SortOrder.LayoutOrder
treeGrid.Parent = treeFrame

local skillCards = {}
for i, s in ipairs(Zenkai.Skills) do
	local card = Instance.new("Frame")
	card.LayoutOrder = s.tier * 100 + i
	card.BackgroundColor3 = CARD
	card.Parent = treeFrame
	PanelStyle.card(card, s.color, 3)
	local icon = Instance.new("Frame")
	icon.Size = UDim2.fromOffset(54, 54)
	icon.Position = UDim2.fromOffset(10, 12)
	icon.Parent = card
	PanelStyle.badge(icon, s.color, s.icon)
	local title = label(card, s.name, UDim2.new(1, -78, 0, 26), UDim2.fromOffset(72, 8), s.color)
	local tier = label(card, "Tier " .. s.tier, UDim2.fromOffset(60, 18), UDim2.new(1, -66, 0, 10), RGB(170, 170, 190), Enum.TextXAlignment.Right)
	local desc = label(card, s.desc, UDim2.new(1, -78, 0, 20), UDim2.fromOffset(72, 36), RGB(215, 215, 230))
	local lvl = label(card, "", UDim2.new(1, -78, 0, 20), UDim2.fromOffset(72, 58), RGB(255, 230, 120))
	local _bg, fill = bar(card, UDim2.new(1, -20, 0, 8), UDim2.fromOffset(10, 84), s.color)
	local buy = button(card, "", UDim2.new(1, -20, 0, 26), UDim2.fromOffset(10, 96), RGB(90, 180, 90))
	local lock = Instance.new("Frame")
	lock.Size = UDim2.fromScale(1, 1)
	lock.BackgroundColor3 = RGB(10, 10, 16)
	lock.BackgroundTransparency = 0.35
	lock.ZIndex = 5
	lock.Parent = card
	corner(lock, 10)
	local lockText = label(lock, "", UDim2.new(1, -20, 0, 26), UDim2.new(0, 10, 0.5, -13), RGB(255, 120, 120), Enum.TextXAlignment.Center)
	lockText.ZIndex = 6
	local _t = tier
	local _ti = title
	local _d = desc
	buy.MouseButton1Click:Connect(function()
		local res = ask("ZenkaiSkill", s.key)
		if res and res.ok then
			card.Rotation = -2
			TweenService:Create(card, TweenInfo.new(0.3, Enum.EasingStyle.Back), { Rotation = 0 }):Play()
				playZenkaiFx(s.name)
		end
	end)
	skillCards[s.key] = { lvl = lvl, fill = fill, buy = buy, lock = lock, lockText = lockText }
end

-- 3) Fighter Zenkai barları ---------------------------------------------------
section(4, "🥋 Fighter Zenkai  (every Budokai fight fills the bar — losing fills it more!)")
local fighterFrame = Instance.new("Frame")
fighterFrame.BackgroundTransparency = 1
fighterFrame.Size = UDim2.new(1, -10, 0, 0)
fighterFrame.AutomaticSize = Enum.AutomaticSize.Y
fighterFrame.LayoutOrder = 5
fighterFrame.Parent = body
local fGrid = Instance.new("UIGridLayout")
fGrid.CellSize = UDim2.new(0.5, -6, 0, 62)
fGrid.CellPadding = UDim2.fromOffset(10, 8)
fGrid.SortOrder = Enum.SortOrder.LayoutOrder
fGrid.Parent = fighterFrame

---------------------------------------------------------------------------
-- Yeniləmə
---------------------------------------------------------------------------
local confirmUntil = 0

local function refreshBoost()
	local n = state.Rebirths or 0
	local z = state.Zenkai or {}
	local cost = Zenkai.BoostCost(n)
	boostTitle.Text = "🔥 Zenkai Boost " .. n
	boostInfo.Text = ("Ki bonus: +%d%%  •  Next boost gives +%d points"):format(math.floor((Config.GetRebirthMultiplier(n) - 1) * 100 + 0.5), Zenkai.BoostPoints(n))
	pointsLbl.Text = ("✨ Zenkai Points: %d   (earned %d)"):format(z.Points or 0, z.Earned or 0)
	boostCost.Text = fmtKi(math.floor(state.Coins or 0)) .. " / " .. fmtKi(cost) .. " " .. CUR
	local k = math.clamp((state.Coins or 0) / cost, 0, 1)
	boostFill.Size = UDim2.fromScale(k, 1)
	local can = (state.Coins or 0) >= cost
	if os.clock() < confirmUntil then
		boostBtn.Text = "CONFIRM? (Ki → 0)"
	else
		boostBtn.Text = can and "ZENKAI BOOST" or "🔒 ZENKAI BOOST"
	end
	boostBtn.BackgroundColor3 = can and RGB(255, 150, 40) or RGB(90, 85, 110)
end

local function refreshTree()
	local z = state.Zenkai or {}
	local tree = z.Tree or {}
	for key, c in pairs(skillCards) do
		local s = Zenkai.SkillByKey[key]
		local lv = tree[key] or 0
		c.lvl.Text = ("Lv %d / %d"):format(lv, s.max)
		c.fill.Size = UDim2.fromScale(lv / s.max, 1)
		local cost = Zenkai.SkillCost(key, lv)
		local lock = Zenkai.Locked(key, tree)
		c.lock.Visible = lock ~= nil
		c.lockText.Text = lock and ("🔒 " .. lock) or ""
		if not cost then
			c.buy.Text = "MAX"
			c.buy.BackgroundColor3 = RGB(120, 110, 150)
		else
			local kiCost = Zenkai.SkillKiCost(key, lv) or 0
			c.buy.Text = ("Upgrade - %d pt + %s %s • Rank %d"):format(cost, fmtKi(kiCost), CUR, Zenkai.RankNeeded(tree))
			local can = (z.Points or 0) >= cost and (state.Coins or 0) >= kiCost and (state.RankPoints or 0) >= Zenkai.RankNeeded(tree)
			c.buy.BackgroundColor3 = can and RGB(90, 180, 90) or RGB(90, 85, 110)
		end
	end
end

local function refreshFighters()
	for _, ch in ipairs(fighterFrame:GetChildren()) do
		if ch:IsA("Frame") then ch:Destroy() end
	end
	local items = {}
	-- yalnız slotlara taxılmış fighterlər
	local placedSet = {}
	for _, u in pairs(state.Placed or {}) do placedSet[u] = true end
	for uid, it in pairs(state.Inventory or {}) do
		if placedSet[uid] then
			table.insert(items, { uid = uid, it = it })
		end
	end
	table.sort(items, function(a, b)
		local za, zb = a.it.zk or 0, b.it.zk or 0
		if za ~= zb then return za > zb end
		return (a.it.zxp or 0) > (b.it.zxp or 0)
	end)
	for i, e in ipairs(items) do
		if i > 40 then break end
		local it = e.it
		local f = Config.FighterById[it.id]
		local rarity = f and Config.RarityById[f.rarity]
		local zk = it.zk or 0
		local card = frame(fighterFrame, UDim2.new(), nil, CARD)
		card.LayoutOrder = i
		local nm = label(card, (f and f.name or it.id), UDim2.new(1, -110, 0, 22), UDim2.fromOffset(10, 6), rarity and rarity.color or Color3.new(1, 1, 1))
		local _nm = nm
		local zl = label(card, zk >= Zenkai.FighterMax and "Zenkai MAX" or ("Zenkai " .. zk), UDim2.fromOffset(96, 22), UDim2.new(1, -104, 0, 6),
			zk > 0 and GOLD or RGB(180, 180, 200), Enum.TextXAlignment.Right)
		local _zl = zl
		local need = Zenkai.XPNeed(zk)
		local k = zk >= Zenkai.FighterMax and 1 or math.clamp((it.zxp or 0) / need, 0, 1)
		local _bg, fill = bar(card, UDim2.new(1, -20, 0, 12), UDim2.fromOffset(10, 32), RGB(255, 150, 40))
		fill.Size = UDim2.fromScale(k, 1)
		local txt = zk >= Zenkai.FighterMax and ("x%.2f Ki  •  x%.2f Power"):format(Zenkai.FighterIncomeMult(zk), Zenkai.FighterPowerMult(zk))
			or ("%d / %d XP  •  x%.2f Ki"):format(it.zxp or 0, need, Zenkai.FighterIncomeMult(zk))
		label(card, txt, UDim2.new(1, -20, 0, 14), UDim2.fromOffset(10, 46), RGB(200, 200, 220))
	end
end

local function refreshAll()
	refreshSummary()
	refreshBoost()
	refreshTree()
	refreshFighters()
end

boostBtn.MouseButton1Click:Connect(function()
	local cost = Zenkai.BoostCost(state.Rebirths or 0)
	if (state.Coins or 0) < cost then return end
	if os.clock() > confirmUntil then
		confirmUntil = os.clock() + 3
		refreshBoost()
		task.delay(3.1, refreshBoost)
		return
	end
	confirmUntil = 0
	local res = ask("ZenkaiBoost")
	if res and res.ok then
		win.Rotation = -1.5
		TweenService:Create(win, TweenInfo.new(0.4, Enum.EasingStyle.Elastic), { Rotation = 0 }):Play()
	end
	refreshBoost()
end)

-- Zenkai animasiyası + Ki-nin üstündə Zenkai sayı ------------------------------
do
	local topBar = mainGui:WaitForChild("TopBar", 15)
	if topBar then
		zenTop = label(topBar, "🔥 Zenkai: 0", UDim2.fromOffset(240, 24), UDim2.new(0, 96, 0, -26), GOLD)
	end
end

local fxFlash = Instance.new("Frame")
fxFlash.Size = UDim2.fromScale(1, 1)
fxFlash.BackgroundColor3 = GOLD
fxFlash.BackgroundTransparency = 1
fxFlash.BorderSizePixel = 0
fxFlash.ZIndex = 50
fxFlash.Parent = gui
local fxText = label(gui, "ZENKAI!", UDim2.new(0.8, 0, 0.16, 0), UDim2.fromScale(0.1, 0.36), GOLD, Enum.TextXAlignment.Center)
fxText.ZIndex = 51
fxText.Visible = false
local fxScale = Instance.new("UIScale")
fxScale.Parent = fxText
local fxSub = label(gui, "", UDim2.new(0.8, 0, 0.06, 0), UDim2.fromScale(0.1, 0.52), RGB(255, 240, 200), Enum.TextXAlignment.Center)
fxSub.ZIndex = 51
fxSub.Visible = false

local fxToken = 0
playZenkaiFx = function(sub: string?)
	fxToken += 1
	local my = fxToken
	fxText.Visible = true
	fxSub.Visible = true
	fxSub.Text = sub or ""
	fxScale.Scale = 0.3
	fxFlash.BackgroundTransparency = 0.3
	TweenService:Create(fxFlash, TweenInfo.new(0.9), { BackgroundTransparency = 1 }):Play()
	TweenService:Create(fxScale, TweenInfo.new(0.5, Enum.EasingStyle.Back, Enum.EasingDirection.Out), { Scale = 1.15 }):Play()
	local char = player.Character
	local root = char and char:FindFirstChild("HumanoidRootPart")
	if root then
		local att = Instance.new("Attachment")
		att.Parent = root
		local e = Instance.new("ParticleEmitter")
		e.Texture = "rbxasset://textures/particles/sparkles_main.dds"
		e.Color = ColorSequence.new(GOLD, RGB(255, 255, 255))
		e.LightEmission = 1
		e.Size = NumberSequence.new({ NumberSequenceKeypoint.new(0, 0.9), NumberSequenceKeypoint.new(1, 0) })
		e.Lifetime = NumberRange.new(0.6, 1.2)
		e.Speed = NumberRange.new(8, 14)
		e.SpreadAngle = Vector2.new(180, 180)
		e.Parent = att
		e:Emit(60)
		task.delay(1.5, function() att:Destroy() end)
	end
	task.delay(1.8, function()
		if fxToken == my then
			fxText.Visible = false
			fxSub.Visible = false
		end
	end)
end

local prevZkSum = nil
local lastFighterRefresh = 0
DataUpdate.OnClientEvent:Connect(function(d)
	if type(d) ~= "table" then return end
	state.Coins = d.Coins or state.Coins
	state.Rebirths = d.Rebirths or state.Rebirths
	state.Inventory = d.Inventory or state.Inventory
	state.Placed = d.Placed or state.Placed
	state.Zenkai = d.Zenkai or state.Zenkai
	state.RankPoints = d.RankPoints or state.RankPoints
	local zkSum = 0
	for _, it in pairs(state.Inventory or {}) do zkSum += (it.zk or 0) end
	if prevZkSum and zkSum > prevZkSum then
		playZenkaiFx("Fighter Zenkai +" .. (zkSum - prevZkSum))
	end
	prevZkSum = zkSum	refreshSummary()
	if win.Visible then
		refreshBoost()
		refreshTree()
		if os.clock() - lastFighterRefresh > 2 then
			lastFighterRefresh = os.clock()
			refreshFighters()
		end
	end
end)

---------------------------------------------------------------------------
-- Yan düymə
---------------------------------------------------------------------------
local side = mainGui:WaitForChild("SideButtons", 15)
local openBtn
if side then
	openBtn = button(side, "🌳\nSkill Tree", UDim2.fromOffset(96, 96), nil, RGB(255, 140, 30))
	openBtn.Name = "ZenkaiButton"
	openBtn.LayoutOrder = 4 -- Passes-dən sonra, Upgrades-in əvvəlki yeri
	ButtonStyle.addShine(openBtn)
	local function fit()
		local n = 0
		for _, c in ipairs(side:GetChildren()) do
			if c:IsA("GuiButton") and c.Visible then n += 1 end
		end
		local rows = math.ceil(n / 2)
		local _ = rows -- ölçü ClientUI fitSide-dadır (ekrana sığdırır, sütun sayı dəyişir)
	end
	fit()
	task.delay(2, fit)
else
	openBtn = button(gui, "🌳 Skill Tree", UDim2.fromOffset(140, 50), UDim2.new(0, 10, 0.2, 0), RGB(255, 140, 30))
end
-- Başqa pəncərə açılanda (yan düymə və ya dünyada prompt) Skill Tree bağlansın ki, altındakı pəncərələr klik olunsun
local function closeOnNav(b: GuiButton)
	if b == openBtn then return end
	b.Activated:Connect(function() win.Visible = false end)
end
if side then
	for _, c in ipairs(side:GetChildren()) do
		if c:IsA("GuiButton") then closeOnNav(c) end
	end
	side.ChildAdded:Connect(function(c)
		if c:IsA("GuiButton") then task.defer(closeOnNav, c) end
	end)
end
game:GetService("ProximityPromptService").PromptTriggered:Connect(function(prompt)
	if string.sub(prompt.Name, 1, 4) == "Open" then win.Visible = false end
end)

openBtn.MouseButton1Click:Connect(function()
	win.Visible = not win.Visible
	if win.Visible then
		lastFighterRefresh = os.clock()
		refreshAll()
	end
end)
-- menyuda başqa düymə basılanda Skill Tree bağlanır (ClientUI ActiveButton / ActiveSeq qoyur)
if side then
	side:GetAttributeChangedSignal("ActiveSeq"):Connect(function()
		if side:GetAttribute("ActiveButton") ~= "ZenkaiButton" then win.Visible = false end
	end)
end
