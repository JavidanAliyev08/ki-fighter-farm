-- src-managed: Inventory (E). Fighters, capsules and weapons share one window.
--  * Capsules: "Place" -> ilk boş pad-a, "Pick Pad" -> HeldPlace.client.lua pad seçmə rejimi (LocalPlayer attr InvHeld).
--  * Weapons: "Equip" -> fighter siyahısı (Actions.WeaponEquip), "Pick Pad" -> pad-dakı fighterə (PlaceHeld).
--  * E: yaxında ProximityPrompt görünürsə (onun da düyməsi E-dir) açılmır. Menyu M-dədir (ClientUI).
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local UserInputService = game:GetService("UserInputService")
local ProximityPromptService = game:GetService("ProximityPromptService")

local player = Players.LocalPlayer
local Shared = ReplicatedStorage:WaitForChild("Shared")
local Config = require(Shared:WaitForChild("GameConfig"))
local WeaponConfig = require(Shared:WaitForChild("WeaponConfig"))
local ButtonStyle = require(Shared:WaitForChild("ButtonStyle"))
local ConfirmDialog = require(Shared:WaitForChild("ConfirmDialog"))
local Remotes = ReplicatedStorage:WaitForChild("Remotes")
local RequestFn = Remotes:WaitForChild("Request")
local DataEvent = Remotes:WaitForChild("DataUpdate")

local FONT = Enum.Font.FredokaOne
local PANEL = Color3.fromRGB(40, 37, 58)
local DARK = Color3.fromRGB(28, 26, 40)
local ACCENT = Color3.fromRGB(150, 95, 60)

local data = nil
local tab = "Fighters"
local busy = false

-- helpers --------------------------------------------------------------------
local function corner(p, r)
	local c = Instance.new("UICorner"); c.CornerRadius = UDim.new(0, r or 10); c.Parent = p
end
local function stroke(p, color, t)
	local s = Instance.new("UIStroke"); s.Color = color or Color3.new(0, 0, 0); s.Thickness = t or 2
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
	b.BackgroundColor3 = color or Color3.fromRGB(80, 170, 255)
	b.TextColor3 = Color3.new(1, 1, 1)
	b.Parent = parent
	pcall(ButtonStyle.apply, b, b.BackgroundColor3)
	local pad = Instance.new("UIPadding")
	pad.PaddingTop = UDim.new(0, 3); pad.PaddingBottom = UDim.new(0, 3)
	pad.PaddingLeft = UDim.new(0, 5); pad.PaddingRight = UDim.new(0, 5)
	pad.Parent = b
	return b
end

-- GUI ------------------------------------------------------------------------
local gui = Instance.new("ScreenGui")
gui.Name = "InventoryUI"
gui.ResetOnSpawn = false
gui.ZIndexBehavior = Enum.ZIndexBehavior.Sibling
gui.DisplayOrder = 5
gui.IgnoreGuiInset = true
gui.Parent = player:WaitForChild("PlayerGui")

local win = Instance.new("Frame")
win.Name = "Window"
win.AnchorPoint = Vector2.new(0.5, 0.5)
win.Position = UDim2.fromScale(0.5, 0.5)
win.Size = UDim2.fromScale(1, 1) -- tam ekran
win.BackgroundColor3 = PANEL
win.Visible = false
win.Parent = gui
require(Shared:WaitForChild("UIFx")).nameWindow(win, "Inventory") -- MusicDirector song

local header = Instance.new("Frame")
header.Position = UDim2.fromOffset(0, 36) -- Roblox top bar-ın altı
header.Size = UDim2.new(1, 0, 0, 48)
header.BackgroundColor3 = ACCENT
header.Parent = win
local title = label(header, "🎒 Inventory", UDim2.new(1, -120, 0, 34), UDim2.new(0, 14, 0, 7))
title.Name = "InventoryTitle"
title.TextXAlignment = Enum.TextXAlignment.Left
local closeBtn = button(header, "X", UDim2.fromOffset(40, 36), UDim2.new(1, -56, 0, 6), Color3.fromRGB(230, 70, 70))

