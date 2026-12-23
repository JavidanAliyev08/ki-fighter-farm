-- LocalScript: StarterPlayerScripts/WeaponUI
-- Weapon Shop pəncərəsi: sol = cari stok (hər 15 dəq yenilənir, Ki ilə Buy), sağ = sahib olunan silahlar + Equip.
-- Equip -> fighter seçimi (güclüdən zəifə). Açılış: xəritədəki WeaponShop stendinin "OpenWeaponShop" promptu.
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")

local player = Players.LocalPlayer
local Shared = ReplicatedStorage:WaitForChild("Shared")
local Config = require(Shared:WaitForChild("GameConfig"))
local WeaponConfig = require(Shared:WaitForChild("WeaponConfig"))
local ConfirmDialog = require(Shared:WaitForChild("ConfirmDialog"))
local TowerConfig = require(Shared:WaitForChild("TowerConfig"))
local ButtonStyle = require(Shared:WaitForChild("ButtonStyle"))
local PanelStyle = require(Shared:WaitForChild("PanelStyle"))
local Remotes = ReplicatedStorage:WaitForChild("Remotes")
local RequestFn = Remotes:WaitForChild("Request")
local DataEvent = Remotes:WaitForChild("DataUpdate")

local fmt = Config.FormatNumber
local fmtKi = Config.FormatKi or fmt -- Ki (pul) üçün; fmt = Power, say, XP
local FONT = Enum.Font.FredokaOne
local PANEL = Color3.fromRGB(40, 37, 58)
local CARD = Color3.fromRGB(28, 26, 40)
local ROW = Color3.fromRGB(22, 20, 32)
local ACCENT = Color3.fromRGB(230, 70, 60)
local GOLD = Color3.fromRGB(255, 215, 80)

local state = {
	coins = 0,
	weapons = { Owned = {}, Seen = {}, Wins = 0, Stock = { Window = 0, Bought = {} }, Secret = {} },
	inventory = {},
	placed = {},
	picking = nil, -- Equip üçün seçilən silah id-si
}

-- UI helpers ----------------------------------------------------------------
local function corner(p, r)
	local c = Instance.new("UICorner"); c.CornerRadius = r or UDim.new(0, 10); c.Parent = p
	return c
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
local function scroller(parent, size, pos)
	local s = Instance.new("ScrollingFrame")
	s.BackgroundTransparency = 1
	s.BorderSizePixel = 0
	s.Position = pos
	s.Size = size
	s.AutomaticCanvasSize = Enum.AutomaticSize.Y
	s.CanvasSize = UDim2.new()
	s.ScrollBarThickness = 6
	s.Parent = parent
	local l = Instance.new("UIListLayout")
	l.Padding = UDim.new(0, 6)
	l.SortOrder = Enum.SortOrder.LayoutOrder
	l.Parent = s
	return s
end
local function clear(container)
	for _, c in ipairs(container:GetChildren()) do
		if c:IsA("GuiObject") then c:Destroy() end
	end
end

-- Secret (rainbow) gradientləri fırlanır
local rainbowGrads = setmetatable({}, { __mode = "k" })
local function rainbowGradient(parent)
	local g = Instance.new("UIGradient")
	local keys = {}
	for i = 0, 6 do
		table.insert(keys, ColorSequenceKeypoint.new(i / 6, Color3.fromHSV(i / 6, 0.75, 1)))
	end
	g.Color = ColorSequence.new(keys)
	g.Parent = parent
	rainbowGrads[g] = true
	return g
end
RunService.RenderStepped:Connect(function()
	local off = (os.clock() * 0.35) % 2 - 1
	for g in pairs(rainbowGrads) do
		if g.Parent then g.Offset = Vector2.new(off, 0) end
	end
end)

local function paintTier(textObj, w)
	local t = WeaponConfig.TierById[w.tier]
	textObj.TextColor3 = t.color
	if t.rainbow then rainbowGradient(textObj) end
end

