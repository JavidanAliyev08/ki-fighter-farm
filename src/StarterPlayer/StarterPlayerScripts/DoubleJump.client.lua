-- LocalScript: StarterPlayer/StarterPlayerScripts/DoubleJump (yalnız client)
-- Havada Space (və ya mobil tullanma) basanda: ikinci (double) və üçüncü (triple) tullanma + arxaya salto + halqa / hissəcik effekti.
-- Double = cyan, triple = qızılı. Yerə toxunanda yenidən açılır. Salto: personajın bel Motor6D-si (Root) Transform ilə fırlanır.
local Players = game:GetService("Players")
local UserInputService = game:GetService("UserInputService")
local RunService = game:GetService("RunService")
local TweenService = game:GetService("TweenService")
local Debris = game:GetService("Debris")

local player = Players.LocalPlayer

local JUMP_VELOCITIES = { 85 } -- havadakı tullanmaların Y sürəti: double (adi tullanma 50)
local MAX_AIR_JUMPS = 1 -- 1 = yalnız double jump (triple silinib)
local AIR_JUMP_GAP = 0.25 -- iki hava tullanması arası minimum (Space basılı saxlananda hamısı birdən getməsin)
local FLIP_TIME = 0.6 -- salto müddəti (saniyə)
local JUMP_COLORS = { Color3.fromRGB(120, 230, 255) } -- double

local airJumps = 0 -- yerə toxunandan bəri edilən hava tullanmaları
local lastAirJump = 0
local flip = nil -- { t0, motor }

local function character(): (Model?, Humanoid?, BasePart?)
	local char = player.Character
	if not char then return nil, nil, nil end
	local hum = char:FindFirstChildOfClass("Humanoid")
	local root = char:FindFirstChild("HumanoidRootPart") :: BasePart?
	return char, hum, root
end

-- bel joint-u: R15 "LowerTorso", R6 "Torso" (HumanoidRootPart-a bağlı Motor6D)
local function findWaistMotor(char: Model, root: BasePart): Motor6D?
	for _, d in ipairs(char:GetDescendants()) do
		if d:IsA("Motor6D") and d.Part0 == root and d.Part1 then
			if d.Part1.Name == "LowerTorso" or d.Part1.Name == "Torso" then
				return d
			end
		end
	end
	return nil
end

local function ease(k: number): number
	return k < 0.5 and 2 * k * k or 1 - (-2 * k + 2) ^ 2 / 2
end

-- ayaq altında cyan halqa + parıltı hissəcikləri
local function burst(root: BasePart, FLIP_COLOR: Color3)
	local feet = root.Position - Vector3.new(0, 2.8, 0)
	local ring = Instance.new("Part")
	ring.Shape = Enum.PartType.Cylinder
	ring.Size = Vector3.new(0.2, 3, 3)
	ring.CFrame = CFrame.new(feet) * CFrame.Angles(0, 0, math.pi / 2)
	ring.Color = FLIP_COLOR
	ring.Material = Enum.Material.Neon
	ring.Anchored = true
	ring.CanCollide = false
	ring.CanQuery = false
	ring.CanTouch = false
	ring.CastShadow = false
	ring.Transparency = 0.2
	ring.Parent = workspace
	TweenService:Create(ring, TweenInfo.new(0.45, Enum.EasingStyle.Quad, Enum.EasingDirection.Out), {
		Size = Vector3.new(0.2, 11, 11), Transparency = 1,
	}):Play()
	Debris:AddItem(ring, 0.5)

	local anchor = Instance.new("Part")
	anchor.Size = Vector3.new(1, 1, 1)
	anchor.Transparency = 1
	anchor.Anchored = true
	anchor.CanCollide = false
	anchor.CanQuery = false
	anchor.CanTouch = false
	anchor.Position = feet
	anchor.Parent = workspace
	local pe = Instance.new("ParticleEmitter")
	pe.Color = ColorSequence.new(FLIP_COLOR, Color3.new(1, 1, 1))
	pe.LightEmission = 1
	pe.Size = NumberSequence.new(0.6, 0)
	pe.Transparency = NumberSequence.new(0.2, 1)
	pe.Lifetime = NumberRange.new(0.3, 0.6)
	pe.Speed = NumberRange.new(8, 14)
	pe.SpreadAngle = Vector2.new(180, 30)
	pe.EmissionDirection = Enum.NormalId.Top
	pe.Rate = 0
	pe.Parent = anchor
	pe:Emit(28)
	Debris:AddItem(anchor, 1)
end

local function doubleJump()
	local char, hum, root = character()
	if not char or not hum or not root or hum.Health <= 0 then return end
	if airJumps >= MAX_AIR_JUMPS then return end
	if os.clock() - lastAirJump < AIR_JUMP_GAP then return end
	local st = hum:GetState()
	if st ~= Enum.HumanoidStateType.Freefall and st ~= Enum.HumanoidStateType.Jumping then return end
	-- yerdədirsə bu, adi tullanmadır (hava tullanması yox)
	if hum.FloorMaterial ~= Enum.Material.Air then return end
	if player:GetAttribute("LegendaryState") == "Intro" then return end
	if player:GetAttribute("FlyLocal") then return end -- uçarkən Space = yuxarı (Flight.client)

	airJumps += 1
	lastAirJump = os.clock()
	local v = root.AssemblyLinearVelocity
	root.AssemblyLinearVelocity = Vector3.new(v.X, JUMP_VELOCITIES[airJumps] or JUMP_VELOCITIES[#JUMP_VELOCITIES], v.Z)
	hum:ChangeState(Enum.HumanoidStateType.Jumping)

	local motor = findWaistMotor(char, root)
	if motor then
		flip = { t0 = os.clock(), motor = motor }
	end
	burst(root, JUMP_COLORS[airJumps] or JUMP_COLORS[#JUMP_COLORS])
end

UserInputService.JumpRequest:Connect(doubleJump)

-- yerə dəyəndə hava tullanmaları yenidən hazırdır
RunService.Heartbeat:Connect(function()
	local _, hum = character()
	if hum and hum.FloorMaterial ~= Enum.Material.Air then
		airJumps = 0
	end
end)

-- salto animasiyası: 0 -> -360° (geriyə), yumşaq sürətlənmə/yavaşlama
RunService.RenderStepped:Connect(function()
	if not flip then return end
	local k = (os.clock() - flip.t0) / FLIP_TIME
	if k >= 1 or not flip.motor.Parent then
		if flip.motor.Parent then flip.motor.Transform = CFrame.new() end
		flip = nil
		return
	end
	flip.motor.Transform = CFrame.Angles(-math.pi * 2 * ease(k), 0, 0)
end)

player.CharacterAdded:Connect(function()
	airJumps = 0
	flip = nil
end)