local tabsRow = Instance.new("Frame")
tabsRow.BackgroundTransparency = 1
tabsRow.Position = UDim2.new(0, 12, 0, 92)
tabsRow.Size = UDim2.new(1, -24, 0, 36)
tabsRow.Parent = win
local tl = Instance.new("UIListLayout"); tl.FillDirection = Enum.FillDirection.Horizontal
tl.Padding = UDim.new(0, 8); tl.Parent = tabsRow
tabsRow.Name = "Tabs"
tabsRow.Size = UDim2.new(0.75, -26, 0, 40)
tl.SortOrder = Enum.SortOrder.LayoutOrder
local fighterTab = button(tabsRow, "Fighters", UDim2.new(1/3, -6, 1, 0), nil, Color3.fromRGB(80, 170, 255))
local capTab = button(tabsRow, "Capsules", UDim2.new(1/3, -6, 1, 0), nil, Color3.fromRGB(255, 120, 200))
local wepTab = button(tabsRow, "Weapons", UDim2.new(1/3, -6, 1, 0), nil, Color3.fromRGB(150, 90, 255))
for order, b in ipairs({fighterTab, capTab, wepTab}) do
	b.Name = b.Text .. "Tab"
	b.LayoutOrder = order
end
tabsRow:SetAttribute("SelectedTab", tab)
local fighters = Instance.new("Frame")
fighters.Name = "FightersPage"
fighters.BackgroundTransparency = 1
fighters.Position = UDim2.fromOffset(12, 140)
fighters.Size = UDim2.new(1, -24, 1, -185)
fighters.Visible = false
fighters.Parent = win
local bestBtn = button(win, "Equip Best", UDim2.new(0.24, -8, 0, 40), UDim2.new(0.76, -4, 0, 92), Color3.fromRGB(255, 171, 30))
bestBtn.Name = "EquipBestButton"
local stats = label(header, "", UDim2.new(0.54, -80, 1, -16), UDim2.new(0.46, 0, 0, 8))
stats.Name = "RosterStats"
stats.TextXAlignment = Enum.TextXAlignment.Right
Instance.new("UITextSizeConstraint", stats).MaxTextSize = 19

local status = label(win, "", UDim2.new(1, -24, 0, 22), UDim2.new(0, 12, 1, -130), Color3.fromRGB(255, 230, 140))

local body = Instance.new("ScrollingFrame")
body.BackgroundTransparency = 1
body.BorderSizePixel = 0
body.Position = UDim2.new(0, 12, 0, 136)
body.Size = UDim2.new(1, -24, 1, -272) -- altda Inventory düyməsinə yer
body.ScrollBarThickness = 8
body.ScrollBarImageColor3 = ACCENT
body.AutomaticCanvasSize = Enum.AutomaticSize.Y
body.CanvasSize = UDim2.new()
body.Parent = win
local grid = Instance.new("UIGridLayout")
grid.CellSize = UDim2.fromOffset(170, 170)
grid.CellPadding = UDim2.fromOffset(10, 10)
grid.SortOrder = Enum.SortOrder.LayoutOrder
grid.Parent = body

-- fighter seçimi (silah taxmaq üçün)
local picker = Instance.new("Frame")
picker.Name = "FighterPicker"
picker.BackgroundColor3 = DARK
picker.Size = UDim2.fromScale(1, 1)
picker.Visible = false
picker.ZIndex = 20
picker.Parent = win
corner(picker, 16)
local pickTitle = label(picker, "", UDim2.new(1, -120, 0, 32), UDim2.new(0, 14, 0, 44))
pickTitle.TextXAlignment = Enum.TextXAlignment.Left
pickTitle.ZIndex = 21
local pickBack = button(picker, "Back", UDim2.fromOffset(80, 34), UDim2.new(1, -90, 0, 44), Color3.fromRGB(230, 70, 70))
pickBack.ZIndex = 21
local pickList = Instance.new("ScrollingFrame")
pickList.BackgroundTransparency = 1
pickList.BorderSizePixel = 0
pickList.Position = UDim2.new(0, 12, 0, 86)
pickList.Size = UDim2.new(1, -24, 1, -190)
pickList.ScrollBarThickness = 8
pickList.AutomaticCanvasSize = Enum.AutomaticSize.Y
pickList.CanvasSize = UDim2.new()
pickList.ZIndex = 21
pickList.Parent = picker
local pl = Instance.new("UIListLayout"); pl.Padding = UDim.new(0, 6); pl.SortOrder = Enum.SortOrder.LayoutOrder; pl.Parent = pickList