-- Silah nişanı: iki rəngli kvadrat + diaqonal "tiyə"
local function weaponIcon(parent, w, size, pos)
	local c = frame(parent, size, pos, Color3.new(1, 1, 1))
	corner(c, UDim.new(0, 8))
	local ar = Instance.new("UIAspectRatioConstraint"); ar.Parent = c
	local g = Instance.new("UIGradient"); g.Rotation = 45
	g.Color = ColorSequence.new(w.color, w.color2); g.Parent = c
	local blade = frame(c, UDim2.new(0.16, 0, 0.9, 0), UDim2.fromScale(0.42, 0.05), Color3.fromRGB(245, 245, 255))
	blade.Rotation = 45
	corner(blade, UDim.new(1, 0))
	local st = Instance.new("UIStroke"); st.Thickness = 2; st.Color = WeaponConfig.TierById[w.tier].color; st.Parent = c
	return c
end

-- Window --------------------------------------------------------------------
local gui = Instance.new("ScreenGui")
gui.Name = "WeaponUI"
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
local header = PanelStyle.window(win, ACCENT, "Weapon Shop", "⚔️")
PanelStyle.shadow(win, 10, 0.5)
local closeBtn = button(header, "X", UDim2.new(0, 42, 0, 40), UDim2.new(1, -48, 0, 4), Color3.fromRGB(230, 70, 70))

-- Sol: stok
local main = frame(win, UDim2.new(0.58, -18, 1, -80), UDim2.new(0, 12, 0, 68), CARD, 0.2)
corner(main, UDim.new(0, 12))
local stockTitle = label(main, "Stock", UDim2.new(0.5, 0, 0, 28), UDim2.new(0.03, 0, 0, 6))
stockTitle.TextXAlignment = Enum.TextXAlignment.Left
local timerLabel = label(main, "", UDim2.new(0.45, 0, 0, 24), UDim2.new(0.52, 0, 0, 8), GOLD)
timerLabel.TextXAlignment = Enum.TextXAlignment.Right
local stockList = scroller(main, UDim2.new(1, -12, 1, -72), UDim2.new(0, 6, 0, 40))
label(main, "Want more weapons? Beat Tenkaichi Budokai boss rounds - bosses drop weapons!",
	UDim2.new(0.94, 0, 0, 20), UDim2.new(0.03, 0, 1, -26), Color3.fromRGB(190, 190, 210))

-- Sağ: sahib olunan silahlar
local side = frame(win, UDim2.new(0.42, -12, 1, -80), UDim2.new(0.58, 0, 0, 68), CARD, 0.2)
corner(side, UDim.new(0, 12))
label(side, "My Weapons", UDim2.new(0.9, 0, 0, 28), UDim2.new(0.05, 0, 0, 6))
local ownedList = scroller(side, UDim2.new(1, -12, 1, -48), UDim2.new(0, 6, 0, 42))

-- Fighter seçimi (Equip)
local picker = frame(win, UDim2.new(1, -24, 1, -80), UDim2.new(0, 12, 0, 68), CARD, 0)
picker.Visible = false
picker.ZIndex = 5
corner(picker, UDim.new(0, 12))
local pickTitle = label(picker, "", UDim2.new(0.75, 0, 0, 28), UDim2.new(0.03, 0, 0, 8))
pickTitle.TextXAlignment = Enum.TextXAlignment.Left
local pickBack = button(picker, "Back", UDim2.new(0, 90, 0, 34), UDim2.new(1, -100, 0, 6), Color3.fromRGB(90, 90, 120))
local pickList = scroller(picker, UDim2.new(1, -12, 1, -54), UDim2.new(0, 6, 0, 48))

local statusLabel = label(win, "", UDim2.new(0.6, 0, 0, 22), UDim2.new(0.2, 0, 1, -24), Color3.fromRGB(255, 120, 120))
local function setStatus(text, good)
	statusLabel.Text = text or ""
	statusLabel.TextColor3 = good and Color3.fromRGB(110, 255, 120) or Color3.fromRGB(255, 120, 120)
	if text and text ~= "" then
		task.delay(3, function()
			if statusLabel.Text == text then statusLabel.Text = "" end
		end)
	end
end

local function request(action, ...)
	local ok, res = pcall(RequestFn.InvokeServer, RequestFn, action, ...)
	if not ok or type(res) ~= "table" then
		setStatus("Request failed")
		return nil
	end
	if not res.ok then setStatus(res.msg or "Failed") end
	return res.ok and res or nil
