-- LocalScript: StarterPlayerScripts/ExtrasUI
-- Lore əlavələri (ExtrasConfig, server: GameServer Actions RadarBuy / KaiokenLearn / KaiokenUse / NimbusToggle / GravityUpgrade):
--   Sol-aşağı düymələr: 📡 Dragon Radar (ox + məsafə ən yaxın Dragon Ball-a), 🔥 Kaioken paneli (K), ☁️ Flying Nimbus (N).
--   Gravity Dome-da lokal prompt "Gravity Room" -> Capsule Corp səviyyə paneli.
--   Nimbus uçuşu: personajda "Nimbus" modeli olanda LinearVelocity + AlignOrientation (WASD/stik, Space = yuxarı, Ctrl/Q = aşağı).
--   Kaioken aktiv olan hər oyunçunun ətrafında qırmızı aura (KaiokenUntil atributu).
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local UserInputService = game:GetService("UserInputService")
local TweenService = game:GetService("TweenService")

local player = Players.LocalPlayer
local Shared = ReplicatedStorage:WaitForChild("Shared")
local Config = require(Shared:WaitForChild("GameConfig"))
local X = require(Shared:WaitForChild("ExtrasConfig"))
local FC = require(Shared:WaitForChild("FlightConfig")) -- əsas xəritənin sərhədləri (Nimbus yalnız burada uçur)
local ConfirmDialog = require(Shared:WaitForChild("ConfirmDialog"))
local Remotes = ReplicatedStorage:WaitForChild("Remotes")
local RequestFn = Remotes:WaitForChild("Request")
local DataEvent = Remotes:WaitForChild("DataUpdate")

local fmt = Config.FormatKi or Config.FormatNumber -- bu skriptdə yalnız Ki göstərilir
local CUR = Config.CurrencyName
local FONT = Enum.Font.FredokaOne
local DARK = Color3.fromRGB(28, 26, 40)
local PANEL = Color3.fromRGB(40, 37, 58)
local GOLD = Color3.fromRGB(255, 210, 80)
local RED = Color3.fromRGB(230, 60, 50)
local GREY = Color3.fromRGB(90, 90, 105)

local state = { coins = 0, radar = false, kaioken = 0, gravity = 1, nimbus = false }

-- UI helpers ----------------------------------------------------------------
local function corner(p, r) local c = Instance.new("UICorner"); c.CornerRadius = UDim.new(0, r or 10); c.Parent = p end
local function stroke(p, color, t) local s = Instance.new("UIStroke"); s.Color = color; s.Thickness = t or 2; s.ApplyStrokeMode = Enum.ApplyStrokeMode.Border; s.Parent = p; return s end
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
	b.AutoButtonColor = true; b.Font = FONT; b.TextScaled = true
	b.Text = text; b.Size = size; b.Position = pos or UDim2.new()
	b.BackgroundColor3 = color; b.TextColor3 = Color3.new(1, 1, 1)
	b.Parent = parent
	corner(b, 8)
	local s = Instance.new("UIStroke"); s.Thickness = 1.5; s.ApplyStrokeMode = Enum.ApplyStrokeMode.Contextual; s.Parent = b
	local p = Instance.new("UIPadding"); p.PaddingLeft = UDim.new(0, 4); p.PaddingRight = UDim.new(0, 4); p.PaddingTop = UDim.new(0, 3); p.PaddingBottom = UDim.new(0, 3); p.Parent = b
	return b
end

local gui = Instance.new("ScreenGui")
gui.Name = "ExtrasUI"
gui.ResetOnSpawn = false
gui.DisplayOrder = 4
gui.Parent = player:WaitForChild("PlayerGui")
-- Kaioken / Gravity pəncərələri ayrı ScreenGui-də: Inventory düyməsinin (InventoryUI btnGui, DisplayOrder 6) üstündə qalsın
local panelGui = Instance.new("ScreenGui")
panelGui.Name = "ExtrasPanels"
panelGui.ResetOnSpawn = false
panelGui.DisplayOrder = 7
panelGui.IgnoreGuiInset = gui.IgnoreGuiInset
panelGui.Parent = gui.Parent
gui:GetPropertyChangedSignal("IgnoreGuiInset"):Connect(function() panelGui.IgnoreGuiInset = gui.IgnoreGuiInset end)
gui:GetPropertyChangedSignal("Enabled"):Connect(function() panelGui.Enabled = gui.Enabled end)

