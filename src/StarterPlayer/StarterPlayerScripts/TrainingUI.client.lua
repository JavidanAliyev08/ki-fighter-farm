-- LocalScript: StarterPlayerScripts/TrainingUI
-- Training Yard: 3 fighter seç -> dummy-lərin qarşısında məşq edirlər (yumruq / təpik / Ki wave - FighterIdle animasiyası),
-- oyunçu oyunda olduqca az Zenkai XP qazanırlar (GameServer trainingTick, TrainingConfig).
-- Modellər yalnız bu client-də qurulur (hər oyunçu dummy-lərdə öz fighterlərini görür).
-- Açılış: TrainingDojo.Yard üzərindəki "OpenTraining" promptu (GameServer yaradır).
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local player = Players.LocalPlayer
local Shared = ReplicatedStorage:WaitForChild("Shared")
local Config = require(Shared:WaitForChild("GameConfig"))
local ZenkaiConfig = require(Shared:WaitForChild("ZenkaiConfig"))
local TrainingConfig = require(Shared:WaitForChild("TrainingConfig"))
local RankConfig = require(Shared:WaitForChild("RankConfig"))
local WeaponConfig = require(Shared:WaitForChild("WeaponConfig"))
local TraitConfig = require(Shared:WaitForChild("TraitConfig"))
local Builder = require(Shared:WaitForChild("FighterBuilder"))
local ButtonStyle = require(Shared:WaitForChild("ButtonStyle"))
local PanelStyle = require(Shared:WaitForChild("PanelStyle"))
local Remotes = ReplicatedStorage:WaitForChild("Remotes")
local RequestFn = Remotes:WaitForChild("Request")
local DataEvent = Remotes:WaitForChild("DataUpdate")

local fmt = Config.FormatNumber
local FONT = Enum.Font.FredokaOne
local PANEL = Color3.fromRGB(40, 37, 58)
local DARK = Color3.fromRGB(28, 26, 40)
local ACCENT = Color3.fromRGB(255, 150, 40)
local GOLD_LINE = Color3.fromRGB(255, 210, 80)
local ZK = Color3.fromRGB(255, 200, 70)
local LEFT = Enum.TextXAlignment.Left
local SLOTS = TrainingConfig.Slots
local CAP = math.min(TrainingConfig.MaxZenkai, ZenkaiConfig.FighterMax)

local state = { inventory = {}, training = {}, tree = {}, upgrades = {}, placed = {} }
local selectedSlot = 1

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

local function fighterName(item): string
	local f = Config.FighterById[item.id]
	local ok, name = pcall(Config.DisplayName, item.id, item.variant)
	return (ok and name) or (f and f.name) or tostring(item.id)
end
local function fighterIncome(item): number
	return Config.ItemBaseIncome(item) * RankConfig.Mult(item.rank)
		* ZenkaiConfig.FighterIncomeMult(item.zk) * WeaponConfig.KiMult(item.weapon) * TraitConfig.KiMult(item.trait)
end
local function xpPerMin(item): number
	local ticksPerMin = 60 / TrainingConfig.Interval
	local upg = 1 + Config.UpgradeBonus("Training", state.upgrades.Training or 0)
	return TrainingConfig.TickXP(ZenkaiConfig.XPMult(state.tree) * upg,Config.VariantXPMult(item.variant), TraitConfig.XPMult(item.trait)) * ticksPerMin
end
-- fighter pad-dadırsa (Training zamanı da pad-da Ki qazanmağa davam edir)
local function onPad(uid: string): boolean
	for _, u in pairs(state.placed) do
		if u == uid then return true end
	end
	return false
end
local function slotOf(uid: string): number?
	for i = 1, SLOTS do
		if state.training[tostring(i)] == uid then return i end
	end
	return nil
end

-- Window --------------------------------------------------------------------
local gui = Instance.new("ScreenGui")
gui.Name = "TrainingUI"
gui.ResetOnSpawn = false
gui.ZIndexBehavior = Enum.ZIndexBehavior.Sibling
gui.DisplayOrder = 5
gui.Parent = player:WaitForChild("PlayerGui")

