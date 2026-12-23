-- LocalScript: StarterPlayer/StarterPlayerScripts/SpiritBombUI
-- Spirit Bomb (SpiritBombConfig, server SpiritBomb.server.lua):
--   boss döyüşündə və hazırdırsa: "💫 SPIRIT BOMB [G]" düyməsi -> başlat
--   aktivdirsə (serverdə HƏR KƏS üçün): metr + "🙌 RAISE YOUR HANDS [G]" -> enerji ver (əllər yuxarı qalxır)
--   "Launch": boss-un üstündə nəhəng mavi-ağ kürə yaranır, düşür, partlayır.
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local UserInputService = game:GetService("UserInputService")
local RunService = game:GetService("RunService")
local TweenService = game:GetService("TweenService")
local Debris = game:GetService("Debris")

local C = require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("SpiritBombConfig"))
local GameAudio = require(ReplicatedStorage.Shared:WaitForChild("GameAudio"))
local remote = ReplicatedStorage:WaitForChild("Remotes"):WaitForChild("SpiritBomb") :: RemoteEvent

local player = Players.LocalPlayer
local FONT = Enum.Font.FredokaOne
local BLUE = Color3.fromRGB(140, 210, 255)

local gui = Instance.new("ScreenGui")
gui.Name = "SpiritBombUI"
gui.ResetOnSpawn = false
gui.DisplayOrder = 14
gui.Parent = player:WaitForChild("PlayerGui")

-- metr
local meter = Instance.new("Frame")
meter.AnchorPoint = Vector2.new(0.5, 0)
meter.Position = UDim2.new(0.5, 0, 0, 228)
meter.Size = UDim2.fromOffset(420, 64)
meter.BackgroundColor3 = Color3.fromRGB(14, 20, 40)
meter.BackgroundTransparency = 0.15
meter.Visible = false
meter.Parent = gui
Instance.new("UICorner", meter).CornerRadius = UDim.new(0, 12)
do local s = Instance.new("UIStroke"); s.Color = BLUE; s.Thickness = 2.5; s.Parent = meter end
local title = Instance.new("TextLabel")
title.BackgroundTransparency = 1
title.Position = UDim2.fromOffset(12, 4)
title.Size = UDim2.new(1, -24, 0, 24)
title.Font = FONT
title.TextScaled = true
title.TextColor3 = Color3.new(1, 1, 1)
title.Parent = meter
local barBg = Instance.new("Frame")
barBg.Position = UDim2.fromOffset(12, 34)
barBg.Size = UDim2.new(1, -24, 0, 20)
barBg.BackgroundColor3 = Color3.fromRGB(30, 40, 70)
barBg.Parent = meter
Instance.new("UICorner", barBg).CornerRadius = UDim.new(0.5, 0)
local bar = Instance.new("Frame")
bar.Size = UDim2.fromScale(0, 1)
bar.BackgroundColor3 = BLUE
bar.Parent = barBg
Instance.new("UICorner", bar).CornerRadius = UDim.new(0.5, 0)

-- düymə
local btn = Instance.new("TextButton")
btn.AnchorPoint = Vector2.new(0.5, 1)
btn.Position = UDim2.new(0.5, 0, 1, -150)
btn.Size = UDim2.fromOffset(300, 54)
btn.BackgroundColor3 = Color3.fromRGB(60, 120, 220)
btn.Font = FONT
btn.TextScaled = true
btn.TextColor3 = Color3.new(1, 1, 1)
btn.Visible = false
btn.Parent = gui
Instance.new("UICorner", btn).CornerRadius = UDim.new(0, 14)
do local s = Instance.new("UIStroke"); s.Color = Color3.fromRGB(20, 30, 60); s.Thickness = 2.5; s.ApplyStrokeMode = Enum.ApplyStrokeMode.Border; s.Parent = btn end

---------------------------------------------------------------- vəziyyət
local function now() return workspace:GetServerTimeNow() end
local function inFight(): boolean
	return player:GetAttribute("LegendaryState") == "Fight" or player:GetAttribute("BlackGokuState") == "Fight"
end
local function active(): boolean return workspace:GetAttribute("SB_Active") == true end
local function ready(): boolean return now() >= (tonumber(workspace:GetAttribute("SB_ReadyAt")) or 0) end

local handsUntil = 0
local function press()
	if active() then
		remote:FireServer("Give")
		handsUntil = os.clock() + 0.8
	elseif inFight() and ready() then
		remote:FireServer("Start")
		handsUntil = os.clock() + 0.8
	end
end
btn.Activated:Connect(press)
UserInputService.InputBegan:Connect(function(input, processed)
	if processed then return end
	if input.KeyCode == C.Key then press() end
end)

