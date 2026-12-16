-- src-managed: Ki Fighter Farm - client UI
-- Kapsul alışı -> "My Capsules" (inventar). Kapsulu boş pad-a qoy -> geri sayım -> fighter reveal.
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local TweenService = game:GetService("TweenService")
local ProximityPromptService = game:GetService("ProximityPromptService")
local MarketplaceService = game:GetService("MarketplaceService")

local player = Players.LocalPlayer
local Shared = ReplicatedStorage:WaitForChild("Shared")
local Config = require(Shared:WaitForChild("GameConfig"))
local CapsuleTimers = require(Shared:WaitForChild("CapsuleTimers"))
local RankConfig = require(Shared:WaitForChild("RankConfig"))
local CapsuleStock = require(Shared:WaitForChild("CapsuleStock"))
local WeaponConfig = require(Shared:WaitForChild("WeaponConfig"))
local TraitConfig = require(Shared:WaitForChild("TraitConfig"))
local ZenkaiConfig = require(Shared:WaitForChild("ZenkaiConfig"))
local ConfirmDialog = require(Shared:WaitForChild("ConfirmDialog"))
local HudColumn = require(Shared:WaitForChild("HudColumn")) -- sol sütun: Menu / Inventory / Extras / Shenron
local FighterBuilder = require(Shared:WaitForChild("FighterBuilder"))
local CollectionService = game:GetService("CollectionService")
local Remotes = ReplicatedStorage:WaitForChild("Remotes")
local RequestFn = Remotes:WaitForChild("Request")
local DataEvent = Remotes:WaitForChild("DataUpdate")
local NotifyEvent = Remotes:WaitForChild("Notify")

local fmt = Config.FormatNumber
local CUR = Config.CurrencyName

local state = { Coins = 0, Income = 0, Inventory = {}, Placed = {}, Capsules = {}, Eggs = {}, Owned = {}, MaxInventory = Config.MaxInventory }
local busy = false

-- UI helpers ----------------------------------------------------------------
local FONT = Enum.Font.FredokaOne
local DARK = Color3.fromRGB(28, 26, 40)
local PANEL = Color3.fromRGB(40, 37, 58)

local function corner(parent, r)
	local c = Instance.new("UICorner"); c.CornerRadius = UDim.new(0, r or 12); c.Parent = parent
	return c