end

-- Fighterə taxma: fighterdə köhnə silah varsa əvvəl təsdiq soruşur
local function equipFlow(uid: string, id: string, name: string)
	local ok, res = pcall(RequestFn.InvokeServer, RequestFn, "WeaponEquip", uid, id, false)
	if not ok or type(res) ~= "table" then setStatus("Request failed") return end
	if res.confirm then
		ConfirmDialog.ask(res.msg or "Previous weapon will be deleted. Are you sure?", function()
			if request("WeaponEquip", uid, id, true) then setStatus(name .. " equipped!", true) end
		end)
		return
	end
	if res.ok then setStatus(name .. " equipped!", true)
	else setStatus(res.msg or "Failed") end
end

-- Hesablar ------------------------------------------------------------------
local function serverNow(): number
	return workspace:GetServerTimeNow()
end

local function boughtIn(window: number)
	local st = state.weapons.Stock
	if type(st) == "table" and st.Window == window and type(st.Bought) == "table" then return st.Bought end
	return {}
end

local function equippedCount(id: string): number
	local n = 0
	for _, item in pairs(state.inventory) do
		if item.weapon == id then n += 1 end
	end
	return n
end

local function fighterName(item): string
	local f = Config.FighterById[item.id]
	local ok, name = pcall(Config.DisplayName, item.id, item.variant)
	return (ok and name) or (f and f.name) or tostring(item.id)
end

-- Stok siyahısı -------------------------------------------------------------
local stockSig = ""
local function rebuildStock(force: boolean?)
	local window = WeaponConfig.Window(serverNow())
	local stock = WeaponConfig.Stock(window)
	local bought = boughtIn(window)
	local sig = tostring(window) .. "x" .. Config.KiMult()
	for _, w in ipairs(WeaponConfig.List) do
		if w.price then
			sig ..= "|" .. w.id .. (stock[w.id] or 0) .. "-" .. (bought[w.id] or 0) .. (state.coins >= w.price and "y" or "n")
		end
	end
	if sig == stockSig and not force then return end
	stockSig = sig
	clear(stockList)
	-- bütün satılan silahlar görünür; stokda olmayanlar "No Stock"
	for _, w in ipairs(WeaponConfig.List) do
		if w.price then
			local qty = stock[w.id] or 0
			local left = math.max(0, qty - (bought[w.id] or 0))
			local row = frame(stockList, UDim2.new(1, -8, 0, 70), nil, ROW)
			row.LayoutOrder = w.order
			corner(row, UDim.new(0, 10))
			local st = Instance.new("UIStroke"); st.Color = WeaponConfig.TierById[w.tier].color; st.Thickness = 2
			st.Transparency = left > 0 and 0 or 0.6; st.Parent = row
			weaponIcon(row, w, UDim2.fromOffset(50, 50), UDim2.fromOffset(10, 10))
			local name = label(row, w.name, UDim2.new(1, -200, 0, 22), UDim2.fromOffset(70, 6))
			name.TextXAlignment = Enum.TextXAlignment.Left
			local stockText = qty == 0 and "No Stock" or (left .. "/" .. qty .. " in stock")
			local tier = label(row, w.tier .. "  •  " .. stockText .. "  •  " .. fmtKi(w.price) .. " Ki", UDim2.new(1, -200, 0, 16), UDim2.fromOffset(70, 29), Color3.fromRGB(200, 200, 215))
			tier.TextXAlignment = Enum.TextXAlignment.Left
			paintTier(tier, w)
			local bonus = label(row, WeaponConfig.BonusText(w), UDim2.new(1, -200, 0, 14), UDim2.fromOffset(70, 49), GOLD)
			bonus.TextXAlignment = Enum.TextXAlignment.Left
			local can = left > 0 and state.coins >= w.price
			local btnText = qty == 0 and "No Stock" or (left > 0 and (fmtKi(w.price) .. " Ki") or "Sold Out")
			local b = button(row, btnText, UDim2.fromOffset(116, 44), UDim2.new(1, -124, 0.5, -22),
				can and Color3.fromRGB(60, 170, 90) or Color3.fromRGB(110, 100, 110))
			if left <= 0 then
				b.AutoButtonColor = false
				row.BackgroundTransparency = 0.35
			end
			b.Activated:Connect(function()
				if left <= 0 then return end
				local res = request("WeaponBuy", w.id)
				if res then setStatus("Bought " .. w.name .. "! Equip it on a fighter →", true) end
			end)
		end
	end
