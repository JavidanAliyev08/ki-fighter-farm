-- LocalScript: StarterPlayer/StarterPlayerScripts/Dash (yalnız client)
-- Simulator üslubunda dash: Q (və ya ekrandakı düymə) hərəkət istiqamətinə kəskin atılma, yerdə və havada.
-- Görünüş: arxada iz (Trail) + solan kölgə nüsxələri; kamera FOV zərbəsini CharacterAnimFX verir ("dash" qatına baxır).
-- Düymə (PlayerGui.DashTouch.DashButton) cooldown-u göstərir; uçarkən telefonda Flight.client həmin düymədən istifadə edir.
local Players = game:GetService("Players")
local UserInputService = game:GetService("UserInputService")
local RunService = game:GetService("RunService")
local TweenService = game:GetService("TweenService")
local Shared = game:GetService("ReplicatedStorage"):WaitForChild("Shared")
local JointPose = require(Shared:WaitForChild("JointPose")) -- AnimationConstraint / Motor6D pozaları
local VisualSettings = require(Shared:WaitForChild("VisualSettings"))
local MotionFx = require(Shared:WaitForChild("MotionFx")) -- iz + kölgələr (başqa oyunçularda CharacterAnimFX çəkir)

local player = Players.LocalPlayer

local DASH_KEY = Enum.KeyCode.Q
local DASH_SPEED = 120 -- minimum studs/s (aşağı sürətli personajlar üçün)
local DASH_MULT = 2.8 -- dash sürəti = max(DASH_SPEED, WalkSpeed × DASH_MULT): Speed upgrade-i dash-ı yavaşlatmır
local DASH_TIME = 0.25 -- saniyə (sürət sona doğru azalır)
local COOLDOWN = 0.8 -- saniyə, dash-ın başlanğıcından (düymədə görünür)
local BOSS_COOLDOWN = 0.4 -- Broly / Goku Black döyüşündə: hücumlardan qaçmaq üçün qısa
local BUFFER = 0.2 -- cooldown bitməsinə bu qədər qalmış basılan Q yadda saxlanır
local LEAN = math.rad(25) -- dash istiqamətinə əyilmə

local lastDash = -COOLDOWN
local active: (() -> ())? = nil -- gedən dash-ı dayandıran funksiya
local queued = false

local function character(): (Model?, Humanoid?, BasePart?)
	local char = player.Character
	if not char then return nil, nil, nil end
	local hum = char:FindFirstChildOfClass("Humanoid")
	local root = char:FindFirstChild("HumanoidRootPart") :: BasePart?
	return char, hum, root
end

-- donmuş / oturan / cutscene-də olan personaj atıla bilməz
local function canDash(hum: Humanoid, root: BasePart): boolean
	if hum.Health <= 0 or hum.Sit or hum.PlatformStand or root.Anchored or hum.WalkSpeed < 1 then return false end
	if player:GetAttribute("LegendaryState") == "Intro" or player:GetAttribute("CutsceneWalk") == 0 then return false end
	return not player:GetAttribute("FlyLocal") -- uçarkən atılmanı Flight.client edir
end

local function cooldown(): number
	local fight = player:GetAttribute("LegendaryState") == "Fight" or player:GetAttribute("BlackGokuState") == "Fight"
	return fight and BOSS_COOLDOWN or COOLDOWN
end