-- toast (düymələrin üstündə qısa mesaj)
local toast = label(gui, "", UDim2.fromOffset(420, 26), UDim2.fromScale(0.5, 0.7), Color3.fromRGB(255, 130, 120))
toast.AnchorPoint = Vector2.new(0.5, 0.5) -- ekranın ortasında (sol sütunla toqquşmasın)
toast.Visible = false
local function say(text, good)
	toast.Text = text or ""
	toast.TextColor3 = good and Color3.fromRGB(120, 255, 140) or Color3.fromRGB(255, 130, 120)
	toast.Visible = true
	task.delay(3.5, function() if toast.Text == text then toast.Visible = false end end)
end
local function request(action, ...)
	local ok, res = pcall(RequestFn.InvokeServer, RequestFn, action, ...)
	if not ok or type(res) ~= "table" then say("Request failed") return nil end
	if not res.ok and res.msg then say(res.msg) end
	return res
end

-- ✨ Extras düyməsi (sol HUD sütunu, slot 3) + yanında açılan sıra "ExtrasTray":
-- Radar / Kaioken / Nimbus burada; Scouter.client.lua və SettingsUI.client.lua öz düymələrini bu sıraya qoyur.
local HudColumn = require(Shared:WaitForChild("HudColumn"))
local extrasBtn = Instance.new("TextButton")
extrasBtn.Name = "ExtrasButton"
extrasBtn.Size = UDim2.fromOffset(84, 84)
extrasBtn.BackgroundColor3 = Color3.fromRGB(120, 80, 210)
extrasBtn.Text = ""
extrasBtn.Parent = gui
corner(extrasBtn, 14)
stroke(extrasBtn, Color3.fromRGB(20, 18, 30), 2.5)
label(extrasBtn, "✨", UDim2.new(1, -8, 0, 32), UDim2.fromOffset(4, 4))
label(extrasBtn, "Extras", UDim2.new(1, -8, 0, 20), UDim2.new(0, 4, 1, -23), Color3.fromRGB(255, 250, 230))
HudColumn.Bind(extrasBtn, 3)

local row = Instance.new("Frame")
row.Name = "ExtrasTray"
row.BackgroundTransparency = 1
row.AutomaticSize = Enum.AutomaticSize.X
row.Size = UDim2.fromOffset(0, 60)
row.Visible = false
row.Parent = gui
do local l = Instance.new("UIListLayout"); l.FillDirection = Enum.FillDirection.Horizontal; l.SortOrder = Enum.SortOrder.LayoutOrder; l.Padding = UDim.new(0, 8); l.Parent = row end
local rowScale = Instance.new("UIScale")
rowScale.Parent = row
HudColumn.OnChange(gui, function(scale, ys)
	rowScale.Scale = scale
	row.Position = UDim2.fromOffset(HudColumn.Right(scale), ys[3] + 2 * scale)
end)
-- ☰ Menu paneli ilə eyni yerdədir: biri açılanda o biri bağlanır
local sideRef = nil
task.spawn(function()
	local ui = player.PlayerGui:WaitForChild("KiFighterFarmUI", 30)
	sideRef = ui and ui:WaitForChild("SideButtons", 10)
	if sideRef then
		sideRef:GetPropertyChangedSignal("Visible"):Connect(function()
			if sideRef.Visible then row.Visible = false end
		end)
	end
end)
local function setTray(open: boolean)
	row.Visible = open
	extrasBtn.BackgroundColor3 = open and Color3.fromRGB(160, 110, 255) or Color3.fromRGB(120, 80, 210)
	if open and sideRef and sideRef.Visible then sideRef.Visible = false end
end
row:GetPropertyChangedSignal("Visible"):Connect(function()
	extrasBtn.BackgroundColor3 = row.Visible and Color3.fromRGB(160, 110, 255) or Color3.fromRGB(120, 80, 210)
end)
extrasBtn.MouseButton1Click:Connect(function() setTray(not row.Visible) end)

