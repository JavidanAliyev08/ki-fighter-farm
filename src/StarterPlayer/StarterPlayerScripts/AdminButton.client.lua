-- Admin test düyməsi (+1M Ki) və altında Admin Panel. Yalnız serverin "IsAdmin" ilə təsdiqlədiyi oyunçulara görünür.
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local player = Players.LocalPlayer
local remotes = ReplicatedStorage:WaitForChild("Remotes")
local isAdminRemote = remotes:WaitForChild("IsAdmin")
local giveRemote = remotes:WaitForChild("GiveTestCash")

local ok, isAdmin = pcall(isAdminRemote.InvokeServer, isAdminRemote)
if not ok or isAdmin ~= true then
	return
end

local gui = Instance.new("ScreenGui")
gui.Name = "AdminTools"
gui.ResetOnSpawn = false
gui.DisplayOrder = 100
gui.Parent = player:WaitForChild("PlayerGui")


---------------------------------------------------------------------------
-- ADMIN PANEL (+1M Ki-nin altındakı düymə). Hər əməliyyat serverdə yenidən yoxlanılır.
---------------------------------------------------------------------------
local UserInputService = game:GetService("UserInputService")
local RunService = game:GetService("RunService")
local Shared = ReplicatedStorage:WaitForChild("Shared")
local Config = require(Shared:WaitForChild("GameConfig"))
local RankConfig = require(Shared:WaitForChild("RankConfig"))
local AuraConfig = require(Shared:WaitForChild("AuraConfig"))
local actionRemote = remotes:WaitForChild("AdminAction")

local FONT = Enum.Font.FredokaOne
local DARK = Color3.fromRGB(20, 22, 34)

local function round(inst: Instance, r: number)
	local c = Instance.new("UICorner")
	c.CornerRadius = UDim.new(0, r)
	c.Parent = inst
end

local function outline(inst: Instance)
	local s = Instance.new("UIStroke")
	s.Thickness = 2
	s.Color = Color3.fromRGB(10, 10, 20)
	s.ApplyStrokeMode = Enum.ApplyStrokeMode.Border
	s.Parent = inst
end

local openBtn = Instance.new("TextButton")
openBtn.Name = "AdminPanelButton"
openBtn.Position = UDim2.new(0, 12, 0.14, 56)
openBtn.Size = UDim2.new(0, 140, 0, 42)
openBtn.BackgroundColor3 = Color3.fromRGB(230, 60, 80)
openBtn.Font = FONT
openBtn.TextScaled = true
openBtn.TextColor3 = Color3.new(1, 1, 1)
openBtn.Text = "Admin"
openBtn.Parent = gui
-- sol HUD sütununun (HudColumn) sağında, yuxarıda: Menu / Inventory ilə üst-üstə düşməsin
do
	local HudColumn = require(Shared:WaitForChild("HudColumn"))
	HudColumn.OnChange(gui, function(scale, _, top)
		openBtn.Position = UDim2.fromOffset(HudColumn.Right(scale), top)
	end)
end
round(openBtn, 10)
outline(openBtn)

local panel = Instance.new("Frame")
panel.Name = "AdminPanel"
panel.Visible = false
panel.Position = UDim2.new(0, 140, 0.14, 0)
panel.Size = UDim2.new(0, 340, 0.7, 0)
panel.BackgroundColor3 = DARK
panel.BackgroundTransparency = 0.05
panel.Parent = gui
round(panel, 12)
outline(panel)

local sizeLimit = Instance.new("UISizeConstraint")
sizeLimit.MaxSize = Vector2.new(340, 560)
sizeLimit.Parent = panel

local title = Instance.new("TextLabel")
title.BackgroundTransparency = 1
title.Position = UDim2.fromOffset(12, 6)
title.Size = UDim2.new(1, -60, 0, 30)
title.Font = FONT
title.TextScaled = true
title.TextXAlignment = Enum.TextXAlignment.Left
title.TextColor3 = Color3.fromRGB(255, 90, 110)
title.Text = "Admin Panel"
title.Parent = panel

local closeBtn = Instance.new("TextButton")
closeBtn.Position = UDim2.new(1, -40, 0, 6)
closeBtn.Size = UDim2.fromOffset(32, 30)
closeBtn.BackgroundColor3 = Color3.fromRGB(200, 50, 60)
closeBtn.Font = FONT
closeBtn.TextScaled = true
closeBtn.TextColor3 = Color3.new(1, 1, 1)
closeBtn.Text = "X"
closeBtn.Parent = panel
round(closeBtn, 8)

local status = Instance.new("TextLabel")
status.BackgroundTransparency = 1
status.AnchorPoint = Vector2.new(0, 1)
status.Position = UDim2.new(0, 12, 1, -4)
status.Size = UDim2.new(1, -24, 0, 22)
status.Font = FONT
status.TextScaled = true
status.TextXAlignment = Enum.TextXAlignment.Left
status.TextColor3 = Color3.fromRGB(200, 200, 210)
status.Text = ""
status.Parent = panel

local scroll = Instance.new("ScrollingFrame")
scroll.BackgroundTransparency = 1
scroll.Position = UDim2.fromOffset(8, 42)
scroll.Size = UDim2.new(1, -16, 1, -72)
scroll.CanvasSize = UDim2.new()
scroll.AutomaticCanvasSize = Enum.AutomaticSize.Y
scroll.ScrollBarThickness = 6
scroll.BorderSizePixel = 0
scroll.Parent = panel

local list = Instance.new("UIListLayout")
list.Padding = UDim.new(0, 6)
list.SortOrder = Enum.SortOrder.LayoutOrder
list.Parent = scroll

local order = 0
local function nextOrder(): number
	order += 1
	return order
end

local function header(text: string)
	local l = Instance.new("TextLabel")
	l.LayoutOrder = nextOrder()
	l.BackgroundTransparency = 1
	l.Size = UDim2.new(1, -8, 0, 24)
	l.Font = FONT
	l.TextScaled = true
	l.TextXAlignment = Enum.TextXAlignment.Left
	l.TextColor3 = Color3.fromRGB(255, 220, 90)
	l.Text = text
	l.Parent = scroll
end