local function dash()
	local char, hum, root = character()
	if not char or not hum or not root or not canDash(hum, root) then return end
	local left = cooldown() - (os.clock() - lastDash)
	if left > 0 then
		-- cooldown-un lap sonunda basılıbsa, bitən kimi atıl
		if left <= BUFFER and not queued then
			queued = true
			task.delay(left, function()
				if queued then
					queued = false
					dash()
				end
			end)
		end
		return
	end

	-- hərəkət istiqaməti; hərəkət yoxdursa personajın baxdığı istiqamət
	local dir = hum.MoveDirection
	if dir.Magnitude < 0.1 then dir = root.CFrame.LookVector end
	dir = Vector3.new(dir.X, 0, dir.Z)
	if dir.Magnitude < 0.01 then return end
	dir = dir.Unit

	if active then active() end
	local peak = math.max(DASH_SPEED, hum.WalkSpeed * DASH_MULT)
	local t0 = os.clock()
	lastDash = t0

	local att = Instance.new("Attachment")
	att.Name = "DashAttachment"
	att.Parent = root
	-- Plane rejimi: yalnız üfüqi (X/Z) sürət idarə olunur, cazibə və tullanma (Y) öz axarındadır
	local lv = Instance.new("LinearVelocity")
	lv.Name = "DashVelocity"
	lv.Attachment0 = att
	lv.RelativeTo = Enum.ActuatorRelativeTo.World
	lv.VelocityConstraintMode = Enum.VelocityConstraintMode.Plane
	lv.PrimaryTangentAxis = Vector3.xAxis
	lv.SecondaryTangentAxis = Vector3.zAxis
	lv.PlaneVelocity = Vector2.new(dir.X, dir.Z) * peak
	lv.ForceLimitsEnabled = true
	lv.MaxForce = math.max(1e5, root.AssemblyMass * 6000)
	lv.Parent = root

	local endFx = VisualSettings.Get("CharacterFX") and MotionFx.dash(char, root, dir) or nil
	local ray = RaycastParams.new()
	ray.FilterType = Enum.RaycastFilterType.Exclude
	ray.FilterDescendantsInstances = { char }
	ray.RespectCanCollide = true

	local conn
	local function stop()
		if active ~= stop then return end
		active = nil
		conn:Disconnect()
		lv:Destroy()
		att:Destroy()
		if endFx then endFx() end
		JointPose.clear(char, "dash")
	end
	active = stop

	conn = RunService.PreSimulation:Connect(function(dt)
		local k = (os.clock() - t0) / DASH_TIME
		if k >= 1 or not root.Parent or not canDash(hum, root) then
			stop()
			return
		end
		-- sürət yumşaq azalır və gəzmə sürətində (dayanıbsa 0-da) bitir: sonda sürüşmə / sıçrayış yoxdur
		local speed = peak + (hum.WalkSpeed * math.min(hum.MoveDirection.Magnitude, 1) - peak) * k * k
		-- qabaqda divar varsa dayan (yoxuşlar sayılmır)
		local hit = workspace:Raycast(root.Position, dir * (speed * dt + 2), ray)
		if hit and math.abs(hit.Normal.Y) < 0.5 then
			stop()
			return
		end
		lv.PlaneVelocity = Vector2.new(dir.X, dir.Z) * speed
		-- bədən dash istiqamətinə əyilir (yan / geri dash daxil) və sona qədər düzəlir
		local lean = LEAN * math.sin(k * math.pi)
		local l = root.CFrame:VectorToObjectSpace(dir)
		JointPose.set(char, "dash", "Root", CFrame.Angles(l.Z * lean, 0, -l.X * lean))
	end)
end

UserInputService.InputBegan:Connect(function(input, processed)
	if processed then return end
	if input.KeyCode == DASH_KEY then
		dash()
	end
end)

player.CharacterAdded:Connect(function()
	if active then active() end
	queued = false
	lastDash = -COOLDOWN
end)