local function iconButton(icon, key, color)
	local b = Instance.new("TextButton")
	b.Size = UDim2.fromOffset(60, 60)
	b.BackgroundColor3 = color
	b.Text = ""
	b.AutoButtonColor = true
	b.Parent = row
	corner(b, 14)
	stroke(b, Color3.fromRGB(20, 18, 30), 2.5)
	local ic = label(b, icon, UDim2.new(1, -8, 0, 34), UDim2.fromOffset(4, 4))
	local sub = label(b, key, UDim2.new(1, -6, 0, 16), UDim2.new(0, 3, 1, -19), Color3.fromRGB(255, 250, 230))
	return b, ic, sub
end
local radarBtn, radarIcon, radarSub = iconButton("📡", "Radar", Color3.fromRGB(70, 140, 220))
local kaiokenBtn, kaiokenIcon, kaiokenSub = iconButton("🔥", "Kaioken", Color3.fromRGB(200, 50, 45))
local nimbusBtn, nimbusIcon, nimbusSub = iconButton("☁️", "Nimbus [N]", Color3.fromRGB(235, 185, 50))
radarBtn.LayoutOrder, kaiokenBtn.LayoutOrder, nimbusBtn.LayoutOrder = 1, 2, 3 -- Scouter 4, Settings 10

-- Dragon Radar -----------------------------------------------------------------
local arrow = label(radarBtn, "▲", UDim2.fromOffset(30, 30), UDim2.fromOffset(15, 6), Color3.fromRGB(255, 160, 40))
arrow.Visible = false
radarBtn.MouseButton1Click:Connect(function()
	if state.radar then return end
	ConfirmDialog.ask("Buy Bulma's Dragon Radar for " .. fmt(X.Radar.price) .. " " .. CUR .. "?\nIt always points to the nearest Dragon Ball.", function()
		local res = request("RadarBuy")
		if res and res.ok then state.radar = true end
	end)
end)
task.spawn(function()
	while true do
		task.wait(0.15)
		if not state.radar then
			radarIcon.Visible = true
			arrow.Visible = false
			radarSub.Text = fmt(X.Radar.price)
			continue
		end
		local root = player.Character and player.Character:FindFirstChild("HumanoidRootPart")
		local folder = workspace:FindFirstChild("DragonBalls")
		local best, bestD
		if root and folder then
			for _, b in ipairs(folder:GetChildren()) do
				if b:IsA("BasePart") then
					local d = (b.Position - root.Position).Magnitude
					if d <= X.Radar.range and (not bestD or d < bestD) then best, bestD = b, d end
				end
			end
		end
		if best then
			local cam = workspace.CurrentCamera
			local rel = cam.CFrame:VectorToObjectSpace(best.Position - cam.CFrame.Position)
			arrow.Rotation = math.deg(math.atan2(rel.X, -rel.Z))
			arrow.Visible = true
			radarIcon.Visible = false
			radarSub.Text = math.floor(bestD) .. "m"
			local pulse = (os.clock() * 2) % 1
			arrow.TextTransparency = bestD < 60 and pulse * 0.6 or 0
		else
			arrow.Visible = false
			radarIcon.Visible = true
			radarSub.Text = "No balls"
		end
	end
end)

