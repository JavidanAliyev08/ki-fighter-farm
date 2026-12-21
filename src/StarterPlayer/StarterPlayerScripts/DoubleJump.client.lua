-- LocalScript: StarterPlayer/StarterPlayerScripts/DoubleJump (yalnız client)
-- Havada Space (və ya mobil tullanma) basanda ikinci (double) tullanma + ayaq altında halqa / hissəcik effekti (salto yoxdur).
-- Yerə toxunanda yenidən açılır.
local Players = game:GetService("Players")
local UserInputService = game:GetService("UserInputService")
local RunService = game:GetService("RunService")
local Shared = game:GetService("ReplicatedStorage"):WaitForChild("Shared")
local MotionFx = require(Shared:WaitForChild("MotionFx"))
local VisualSettings = require(Shared:WaitForChild("VisualSettings"))

local player = Players.LocalPlayer

local JUMP_VELOCITIES = { 85 } -- havadakı tullanmaların Y sürəti: double (adi tullanma 50)
local MAX_AIR_JUMPS = 1 -- 1 = yalnız double jump (triple silinib)
local AIR_JUMP_GAP = 0.25 -- iki hava tullanması arası minimum (Space basılı saxlananda hamısı birdən getməsin)

local airJumps = 0 -- yerə toxunandan bəri edilən hava tullanmaları
local lastAirJump = 0

local function character(): (Model?, Humanoid?, BasePart?)
	local char = player.Character
	if not char then return nil, nil, nil end
	local hum = char:FindFirstChildOfClass("Humanoid")
	local root = char:FindFirstChild("HumanoidRootPart") :: BasePart?
	return char, hum, root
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

	if VisualSettings.Get("CharacterFX") then MotionFx.airJump(root.Position - Vector3.new(0, 2.8, 0)) end
end

UserInputService.JumpRequest:Connect(doubleJump)

-- yerə dəyəndə hava tullanmaları yenidən hazırdır
RunService.Heartbeat:Connect(function()
	local _, hum = character()
	if hum and hum.FloorMaterial ~= Enum.Material.Air then
		airJumps = 0
	end
end)

player.CharacterAdded:Connect(function()
	airJumps = 0
end)
