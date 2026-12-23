-- LocalScript: StarterPlayerScripts/IndexUI
-- Index kitabı: bütün fighterlər modelləri ilə. Hər variant (Normal/Shiny/Golden/Corrupted/Cosmic) açılıbsa rəngli,
-- açılmayıbsa qara "?". Heç bir variantı açılmayan fighter qara silueti + "???" ilə göstərilir.
-- Kartın sağ alt küncündə base Ki/s (level 1, Normal). Açılış: ClientUI-dəki "Index" düyməsi (KiFighterFarmUI.SideButtons.IndexButton).
-- Açılma məlumatı: server DataUpdate-də DiscoveredVariants[fighterId][variant] = true göndərir (köhnə oyunçular üçün Discovered fallback).
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local CollectionService = game:GetService("CollectionService")

local player = Players.LocalPlayer
local Shared = ReplicatedStorage:WaitForChild("Shared")
local Config = require(Shared:WaitForChild("GameConfig"))
local FighterBuilder = require(Shared:WaitForChild("FighterBuilder"))
local ButtonStyle = require(Shared:WaitForChild("ButtonStyle"))
local PanelStyle = require(Shared:WaitForChild("PanelStyle"))
local Lore = require(Shared:WaitForChild("LoreConfig")) -- kəşf edilmiş karta klik -> lore pəncərəsi
local DataEvent = ReplicatedStorage:WaitForChild("Remotes"):WaitForChild("DataUpdate")

local fmt = Config.FormatNumber
local fmtKi = Config.FormatKi or fmt -- Ki (pul) üçün; fmt = Power, say, XP
local FONT = Enum.Font.FredokaOne
local PANEL = Color3.fromRGB(40, 37, 58)
local CARD = Color3.fromRGB(28, 26, 40)
local BLACK = Color3.fromRGB(14, 14, 16)
local LOCK_TEXT = Color3.fromRGB(120, 120, 135)
local DARK_TEXT = Color3.fromRGB(25, 20, 30)
local GOLD = Color3.fromRGB(255, 215, 80)
local ACCENT = Color3.fromRGB(70, 200, 170)
local DESTROY_CLASSES = { "Decal", "Texture", "SurfaceAppearance", "ParticleEmitter", "Beam", "Trail",
	"PointLight", "SpotLight", "SurfaceLight", "Highlight", "BillboardGui", "SurfaceGui" }

local state = { Discovered = {}, DiscoveredVariants = {} }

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
local function frame(parent, size, pos, color)
	local f = Instance.new("Frame")
	f.Size = size; f.Position = pos or UDim2.new()
	f.BackgroundColor3 = color or CARD
	f.BorderSizePixel = 0
	f.Parent = parent
	return f
end

-- Kəşf məlumatı ------------------------------------------------------------------
local function variantUnlocked(id: string, v: string): boolean
	local dv = state.DiscoveredVariants[id]
	if dv then return dv[v] == true end
	-- köhnə məlumat: yalnız Discovered var idi (Normal kimi sayılır)
	return v == "Normal" and state.Discovered[id] == true
end

local function unlockCount(id: string): number
	local n = 0
	for _, v in ipairs(Config.Variants) do
		if variantUnlocked(id, v.id) then n += 1 end
	end
	return n
end

-- Model ------------------------------------------------------------------------
-- Açılmayan fighter: bütün hissələr qara, effektlər/teksturalar silinir
local function silhouette(m: Model)
	local kill = {}
	for _, d in ipairs(m:GetDescendants()) do
		if d:IsA("BasePart") then
			d.Color = BLACK
			d.Material = Enum.Material.SmoothPlastic
			if d:IsA("MeshPart") then pcall(function() d.TextureID = "" end) end
		end
		for _, cls in ipairs(DESTROY_CLASSES) do
			if d:IsA(cls) then table.insert(kill, d) break end
		end
	end
	for _, d in ipairs(kill) do d:Destroy() end
end

-- Kart --------------------------------------------------------------------------
local gui = Instance.new("ScreenGui")
gui.Name = "IndexUI"
gui.ResetOnSpawn = false
gui.ZIndexBehavior = Enum.ZIndexBehavior.Sibling
gui.DisplayOrder = 5
gui.Parent = player:WaitForChild("PlayerGui")