-- Kaioken paneli ------------------------------------------------------------------
local kPanel = Instance.new("Frame")
kPanel.AnchorPoint = Vector2.new(0.5, 0.5)
kPanel.Position = UDim2.fromScale(0.5, 0.5)
kPanel.Size = UDim2.fromOffset(360, 270)
kPanel.BackgroundColor3 = PANEL
kPanel.Visible = false
kPanel.Parent = panelGui
corner(kPanel, 12)
stroke(kPanel, RED, 3)
label(kPanel, "🔥 KAIOKEN", UDim2.new(1, -60, 0, 30), UDim2.fromOffset(12, 8), Color3.fromRGB(255, 120, 100)).TextXAlignment = Enum.TextXAlignment.Left
local kClose = button(kPanel, "X", UDim2.fromOffset(34, 30), UDim2.new(1, -42, 0, 8), RED)
local kHint = label(kPanel, "King Kai teaches it on his planet. x Power in Tower & boss fights - high levels can strain your body!", UDim2.new(1, -24, 0, 30), UDim2.fromOffset(12, 40), Color3.fromRGB(210, 200, 230))
kHint.TextWrapped = true
kHint.Font = Enum.Font.GothamMedium
local kRows = {}
for i, lv in ipairs(X.Kaioken.Levels) do
	local r = Instance.new("Frame")
	r.Position = UDim2.fromOffset(10, 76 + (i - 1) * 46)
	r.Size = UDim2.new(1, -20, 0, 40)
	r.BackgroundColor3 = DARK
	r.Parent = kPanel
	corner(r, 8)
	local n = label(r, lv.name, UDim2.new(0.5, -6, 0, 20), UDim2.fromOffset(8, 2), Color3.fromRGB(255, 140 - i * 20, 110 - i * 20))
	n.TextXAlignment = Enum.TextXAlignment.Left
	local info = label(r, ("x%d Power • %ds • rest %dm%s"):format(lv.mult, lv.duration, lv.cooldown // 60, lv.strain > 0 and (" • " .. math.floor(lv.strain * 100) .. "% strain") or ""),
		UDim2.new(0.62, -6, 0, 15), UDim2.fromOffset(8, 22), Color3.fromRGB(190, 185, 210))
	info.TextXAlignment = Enum.TextXAlignment.Left
	local b = button(r, "", UDim2.new(0.36, 0, 0, 32), UDim2.new(0.62, 0, 0, 4), GREY)
	kRows[i] = b
	b.MouseButton1Click:Connect(function()
		local learned = state.kaioken
		if i == learned + 1 then
			ConfirmDialog.ask("Learn " .. lv.name .. " from King Kai for " .. fmt(lv.learn) .. " " .. CUR .. "?", function()
				local res = request("KaiokenLearn")
				if res and res.ok then state.kaioken = res.level end
			end)
		elseif i <= learned then
			local res = request("KaiokenUse", i)
			if res and res.ok then kPanel.Visible = false end
		end
	end)
end
local function renderKaioken()
	local now = workspace:GetServerTimeNow()
	local activeUntil = tonumber(player:GetAttribute("KaiokenUntil")) or 0
	local cd = (tonumber(player:GetAttribute("KaiokenCD")) or 0) - now
	local active = activeUntil > now
	for i, b in ipairs(kRows) do
		local lv = X.Kaioken.Levels[i]
		if i > state.kaioken + 1 then
			b.Text, b.BackgroundColor3 = "Locked", GREY
		elseif i == state.kaioken + 1 then
			b.Text, b.BackgroundColor3 = "Learn " .. fmt(lv.learn), Color3.fromRGB(230, 150, 40)
		elseif active then
			b.Text, b.BackgroundColor3 = (tonumber(player:GetAttribute("KaiokenLvl")) == i) and ("ACTIVE " .. math.ceil(activeUntil - now) .. "s") or "-", GREY
		elseif cd > 0 then
			b.Text, b.BackgroundColor3 = ("Rest %d:%02d"):format(cd // 60, math.floor(cd % 60)), GREY
		else
			b.Text, b.BackgroundColor3 = "USE", RED
		end
	end
	-- düymə: aktivdirsə qalan saniyə
	if active then
		kaiokenSub.Text = math.ceil(activeUntil - now) .. "s"
		kaiokenBtn.BackgroundColor3 = Color3.fromRGB(255, 40 + math.floor(math.sin(os.clock() * 10) * 30 + 30), 40)
	elseif cd > 0 then
		kaiokenSub.Text = ("%d:%02d"):format(cd // 60, math.floor(cd % 60))
		kaiokenBtn.BackgroundColor3 = Color3.fromRGB(120, 50, 50)
	else
		kaiokenSub.Text = state.kaioken > 0 and "Ready [K]" or "Kaioken"
		kaiokenBtn.BackgroundColor3 = Color3.fromRGB(200, 50, 45)
	end
end
kaiokenBtn.MouseButton1Click:Connect(function() kPanel.Visible = not kPanel.Visible end)
game:GetService("ProximityPromptService").PromptTriggered:Connect(function(prompt,who)
 if prompt.Name=="OpenEvolution" then kPanel.Visible=false return end
 if prompt.Name=="OpenKaioken" and (not who or who==game.Players.LocalPlayer) then
  renderKaioken()
  kPanel.Visible=true
 end
end)
kClose.MouseButton1Click:Connect(function() kPanel.Visible = false end)

-- Flying Nimbus --------------------------------------------------------------------
local function toggleNimbus()
	local res = request("NimbusToggle")
	if res and res.ok then
		say(res.on and "☁️ Flying Nimbus! WASD to fly, Space up, Ctrl/Q down" or "Nimbus dismissed", true)
	end
end
nimbusBtn.MouseButton1Click:Connect(toggleNimbus)

local flight
local function stopFlight()
	if not flight then return end
	if flight.conn then flight.conn:Disconnect() end
	for _, o in ipairs(flight.objs) do o:Destroy() end
	if flight.hum and flight.hum.Parent then
		flight.hum.PlatformStand = false
		flight.hum:ChangeState(Enum.HumanoidStateType.Freefall)
	end
	flight = nil
end
local function startFlight(char: Model)
	stopFlight()
	local hum = char:FindFirstChildOfClass("Humanoid")
	local root = char:FindFirstChild("HumanoidRootPart") :: BasePart?
	if not hum or not root then return end
	local att = Instance.new("Attachment"); att.Name = "NimbusAtt"; att.Parent = root
	local lv = Instance.new("LinearVelocity")
	lv.Attachment0 = att
	lv.RelativeTo = Enum.ActuatorRelativeTo.World
	lv.MaxForce = math.huge
	lv.VectorVelocity = Vector3.zero
	lv.Parent = root
	local ao = Instance.new("AlignOrientation")
	ao.Attachment0 = att
	ao.Mode = Enum.OrientationAlignmentMode.OneAttachment
	ao.MaxTorque = math.huge
	ao.Responsiveness = 18
	ao.CFrame = CFrame.lookAt(Vector3.zero, root.CFrame.LookVector * Vector3.new(1, 0, 1) + Vector3.new(0, 0, 0.001))
	ao.Parent = root
	hum.PlatformStand = true
	local N = X.Nimbus
	local vel = Vector3.zero
	flight = { hum = hum, objs = { lv, ao, att } }
	flight.conn = RunService.RenderStepped:Connect(function(dt)
		if not root.Parent then stopFlight() return end
		local cam = workspace.CurrentCamera
		local move = hum.MoveDirection
		local vy = 0
		local typing = UserInputService:GetFocusedTextBox() ~= nil
		if not typing and (UserInputService:IsKeyDown(Enum.KeyCode.Space) or hum.Jump) then vy += N.climb end
		if not typing and (UserInputService:IsKeyDown(Enum.KeyCode.LeftControl) or UserInputService:IsKeyDown(Enum.KeyCode.Q)) then vy -= N.climb end
		hum.Jump = false
		if move.Magnitude > 0.05 then
			vy += cam.CFrame.LookVector.Y * N.speed * 0.6 * move.Magnitude
			local flat = move * Vector3.new(1, 0, 1)
			if flat.Magnitude > 0.01 then ao.CFrame = CFrame.lookAt(Vector3.zero, flat.Unit) end
		end
		local target = move * N.speed + Vector3.new(0, vy, 0)
		vel = vel:Lerp(target, math.clamp(dt * 6, 0, 1))
		-- sərhəd: əsas xəritənin qutusu (|X|,|Z| ≤ FC.Map.half) və yerin üstündən maks. hündürlük
		local pos = root.Position
		local h = FC.Map.half
		if (pos.X >= h and vel.X > 0) or (pos.X <= -h and vel.X < 0) then vel = Vector3.new(0, vel.Y, vel.Z) end
		if (pos.Z >= h and vel.Z > 0) or (pos.Z <= -h and vel.Z < 0) then vel = Vector3.new(vel.X, vel.Y, 0) end
		if pos.X > h or pos.X < -h or pos.Z > h or pos.Z < -h then
			-- sərhəddən kənardadırsa içəri çəkilir
			vel += Vector3.new(math.clamp(pos.X, -h, h) - pos.X, 0, math.clamp(pos.Z, -h, h) - pos.Z) * 4
		end
		-- tavan: xəritədə N.maxY (adi uçuşun 70 / 150 həddi Nimbus-a aid deyil), arenalarda və Lookout-un üstündə zonanın öz həddi
		local zone = FC.ZoneAt(pos)
		local top = N.maxY
		if zone and zone.kind == "arena" and (zone.name ~= "KamiLookout" or pos.Y > N.maxY + 30) then top = zone.top end
		if pos.Y >= top and vel.Y > 0 then vel = Vector3.new(vel.X, 0, vel.Z) end
		lv.VectorVelocity = vel + Vector3.new(0, math.sin(os.clock() * 2) * 0.6, 0)
	end)
end
local function watchCharacter(char: Model)
	if char:FindFirstChild("Nimbus") then startFlight(char) end
	char.ChildAdded:Connect(function(c) if c.Name == "Nimbus" then startFlight(char) end end)
	char.ChildRemoved:Connect(function(c) if c.Name == "Nimbus" then stopFlight() end end)
end
if player.Character then watchCharacter(player.Character) end
player.CharacterAdded:Connect(function(c) stopFlight() watchCharacter(c) end)

-- Klaviatura ---------------------------------------------------------------------
UserInputService.InputBegan:Connect(function(input, processed)
	if processed or UserInputService:GetFocusedTextBox() then return end
	if input.KeyCode == X.Nimbus.key then
		toggleNimbus()
	elseif input.KeyCode == Enum.KeyCode.K then
		kPanel.Visible = not kPanel.Visible
	end
end)

-- Gravity Room (Capsule Corp) -----------------------------------------------------------
local gPanel = Instance.new("Frame")
gPanel.AnchorPoint = Vector2.new(0.5, 0.5)
gPanel.Position = UDim2.fromScale(0.5, 0.5)
gPanel.Size = UDim2.fromOffset(420, 330)
gPanel.BackgroundColor3 = PANEL
gPanel.Visible = false
gPanel.Parent = panelGui
corner(gPanel, 14)
stroke(gPanel, Color3.fromRGB(90, 180, 255), 3)
label(gPanel, "🏋️ Capsule Corp Gravity Room", UDim2.new(1, -60, 0, 30), UDim2.fromOffset(14, 10), Color3.fromRGB(140, 210, 255)).TextXAlignment = Enum.TextXAlignment.Left
local gClose = button(gPanel, "X", UDim2.fromOffset(34, 30), UDim2.new(1, -44, 0, 10), RED)
local gHint = label(gPanel, "Bulma upgrades the Gravity Dome: training gives more Ki for longer. (Vegeta trained at 500x!)", UDim2.new(1, -28, 0, 30), UDim2.fromOffset(14, 44), Color3.fromRGB(210, 210, 230))
gHint.TextWrapped = true
gHint.Font = Enum.Font.GothamMedium
local gRows = {}
for i, lv in ipairs(X.Gravity.Levels) do
	local r = Instance.new("Frame")
	r.Position = UDim2.fromOffset(12, 82 + (i - 1) * 48)
	r.Size = UDim2.new(1, -24, 0, 42)
	r.BackgroundColor3 = DARK
	r.Parent = gPanel
	corner(r, 8)
	local n = label(r, lv.name, UDim2.new(0.42, 0, 0, 22), UDim2.fromOffset(8, 2))
	n.TextXAlignment = Enum.TextXAlignment.Left
	local info = label(r, ("x%g Ki • %d min"):format(lv.mult, (900 + lv.extra) // 60), UDim2.new(0.42, 0, 0, 15), UDim2.fromOffset(8, 24), Color3.fromRGB(190, 200, 220))
	info.TextXAlignment = Enum.TextXAlignment.Left
	local b = button(r, "", UDim2.new(0.5, 0, 0, 32), UDim2.new(0.48, 0, 0, 5), GREY)
	gRows[i] = b
	b.MouseButton1Click:Connect(function()
		if i ~= state.gravity + 1 then return end
		ConfirmDialog.ask("Upgrade to " .. lv.name .. " for " .. fmt(lv.price) .. " " .. CUR .. "?", function()
			local res = request("GravityUpgrade")
			if res and res.ok then state.gravity = res.level end
		end)
	end)
end
local function renderGravity()
	for i, b in ipairs(gRows) do
		if i <= state.gravity then
			b.Text, b.BackgroundColor3 = i == state.gravity and "CURRENT" or "Owned", i == state.gravity and Color3.fromRGB(60, 160, 90) or GREY
		elseif i == state.gravity + 1 then
			b.Text, b.BackgroundColor3 = "Upgrade " .. fmt(X.Gravity.Levels[i].price), Color3.fromRGB(60, 130, 230)
		else
			b.Text, b.BackgroundColor3 = "Locked", GREY
		end
	end
end
gClose.MouseButton1Click:Connect(function() gPanel.Visible = false end)

-- Gravity Dome-da lokal prompt
task.spawn(function()
	local places = workspace:WaitForChild("Expansion", 30)
	places = places and places:WaitForChild("EventPlaces", 30)
	local dome = places and places:WaitForChild("GravityDome", 30)
	local pad = dome and (dome.PrimaryPart or dome:FindFirstChildWhichIsA("BasePart"))
	if not pad then return end
	local prompt = Instance.new("ProximityPrompt")
	prompt.Name = "GravityRoomPrompt"
	prompt.ActionText = "Gravity Room"
	prompt.ObjectText = "Capsule Corp"
	prompt.HoldDuration = 0
	prompt.MaxActivationDistance = 30
	prompt.RequiresLineOfSight = false
	prompt.UIOffset = Vector2.new(0, 60)
	prompt.Parent = pad
	prompt.Triggered:Connect(function()
		renderGravity()
		gPanel.Visible = true
	end)
end)

-- Kaioken aurası (bütün oyunçular) ---------------------------------------------------------
local function setAura(char: Model?, on: boolean)
	if not char then return end
	local root = char:FindFirstChild("HumanoidRootPart")
	local fx = char:FindFirstChild("KaiokenHighlight")
	if on and not fx and root then
		local h = Instance.new("Highlight")
		h.Name = "KaiokenHighlight"
		h.FillColor = Color3.fromRGB(255, 40, 30)
		h.FillTransparency = 0.75
		h.OutlineColor = Color3.fromRGB(255, 90, 60)
		h.Parent = char
		local pe = Instance.new("ParticleEmitter")
		pe.Name = "KaiokenAura"
		pe.Color = ColorSequence.new(Color3.fromRGB(255, 60, 40), Color3.fromRGB(255, 160, 80))
		pe.LightEmission = 1
		pe.Size = NumberSequence.new({ NumberSequenceKeypoint.new(0, 2.2), NumberSequenceKeypoint.new(1, 0) })
		pe.Transparency = NumberSequence.new(0.3, 1)
		pe.Lifetime = NumberRange.new(0.4, 0.8)
		pe.Rate = 60
		pe.Speed = NumberRange.new(4, 8)
		pe.EmissionDirection = Enum.NormalId.Top
		pe.SpreadAngle = Vector2.new(25, 25)
		pe.Shape = Enum.ParticleEmitterShape.Box
		pe.Parent = root
	elseif not on and fx then
		fx:Destroy()
		local pe = root and root:FindFirstChild("KaiokenAura")
		if pe then pe:Destroy() end
	end
end

-- Data / tick ----------------------------------------------------------------------------
DataEvent.OnClientEvent:Connect(function(d)
	if type(d) ~= "table" then return end
	state.coins = tonumber(d.Coins) or state.coins
	if d.Radar ~= nil then state.radar = d.Radar == true end
	state.kaioken = tonumber(d.Kaioken) or state.kaioken
	state.gravity = tonumber(d.GravityLevel) or state.gravity
	if d.Nimbus ~= nil then state.nimbus = d.Nimbus == true end
	if gPanel.Visible then renderGravity() end
end)

task.spawn(function()
	while true do
		task.wait(0.25)
		renderKaioken()
		nimbusSub.Text = state.nimbus and "Nimbus [N]" or "🔒 Nimbus"
		nimbusBtn.BackgroundColor3 = state.nimbus and Color3.fromRGB(235, 185, 50) or GREY
		local now = workspace:GetServerTimeNow()
		for _, p in ipairs(Players:GetPlayers()) do
			setAura(p.Character, (tonumber(p:GetAttribute("KaiokenUntil")) or 0) > now)
		end
	end
end)