-- Dash düyməsi: PC-də sağ altda (Q nişanı), telefonda tullanma düyməsinin solunda. Cooldown yuxarıdan aşağı açılır.
task.spawn(function()
	local gui = Instance.new("ScreenGui")
	gui.Name = "DashTouch"
	gui.ResetOnSpawn = false
	gui.IgnoreGuiInset = true
	gui.DisplayOrder = 15

	local btn = Instance.new("TextButton")
	btn.Name = "DashButton"
	btn.AnchorPoint = Vector2.new(1, 1)
	btn.BackgroundColor3 = Color3.fromRGB(45, 165, 235)
	btn.AutoButtonColor = false
	btn.Text = ""
	Instance.new("UICorner", btn).CornerRadius = UDim.new(0.5, 0)
	local scale = Instance.new("UIScale", btn)
	local stroke = Instance.new("UIStroke")
	stroke.Color = Color3.fromRGB(15, 45, 80)
	stroke.Thickness = 3
	stroke.ApplyStrokeMode = Enum.ApplyStrokeMode.Border
	stroke.Parent = btn

	local function text(t: string, size: UDim2, pos: UDim2, z: number): TextLabel
		local l = Instance.new("TextLabel")
		l.BackgroundTransparency = 1
		l.AnchorPoint = Vector2.new(0.5, 0.5)
		l.Size, l.Position, l.ZIndex = size, pos, z
		l.Font = Enum.Font.FredokaOne
		l.TextScaled = true
		l.TextColor3 = Color3.new(1, 1, 1)
		l.Text = t
		l.Parent = btn
		local st = Instance.new("UIStroke")
		st.Thickness = 2
		st.Color = Color3.fromRGB(15, 45, 80)
		st.Parent = l
		return l
	end
	text("💨", UDim2.fromScale(0.5, 0.42), UDim2.fromScale(0.5, 0.36), 2)
	text("Dash", UDim2.fromScale(0.8, 0.28), UDim2.fromScale(0.5, 0.72), 2)

	local shade = Instance.new("Frame")
	shade.Size = UDim2.fromScale(1, 1)
	shade.BackgroundColor3 = Color3.new()
	shade.ZIndex = 3
	shade.Visible = false
	shade.Parent = btn
	Instance.new("UICorner", shade).CornerRadius = UDim.new(0.5, 0)
	local grad = Instance.new("UIGradient")
	grad.Rotation = 90
	grad.Parent = shade

	local key = text("Q", UDim2.fromOffset(26, 26), UDim2.new(1, -6, 1, -6), 5)
	key.BackgroundTransparency = 0
	key.BackgroundColor3 = Color3.fromRGB(30, 28, 44)
	Instance.new("UICorner", key).CornerRadius = UDim.new(0, 8)

	local function place()
		local touch = UserInputService.PreferredInput == Enum.PreferredInput.Touch
		btn.Position = touch and UDim2.new(1, -150, 1, -28) or UDim2.new(1, -24, 1, -24)
		btn.Size = touch and UDim2.fromOffset(84, 84) or UDim2.fromOffset(76, 76)
		key.Visible = UserInputService.PreferredInput == Enum.PreferredInput.KeyboardAndMouse
	end
	place()
	UserInputService:GetPropertyChangedSignal("PreferredInput"):Connect(place)
	btn.Parent = gui
	gui.Parent = player:WaitForChild("PlayerGui")
	btn.Activated:Connect(dash)

	local wasReady = true
	RunService.RenderStepped:Connect(function()
		-- uçarkən PC-də gizlənir (Q uçuş atılmasıdır), telefonda qalır
		btn.Visible = not player:GetAttribute("FlyLocal") or UserInputService.PreferredInput == Enum.PreferredInput.Touch
		local left = math.clamp(1 - (os.clock() - lastDash) / cooldown(), 0, 1)
		local ready = left <= 0
		shade.Visible = not ready
		if not ready then
			local e = math.clamp(left, 0.01, 0.98)
			grad.Transparency = NumberSequence.new({
				NumberSequenceKeypoint.new(0, 0.45), NumberSequenceKeypoint.new(e, 0.45),
				NumberSequenceKeypoint.new(e + 0.01, 1), NumberSequenceKeypoint.new(1, 1),
			})
		elseif not wasReady then
			-- hazırdır: kiçik sıçrayış
			scale.Scale = 1.15
			TweenService:Create(scale, TweenInfo.new(0.25, Enum.EasingStyle.Back, Enum.EasingDirection.Out), { Scale = 1 }):Play()
		end
		wasReady = ready
	end)
end)