local win = frame(gui, UDim2.fromScale(0.82, 0.8), UDim2.fromScale(0.5, 0.53), PANEL)
win.AnchorPoint = Vector2.new(0.5, 0.5)
win.Visible = false
do
	local c = Instance.new("UISizeConstraint")
	c.MinSize = Vector2.new(380, 300)
	c.MaxSize = Vector2.new(1000, 620)
	c.Parent = win
end
local header = PanelStyle.window(win, ACCENT, "Index", "📖")
PanelStyle.shadow(win, 10, 0.5)
local closeBtn = button(header, "X", UDim2.new(0, 42, 0, 40), UDim2.new(1, -48, 0, 4), Color3.fromRGB(230, 70, 70))

local summary = label(win, "", UDim2.new(1, -24, 0, 24), UDim2.fromOffset(12, 64), GOLD)
summary.TextXAlignment = Enum.TextXAlignment.Left

local body = Instance.new("ScrollingFrame")
body.BackgroundTransparency = 1
body.BorderSizePixel = 0
body.Position = UDim2.new(0, 12, 0, 96)
body.Size = UDim2.new(1, -24, 1, -108)
body.ScrollBarImageColor3 = ACCENT
body.ScrollBarThickness = 8
body.AutomaticCanvasSize = Enum.AutomaticSize.Y
body.CanvasSize = UDim2.new()
body.Parent = win
local grid = Instance.new("UIGridLayout")
grid.CellSize = UDim2.new(0.333, -8, 0, 236)
grid.CellPadding = UDim2.fromOffset(10, 10)
grid.SortOrder = Enum.SortOrder.LayoutOrder
grid.Parent = body

local function newViewport(parent)
	local vp = Instance.new("ViewportFrame")
	vp.Size = UDim2.new(0.96, 0, 0.5, 0)
	vp.Position = UDim2.new(0.02, 0, 0.12, 0)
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

local SHORT = {} -- tam ad (TextScaled kiçildir); "Nor"/"Cor" kimi qısaltmalar testerləri çaşdırırdı

-- Lore pəncərəsi (Index-in üstündə) ------------------------------------------------
local lore = frame(win, UDim2.fromOffset(460, 250), UDim2.fromScale(0.5, 0.55), Color3.fromRGB(20, 18, 32))
lore.AnchorPoint = Vector2.new(0.5, 0.5)
lore.ZIndex = 20
lore.Visible = false
corner(lore, 14)
local loreStroke = Instance.new("UIStroke"); loreStroke.Thickness = 3; loreStroke.Parent = lore
local function loreLabel(size, pos, color, font, scaled)
	local l = label(lore, "", size, pos, color)
	l.ZIndex = 21
	l.Font = font or FONT
	l.TextXAlignment = Enum.TextXAlignment.Left
	l.TextYAlignment = Enum.TextYAlignment.Top
	l.TextWrapped = true
	if not scaled then l.TextScaled = false; l.TextSize = 17 end
	return l
end
local loreName = loreLabel(UDim2.new(1, -70, 0, 32), UDim2.fromOffset(16, 12), Color3.new(1, 1, 1), FONT, true)
local loreSaga = loreLabel(UDim2.new(1, -32, 0, 22), UDim2.fromOffset(16, 48), GOLD, Enum.Font.GothamBold)
local loreText = loreLabel(UDim2.new(1, -32, 0, 70), UDim2.fromOffset(16, 76), Color3.fromRGB(230, 228, 245), Enum.Font.Gotham)
local loreFact = loreLabel(UDim2.new(1, -32, 0, 50), UDim2.fromOffset(16, 150), Color3.fromRGB(140, 230, 210), Enum.Font.GothamBold)
local loreStats = loreLabel(UDim2.new(1, -32, 0, 22), UDim2.new(0, 16, 1, -34), Color3.fromRGB(200, 200, 215), Enum.Font.GothamBold)
local loreClose = button(lore, "X", UDim2.fromOffset(36, 36), UDim2.new(1, -46, 0, 10), Color3.fromRGB(230, 70, 70))
loreClose.ZIndex = 22
loreClose.Activated:Connect(function() lore.Visible = false end)