end

-- Fighter seçimi --------------------------------------------------------------
local pickSig = ""
local function rebuildPicker(force: boolean?)
	local id = state.picking
	local w = WeaponConfig.Get(id)
	if not w then picker.Visible = false return end
	local free = (state.weapons.Owned[id] or 0) - equippedCount(id)
	-- yalnız dəyişəndə yenidən qur (DataUpdate hər saniyə gəlir, düymələr itməsin)
	local sig = id .. "|" .. free
	for uid, item in pairs(state.inventory) do
		sig ..= "|" .. uid .. ":" .. tostring(item.weapon) .. ":" .. tostring(item.level) .. ":" .. tostring(item.rank)
	end
	for slot, uid in pairs(state.placed) do sig ..= "|p" .. slot .. "=" .. uid end
	if sig == pickSig and not force then return end
	pickSig = sig
	pickTitle.Text = "Equip " .. w.name .. "  (" .. free .. " free)"
	clear(pickList)
	local placed = {}
	for _, uid in pairs(state.placed) do placed[uid] = true end
	-- yalnız pad-da olan (equipped) fighterlər
	local list = {}
	for uid, item in pairs(state.inventory) do
		if placed[uid] then
			table.insert(list, { uid = uid, item = item, p = TowerConfig.ItemPower(item), placed = true })
		end
	end
	-- pad-dakılar əvvəl, sonra güclüdən zəifə
	table.sort(list, function(a, b)
		if (a.placed and true or false) ~= (b.placed and true or false) then return a.placed == true end
		return a.p > b.p
	end)
	for i, e in ipairs(list) do
		local row = frame(pickList, UDim2.new(1, -8, 0, 52), nil, ROW)
		row.LayoutOrder = i
		row.ZIndex = 6
		corner(row, UDim.new(0, 10))
		local cur = WeaponConfig.Get(e.item.weapon)
		local n = label(row, fighterName(e.item) .. "  Lv" .. (e.item.level or 1) .. "  [" .. tostring(e.item.rank or "E") .. "]"
			.. (e.placed and "  •  On pad" or ""), UDim2.new(1, -170, 0, 22), UDim2.fromOffset(12, 5))
		n.TextXAlignment = Enum.TextXAlignment.Left
		n.ZIndex = 7
		local info = label(row, "⚡ " .. fmt(e.p) .. "   •   " .. (cur and ("Weapon: " .. cur.name) or "No weapon"),
			UDim2.new(1, -170, 0, 16), UDim2.fromOffset(12, 30), cur and WeaponConfig.TierColor(cur.id) or Color3.fromRGB(170, 170, 185))
		info.TextXAlignment = Enum.TextXAlignment.Left
		info.ZIndex = 7
		local has = e.item.weapon == id
		local b = button(row, has and "Equipped" or "Equip", UDim2.fromOffset(140, 38), UDim2.new(1, -148, 0.5, -19),
			(has or free <= 0) and Color3.fromRGB(110, 100, 110) or Color3.fromRGB(60, 170, 90))
		b.ZIndex = 7
		b.Activated:Connect(function()
			if has then return end
			equipFlow(e.uid, id, w.name)
		end)
	end
	if #list == 0 then
		local l = label(pickList, "Place fighters on your pads first.", UDim2.new(1, -8, 0, 30), nil, Color3.fromRGB(190, 190, 205))
		l.ZIndex = 7
	end
end