local win = Instance.new("Frame")
win.AnchorPoint = Vector2.new(0.5, 0.5)
win.Position = UDim2.fromScale(0.5, 0.53)
win.Size = UDim2.fromOffset(760, 540)
win.BackgroundColor3 = PANEL
win.Visible = false
win.Parent = gui
local header = PanelStyle.window(win, ACCENT, "Training Yard", "🥋")
PanelStyle.shadow(win, 10, 0.5)
local closeBtn = button(header, "X", UDim2.new(0, 42, 0, 40), UDim2.new(1, -48, 0, 4), Color3.fromRGB(230, 70, 70))
local winScale = Instance.new("UIScale"); winScale.Parent = win
local function fit()
	local cam = workspace.CurrentCamera
	if cam then
		local vp = cam.ViewportSize
		winScale.Scale = math.clamp(math.min(vp.X / 820, vp.Y / 610), 0.4, 1)
	end
end
fit()
workspace.CurrentCamera:GetPropertyChangedSignal("ViewportSize"):Connect(fit)

-- yuxarı: 3 dummy slotu
local renderSlots, buildList
local slotUI = {}
for i = 1, SLOTS do
	local x = 14 + (i - 1) * 248
	local card = Instance.new("TextButton")
	card.Text = ""
	card.AutoButtonColor = true
	card.Position = UDim2.fromOffset(x, 70)
	card.Size = UDim2.fromOffset(236, 150)
	card.BackgroundColor3 = DARK
	card.Parent = win
	corner(card, 12)
	local st = stroke(card, GOLD_LINE, 2)
	local title = label(card, "Dummy " .. i, UDim2.new(1, -16, 0, 22), UDim2.fromOffset(8, 6), Color3.fromRGB(255, 190, 110))
	title.TextXAlignment = LEFT
	local name = label(card, "", UDim2.new(1, -16, 0, 26), UDim2.fromOffset(8, 32))
	name.TextXAlignment = LEFT
	local info = label(card, "", UDim2.new(1, -16, 0, 18), UDim2.fromOffset(8, 60), ZK)
	info.TextXAlignment = LEFT
	local barBg = Instance.new("Frame")
	barBg.Position = UDim2.fromOffset(8, 84)
	barBg.Size = UDim2.new(1, -16, 0, 18)
	barBg.BackgroundColor3 = Color3.fromRGB(20, 18, 30)
	barBg.Parent = card
	corner(barBg, 9)
	local fill = Instance.new("Frame")
	fill.Size = UDim2.fromScale(0, 1)
	fill.BackgroundColor3 = ZK
	fill.BorderSizePixel = 0
	fill.Parent = barBg
	corner(fill, 9)
	local barTxt = label(barBg, "", UDim2.fromScale(1, 1))
	local remove = button(card, "Remove", UDim2.fromOffset(100, 34), UDim2.new(1, -108, 1, -42), Color3.fromRGB(200, 70, 70))
	local rate = label(card, "", UDim2.new(1, -124, 0, 18), UDim2.new(0, 8, 1, -34), Color3.fromRGB(200, 200, 220))
	rate.TextXAlignment = LEFT
	card.Activated:Connect(function()
		selectedSlot = i
		renderSlots()
	end)
	remove.Activated:Connect(function()
		local res = RequestFn:InvokeServer("TrainSet", i, "")
		if type(res) == "table" and res.ok then
			state.training[tostring(i)] = nil
			selectedSlot = i
			renderSlots()
			buildList(true)
		end
	end)
	slotUI[i] = { card = card, stroke = st, name = name, info = info, fill = fill, barTxt = barTxt, remove = remove, rate = rate }
end

local hint = label(win, ("Fighters train while you play and KEEP EARNING Ki on their pads. Zenkai XP every minute (max Zenkai %d)."):format(CAP),
	UDim2.new(1, -28, 0, 20), UDim2.fromOffset(14, 228), Color3.fromRGB(210, 200, 230))
hint.TextWrapped = true