-- pad seçmə rejimi banneri
local banner = Instance.new("Frame")
banner.AnchorPoint = Vector2.new(0.5, 0)
banner.Position = UDim2.new(0.5, 0, 0, 70)
banner.Size = UDim2.fromOffset(440, 46)
banner.BackgroundColor3 = DARK
banner.Visible = false
banner.Parent = gui
corner(banner, 12)
stroke(banner, Color3.fromRGB(90, 255, 140), 2)
local bannerText = label(banner, "", UDim2.new(1, -110, 1, -12), UDim2.new(0, 10, 0, 6))
local bannerCancel = button(banner, "Cancel", UDim2.fromOffset(90, 34), UDim2.new(1, -96, 0, 6), Color3.fromRGB(230, 70, 70))

-- ekrandakı açma düyməsi (mobil üçün də)
-- Inventory düyməsi ☰ Menu düyməsinin altındadır (ClientUI MenuButton: X=10, mərkəz Y=0.5, 84x84).
-- Ayrı ScreenGui (inset ClientUI ilə eyni, DisplayOrder yuxarı) -> tam ekran inventarın da üstündə qalır (bağlamaq üçün)
local btnGui = Instance.new("ScreenGui")
btnGui.Name = "InventoryButtonUI"
btnGui.ResetOnSpawn = false
btnGui.IgnoreGuiInset = false
btnGui.DisplayOrder = gui.DisplayOrder + 1
btnGui.Parent = gui.Parent
local openBtn = button(btnGui, "🎒\nInventory", UDim2.fromOffset(84, 84), UDim2.new(0, 10, 0.5, 52), Color3.fromRGB(255, 120, 200))
openBtn.Name = "InventoryButton"
local HudColumn = require(Shared:WaitForChild("HudColumn"))
HudColumn.Bind(openBtn, 2) -- sol sütun: Menu-nun altında
-- Inventory açıq olanda sol sütundakı Inventory düyməsi gizlənir (alış / xanaların üstünə düşməsin).
-- Bağlamaq: kompüterdə E, telefonda başlıqdakı X.
win:GetPropertyChangedSignal("Visible"):Connect(function()
	openBtn.Visible = not win.Visible
end)
openBtn.ZIndex = 50
for _, d in ipairs(openBtn:GetDescendants()) do
	if d:IsA("GuiObject") then d.ZIndex = math.max(d.ZIndex, 50) end
end
if UserInputService.KeyboardEnabled then
	local kb = Instance.new("TextLabel")
	kb.AnchorPoint = Vector2.new(0.5, 0.5)
	kb.Position = UDim2.new(1, -6, 1, -6)
	kb.Size = UDim2.fromOffset(30, 30)
	kb.BackgroundColor3 = Color3.fromRGB(30, 28, 44)
	kb.Font = FONT; kb.TextScaled = true; kb.Text = "E"
	kb.TextColor3 = Color3.new(1, 1, 1)
	kb.ZIndex = openBtn.ZIndex + 5
	kb.Parent = openBtn
	corner(kb, 8)
	stroke(kb, Color3.new(1, 1, 1), 2)
end

-- boş siyahı yazısı: grid xanası 170x170 olduğu üçün TextScaled nəhəng olurdu -> ölçü məhdudlaşdırılır
local function emptyNote(text: string)
	local l = label(body, text, UDim2.fromOffset(300, 30))
	l.TextWrapped = true
	l.TextColor3 = Color3.fromRGB(200, 195, 220)
	local c = Instance.new("UITextSizeConstraint")
	c.MaxTextSize = 22
	c.Parent = l
end