-- bir sırada bərabər enli düymələr
local function row(height: number?): Frame
	local f = Instance.new("Frame")
	f.LayoutOrder = nextOrder()
	f.BackgroundTransparency = 1
	f.Size = UDim2.new(1, -8, 0, height or 34)
	f.Parent = scroll
	local l = Instance.new("UIListLayout")
	l.FillDirection = Enum.FillDirection.Horizontal
	l.Padding = UDim.new(0, 6)
	l.SortOrder = Enum.SortOrder.LayoutOrder
	l.Parent = f
	return f
end

local function button(parent: Instance, text: string, color: Color3, widthScale: number, onClick: () -> ()): TextButton
	local b = Instance.new("TextButton")
	b.Size = UDim2.new(widthScale, -6, 1, 0)
	b.BackgroundColor3 = color
	b.Font = FONT
	b.TextScaled = true
	b.TextColor3 = Color3.new(1, 1, 1)
	b.Text = text
	b.Parent = parent
	round(b, 8)
	local pad = Instance.new("UIPadding")
	pad.PaddingLeft = UDim.new(0, 4)
	pad.PaddingRight = UDim.new(0, 4)
	pad.PaddingTop = UDim.new(0, 3)
	pad.PaddingBottom = UDim.new(0, 3)
	pad.Parent = b
	b.Activated:Connect(onClick)
	return b
end

local busy = false
local function act(action: string, ...)
	if busy then return end
	busy = true
	local ok, res = pcall(actionRemote.InvokeServer, actionRemote, action, ...)
	busy = false
	if ok and type(res) == "table" then
		status.TextColor3 = res.ok and Color3.fromRGB(120, 255, 140) or Color3.fromRGB(255, 110, 110)
		status.Text = tostring(res.msg)
	else
		status.TextColor3 = Color3.fromRGB(255, 110, 110)
		status.Text = "Request failed"
	end
end

-- Ki ----------------------------------------------------------------------
header("Ki")
do
	local r = row()
	local GREEN = Color3.fromRGB(60, 170, 90)
	local btns = {}
	for i, amount in ipairs({ 1e6, 1e8, 1e10, 1e12 }) do
		btns[i] = { button(r, "", GREEN, 1 / 4, function() act("AddKi", amount) end), amount }
	end
	local function relabel() -- yazılar oyunçunun Ki səviyyəsi ilə
		for _, b in ipairs(btns) do b[1].Text = "+" .. Config.FormatKi(b[2]) end
	end
	player:GetAttributeChangedSignal("KiTierMult"):Connect(relabel)
	relabel()
end