local function showLore(f)
	local r = Config.RarityById[f.rarity]
	local info = Lore.Get(f.id)
	loreStroke.Color = r and r.color or Color3.new(1, 1, 1)
	loreName.Text = f.name
	loreName.TextColor3 = r and r.color or Color3.new(1, 1, 1)
	loreSaga.Text = "📜 " .. (info and info.saga or "Unknown saga") .. "   •   " .. f.rarity
	loreText.Text = info and info.text or "No records found in Capsule Corp's database yet..."
	loreFact.Text = info and info.fact and ("💡 " .. info.fact) or ""
	loreStats.Text = ("⚔ Base Power %s   •   ⚡ %s Ki/s"):format(fmt(f.power), fmtKi(f.income))
	lore.Visible = true
end

local entries = {}
local function makeCard(f, order: number)
	local r = Config.RarityById[f.rarity]
	local card = frame(body, UDim2.new(), nil, CARD)
	card.LayoutOrder = order
	corner(card, 12)
	local st = Instance.new("UIStroke")
	st.Color = r and r.color or Color3.new(1, 1, 1)
	st.Thickness = 2
	st.Parent = card

	local countLbl = label(card, "", UDim2.new(0.45, 0, 0.08, 0), UDim2.new(0.04, 0, 0.02, 0), Color3.fromRGB(230, 230, 240))
	countLbl.TextXAlignment = Enum.TextXAlignment.Left
	local rarityLbl = label(card, r and r.id or f.rarity, UDim2.new(0.46, 0, 0.08, 0), UDim2.new(0.5, 0, 0.02, 0), r and r.color or Color3.new(1, 1, 1))
	rarityLbl.TextXAlignment = Enum.TextXAlignment.Right

	local vp, cam = newViewport(card)
	local nameLbl = label(card, "", UDim2.new(0.92, 0, 0.1, 0), UDim2.new(0.04, 0, 0.63, 0), Color3.new(1, 1, 1))

	local chips = {}
	local n = #Config.Variants
	for i, v in ipairs(Config.Variants) do
		local chip = Instance.new("TextLabel")
		chip.Name = v.id
		chip.BackgroundColor3 = BLACK
		chip.Font = FONT
		chip.TextScaled = true
		chip.Text = "?"
		chip.TextColor3 = LOCK_TEXT
		chip.Size = UDim2.new((0.92 - 0.02 * (n - 1)) / n, 0, 0.1, 0)
		chip.Position = UDim2.new(0.04 + (i - 1) * ((0.92 - 0.02 * (n - 1)) / n + 0.02), 0, 0.76, 0)
		chip.Parent = card
		corner(chip, 6)
		chips[v.id] = chip
	end

	local incomeLbl = label(card, "", UDim2.new(0.5, 0, 0.1, 0), UDim2.new(0.46, 0, 0.88, 0), GOLD)
	incomeLbl.TextXAlignment = Enum.TextXAlignment.Right
	incomeLbl.TextScaled = false
	incomeLbl.TextSize = 13
	-- lore: kartın üstündə görünməz düymə (yalnız kəşf edilmiş fighter)
	local hit = Instance.new("TextButton")
	hit.Name = "LoreHit"
	hit.BackgroundTransparency = 1
	hit.Text = ""
	hit.Size = UDim2.fromScale(1, 1)
	hit.ZIndex = 5
	hit.Parent = card
	hit.Activated:Connect(function()
		if unlockCount(f.id) > 0 then showLore(f) end
	end)
	local loreTag = label(card, "📜", UDim2.new(0.12, 0, 0.08, 0), UDim2.new(0.04, 0, 0.88, 0), GOLD)
	loreTag.Name = "LoreTag"

	local e = {
		f = f, card = card, vp = vp, cam = cam, nameLbl = nameLbl, countLbl = countLbl,
		incomeLbl = incomeLbl, chips = chips, model = nil, builtSig = nil, wantSig = nil,
	}
	table.insert(entries, e)
	return e
end

-- Sıra: nadirlik (ucuzdan bahalıya), sonra base Ki/s
local sorted = {}
for _, f in ipairs(Config.Fighters) do table.insert(sorted, f) end
table.sort(sorted, function(a, b)
	local ra = Config.RarityById[a.rarity] and Config.RarityById[a.rarity].order or 0
	local rb = Config.RarityById[b.rarity] and Config.RarityById[b.rarity].order or 0
	if ra ~= rb then return ra < rb end
	return a.income < b.income
end)
for i, f in ipairs(sorted) do makeCard(f, i) end