-- Sahib olunan silahlar -----------------------------------------------------
local ownedSig = ""
local function rebuildOwned()
	local wp = state.weapons
	local sig = ""
	for _, w in ipairs(WeaponConfig.List) do sig ..= "|" .. (wp.Owned[w.id] or 0) .. "-" .. equippedCount(w.id) end
	if sig == ownedSig then return end
	ownedSig = sig
	clear(ownedList)
	local any = false
	for i = #WeaponConfig.List, 1, -1 do
		local w = WeaponConfig.List[i]
		local owned = wp.Owned[w.id] or 0
		if owned > 0 or w.secret then
			any = any or owned > 0
			local row = frame(ownedList, UDim2.new(1, -8, 0, 66), nil, ROW)
			row.LayoutOrder = #WeaponConfig.List - i
			corner(row, UDim.new(0, 10))
			local st = Instance.new("UIStroke"); st.Color = WeaponConfig.TierById[w.tier].color; st.Thickness = 2
			st.Transparency = owned > 0 and 0 or 0.6; st.Parent = row
			weaponIcon(row, w, UDim2.fromOffset(42, 42), UDim2.fromOffset(8, 12))
			local name = label(row, owned > 0 and w.name or "??? (Secret)", UDim2.new(1, -150, 0, 20), UDim2.fromOffset(58, 5))
			name.TextXAlignment = Enum.TextXAlignment.Left
			if owned > 0 then paintTier(name, w) else name.TextColor3 = Color3.fromRGB(150, 150, 165) end
			local used = equippedCount(w.id)
			local info = label(row, owned > 0 and (w.tier .. "  •  " .. used .. "/" .. owned .. " equipped") or w.secret,
				UDim2.new(1, -150, 0, 15), UDim2.fromOffset(58, 27), Color3.fromRGB(190, 190, 205))
			info.TextXAlignment = Enum.TextXAlignment.Left
			local bonus = label(row, WeaponConfig.BonusText(w), UDim2.new(1, -150, 0, 13), UDim2.fromOffset(58, 45), GOLD)
			bonus.TextXAlignment = Enum.TextXAlignment.Left
			if owned > 0 then
				local b = button(row, "Equip", UDim2.fromOffset(84, 36), UDim2.new(1, -92, 0.5, -18), Color3.fromRGB(60, 140, 220))
				b.Activated:Connect(function()
					state.picking = w.id
					picker.Visible = true
					rebuildPicker(true)
				end)
			end
		end
	end
	if not any then
		local l = label(ownedList, "No weapons yet - buy one from the stock!", UDim2.new(1, -8, 0, 26), nil, Color3.fromRGB(190, 190, 205))
		l.LayoutOrder = -1
	end
end

-- Taymer: pəncərədə və xəritədəki yazıda ----------------------------------------
local function restockText(): string
	local now = serverNow()
	local left = math.max(0, math.ceil(WeaponConfig.WindowEnds(WeaponConfig.Window(now)) - now))
	return string.format("Restock in %d:%02d", left // 60, left % 60)
end

task.spawn(function()
	while true do
		local text = restockText()
		timerLabel.Text = "⏳ " .. text
		local shop = workspace:FindFirstChild("WeaponShop")
		local sub = shop and shop:FindFirstChild("Restock", true)
		if sub and sub:IsA("TextLabel") then sub.Text = text end
		if win.Visible then rebuildStock() end
		task.wait(1)
	end
end)

-- Açılış ---------------------------------------------------------------------
local function openWin()
	win.Visible = true
	picker.Visible = false
	ownedSig = ""
	rebuildStock(true)
	rebuildOwned()
end
closeBtn.Activated:Connect(function()
	win.Visible = false
end)
pickBack.Activated:Connect(function()
	picker.Visible = false
	state.picking = nil
end)

game:GetService("ProximityPromptService").PromptTriggered:Connect(function(prompt)
	if prompt.Name == "OpenWeaponShop" and not win.Visible then
		openWin()
	end
end)

-- Data ----------------------------------------------------------------------
DataEvent.OnClientEvent:Connect(function(d)
	if type(d) ~= "table" then return end
	state.coins = d.Coins or state.coins
	if type(d.Inventory) == "table" then state.inventory = d.Inventory end
	if type(d.Placed) == "table" then state.placed = d.Placed end
	if type(d.Weapons) == "table" then
		d.Weapons.Owned = d.Weapons.Owned or {}
		state.weapons = d.Weapons
	end
	if win.Visible then
		rebuildStock()
		rebuildOwned()
		if picker.Visible then rebuildPicker() end
	end
end)