-- Capsules ----------------------------------------------------------------
header("Capsules")
do
	local r = row(38)
	button(r, "Skip all capsule timers", Color3.fromRGB(240, 140, 40), 1, function() act("HatchAll") end)
	local capsules = Config.Capsules
	for i = 1, #capsules, 2 do
		local rr = row(30)
		for j = i, math.min(i + 1, #capsules) do
			local c = capsules[j]
			local b = button(rr, "+ " .. c.name, c.color or Color3.fromRGB(80, 80, 100), 1 / 2, function()
				act("GiveCapsule", c.id)
			end)
			b.TextColor3 = Color3.fromRGB(15, 15, 25)
		end
	end
end

-- Movement ----------------------------------------------------------------
header("Movement")
local flyBtn
do
	local r = row()
	flyBtn = button(r, "Fly: OFF", Color3.fromRGB(70, 110, 220), 1 / 2, function() end)
	button(r, "+7 Dragon Balls", Color3.fromRGB(255, 160, 40), 1 / 2, function() act("DragonBalls", 7) end)
	local r2 = row()
	local BLUE = Color3.fromRGB(60, 140, 200)
	button(r2, "Default", BLUE, 1 / 3, function() act("Speed", 1) end) -- admin sürət çarpanını təmizləyir (normal sürət)
	button(r2, "Speed x2", BLUE, 1 / 3, function() act("Speed", 2) end)
	button(r2, "Speed x4", BLUE, 1 / 3, function() act("Speed", 4) end)
	-- God Mode: heç nə vura bilməz (server GodMode atributu)
	local r3 = row()
	local godBtn
	local function paintGod()
		local on = player:GetAttribute("GodMode") == true
		godBtn.Text = on and "God Mode: ON" or "God Mode: OFF"
		godBtn.BackgroundColor3 = on and Color3.fromRGB(230, 180, 40) or Color3.fromRGB(110, 110, 120)
	end
	godBtn = button(r3, "God Mode: OFF", Color3.fromRGB(110, 110, 120), 1, function()
		act("GodMode", player:GetAttribute("GodMode") ~= true)
	end)
	player:GetAttributeChangedSignal("GodMode"):Connect(paintGod)
	paintGod()
	-- Scouter (T): növbəti ölçmə partlayır (Scouter.client.lua yerli atributu oxuyur)
	local r4 = row()
	button(r4, "🐢 Mentor tip now", Color3.fromRGB(200, 140, 50), 1 / 2, function()
		player:SetAttribute("MentorTipTest", true) -- MentorTips.client.lua
	end)
	button(r4, "📡 Scouter boom test (T)", Color3.fromRGB(60, 160, 90), 1 / 2, function()
		player:SetAttribute("ScouterTestBoom", true)
		status.TextColor3 = Color3.fromRGB(120, 255, 140)
		status.Text = "Next Scouter scan (T) will explode"
	end)
end

-- Infinity Tower ------------------------------------------------------------
header("Tower: set cleared floor")
do
	local r = row()
	local RED = Color3.fromRGB(200, 70, 90)
	for _, n in ipairs({ 0, 49, 99, 149, 199 }) do
		button(r, tostring(n), RED, 1 / 5, function() act("TowerFloor", n) end)
	end
end

-- Auras (ən yüksəkdən aşağıya) ---------------------------------------------
header("Give aura")
do
	local list = {}
	for _, a in ipairs(AuraConfig.List) do table.insert(list, a) end
	table.sort(list, function(x, y) return x.order > y.order end)
	for i = 1, #list, 2 do
		local r = row(30)
		for j = i, math.min(i + 1, #list) do
			local a = list[j]
			local b = button(r, a.name .. " (" .. a.rarity .. ")", AuraConfig.RarityColor(a.rarity), 1 / 2, function()
				act("GiveAura", a.id)
			end)
			b.TextColor3 = Color3.fromRGB(15, 15, 25)
		end
	end
end

-- Blessing (server boost) ----------------------------------------------------
header("Blessing (start now)")
do
	local BlessingConfig = require(Shared:WaitForChild("BlessingConfig"))
	local r
	for i, b in ipairs(BlessingConfig.List) do
		if (i - 1) % 3 == 0 then r = row(30) end
		local bt = button(r, b.name, b.color, 1 / 3, function() act("Blessing", b.id) end)
		bt.TextColor3 = Color3.fromRGB(15, 15, 25)
	end
	if #BlessingConfig.List % 3 == 0 then r = row(30) end
	button(r, "Stop", Color3.fromRGB(120, 120, 140), 1 / 3, function() act("Blessing", "none") end)
end

-- Opening cutscene (yalnız səndə, lokal) ------------------------------------------
header("Opening cutscene")
do
	local r = row(30)
	button(r, "▶ Play opening (only you)", Color3.fromRGB(255, 200, 70), 1, function()
		local cs = require(Shared:WaitForChild("Cutscene"):WaitForChild("OpeningCutscene"))
		task.spawn(cs.play, {})
	end).TextColor3 = Color3.fromRGB(40, 25, 5)
end

-- Legendary Super Saiyan boss -------------------------------------------------
header("Legendary Super Saiyan")
do
	local r = row(30)
	local b = button(r, "▶ Play intro cutscene", Color3.fromRGB(80, 255, 110), 2 / 3, function() act("LegendaryIntro") end)
	b.TextColor3 = Color3.fromRGB(10, 30, 15)
	button(r, "Despawn boss", Color3.fromRGB(120, 120, 140), 1 / 3, function() act("LegendaryDespawn") end)
	local rs = row(30)
	button(rs, "⚡ Spawn boss", Color3.fromRGB(80, 255, 110), 1, function() act("LegendarySpawn") end).TextColor3 = Color3.fromRGB(10, 30, 15)
	local RED = Color3.fromRGB(200, 60, 70)
	local r2 = row(30)
	button(r2, "HP 50%", RED, 1 / 4, function() act("LegendaryHP", 0.5) end)
	button(r2, "HP 5%", RED, 1 / 4, function() act("LegendaryHP", 0.05) end)
	button(r2, "Fill Rage", Color3.fromRGB(170, 70, 230), 1 / 4, function() act("LegendaryRage") end)
	button(r2, "Kill boss", Color3.fromRGB(60, 170, 90), 1 / 4, function() act("LegendaryKill") end)
	local rc = row(28)
	button(rc, "Drop test chests", Color3.fromRGB(200, 150, 40), 1 / 2, function() act("LegendaryChestTest") end)
	button(rc, "✈ Boss fly / land", Color3.fromRGB(90, 170, 230), 1 / 2, function() act("LegendaryAir") end)
	local rb = row(30)
	button(rb, "▶ Broly Rage cutscene", Color3.fromRGB(80, 255, 110), 2 / 3, function() act("BrolyRageStart") end).TextColor3 = Color3.fromRGB(10, 30, 15)
	button(rb, "Reset Broly", Color3.fromRGB(120, 120, 140), 1 / 3, function() act("BrolyRageReset") end)
	-- skill-ləri tək-tək sınamaq
	local skills = { "EraserCannon", "OmegaBlaster", "LariatRush", "GiganticMeteor", "PlanetCrusher", "BlasterBarrage", "EraserRain", "GiganticRoar", "BlinkAssault", "GreenNova", "OmegaSweep", "MeteorStorm" }
	local sr
	for i, name in ipairs(skills) do
		if (i - 1) % 4 == 0 then sr = row(28) end
		button(sr, name, Color3.fromRGB(70, 110, 80), 1 / 4, function() act("LegendaryCast", name) end)
	end
end

-- SOS from the future (Black Goku) ------------------------------------------------
header("SOS from the future")
do
	local PINK = Color3.fromRGB(255, 90, 215)
	local r = row(30)
	button(r, "⚡ Go to arena", PINK, 1 / 2, function() act("BlackGokuEnter") end).TextColor3 = Color3.fromRGB(30, 10, 30)
	button(r, "+7 Dragon Balls", Color3.fromRGB(255, 160, 40), 1 / 2, function() act("DragonBalls", 7) end)
	local r2 = row(30)
	button(r2, "Place balls (free)", Color3.fromRGB(170, 70, 230), 1 / 3, function() act("BlackGokuPlace") end)
	button(r2, "Fight crater", Color3.fromRGB(120, 60, 200), 1 / 3, function() act("BlackGokuFight") end)
	button(r2, "Reset altar", Color3.fromRGB(120, 120, 140), 1 / 3, function() act("BlackGokuReset") end)
	local r3 = row(30)
	button(r3, "▶ Zamasu's Wish cutscene (only you)", Color3.fromRGB(255, 200, 70), 2 / 3, function() act("BlackGokuCutscene") end).TextColor3 = Color3.fromRGB(40, 25, 5)
	button(r3, "Skip cooldown", Color3.fromRGB(80, 200, 140), 1 / 3, function() act("BlackGokuSkipCooldown") end)
	-- Goku Black boss testi (Broly bölməsi kimi)
	local VIOLET = Color3.fromRGB(150, 60, 220)
	local rs = row(30)
	button(rs, "⚡ Spawn boss", VIOLET, 2 / 3, function() act("BlackGokuBoss") end)
	button(rs, "Despawn boss", Color3.fromRGB(120, 120, 140), 1 / 3, function() act("BlackGokuDespawn") end)
	local r5 = row(30)
	local RED = Color3.fromRGB(200, 60, 90)
	button(r5, "HP 50%", RED, 1 / 4, function() act("BlackGokuHP", 0.5) end)
	button(r5, "HP 5%", RED, 1 / 4, function() act("BlackGokuHP", 0.05) end)
	button(r5, "Divine Wrath", Color3.fromRGB(255, 70, 190), 1 / 4, function() act("BlackGokuWrath") end)
	-- Phase 1-də: Rose cutscene -> Phase 2 (tam can); Phase 2-də: qələbə
	button(r5, "Kill boss", Color3.fromRGB(60, 170, 90), 1 / 4, function() act("BlackGokuKill") end)
	local r6 = row(30)
	button(r6, "🌸 Rose (HP < 250B)", Color3.fromRGB(255, 115, 190), 1 / 3, function() act("BlackGokuRose") end)
	button(r6, "Grab me (Clash)", Color3.fromRGB(70, 140, 255), 1 / 3, function() act("BlackGokuGrab") end)
	button(r6, "✈ Boss fly / land", Color3.fromRGB(90, 170, 230), 1 / 3, function() act("BlackGokuAir") end)
	-- Beerus (Plaza)
	local rbee = row(30)
	button(rbee, "😾 Beerus: arrive", Color3.fromRGB(140, 90, 170), 1 / 4, function() act("BeerusTest", "arrive") end)
	button(rbee, "😋 Feed", Color3.fromRGB(220, 170, 80), 1 / 4, function() act("BeerusTest", "feed") end)
	button(rbee, "💥 Hakai", Color3.fromRGB(150, 60, 200), 1 / 4, function() act("BeerusTest", "hakai") end)
	button(rbee, "Clear buff", Color3.fromRGB(110, 100, 120), 1 / 4, function() act("BeerusTest", "clear") end)
	-- Sky events (server-wide Ki boost)
	local rsky = row(30)
	button(rsky, "🌩 Ki Storm", Color3.fromRGB(130, 100, 240), 1 / 5, function() act("SkyTest", "KiStorm") end)
	button(rsky, "🌕 Full Moon", Color3.fromRGB(170, 170, 200), 1 / 5, function() act("SkyTest", "FullMoon") end)
	button(rsky, "☀ Namek Suns", Color3.fromRGB(80, 190, 110), 1 / 5, function() act("SkyTest", "NamekSun") end)
	button(rsky, "☄ Meteors", Color3.fromRGB(230, 120, 50), 1 / 5, function() act("SkyTest", "MeteorShower") end)
	button(rsky, "Sky: end", Color3.fromRGB(110, 100, 120), 1 / 5, function() act("SkyTest", "end") end)
	-- Frieza Force Invasion (Plaza)
	local rinv = row(30)
	button(rinv, "🛸 Invasion: start", Color3.fromRGB(170, 80, 220), 1 / 3, function() act("InvasionTest", "start") end)
	button(rinv, "👑 Golden Frieza", Color3.fromRGB(230, 180, 50), 1 / 3, function() act("InvasionTest", "frieza") end)
	button(rinv, "Invasion: end", Color3.fromRGB(110, 90, 130), 1 / 3, function() act("InvasionTest", "end") end)
	-- Tournament of Power (ring-out)
	local rtop = row(30)
	button(rtop, "⚔ ToP: start now (3s)", Color3.fromRGB(140, 90, 230), 1 / 2, function() act("ToPTest", "start") end)
	button(rtop, "⚔ ToP: end match", Color3.fromRGB(100, 80, 140), 1 / 2, function() act("ToPTest", "end") end)
	-- Spirit Bomb (hər iki boss üçün; boss döyüşündə ol)
	local rsb = row(30)
	button(rsb, "💫 Spirit Bomb: start", Color3.fromRGB(70, 150, 235), 1 / 2, function() act("SpiritBombTest", "start") end)
	button(rsb, "💫 Spirit Bomb: fill + launch", Color3.fromRGB(110, 190, 255), 1 / 2, function() act("SpiritBombTest", "fill") end)
	-- skill-ləri tək-tək sınamaq
	local skills = { "KiBladeSlash", "TransmissionBarrage", "KiBlastVolley", "BlackKamehameha", "BladeCrescent", "DivineBurst", "GodlyCleave",
		"MeteorVolley", "JudgmentPulse", "SorrowSweep", "DivineLattice", "HuntingKi", "InstantKamehameha", "ShadowDance", "FuryBurst" }
	local sr
	for i, name in ipairs(skills) do
		if (i - 1) % 4 == 0 then sr = row(28) end
		button(sr, name, Color3.fromRGB(100, 60, 130), 1 / 4, function() act("BlackGokuCast", name) end)
	end
end

-- Meteor Golem (raid) skill-ləri --------------------------------------------------
header("Meteor Golem")
do
	local r = row(30)
	button(r, "⚡ Spawn test golem (RaidCrater)", Color3.fromRGB(255, 120, 40), 1, function() act("GolemTest") end)
	local sr = row(28)
	for _, name in ipairs({ "GroundSlam", "FistSmash", "MeteorThrow", "MeteorRain" }) do
		button(sr, name, Color3.fromRGB(140, 80, 50), 1 / 4, function() act("GolemCast", name) end)
	end
end

-- Weapons (ən yüksək tierdən aşağıya) ---------------------------------------
header("Give weapon")
do
	local WeaponConfig = require(Shared:WaitForChild("WeaponConfig"))
	local list = {}
	for _, w in ipairs(WeaponConfig.List) do table.insert(list, w) end
	table.sort(list, function(x, y) return x.order > y.order end)
	for i = 1, #list, 2 do
		local r = row(30)
		for j = i, math.min(i + 1, #list) do
			local w = list[j]
			local b = button(r, w.name .. " (" .. w.tier .. ")", WeaponConfig.TierColor(w.id), 1 / 2, function()
				act("GiveWeapon", w.id)
			end)
			b.TextColor3 = Color3.fromRGB(15, 15, 25)
		end
	end
end

-- Base --------------------------------------------------------------------
header("Base")
do
	local r = row(30)
	button(r, "Unlock 2nd Floor", Color3.fromRGB(80, 230, 255), 1, function() act("UnlockFloor2") end).TextColor3 = Color3.fromRGB(15, 15, 25)
end

-- Training Yard -----------------------------------------------------------
header("Training Yard (skip time)")
do
	local r = row(30)
	local TRAIN = Color3.fromRGB(255, 170, 50)
	button(r, "+1 min", TRAIN, 1 / 3, function() act("TrainingTick", 1) end).TextColor3 = Color3.fromRGB(15, 15, 25)
	button(r, "+1 hour", TRAIN, 1 / 3, function() act("TrainingTick", 60) end).TextColor3 = Color3.fromRGB(15, 15, 25)
	button(r, "+10 hours", TRAIN, 1 / 3, function() act("TrainingTick", 600) end).TextColor3 = Color3.fromRGB(15, 15, 25)
end

-- Offline earnings (pəncərəni test et) --------------------------------------
do
	local r = row(30)
	local OFF = Color3.fromRGB(120, 200, 255)
	button(r, "Offline 1h", OFF, 1 / 3, function() act("Offline", 1) end).TextColor3 = Color3.fromRGB(15, 15, 25)
	button(r, "Offline 3h", OFF, 1 / 3, function() act("Offline", 3) end).TextColor3 = Color3.fromRGB(15, 15, 25)
	button(r, "Offline 6h", OFF, 1 / 3, function() act("Offline", 6) end).TextColor3 = Color3.fromRGB(15, 15, 25)
end

-- Index rewards -----------------------------------------------------------
header("Index rewards")
do
	local r = row(30)
	button(r, "📖 Discover all", Color3.fromRGB(70, 200, 170), 1 / 2, function() act("IndexTest", "all") end)
	button(r, "Reset claims", Color3.fromRGB(110, 100, 120), 1 / 2, function() act("IndexTest", "reset") end)
end

-- Traits ------------------------------------------------------------------
header("Traits (Set = strongest fighter)")
do
	local TraitConfig = require(Shared:WaitForChild("TraitConfig"))
	local r = row(30)
	local SHARD = Color3.fromRGB(120, 200, 255)
	button(r, "+10 Shards", SHARD, 1 / 3, function() act("TraitShards", 10) end).TextColor3 = Color3.fromRGB(15, 15, 25)
	button(r, "+100 Shards", SHARD, 1 / 3, function() act("TraitShards", 100) end).TextColor3 = Color3.fromRGB(15, 15, 25)
	button(r, "Max Pity", Color3.fromRGB(255, 190, 40), 1 / 3, function() act("TraitPity") end).TextColor3 = Color3.fromRGB(15, 15, 25)
	local list = {}
	for _, tr in ipairs(TraitConfig.List) do table.insert(list, tr) end
	table.sort(list, function(x, y) return x.order > y.order end)
	for i = 1, #list, 2 do
		local rr = row(30)
		for j = i, math.min(i + 1, #list) do
			local tr = list[j]
			local b = button(rr, tr.name .. " (" .. tr.tier .. ")", TraitConfig.TierColor(tr.id), 1 / 2, function()
				act("SetTrait", tr.id)
			end)
			b.TextColor3 = Color3.fromRGB(15, 15, 25)
		end
	end
end

-- Fight styles and signature moves (Shared/Combat): local preview in front of the admin ------
header("Fight moves (only you see)")
do
	local Shared = ReplicatedStorage:WaitForChild("Shared")
	local Lab = require(Shared:WaitForChild("Combat"):WaitForChild("MoveLab"))
	local Styles = require(Shared.Combat:WaitForChild("Styles"))
	local Moves = require(Shared.Combat:WaitForChild("Moves"))
	local Cfg = require(Shared:WaitForChild("GameConfig"))
	local ids, names = {}, {}
	for id in pairs(Styles.ByFighter) do table.insert(ids, id) end
	table.sort(ids, function(a, b) return Cfg.FighterById[a].power > Cfg.FighterById[b].power end)
	for name in pairs(Moves.List) do table.insert(names, name) end
	table.sort(names)
	local fi, mi = 1, 1
	local NAV, GO = Color3.fromRGB(80, 90, 130), Color3.fromRGB(230, 110, 60)
	local pick, sig, one
	local function paint()
		local f = Cfg.FighterById[ids[fi]]
		pick.Text = f.name .. " (" .. Styles.Of(ids[fi]).id .. ")"
		local n = Lab.HasSignature(ids[fi])
		sig.Text = n and ("★ " .. n) or "No signature (below Legendary)"
		one.Text = "Play Move: " .. names[mi]
	end
	local function shift(list, i, d) return (i - 1 + d) % #list + 1 end
	local r = row(30)
	button(r, "<", NAV, 1 / 6, function() fi = shift(ids, fi, -1) paint() end)
	pick = button(r, "", Color3.fromRGB(60, 60, 90), 4 / 6, function() Lab.Play(ids[fi], "combo") end)
	button(r, ">", NAV, 1 / 6, function() fi = shift(ids, fi, 1) paint() end)
	local r2 = row(30)
	button(r2, "▶ Play Combo", GO, 1 / 2, function() Lab.Play(ids[fi], "combo") end)
	sig = button(r2, "", Color3.fromRGB(190, 70, 200), 1 / 2, function()
		if Lab.HasSignature(ids[fi]) then Lab.Play(ids[fi], "signature") end
	end)
	local r3 = row(30)
	button(r3, "<", NAV, 1 / 6, function() mi = shift(names, mi, -1) paint() end)
	one = button(r3, "", GO, 4 / 6, function() Lab.Play(ids[fi], names[mi]) end)
	button(r3, ">", NAV, 1 / 6, function() mi = shift(names, mi, 1) paint() end)
	local r4 = row(30)
	button(r4, "All 8 styles side by side", Color3.fromRGB(70, 150, 200), 2 / 3, function() Lab.Lineup() end)
	button(r4, "Clear", Color3.fromRGB(110, 100, 120), 1 / 3, function() Lab.Clear() end)
	-- farm battles (FarmDuel.client.lua)
	local Hooks = require(Shared.Combat:WaitForChild("DuelPlan")).Hooks
	local VS = require(Shared:WaitForChild("VisualSettings"))
	local r5 = row(30)
	button(r5, "Farm: signatures now", Color3.fromRGB(190, 70, 200), 1 / 2, function() if Hooks.Signature then Hooks.Signature() end end)
	button(r5, "Farm: big foes next", GO, 1 / 2, function() if Hooks.Big then Hooks.Big() end end)
	local r6 = row(30)
	button(r6, "Slot effects test", Color3.fromRGB(70, 150, 200), 1 / 2, function() if Hooks.SlotFx then Hooks.SlotFx() end end)
	button(r6, "Farm battles on/off", NAV, 1 / 2, function() VS.Set("FarmBattles", not VS.Get("FarmBattles")) end)
	-- capsule reveal preview (RevealPresenter.client.lua): fake results, nothing is given
	local Reveal = require(Shared:WaitForChild("RevealPlan")).Hooks
	local r7, r8 = row(30), row(30)
	for i, n in ipairs({ "Rare", "Epic", "Legendary", "Mythic", "Divine", "Secret" }) do
		button(i <= 3 and r7 or r8, "Reveal: " .. n, Cfg.RarityById[n].color:Lerp(Color3.new(0, 0, 0), 0.3), 1 / 3, function()
			panel.Visible = false -- an open window turns shows into cards
			if Reveal.Test then Reveal.Test(n) end
		end)
	end
	local r9 = row(30)
	button(r9, "Reveal: 5 at once", NAV, 1 / 2, function() if Reveal.Test then panel.Visible = false Reveal.Test("Legendary", 5) end end)
	button(r9, "Short reveals on/off", NAV, 1 / 2, function() VS.Set("ShortReveals", not VS.Get("ShortReveals")) end)
	paint()
end

-- Sound (only you hear it): songs from their key part, every effect, spectate and the opening song
;(function()
	header("🎵 Sound (only you hear it)")
	local Audio = require(Shared:WaitForChild("GameAudio"))
	local function sorted(t)
		local out = {}
		for k in pairs(t) do table.insert(out, k) end
		table.sort(out)
		return out
	end
	local NAV, GO = Color3.fromRGB(60, 60, 90), Color3.fromRGB(70, 160, 90)
	local function picker(list, play)
		local i, r, mid = 1, row(30), nil
		local function paint() mid.Text = "▶ " .. list[i] end
		button(r, "<", NAV, 1 / 6, function() i = (i - 2) % #list + 1 paint() end)
		mid = button(r, "", GO, 4 / 6, function() play(list[i]) end)
		button(r, ">", NAV, 1 / 6, function() i = i % #list + 1 paint() end)
		paint()
	end
	picker(sorted(Audio.Lib.Music), function(k) Audio.music("test", k, { fade = 0.3 }) end)
	picker(sorted(Audio.Lib.Sfx), function(k) Audio.sfx(k) end)
	local r = row(30)
	button(r, "■ Stop test song", Color3.fromRGB(150, 60, 60), 1 / 2, function() Audio.music("test", nil) end)
	button(r, "Opening song", Color3.fromRGB(70, 150, 200), 1 / 2, function() Audio.menuSong(true) end)
	local r2 = row(30)
	button(r2, "Ultra Instinct scene", Color3.fromRGB(120, 130, 190), 1 / 2, function()
		panel.Visible = false
		if _G.KFF_EvoCutscene then _G.KFF_EvoCutscene("DyzSwift", "OzarPrime") end
	end)
	button(r2, "Spectate Ultra Instinct", Color3.fromRGB(190, 70, 200), 1 / 2, function()
		panel.Visible = false
		require(Shared:WaitForChild("Spectate")).open({
			{ uid = "test1", item = { id = "OzarPrime", level = 50, rank = "S" } },
			{ uid = "test2", item = { id = "SuperVegito", level = 50, rank = "S" } },
			{ uid = "test3", item = { id = "LordBast", level = 50, rank = "S" } },
		}, "test1")
	end)
end)()

-- King Kai Evolution ------------------------------------------------------
header("Evolution (King Kai)")
do
	local EVO = Color3.fromRGB(255, 200, 70)
	local r = row(30)
	button(r, "+5 Evo Items", EVO, 1 / 3, function() act("EvoItems", 5) end).TextColor3 = Color3.fromRGB(15, 15, 25)
	button(r, "+50 Evo Items", EVO, 1 / 3, function() act("EvoItems", 50) end).TextColor3 = Color3.fromRGB(15, 15, 25)
	button(r, "Evo Ready", Color3.fromRGB(120, 200, 255), 1 / 3, function() act("EvoReady") end).TextColor3 = Color3.fromRGB(15, 15, 25)
	local r2 = row(30)
	local GIVE = Color3.fromRGB(150, 230, 150)
	button(r2, "Goku Base", GIVE, 1 / 4, function() act("GiveFighter", "UnitSeventeen") end).TextColor3 = Color3.fromRGB(15, 15, 25)
	button(r2, "Vegeta", GIVE, 1 / 4, function() act("GiveFighter", "UnitEighteen") end).TextColor3 = Color3.fromRGB(15, 15, 25)
	button(r2, "SSG Goku", GIVE, 1 / 4, function() act("GiveFighter", "DyzSwift") end).TextColor3 = Color3.fromRGB(15, 15, 25)
	button(r2, "Super Vegeta", GIVE, 1 / 4, function() act("GiveFighter", "SuperBubbo") end).TextColor3 = Color3.fromRGB(15, 15, 25)
	local r3 = row(30)
	local HTC = Color3.fromRGB(240, 225, 170)
	button(r3, "Open Chamber", HTC, 1 / 3, function() act("ChamberOpen") end).TextColor3 = Color3.fromRGB(15, 15, 25)
	button(r3, "+1 Year", HTC, 1 / 3, function() act("ChamberYears", 1) end).TextColor3 = Color3.fromRGB(15, 15, 25)
	button(r3, "+5 Years", HTC, 1 / 3, function() act("ChamberYears", 5) end).TextColor3 = Color3.fromRGB(15, 15, 25)
	-- hər evolution səhnəsinə pulsuz baxış (yalnız bu client; heç nə xərclənmir)
	local rs
	for i, e in ipairs(require(Shared:WaitForChild("EvolutionConfig")).List) do
		if i % 3 == 1 then rs = row(30) end
		button(rs, "▶ " .. e.id, e.color:Lerp(Color3.new(1, 1, 1), 0.25), 1 / 3, function()
			panel.Visible = false
			if _G.KFF_EvoCutscene then _G.KFF_EvoCutscene(e.from, e.to, { evo = e.id }) end
		end).TextColor3 = Color3.fromRGB(15, 15, 25)
	end
end

-- Lore extras: Dragon Radar / Kaioken / Nimbus / Gravity Room -------------
header("Radar / Kaioken / Nimbus / Gravity")
do
	local XC = Color3.fromRGB(255, 150, 90)
	local r = row(30)
	button(r, "Unlock All", XC, 1 / 3, function() act("Extras", "unlock") end).TextColor3 = Color3.fromRGB(15, 15, 25)
	button(r, "Gravity +1", Color3.fromRGB(120, 190, 255), 1 / 3, function() act("Extras", "gravity") end).TextColor3 = Color3.fromRGB(15, 15, 25)
	button(r, "Reset Cooldowns", XC, 1 / 3, function() act("Extras", "kaiokenReset") end).TextColor3 = Color3.fromRGB(15, 15, 25)
	-- Budokai saga (hekayə + titul + Ki bonusu)
	local rs2 = row(30)
	button(rs2, "📜 Complete next saga", Color3.fromRGB(200, 150, 60), 1 / 2, function() act("Extras", "sagaNext") end)
	button(rs2, "📜 Reset sagas", Color3.fromRGB(120, 110, 90), 1 / 2, function() act("Extras", "sagaReset") end)
end

-- Fusion (Piccolo): hər düymə o fusion-un fighterlərini + xərcini verir, sonra Piccolo-da birləşdir
header("Fusion (gives both fighters + cost)")
do
	local FusionConfig = require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("FusionConfig"))
	local r
	for i, f in ipairs(FusionConfig.List) do
		if i % 2 == 1 then r = row(30) end
		button(r, FusionConfig.Kinds[f.kind].icon .. " " .. FusionConfig.NameOf(f.to), Color3.fromRGB(60, 160, 200), 1 / 2, function() act("Extras", "fusion:" .. f.id) end)
	end
	button(row(30), "Forget the Fusion Dance", Color3.fromRGB(80, 120, 130), 1, function() act("Extras", "fusionForget") end)
end

-- Farm life: iksir / Namek top / hədiyyə / mutasiya / missiya (FarmLife) -----
header("New-player guide")
do
	local r = row(30)
	button(r, "▶ Replay guide (+1 capsule)", Color3.fromRGB(255, 215, 70), 1, function()
		panel.Visible = false
		remotes.Request:InvokeServer("GuideReset")
		act("GiveCapsule", Config.Capsules[1].id, 1)
	end).TextColor3 = Color3.fromRGB(15, 15, 25)
	-- milestone cards (GuideConfig.Milestones): shows one now, without its condition
	local list = require(Shared:WaitForChild("GuideConfig")).Milestones
	local line
	for i, m in ipairs(list) do
		if i % 3 == 1 then line = row(30) end
		button(line, "▶ " .. m.id:sub(3), Color3.fromRGB(255, 235, 150), 1 / 3, function()
			panel.Visible = false
			player:SetAttribute("GuideTest", m.id) -- GuideCoach.client.lua
		end).TextColor3 = Color3.fromRGB(15, 15, 25)
	end
end

header("Farm Life (potions, Porunga, missions)")
do
	local LC = Color3.fromRGB(120, 230, 160)
	local DK = Color3.fromRGB(15, 15, 25)
	local r1 = row(30)
	button(r1, "🧪 +3 potions", LC, 1 / 3, function() act("Life", "potions") end).TextColor3 = DK
	button(r1, "🟢 +7 Namek", LC, 1 / 3, function() act("Life", "namek") end).TextColor3 = DK
	button(r1, "🎁 All gifts ready", LC, 1 / 3, function() act("Life", "playtime") end).TextColor3 = DK
	local r2 = row(30)
	button(r2, "🧬 Mutate farm", Color3.fromRGB(255, 170, 90), 1 / 3, function() act("Life", "mutate") end).TextColor3 = DK
	button(r2, "Clear mutations", Color3.fromRGB(120, 110, 120), 1 / 3, function() act("Life", "clearMut") end)
	button(r2, "🐢 Finish missions", LC, 1 / 3, function() act("Life", "missions") end).TextColor3 = DK
	local r3 = row(30)
	button(r3, "New missions", Color3.fromRGB(90, 140, 120), 1 / 2, function() act("Life", "missionsReset") end)
	button(r3, "Reset Farm Life data", Color3.fromRGB(170, 70, 70), 1 / 2, function() act("Life", "reset") end)
end

-- Fighters ----------------------------------------------------------------
-- Teleport to player: serverdəki oyunçunun yanına (arxasına 4 stud) client-də keçir
header("Teleport to player")
local tpHolder = Instance.new("Frame")
tpHolder.LayoutOrder = nextOrder()
tpHolder.BackgroundTransparency = 1
tpHolder.AutomaticSize = Enum.AutomaticSize.Y
tpHolder.Size = UDim2.new(1, -8, 0, 0)
tpHolder.Parent = scroll
local tpLayout = Instance.new("UIListLayout")
tpLayout.Padding = UDim.new(0, 4)
tpLayout.SortOrder = Enum.SortOrder.LayoutOrder
tpLayout.Parent = tpHolder

local function tpTo(target: Player)
	local my = player.Character and player.Character:FindFirstChild("HumanoidRootPart") :: BasePart?
	local their = target.Character and target.Character:FindFirstChild("HumanoidRootPart") :: BasePart?
	if not (my and their) then
		status.TextColor3 = Color3.fromRGB(255, 110, 110)
		status.Text = "Target character not ready"
		return
	end
	local behind = (their.CFrame * CFrame.new(0, 0, 4)).Position
	my.AssemblyLinearVelocity = Vector3.zero
	my.CFrame = CFrame.lookAt(behind, their.Position)
	status.TextColor3 = Color3.fromRGB(120, 255, 140)
	status.Text = "Teleported to " .. target.DisplayName
end

local function refreshTp()
	for _, c in ipairs(tpHolder:GetChildren()) do
		if c:IsA("GuiObject") then c:Destroy() end
	end
	local n = 0
	for _, p in ipairs(Players:GetPlayers()) do
		if p ~= player then
			n += 1
			local r = Instance.new("Frame")
			r.LayoutOrder = n
			r.BackgroundTransparency = 1
			r.Size = UDim2.new(1, 0, 0, 30)
			r.Parent = tpHolder
			local tpBtn = button(r, "TP → " .. p.DisplayName, Color3.fromRGB(60, 120, 230), 1 / 2, function() tpTo(p) end)
			tpBtn.Size = UDim2.new(0.5, -6, 1, 0)
			local bringBtn = button(r, "← Bring", Color3.fromRGB(230, 120, 60), 1 / 2, function() act("BringPlayer", p.UserId) end)
			bringBtn.Size = UDim2.new(0.5, -6, 1, 0)
			bringBtn.Position = UDim2.new(0.5, 6, 0, 0)
		end
	end
	if n == 0 then
		local l = Instance.new("TextLabel")
		l.LayoutOrder = 1
		l.BackgroundTransparency = 1
		l.Size = UDim2.new(1, 0, 0, 24)
		l.Font = FONT
		l.TextScaled = true
		l.TextColor3 = Color3.fromRGB(180, 180, 195)
		l.Text = "No other players online"
		l.Parent = tpHolder
	end
end
Players.PlayerAdded:Connect(function() task.defer(refreshTp) end)
Players.PlayerRemoving:Connect(function() task.defer(refreshTp) end)
panel:GetPropertyChangedSignal("Visible"):Connect(function()
	if panel.Visible then refreshTp() end
end)
refreshTp()

header("Give fighter")
local variantIdx, rankIdx = 1, 1
local search
do
	local r = row()
	local variantBtn, rankBtn
	variantBtn = button(r, "Variant: Normal", Color3.fromRGB(120, 90, 200), 1 / 2, function()
		variantIdx = variantIdx % #Config.Variants + 1
		variantBtn.Text = "Variant: " .. Config.Variants[variantIdx].id
	end)
	rankBtn = button(r, "Rank: E", Color3.fromRGB(200, 90, 140), 1 / 2, function()
		rankIdx = rankIdx % #RankConfig.Ranks + 1
		rankBtn.Text = "Rank: " .. RankConfig.Ranks[rankIdx].id
	end)

	local sr = row()
	search = Instance.new("TextBox")
	search.Size = UDim2.new(1, -6, 1, 0)
	search.BackgroundColor3 = Color3.fromRGB(40, 44, 64)
	search.Font = FONT
	search.TextScaled = true
	search.TextColor3 = Color3.new(1, 1, 1)
	search.PlaceholderText = "Search fighter..."
	search.PlaceholderColor3 = Color3.fromRGB(150, 150, 170)
	search.Text = ""
	search.ClearTextOnFocus = false
	search.Parent = sr
	round(search, 8)
end

local fighterButtons = {}
for _, f in ipairs(Config.Fighters) do
	local r = row(28)
	local rarity = Config.RarityById[f.rarity]
	local b = button(r, f.name .. "  (" .. f.rarity .. ")", Color3.fromRGB(40, 44, 64), 1, function()
		act("GiveFighter", f.id, Config.Variants[variantIdx].id, RankConfig.Ranks[rankIdx].id)
	end)
	b.TextXAlignment = Enum.TextXAlignment.Left
	b.TextColor3 = rarity and rarity.color or Color3.new(1, 1, 1)
	table.insert(fighterButtons, { row = r, text = string.lower(f.name .. " " .. f.rarity .. " " .. f.id) })
end

search:GetPropertyChangedSignal("Text"):Connect(function()
	local q = string.lower(search.Text)
	for _, e in ipairs(fighterButtons) do
		e.row.Visible = q == "" or string.find(e.text, q, 1, true) ~= nil
	end
end)

-- Fly (client-side: personaj fizikası onsuz da client-ə məxsusdur) ---------
local FLY_SPEED = 80
local flying = false
local flyConn: RBXScriptConnection?
local flyParts: { Instance } = {}

local function stopFly()
	flying = false
	if flyConn then flyConn:Disconnect() flyConn = nil end
	for _, p in ipairs(flyParts) do p:Destroy() end
	table.clear(flyParts)
	local hum = player.Character and player.Character:FindFirstChildOfClass("Humanoid")
	if hum then
		hum.PlatformStand = false
		hum:ChangeState(Enum.HumanoidStateType.Freefall)
	end
	flyBtn.Text = "Fly: OFF"
	flyBtn.BackgroundColor3 = Color3.fromRGB(70, 110, 220)
end

local function startFly()
	local char = player.Character
	local hrp = char and char:FindFirstChild("HumanoidRootPart")
	local hum = char and char:FindFirstChildOfClass("Humanoid")
	if not hrp or not hum or hum.Health <= 0 then return end
	flying = true
	local att = Instance.new("Attachment")
	att.Name = "AdminFlyAtt"
	att.Parent = hrp
	local lv = Instance.new("LinearVelocity")
	lv.Attachment0 = att
	lv.RelativeTo = Enum.ActuatorRelativeTo.World
	lv.MaxForce = math.huge
	lv.VectorVelocity = Vector3.zero
	lv.Parent = hrp
	local ao = Instance.new("AlignOrientation")
	ao.Mode = Enum.OrientationAlignmentMode.OneAttachment
	ao.Attachment0 = att
	ao.MaxTorque = math.huge
	ao.Responsiveness = 50
	ao.Parent = hrp
	flyParts = { att, lv, ao }
	hum.PlatformStand = true

	flyConn = RunService.RenderStepped:Connect(function()
		if not hrp.Parent or hum.Health <= 0 then stopFly() return end
		local cam = workspace.CurrentCamera
		local look = cam.CFrame.LookVector
		local move = hum.MoveDirection
		local dir = Vector3.zero
		local flatLook = Vector3.new(look.X, 0, look.Z)
		if move.Magnitude > 0 and flatLook.Magnitude > 1e-3 then
			-- irəli/geri kameranın baxdığı bucaqla (yuxarı/aşağı da)
			local forward = move:Dot(flatLook.Unit)
			local side = move - flatLook.Unit * forward
			dir = look * forward + side
		elseif move.Magnitude > 0 then
			dir = move
		end
		if not UserInputService:GetFocusedTextBox() then
			if UserInputService:IsKeyDown(Enum.KeyCode.Space) then dir += Vector3.yAxis end
			if UserInputService:IsKeyDown(Enum.KeyCode.LeftControl) then dir -= Vector3.yAxis end
		end
		lv.VectorVelocity = dir.Magnitude > 0 and dir.Unit * FLY_SPEED or Vector3.zero
		ao.CFrame = CFrame.lookAt(Vector3.zero, Vector3.new(look.X, 0, look.Z).Magnitude > 0 and Vector3.new(look.X, 0, look.Z) or Vector3.zAxis)
	end)
	flyBtn.Text = "Fly: ON"
	flyBtn.BackgroundColor3 = Color3.fromRGB(60, 190, 110)
end

flyBtn.Activated:Connect(function()
	if flying then stopFly() else startFly() end
end)
player.CharacterAdded:Connect(function()
	if flying then stopFly() end
end)

openBtn.Activated:Connect(function()
	panel.Visible = not panel.Visible
end)
closeBtn.Activated:Connect(function()
	panel.Visible = false
end)
