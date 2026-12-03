-- LocalScript: StarterPlayer/StarterPlayerScripts/Dash (yalnız client)
-- Q basanda personaj baxdığı / hərəkət etdiyi istiqamətə qısa dash (atılma).
-- Gizli cooldown (UI-da görünmür). Havada dash olur, amma şaquli sürət dəyişmir (uçmur). Ekran düyməsi yoxdur (yalnız Q). Legendary Intro zamanı və ölü personajda işləmir.
local Players = game:GetService("Players")
local UserInputService = game:GetService("UserInputService")
local Debris = game:GetService("Debris")
local RunService = game:GetService("RunService")

local player = Players.LocalPlayer

local DASH_KEY = Enum.KeyCode.Q
local DASH_SPEED = 90 -- minimum studs/s (aşağı sürətli personajlar üçün)
local DASH_MULT = 2.2 -- dash sürəti = max(DASH_SPEED, WalkSpeed × DASH_MULT): Speed upgrade-i dash-ı yavaşlatmır
local DASH_TIME = 0.2 -- saniyə
local COOLDOWN = 0.35 -- saniyə (gizli cooldown, spam-ı və uçmağı əngəlləyir)
local DASH_COLOR = Color3.fromRGB(120, 230, 255)

local lastDash = 0

local function character(): (Model?, Humanoid?, BasePart?)
	local char = player.Character
	if not char then return nil, nil, nil end
	local hum = char:FindFirstChildOfClass("Humanoid")
	local root = char:FindFirstChild("HumanoidRootPart") :: BasePart?
	return char, hum, root
end

-- dash zamanı görünən iz: root-a bağlı qısa parıltı
local function trail(root: BasePart)
	local att = Instance.new("Attachment")
	att.Parent = root
	local pe = Instance.new("ParticleEmitter")
	pe.Color = ColorSequence.new(DASH_COLOR, Color3.new(1, 1, 1))
	pe.LightEmission = 1
	pe.Size = NumberSequence.new(1.2, 0)
	pe.Transparency = NumberSequence.new(0.2, 1)
	pe.Lifetime = NumberRange.new(0.25, 0.4)
	pe.Speed = NumberRange.new(2, 4)
	pe.SpreadAngle = Vector2.new(180, 180)
	pe.Rate = 0
	pe.Parent = att
	pe:Emit(25)
	Debris:AddItem(att, 0.6)
end

-- bel joint-u (R15 LowerTorso / R6 Torso)
local function findWaistMotor(char: Model, root: BasePart): Motor6D?
	for _, d in ipairs(char:GetDescendants()) do
		if d:IsA("Motor6D") and d.Part0 == root and d.Part1 and (d.Part1.Name == "LowerTorso" or d.Part1.Name == "Torso") then
			return d
		end
	end
	return nil
end

-- dash animasiyası: bel irəli əyilir, bir az spin edir, arxada iz qalır; bitəndə normala qayıdır
local function animateDash(char: Model, root: BasePart, dir: Vector3)
	local motor = findWaistMotor(char, root)
	local t0, lastTrail = os.clock(), 0
	local conn
	conn = RunService.RenderStepped:Connect(function()
		local k = (os.clock() - t0) / DASH_TIME
		if k >= 1 or not root.Parent then
			if motor and motor.Parent then motor.Transform = CFrame.new() end
			conn:Disconnect()
			return
		end
		if motor then
			local lean = math.sin(k * math.pi)
			motor.Transform = CFrame.Angles(-math.rad(35) * lean, math.pi * 2 * k * 0.5, 0)
		end
		if os.clock() - lastTrail > 0.04 then
			lastTrail = os.clock()
			trail(root)
		end
	end)
end

local function dash()
	local char, hum, root = character()
	if not char or not hum or not root or hum.Health <= 0 then return end
	if os.clock() - lastDash < COOLDOWN then return end
	if player:GetAttribute("LegendaryState") == "Intro" then return end
	if player:GetAttribute("FlyLocal") then return end -- uçarkən atılmanı Flight.client edir

	-- hərəkət istiqaməti; hərəkət yoxdursa personajın baxdığı istiqamət
	local dir = hum.MoveDirection
	if dir.Magnitude < 0.1 then
		dir = root.CFrame.LookVector
	end
	dir = Vector3.new(dir.X, 0, dir.Z)
	if dir.Magnitude < 0.01 then return end
	dir = dir.Unit

	local speed = math.max(DASH_SPEED, hum.WalkSpeed * DASH_MULT)
	lastDash = os.clock()

	local att = Instance.new("Attachment")
	att.Name = "DashAttachment"
	att.Parent = root
	local lv = Instance.new("LinearVelocity")
	lv.Name = "DashVelocity"
	lv.Attachment0 = att
	lv.RelativeTo = Enum.ActuatorRelativeTo.World
	lv.VelocityConstraintMode = Enum.VelocityConstraintMode.Vector
	-- şaquli sürət (Y) cari qalır: dash düşməni dayandırmır, personaj uçmur
	lv.VectorVelocity = Vector3.new(dir.X * speed, root.AssemblyLinearVelocity.Y, dir.Z * speed)
	lv.ForceLimitsEnabled = true
	lv.MaxForce = 1e5
	lv.Parent = root
	Debris:AddItem(lv, DASH_TIME)
	Debris:AddItem(att, DASH_TIME)

	trail(root)
	animateDash(char, root, dir)
end

UserInputService.InputBegan:Connect(function(input, processed)
	if processed then return end
	if input.KeyCode == DASH_KEY then
		dash()
	end
end)

player.CharacterAdded:Connect(function()
	lastDash = 0
end)

-- Telefon (touch): tullanma düyməsinin yanında DASH düyməsi (klaviatura olmayanlar üçün)
if UserInputService.TouchEnabled then
	task.spawn(function()
		local gui = Instance.new("ScreenGui")
		gui.Name = "DashTouch"
		gui.ResetOnSpawn = false
		gui.IgnoreGuiInset = true
		gui.DisplayOrder = 15
		gui.Parent = player:WaitForChild("PlayerGui")

		local btn = Instance.new("TextButton")
		btn.Name = "DashButton"
		btn.AnchorPoint = Vector2.new(1, 1)
		btn.Position = UDim2.new(1, -150, 1, -28) -- tullanma düyməsinin soluna
		btn.Size = UDim2.fromOffset(84, 84)
		btn.BackgroundColor3 = Color3.fromRGB(30, 40, 60)
		btn.BackgroundTransparency = 0.2
		btn.AutoButtonColor = false
		btn.Font = Enum.Font.GothamBold
		btn.TextScaled = true
		btn.TextColor3 = DASH_COLOR
		btn.Text = "DASH"
		btn.Parent = gui
		Instance.new("UICorner", btn).CornerRadius = UDim.new(0.5, 0)
		local stroke = Instance.new("UIStroke")
		stroke.Color = DASH_COLOR
		stroke.Thickness = 2
		stroke.Parent = btn

		btn.Activated:Connect(dash)
	end)
end