-- Yeniləmə --------------------------------------------------------------------------
local function refreshEntry(e)
	local f = e.f
	local count = unlockCount(f.id)
	local any = count > 0
	e.countLbl.Text = count .. "/" .. #Config.Variants
	e.nameLbl.Text = any and f.name or "???"
	e.nameLbl.TextColor3 = any and Color3.new(1, 1, 1) or LOCK_TEXT
	e.incomeLbl.Text = any and ("⚡ " .. fmtKi(f.income) .. " Ki/s") or "⚡ ???"
	local tag = e.card:FindFirstChild("LoreTag")
	if tag then tag.Visible = any end
	for _, v in ipairs(Config.Variants) do
		local chip = e.chips[v.id]
		local on = variantUnlocked(f.id, v.id)
		chip.BackgroundColor3 = on and v.color or BLACK
		chip.Text = on and (SHORT[v.id] or v.id) or "?"
		chip.TextColor3 = on and DARK_TEXT or LOCK_TEXT
	end
	e.wantSig = any and "on" or "off"
end

local function buildEntry(e)
	local sig = e.wantSig
	local ok, m = pcall(FighterBuilder.Build, e.f.id, 1, CFrame.new(), "Normal")
	if not ok or not m then
		e.builtSig = sig
		return
	end
	CollectionService:RemoveTag(m, "KFF_Fighter")
	FighterBuilder.Pose(m)
	local info = m:FindFirstChild("Info")
	if info then info:Destroy() end
	if sig == "off" then silhouette(m) end
	if e.model then e.model:Destroy() end
	m.Parent = e.vp
	local cf, sz = m:GetBoundingBox()
	local h = math.max(sz.Y, 4)
	e.cam.CFrame = CFrame.lookAt(cf.Position + Vector3.new(0, h * 0.1, -h * 1.55), cf.Position)
	e.model = m
	e.builtSig = sig
end

