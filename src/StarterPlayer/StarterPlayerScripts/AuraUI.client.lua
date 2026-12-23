-- LocalScript: StarterPlayerScripts/AuraUI
-- Aura Shop pəncərəsi: Ki ilə aura roll (CS case kimi sürüşən lent), Auto Roll (seçilən nadirlikdə dayanır),
-- aura siyahısı + Equip. Açılış: xəritədəki AuraShop stendinin "OpenAuraShop" promptu (_build/AuraShop.build.lua).
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local TweenService = game:GetService("TweenService")

local player = Players.LocalPlayer
local Shared = ReplicatedStorage:WaitForChild("Shared")
local Config = require(Shared:WaitForChild("GameConfig"))
local AuraConfig = require(Shared:WaitForChild("AuraConfig"))
local BlessingConfig = require(Shared:WaitForChild("BlessingConfig"))

-- Gods' Blessing aura luck çarpanı (server AuraRoll ilə eyni)
local function blessingLuck(): number
	return BlessingConfig.Mult("auraLuck", workspace:GetServerTimeNow())
end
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
local ACCENT = Color3.fromRGB(60, 170, 255)

local STOP_CHOICES = { "Rare", "Epic", "Legendary", "Mythic", "Secret" }

local state = {
	coins = 0,
	auras = { Owned = {}, Pity = 0, Rolls = 0 },
	rolling = false,
	auto = false,
	stopAt = "Legendary",
	lastAura = nil,
	upgrades = {},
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

local function rarityColor(a)
	return AuraConfig.RarityColor(a.rarity)
end

local function paintRarity(textObj, a)
	textObj.TextColor3 = rarityColor(a)
	if AuraConfig.RarityById[a.rarity].rainbow then
		textObj.TextColor3 = Color3.new(1, 1, 1)
		rainbowGradient(textObj)
	end
end

local function chanceText(chance: number): string
	if chance >= 1 then return (chance % 1 == 0 and tostring(chance) or string.format("%.1f", chance)) .. "%" end
	return "1 in " .. fmt(math.floor(100 / chance + 0.5))
end

-- Aura "nişanı": parlayan dairə (aura rəngi -> color2)
local function auraIcon(parent, a, size, pos)
	local c = frame(parent, size, pos, Color3.new(1, 1, 1))
	corner(c, UDim.new(1, 0))
	local ar = Instance.new("UIAspectRatioConstraint"); ar.Parent = c
	if a.style == "rainbow" then
		rainbowGradient(c)
	else
		local g = Instance.new("UIGradient"); g.Rotation = 90
		g.Color = ColorSequence.new(a.color, a.color2); g.Parent = c
	end
	local st = Instance.new("UIStroke"); st.Thickness = 2; st.Color = a.color2; st.Transparency = 0.3; st.Parent = c
	return c
end

-- Window --------------------------------------------------------------------
local gui = Instance.new("ScreenGui")
gui.Name = "AuraUI"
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
local header = PanelStyle.window(win, ACCENT, "Aura Shop", "🌀")
PanelStyle.shadow(win, 10, 0.5)
local closeBtn = button(header, "X", UDim2.new(0, 42, 0, 40), UDim2.new(1, -48, 0, 4), Color3.fromRGB(230, 70, 70))

-- Sol: roll
local main = frame(win, UDim2.new(0.64, -18, 1, -80), UDim2.new(0, 12, 0, 68), CARD, 0.2)
corner(main, UDim.new(0, 12))

-- Case lenti
local W, PAD = 112, 8
local STEP = W + PAD
local COUNT, WIN_INDEX = 56, 48

local clip = frame(main, UDim2.new(0.96, 0, 0.4, 0), UDim2.new(0.02, 0, 0.03, 0), Color3.fromRGB(14, 12, 22))
clip.ClipsDescendants = true
corner(clip, UDim.new(0, 10))
local strip = frame(clip, UDim2.new(0, COUNT * STEP, 1, 0), UDim2.new(), CARD, 1)
-- kənarlarda qaralma
for _, side in ipairs({ 0, 1 }) do
	local shade = frame(clip, UDim2.new(0.18, 0, 1, 0), UDim2.new(side * 0.82, 0, 0, 0), Color3.fromRGB(14, 12, 22))
	shade.ZIndex = 3
	local g = Instance.new("UIGradient")
	g.Transparency = NumberSequence.new(side == 0 and 0 or 1, side == 0 and 1 or 0)
	g.Parent = shade
end
-- orta xətt
local marker = frame(clip, UDim2.new(0, 4, 1, 0), UDim2.new(0.5, -2, 0, 0), Color3.fromRGB(255, 215, 60))
marker.ZIndex = 4
for _, y in ipairs({ 0, 1 }) do
	local tri = label(clip, y == 0 and "▼" or "▲", UDim2.fromOffset(26, 22), UDim2.new(0.5, -13, y, y == 0 and -4 or -18), Color3.fromRGB(255, 215, 60))
	tri.ZIndex = 4
end

local resultLabel = label(main, "Roll to get an aura!", UDim2.new(0.9, 0, 0.09, 0), UDim2.new(0.05, 0, 0.45, 0), Color3.fromRGB(230, 230, 240))
local resultScale = Instance.new("UIScale"); resultScale.Parent = resultLabel
local bonusLabel = label(main, "", UDim2.new(0.9, 0, 0.06, 0), UDim2.new(0.05, 0, 0.545, 0), Color3.fromRGB(255, 230, 120))

local rollBtn = button(main, "Roll  •  " .. fmtKi(AuraConfig.RollCost(0)) .. " Ki",UDim2.new(0.36, 0, 0.12, 0), UDim2.new(0.03, 0, 0.63, 0), Color3.fromRGB(240, 170, 40))
local autoBtn = button(main, "Auto Roll: OFF", UDim2.new(0.3, 0, 0.12, 0), UDim2.new(0.405, 0, 0.63, 0), Color3.fromRGB(90, 90, 120))
local stopBtn = button(main, "", UDim2.new(0.25, 0, 0.12, 0), UDim2.new(0.72, 0, 0.63, 0), Color3.fromRGB(110, 80, 170))
local pityLabel = label(main, "", UDim2.new(0.94, 0, 0.055, 0), UDim2.new(0.03, 0, 0.77, 0), Color3.fromRGB(255, 120, 150))
local equippedLabel = label(main, "", UDim2.new(0.66, 0, 0.1, 0), UDim2.new(0.03, 0, 0.86, 0), Color3.fromRGB(200, 230, 255))
equippedLabel.TextXAlignment = Enum.TextXAlignment.Left
local unequipBtn = button(main, "Unequip", UDim2.new(0.26, 0, 0.1, 0), UDim2.new(0.71, 0, 0.86, 0), Color3.fromRGB(200, 90, 60))

local flash = frame(win, UDim2.fromScale(1, 1), nil, Color3.new(1, 1, 1), 1)
flash.ZIndex = 20
corner(flash, UDim.new(0, 12))

-- Sağ: aura siyahısı
local side = frame(win, UDim2.new(0.36, -12, 1, -80), UDim2.new(0.64, 0, 0, 68), CARD, 0.2)
corner(side, UDim.new(0, 12))
label(side, "Auras", UDim2.new(0.9, 0, 0, 30), UDim2.new(0.05, 0, 0, 6))
local listScroll = Instance.new("ScrollingFrame")
listScroll.BackgroundTransparency = 1
listScroll.BorderSizePixel = 0
listScroll.Position = UDim2.new(0, 6, 0, 42)
listScroll.Size = UDim2.new(1, -12, 1, -48)
listScroll.AutomaticCanvasSize = Enum.AutomaticSize.Y
listScroll.CanvasSize = UDim2.new()
listScroll.ScrollBarThickness = 6
listScroll.Parent = side
do
	local l = Instance.new("UIListLayout")
	l.Padding = UDim.new(0, 6)
	l.SortOrder = Enum.SortOrder.LayoutOrder
	l.Parent = listScroll
end

local statusLabel = label(win, "", UDim2.new(0.6, 0, 0, 22), UDim2.new(0.2, 0, 1, -24), Color3.fromRGB(255, 120, 120))
local function setStatus(text)
	statusLabel.Text = text or ""
	if text and text ~= "" then
		task.delay(3, function()
			if statusLabel.Text == text then statusLabel.Text = "" end
		end)
	end
end

-- Auto Roll mini göstəricisi (pəncərə bağlı ikən)
local mini = Instance.new("TextButton")
mini.Name = "AuraAutoMini"
mini.AnchorPoint = Vector2.new(0.5, 0)
mini.Position = UDim2.new(0.5, 0, 0, 168)
mini.Size = UDim2.fromOffset(230, 34)
mini.BackgroundColor3 = Color3.fromRGB(30, 40, 60)
mini.BackgroundTransparency = 0.15
mini.Font = FONT
mini.TextScaled = true
mini.TextColor3 = Color3.new(1, 1, 1)
mini.Text = ""
mini.Visible = false
mini.Parent = gui
corner(mini, UDim.new(1, 0))
do
	local st = Instance.new("UIStroke"); st.Color = ACCENT; st.Thickness = 2
	st.ApplyStrokeMode = Enum.ApplyStrokeMode.Border; st.Parent = mini
	local pad = Instance.new("UIPadding"); pad.PaddingTop = UDim.new(0, 5); pad.PaddingBottom = UDim.new(0, 5); pad.Parent = mini
end

-- Refresh -------------------------------------------------------------------
local function refreshButtons()
	autoBtn.Text = state.auto and "Auto Roll: ON" or "Auto Roll: OFF"
	autoBtn.BackgroundColor3 = state.auto and Color3.fromRGB(60, 170, 90) or Color3.fromRGB(90, 90, 120)
	stopBtn.Text = "Stop at: " .. state.stopAt .. "+"
	rollBtn.BackgroundColor3 = (state.rolling or state.auto) and Color3.fromRGB(110, 100, 90) or Color3.fromRGB(240, 170, 40)
	local a = state.auras
	rollBtn.Text = "Roll  •  " .. fmtKi(AuraConfig.RollCost(a.PeakIncome)) .. " Ki"
	local bless = blessingLuck()
	local shopLuck = AuraConfig.ShopLuck(a.PeakIncome, Config.UpgradeBonus("AuraLuck", state.upgrades.AuraLuck or 0)) * bless
	pityLabel.Text = "🍀 Shop Luck x" .. string.format("%.2f", shopLuck)
		.. (bless > 1 and ("  (✨ Blessing x" .. bless .. "!)") or "")
		.. "   •   " .. AuraConfig.PityRarity .. " pity: " .. (a.Pity or 0) .. " / " .. AuraConfig.PityEvery
		.. "   •   Rolls: " .. fmt(a.Rolls or 0)
	pityLabel.TextColor3 = bless > 1 and Color3.fromRGB(120, 255, 140) or Color3.fromRGB(255, 120, 150)
	local eq = AuraConfig.Get(a.Equipped)
	equippedLabel.Text = eq and ("Equipped: " .. eq.name .. "  (" .. AuraConfig.BonusText(eq) .. ")") or "Equipped: none"
	unequipBtn.Visible = eq ~= nil
	local last = AuraConfig.Get(state.lastAura)
	mini.Visible = state.auto and not win.Visible
	mini.Text = "🌀 Auto Roll" .. (last and ("  •  " .. last.name) or "")
end

local listSig = ""
local function rebuildList()
	local a = state.auras
	local luck = AuraConfig.ShopLuck(a.PeakIncome, Config.UpgradeBonus("AuraLuck", state.upgrades.AuraLuck or 0)) * blessingLuck()
	local sig =tostring(a.Equipped) .. "|" .. string.format("%.3f", luck)
	for _, au in ipairs(AuraConfig.List) do sig ..= "|" .. tostring(a.Owned[au.id] or 0) end
	if sig == listSig then return end
	listSig = sig
	for _, c in ipairs(listScroll:GetChildren()) do
		if c:IsA("GuiObject") then c:Destroy() end
	end
	-- ən nadirdən aşağı
	for i = #AuraConfig.List, 1, -1 do
		local au = AuraConfig.List[i]
		local owned = tonumber(a.Owned[au.id]) or 0
		local row = frame(listScroll, UDim2.new(1, -8, 0, 62), nil, Color3.fromRGB(22, 20, 32))
		row.LayoutOrder = #AuraConfig.List - i
		corner(row, UDim.new(0, 10))
		local st = Instance.new("UIStroke"); st.Color = rarityColor(au); st.Thickness = 2
		st.Transparency = owned > 0 and 0 or 0.6; st.Parent = row
		auraIcon(row, au, UDim2.fromOffset(40, 40), UDim2.fromOffset(8, 11))
		local name = label(row, owned > 0 and au.name or "???", UDim2.new(1, -150, 0, 22), UDim2.fromOffset(56, 6))
		name.TextXAlignment = Enum.TextXAlignment.Left
		if owned > 0 then paintRarity(name, au) else name.TextColor3 = Color3.fromRGB(150, 150, 165) end
		local info = label(row, au.rarity .. " • " .. chanceText(AuraConfig.Chance(au.id, luck)) ..(owned > 0 and (" • x" .. owned) or ""),
			UDim2.new(1, -150, 0, 16), UDim2.fromOffset(56, 29), Color3.fromRGB(190, 190, 205))
		info.TextXAlignment = Enum.TextXAlignment.Left
		local bonus = label(row, AuraConfig.BonusText(au), UDim2.new(1, -150, 0, 13), UDim2.fromOffset(56, 46), Color3.fromRGB(255, 230, 120))
		bonus.TextXAlignment = Enum.TextXAlignment.Left
		if a.Equipped == au.id then
			label(row, "Equipped", UDim2.fromOffset(84, 24), UDim2.new(1, -92, 0.5, -12), Color3.fromRGB(110, 255, 120))
		elseif owned > 0 then
			local b = button(row, "Equip", UDim2.fromOffset(84, 34), UDim2.new(1, -92, 0.5, -17), Color3.fromRGB(60, 170, 90))
			b.Activated:Connect(function()
				local ok, res = pcall(RequestFn.InvokeServer, RequestFn, "AuraEquip", au.id)
				if not ok or type(res) ~= "table" or not res.ok then
					setStatus(ok and type(res) == "table" and res.msg or "Request failed")
				end
			end)
		end
	end
end

-- Case lenti ----------------------------------------------------------------
local rng = Random.new()

-- Lentdə doldurucu auralar: nadir olanlar real şansdan tez-tez görünür (həyəcan üçün), nəticəyə təsiri yoxdur
local function fillerId(): string
	local total = 0
	for _, a in ipairs(AuraConfig.List) do total += math.sqrt(a.chance) end
	local r = rng:NextNumber() * total
	for _, a in ipairs(AuraConfig.List) do
		r -= math.sqrt(a.chance)
		if r <= 0 then return a.id end
	end
	return AuraConfig.List[1].id
end

local function makeCaseCard(i: number, id: string)
	local a = AuraConfig.ById[id]
	local c = frame(strip, UDim2.new(0, W, 1, -16), UDim2.fromOffset((i - 1) * STEP, 8), Color3.fromRGB(30, 28, 44))
	corner(c, UDim.new(0, 10))
	local st = Instance.new("UIStroke"); st.Color = rarityColor(a); st.Thickness = 3
	st.ApplyStrokeMode = Enum.ApplyStrokeMode.Border; st.Parent = c
	local glow = frame(c, UDim2.new(1, 0, 0.45, 0), UDim2.fromScale(0, 0.55), rarityColor(a))
	corner(glow, UDim.new(0, 10))
	local g = Instance.new("UIGradient"); g.Rotation = 90
	g.Transparency = NumberSequence.new(1, 0.45); g.Parent = glow
	auraIcon(c, a, UDim2.new(0.56, 0, 0.56, 0), UDim2.new(0.22, 0, 0.06, 0))
	local n = label(c, a.name, UDim2.new(0.92, 0, 0.18, 0), UDim2.new(0.04, 0, 0.62, 0))
	n.ZIndex = 2
	local r = label(c, a.rarity, UDim2.new(0.8, 0, 0.13, 0), UDim2.new(0.1, 0, 0.82, 0))
	r.ZIndex = 2
	paintRarity(r, a)
	return c
end

local function spin(winnerId: string, duration: number)
	for _, c in ipairs(strip:GetChildren()) do
		if c:IsA("GuiObject") then c:Destroy() end
	end
	local winnerCard
	for i = 1, COUNT do
		local c = makeCaseCard(i, i == WIN_INDEX and winnerId or fillerId())
		if i == WIN_INDEX then winnerCard = c end
	end
	-- mərkəz: sarı xəttin REAL ekran yeri (clip-ə nisbətən). Əvvəl clip ölçüsündən hesablanırdı, layout gecikəndə kart səhv yerə düşürdü.
	if clip.AbsoluteSize.X <= 0 then task.wait(0.1) end
	local center = marker.AbsolutePosition.X + marker.AbsoluteSize.X / 2 - clip.AbsolutePosition.X
	strip.Position = UDim2.fromOffset(center - W / 2 - STEP * 2, 0)
	local jitter = rng:NextNumber(-W * 0.38, W * 0.38)
	local targetX = center - ((WIN_INDEX - 1) * STEP + W / 2 + jitter)
	local tw = TweenService:Create(strip, TweenInfo.new(duration, Enum.EasingStyle.Quint, Enum.EasingDirection.Out),
		{ Position = UDim2.fromOffset(targetX, 0) })
	local lastIdx = -1
	local conn = RunService.RenderStepped:Connect(function()
		local idx = math.floor((center - strip.Position.X.Offset) / STEP)
		if idx ~= lastIdx then
			lastIdx = idx
		end
	end)
	tw:Play()
	task.wait(duration + 0.05) -- Completed:Wait əvəzinə: tween ləğv olsa da spin donub qalmasın
	conn:Disconnect()
	-- qalib kart parlayır
	if winnerCard then
		local st = winnerCard:FindFirstChildOfClass("UIStroke")
		if st then
			st.Thickness = 6
			TweenService:Create(st, TweenInfo.new(0.5, Enum.EasingStyle.Sine, Enum.EasingDirection.InOut, 2, true), { Thickness = 3 }):Play()
		end
	end
end

local function showResult(res)
	local a = AuraConfig.ById[res.aura]
	state.lastAura = res.aura
	for _, g in ipairs(resultLabel:GetChildren()) do
		if g:IsA("UIGradient") then g:Destroy() end
	end
	resultLabel.Text = "You got " .. a.name .. "!" .. (res.pity and "  (PITY)" or "")
	paintRarity(resultLabel, a)
	bonusLabel.Text = a.rarity .. "  •  " .. AuraConfig.BonusText(a) .. (res.equipped and "  •  Auto-equipped!" or "")
	resultScale.Scale = 0.6
	TweenService:Create(resultScale, TweenInfo.new(0.35, Enum.EasingStyle.Back, Enum.EasingDirection.Out), { Scale = 1 }):Play()
	if AuraConfig.RarityOrder(a.rarity) >= AuraConfig.RarityOrder(AuraConfig.ScreenFxRarity) and win.Visible then
		flash.BackgroundColor3 = a.style == "rainbow" and Color3.new(1, 1, 1) or a.color
		flash.BackgroundTransparency = 0.3
		TweenService:Create(flash, TweenInfo.new(0.8), { BackgroundTransparency = 1 }):Play()
	end
	refreshButtons()
end

-- Roll / Auto ---------------------------------------------------------------
local function doRoll(): (boolean, any)
	if state.rolling then return false end
	state.rolling = true
	refreshButtons()
	player:SetAttribute("AuraRollHold", true) -- PlayerAura: aura görüntüsü lent dayanandan sonra (yalnız lokal)
	local ok, res = pcall(RequestFn.InvokeServer, RequestFn, "AuraRoll")
	if not ok or type(res) ~= "table" or not res.ok then
		-- müvəqqəti xətalar (rate limit, yüklənmə, şəbəkə) auto-nu dayandırmır: autoLoop yenidən cəhd edir
		local transient = (not ok) or (type(res) == "table" and (res.msg == "Slow down!" or res.msg == "Still loading..." or res.msg == "Request failed"))
		player:SetAttribute("AuraRollHold", nil)
		state.rolling = false
		if not transient then state.auto = false end
		setStatus(ok and type(res) == "table" and res.msg or "Request failed")
		refreshButtons()
		return false, transient
	end
	local okSpin, spinErr = pcall(spin, res.aura, state.auto and 1.6 or 4)
	if not okSpin then warn("[AuraUI] spin: " .. tostring(spinErr)) end
	player:SetAttribute("AuraRollHold", nil)
	state.rolling = false
	if state.pendingAuras then
		state.auras = state.pendingAuras
		state.pendingAuras = nil
	end
	showResult(res)
	if win.Visible then rebuildList() end
	refreshButtons()
	return true, res
end

local function autoLoop()
	while state.auto do
		local ok, res = doRoll()
		if not ok then
			if state.auto and res == true then
				task.wait(1) -- müvəqqəti xəta: yenidən cəhd
				continue
			end
			break
		end
		local a = AuraConfig.ById[res.aura]
		if AuraConfig.RarityOrder(a.rarity) >= AuraConfig.RarityOrder(state.stopAt) then
			state.auto = false
			setStatus("Auto Roll stopped: " .. a.name .. " (" .. a.rarity .. ")")
			break
		end
		task.wait(0.35)
	end
	refreshButtons()
end

rollBtn.Activated:Connect(function()
	if state.auto or state.rolling then return end
	task.spawn(doRoll)
end)
autoBtn.Activated:Connect(function()
	state.auto = not state.auto
	refreshButtons()
	if state.auto and not state.rolling then task.spawn(autoLoop) end
end)
stopBtn.Activated:Connect(function()
	local idx = table.find(STOP_CHOICES, state.stopAt) or 1
	state.stopAt = STOP_CHOICES[idx % #STOP_CHOICES + 1]
	refreshButtons()
end)
unequipBtn.Activated:Connect(function()
	pcall(RequestFn.InvokeServer, RequestFn, "AuraEquip", false)
end)

local function openWin()
	win.Visible = true
	listSig = ""
	rebuildList()
	refreshButtons()
end
closeBtn.Activated:Connect(function()
	win.Visible = false
	refreshButtons()
end)
mini.Activated:Connect(openWin)

game:GetService("ProximityPromptService").PromptTriggered:Connect(function(prompt)
	if prompt.Name == "OpenAuraShop" and not win.Visible then
		openWin()
	end
end)

-- Data ----------------------------------------------------------------------
DataEvent.OnClientEvent:Connect(function(d)
	if type(d) ~= "table" then return end
	state.coins = d.Coins or state.coins
	if type(d.Upgrades) == "table" then state.upgrades = d.Upgrades end
	if type(d.Auras) == "table" then
		d.Auras.Owned = d.Auras.Owned or {}
		if state.rolling then
			state.pendingAuras = d.Auras -- lent dayanana qədər nəticəni göstərmə
			return
		end
		state.auras = d.Auras
	end
	if win.Visible then
		rebuildList()
	end
	refreshButtons()
end)

-- ilk görünüş: lentdə bir neçə aura
for i = 1, COUNT do makeCaseCard(i, fillerId()) end
refreshButtons()

-- Blessing başlayanda / bitəndə luck və şanslar dərhal yenilənsin
task.spawn(function()
	local last = blessingLuck()
	while true do
		task.wait(1)
		local now = blessingLuck()
		if now ~= last then
			last = now
			refreshButtons()
			if win.Visible then rebuildList() end
		end
	end
end)