-- data helpers ---------------------------------------------------------------
local function freeSlots(): { string }
	local out = {}
	if not data then return out end
	for i = 1, data.UnlockedSlots or 0 do
		local s = tostring(i)
		if not (data.Placed and data.Placed[s]) and not (data.Eggs and data.Eggs[s]) then
			table.insert(out, s)
		end
	end
	return out
end
local function freeSlot(): string?
	return freeSlots()[1]
end

local function capsuleGroups()
	local groups, order = {}, {}
	for uid, capId in pairs(data and data.Capsules or {}) do
		local g = groups[capId]
		if not g then
			g = { id = capId, uids = {} }
			groups[capId] = g
			table.insert(order, g)
		end
		table.insert(g.uids, tostring(uid))
	end
	local idx = {}
	for i, c in ipairs(Config.Capsules) do idx[c.id] = i end
	table.sort(order, function(a, b) return (idx[a.id] or 99) > (idx[b.id] or 99) end)
	for _, g in ipairs(order) do table.sort(g.uids, function(a, b) return (tonumber(a) or 0) < (tonumber(b) or 0) end) end
	return order
end

local function weaponRows()
	local used = {}
	for _, item in pairs(data and data.Inventory or {}) do
		if item.weapon then used[item.weapon] = (used[item.weapon] or 0) + 1 end
	end
	local rows = {}
	local owned = data and data.Weapons and data.Weapons.Owned or {}
	for id, n in pairs(owned) do
		local w = WeaponConfig.ById[id]
		local free = math.max(0, (tonumber(n) or 0) - (used[id] or 0))
		if w and free > 0 then
			table.insert(rows, { id = id, w = w, free = free, used = used[id] or 0 })
		end
	end
	table.sort(rows, function(a, b) return a.w.order > b.w.order end)
	return rows
end