local function refreshSummary()
	local fighters, combos = 0, 0
	for _, f in ipairs(Config.Fighters) do
		local c = unlockCount(f.id)
		if c > 0 then fighters += 1 end
		combos += c
	end
	summary.Text = string.format("Fighters: %d/%d   •   Variants: %d/%d",
		fighters, #Config.Fighters, combos, #Config.Fighters * #Config.Variants)
end

-- Modelləri növbə ilə qurur (pəncərə açıqkən, bir-bir, donmamaq üçün)
local pumping = false
local function pump()
	if pumping then return end
	pumping = true
	task.spawn(function()
		while win.Visible do
			local did = false
			for _, e in ipairs(entries) do
				if e.builtSig ~= e.wantSig then
					buildEntry(e)
					did = true
					task.wait(0.03)
					if not win.Visible then break end
				end
			end
			if not did then break end
		end
		pumping = false
	end)
end

local function openWin()
	win.Visible = true
	for _, e in ipairs(entries) do refreshEntry(e) end
	refreshSummary()
	pump()
end

closeBtn.Activated:Connect(function()
	win.Visible = false
end)

task.spawn(function()
	local hud = player.PlayerGui:WaitForChild("KiFighterFarmUI", 30)
	local sideButtons = hud and hud:WaitForChild("SideButtons", 30)
	local indexBtn = sideButtons and sideButtons:WaitForChild("IndexButton", 30)
	if indexBtn then
		indexBtn.Activated:Connect(function()
			if win.Visible then win.Visible = false else openWin() end
		end)
		-- menyuda başqa düymə basılanda Index bağlanır (ClientUI ActiveButton / ActiveSeq qoyur)
		sideButtons:GetAttributeChangedSignal("ActiveSeq"):Connect(function()
			if sideButtons:GetAttribute("ActiveButton") ~= "IndexButton" then win.Visible = false end
		end)
		-- bottom dock (ClientUI) asks to toggle Index: DockOpen = "Index", DockSeq += 1
		sideButtons:GetAttributeChangedSignal("DockSeq"):Connect(function()
			if sideButtons:GetAttribute("DockOpen") ~= "Index" then return end
			if win.Visible then win.Visible = false else openWin() end
		end)
	else
		warn("[IndexUI] IndexButton tapılmadı")
	end
end)

for _, e in ipairs(entries) do refreshEntry(e) end

-- Completion rewards strip: one chip per rarity (progress, CLAIM when complete) --------------
local IndexReward = require(Shared:WaitForChild("IndexRewardConfig"))
local RequestFn = ReplicatedStorage:WaitForChild("Remotes"):WaitForChild("Request")
local UIFx = require(Shared:WaitForChild("UIFx"))
local STRIP_H = 54
body.Position = UDim2.new(0, 12, 0, 96 + STRIP_H + 6)
body.Size = UDim2.new(1, -24, 1, -(108 + STRIP_H + 6))
local strip = Instance.new("Frame")
strip.Name = "Rewards"
strip.BackgroundTransparency = 1
strip.Position = UDim2.new(0, 12, 0, 94)
strip.Size = UDim2.new(1, -24, 0, STRIP_H)
strip.Parent = win
local stripList = Instance.new("UIListLayout")
stripList.FillDirection = Enum.FillDirection.Horizontal
stripList.Padding = UDim.new(0, 6)
stripList.SortOrder = Enum.SortOrder.LayoutOrder
stripList.Parent = strip
local chips = {}
local claimed = {}
for i, r in ipairs(Config.Rarities) do
	local chip = button(strip, "", UDim2.new(1 / #Config.Rarities, -6, 1, 0), nil, Color3.fromRGB(60, 56, 78))
	chip.LayoutOrder = i
	chip.RichText = true
	local face = chip:FindFirstChild("Face")
	local lab = face and face:FindFirstChild("Label")
	if lab then lab.RichText = true end -- ButtonStyle copies RichText only at apply time
	chips[r.id] = { b = chip, r = r }
	chip.MouseButton1Click:Connect(function()
		local ok, res = pcall(RequestFn.InvokeServer, RequestFn, "IndexClaim", r.id)
		if ok and type(res) == "table" and res.ok then
			UIFx.burst(win, r.color, 22, UDim2.new(0, chip.AbsolutePosition.X - win.AbsolutePosition.X + chip.AbsoluteSize.X / 2, 0, 120), 30)
			UIFx.sound("reveal", 1.2)
		end
	end)
end
local function refreshRewards()
	local ready = 0
	for _, c in pairs(chips) do
		local have, total = IndexReward.Progress(Config, c.r.id, state.Discovered, state.DiscoveredVariants)
		local hex = c.r.rainbow and "FF8CF0" or c.r.color:ToHex()
		if claimed[c.r.id] then
			c.b.Text = string.format('<font color="#%s">%s</font>\n✔ Claimed', hex, c.r.id)
			c.b.BackgroundColor3 = Color3.fromRGB(50, 70, 60)
		elseif total > 0 and have >= total then
			ready += 1
			c.b.Text = string.format("%s\n🎁 CLAIM!", c.r.id)
			c.b.BackgroundColor3 = c.r.rainbow and Color3.fromRGB(230, 120, 220) or c.r.color
		else
			c.b.Text = string.format('<font color="#%s">%s</font>\n%d/%d', hex, c.r.id, have, total)
			c.b.BackgroundColor3 = Color3.fromRGB(60, 56, 78)
		end
	end
	-- dock badge in ClientUI
	local hud = player.PlayerGui:FindFirstChild("KiFighterFarmUI")
	local dock = hud and hud:FindFirstChild("BottomDock")
	if dock then dock:SetAttribute("IndexBadge", ready) end
end
win:GetPropertyChangedSignal("Visible"):Connect(function() if win.Visible then refreshRewards() end end)

DataEvent.OnClientEvent:Connect(function(d)
	if type(d) ~= "table" then return end
	if type(d.Discovered) == "table" then state.Discovered = d.Discovered end
	if type(d.DiscoveredVariants) == "table" then state.DiscoveredVariants = d.DiscoveredVariants end
	if type(d.IndexClaimed) == "table" then claimed = d.IndexClaimed end
	refreshRewards()
	for _, e in ipairs(entries) do refreshEntry(e) end
	if win.Visible then
		refreshSummary()
		pump()
	end
end)