RunService.RenderStepped:Connect(function()
	if active() then
		local e, n = tonumber(workspace:GetAttribute("SB_Energy")) or 0, math.max(1, tonumber(workspace:GetAttribute("SB_Need")) or 1)
		local left = math.max(0, (tonumber(workspace:GetAttribute("SB_Ends")) or 0) - now())
		meter.Visible = true
		title.Text = ("🙌 SPIRIT BOMB by %s  •  %d / %d  •  %ds"):format(tostring(workspace:GetAttribute("SB_By")), e, n, math.ceil(left))
		bar.Size = UDim2.fromScale(math.clamp(e / n, 0, 1), 1)
		btn.Visible = true
		btn.Text = "🙌 RAISE YOUR HANDS [G]"
		btn.BackgroundColor3 = Color3.fromRGB(60, 120, 220)
	elseif inFight() then
		meter.Visible = false
		btn.Visible = true
		if ready() then
			btn.Text = "💫 SPIRIT BOMB [G]"
			btn.BackgroundColor3 = Color3.fromRGB(70, 150, 235)
		else
			btn.Text = ("💫 Spirit Bomb in %ds"):format(math.ceil((tonumber(workspace:GetAttribute("SB_ReadyAt")) or 0) - now()))
			btn.BackgroundColor3 = Color3.fromRGB(60, 70, 90)
		end
	else
		meter.Visible = false
		btn.Visible = false
	end
end)

-- əllər yuxarı (verəndə): çiyin oynaqları
RunService.Stepped:Connect(function()
	local char = player.Character
	if not char then return end
	local up = os.clock() < handsUntil
	for _, n in ipairs({ "RightShoulder", "LeftShoulder", "Right Shoulder", "Left Shoulder" }) do
		local m = char:FindFirstChild(n, true)
		if m and m:IsA("Motor6D") then
			if up then
				m.Transform = CFrame.Angles(math.rad(170), 0, 0)
			elseif m:GetAttribute("SBUp") then
				m.Transform = CFrame.new()
			end
			m:SetAttribute("SBUp", up or nil)
		end
	end
end)

---------------------------------------------------------------- görüntü
local function part(size: Vector3, cf: CFrame, color: Color3, tr: number): Part
	local p = Instance.new("Part")
	p.Shape = Enum.PartType.Ball
	p.Anchored = true
	p.CanCollide = false
	p.CanQuery = false
	p.CanTouch = false
	p.CastShadow = false
	p.Material = Enum.Material.Neon
	p.Color = color
	p.Size = size
	p.CFrame = cf
	p.Transparency = tr
	p.Parent = workspace
	return p
end

local function launch(d)
	local pos = d.pos
	if typeof(pos) ~= "Vector3" then return end
	local root = player.Character and player.Character:FindFirstChild("HumanoidRootPart")
	if root and (root.Position - pos).Magnitude > 900 then return end -- uzaqdadır: görüntü yox
	local top = pos + Vector3.new(0, 140, 0)
	local core = part(Vector3.new(6, 6, 6), CFrame.new(top), Color3.fromRGB(230, 245, 255), 0)
	local glow = part(Vector3.new(9, 9, 9), CFrame.new(top), BLUE, 0.5)
	local light = Instance.new("PointLight")
	light.Color = BLUE
	light.Range = 60
	light.Brightness = 4
	light.Parent = core
	local size = math.clamp(30 + d.donors * 6, 30, 90)
	local fall = d.fall or C.FallTime
	GameAudio.sfx("powerUp") GameAudio.sfx("magic")
	task.delay(math.max(0, fall - 3.1), function() GameAudio.sfx("riser", { at = math.max(0, 3.1 - fall) }) end)
	TweenService:Create(core, TweenInfo.new(fall * 0.45, Enum.EasingStyle.Quad, Enum.EasingDirection.Out), { Size = Vector3.new(size, size, size) }):Play()
	TweenService:Create(glow, TweenInfo.new(fall * 0.45, Enum.EasingStyle.Quad, Enum.EasingDirection.Out), { Size = Vector3.new(size * 1.35, size * 1.35, size * 1.35) }):Play()
	task.delay(fall * 0.45, function()
		TweenService:Create(core, TweenInfo.new(fall * 0.55, Enum.EasingStyle.Quad, Enum.EasingDirection.In), { CFrame = CFrame.new(pos) }):Play()
		TweenService:Create(glow, TweenInfo.new(fall * 0.55, Enum.EasingStyle.Quad, Enum.EasingDirection.In), { CFrame = CFrame.new(pos) }):Play()
	end)
	task.delay(fall, function()
		core:Destroy()
		glow:Destroy()
		GameAudio.sfx("cosmicBoom") GameAudio.sfx("bass")
		local boom = part(Vector3.new(size, size, size), CFrame.new(pos), Color3.fromRGB(240, 250, 255), 0.1)
		TweenService:Create(boom, TweenInfo.new(1.1, Enum.EasingStyle.Quad, Enum.EasingDirection.Out), { Size = Vector3.new(size * 3, size * 3, size * 3), Transparency = 1 }):Play()
		Debris:AddItem(boom, 1.2)
		if root and (root.Position - pos).Magnitude < 300 then
			local t0 = os.clock()
			local conn
			conn = RunService.RenderStepped:Connect(function()
				local k = os.clock() - t0
				if k > 0.8 then conn:Disconnect() return end
				local cam = workspace.CurrentCamera
				local a = 1.6 * (1 - k / 0.8)
				cam.CFrame = cam.CFrame * CFrame.new((math.random() - 0.5) * a, (math.random() - 0.5) * a, 0)
			end)
		end
	end)
end

remote.OnClientEvent:Connect(function(kind, d)
	if kind == "Launch" and type(d) == "table" then launch(d) end
end)