local pickLabel = label(win, "", UDim2.new(1, -28, 0, 24), UDim2.fromOffset(14, 254), Color3.fromRGB(255, 190, 110))
pickLabel.TextXAlignment = LEFT

local list = Instance.new("ScrollingFrame")
list.Position = UDim2.fromOffset(14, 284)
list.Size = UDim2.new(1, -28, 0, 242)
list.BackgroundColor3 = DARK
list.BorderSizePixel = 0
list.ScrollBarThickness = 6
list.AutomaticCanvasSize = Enum.AutomaticSize.Y
list.CanvasSize = UDim2.new()
list.Parent = win
corner(list, 12)
do
	local gl = Instance.new("UIGridLayout")
	gl.CellSize = UDim2.fromOffset(176, 58)
	gl.CellPadding = UDim2.fromOffset(6, 6)
	gl.SortOrder = Enum.SortOrder.LayoutOrder
	gl.Parent = list
	local lp = Instance.new("UIPadding")
	lp.PaddingTop = UDim.new(0, 6); lp.PaddingBottom = UDim.new(0, 6); lp.PaddingLeft = UDim.new(0, 6); lp.PaddingRight = UDim.new(0, 10)
	lp.Parent = list
end

-- Render --------------------------------------------------------------------
renderSlots = function()
	for i, ui in ipairs(slotUI) do
		local uid = state.training[tostring(i)]
		local item = uid and state.inventory[uid]
		ui.stroke.Color = i == selectedSlot and Color3.fromRGB(255, 150, 40) or GOLD_LINE
		ui.stroke.Thickness = i == selectedSlot and 4 or 2
		ui.remove.Visible = item ~= nil
		if not item then
			ui.name.Text = "Empty - pick a fighter"
			ui.name.TextColor3 = Color3.fromRGB(170, 170, 185)
			ui.info.Text = ""
			ui.fill.Size = UDim2.fromScale(0, 1)
			ui.barTxt.Text = ""
			ui.rate.Text = ""
		else
			local f = Config.FighterById[item.id]
			local zk = item.zk or 0
			ui.name.Text = fighterName(item)
			ui.name.TextColor3 = (f and Config.RarityById[f.rarity] or {}).color or Color3.new(1, 1, 1)
			ui.info.Text = "Zenkai " .. zk .. " / " .. CAP .. "   •   Lv." .. (item.level or 1)
			if zk >= CAP then
				ui.fill.Size = UDim2.fromScale(1, 1)
				ui.barTxt.Text = "ZENKAI MAX"
				ui.rate.Text = "No XP"
			else
				local need = ZenkaiConfig.XPNeed(zk)
				local cur = item.zxp or 0
				ui.fill.Size = UDim2.fromScale(math.clamp(cur / need, 0, 1), 1)
				ui.barTxt.Text = fmt(cur) .. " / " .. fmt(need) .. " XP"
				ui.rate.Text = "+" .. fmt(xpPerMin(item)) .. " XP/min"
			end
		end
	end
	pickLabel.Text = "Choose a fighter for Dummy " .. selectedSlot .. ":"
end