-- Keep the free-pad badge with the inventory entry point.
local idleBadge = label(openBtn, "", UDim2.fromOffset(22, 22), UDim2.new(1, -12, 0, -8))
idleBadge.Name = "Badge"
idleBadge.ZIndex = 58
idleBadge.Visible = false
local feedbackId = 0
local function refreshStats()
	if not data then return end
	local count, placed = 0, 0
	for _ in pairs(data.Inventory or {}) do count += 1 end
	for _ in pairs(data.Placed or {}) do placed += 1 end
	local available = math.max(0, math.min(#freeSlots(), count - placed))
	idleBadge.Visible = available > 0
	idleBadge.Text = available > 9 and "9+" or tostring(available)
	local summary = ("%d %s   •   %d on farm"):format(count, count == 1 and "fighter" or "fighters", placed)
	stats:SetAttribute("Summary", summary)
	if not stats:GetAttribute("Feedback") then stats.Text = summary end
	bestBtn.BackgroundColor3 = count > 0 and Color3.fromRGB(255, 171, 30) or Color3.fromRGB(91, 100, 129)
end
local function setStatus(text: string?, bad: boolean?)
	feedbackId += 1
	local id = feedbackId
	stats:SetAttribute("Feedback", nil)
	stats.Text = stats:GetAttribute("Summary") or ""
	stats.TextColor3 = Color3.new(1,1,1)
	if tab == "Fighters" and text and text ~= "" then
		status.Text = ""
		stats:SetAttribute("Feedback", true)
		stats.Text = text
		stats.TextColor3 = bad and Color3.fromRGB(255,220,130) or Color3.fromRGB(161,255,155)
		task.delay(2.4, function()
			if id ~= feedbackId then return end
			stats:SetAttribute("Feedback", nil)
			stats.Text = stats:GetAttribute("Summary") or ""
			stats.TextColor3 = Color3.new(1,1,1)
		end)
		return
	end
	status.Text = text or ""
	status.TextColor3 = bad and Color3.fromRGB(255, 110, 110) or Color3.fromRGB(140, 255, 150)
end

local function setOpen(open: boolean)
	win.Visible = open
	if not open then picker.Visible = false end
end

local function pickPad(key: string, name: string)
	player:SetAttribute("InvHeldName", name)
	player:SetAttribute("InvHeld", key)
	setOpen(false)
end

local refresh

-- actions --------------------------------------------------------------------
local function invoke(...)
	local ok, res = pcall(RequestFn.InvokeServer, RequestFn, ...)
	if not ok then return { ok = false, msg = "Request failed" } end
	return type(res) == "table" and res or { ok = res == true }
end

-- ələ götür: server Tool verir və equip edir; əldən buraxanda (yenidən klik / 1-9) inventara qayıdır
local function holdItem(key: string)
	if busy then return end
	busy = true
	local res = invoke("HoldItem", key)
	busy = false
	if res.ok then
		player:SetAttribute("InvHeld", nil)
		setOpen(false)
	else
		setStatus(res.msg or "Failed", true)
	end
end

local function autoPlace(uid: string)
	if busy then return end
	local slot = freeSlot()
	if not slot then setStatus("No empty pad! Use Pick Pad or free a pad.", true) return end
	busy = true
	local res = invoke("PlaceHeld", "C" .. uid, slot, false)
	busy = false
	setStatus(res.ok and ("Placed on slot " .. slot .. "!") or (res.msg or "Failed"), not res.ok)
end

-- kapsul satışı (server: Actions.SellCapsules, qiymətin yarısı; Trader ilə eyni)
local function sellCapsules(uids: { string })
	if busy then return end
	busy = true
	local res = invoke("SellCapsules", uids)
	busy = false
	if res.ok then
		setStatus(("Sold %d capsule(s) for %s coins!"):format(res.sold or 0, Config.FormatKi(res.value or 0)))
	else
		setStatus(res.msg or "Failed", true)
	end
end

local function equipOn(fuid: string, wid: string, replace: boolean?)
	if busy then return end
	busy = true
	local res = invoke("WeaponEquip", fuid, wid, replace == true)
	busy = false
	if res.confirm then
		ConfirmDialog.ask(res.msg or "Previous weapon will be deleted. Are you sure?", function()
			equipOn(fuid, wid, true)
		end)
		return
	end
	local w = WeaponConfig.ById[wid]
	setStatus(res.ok and ((w and w.name or "Weapon") .. " equipped!") or (res.msg or "Failed"), not res.ok)
	if res.ok then picker.Visible = false end
end

local function openPicker(row)
	for _, c in ipairs(pickList:GetChildren()) do
		if c:IsA("GuiObject") then c:Destroy() end
	end
	pickTitle.Text = "Equip " .. row.w.name .. " on:"
	local placedSlot = {}
	for slot, u in pairs(data and data.Placed or {}) do placedSlot[tostring(u)] = slot end
	local list = {}
	for uid, item in pairs(data and data.Inventory or {}) do
		local def = Config.FighterById[item.id]
		if def then
			local r = Config.RarityById[def.rarity]
			table.insert(list, { uid = tostring(uid), item = item, def = def, ro = r and r.order or 0, rc = r and r.color })
		end
	end
	table.sort(list, function(a, b)
		local pa, pb = placedSlot[a.uid] ~= nil, placedSlot[b.uid] ~= nil
		if pa ~= pb then return pa end
		if a.ro ~= b.ro then return a.ro > b.ro end
		if (a.item.level or 1) ~= (b.item.level or 1) then return (a.item.level or 1) > (b.item.level or 1) end
		return a.uid < b.uid
	end)
	if #list == 0 then
		local l = label(pickList, "You have no fighters.", UDim2.new(1, -10, 0, 30))
		l.ZIndex = 22
	end
	for i, e in ipairs(list) do
		local rowF = Instance.new("Frame")
		rowF.LayoutOrder = i
		rowF.Size = UDim2.new(1, -10, 0, 44)
		rowF.BackgroundColor3 = PANEL
		rowF.ZIndex = 22
		rowF.Parent = pickList
		corner(rowF, 10)
		stroke(rowF, e.rc or Color3.new(1, 1, 1), 2)
		local cw = e.item.weapon and WeaponConfig.ById[e.item.weapon]
		local txt = ("%s  Lv%d  [%s]%s%s"):format(e.def.name, e.item.level or 1, tostring(e.item.rank or "E"),
			placedSlot[e.uid] and ("  • Pad " .. placedSlot[e.uid]) or "",
			cw and ("  • ⚔ " .. cw.name) or "")
		local l = label(rowF, txt, UDim2.new(1, -120, 1, -12), UDim2.new(0, 10, 0, 6), e.rc)
		l.TextXAlignment = Enum.TextXAlignment.Left
		l.ZIndex = 23
		local same = e.item.weapon == row.id
		local b = button(rowF, same and "Has it" or "Equip", UDim2.fromOffset(96, 34), UDim2.new(1, -102, 0, 5),
			same and Color3.fromRGB(110, 110, 120) or Color3.fromRGB(150, 90, 255))
		b.ZIndex = 23
		if not same then
			b.MouseButton1Click:Connect(function() equipOn(e.uid, row.id) end)
		end
	end
	picker.Visible = true
end

-- cards ----------------------------------------------------------------------
local function card(order: number, color: Color3, icon: string, name: string, sub: string, count: number)
	local f = Instance.new("Frame")
	f.LayoutOrder = order
	f.BackgroundColor3 = DARK
	f.Parent = body
	corner(f, 12)
	stroke(f, color, 2.5)
	local orb = Instance.new("TextLabel")
	orb.AnchorPoint = Vector2.new(0.5, 0)
	orb.Position = UDim2.new(0.5, 0, 0, 8)
	orb.Size = UDim2.fromOffset(52, 52)
	orb.BackgroundColor3 = color
	orb.Font = FONT; orb.TextScaled = true; orb.Text = icon
	orb.TextColor3 = Color3.new(1, 1, 1)
	orb.Parent = f
	corner(orb, 26)
	local cnt = label(f, "x" .. count, UDim2.fromOffset(52, 24), UDim2.new(1, -58, 0, 6), Color3.fromRGB(255, 230, 120))
	cnt.TextXAlignment = Enum.TextXAlignment.Right
	label(f, name, UDim2.new(1, -12, 0, 22), UDim2.new(0, 6, 0, 64), color)
	label(f, sub, UDim2.new(1, -12, 0, 16), UDim2.new(0, 6, 0, 88), Color3.fromRGB(210, 210, 220))
	return f
end

function refresh()
	local showFighters = tab == "Fighters"
	tabsRow:SetAttribute("SelectedTab", tab)
	body.Visible = not showFighters
	fighters.Visible = win.Visible and showFighters
	stats.Visible = showFighters
	bestBtn.Visible = showFighters
	if not fighterTab:FindFirstChild("ArcTab") then fighterTab.BackgroundTransparency = showFighters and 0 or 0.45 end
	for _, c in ipairs(body:GetChildren()) do
		if c:IsA("GuiObject") then c:Destroy() end
	end
	grid.CellSize = tab == "Capsules" and UDim2.fromOffset(170, 206) or UDim2.fromOffset(170, 170)
	if not capTab:FindFirstChild("ArcTab") then
		capTab.BackgroundTransparency = tab == "Capsules" and 0 or 0.45
		wepTab.BackgroundTransparency = tab == "Weapons" and 0 or 0.45
	end
	if showFighters or not data then return end
	local empty = true
	if tab == "Capsules" then
		for i, g in ipairs(capsuleGroups()) do
			empty = false
			local cube = Config.CapsuleById[g.id]
			local f = card(i, cube and cube.color or Color3.new(1, 1, 1), "🎁", cube and cube.name or g.id, "Hatch on an empty pad", #g.uids)
			local place = button(f, "Place", UDim2.new(0.5, -9, 0, 34), UDim2.new(0, 6, 1, -98), Color3.fromRGB(60, 200, 110))
			place.Name = "PlaceButton" -- GuideCoach spotlight
			local pick = button(f, "Pick Pad", UDim2.new(0.5, -9, 0, 34), UDim2.new(0.5, 3, 1, -98), Color3.fromRGB(80, 170, 255))
			local all = button(f, "Place All", UDim2.new(0.5, -9, 0, 22), UDim2.new(0, 6, 1, -60), Color3.fromRGB(255, 160, 40))
			local hold = button(f, "✋ Hold", UDim2.new(0.5, -9, 0, 22), UDim2.new(0.5, 3, 1, -60), Color3.fromRGB(255, 120, 200))
			local sell1 = button(f, "Sell 1", UDim2.new(0.5, -9, 0, 22), UDim2.new(0, 6, 1, -34), Color3.fromRGB(200, 70, 70))
			local sellAll = button(f, "Sell All", UDim2.new(0.5, -9, 0, 22), UDim2.new(0.5, 3, 1, -34), Color3.fromRGB(230, 140, 40))
			sell1.MouseButton1Click:Connect(function() sellCapsules({ g.uids[1] }) end)
			sellAll.MouseButton1Click:Connect(function()
				local uids = table.clone(g.uids)
				local cube = Config.CapsuleById[g.id]
				local value = cube and cube.price and math.floor(cube.price * 0.5) * #uids or 0
				ConfirmDialog.ask(("Sell all %d x %s for ~%s coins? This cannot be undone."):format(#uids, cube and cube.name or g.id, Config.FormatKi(value)), function()
					sellCapsules(uids)
				end)
			end)
			hold.MouseButton1Click:Connect(function() holdItem("C" .. g.uids[1]) end)
			place.MouseButton1Click:Connect(function() autoPlace(g.uids[1]) end)
			pick.MouseButton1Click:Connect(function() pickPad("C" .. g.uids[1], cube and cube.name or g.id) end)
			all.MouseButton1Click:Connect(function()
				if busy then return end
				local slots = freeSlots()
				if #slots == 0 then setStatus("No empty pad!", true) return end
				busy = true
				local n = 0
				for i, uid in ipairs(g.uids) do
					if not slots[i] then break end
					local res = invoke("PlaceHeld", "C" .. uid, slots[i], false)
					if res.ok then n += 1 end
					task.wait(0.2)
				end
				busy = false
				setStatus("Placed " .. n .. " capsule(s)!", n == 0)
			end)
		end
		if empty then emptyNote("No capsules yet. Buy them at the Capsule Market!") end
	else
		for i, row in ipairs(weaponRows()) do
			empty = false
			local col = WeaponConfig.TierColor(row.id)
			local f = card(i, col, "⚔", row.w.name, "[" .. row.w.tier .. "] x" .. string.format("%.2f", row.w.ki) .. " Ki/s", row.free)
			local bonus = label(f, WeaponConfig.BonusText(row.w), UDim2.new(1, -12, 0, 14), UDim2.new(0, 6, 0, 106), Color3.fromRGB(170, 170, 185))
			bonus.TextTransparency = 0.1
			local eq = button(f, "Equip", UDim2.new(0.5, -9, 0, 26), UDim2.new(0, 6, 1, -50), Color3.fromRGB(150, 90, 255))
			local pick = button(f, "Pick Pad", UDim2.new(0.5, -9, 0, 26), UDim2.new(0.5, 3, 1, -50), Color3.fromRGB(80, 170, 255))
			local hold = button(f, "✋ Hold", UDim2.new(1, -12, 0, 20), UDim2.new(0, 6, 1, -22), Color3.fromRGB(255, 120, 200))
			hold.MouseButton1Click:Connect(function() holdItem("W" .. row.id) end)
			eq.MouseButton1Click:Connect(function() openPicker(row) end)
			pick.MouseButton1Click:Connect(function() pickPad("W" .. row.id .. "#1", row.w.name) end)
		end
		if empty then emptyNote("No free weapons yet. Visit the Weapon Shop!") end
	end
end

-- pad seçmə banneri; əşya artıq yoxdursa rejim bağlanır
local function heldStillValid(): boolean
	local k = player:GetAttribute("InvHeld")
	if type(k) ~= "string" or not data then return true end
	if k:sub(1, 1) == "C" then
		return data.Capsules ~= nil and data.Capsules[k:sub(2)] ~= nil
	end
	local id = k:match("^W(.-)#%d+$")
	for _, r in ipairs(weaponRows()) do
		if r.id == id then return true end
	end
	return false
end
local function updateBanner()
	local k = player:GetAttribute("InvHeld")
	banner.Visible = type(k) == "string" and k ~= ""
	if banner.Visible then
		local isW = k:sub(1, 1) == "W"
		bannerText.Text = (isW and "Click a fighter's pad to equip " or "Click an empty pad to place ") .. tostring(player:GetAttribute("InvHeldName") or "")
	end
end
player:GetAttributeChangedSignal("InvHeld"):Connect(updateBanner)
bannerCancel.MouseButton1Click:Connect(function() player:SetAttribute("InvHeld", nil) end)

-- wiring ---------------------------------------------------------------------
local function selectTab(nextTab)
	tab = nextTab
	picker.Visible = false
	body.CanvasPosition = Vector2.zero
	setStatus("")
	refresh()
end
fighterTab.Activated:Connect(function() selectTab("Fighters") end)
capTab.Activated:Connect(function() selectTab("Capsules") end)
wepTab.Activated:Connect(function() selectTab("Weapons") end)

-- The same server action used by the original dock button ranks by income and power.
bestBtn.Activated:Connect(function()
	if not win.Visible or tab ~= "Fighters" or busy then return end
	if not data then setStatus("Loading fighters…") return end
	if not next(data.Inventory or {}) then setStatus("Hatch a capsule to get your first fighter.") return end
	busy = true
	bestBtn.Text = "Equipping…"
	local res = invoke("PlaceBest")
	bestBtn.Text = "Equip Best"
	busy = false
	if win.Visible and tab == "Fighters" then
		setStatus(res.ok and "Best fighters equipped!" or (res.msg or "Could not equip fighters."), not res.ok)
	end
end)
win:GetPropertyChangedSignal("Visible"):Connect(function()
	fighters.Visible = win.Visible and tab == "Fighters"
	if not win.Visible then picker.Visible = false end
end)
local lastRosterPrompt = -math.huge
ProximityPromptService.PromptTriggered:Connect(function(prompt, actor)
 if prompt.Name == "OpenTraining" and (not actor or actor == player) then setOpen(false) return end
	if prompt.Name ~= "OpenFighters" or (actor and actor ~= player) then return end
	lastRosterPrompt = os.clock()
	setOpen(true)
	selectTab("Fighters")
end)
closeBtn.MouseButton1Click:Connect(function() setOpen(false) end)
pickBack.MouseButton1Click:Connect(function() picker.Visible = false end)
openBtn.MouseButton1Click:Connect(function()
	setOpen(not win.Visible)
	if win.Visible then setStatus(""); refresh() end
end)

local promptsShown = 0
ProximityPromptService.PromptShown:Connect(function() promptsShown += 1 end)
ProximityPromptService.PromptHidden:Connect(function() promptsShown = math.max(0, promptsShown - 1) end)
UserInputService.InputBegan:Connect(function(input, processed)
	if input.KeyCode ~= Enum.KeyCode.E then return end
 -- A zero-duration prompt can run earlier in the same key press.
 if os.clock() - lastRosterPrompt < 0.18 then return end
	if win.Visible then -- açıqdırsa E həmişə bağlayır (fon nə olursa olsun)
		setOpen(false)
		return
	end
	if processed or promptsShown > 0 then return end
	setOpen(not win.Visible)
	if win.Visible then setStatus(""); refresh() end
end)

-- menyudan başqa pəncərə açılanda inventar bağlansın
task.spawn(function()
	local kgui = player:WaitForChild("PlayerGui"):WaitForChild("KiFighterFarmUI", 30)
	local side = kgui and kgui:WaitForChild("SideButtons", 10)
	if side then
		side:GetAttributeChangedSignal("ActiveSeq"):Connect(function()
			if side:GetAttribute("ActiveButton") ~= "InventoryButton" then setOpen(false) end
		end)
	end
end)

DataEvent.OnClientEvent:Connect(function(d)
	if type(d) ~= "table" then return end
	data = d
	refreshStats()
	if not heldStillValid() then player:SetAttribute("InvHeld", nil) end
	if win.Visible and not picker.Visible and tab ~= "Fighters" then refresh() end
end)