end
local function stroke(parent, color, t)
	local s = Instance.new("UIStroke"); s.Color = color or Color3.new(0, 0, 0); s.Thickness = t or 2
	s.ApplyStrokeMode = Enum.ApplyStrokeMode.Border; s.Parent = parent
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
local ButtonStyle = require(Shared:WaitForChild("ButtonStyle"))
local PanelStyle = require(Shared:WaitForChild("PanelStyle"))
local UIFx = require(Shared:WaitForChild("UIFx"))
-- cards cascade in when a window opens (reuses the card's own UIScale so hover still works)
local function cascade(body)
	local items = {}
	for _, c in ipairs(body:GetChildren()) do
		if c:IsA("GuiObject") and c.Visible then table.insert(items, c) end
	end
	table.sort(items, function(a, b) return a.LayoutOrder < b.LayoutOrder end)
	for i, c in ipairs(items) do
		if i > 18 then break end
		local sc = c:FindFirstChildOfClass("UIScale")
		if not sc then sc = Instance.new("UIScale"); sc.Name = "HoverScale"; sc.Parent = c end
		sc.Scale = 0.55
		TweenService:Create(sc, TweenInfo.new(0.32, Enum.EasingStyle.Back, Enum.EasingDirection.Out, 0, false, 0.06 + i * 0.03), { Scale = 1 }):Play()
	end
end
local function button(parent, text, size, pos, color)
	local b = Instance.new("TextButton")
	b.AutoButtonColor = true; b.Font = FONT; b.TextScaled = true
	b.Text = text; b.Size = size; b.Position = pos or UDim2.new()
	b.BackgroundColor3 = color or Color3.fromRGB(80, 170, 255)
	b.TextColor3 = Color3.new(1, 1, 1)
	b.Parent = parent
	ButtonStyle.apply(b, b.BackgroundColor3)
	local pad = Instance.new("UIPadding")
	pad.PaddingTop = UDim.new(0, 4); pad.PaddingBottom = UDim.new(0, 4)
	pad.PaddingLeft = UDim.new(0, 6); pad.PaddingRight = UDim.new(0, 6)
	pad.Parent = b
	return b
end

local function formatTime(seconds: number): string
	local s = math.max(0, math.ceil(seconds))
	return string.format("%d:%02d", s // 60, s % 60)
end

local gui = Instance.new("ScreenGui")
gui.Name = "KiFighterFarmUI"
gui.ResetOnSpawn = false
gui.IgnoreGuiInset = false
gui.ZIndexBehavior = Enum.ZIndexBehavior.Sibling
gui.Parent = player:WaitForChild("PlayerGui")

-- Top bar -------------------------------------------------------------------
local top = Instance.new("Frame")
top.Name = "TopBar"
-- pul ekranın sol aşağısındadır (referans kimi)
top.AnchorPoint = Vector2.new(0, 1)
top.Position = UDim2.new(0, 12, 1, -12) -- sol aşağı künc (düymələrin üstü ilə toqquşmasın)
top.Size = UDim2.new(0, 300, 0, 80)
top.BackgroundTransparency = 1 -- panelsiz, referans kimi
top.Parent = gui
-- gold Ki coin badge
local coin = Instance.new("Frame")
coin.Name = "Coin"
coin.AnchorPoint = Vector2.new(0, 0.5)
coin.Position = UDim2.new(0, 10, 0.5, 0)
coin.Size = UDim2.fromOffset(80, 56)
coin.BackgroundTransparency = 1 -- yaşıl fon yoxdur, yalnız enerji topu
coin.Parent = top
-- Ki enerji topu: parlayan halo + gradient kürə
local halo = Instance.new("Frame")
halo.Name = "KiHalo"
halo.AnchorPoint = Vector2.new(0.5, 0.5)
halo.Position = UDim2.fromScale(0.5, 0.5)
halo.Size = UDim2.fromOffset(50, 50)
halo.BackgroundColor3 = Color3.fromRGB(255, 150, 40)
halo.BackgroundTransparency = 0.6
halo.Parent = coin
local haloCorner = Instance.new("UICorner")
haloCorner.CornerRadius = UDim.new(1, 0)
haloCorner.Parent = halo
local orb = Instance.new("Frame")
orb.Name = "KiOrb"
orb.AnchorPoint = Vector2.new(0.5, 0.5)
orb.Position = UDim2.fromScale(0.5, 0.5)
orb.Size = UDim2.fromOffset(38, 38)
orb.BackgroundColor3 = Color3.fromRGB(255, 255, 255)
orb.Parent = coin
local orbCorner = Instance.new("UICorner")
orbCorner.CornerRadius = UDim.new(1, 0)
orbCorner.Parent = orb
local orbGrad = Instance.new("UIGradient")
orbGrad.Color = ColorSequence.new(Color3.fromRGB(255, 240, 200), Color3.fromRGB(255, 110, 15))
orbGrad.Rotation = 60
orbGrad.Parent = orb
local orbStroke = Instance.new("UIStroke")
orbStroke.Color = Color3.fromRGB(255, 200, 120)
orbStroke.Thickness = 2
orbStroke.Parent = orb
-- animasiya: halo nəfəs alır, top yellənir və fırlanır
halo.Size = UDim2.fromOffset(50, 50)
TweenService:Create(halo, TweenInfo.new(0.9, Enum.EasingStyle.Sine, Enum.EasingDirection.InOut, -1, true),
	{ Size = UDim2.fromOffset(62, 62), BackgroundTransparency = 0.85 }):Play()
TweenService:Create(orb, TweenInfo.new(1.4, Enum.EasingStyle.Sine, Enum.EasingDirection.InOut, -1, true),
	{ Position = UDim2.new(0.5, 0, 0.5, -2) }):Play()
TweenService:Create(orbGrad, TweenInfo.new(3, Enum.EasingStyle.Linear, Enum.EasingDirection.In, -1),
	{ Rotation = 420 }):Play()
coin.Name = "KiCounter" -- KiOrbs buraya uçur
local coinsLabel = label(top, "0 " .. CUR, UDim2.new(1, -100, 0.6, 0), UDim2.new(0, 96, 0.02, 0), Color3.fromRGB(255, 255, 255))
coinsLabel.TextXAlignment = Enum.TextXAlignment.Left
local incomeLabel = label(top, "+0 " .. CUR .. "/s", UDim2.new(1, -100, 0.3, 0), UDim2.new(0, 96, 0.66, 0), Color3.fromRGB(140, 255, 150))
incomeLabel.TextXAlignment = Enum.TextXAlignment.Left
-- Ki rolls smoothly to its new value; the coin wiggles; big jumps float a "+X" / "-X"
local setCoins = UIFx.counter(coinsLabel, function(v) return fmt(math.floor(v + 0.5)) .. " " .. CUR end, 0.75)
local lastCoins: number? = nil
local function showCoins(value, income)
	if lastCoins and value ~= lastCoins then
		coin.Rotation = -14
		TweenService:Create(coin, TweenInfo.new(0.35, Enum.EasingStyle.Back, Enum.EasingDirection.Out), { Rotation = 0 }):Play()
		local diff = value - lastCoins
		local passive = math.max(income or 0, 1) * 2.5
		if diff > passive then
			UIFx.floatText(top, "+" .. fmt(diff), Color3.fromRGB(255, 225, 90), UDim2.new(0, 96, 0.3, 0))
			UIFx.punch(coinsLabel, 0.15)
		elseif diff < 0 then
			UIFx.floatText(top, "-" .. fmt(-diff), Color3.fromRGB(255, 110, 110), UDim2.new(0, 96, 0.3, 0))
		end
	end
	lastCoins = value
	setCoins(value)
end

-- Side buttons --------------------------------------------------------------
local side = Instance.new("Frame")
side.Name = "SideButtons"
side.BackgroundTransparency = 1
side.AnchorPoint = Vector2.new(0, 0.5)
side.Position = UDim2.new(0, 10, 0.5, 0)
side.Size = UDim2.new(0, 202, 0, 308)
side.Parent = gui
-- 2 sütunlu kompakt plitələr (ikon üstdə, ad altda)
local layout = Instance.new("UIGridLayout")
layout.CellSize = UDim2.fromOffset(96, 96)
layout.CellPadding = UDim2.fromOffset(10, 10)
layout.SortOrder = Enum.SortOrder.LayoutOrder
layout.Parent = side
local shopBtn = button(side, "🎁\nCapsules", UDim2.fromOffset(96, 96), nil, Color3.fromRGB(255, 160, 40))
local capBtn = button(side, "🎒\nMy Capsules", UDim2.fromOffset(96, 96), nil, Color3.fromRGB(255, 120, 200))
capBtn.Visible = false -- kapsullar artıq Backpack-də Tool kimi (HeldPlace.client.lua)
local invBtn = button(side, "🥋\nFighters", UDim2.fromOffset(96, 96), nil, Color3.fromRGB(80, 170, 255))

local indexBtn = button(side, "📖\nIndex", UDim2.fromOffset(96, 96), nil, Color3.fromRGB(70, 200, 170))
indexBtn.Name = "IndexButton" -- IndexUI.client.lua bu düyməyə qoşulur
local upgBtn = button(side, "⬆\nUpgrades", UDim2.fromOffset(96, 96), nil, Color3.fromRGB(60, 160, 230))
ButtonStyle.addShine(upgBtn)
-- Infinity Tower (TowerUI.client.lua bu düyməyə adı ilə qoşulur)
local towerBtn = button(side, "🥋\nBudokai", UDim2.fromOffset(96, 96), nil, Color3.fromRGB(230, 70, 90))
towerBtn.Name = "TowerButton"
-- Passes: Daily-nin yanında (4-cü sətir, sağ sütun)
local passBtn = button(side, "💎\nPasses", UDim2.fromOffset(96, 96), nil, Color3.fromRGB(0, 200, 120))
passBtn.Name = "PassesButton"
ButtonStyle.addShine(passBtn)
passBtn.LayoutOrder = 8
local equipBestBtn = button(side, "⭐\nEquip Best", UDim2.fromOffset(96, 96), nil, Color3.fromRGB(255, 200, 60))
equipBestBtn.Name = "EquipBestButton"
equipBestBtn.LayoutOrder = 9
ButtonStyle.addShine(towerBtn)
side.Size = UDim2.new(0, 202, 0, 308)
for _, mb in ipairs({ shopBtn, capBtn, invBtn, indexBtn }) do
	ButtonStyle.addShine(mb)
end
-- sıra: Index 3-cüdür (Passes silinib). Skill Tree (ZenkaiUI) 4-cüdür.
shopBtn.LayoutOrder = 1
invBtn.LayoutOrder = 2
indexBtn.LayoutOrder = 3
upgBtn.LayoutOrder = 5
towerBtn.LayoutOrder = 6
capBtn.LayoutOrder = 7

-- Menu düyməsi (çanta): yan panel gizlidir, 🎒 və ya E ilə açılır/bağlanır --------------
local MENU_SIZE = 84
side.Position = UDim2.new(0, 10 + MENU_SIZE + 10, 0.5, 0)
side.Visible = false
local menuBtn = button(gui, "☰\nMenu", UDim2.fromOffset(MENU_SIZE, MENU_SIZE), UDim2.new(0, 10, 0.5, 0), Color3.fromRGB(150, 95, 60))
menuBtn.Name = "MenuButton"
HudColumn.Bind(menuBtn, 1)
ButtonStyle.addShine(menuBtn)
-- sağ alt küncdə "E" nişanı (yalnız klaviatura varsa)
local keyBadge = Instance.new("TextLabel")
keyBadge.Name = "KeyBadge"
keyBadge.AnchorPoint = Vector2.new(0.5, 0.5)
keyBadge.Position = UDim2.new(1, -6, 1, -6)
keyBadge.Size = UDim2.fromOffset(30, 30)
keyBadge.BackgroundColor3 = Color3.fromRGB(30, 28, 44)
keyBadge.Font = FONT
keyBadge.TextScaled = true
keyBadge.Text = "M"
keyBadge.TextColor3 = Color3.new(1, 1, 1)
keyBadge.ZIndex = menuBtn.ZIndex + 5
keyBadge.Visible = game:GetService("UserInputService").KeyboardEnabled
keyBadge.Parent = menuBtn
corner(keyBadge, 8)
stroke(keyBadge, Color3.fromRGB(255, 255, 255), 2)

-- Yan panel ekrana sığsın: Admin düyməsinin altı (AdminButton: 0.14H+56, h42) ilə
-- sol-alt düymə sırasının üstü (ExtrasUI row: 1,-168, h60) arasındakı zolağa kiçildilir.
local sideScale = Instance.new("UIScale")
sideScale.Parent = side
local sideFitSize: UDim2? = nil
-- Alçaq ekranda (telefon) sütun sayı artırılır (2..5) ki, sıra azalsın və düymələr çox kiçilməsin.
local function fitSide()
	-- gui-nin öz UIScale-i (Studio MobileUIScale) varsa offset vahidinə çevir
	local gs = gui:FindFirstChildOfClass("UIScale")
	local k = (gs and gs.Scale > 0) and gs.Scale or 1
	local W, H = gui.AbsoluteSize.X / k, gui.AbsoluteSize.Y / k
	if H <= 0 then return end
	local n = 0
	for _, c in ipairs(side:GetChildren()) do
		if c:IsA("GuiButton") and c.Visible then n += 1 end
	end
	n = math.max(n, 1)
	-- yuxarı-sol boşdur; Admin düyməsi (x 12..152) varsa panel onun sağından başlayır ki, üst-üstə düşməsin
	-- sol sütunun (HudColumn) sağında, Roblox topbar-ının altı ilə Ki yazısının üstü arasında
	local colScale, _, colTop, colBottom = HudColumn.Layout(gui)
	local x = HudColumn.Right(colScale)
	local top = colTop
	-- Admin düyməsi (AdminButton) sütunun sağında yuxarıdadır: panel onun altından başlayır
	local adm = player.PlayerGui:FindFirstChild("AdminPanelButton", true)
	if adm and adm:IsA("GuiObject") and adm.Visible then top += 42 + 8 end
	local bottom = colBottom
	local band = math.max(bottom - top, 120)
	local bestS, bestCols, bestH = -1, 2, 0
	for cols = 2, 5 do
		local rows = math.ceil(n / cols)
		local w = cols * 96 + (cols - 1) * 10
		local h = rows * 96 + (rows - 1) * 10
		local s = math.min(1, band / h, (W - x - 10) / w)
		if s > bestS + 0.05 then bestS, bestCols, bestH = s, cols, h end
		if s >= 1 then break end
	end
	local s = math.clamp(bestS, 0.35, 1)
	sideScale.Scale = s
	side.AnchorPoint = Vector2.new(0, 0)
	sideFitSize = UDim2.fromOffset(bestCols * 96 + (bestCols - 1) * 10, bestH)
	side.Size = sideFitSize
	-- panel Menu düyməsinin hündürlüyündən başlayır (yuxarıda asılı qalmasın); yer çatmasa yuxarı sürüşür
	local menuTop = (menuBtn.AbsolutePosition.Y - gui.AbsolutePosition.Y) / k
	local y = math.clamp(menuTop, top, math.max(top, bottom - bestH * s))
	side.Position = UDim2.new(0, x, 0, y)
end
gui:GetPropertyChangedSignal("AbsoluteSize"):Connect(fitSide)
game:GetService("GuiService"):GetPropertyChangedSignal("TopbarInset"):Connect(fitSide)
-- başqa skriptlər (DailyUI və s.) ölçünü 2 sütuna qaytaranda yenidən sığdır
side:GetPropertyChangedSignal("Size"):Connect(function()
	if side.Size ~= sideFitSize then task.defer(fitSide) end
end)
side.ChildAdded:Connect(function() task.defer(fitSide) end)
side.ChildRemoved:Connect(function() task.defer(fitSide) end)
task.defer(fitSide)

local function setMenu(open: boolean)
	if open then fitSide() end
	side.Visible = open
	menuBtn.BackgroundColor3 = open and Color3.fromRGB(200, 130, 80) or Color3.fromRGB(150, 95, 60)
end
menuBtn.MouseButton1Click:Connect(function() setMenu(not side.Visible) end)
-- paneldəki istənilən düymə (başqa skriptlərin əlavə etdikləri də) basılanda panel bağlanır
-- Bir anda bir pəncərə: düymə basılanda SideButtons atributları dəyişir (ActiveButton = düymənin adı, ActiveSeq += 1).
-- Hər pəncərə skripti (bu skript, IndexUI, TowerUI, ZenkaiUI ...) başqa düymə basılanda öz pəncərəsini bağlayır.
local function hookSideButton(b: Instance)
	if b:IsA("GuiButton") then
		b.MouseButton1Click:Connect(function()
			side:SetAttribute("ActiveButton", b.Name)
			side:SetAttribute("ActiveSeq", (side:GetAttribute("ActiveSeq") or 0) + 1)
			setMenu(false)
		end)
	end
end
for _, b in ipairs(side:GetChildren()) do hookSideButton(b) end
side.ChildAdded:Connect(hookSideButton)

-- M: menyu açılır/bağlanır (E indi Inventory-dir: InventoryUI.client.lua)
game:GetService("UserInputService").InputBegan:Connect(function(input, processed)
	if processed or input.KeyCode ~= Enum.KeyCode.M then return end
	setMenu(not side.Visible)
end)

-- Generic window ------------------------------------------------------------
local function makeWindow(title, accent)
	local w = Instance.new("Frame")
	w.AnchorPoint = Vector2.new(0.5, 0.5)
	w.Position = UDim2.fromScale(0.5, 0.53)
	w.Size = UDim2.new(0.6, 0, 0.7, 0)
	w.BackgroundColor3 = PANEL
	w.Visible = false
	w.Parent = gui
	local c = Instance.new("UISizeConstraint"); c.MinSize = Vector2.new(320, 260); c.MaxSize = Vector2.new(820, 560); c.Parent = w
	local WINDOW_ICONS = { ["Capsule Shop"] = "🎁", ["My Capsules"] = "🎒", ["Your Fighters"] = "🥋", ["Game Passes"] = "💎" }
	local header = PanelStyle.window(w, accent, title, WINDOW_ICONS[title])
	PanelStyle.shadow(w, 10, 0.5)
	local close = button(header, "X", UDim2.new(0, 42, 0, 40), UDim2.new(1, -48, 0, 4), Color3.fromRGB(230, 70, 70))
	close.MouseButton1Click:Connect(function() w.Visible = false end)
	local body = Instance.new("ScrollingFrame")
	body.Name = "Body"
	body.BackgroundTransparency = 1
	body.BorderSizePixel = 0
	body.Position = UDim2.new(0, 12, 0, 68)
	body.Size = UDim2.new(1, -24, 1, -80)
	body.ScrollBarImageColor3 = accent
	body.ScrollBarThickness = 8
	body.AutomaticCanvasSize = Enum.AutomaticSize.Y
	body.CanvasSize = UDim2.new()
	body.Parent = w
	local grid = Instance.new("UIGridLayout")
	grid.CellPadding = UDim2.fromOffset(10, 10)
	grid.SortOrder = Enum.SortOrder.LayoutOrder
	grid.Parent = body
	w:GetPropertyChangedSignal("Visible"):Connect(function()
		if w.Visible then task.defer(cascade, body) end
	end)
	return w, body, grid
end

local shopWin, shopBody, shopGrid = makeWindow("Capsule Shop", Color3.fromRGB(255, 180, 60))
shopGrid.CellSize = UDim2.new(0.5, -8, 0, 186)
local capWin, capBody, capGrid = makeWindow("My Capsules", Color3.fromRGB(255, 120, 200))
capGrid.CellSize = UDim2.new(0.5, -8, 0, 150)
local invWin, invBody, invGrid = makeWindow("Your Fighters", Color3.fromRGB(90, 170, 255))
invGrid.CellSize = UDim2.new(0.333, -8, 0, 296)

local RAINBOW = ColorSequence.new({
	ColorSequenceKeypoint.new(0, Color3.fromRGB(255, 90, 90)), ColorSequenceKeypoint.new(0.25, Color3.fromRGB(255, 220, 80)),
	ColorSequenceKeypoint.new(0.5, Color3.fromRGB(90, 255, 140)), ColorSequenceKeypoint.new(0.75, Color3.fromRGB(90, 170, 255)),
	ColorSequenceKeypoint.new(1, Color3.fromRGB(220, 110, 255)),
})
-- colours a label by rarity; Secret gets an animated-looking rainbow gradient
local function paintRarity(lbl, rarity)
	lbl.TextColor3 = rarity.color
	local g = lbl:FindFirstChild("Rainbow")
	if rarity.rainbow and not g then
		g = Instance.new("UIGradient"); g.Name = "Rainbow"; g.Color = RAINBOW; g.Parent = lbl
	elseif not rarity.rainbow and g then
		g:Destroy()
	end
end

local passWin, passBody, passGrid = makeWindow("Game Passes", Color3.fromRGB(0, 200, 120))
passGrid.CellSize = UDim2.new(0.5, -8, 0, 150)

-- Upgrades window ---------------------------------------------------------------
local upgWin, upgBody, upgGrid = makeWindow("Upgrades", Color3.fromRGB(80, 180, 255))
upgGrid.CellSize = UDim2.new(1, -8, 0, 124)
local upgCards = {}
for i, u in ipairs(Config.Upgrades) do
	local card = Instance.new("Frame")
	card.LayoutOrder = i
	card.Parent = upgBody
	PanelStyle.card(card, u.color, 3)
	PanelStyle.hoverLift(card)
	local icon = Instance.new("Frame")
	icon.Size = UDim2.fromOffset(76, 76)
	icon.Position = UDim2.fromOffset(16, 24)
	icon.Parent = card
	PanelStyle.badge(icon, u.color, u.icon)
	local title = label(card, u.name, UDim2.new(1, -310, 0, 34), UDim2.fromOffset(106, 14), u.color)
	title.TextXAlignment = Enum.TextXAlignment.Left
	local desc = label(card, u.desc, UDim2.new(1, -310, 0, 24), UDim2.fromOffset(106, 52), Color3.fromRGB(220, 220, 235))
	desc.TextXAlignment = Enum.TextXAlignment.Left
	local lvl = label(card, "", UDim2.new(1, -310, 0, 28), UDim2.fromOffset(106, 82), Color3.fromRGB(255, 230, 120))
	lvl.TextXAlignment = Enum.TextXAlignment.Left
	local buy = button(card, "Upgrade", UDim2.new(0, 186, 0, 60), UDim2.new(1, -202, 0.5, -30), u.color)
	upgCards[u.key] = { lvl = lvl, buy = buy, upgrade = u }
end
local function refreshUpgrades()
	local ups = state.Upgrades or {}
	for _, u in ipairs(Config.Upgrades) do
		local cardInfo = upgCards[u.key]
		local level = ups[u.key] or 0
		local cost = Config.UpgradeCost(u.key, level)
		local function pct(v) return "+" .. math.floor(v * 100 + 0.5) .. "%" end
		if u.unlock then
			cardInfo.lvl.Text = level > 0 and "✅ UNLOCKED  •  Press T to use" or "🔒 Locked  •  Opens with T"
		else
			cardInfo.lvl.Text = string.format("Level %d/%d   %s", level, u.max, pct(u.per * level)) .. (cost and ("  >  " .. pct(u.per * (level + 1))) or "  (MAX)")
		end
		if cost then
			cardInfo.buy.Text = "⬆ " .. fmt(cost) .. " " .. CUR
			cardInfo.buy.BackgroundColor3 = (state.Coins >= cost) and u.color or Color3.fromRGB(90, 90, 100)
		else
			cardInfo.buy.Text = u.unlock and "OWNED" or "MAX"
			cardInfo.buy.BackgroundColor3 = Color3.fromRGB(90, 90, 100)
		end
	end
end

-- Rankings window (çərçivə; məzmunu aşağıda qurulur) -----------------------
local rankWin, rankBody = makeWindow("Rankings", Color3.fromRGB(200, 90, 255))
rankBody.Visible = false
rankWin.Size = UDim2.fromOffset(880, 570)
do
	local sc = rankWin:FindFirstChildOfClass("UISizeConstraint")
	if sc then sc:Destroy() end
end
local rankScale = Instance.new("UIScale")
rankScale.Parent = rankWin
local function fitRankWin()
	local cam = workspace.CurrentCamera
	if cam then
		local vp = cam.ViewportSize
		rankScale.Scale = math.clamp(math.min(vp.X / 940, vp.Y / 640), 0.4, 1)
	end
end
fitRankWin()
workspace.CurrentCamera:GetPropertyChangedSignal("ViewportSize"):Connect(fitRankWin)

local function toggle(win)
	local show = not win.Visible
	rankWin.Visible = false
	shopWin.Visible = false
	capWin.Visible = false
	invWin.Visible = false
	passWin.Visible = false
	upgWin.Visible = false
	win.Visible = show
end
-- başqa skriptin düyməsi (Index, Tower, Skill Tree, Daily ...) basılanda bu skriptin pəncərələri bağlanır
shopBtn.Name, capBtn.Name, invBtn.Name, upgBtn.Name = "CapsulesButton", "MyCapsulesButton", "FightersButton", "UpgradesButton"
local OWN_BUTTONS = { CapsulesButton = true, MyCapsulesButton = true, FightersButton = true, UpgradesButton = true, PassesButton = true }
side:GetAttributeChangedSignal("ActiveSeq"):Connect(function()
	if OWN_BUTTONS[side:GetAttribute("ActiveButton") or ""] then return end
	for _, w in ipairs({ rankWin, shopWin, capWin, invWin, passWin, upgWin }) do w.Visible = false end
end)
upgBtn.MouseButton1Click:Connect(function() toggle(upgWin) end)
passBtn.MouseButton1Click:Connect(function() toggle(passWin) end)
shopBtn.MouseButton1Click:Connect(function() toggle(shopWin) end)
capBtn.MouseButton1Click:Connect(function() toggle(capWin) end)
invBtn.MouseButton1Click:Connect(function() toggle(invWin) end)

ProximityPromptService.PromptTriggered:Connect(function(prompt)
	-- Cube Shrine and the capsule stalls on the ring / sky islands
	if prompt.Name == "OpenShop" then
		shopWin.Visible = false
		toggle(shopWin)
	-- Training Dojo (upgrade) and Merchant (sell) both use the Fighters window
	elseif prompt.Name == "OpenFighters" then
		invWin.Visible = false
		toggle(invWin)
	elseif prompt.Name == "OpenUpgrades" then
		upgWin.Visible = false
		toggle(upgWin)
	elseif prompt.Name == "OpenPasses" then
		passWin.Visible = false
		toggle(passWin)
	elseif prompt.Name == "OpenRankings" then
		rankWin.Visible = false
		toggle(rankWin)
	end
end)

-- Toasts --------------------------------------------------------------------
local toastHolder = Instance.new("Frame")
toastHolder.BackgroundTransparency = 1
toastHolder.AnchorPoint = Vector2.new(0.5, 1)
toastHolder.Position = UDim2.new(0.5, 0, 1, -20)
toastHolder.Size = UDim2.new(0, 460, 0, 200)
toastHolder.Parent = gui
local tl = Instance.new("UIListLayout"); tl.VerticalAlignment = Enum.VerticalAlignment.Bottom
tl.HorizontalAlignment = Enum.HorizontalAlignment.Center; tl.Padding = UDim.new(0, 6); tl.Parent = toastHolder

local TOAST_COLORS = {
	info = Color3.fromRGB(60, 120, 220),
	success = Color3.fromRGB(60, 170, 90),
	error = Color3.fromRGB(210, 60, 60),
}
local TOAST_ICONS = { info = "ℹ", success = "✔", error = "✖" }
-- eyni anda ən çox 2 bildiriş: yeni gələndə ən köhnəsi silinir
local MAX_TOASTS = 2
local toastQueue = {}
local function toast(text, kind)
	local col = TOAST_COLORS[kind] or TOAST_COLORS.info
	while #toastQueue >= MAX_TOASTS do
		local old = table.remove(toastQueue, 1)
		if old then old:Destroy() end
	end
	local f = Instance.new("Frame")
	f.Size = UDim2.new(1, 0, 0, 46)
	f.Parent = toastHolder
	table.insert(toastQueue, f)
	PanelStyle.panel(f, col, 12)
	local bar = Instance.new("Frame")
	bar.Size = UDim2.new(0, 40, 1, -10); bar.Position = UDim2.fromOffset(5, 5)
	bar.BackgroundColor3 = col; bar.BorderSizePixel = 0; bar.Parent = f
	PanelStyle.corner(bar, 9)
	local icon = label(bar, TOAST_ICONS[kind] or "ℹ", UDim2.new(1, -8, 1, -8), UDim2.fromOffset(4, 4))
	local l = label(f, text, UDim2.new(1, -62, 1, -12), UDim2.fromOffset(54, 6))
	l.TextXAlignment = Enum.TextXAlignment.Left
	local sc = Instance.new("UIScale"); sc.Scale = 0.7; sc.Parent = f
	TweenService:Create(sc, TweenInfo.new(0.25, Enum.EasingStyle.Back, Enum.EasingDirection.Out), { Scale = 1 }):Play()
	-- time-left bar along the bottom
	local timer = Instance.new("Frame")
	timer.AnchorPoint = Vector2.new(0, 1)
	timer.Position = UDim2.new(0, 10, 1, -3)
	timer.Size = UDim2.new(1, -20, 0, 3)
	timer.BackgroundColor3 = PanelStyle.lighter(col, 0.35)
	timer.BorderSizePixel = 0
	timer.Parent = f
	PanelStyle.corner(timer, 2)
	TweenService:Create(timer, TweenInfo.new(3.2, Enum.EasingStyle.Linear), { Size = UDim2.new(0, 0, 0, 3) }):Play()
	if kind == "error" then
		-- error: quick side-to-side shake + low buzz
		UIFx.sound("error")
		task.spawn(function()
			for _, dx in ipairs({ 10, -9, 7, -5, 3, 0 }) do
				if not f.Parent then break end
				bar.Position = UDim2.fromOffset(5 + dx, 5)
				l.Position = UDim2.fromOffset(54 + dx, 6)
				task.wait(0.035)
			end
		end)
	end
	task.delay(3.2, function()
		TweenService:Create(sc, TweenInfo.new(0.3, Enum.EasingStyle.Quad, Enum.EasingDirection.In), { Scale = 0.6 }):Play()
		TweenService:Create(f, TweenInfo.new(0.3), { BackgroundTransparency = 1 }):Play()
		TweenService:Create(l, TweenInfo.new(0.3), { TextTransparency = 1, TextStrokeTransparency = 1 }):Play()
		TweenService:Create(bar, TweenInfo.new(0.3), { BackgroundTransparency = 1 }):Play()
		TweenService:Create(icon, TweenInfo.new(0.3), { TextTransparency = 1 }):Play()
		local st = f:FindFirstChildOfClass("UIStroke"); if st then TweenService:Create(st, TweenInfo.new(0.3), { Transparency = 1 }):Play() end
		task.wait(0.32)
		f:Destroy()
	end)
end
NotifyEvent.OnClientEvent:Connect(toast)

local function request(action, ...)
	if busy then return nil end
	busy = true
	local ok, result = pcall(function(...) return RequestFn:InvokeServer(action, ...) end, ...)
	busy = false
	if not ok or type(result) ~= "table" then
		toast("Connection problem, try again", "error")
		return nil
	end
	-- "Slow down!" sürətli klikdə tez-tez gəlir; onu göstərmirik
	if not result.ok and not result.confirm and result.msg and result.msg ~= "Slow down!" then toast(result.msg, "error") end
	return result
end

-- ⭐ Equip Best: ən yaxşı fighterləri (Ki/s × Power) pad-lara avtomatik taxır
equipBestBtn.MouseButton1Click:Connect(function()
	local res = request("PlaceBest")
	if res and res.ok then toast("Best fighters equipped!", "success") end
end)

-- Hatch reveal animation ----------------------------------------------------
local overlay = Instance.new("Frame")
overlay.Size = UDim2.fromScale(1, 1)
overlay.BackgroundColor3 = Color3.new(0, 0, 0)
overlay.BackgroundTransparency = 0.35
overlay.Visible = false
overlay.ZIndex = 50
overlay.Parent = gui
local revealCard = Instance.new("Frame")
revealCard.AnchorPoint = Vector2.new(0.5, 0.5)
revealCard.Position = UDim2.fromScale(0.5, 0.5)
revealCard.Size = UDim2.fromOffset(380, 260)
revealCard.BackgroundColor3 = PANEL
revealCard.ZIndex = 51
revealCard.Parent = overlay
corner(revealCard, 18)
local revealStroke = stroke(revealCard, Color3.new(1, 1, 1), 5)
PanelStyle.gradient(revealCard, Color3.fromRGB(70, 56, 110), Color3.fromRGB(24, 20, 38))
-- spinning light rays behind the reveal card, tinted with the rarity colour
local rays = Instance.new("Frame")
rays.Name = "Rays"
rays.AnchorPoint = Vector2.new(0.5, 0.5)
rays.Position = UDim2.fromScale(0.5, 0.5)
rays.Size = UDim2.fromOffset(760, 760)
rays.BackgroundTransparency = 1
rays.ZIndex = 50
rays.Parent = overlay
for i = 0, 11 do
	local ray = Instance.new("Frame")
	ray.AnchorPoint = Vector2.new(0.5, 0.5)
	ray.Position = UDim2.fromScale(0.5, 0.5)
	ray.Size = UDim2.new(0, 46, 1, 0)
	ray.Rotation = i * 15
	ray.BackgroundColor3 = Color3.new(1, 1, 1)
	ray.BorderSizePixel = 0
	ray.ZIndex = 50
	ray.Parent = rays
	local g = Instance.new("UIGradient")
	g.Rotation = 90
	g.Transparency = NumberSequence.new({ NumberSequenceKeypoint.new(0, 1), NumberSequenceKeypoint.new(0.5, 0.55), NumberSequenceKeypoint.new(1, 1) })
	g.Parent = ray
end
task.spawn(function()
	while true do
		if overlay.Visible then
			rays.Rotation = (rays.Rotation + 0.6) % 360
			local col = revealStroke.Color
			for _, ray in ipairs(rays:GetChildren()) do ray.BackgroundColor3 = col end
		end
		task.wait(1 / 60)
	end
end)
PanelStyle.popIn(revealCard, 0.6)
local revealRarity = label(revealCard, "", UDim2.new(1, -20, 0, 36), UDim2.fromOffset(10, 12))
local revealName = label(revealCard, "", UDim2.new(1, -20, 0, 58), UDim2.fromOffset(10, 52))
local revealVariant = label(revealCard, "", UDim2.new(1, -20, 0, 28), UDim2.fromOffset(10, 114))
local revealInfo = label(revealCard, "", UDim2.new(1, -20, 0, 30), UDim2.fromOffset(10, 148), Color3.fromRGB(255, 230, 90))
local revealHint = label(revealCard, "", UDim2.new(1, -20, 0, 24), UDim2.fromOffset(10, 200), Color3.fromRGB(200, 200, 220))
local newBadge = label(revealCard, "NEW!", UDim2.fromOffset(90, 34), UDim2.new(1, -70, 0, -14), Color3.fromRGB(255, 255, 255))
newBadge.BackgroundTransparency = 0
newBadge.BackgroundColor3 = Color3.fromRGB(230, 50, 80)
newBadge.Rotation = 12
corner(newBadge, 8)
newBadge.Visible = false
UIFx.pulse(newBadge, 0.12, 0.4)
for _, d in ipairs(revealCard:GetDescendants()) do if d:IsA("GuiObject") then d.ZIndex = 52 end end
local flash = Instance.new("Frame")
flash.Size = UDim2.fromScale(1, 1)
flash.BackgroundColor3 = Color3.new(1, 1, 1)
flash.BackgroundTransparency = 1
flash.ZIndex = 60
flash.Parent = overlay

local function playReveal(cube, result)
	local fighter = Config.FighterById[result.fighterId]
	local rarity = Config.RarityById[fighter.rarity]
	local variant = Config.VariantById[result.variant or "Normal"]
	overlay.BackgroundTransparency = 1
	overlay.Visible = true
	TweenService:Create(overlay, TweenInfo.new(0.25), { BackgroundTransparency = 0.35 }):Play()
	for _, ray in ipairs(rays:GetChildren()) do ray.BackgroundTransparency = 0 end
	rays.Size = UDim2.fromOffset(500, 500)
	TweenService:Create(rays, TweenInfo.new(0.6, Enum.EasingStyle.Quart), { Size = UDim2.fromOffset(760, 760) }):Play()
	local popIn = revealCard:FindFirstChild("PopScale")
	if popIn then
		popIn.Scale = 0.6
		TweenService:Create(popIn, TweenInfo.new(0.35, Enum.EasingStyle.Back, Enum.EasingDirection.Out), { Scale = 1 }):Play()
	end
	revealHint.Text = ""
	revealInfo.Text = ""
	revealVariant.Text = ""
	newBadge.Visible = false
	-- spin through fighters from this capsule's own pool
	local pool = {}
	for _, id in ipairs(cube.pool) do
		table.insert(pool, Config.FighterById[id])
	end
	local steps = state.Owned and state.Owned.FastOpen and 0 or 24
	for i = 1, steps do
		local f = pool[math.random(1, #pool)]
		local r = Config.RarityById[f.rarity]
		revealRarity.Text = f.rarity
		paintRarity(revealRarity, r)
		revealName.Text = f.name
		paintRarity(revealName, r)
		revealStroke.Color = r.color
		UIFx.sound("tick", 0.85 + (i / steps) * 0.6)
		task.wait(0.03 + (i / steps) ^ 2 * 0.15)
	end
	-- the reveal hit: sound, shockwave, sparks; bigger rarities shake the screen
	UIFx.sound("reveal", rarity.order >= 6 and 0.9 or 1.1)
	local burstCol = (variant.id ~= "Normal") and variant.color or rarity.color
	UIFx.ring(overlay, burstCol, UDim2.fromScale(0.5, 0.5), 300 + rarity.order * 60, 53)
	if rarity.order >= 3 then UIFx.burst(overlay, burstCol, 10 + rarity.order * 4, UDim2.fromScale(0.5, 0.5), 53) end
	if rarity.order >= 6 then UIFx.shake(1 + (rarity.order - 6) * 0.4, 0.6) end
	-- big flash for Mythic and above
	if rarity.order >= 6 then
		flash.BackgroundColor3 = rarity.color
		flash.BackgroundTransparency = 0.1
		TweenService:Create(flash, TweenInfo.new(0.8), { BackgroundTransparency = 1 }):Play()
	end
	revealRarity.Text = string.upper(fighter.rarity) .. "!"
	paintRarity(revealRarity, rarity)
	revealName.Text = fighter.name
	paintRarity(revealName, rarity)
	revealStroke.Color = (variant.id ~= "Normal") and variant.color or rarity.color
	if variant.id ~= "Normal" then
		revealVariant.Text = string.upper(variant.id) .. " VARIANT  x" .. variant.mult
		revealVariant.TextColor3 = variant.color
	end
	newBadge.Visible = result.isNew == true
	revealInfo.Text = "+" .. fmt(Config.GetIncome(fighter.id, 1, variant.id)) .. " " .. CUR .. "/s   |   Power " .. fmt(fighter.power)
	revealHint.Text = result.placed and "Hatched and placed on your farm!" or "Pads full - added to Fighters"
	revealCard.Size = UDim2.fromOffset(300, 200)
	TweenService:Create(revealCard, TweenInfo.new(0.35, Enum.EasingStyle.Back), { Size = UDim2.fromOffset(380, 260) }):Play()
	local hold = (state.Owned and state.Owned.FastOpen) and 1 or 1.8
	if rarity.order >= 6 or variant.mult >= 4 then hold += 1 end
	task.wait(hold)
	-- outro: card shrinks away, dim + rays fade
	local pop = revealCard:FindFirstChild("PopScale")
	local outInfo = TweenInfo.new(0.22, Enum.EasingStyle.Quad, Enum.EasingDirection.In)
	if pop then TweenService:Create(pop, outInfo, { Scale = 0.6 }):Play() end
	TweenService:Create(overlay, outInfo, { BackgroundTransparency = 1 }):Play()
	for _, ray in ipairs(rays:GetChildren()) do TweenService:Create(ray, outInfo, { BackgroundTransparency = 1 }):Play() end
	task.wait(0.23)
	overlay.Visible = false
end

-- Shop cards ----------------------------------------------------------------
local function oddsText(cube)
	local parts = {}
	for _, r in ipairs(Config.Rarities) do
		local w = cube.weights[r.id]
		if w then
			local hex = r.rainbow and "FF8CF0" or r.color:ToHex()
			table.insert(parts, string.format('<font color="#%s">%s %s%%</font>', hex, r.id, string.format("%g", w)))
		end
	end
	return table.concat(parts, "  ")
end

local shopButtons = {}
local lockLabels = {}
for i, cube in ipairs(Config.Capsules) do
	local card = Instance.new("Frame")
	card.LayoutOrder = i
	card.BackgroundColor3 = DARK
	card.Parent = shopBody
	PanelStyle.card(card, cube.color, 3)
	PanelStyle.hoverLift(card)
	local icon = Instance.new("Frame")
	icon.Size = UDim2.fromOffset(56, 56)
	icon.Position = UDim2.fromOffset(12, 12)
	icon.Rotation = 12
	icon.BackgroundColor3 = cube.color
	icon.Parent = card
	PanelStyle.capsuleIcon(icon, cube.color, cube.accent)
	label(card, cube.name, UDim2.new(1, -90, 0, 32), UDim2.fromOffset(80, 10), cube.color).TextXAlignment = Enum.TextXAlignment.Left
	local odds = label(card, "", UDim2.new(1, -90, 0, 54), UDim2.fromOffset(80, 44))
	odds.RichText = true
	odds.Text = oddsText(cube)
	odds.TextWrapped = true
	odds.TextXAlignment = Enum.TextXAlignment.Left
	odds.TextYAlignment = Enum.TextYAlignment.Top
	local lock = label(card, "", UDim2.new(1, -24, 0, 18), UDim2.new(0, 12, 1, -84), Color3.fromRGB(255, 120, 120))
	lockLabels[cube.id] = lock
	local buy = button(card, "Buy - " .. fmt(cube.price) .. " " .. CUR, UDim2.new(1, -24, 0, 50), UDim2.new(0, 12, 1, -62), Color3.fromRGB(60, 170, 90))
	shopButtons[cube.id] = buy
	buy.MouseButton1Click:Connect(function()
		-- kapsul inventara düşür (server bildiriş göndərir); "My Capsules"-dən pad-a qoyursan
		local result = request("OpenCapsule", cube.id)
		if result and result.ok then
			shopWin.Visible = false
		end
	end)
end

-- Shop hero banner + filter tabs (own function scope: near the 200-locals limit) ---------------
-- Featured = the best capsule you can buy right now. Tabs filter the cards (card.LayoutOrder = Config.Capsules index).
local shopHero = {}
;(function()
	local HERO_H, TAB_H = 104, 34
	local TOP = 68
	local hero = Instance.new("Frame")
	hero.Name = "Hero"
	hero.Position = UDim2.new(0, 12, 0, TOP)
	hero.Size = UDim2.new(1, -24, 0, HERO_H)
	hero.ClipsDescendants = true
	hero.Parent = shopWin
	-- slow light sweep behind the banner
	local sweepF = Instance.new("Frame")
	sweepF.Size = UDim2.fromScale(1, 1)
	sweepF.BackgroundColor3 = Color3.new(1, 1, 1)
	sweepF.BorderSizePixel = 0
	sweepF.Parent = hero
	local sweep = Instance.new("UIGradient")
	sweep.Rotation = 25
	sweep.Transparency = NumberSequence.new({ NumberSequenceKeypoint.new(0, 1), NumberSequenceKeypoint.new(0.45, 1), NumberSequenceKeypoint.new(0.5, 0.85), NumberSequenceKeypoint.new(0.55, 1), NumberSequenceKeypoint.new(1, 1) })
	sweep.Offset = Vector2.new(-1, 0)
	sweep.Parent = sweepF
	TweenService:Create(sweep, TweenInfo.new(3.5, Enum.EasingStyle.Linear, Enum.EasingDirection.In, -1), { Offset = Vector2.new(1, 0) }):Play()
	local icon = Instance.new("Frame")
	icon.Size = UDim2.fromOffset(84, 84)
	icon.Position = UDim2.fromOffset(16, 10)
	icon.Parent = hero
	local tag = label(hero, "⭐ FEATURED", UDim2.fromOffset(130, 20), UDim2.fromOffset(112, 8), Color3.fromRGB(255, 220, 90))
	tag.TextXAlignment = Enum.TextXAlignment.Left
	local name = label(hero, "", UDim2.new(1, -300, 0, 36), UDim2.fromOffset(112, 28))
	name.TextXAlignment = Enum.TextXAlignment.Left
	local info = label(hero, "", UDim2.new(1, -300, 0, 22), UDim2.fromOffset(112, 70), Color3.fromRGB(230, 230, 245))
	info.TextXAlignment = Enum.TextXAlignment.Left
	info.RichText = true
	local buy = button(hero, "Buy", UDim2.fromOffset(170, 58), UDim2.new(1, -184, 0.5, -29), Color3.fromRGB(60, 170, 90))
	ButtonStyle.addShine(buy)
	local featured = nil
	buy.MouseButton1Click:Connect(function()
		if not featured then return end
		local r = request("OpenCapsule", featured.id)
		if r and r.ok then UIFx.burst(hero, featured.color, 14, UDim2.new(1, -100, 0.5, 0)) end
	end)

	-- tabs
	local tabs = Instance.new("Frame")
	tabs.BackgroundTransparency = 1
	tabs.Position = UDim2.new(0, 12, 0, TOP + HERO_H + 10)
	tabs.Size = UDim2.new(1, -24, 0, TAB_H)
	tabs.Parent = shopWin
	local tl = Instance.new("UIListLayout")
	tl.FillDirection = Enum.FillDirection.Horizontal
	tl.Padding = UDim.new(0, 8)
	tl.SortOrder = Enum.SortOrder.LayoutOrder
	tl.Parent = tabs
	-- short windows (phones): drop the banner, keep the tabs
	local function layoutShop()
		local h = shopWin.AbsoluteSize.Y
		local pop = shopWin:FindFirstChild("PopScale")
		if pop and pop.Scale > 0 then h /= pop.Scale end
		local showHero = h >= 430
		hero.Visible = showHero
		local heroH = showHero and (HERO_H + 10) or 0
		tabs.Position = UDim2.new(0, 12, 0, TOP + heroH)
		shopBody.Position = UDim2.new(0, 12, 0, TOP + heroH + TAB_H + 8)
		shopBody.Size = UDim2.new(1, -24, 1, -(80 + heroH + TAB_H + 8))
	end
	shopWin:GetPropertyChangedSignal("AbsoluteSize"):Connect(layoutShop)
	task.defer(layoutShop)
	local TABS = {
		{ "All", "All" },
		{ "Open", "🔓 Unlocked" },
		{ "Limited", "📦 Limited" },
		{ "Locked", "🔒 Locked" },
	}
	local current = "All"
	local tabBtns = {}
	local ON, OFF = Color3.fromRGB(255, 170, 50), Color3.fromRGB(80, 74, 100)

	local function unlocked(cube) return (state.TotalEarned or 0) >= cube.unlockEarned end
	local function inStock(cube)
		local cs = state.CapStock
		if not (cs and CapsuleStock.IsLimited(cube.id)) then return true end
		return (cs.Stock[cube.id] or 0) - ((cs.Bought or {})[cube.id] or 0) > 0
	end
	local FILTER = {
		All = function() return true end,
		Open = unlocked,
		Limited = function(c) return CapsuleStock.IsLimited(c.id) end,
		Locked = function(c) return not unlocked(c) end,
	}

	local function applyFilter(animate)
		for _, card in ipairs(shopBody:GetChildren()) do
			if card:IsA("GuiObject") then
				local cube = Config.Capsules[card.LayoutOrder]
				if cube then card.Visible = FILTER[current](cube) end
			end
		end
		for key, b in pairs(tabBtns) do b.BackgroundColor3 = key == current and ON or OFF end
		if animate then cascade(shopBody) end
	end

	for i, t in ipairs(TABS) do
		local b = button(tabs, t[2], UDim2.new(0.25, -6, 1, 0), nil, OFF)
		b.LayoutOrder = i
		tabBtns[t[1]] = b
		b.MouseButton1Click:Connect(function()
			current = t[1]
			applyFilter(true)
		end)
	end

	local function bestOdds(cube)
		local best
		for _, r in ipairs(Config.Rarities) do
			local w = cube.weights[r.id]
			if w and w > 0 then best = r end
		end
		if not best then return "" end
		local hex = best.rainbow and "FF8CF0" or best.color:ToHex()
		return string.format('Up to <font color="#%s">%s</font> (%s%%)', hex, best.id, string.format("%g", cube.weights[best.id]))
	end

	function shopHero.refresh()
		local pick = nil
		for _, cube in ipairs(Config.Capsules) do
			if unlocked(cube) and inStock(cube) then pick = cube end
		end
		pick = pick or Config.Capsules[1]
		if pick ~= featured then
			featured = pick
			PanelStyle.card(hero, pick.color, 3)
			PanelStyle.capsuleIcon(icon, pick.color, pick.accent)
			name.Text = pick.name
			name.TextColor3 = pick.color
			sweepF.BackgroundColor3 = PanelStyle.lighter(pick.color, 0.5)
		end
		local stock = CapsuleStock.IsLimited(pick.id) and state.CapStock and ((state.CapStock.Stock[pick.id] or 0) - ((state.CapStock.Bought or {})[pick.id] or 0)) or nil
		info.Text = bestOdds(pick) .. (stock and ("   •   📦 " .. stock .. " left") or "")
		buy.Text = "Buy  " .. fmt(pick.price) .. " " .. CUR
		buy.BackgroundColor3 = (state.Coins or 0) >= pick.price and Color3.fromRGB(60, 170, 90) or Color3.fromRGB(90, 90, 100)
		applyFilter(false)
	end
end)()

-- Game pass cards -----------------------------------------------------------
local passButtons = {}
for i, gp in ipairs(Config.GamePasses) do
	local card = Instance.new("Frame")
	card.LayoutOrder = i
	card.BackgroundColor3 = DARK
	card.Parent = passBody
	PanelStyle.card(card, gp.color, 3)
	PanelStyle.hoverLift(card)
	local icon = Instance.new("ImageLabel")
	icon.Size = UDim2.fromOffset(56, 56)
	icon.Position = UDim2.fromOffset(10, 10)
	icon.BackgroundColor3 = gp.color
	icon.Image = ""
	icon.Parent = card
	local PASS_ICONS = { DoubleKi = "💰", Lucky = "🍀", VIP = "👑", BigStorage = "📦", FastOpen = "⚡" }
	PanelStyle.badge(icon, gp.color, PASS_ICONS[gp.key] or "★")
	local title = label(card, gp.name, UDim2.new(1, -86, 0, 28), UDim2.fromOffset(76, 8), gp.color)
	title.TextXAlignment = Enum.TextXAlignment.Left
	local desc = label(card, gp.desc, UDim2.new(1, -86, 0, 34), UDim2.fromOffset(76, 38), Color3.fromRGB(220, 220, 235))
	desc.TextXAlignment = Enum.TextXAlignment.Left
	desc.TextWrapped = true
	local buy = button(card, "R$ " .. gp.robux, UDim2.new(1, -20, 0, 46), UDim2.new(0, 10, 1, -56), Color3.fromRGB(0, 176, 111))
	passButtons[gp.key] = buy

	if gp.id > 0 then
		task.spawn(function()
			local ok, info = pcall(function()
				return MarketplaceService:GetProductInfo(gp.id, Enum.InfoType.GamePass)
			end)
			if ok and info then
				if info.IconImageAssetId and info.IconImageAssetId > 0 then
					icon.Image = "rbxassetid://" .. info.IconImageAssetId
				end
				if info.PriceInRobux and not (state.Owned and state.Owned[gp.key]) then
					buy.Text = "R$ " .. info.PriceInRobux
				end
			end
		end)
	else
		buy.Text = "Coming soon"
		buy.BackgroundColor3 = Color3.fromRGB(90, 90, 100)
	end

	buy.MouseButton1Click:Connect(function()
		if state.Owned and state.Owned[gp.key] then return end
		if gp.id <= 0 then
			toast(gp.name .. " isn't on sale yet", "info")
			return
		end
		MarketplaceService:PromptGamePassPurchase(player, gp.id)
	end)
end

local function refreshPasses()
	for _, gp in ipairs(Config.GamePasses) do
		local b = passButtons[gp.key]
		if state.Owned and state.Owned[gp.key] then
			b.Text = "OWNED"
			b.BackgroundColor3 = Color3.fromRGB(70, 70, 85)
			b.AutoButtonColor = false
		end
	end
end

-- Helpers for slots ---------------------------------------------------------
local function isPlaced(uid)
	for _, u in pairs(state.Placed) do
		if u == uid then return true end
	end
	return false
end

-- boş pad: nə fighter, nə də yumurta (kapsul taymeri) var
local function firstFreeSlot()
	for i = 1, (state.UnlockedSlots or Config.SlotsPerPlot) do
		local s = tostring(i)
		if not state.Placed[s] and not (state.Eggs and state.Eggs[s]) then return i end
	end
	return nil
end

-- Yumurta qalan müddəti (server göndərdiyi anda görə, lokal saatla sayılır)
local function eggRemaining(slot)
	local e = state.Eggs and state.Eggs[slot]
	if not e then return 0 end
	return math.max(0, e.remaining - (os.clock() - (state.EggsAt or os.clock())))
end

-- My Capsules pəncərəsi -----------------------------------------------------
local capKeyLast = ""
local eggLabels = {}

local function capsuleKey()
	local parts = {}
	for uid, capId in pairs(state.Capsules or {}) do table.insert(parts, "c" .. uid .. "=" .. capId) end
	for slot, e in pairs(state.Eggs or {}) do table.insert(parts, "e" .. slot .. "=" .. e.cap) end
	table.sort(parts)
	return table.concat(parts, ",")
end

local function buildCapsules()
	for _, c in ipairs(capBody:GetChildren()) do
		if c:IsA("Frame") then c:Destroy() end
	end
	eggLabels = {}
	local order = 0

	-- pad-da hatch olunanlar (geri sayım)
	local slots = {}
	for slot in pairs(state.Eggs or {}) do table.insert(slots, slot) end
	table.sort(slots, function(a, b) return tonumber(a) < tonumber(b) end)
	for _, slot in ipairs(slots) do
		order += 1
		local cube = Config.CapsuleById[state.Eggs[slot].cap]
		local card = Instance.new("Frame")
		card.LayoutOrder = order
		card.BackgroundColor3 = DARK
		card.Parent = capBody
		PanelStyle.card(card, cube.color, 3)
		label(card, cube.name, UDim2.new(1, -16, 0, 30), UDim2.fromOffset(8, 8), cube.color).TextXAlignment = Enum.TextXAlignment.Left
		label(card, "Pad " .. slot .. " - hatching", UDim2.new(1, -16, 0, 20), UDim2.fromOffset(8, 42), Color3.fromRGB(200, 200, 220))
		eggLabels[slot] = label(card, "", UDim2.new(1, -16, 0, 34), UDim2.fromOffset(8, 66), Color3.fromRGB(255, 230, 90))
	end

	-- inventarda olan (hələ pad-a qoyulmamış) kapsullar
	local uids = {}
	for uid in pairs(state.Capsules or {}) do table.insert(uids, uid) end
	table.sort(uids, function(a, b) return tonumber(a) < tonumber(b) end)
	for _, uid in ipairs(uids) do
		order += 1
		local capId = state.Capsules[uid]
		local cube = Config.CapsuleById[capId]
		local card = Instance.new("Frame")
		card.LayoutOrder = order
		card.BackgroundColor3 = DARK
		card.Parent = capBody
		PanelStyle.card(card, cube.color, 3)
		label(card, cube.name, UDim2.new(1, -16, 0, 30), UDim2.fromOffset(8, 8), cube.color).TextXAlignment = Enum.TextXAlignment.Left
		label(card, "Hatches in " .. formatTime(CapsuleTimers.Seconds(capId)), UDim2.new(1, -16, 0, 20), UDim2.fromOffset(8, 42), Color3.fromRGB(200, 200, 220))
		local place = button(card, "Place on empty pad", UDim2.new(1, -16, 0, 40), UDim2.fromOffset(8, 84), Color3.fromRGB(255, 120, 200))
		place.MouseButton1Click:Connect(function()
			local slot = firstFreeSlot()
			if not slot then
				toast("All pads are full - remove a fighter or wait for a hatch", "error")
				return
			end
			request("PlaceCapsule", uid, slot)
		end)
	end

	if #slots == 0 and #uids == 0 then
		local empty = Instance.new("Frame"); empty.BackgroundTransparency = 1; empty.Parent = capBody
		label(empty, "No capsules yet - buy one in the Capsule Shop!", UDim2.fromScale(1, 0.4), UDim2.fromScale(0, 0.3))
	end
end

-- Fighter kartları ----------------------------------------------------------
local lastInvKey = ""

-- Envanter: seçilmiş fighterin 3D görünüşü, modelin üstündə +Ki/s
local invSel = nil
local invPrevSig = ""
local invPrev = Instance.new("Frame")
invPrev.Name = "SelPreview"
invPrev.Position = UDim2.fromOffset(12, 68)
invPrev.Size = UDim2.new(1, -24, 0, 170)
invPrev.BackgroundColor3 = DARK
invPrev.Visible = false
invPrev.Parent = invWin
local invPrevCorner = Instance.new("UICorner"); invPrevCorner.CornerRadius = UDim.new(0, 12); invPrevCorner.Parent = invPrev
invBody.Position = UDim2.new(0, 12, 0, 68 + 180)
invBody.Size = UDim2.new(1, -24, 1, -(68 + 180 + 12))

local invVp = Instance.new("ViewportFrame")
invVp.Size = UDim2.new(0, 200, 1, -10)
invVp.Position = UDim2.fromOffset(5, 5)
invVp.BackgroundTransparency = 1
invVp.Ambient = Color3.fromRGB(200, 200, 210)
invVp.LightColor = Color3.new(1, 1, 1)
invVp.Parent = invPrev
local invCam = Instance.new("Camera")
invCam.Parent = invVp
invVp.CurrentCamera = invCam
local invKi = label(invPrev, "", UDim2.fromOffset(200, 28), UDim2.fromOffset(5, 8), Color3.fromRGB(90, 255, 120))
local invName = label(invPrev, "", UDim2.new(1, -230, 0, 34), UDim2.fromOffset(215, 14), Color3.new(1, 1, 1))
invName.TextXAlignment = Enum.TextXAlignment.Left
local invInfo = label(invPrev, "", UDim2.new(1, -230, 0, 22), UDim2.fromOffset(215, 54), Color3.fromRGB(210, 210, 230))
invInfo.TextXAlignment = Enum.TextXAlignment.Left

local function renderPreview(item, income: number)
	if not item then
		invPrev.Visible = false
		return
	end
	invPrev.Visible = true
	local f = Config.FighterById[item.id]
	invKi.Text = "+" .. fmt(income) .. " " .. CUR .. "/s"
	invName.Text = f and f.name or tostring(item.id)
	invInfo.Text = "Lv." .. (item.level or 1) .. "  •  " .. (f and f.rarity or "") .. "  •  [" .. (item.rank or "E") .. "]  •  Zenkai " .. (item.zk or 0)
	local sig = table.concat({ invSel, item.id, item.level or 1, item.variant or "", item.rank or "", item.zk or 0, tostring(item.weapon), tostring(item.trait) }, ":")
	if sig == invPrevSig then return end
	for _, c in ipairs(invVp:GetChildren()) do
		if c:IsA("Model") then c:Destroy() end
	end
	local ok, m = pcall(FighterBuilder.Build, item.id, item.level, CFrame.new(), item.variant, item.rank, item.zk, item.weapon, nil, item.trait)
	if not ok or not m then return end
	invPrevSig = sig
	CollectionService:RemoveTag(m, "KFF_Fighter")
	FighterBuilder.Pose(m)
	local aura = m:FindFirstChild("Aura")
	if aura then aura:Destroy() end
	m.Parent = invVp
	local cf, size = m:GetBoundingBox()
	local center = cf.Position
	invCam.CFrame = CFrame.lookAt(center + Vector3.new(0, size.Y * 0.1, -size.Y * 1.1), center)
end

local function buildInventory()
	-- bağlı pəncərə qurulmur: açılanda qurulur (aşağıda invWin.Visible)
	if not invWin.Visible then
		invWin:SetAttribute("Stale", true)
		return
	end
	invWin:SetAttribute("Stale", nil)
	for _, c in ipairs(invBody:GetChildren()) do
		if c:IsA("Frame") then c:Destroy() end
	end
	local list = {}
	for uid, item in pairs(state.Inventory) do
		local variant = item.variant or "Normal"
		table.insert(list, { uid = uid, id = item.id, level = item.level, variant = variant, rank = item.rank or "E", trait = item.trait,
			income = Config.ItemBaseIncome(item) * RankConfig.Mult(item.rank) * ZenkaiConfig.FighterIncomeMult(item.zk) * WeaponConfig.KiMult(item.weapon) * TraitConfig.KiMult(item.trait) })
	end
	table.sort(list, function(a, b)
		if a.income ~= b.income then return a.income > b.income end
		return tonumber(a.uid) < tonumber(b.uid)
	end)
	-- seçilmiş fighter (yoxdursa siyahının birincisi) -> 3D görünüş + Ki/s
	local selEntry
	for _, it in ipairs(list) do
		if it.uid == invSel then selEntry = it break end
	end
	if not selEntry then selEntry = list[1] end
	invSel = selEntry and selEntry.uid or nil
	renderPreview(selEntry and state.Inventory[selEntry.uid], selEntry and selEntry.income or 0)
	-- Fusion üçün: eyni fighter + variant sayı
	local sameCount = {}
	for _, it in ipairs(list) do
		local k = it.id .. "|" .. it.variant
		sameCount[k] = (sameCount[k] or 0) + 1
	end
	if #list == 0 then
		local empty = Instance.new("Frame"); empty.BackgroundTransparency = 1; empty.Parent = invBody
		label(empty, "No fighters yet - buy a capsule and hatch it on a pad!", UDim2.fromScale(1, 0.4), UDim2.fromScale(0, 0.3))
		return
	end
	for i, it in ipairs(list) do
		local f = Config.FighterById[it.id]
		local r = Config.RarityById[f.rarity]
		local placed = isPlaced(it.uid)
		local card = Instance.new("Frame")
		card.LayoutOrder = i
		card.BackgroundColor3 = DARK
		card.Parent = invBody
		card.InputBegan:Connect(function(io)
			if io.UserInputType == Enum.UserInputType.MouseButton1 or io.UserInputType == Enum.UserInputType.Touch then
				invSel = it.uid
				renderPreview(state.Inventory[it.uid], it.income)
			end
		end)
		local v = Config.VariantById[it.variant]
		PanelStyle.card(card, (it.variant ~= "Normal") and v.color or r.color, placed and 4 or 2.5)
		PanelStyle.hoverLift(card)
		paintRarity(label(card, f.name, UDim2.new(1, -16, 0, 24), UDim2.fromOffset(8, 6), r.color), r)
		local tagText = "[" .. it.rank .. "]  " .. (it.variant ~= "Normal" and (it.variant .. "  -  ") or "") .. f.rarity
		label(card, tagText, UDim2.new(1, -16, 0, 18), UDim2.fromOffset(8, 32), (it.variant ~= "Normal") and v.color or Color3.fromRGB(210, 210, 230))
		label(card, "Lv." .. it.level .. "  -  Power " .. fmt(require(Shared.TowerConfig).ItemPower(state.Inventory[it.uid])) .. (placed and "  (on farm)" or ""), UDim2.new(1, -16, 0, 16), UDim2.fromOffset(8, 52), Color3.fromRGB(180, 180, 200))
		label(card, "+" .. fmt(it.income) .. " " .. CUR .. "/s", UDim2.new(1, -16, 0, 22), UDim2.fromOffset(8, 72), Color3.fromRGB(255, 230, 90))

		local maxed = it.level >= Config.MaxLevel
		local cost = Config.GetUpgradeCost(it.id, it.level, it.variant)
		local up = button(card, maxed and "MAX" or ("Upgrade " .. fmt(cost)), UDim2.new(1, -16, 0, 34), UDim2.fromOffset(8, 104), Color3.fromRGB(255, 160, 40))
		up.MouseButton1Click:Connect(function()
			if maxed then return end
			local res = request("Upgrade", it.uid)
			if res and res.ok then toast(f.name .. " is now Lv." .. res.level .. "!", "success") end
		end)

		local place = button(card, placed and "Remove" or "Place", UDim2.new(0.5, -12, 0, 34), UDim2.fromOffset(8, 146),
			placed and Color3.fromRGB(120, 120, 140) or Color3.fromRGB(80, 170, 255))
		place.MouseButton1Click:Connect(function()
			if placed then
				request("Unplace", it.uid)
			else
				local slot = firstFreeSlot()
				if not slot then
					toast("All pads are full - remove a fighter first", "error")
					return
				end
				request("Place", it.uid, slot)
			end
		end)

		local sellValue = Config.GetSellValue(it.id, it.level, it.variant)
		local sell = button(card, "Sell " .. fmt(sellValue), UDim2.new(0.5, -12, 0, 34), UDim2.new(0.5, 4, 0, 146), Color3.fromRGB(210, 70, 70))
		local armed = false
		sell.MouseButton1Click:Connect(function()
			if not armed then
				armed = true
				sell.Text = "Sure?"
				task.delay(2, function()
					if sell.Parent then armed = false; sell.Text = "Sell " .. fmt(sellValue) end
				end)
				return
			end
			local res = request("Sell", it.uid)
			if res and res.ok then toast("Sold " .. f.name .. " for " .. fmt(res.value) .. " " .. CUR, "info") end
		end)

		-- Variant Fusion: eyni fighter + eyni variant nüsxələri -> növbəti variant (server Actions.Fuse)
		local nextV = Config.NextVariant(it.variant)
		if nextV then
			local need = Config.VariantFuseCost(it.variant)
			local have = sameCount[it.id .. "|" .. it.variant] or 0
			local can = have >= need
			local fuse = button(card, ("✨ Fuse %d/%d → %s x%d"):format(math.min(have, need), need, nextV.id, nextV.mult),
				UDim2.new(1, -16, 0, 30), UDim2.fromOffset(8, 188), can and Color3.fromRGB(190, 90, 255) or Color3.fromRGB(70, 66, 90))
			fuse.MouseButton1Click:Connect(function()
				if not can then
					toast(("Need %d %s %s to fuse (have %d)"):format(need, it.variant, f.name, have), "error")
					return
				end
				request("Fuse", it.uid)
			end)
		else
			label(card, "★ MAX VARIANT", UDim2.new(1, -16, 0, 26), UDim2.fromOffset(8, 190), v.color)
		end
		-- variantın bütün bonusları
		if it.variant ~= "Normal" then
			label(card, "✦ " .. Config.VariantBuffText(it.variant), UDim2.new(1, -16, 0, 18), UDim2.fromOffset(8, 221), v.color)
		end
		-- trait (Trait Shop)
		local tr = TraitConfig.Get(it.trait)
		TraitConfig.Badge(card, it.trait, UDim2.fromOffset(20, 20), UDim2.fromOffset(8, 239))
		local tl = label(card, tr and (tr.name .. " (" .. tr.tier .. ")") or "No trait - Trait Shop", UDim2.new(1, -40, 0, 17), UDim2.fromOffset(32, 241),
			tr and TraitConfig.TierColor(tr.id) or Color3.fromRGB(150, 150, 165))
		tl.TextXAlignment = Enum.TextXAlignment.Left
		-- 🎁 Gift: ən yaxın oyunçuya (server GIFT_RANGE-i yoxlayır)
		local gift = button(card, "🎁 Gift", UDim2.new(1, -16, 0, 28), UDim2.fromOffset(8, 262), Color3.fromRGB(255, 120, 200))
		gift.MouseButton1Click:Connect(function()
			local my = player.Character and player.Character:FindFirstChild("HumanoidRootPart") :: BasePart?
			local target, bestD = nil, 18
			for _, p in ipairs(Players:GetPlayers()) do
				local hrp = p ~= player and p.Character and p.Character:FindFirstChild("HumanoidRootPart") :: BasePart?
				if my and hrp then
					local d = (hrp.Position - my.Position).Magnitude
					if d <= bestD then target, bestD = p, d end
				end
			end
			if not target then
				toast("Walk next to a player first (within 18 studs)", "error")
				return
			end
			ConfirmDialog.ask(("Gift %s to %s? This cannot be undone."):format(f.name, target.DisplayName), function()
				local res = request("GiftFighter", it.uid, target.UserId)
				if res and res.ok then
					toast(res.msg or "Gifted!", "success")
				else
					toast((res and res.msg) or "Gift failed", "error")
				end
			end)
		end)
	end
end

local function inventoryKey()
	local parts = {}
	for uid, item in pairs(state.Inventory) do
		table.insert(parts, uid .. ":" .. item.id .. ":" .. item.level .. ":" .. tostring(item.variant) .. ":" .. tostring(item.rank) .. ":" .. tostring(item.trait)
			.. ":" .. tostring(item.zk) .. ":" .. tostring(item.weapon) .. ":" .. tostring(item.evoP) .. ":" .. tostring(item.fuseRole))
	end
	table.sort(parts)
	local placed = {}
	for slot, uid in pairs(state.Placed) do table.insert(placed, slot .. "=" .. uid) end
	table.sort(placed)
	return table.concat(parts, ",") .. "|" .. table.concat(placed, ",")
end

-- stok pəncərəsinin qalan vaxtı (server Ends, os.time ilə)
local function stockClock(): string
	local ends = state.CapStock and state.CapStock.Ends or 0
	local left = math.max(0, math.floor(ends - os.time()))
	return string.format("%02d:%02d", left // 60, left % 60)
end

local function refreshShopAffordability()
	local earned = state.TotalEarned or 0
	local cs = state.CapStock
	for _, cube in ipairs(Config.Capsules) do
		local b = shopButtons[cube.id]
		local locked = earned < cube.unlockEarned
		-- stoklu kapsul: qalan say (həmişə stoklular üçün nil)
		local left = nil
		if cs and CapsuleStock.IsLimited(cube.id) then
			left = (cs.Stock[cube.id] or 0) - ((cs.Bought or {})[cube.id] or 0)
		end
		-- stok həmişə görünür (kilidli kapsulda da), limitsizlər "Always in stock"
		local stockText
		if left == nil then
			stockText = "∞ Always in stock"
		elseif left > 0 then
			stockText = "📦 Stock: " .. left .. "  •  restock " .. stockClock()
		else
			stockText = "SOLD OUT  •  restock " .. stockClock()
		end
		local lockText = stockText
		if locked then
			lockText = "🔒 Earn " .. fmt(cube.unlockEarned) .. " total " .. CUR .. "  •  " .. stockText
		end
		lockLabels[cube.id].Text = lockText
		lockLabels[cube.id].TextColor3 = locked and Color3.fromRGB(255, 120, 120)
			or ((left ~= nil and left <= 0) and Color3.fromRGB(255, 120, 120) or Color3.fromRGB(150, 255, 170))
		if locked or (left ~= nil and left <= 0) then
			b.BackgroundColor3 = Color3.fromRGB(70, 60, 70)
			if not locked then b.Text = "SOLD OUT" end
		else
			local price = cube.price
						b.Text = "Buy - " .. fmt(price) .. " " .. CUR
			b.BackgroundColor3 = state.Coins >= price and Color3.fromRGB(60, 170, 90) or Color3.fromRGB(90, 90, 100)
		end
	end
	if shopHero.refresh then shopHero.refresh() end
end

-- Stok pəncərəsi bitəndə yeni stoku almaq üçün (Sync: boş əməliyyat, server məlumatı göndərir); hər saniyə geri sayım
task.spawn(function()
	local lastSync = 0
	while true do
		task.wait(1)
		local cs = state.CapStock
		if cs and os.time() >= (cs.Ends or 0) and os.clock() - lastSync > 3 then
			lastSync = os.clock()
			pcall(RequestFn.InvokeServer, RequestFn, "Sync")
		elseif shopWin.Visible then
			refreshShopAffordability()
		end
	end
end)

-- Rankings pəncərəsinin məzmunu ---------------------------------------------
-- Sol: fighter siyahısı. Orta: rank kartı + Roll/Auto Roll. Sağ: Auto Stop + Grades. Aşağı: pity zolaqları.
local selectedUid = nil
local autoRolling = false
local useBalls = false -- Dragon Ball ilə roll (Ki əvəzinə, daha yaxşı şans)
local gradeChance = {} -- [rankId] = TextLabel (Grades cədvəlindəki faiz)
local autoStop = {}
for _, id in ipairs(RankConfig.AutoStop) do autoStop[id] = true end

local GOLD_LINE = Color3.fromRGB(255, 210, 80)
local LEFT = Enum.TextXAlignment.Left
local RIGHT = Enum.TextXAlignment.Right

local function rankPaint(lbl, r)
	lbl.TextColor3 = r.color
	local g = lbl:FindFirstChild("Rainbow")
	if r.rainbow and not g then
		g = Instance.new("UIGradient"); g.Name = "Rainbow"; g.Color = RAINBOW; g.Parent = lbl
	elseif not r.rainbow and g then
		g:Destroy()
	end
end

local function rankPanel(parent, pos, size, color)
	local f = Instance.new("Frame")
	f.Position = pos
	f.Size = size
	f.BackgroundColor3 = color or DARK
	f.Parent = parent
	corner(f, 12)
	stroke(f, GOLD_LINE, 2)
	return f
end

-- eyni formula serverdə itemIncome ilə (Rank, Zenkai, Weapon, Trait)
local function fighterIncome(item)
	return Config.ItemBaseIncome(item) * RankConfig.Mult(item.rank)
		* ZenkaiConfig.FighterIncomeMult(item.zk) * WeaponConfig.KiMult(item.weapon) * TraitConfig.KiMult(item.trait)
end

-- sol: fighter siyahısı
local rankList = Instance.new("ScrollingFrame")
rankList.Position = UDim2.fromOffset(14, 74)
rankList.Size = UDim2.fromOffset(200, 330)
rankList.BackgroundColor3 = DARK
rankList.BorderSizePixel = 0
rankList.ScrollBarThickness = 6
rankList.AutomaticCanvasSize = Enum.AutomaticSize.Y
rankList.CanvasSize = UDim2.new()
rankList.Parent = rankWin
corner(rankList, 12)
do
	local ll = Instance.new("UIListLayout"); ll.Padding = UDim.new(0, 6); ll.SortOrder = Enum.SortOrder.LayoutOrder; ll.Parent = rankList
	local lp = Instance.new("UIPadding")
	lp.PaddingTop = UDim.new(0, 6); lp.PaddingBottom = UDim.new(0, 6); lp.PaddingLeft = UDim.new(0, 6); lp.PaddingRight = UDim.new(0, 12)
	lp.Parent = rankList
end

-- sol aşağı: "Use Dragon Balls" (referansdakı "Use Fingers")
local ballToggle = button(rankWin, "", UDim2.fromOffset(200, 52), UDim2.fromOffset(14, 412), Color3.fromRGB(45, 40, 66))

-- orta: rank kartı
local rankCard = rankPanel(rankWin, UDim2.fromOffset(226, 74), UDim2.fromOffset(272, 330), Color3.fromRGB(70, 24, 40))
local rankCardStroke = rankCard:FindFirstChildOfClass("UIStroke")
rankCardStroke.Thickness = 4
local rankCardScale = Instance.new("UIScale"); rankCardScale.Parent = rankCard
local cardRank = label(rankCard, "", UDim2.fromOffset(110, 72), UDim2.fromOffset(14, 8)); cardRank.TextXAlignment = LEFT
local cardMult = label(rankCard, "", UDim2.fromOffset(120, 34), UDim2.new(1, -134, 0, 22), Color3.fromRGB(255, 230, 90)); cardMult.TextXAlignment = RIGHT
local cardForm = label(rankCard, "", UDim2.new(1, -24, 0, 34), UDim2.fromOffset(12, 98))
local cardName = label(rankCard, "Select a fighter", UDim2.new(1, -24, 0, 50), UDim2.fromOffset(12, 150))
local cardIncome = label(rankCard, "", UDim2.new(1, -24, 0, 44), UDim2.fromOffset(12, 212), Color3.fromRGB(90, 255, 120))
local cardInfo = label(rankCard, "", UDim2.new(1, -24, 0, 24), UDim2.fromOffset(12, 270), Color3.fromRGB(200, 200, 220))

local autoBtn = button(rankWin, "Auto Roll", UDim2.fromOffset(130, 52), UDim2.fromOffset(226, 414), Color3.fromRGB(120, 90, 200))
local rollBtn = button(rankWin, "Roll", UDim2.fromOffset(134, 52), UDim2.fromOffset(364, 414), Color3.fromRGB(60, 170, 90))

-- aşağı: pity zolaqları (yuxarıdan: S+, EX, UR)
local pityBars = {}
for i, p in ipairs(RankConfig.Pity) do
	local y = 474 + (#RankConfig.Pity - i) * 26
	local bg = Instance.new("Frame")
	bg.Position = UDim2.fromOffset(14, y)
	bg.Size = UDim2.fromOffset(484, 22)
	bg.BackgroundColor3 = Color3.fromRGB(20, 18, 30)
	bg.Parent = rankWin
	corner(bg, 11)
	local fill = Instance.new("Frame")
	fill.Size = UDim2.fromScale(0, 1)
	fill.BackgroundColor3 = RankConfig.Get(p.rank).color
	fill.BorderSizePixel = 0
	fill.Parent = bg
	corner(fill, 11)
	local txt = label(bg, "", UDim2.fromScale(1, 1))
	pityBars[p.rank] = { fill = fill, txt = txt, every = p.every }
end

-- sağ: Auto Stop qutuları
label(rankWin, "Auto Stop", UDim2.fromOffset(150, 36), UDim2.fromOffset(512, 74))
for i, id in ipairs(RankConfig.AutoStop) do
	local y = 120 + (i - 1) * 58
	local box = button(rankWin, autoStop[id] and "✓" or "", UDim2.fromOffset(46, 46), UDim2.fromOffset(514, y), Color3.fromRGB(40, 36, 58))
	local l = label(rankWin, id, UDim2.fromOffset(90, 46), UDim2.fromOffset(568, y))
	l.TextXAlignment = LEFT
	rankPaint(l, RankConfig.Get(id))
	box.MouseButton1Click:Connect(function()
		autoStop[id] = not autoStop[id]
		box.Text = autoStop[id] and "✓" or ""
	end)
end

-- sağ: Grades (ən nadir yuxarıda)
local gradesTitle: TextLabel? = nil
do
	local grades = rankPanel(rankWin, UDim2.fromOffset(672, 74), UDim2.fromOffset(196, 474), Color3.fromRGB(30, 28, 44))
	gradesTitle = label(grades, "Grades", UDim2.new(1, -16, 0, 32), UDim2.fromOffset(8, 6))
	label(grades, "Ki Boost", UDim2.new(1, -16, 0, 22), UDim2.fromOffset(8, 38), Color3.fromRGB(90, 255, 120))
	for i = #RankConfig.Ranks, 1, -1 do
		local r = RankConfig.Ranks[i]
		local idx = #RankConfig.Ranks - i
		local row = Instance.new("Frame")
		row.Position = UDim2.fromOffset(8, 66 + idx * 40)
		row.Size = UDim2.new(1, -16, 0, 36)
		row.BackgroundColor3 = Color3.fromRGB(20, 18, 30)
		row.Parent = grades
		corner(row, 8)
		stroke(row, r.color, 2)
		local a = label(row, r.id, UDim2.new(0.28, 0, 1, -8), UDim2.fromOffset(6, 4))
		rankPaint(a, r)
		label(row, "x" .. r.mult, UDim2.new(0.3, 0, 1, -10), UDim2.new(0.3, 0, 0, 5), Color3.fromRGB(230, 230, 240))
		local c = label(row, string.format("%g%%", r.chance), UDim2.new(0.36, 0, 1, -10), UDim2.new(0.62, -4, 0, 5))
		c.TextXAlignment = RIGHT
		gradeChance[r.id] = c
	end
end

-- Grades faizləri: Dragon Ball rejimi və Gods' Blessing (1.5x Rankings Luck) artırılmış şansları yaşıl göstərir
local BlessingConfig = require(Shared:WaitForChild("BlessingConfig"))
local function rankBlessing(): number
	return BlessingConfig.Mult("rankLuck", workspace:GetServerTimeNow())
end
local function renderGrades()
	local bless = rankBlessing()
	local chances = RankConfig.Chances((useBalls and RankConfig.BallLuck or 1) * bless)
	local boostFrom = RankConfig.Order(RankConfig.LuckFrom)
	local boosted = useBalls or bless > 1
	for id, lbl in pairs(gradeChance) do
		lbl.Text = string.format("%.3g%%", chances[id])
		lbl.TextColor3 = (boosted and RankConfig.Order(id) >= boostFrom) and Color3.fromRGB(90, 255, 120) or Color3.new(1, 1, 1)
	end
	if gradesTitle then
		gradesTitle.Text = bless > 1 and ("Grades  ✨x" .. bless) or "Grades"
		gradesTitle.TextColor3 = bless > 1 and Color3.fromRGB(220, 120, 255) or Color3.new(1, 1, 1)
	end
end
-- blessing başlayanda / bitəndə faizlər dərhal yenilənsin
task.spawn(function()
	local last = rankBlessing()
	while true do
		task.wait(1)
		local now = rankBlessing()
		if now ~= last then
			last = now
			renderGrades()
		end
	end
end)

local function renderBallToggle()
	local n = state.DragonBalls or 0
	ballToggle.Text = (useBalls and "☑" or "☐") .. "  Use Dragon Balls (" .. n .. ")"
	ballToggle.BackgroundColor3 = useBalls and Color3.fromRGB(230, 130, 30) or Color3.fromRGB(45, 40, 66)
end

local function renderRankCard(pop)
	local item = selectedUid and state.Inventory[selectedUid]
	if not item then
		cardRank.Text = ""; cardMult.Text = ""; cardForm.Text = ""
		cardName.Text = "Select a fighter"; cardIncome.Text = ""; cardInfo.Text = ""
		rollBtn.Text = "Roll"
		return
	end
	local f = Config.FighterById[item.id]
	local r = RankConfig.Get(item.rank)
	cardRank.Text = r.id
	rankPaint(cardRank, r)
	cardMult.Text = "x" .. r.mult
	cardForm.Text = r.form
	rankPaint(cardForm, r)
	cardName.Text = f.name
	cardIncome.Text = "+" .. fmt(fighterIncome(item)) .. " " .. CUR .. "/s"
	cardInfo.Text = "Lv." .. item.level .. "  -  " .. f.rarity
	rankCardStroke.Color = r.color
	if useBalls then
		local have = state.DragonBalls or 0
		rollBtn.Text = "Roll  " .. RankConfig.BallCost .. " Dragon Ball"
		rollBtn.BackgroundColor3 = (have >= RankConfig.BallCost) and Color3.fromRGB(230, 130, 30) or Color3.fromRGB(90, 90, 100)
	else
		local cost = RankConfig.RollCost(f.income)
		rollBtn.Text = "Roll  " .. fmt(cost) .. " " .. CUR
		rollBtn.BackgroundColor3 = (state.Coins >= cost) and Color3.fromRGB(60, 170, 90) or Color3.fromRGB(90, 90, 100)
	end
	if pop then
		rankCardScale.Scale = 0.85
		TweenService:Create(rankCardScale, TweenInfo.new(0.25, Enum.EasingStyle.Back, Enum.EasingDirection.Out), { Scale = 1 }):Play()
	end
end

local function renderPity()
	-- pity hər fighterə özəldir (item.rp)
	local sel = selectedUid and state.Inventory[selectedUid]
	local pity = (sel and type(sel.rp) == "table") and sel.rp or {}
	for id, b in pairs(pityBars) do
		local n = tonumber(pity[id]) or 0
		b.fill.Size = UDim2.fromScale(math.clamp(n / b.every, 0, 1), 1)
		b.txt.Text = id .. (id == "S" and "+" or "") .. "  " .. n .. "/" .. b.every
	end
end

local function buildRankList()
	for _, c in ipairs(rankList:GetChildren()) do
		if c:IsA("GuiButton") or c:IsA("TextLabel") then c:Destroy() end
	end
	-- yalnız pad-da olan (equipped) fighterlər
	local list = {}
	for uid, item in pairs(state.Inventory) do
		if isPlaced(uid) then
			table.insert(list, { uid = uid, item = item, income = fighterIncome(item) })
		end
	end
	table.sort(list, function(a, b)
		if a.income ~= b.income then return a.income > b.income end
		return tonumber(a.uid) < tonumber(b.uid)
	end)
	if selectedUid and not (state.Inventory[selectedUid] and isPlaced(selectedUid)) then selectedUid = nil end
	if not selectedUid and list[1] then selectedUid = list[1].uid end
	if #list == 0 then
		label(rankList, "Place fighters on your pads first", UDim2.new(1, 0, 0, 30))
	end
	for i, e in ipairs(list) do
		local f = Config.FighterById[e.item.id]
		local r = RankConfig.Get(e.item.rank)
		local selected = e.uid == selectedUid
		local b = Instance.new("TextButton")
		b.LayoutOrder = i
		b.Size = UDim2.new(1, 0, 0, 44)
		b.Text = ""
		b.AutoButtonColor = true
		b.BackgroundColor3 = selected and Color3.fromRGB(90, 60, 140) or Color3.fromRGB(45, 40, 66)
		b.Parent = rankList
		corner(b, 8)
		if selected then stroke(b, GOLD_LINE, 2) end
		local tag = label(b, r.id, UDim2.fromOffset(40, 32), UDim2.fromOffset(4, 6))
		rankPaint(tag, r)
		local n = label(b, f.name, UDim2.new(1, -52, 0, 22), UDim2.fromOffset(48, 3))
		n.TextXAlignment = LEFT
		local inc = label(b, "+" .. fmt(e.income) .. "/s", UDim2.new(1, -52, 0, 16), UDim2.fromOffset(48, 25), Color3.fromRGB(90, 255, 120))
		inc.TextXAlignment = LEFT
		b.MouseButton1Click:Connect(function()
			if autoRolling then return end
			selectedUid = e.uid
			buildRankList()
			renderRankCard(true)
			renderPity()
		end)
	end
end

-- Auto Roll mini göstəricisi: Rankings bağlı ikən üst panelin ortasının altında fighter + cari rank
local autoMini = Instance.new("TextButton")
autoMini.Name = "AutoRollMini"
autoMini.AnchorPoint = Vector2.new(0.5, 0)
autoMini.Position = UDim2.new(0.5, 0, 0, 58)
autoMini.Size = UDim2.fromOffset(96, 104)
autoMini.BackgroundTransparency = 1
autoMini.Text = ""
autoMini.Visible = false
autoMini.Parent = gui
local miniVp = Instance.new("ViewportFrame")
miniVp.Size = UDim2.fromOffset(96, 96)
miniVp.BackgroundTransparency = 1
miniVp.Ambient = Color3.fromRGB(200, 200, 210)
miniVp.LightColor = Color3.new(1, 1, 1)
miniVp.Parent = autoMini
local miniCam = Instance.new("Camera")
miniCam.Parent = miniVp
miniVp.CurrentCamera = miniCam
local miniRank = label(autoMini, "", UDim2.fromOffset(52, 44), UDim2.new(0.5, -26, 1, -46))

local function setMiniFighter(item)
	for _, c in ipairs(miniVp:GetChildren()) do
		if c:IsA("Model") then c:Destroy() end
	end
	if not item then return end
	local ok, m = pcall(FighterBuilder.Build, item.id, item.level, CFrame.new(), item.variant, item.rank)
	if not ok or not m then return end
	CollectionService:RemoveTag(m, "KFF_Fighter") -- FighterIdle bunu yelləndirməsin
	FighterBuilder.Pose(m)
	local aura = m:FindFirstChild("Aura")
	if aura then aura:Destroy() end
	m.Parent = miniVp
	local cf, size = m:GetBoundingBox()
	local center = cf.Position
	miniCam.CFrame = CFrame.lookAt(center + Vector3.new(0, size.Y * 0.1, -size.Y * 1.1), center)
end

local function updateMini()
	local show = autoRolling and not rankWin.Visible
	autoMini.Visible = show
	if not show then return end
	local item = selectedUid and state.Inventory[selectedUid]
	if item then
		local r = RankConfig.Get(item.rank)
		miniRank.Text = r.id
		rankPaint(miniRank, r)
	end
end

autoMini.MouseButton1Click:Connect(function()
	rankWin.Visible = false
	toggle(rankWin)
end)

-- Rank ekran effektləri (SS və yuxarı): titrəmə, çaxma, böyük rank banneri; UR-da ən güclü
local RunService = game:GetService("RunService")
local RankFXMod = require(Shared:WaitForChild("RankFX"))
local fxGui = Instance.new("ScreenGui")
fxGui.Name = "RankFxGui"
fxGui.ResetOnSpawn = false
fxGui.IgnoreGuiInset = true
fxGui.DisplayOrder = 60
fxGui.Parent = player:WaitForChild("PlayerGui")
local fxFlash = Instance.new("Frame")
fxFlash.Size = UDim2.fromScale(1, 1)
fxFlash.BackgroundTransparency = 1
fxFlash.BorderSizePixel = 0
fxFlash.Parent = fxGui
local fxRays = Instance.new("Frame")
fxRays.AnchorPoint = Vector2.new(0.5, 0.5)
fxRays.Position = UDim2.fromScale(0.5, 0.42)
fxRays.Size = UDim2.fromOffset(900, 900)
fxRays.BackgroundTransparency = 1
fxRays.Visible = false
fxRays.Parent = fxGui
for i = 0, 11 do
	local ray = Instance.new("Frame")
	ray.AnchorPoint = Vector2.new(0.5, 0.5)
	ray.Position = UDim2.fromScale(0.5, 0.5)
	ray.Size = UDim2.new(0, 60, 1, 0)
	ray.Rotation = i * 15
	ray.BorderSizePixel = 0
	ray.Parent = fxRays
	local g = Instance.new("UIGradient")
	g.Rotation = 90
	g.Transparency = NumberSequence.new({ NumberSequenceKeypoint.new(0, 1), NumberSequenceKeypoint.new(0.5, 0.45), NumberSequenceKeypoint.new(1, 1) })
	g.Parent = ray
end
local fxBanner = Instance.new("Frame")
fxBanner.AnchorPoint = Vector2.new(0.5, 0.5)
fxBanner.Position = UDim2.fromScale(0.5, 0.42)
fxBanner.Size = UDim2.fromOffset(520, 240)
fxBanner.BackgroundTransparency = 1
fxBanner.Visible = false
fxBanner.Parent = fxGui
local fxScale = Instance.new("UIScale")
fxScale.Parent = fxBanner
local fxRank = label(fxBanner, "", UDim2.new(1, 0, 0.6, 0), UDim2.new())
fxRank:FindFirstChildOfClass("UIStroke").Thickness = 4
local fxForm = label(fxBanner, "", UDim2.new(1, 0, 0.2, 0), UDim2.fromScale(0, 0.6))
local fxName = label(fxBanner, "", UDim2.new(1, 0, 0.16, 0), UDim2.fromScale(0, 0.82), Color3.fromRGB(230, 230, 240))


local fxToken = 0
local function playRankFx(rankId: string, fighterName: string?)
	local sc = RankFXMod.Screen[rankId]
	if not sc then return end
	local r = RankConfig.Get(rankId)
	fxToken += 1
	local my = fxToken
	-- titrəmə
	require(Shared:WaitForChild("CameraShake")).add(sc.shake * 1.6, sc.time)
	-- çaxma (UR: ağ)
	fxFlash.BackgroundColor3 = sc.epic and Color3.new(1, 1, 1) or r.color
	fxFlash.BackgroundTransparency = sc.flash
	TweenService:Create(fxFlash, TweenInfo.new(sc.epic and 1.2 or 0.5), { BackgroundTransparency = 1 }):Play()
	-- banner
	fxRank.Text = r.id
	rankPaint(fxRank, r)
	fxForm.Text = r.form
	rankPaint(fxForm, r)
	fxName.Text = fighterName or ""
	fxBanner.Visible = true
	fxScale.Scale = sc.epic and 0.2 or 0.5
	TweenService:Create(fxScale, TweenInfo.new(sc.epic and 0.6 or 0.3, Enum.EasingStyle.Back, Enum.EasingDirection.Out),
		{ Scale = sc.epic and 1.25 or 1 }):Play()
	fxRays.Visible = sc.epic == true
	if sc.epic then
		-- UR: fırlanan, rəngi dəyişən işıq şüaları
		task.spawn(function()
			local t0 = os.clock()
			while my == fxToken and os.clock() - t0 < sc.banner do
				fxRays.Rotation = (fxRays.Rotation + 1.2) % 360
				local c = Color3.fromHSV(((os.clock() - t0) * 0.6) % 1, 0.6, 1)
				for _, ray in ipairs(fxRays:GetChildren()) do
					ray.BackgroundColor3 = c
				end
				task.wait(1 / 60)
			end
		end)
	end
	task.delay(sc.banner, function()
		if my ~= fxToken then return end
		TweenService:Create(fxScale, TweenInfo.new(0.25), { Scale = 0 }):Play()
		task.wait(0.26)
		if my == fxToken then
			fxBanner.Visible = false
			fxRays.Visible = false
		end
	end)
end

local setAuto -- aşağıda təyin olunur
local function rollOnce(confirmed: boolean?)
	if not selectedUid or not state.Inventory[selectedUid] then
		toast("Select a fighter first", "error")
		return nil
	end
	local res = request("RankRoll", selectedUid, useBalls, confirmed == true)
	-- S-dən yuxarı rank: server təsdiq istəyir (auto roll dayanır)
	if res and res.confirm then
		if autoRolling then setAuto(false) end
		ConfirmDialog.ask(res.msg or "Rolling will replace this rank. Are you sure?", function()
			rollOnce(true)
		end)
		return res
	end
	if res and res.ok then
		local item = state.Inventory[selectedUid]
		if item then item.rank = res.rank end
		if res.balls then state.DragonBalls = res.balls end
		if RankFXMod.Screen[res.rank] then
			local f = item and Config.FighterById[item.id]
			playRankFx(res.rank, f and f.name)
		end
		renderRankCard(true)
		renderBallToggle()
		updateMini()
	end
	return res
end

ballToggle.MouseButton1Click:Connect(function()
	if autoRolling then return end
	useBalls = not useBalls
	renderBallToggle()
	renderGrades()
	renderRankCard(false)
end)

function setAuto(on)
	autoRolling = on
	autoBtn.Text = on and "Stop" or "Auto Roll"
	if on then
		setMiniFighter(selectedUid and state.Inventory[selectedUid])
	end
	updateMini()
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
		while autoRolling do -- pəncərə bağlansa da davam edir (mini göstərici görünür)
			-- cari rank Auto Stop-da işarəsizdirsə (S+ də olsa) təsdiq soruşulmur, roll davam edir
			local cur = selectedUid and state.Inventory[selectedUid]
			local res = rollOnce(cur ~= nil and cur.rank ~= nil and autoStop[cur.rank] ~= true)
			if not res or not res.ok then break end
			if autoStop[res.rank] then
				local r = RankConfig.Get(res.rank)
				toast("Auto Stop: " .. r.id .. " - " .. r.form, "success")
				break
			end
			task.wait(RankConfig.RollInterval)
		end
		setAuto(false)
	end)
end)

rankWin:GetPropertyChangedSignal("Visible"):Connect(function()
	if rankWin.Visible then
		buildRankList()
		renderRankCard(false)
		renderPity()
		renderBallToggle()
		renderGrades()
	end
	updateMini()
end)


-- Geri sayım (hər saniyə) ----------------------------------------------------
task.spawn(function()
	while true do
		for slot, lbl in pairs(eggLabels) do
			if lbl.Parent then
				lbl.Text = "Ready in " .. formatTime(eggRemaining(slot))
			end
		end
		task.wait(1)
	end
end)

DataEvent.OnClientEvent:Connect(function(data)
	state = data
	state.EggsAt = os.clock()
	state.Capsules = state.Capsules or {}
	state.Eggs = state.Eggs or {}
	showCoins(data.Coins, data.Income)
	incomeLabel.Text = "+" .. fmt(data.Income) .. " " .. CUR .. "/s"
	state.Owned = state.Owned or {}
	refreshShopAffordability()
	refreshPasses()
	refreshUpgrades()
	local key = inventoryKey()
	if key ~= lastInvKey then
		lastInvKey = key
		buildInventory()
		if rankWin.Visible then buildRankList() end
	end
	if rankWin.Visible then
		renderRankCard(false)
		renderPity()
		renderBallToggle()
	end
	local ck = capsuleKey()
	if ck ~= capKeyLast then
		capKeyLast = ck
		buildCapsules()
	end
end)

buildInventory()
buildCapsules()
invWin:GetPropertyChangedSignal("Visible"):Connect(function()
	if invWin.Visible and invWin:GetAttribute("Stale") then buildInventory() end
end)

-- Kapsul açılış reveal-ı (pad-da yumurta açılanda server göndərir)
-- Növbə: eyni anda açılanlardan ən yaxşısı tam ekran, qalanları bildirişdə. Döyüş / kat-səhnə vaxtı yalnız bildiriş.
;(function()
	local queue = {}
	local running = false
	local function busyNow(): boolean
		for _, a in ipairs({ "LegendaryState", "BlackGokuState", "InTimeChamber", "KFF_InCosmos" }) do
			if player:GetAttribute(a) then return true end
		end
		if player:GetAttribute("ToP") == "Fight" then return true end
		local pg = player.PlayerGui
		local tower = pg:FindFirstChild("TowerBattle")
		if (tower and tower.Enabled) or pg:FindFirstChild("KFF_LoadingCutscene") then return true end
		local cam = workspace.CurrentCamera
		return cam ~= nil and cam.CameraType == Enum.CameraType.Scriptable
	end
	local function score(e): number
		local f = Config.FighterById[e.result.fighterId]
		local v = Config.VariantById[e.result.variant or "Normal"]
		return (f and Config.RarityById[f.rarity].order or 0) * 10 + (v and v.order or 1)
	end
	local function brief(list)
		for i = 1, #list, 3 do
			local names = {}
			for j = i, math.min(i + 2, #list) do
				local f = Config.FighterById[list[j].result.fighterId]
				if f then table.insert(names, f.name .. " (" .. f.rarity .. ")") end
			end
			toast("Hatched: " .. table.concat(names, ", "), "success")
			if i + 3 <= #list then task.wait(1.6) end
		end
	end
	Remotes:WaitForChild("CapsuleRevealed").OnClientEvent:Connect(function(capsuleId, result)
		local cube = Config.CapsuleById[capsuleId]
		if not (cube and type(result) == "table" and result.ok and Config.FighterById[result.fighterId]) then return end
		table.insert(queue, { cube = cube, result = result })
		if running then return end
		running = true
		task.wait(0.15) -- eyni saniyədə açılanları bir yerə yığ
		while #queue > 0 do
			local list = queue
			queue = {}
			table.sort(list, function(a, b) return score(a) > score(b) end)
			local ok, err = pcall(function()
				if busyNow() then
					brief(list)
					return
				end
				local best = table.remove(list, 1)
				playReveal(best.cube, best.result)
				brief(list)
			end)
			if not ok then warn("[KFF] reveal failed", err) end
		end
		running = false
	end)
	-- reveal gedərkən boss döyüşü başlasa, kart ekranı örtmür
	for _, a in ipairs({ "LegendaryState", "BlackGokuState" }) do
		player:GetAttributeChangedSignal(a):Connect(function()
			if player:GetAttribute(a) then overlay.Visible = false end
		end)
	end
end)()

-- Upgrade buttons (hooked here, after request() and toast() exist)
for _, info in pairs(upgCards) do
	info.buy.MouseButton1Click:Connect(function()
		local u = info.upgrade
		local r = request("BuyUpgrade", u.key)
		if r and r.ok then toast(u.name .. " is now level " .. r.level .. "!", "success") end
	end)
end
refreshUpgrades()

-- Bottom dock ------------------------------------------------------------------
-- Big quick buttons along the bottom centre with red badge dots. They open the same windows as the side menu;
-- Index is opened through SideButtons attrs DockOpen/DockSeq (IndexUI listens). IndexUI sets dock attr IndexBadge.
-- (own function scope: this script is close to Luau's 200-locals limit)
;(function()
local dock = Instance.new("Frame")
dock.Name = "BottomDock"
dock.AnchorPoint = Vector2.new(0.5, 1)
dock.Position = UDim2.new(0.5, 0, 1, -10)
dock.BackgroundTransparency = 1
dock.Parent = gui
local dockScale = Instance.new("UIScale")
dockScale.Parent = dock
local dockList = Instance.new("UIListLayout")
dockList.FillDirection = Enum.FillDirection.Horizontal
dockList.HorizontalAlignment = Enum.HorizontalAlignment.Center
dockList.VerticalAlignment = Enum.VerticalAlignment.Bottom
dockList.Padding = UDim.new(0, 8)
dockList.SortOrder = Enum.SortOrder.LayoutOrder
dockList.Parent = dock

local DOCK_SIZE = 70
local dockBadges = {}
local function dockButton(order, key, text, color, onClick)
	-- text = "icon\nName": the name goes to the button label (bottom), the icon gets its own big label
	local icon, word = string.match(text, "^(.-)\n(.*)$")
	local b = button(dock, word or text, UDim2.fromOffset(DOCK_SIZE, DOCK_SIZE), nil, color)
	b.Name = "Dock" .. key
	b.LayoutOrder = order
	ButtonStyle.addShine(b)
	local face = b:FindFirstChild("Face")
	local lab = face and face:FindFirstChild("Label")
	if lab and icon then
		lab.AnchorPoint = Vector2.new(0, 1)
		lab.Position = UDim2.fromScale(0, 1)
		lab.Size = UDim2.fromScale(1, 0.36)
		local ic = Instance.new("TextLabel")
		ic.Name = "Icon"
		ic.BackgroundTransparency = 1
		ic.Position = UDim2.fromScale(0.15, 0.04)
		ic.Size = UDim2.fromScale(0.7, 0.58)
		ic.Font = FONT
		ic.TextScaled = true
		ic.Text = icon
		ic.ZIndex = lab.ZIndex
		ic.Parent = face
	end
	local badge = Instance.new("TextLabel")
	badge.Name = "Badge"
	badge.AnchorPoint = Vector2.new(0.5, 0.5)
	badge.Position = UDim2.new(1, -6, 0, 6)
	badge.Size = UDim2.fromOffset(26, 26)
	badge.BackgroundColor3 = Color3.fromRGB(235, 50, 60)
	badge.Font = FONT
	badge.TextScaled = true
	badge.TextColor3 = Color3.new(1, 1, 1)
	badge.ZIndex = b.ZIndex + 10
	badge.Visible = false
	badge.Parent = b
	corner(badge, 13)
	stroke(badge, Color3.new(1, 1, 1), 2)
	UIFx.pulse(badge, 0.12, 0.5)
	dockBadges[key] = badge
	b.MouseButton1Click:Connect(onClick)
	return b
end
-- activeName must be a real side-button name: ClientUI closes its own windows (deferred) for any other name
local function dockSignal(activeName)
	side:SetAttribute("ActiveButton", activeName)
	side:SetAttribute("ActiveSeq", (side:GetAttribute("ActiveSeq") or 0) + 1)
	setMenu(false)
end
dockButton(1, "Shop", "🎁\nShop", Color3.fromRGB(255, 160, 40), function() dockSignal("CapsulesButton"); toggle(shopWin) end)
dockButton(2, "Fighters", "🥋\nFighters", Color3.fromRGB(80, 170, 255), function() dockSignal("FightersButton"); toggle(invWin) end)
dockButton(3, "Index", "📖\nIndex", Color3.fromRGB(70, 200, 170), function()
	dockSignal("IndexButton")
	for _, w in ipairs({ rankWin, shopWin, capWin, invWin, passWin, upgWin }) do w.Visible = false end
	side:SetAttribute("DockOpen", "Index")
	side:SetAttribute("DockSeq", (side:GetAttribute("DockSeq") or 0) + 1)
end)
dockButton(4, "Upgrades", "⬆\nUpgrade", Color3.fromRGB(60, 160, 230), function() dockSignal("UpgradesButton"); toggle(upgWin) end)
dockButton(5, "Best", "⭐\nBest", Color3.fromRGB(255, 200, 60), function()
	local res = request("PlaceBest")
	if res and res.ok then toast("Best fighters equipped!", "success") end
end)
dock.Size = UDim2.fromOffset(5 * DOCK_SIZE + 4 * 8, DOCK_SIZE)
-- one place per button: what the dock has is hidden in the side menu (the ☰ Menu keeps the rest).
-- Hidden, not destroyed: IndexUI and other scripts still hook these buttons by name.
for _, b in ipairs({ shopBtn, invBtn, indexBtn, upgBtn, equipBestBtn }) do b.Visible = false end
task.defer(fitSide)

local function setBadge(key, n)
	local b = dockBadges[key]
	if not b then return end
	n = tonumber(n) or 0
	b.Visible = n > 0
	b.Text = n > 9 and "9+" or tostring(n)
end

local function count(t)
	local n = 0
	for _ in pairs(t or {}) do n += 1 end
	return n
end
local function refreshDock()
	-- Fighters: idle fighters that could go on a free pad
	local free = (state.UnlockedSlots or 0) - count(state.Placed) - count(state.Eggs)
	local idle = count(state.Inventory) - count(state.Placed)
	setBadge("Fighters", math.max(0, math.min(free, idle)))
	-- Upgrades: how many you can afford right now
	local afford = 0
	for _, u in ipairs(Config.Upgrades) do
		local cost = Config.UpgradeCost(u.key, (state.Upgrades or {})[u.key] or 0)
		if cost and (state.Coins or 0) >= cost then afford += 1 end
	end
	setBadge("Upgrades", afford)
	setBadge("Index", dock:GetAttribute("IndexBadge") or 0)
end
dock:GetAttributeChangedSignal("IndexBadge"):Connect(refreshDock)
DataEvent.OnClientEvent:Connect(function() task.defer(refreshDock) end)
refreshDock()

-- fit: shrink on narrow screens, keep clear of the bottom-left Extras row and right-side buttons
local function fitDock()
	local gs = gui:FindFirstChildOfClass("UIScale")
	local k = (gs and gs.Scale > 0) and gs.Scale or 1
	local W = gui.AbsoluteSize.X / k
	if W <= 0 then return end
	local need = dock.Size.X.Offset
	dockScale.Scale = math.clamp((W - 2 * 230) / need, 0.55, 1)
end
gui:GetPropertyChangedSignal("AbsoluteSize"):Connect(fitDock)
fitDock()
-- toasts sit above the dock
toastHolder.Position = UDim2.new(0.5, 0, 1, -(DOCK_SIZE + 24))
end)()