local listSig = ""
buildList = function(force: boolean?)
	local entries = {}
	for uid, item in pairs(state.inventory) do
		table.insert(entries, { uid = uid, item = item, income = fighterIncome(item) })
	end
	table.sort(entries, function(a, b)
		if a.income ~= b.income then return a.income > b.income end
		return (tonumber(a.uid) or 0) < (tonumber(b.uid) or 0)
	end)
	local sig = ""
	for _, e in ipairs(entries) do sig ..= "|" .. e.uid .. ":" .. (e.item.zk or 0) .. ":" .. tostring(slotOf(e.uid)) .. ":" .. tostring(onPad(e.uid)) end
	if sig == listSig and not force then return end
	listSig = sig
	for _, c in ipairs(list:GetChildren()) do
		if c:IsA("GuiButton") or c:IsA("TextLabel") then c:Destroy() end
	end
	if #entries == 0 then
		label(list, "No fighters yet", UDim2.fromOffset(176, 30))
	end
	for i, e in ipairs(entries) do
		local f = Config.FighterById[e.item.id]
		local inSlot = slotOf(e.uid)
		local b = Instance.new("TextButton")
		b.LayoutOrder = i
		b.Text = ""
		b.AutoButtonColor = true
		b.BackgroundColor3 = inSlot and Color3.fromRGB(110, 70, 30) or Color3.fromRGB(45, 40, 66)
		b.Parent = list
		corner(b, 8)
		if inSlot then stroke(b, ACCENT, 2) end
		local n = label(b, fighterName(e.item), UDim2.new(1, -12, 0, 22), UDim2.fromOffset(6, 5),
			(f and Config.RarityById[f.rarity] or {}).color)
		n.TextXAlignment = LEFT
		local zk = e.item.zk or 0
		local sub = inSlot and ("🥋 Dummy " .. inSlot .. "  •  Zenkai " .. zk) or ("Zenkai " .. zk .. (zk >= CAP and " (max)" or "") .. "  •  Lv." .. (e.item.level or 1))
		if onPad(e.uid) then sub ..= "  •  💰 Pad" end
		local s = label(b, sub, UDim2.new(1, -12, 0, 18), UDim2.fromOffset(6, 32), zk >= CAP and Color3.fromRGB(170, 170, 185) or ZK)
		s.TextXAlignment = LEFT
		b.Activated:Connect(function()
			local slot = selectedSlot
			local res = RequestFn:InvokeServer("TrainSet", slot, e.uid)
			if type(res) == "table" and res.ok then
				for k, u in pairs(state.training) do
					if u == e.uid then state.training[k] = nil end
				end
				state.training[tostring(slot)] = e.uid
				-- növbəti boş slotu seç
				for j = 1, SLOTS do
					if not state.training[tostring(j)] then selectedSlot = j break end
				end
				renderSlots()
				buildList(true)
			end
		end)
	end
end

-- 3D: dummy-lərin qarşısında məşq edən fighterlər -----------------------------
local folder = Instance.new("Folder")
folder.Name = "_KFF_Training"
folder.Parent = workspace

-- Hər plotun öz Training Yard-ı (PlotTraining). Məlumat: plot atributu "TrainingData" (GameServer publishTraining)
local HttpService = game:GetService("HttpService")
local TweenService = game:GetService("TweenService")
local PlotTraining = require(Shared:WaitForChild("PlotTraining"))

local plotState = {} -- [plot] = { spots, models = { [i] = { sig, model, bar } } }
local lastScan = {} -- [plot] = os.clock() (yard tapılmayanda təkrar axtarış 5 s-dən bir)

local function itemSig(item): string
	return table.concat({ item.id, item.level or 1, item.variant or "", item.rank or "", item.zk or 0, tostring(item.weapon), tostring(item.trait) }, ":")
end

-- fighterin başı üstündə: ad + Zenkai səviyyəsi + XP barı
local function makeBar(model: Model)
	local adornee = model:FindFirstChild("Head", true) or model.PrimaryPart
	if not adornee then return nil end
	local bb = Instance.new("BillboardGui")
	bb.Name = "ZenkaiBar"
	bb.Size = UDim2.fromOffset(170, 54)
	bb.StudsOffset = Vector3.new(0, 3, 0)
	bb.AlwaysOnTop = true
	bb.LightInfluence = 0
	bb.MaxDistance = 70
	bb.Adornee = adornee
	bb.Parent = model
	local title = Instance.new("TextLabel")
	title.BackgroundTransparency = 1
	title.Size = UDim2.new(1, 0, 0, 26)
	title.Font = FONT
	title.TextScaled = true
	title.TextColor3 = ZK
	title.TextStrokeTransparency = 0.2
	title.Parent = bb
	local bg = Instance.new("Frame")
	bg.Position = UDim2.fromOffset(10, 30)
	bg.Size = UDim2.new(1, -20, 0, 18)
	bg.BackgroundColor3 = Color3.fromRGB(20, 18, 30)
	bg.Parent = bb
	corner(bg, 9)
	stroke(bg, Color3.fromRGB(0, 0, 0), 1.5)
	local fill = Instance.new("Frame")
	fill.Size = UDim2.fromScale(0, 1)
	fill.BackgroundColor3 = ZK
	fill.BorderSizePixel = 0
	fill.Parent = bg
	corner(fill, 9)
	local txt = label(bg, "", UDim2.fromScale(1, 1))
	txt.ZIndex = 2
	return { title = title, fill = fill, txt = txt }
