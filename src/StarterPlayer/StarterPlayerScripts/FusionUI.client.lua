-- LocalScript: StarterPlayer/StarterPlayerScripts/FusionUI
-- Piccolo Fusion pəncərəsi (Kami's Lookout, prompt "PiccoloFusion"). Siyahı, xərc və nəticə: Shared/FusionConfig.
-- Solda fusion-lar (READY / çatışmayan fighter) və oyunçunun fusion unitləri (Split), sağda cüt -> yeni fighter + tələblər.
-- FUSE -> Actions.FusionDance(recipe, aUid, bUid), SPLIT -> Actions.FusionSplit(uid). Səhnə: EvolutionCutscene.client.lua.
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local CollectionService = game:GetService("CollectionService")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Config = require(Shared:WaitForChild("GameConfig"))
local TowerConfig = require(Shared:WaitForChild("TowerConfig"))
local RankConfig = require(Shared:WaitForChild("RankConfig"))
local ZenkaiConfig = require(Shared:WaitForChild("ZenkaiConfig"))
local WeaponConfig = require(Shared:WaitForChild("WeaponConfig"))
local TraitConfig = require(Shared:WaitForChild("TraitConfig"))
local FusionConfig = require(Shared:WaitForChild("FusionConfig"))
local FighterBuilder = require(Shared:WaitForChild("FighterBuilder"))
local PanelStyle = require(Shared:WaitForChild("PanelStyle"))
local ButtonStyle = require(Shared:WaitForChild("ButtonStyle"))
local ConfirmDialog = require(Shared:WaitForChild("ConfirmDialog"))
local Remotes = ReplicatedStorage:WaitForChild("Remotes")
local RequestFn = Remotes:WaitForChild("Request")
local DataEvent = Remotes:WaitForChild("DataUpdate")

local player = Players.LocalPlayer
local FONT = Enum.Font.FredokaOne
local GOLD = Color3.fromRGB(255, 210, 80)
local TEAL = Color3.fromRGB(40, 170, 150)
local GOOD, BAD = Color3.fromRGB(120, 255, 150), Color3.fromRGB(255, 130, 120)
local SOFT, GREY = Color3.fromRGB(205, 205, 225), Color3.fromRGB(90, 88, 110)
local DARK = Color3.fromRGB(26, 22, 40)
local LEFT = Enum.TextXAlignment.Left

local state = { inventory = {}, coins = 0, balls = 0, shards = 0, evoItems = {}, learned = false }
local selected = nil :: string? -- recipe.id və ya fusion unitinin uid-i ("uid:..." )
local pick = {} -- [recipeId .. "a"/"b"] = oyunçunun seçdiyi nüsxə
local busy = false

---------------------------------------------------------------- UI köməkçiləri
local function label(parent, text, size, pos, color)
	local l = Instance.new("TextLabel")
	l.BackgroundTransparency = 1; l.Font = FONT; l.TextScaled = true
	l.Text = text; l.Size = size; l.Position = pos or UDim2.new()
	l.TextColor3 = color or Color3.new(1, 1, 1)
	l.Parent = parent
	local s = Instance.new("UIStroke"); s.Thickness = 1.5; s.Parent = l
	return l
end
local function button(parent, text, size, pos, color)
	local b = Instance.new("TextButton")
	b.Font = FONT; b.TextScaled = true; b.Text = text
	b.Size = size; b.Position = pos or UDim2.new()
	b.BackgroundColor3 = color; b.TextColor3 = Color3.new(1, 1, 1)
	b.Parent = parent
	ButtonStyle.apply(b, color)
	local p = Instance.new("UIPadding")
	p.PaddingTop = UDim.new(0, 6); p.PaddingBottom = UDim.new(0, 6); p.PaddingLeft = UDim.new(0, 8); p.PaddingRight = UDim.new(0, 8)
	p.Parent = b
	return b
end
local function rarityColor(id: string): Color3
	local f = Config.FighterById[id]
	local r = f and Config.RarityById[f.rarity]
	return r and r.color or Color3.new(1, 1, 1)
end

local gui = Instance.new("ScreenGui")
gui.Name = "FusionUI"
gui.ResetOnSpawn = false
gui.ZIndexBehavior = Enum.ZIndexBehavior.Sibling
gui.DisplayOrder = 6
gui.Parent = player:WaitForChild("PlayerGui")

-- kiçik ekranda bütün pəncərə birlikdə kiçilir (win-in öz PopScale-i var, ona görə ayrıca tutucu)
local holder = Instance.new("Frame")
holder.BackgroundTransparency = 1
holder.Position = UDim2.fromScale(0.5, 0.53)
holder.Size = UDim2.new()
holder.Parent = gui
local fitScale = Instance.new("UIScale"); fitScale.Parent = holder
local function fit()
	local us = gui:FindFirstChildOfClass("UIScale")
	local k = us and us.Scale > 0 and us.Scale or 1
	fitScale.Scale = math.clamp(math.min(gui.AbsoluteSize.X / k / 880, gui.AbsoluteSize.Y / k / 610), 0.4, 1)
end
fit()
gui:GetPropertyChangedSignal("AbsoluteSize"):Connect(fit)

local win = Instance.new("Frame")
win.AnchorPoint = Vector2.new(0.5, 0.5)
win.Size = UDim2.fromOffset(840, 540)
win.BackgroundColor3 = Color3.fromRGB(44, 34, 70)
win.Visible = false
win.Parent = holder
local header = PanelStyle.window(win, TEAL, "Piccolo • Fusion", "🕺")
local closeBtn = button(header, "X", UDim2.fromOffset(42, 40), UDim2.new(1, -48, 0, 4), Color3.fromRGB(230, 70, 70))

-- sol: siyahı
local list = Instance.new("ScrollingFrame")
list.Position = UDim2.fromOffset(14, 66)
list.Size = UDim2.fromOffset(260, 460)
list.BackgroundColor3 = DARK
list.BorderSizePixel = 0
list.ScrollBarThickness = 6
list.AutomaticCanvasSize = Enum.AutomaticSize.Y
list.CanvasSize = UDim2.new()
list.Parent = win
PanelStyle.corner(list, 12)
do
	local l = Instance.new("UIListLayout"); l.Padding = UDim.new(0, 6); l.SortOrder = Enum.SortOrder.LayoutOrder; l.Parent = list
	local p = Instance.new("UIPadding")
	p.PaddingTop = UDim.new(0, 6); p.PaddingBottom = UDim.new(0, 6); p.PaddingLeft = UDim.new(0, 6); p.PaddingRight = UDim.new(0, 12)
	p.Parent = list
end

-- sağ: cüt -> nəticə
local title = label(win, "", UDim2.fromOffset(540, 26), UDim2.fromOffset(286, 64), GOLD)
title.TextXAlignment = LEFT
local lore = label(win, "", UDim2.fromOffset(540, 34), UDim2.fromOffset(286, 92), SOFT)
lore.Font = Enum.Font.GothamMedium
lore.TextScaled = false
lore.TextSize = 14
lore.TextWrapped = true
lore.TextXAlignment = LEFT
lore.TextYAlignment = Enum.TextYAlignment.Top

local function slot(x: number, w: number)
	local s = {}
	local hit = Instance.new("TextButton")
	hit.Text = ""
	hit.AutoButtonColor = false
	hit.Position = UDim2.fromOffset(x, 132)
	hit.Size = UDim2.fromOffset(w, 206)
	hit.BackgroundColor3 = DARK
	hit.Parent = win
	PanelStyle.corner(hit, 12)
	s.hit = hit
	s.stroke = PanelStyle.stroke(hit, GREY, 2)
	local vp = Instance.new("ViewportFrame")
	vp.BackgroundTransparency = 1
	vp.Size = UDim2.new(1, -8, 0, 142)
	vp.Position = UDim2.fromOffset(4, 4)
	vp.Ambient = Color3.fromRGB(170, 170, 190)
	vp.LightColor = Color3.new(1, 1, 1)
	vp.LightDirection = Vector3.new(-1, -1, 1)
	vp.Parent = hit
	local cam = Instance.new("Camera"); cam.FieldOfView = 40; cam.Parent = vp
	vp.CurrentCamera = cam
	s.vp, s.cam = vp, cam
	s.name = label(hit, "", UDim2.new(1, -10, 0, 18), UDim2.fromOffset(5, 148))
	s.info = label(hit, "", UDim2.new(1, -10, 0, 15), UDim2.fromOffset(5, 168), SOFT)
	s.more = label(hit, "", UDim2.new(1, -10, 0, 14), UDim2.fromOffset(5, 186), GOLD)
	return s
end
local slotA, slotB, slotTo = slot(286, 148), slot(462, 148), slot(654, 172)
local plus = label(win, "+", UDim2.fromOffset(24, 40), UDim2.fromOffset(436, 200), GOLD)
local arrow = label(win, "=", UDim2.fromOffset(38, 40), UDim2.fromOffset(613, 200), GOLD)

local reqs = Instance.new("Frame")
reqs.Position = UDim2.fromOffset(286, 348)
reqs.Size = UDim2.fromOffset(540, 108)
reqs.BackgroundColor3 = DARK
reqs.Parent = win
PanelStyle.corner(reqs, 12)
do
	local g = Instance.new("UIGridLayout")
	g.CellSize = UDim2.new(0.5, -6, 0, 22); g.CellPadding = UDim2.fromOffset(6, 4); g.SortOrder = Enum.SortOrder.LayoutOrder; g.Parent = reqs
	local p = Instance.new("UIPadding")
	p.PaddingTop = UDim.new(0, 6); p.PaddingLeft = UDim.new(0, 10); p.PaddingRight = UDim.new(0, 6); p.Parent = reqs
end
local status = label(win, "", UDim2.fromOffset(310, 50), UDim2.fromOffset(286, 470), BAD)
status.TextScaled = false
status.TextSize = 16
status.TextWrapped = true
status.TextXAlignment = LEFT
local goBtn = button(win, "", UDim2.fromOffset(220, 54), UDim2.fromOffset(606, 468), TEAL)

---------------------------------------------------------------- hesab
local function fmt(n) return Config.FormatNumber(math.floor(n)) end
local function incomeOf(it): number
	return Config.ItemBaseIncome(it) * RankConfig.Mult(it.rank) * ZenkaiConfig.FighterIncomeMult(it.zk) * WeaponConfig.KiMult(it.weapon) * TraitConfig.KiMult(it.trait)
end
local function statText(it): string
	return ("⚔ %s  +%s/s"):format(fmt(TowerConfig.ItemPower(it)), Config.FormatKi(math.floor(incomeOf(it))))
end
-- bu id-nin nüsxələri, güclüdən zəifə
local function copies(id: string?)
	local out = {}
	if not id then return out end
	for uid, it in pairs(state.inventory) do
		if it.id == id then table.insert(out, { uid = uid, it = it, p = TowerConfig.ItemPower(it) }) end
	end
	table.sort(out, function(x, y)
		if x.p ~= y.p then return x.p > y.p end
		return (tonumber(x.uid) or 0) < (tonumber(y.uid) or 0)
	end)
	return out
end
local function chosen(r, side: string)
	local l = copies(r[side])
	local want = pick[r.id .. side]
	for i, c in ipairs(l) do
		if c.uid == want then return c, l, i end
	end
	return l[1], l, 1
end
local function check(r)
	local a, b = chosen(r, "a"), chosen(r, "b")
	local rows, all, msg = FusionConfig.Check(r, state, a and a.it, b and b.it)
	return rows, all, msg, a, b
end

-- 3D önizləmə. dim = oyunçuda yoxdur (tünd siluet)
local function show(s, id: string?, variant: string?, dim: boolean?)
	local sig = tostring(id) .. tostring(variant) .. tostring(dim)
	if s.sig == sig then return end
	s.sig = sig
	if s.model then s.model:Destroy() s.model = nil end
	if not id then return end
	local ok, m = pcall(FighterBuilder.Build, id, 1, CFrame.new(), variant or "Normal")
	if not ok or not m then return end
	CollectionService:RemoveTag(m, "KFF_Fighter")
	FighterBuilder.Pose(m)
	for _, d in ipairs(m:GetDescendants()) do
		if d:IsA("BillboardGui") or d.Name == "Aura" then
			d:Destroy()
		elseif dim and d:IsA("BasePart") then
			d.Color = Color3.fromRGB(45, 42, 62)
			d.Material = Enum.Material.SmoothPlastic
			if d:IsA("MeshPart") then d.TextureID = "" end
		end
	end
	m.Parent = s.vp
	s.model = m
	local c = m:GetPivot().Position + Vector3.new(0, 3.5 * m:GetScale(), 0)
	s.cam.CFrame = CFrame.lookAt(c + Vector3.new(2.4, 1, -12) * m:GetScale(), c)
end

---------------------------------------------------------------- göstər
local render
local function clear(f)
	for _, c in ipairs(f:GetChildren()) do
		if c:IsA("GuiButton") or c:IsA("TextLabel") then c:Destroy() end
	end
end
local function listRow(order: number, key: string, name: string, color: Color3, sub: string, subColor: Color3)
	local b = Instance.new("TextButton")
	b.LayoutOrder = order
	b.Size = UDim2.new(1, 0, 0, 50)
	b.Text = ""
	b.BackgroundColor3 = selected == key and Color3.fromRGB(38, 110, 100) or Color3.fromRGB(46, 42, 66)
	b.Parent = list
	PanelStyle.corner(b, 8)
	PanelStyle.stroke(b, selected == key and GOLD or color, selected == key and 2 or 1)
	label(b, name, UDim2.new(1, -12, 0, 20), UDim2.fromOffset(6, 5), color).TextXAlignment = LEFT
	label(b, sub, UDim2.new(1, -12, 0, 15), UDim2.fromOffset(6, 28), subColor).TextXAlignment = LEFT
	b.Activated:Connect(function()
		selected = key
		status.Text = ""
		render(true)
	end)
end

local function renderList()
	clear(list)
	for i, r in ipairs(FusionConfig.List) do
		local _, all, _, a, b = check(r)
		local sub, c
		if all then sub, c = "READY TO FUSE", GOOD
		elseif a and (b or not r.b) then sub, c = "Pair found, cost missing", GOLD
		elseif a or b then sub, c = "1 of 2 fighters", SOFT
		else sub, c = r.b and "0 of 2 fighters" or "Fighter missing", Color3.fromRGB(150, 148, 170) end
		listRow(i, r.id, FusionConfig.Kinds[r.kind].icon .. " " .. FusionConfig.NameOf(r.to) .. (r.whatIf and "  (what if)" or ""), rarityColor(r.to), sub, c)
	end
	local units = {}
	for uid, it in pairs(state.inventory) do
		if it.parts then table.insert(units, { uid = uid, it = it }) end
	end
	if #units > 0 then
		label(list, "Your fusions", UDim2.new(1, 0, 0, 24), nil, GOLD).LayoutOrder = 99
		table.sort(units, function(x, y) return (tonumber(x.uid) or 0) < (tonumber(y.uid) or 0) end)
		for i, u in ipairs(units) do
			listRow(100 + i, "uid:" .. u.uid, Config.DisplayName(u.it.id, u.it.variant), rarityColor(u.it.id), "Lv " .. (u.it.level or 1) .. "  •  tap to split", SOFT)
		end
	end
end

local function fill(s, id: string?, it, count: number?, index: number?)
	s.hit.Visible = id ~= nil
	if not id then show(s, nil) return end
	show(s, id, it and it.variant, it == nil)
	s.name.Text = Config.DisplayName(id, it and it.variant)
	s.name.TextColor3 = rarityColor(id)
	s.stroke.Color = it and rarityColor(id) or GREY
	s.info.Text = it and statText(it) or "You don't have this one"
	s.info.TextColor3 = it and SOFT or BAD
	s.more.Text = (count or 0) > 1 and ("Copy %d/%d  (tap)"):format(index or 1, count) or (it and "Lv " .. (it.level or 1) or "")
end

local lastSig = ""
render = function(force: boolean?)
	local uid = selected and selected:match("^uid:(.+)$")
	if uid and not (state.inventory[uid] and state.inventory[uid].parts) then selected, uid = nil, nil end
	if not selected then selected = FusionConfig.List[1].id end
	-- data hər saniyə gəlir: yalnız dəyişəndə yenidən qur
	local sig = { tostring(selected), tostring(state.learned), tostring(state.balls), tostring(state.shards), fmt(state.coins), "x" .. Config.KiMult() }
	for u, it in pairs(state.inventory) do
		table.insert(sig, u .. it.id .. (it.level or 1) .. (it.zk or 0) .. tostring(it.variant) .. tostring(it.rank) .. tostring(it.weapon) .. tostring(it.trait) .. (it.htcY or 0))
	end
	for id, n in pairs(state.evoItems) do table.insert(sig, id .. n) end
	table.sort(sig)
	local s = table.concat(sig, "|")
	if s == lastSig and not force then return end
	lastSig = s

	renderList()
	clear(reqs)
	if uid then
		local it = state.inventory[uid]
		title.Text = "Split " .. Config.DisplayName(it.id, it.variant)
		lore.Text = "The fighters go back to what they were before the fusion. New levels, Zenkai and rank go to the first one. The fusion cost is not returned."
		fill(slotA, it.parts.a.id, it.parts.a)
		fill(slotB, it.parts.b and it.parts.b.id, it.parts.b)
		fill(slotTo, it.id, it)
		plus.Visible, arrow.Text = it.parts.b ~= nil, "="
		goBtn.Text = "SPLIT"
		goBtn.BackgroundColor3 = Color3.fromRGB(230, 110, 70)
		return
	end
	local r = FusionConfig.ById[selected :: string]
	local rows, all, _, a, b = check(r)
	title.Text = FusionConfig.Kinds[r.kind].name .. ": " .. FusionConfig.NameOf(r.to)
	lore.Text = r.lore .. (r.b and "" or " Both kids are in this one card.")
	local _, la, ia = chosen(r, "a")
	local _, lb, ib = chosen(r, "b")
	fill(slotA, r.a, a and a.it, #la, ia)
	fill(slotB, r.b, b and b.it, #lb, ib)
	plus.Visible, arrow.Text = r.b ~= nil, "="
	local result = a and (b or not r.b) and FusionConfig.Result(r, a.it, b and b.it) or nil
	fill(slotTo, r.to, result)
	if not result then
		show(slotTo, r.to)
		slotTo.info.Text, slotTo.info.TextColor3 = "One new fighter", SOFT
	end
	for i, q in ipairs(rows) do
		local l = label(reqs, (q.ok and "✓ " or "✗ ") .. q.text, UDim2.new(), nil, q.ok and GOOD or BAD)
		l.LayoutOrder = i
		l.TextXAlignment = LEFT
		l.TextScaled = false
		l.TextSize = 15
		l.TextTruncate = Enum.TextTruncate.AtEnd
	end
	if state.learned then
		goBtn.Text = "FU-SION-HA!"
		goBtn.BackgroundColor3 = all and TEAL or GREY
	else
		goBtn.Text = "LEARN  " .. Config.FormatKi(FusionConfig.LearnCost) .. " " .. Config.CurrencyName
		goBtn.BackgroundColor3 = state.coins >= FusionConfig.LearnCost and TEAL or GREY
	end
end

for side, s in pairs({ a = slotA, b = slotB }) do
	s.hit.Activated:Connect(function()
		local r = FusionConfig.ById[selected or ""]
		if not r or not r[side] then return end
		local _, l, i = chosen(r, side)
		if #l < 2 then return end
		pick[r.id .. side] = l[i % #l + 1].uid
		render(true)
	end)
end

---------------------------------------------------------------- server
local function request(...)
	if busy then return nil end
	busy = true
	local ok, res = pcall(RequestFn.InvokeServer, RequestFn, ...)
	busy = false
	if not ok or type(res) ~= "table" then res = { ok = false, msg = "Request failed" } end
	status.Text = res.ok and "" or (res.msg or "Failed")
	return res
end

goBtn.Activated:Connect(function()
	if busy or not selected then return end
	local uid = selected:match("^uid:(.+)$")
	if uid then
		ConfirmDialog.ask("Split this fusion? The fusion cost is not returned.", function()
			local res = request("FusionSplit", uid)
			if res and res.ok then selected = nil render(true) end
		end)
		return
	end
	if not state.learned then
		local res = request("FusionLearn")
		if res and res.ok then state.learned = true render(true) end
		return
	end
	local r = FusionConfig.ById[selected]
	local _, all, msg, a, b = check(r)
	if not all then status.Text = msg or "Not ready yet" return end
	local names = Config.DisplayName(r.a, a.it.variant) .. (b and " and " .. Config.DisplayName(r.b, b.it.variant) or "")
	ConfirmDialog.ask(("Fuse %s into %s? They become one fighter. Piccolo can split them later."):format(names, FusionConfig.NameOf(r.to)), function()
		local res = request("FusionDance", r.id, a.uid, b and b.uid)
		if res and res.ok then
			selected = "uid:" .. res.uid
			win.Visible = false -- səhnə başlayır
		end
	end)
end)

---------------------------------------------------------------- açılış
game:GetService("ProximityPromptService").PromptTriggered:Connect(function(prompt)
	if prompt.Name == "PiccoloFusion" and not win.Visible then
		status.Text = ""
		win.Visible = true
		render(true)
	end
end)
closeBtn.Activated:Connect(function() win.Visible = false end)
-- Piccolo-dan uzaqlaşanda pəncərə bağlanır
task.spawn(function()
	while true do
		task.wait(0.5)
		if win.Visible then
			local L = workspace:FindFirstChild("KamiLookout")
			local spot = L and L:FindFirstChild("PiccoloSpot")
			local root = player.Character and player.Character:FindFirstChild("HumanoidRootPart")
			if not spot or not root or (root.Position - spot.Position).Magnitude > FusionConfig.PiccoloRange + 10 then win.Visible = false end
		end
	end
end)

DataEvent.OnClientEvent:Connect(function(d)
	if type(d) ~= "table" then return end
	if type(d.Inventory) == "table" then state.inventory = d.Inventory end
	state.coins = tonumber(d.Coins) or state.coins
	state.balls = tonumber(d.DragonBalls) or state.balls
	if type(d.Traits) == "table" then state.shards = tonumber(d.Traits.Shards) or state.shards end
	if type(d.EvoItems) == "table" then state.evoItems = d.EvoItems end
	if d.FusionLearned ~= nil then state.learned = d.FusionLearned == true end
	if win.Visible then render() end
end)