end

local function updateBar(bar, item)
	if not bar then return end
	local zk = item.zk or 0
	bar.title.Text = "🥋 Zenkai " .. zk .. " / " .. CAP
	local k, text
	if zk >= CAP then
		k, text = 1, "ZENKAI MAX"
	else
		local need = ZenkaiConfig.XPNeed(zk)
		local cur = item.zxp or 0
		k = math.clamp(cur / need, 0, 1)
		text = fmt(cur) .. " / " .. fmt(need) .. " XP"
	end
	bar.txt.Text = text
	TweenService:Create(bar.fill, TweenInfo.new(0.6, Enum.EasingStyle.Quad), { Size = UDim2.fromScale(k, 1) }):Play()
end

local function clearPlot(plot)
	local ps = plotState[plot]
	if not ps then return end
	for _, cur in pairs(ps.models) do
		if cur.model then cur.model:Destroy() end
		if cur.dummy then cur.dummy:Destroy() end
	end
	ps.models = {}
end

-- Plotun öz dummy-si (BaseDecor: DummyBody/Head/Arm/Post, hər mat-ın qarşısında): trainee ona vurur,
-- dummy yalnız bu client-də geri atılır və orijinal yerinə qayıdır. :Destroy() = yerinə qaytar (map hissəsi silinmir).
local function knock(dm)
	if dm.busy or not dm.Parent then return end
	dm.busy = true
	local t0 = os.clock()
	task.spawn(function()
		while dm.Parent and os.clock() - t0 < 0.7 do
			local off = math.sin((os.clock() - t0) / 0.7 * math.pi) * 1.4
			for p, cf in pairs(dm.parts) do
				if p.Parent then p.CFrame = cf + dm.dir * off end
			end
			task.wait()
		end
		for p, cf in pairs(dm.parts) do
			if p.Parent then p.CFrame = cf end
		end
		dm.busy = false
	end)
end

local function makeDummy(plot: Instance, spot: CFrame)
	local body, best = nil, 14
	for _, p in ipairs(plot:GetDescendants()) do
		if p:IsA("BasePart") and p.Name == "DummyBody" then
			local d = Vector3.new(p.Position.X - spot.X, 0, p.Position.Z - spot.Z).Magnitude
			if d < best then body, best = p, d end
		end
	end
	if not body then return nil end
	local dm = { parts = {}, Parent = true, busy = false }
	for _, p in ipairs(body.Parent:GetChildren()) do
		if p:IsA("BasePart") and p.Name:sub(1, 5) == "Dummy"
			and Vector3.new(p.Position.X - body.Position.X, 0, p.Position.Z - body.Position.Z).Magnitude < 4 then
			dm.parts[p] = p.CFrame
		end
	end
	local flat = Vector3.new(body.Position.X - spot.X, 0, body.Position.Z - spot.Z)
	dm.dir = flat.Magnitude > 0.1 and flat.Unit or spot.LookVector
	function dm:Destroy()
		self.Parent = nil
		for p, cf in pairs(self.parts) do
			if p.Parent then p.CFrame = cf end
		end
	end
	return dm
end

local function refreshPlot(plot: Instance)
	local ps = plotState[plot]
	if not ps then
		if (lastScan[plot] or 0) > os.clock() - 5 then return end
		lastScan[plot] = os.clock()
		local yard = PlotTraining.Find(plot)
		if not yard then return end
		ps = { spots = yard.spots, models = {} }
		plotState[plot] = ps
	end
	local list = {}
	local raw = plot:GetAttribute("TrainingData")
	if (plot:GetAttribute("OwnerUserId") or 0) ~= 0 and type(raw) == "string" then
		local ok, dec = pcall(HttpService.JSONDecode, HttpService, raw)
		if ok and type(dec) == "table" then list = dec end
	end
	-- öz plotumda: ən təzə məlumat birbaşa DataUpdate-dən (zxp hər saniyə)
	if plot:GetAttribute("OwnerUserId") == player.UserId then
		list = {}
		for i = 1, SLOTS do
			local uid = state.training[tostring(i)]
			list[i] = (uid and state.inventory[uid]) or false
		end
	end
	for i = 1, SLOTS do
		local item = type(list[i]) == "table" and list[i] or nil
		local sig = item and itemSig(item) or ""
		local cur = ps.models[i]
		if not cur or cur.sig ~= sig then
			if cur and cur.model then cur.model:Destroy() end
			if cur and cur.dummy then cur.dummy:Destroy() end
			local m, bar, dummy
			if item and ps.spots[i] then
				local ok, built = pcall(Builder.Build, item.id, item.level, ps.spots[i], item.variant, item.rank, item.zk, item.weapon, nil, item.trait)
				if ok and built then
					built.Name = plot.Name .. "_Training" .. i
					-- yalnız Zenkai barı: spec paneli (Info: ad, Lv, Power, Ki/s) silinir
					for _, d in ipairs(built:GetDescendants()) do
						if d:IsA("BillboardGui") and d.Name == "Info" then d:Destroy() end
					end
					built.Parent = folder
					m = built
					bar = makeBar(built)
					dummy = makeDummy(plot, ps.spots[i])
					if dummy then
						built:GetAttributeChangedSignal("TrainHit"):Connect(function()
							task.delay(0.25, function() if dummy.Parent then knock(dummy) end end)
						end)
					end
					built:SetAttribute("TrainAct", "Combo,Kick,KiWave") -- FighterIdle: məşq hərəkətləri (dummy-yə)
				end
			end
			cur = { sig = sig, model = m, bar = bar, dummy = dummy }
			ps.models[i] = cur
		end
		if item then updateBar(cur.bar, item) end
	end
end

local function refreshModels()
	local plots = workspace:FindFirstChild("Plots")
	if not plots then return end
	for _, plot in ipairs(plots:GetChildren()) do
		local ok, err = pcall(refreshPlot, plot)
		if not ok then warn("[TrainingUI]", plot.Name, err) end
	end
end

task.spawn(function()
	local plots = workspace:WaitForChild("Plots")
	local function hook(plot: Instance)
		plot:GetAttributeChangedSignal("TrainingData"):Connect(function() pcall(refreshPlot, plot) end)
		plot:GetAttributeChangedSignal("OwnerUserId"):Connect(function()
			clearPlot(plot)
			pcall(refreshPlot, plot)
		end)
	end
	for _, p in ipairs(plots:GetChildren()) do hook(p) end
	plots.ChildAdded:Connect(hook)
	-- yard gec yüklənə bilər (streaming): tapılmayan plotları təkrar yoxla
	while true do
		refreshModels()
		task.wait(5)
	end
end)

-- Açılış --------------------------------------------------------------------
closeBtn.Activated:Connect(function()
	win.Visible = false
end)

game:GetService("ProximityPromptService").PromptTriggered:Connect(function(prompt)
	if prompt.Name == "OpenFighters" then win.Visible=false return end
 if prompt.Name == "OpenTraining" and not win.Visible then
		win.Visible = true
		for j = 1, SLOTS do
			if not state.training[tostring(j)] then selectedSlot = j break end
		end
		renderSlots()
		buildList(true)
	end
end)

-- Data ----------------------------------------------------------------------
DataEvent.OnClientEvent:Connect(function(d)
	if type(d) ~= "table" then return end
	if type(d.Inventory) == "table" then state.inventory = d.Inventory end
	if type(d.Training) == "table" then state.training = d.Training end
	if type(d.Placed) == "table" then state.placed = d.Placed end
	if type(d.Upgrades) == "table" then state.upgrades = d.Upgrades end
	if type(d.Zenkai) == "table" and type(d.Zenkai.Tree) == "table" then state.tree = d.Zenkai.Tree end
	refreshModels()
	if win.Visible then
		renderSlots()
		buildList(false)
	end
end)
