-- LocalScript: StarterPlayer/StarterPlayerScripts/LegendaryFight
-- Legendary boss döyüşünün görüntüsü (client): boss modeli (LegendaryBossRig) server "Anchor"-unun yerində,
-- skill animasiyaları, yerdə xəbərdarlıq zonaları (telegraph), zərbə VFX-i, ekran titrəməsi, Roar geri itələməsi,
-- Rage görüntüsü, məğlubiyyət (yıxılır) və qaçış (uçub gedir). Zərəri yalnız server hesablayır.
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local TweenService = game:GetService("TweenService")
local Debris = game:GetService("Debris")

local player = Players.LocalPlayer
local Shared = ReplicatedStorage:WaitForChild("Shared")
local Rig = require(Shared:WaitForChild("LegendaryBossRig"))
local C = require(Shared:WaitForChild("LegendaryBossConfig"))
local CombatFx = require(Shared:WaitForChild("CombatFx"))
local CameraShake = require(Shared:WaitForChild("CameraShake"))
local Vfx = require(Shared:WaitForChild("Vfx"))
local BossFx = require(Shared:WaitForChild("BossImpactFx"))
local Ease = BossFx.Ease
local evalKeys = BossFx.evalKeys
local FX = ReplicatedStorage:WaitForChild("Remotes"):WaitForChild("LegendaryFX")
-- Broly Rage cutscene (Phase 1 ölümü): cutscene gedəndə boss görünüşü gizlənir, Phase 2-də kosmik səma
-- (modul tapılmasa döyüş görüntüsü bloklanmır)
local RageCut = nil
task.spawn(function()
	local mods = ReplicatedStorage:WaitForChild("Modules", 15)
	local m = mods and mods:WaitForChild("BrolyRageCutscene", 15)
	if not m then
		warn("[LegendaryFight] ReplicatedStorage.Modules.BrolyRageCutscene not found - Phase 2 sky/cutscene hiding disabled")
		return
	end
	local ok, res = pcall(require, m)
	if ok then
		RageCut = res
	else
		warn("[LegendaryFight] BrolyRageCutscene require failed: " .. tostring(res))
	end
end)

local V = Vector3.new
local RGB = Color3.fromRGB
local ZERO = Vector3.zero
local GREEN = C.Colors.Green
local WARN = C.Colors.Telegraph
local RAGE = C.Colors.Rage
local AXIS_Y = CFrame.Angles(0, 0, math.pi / 2)
local VIEW_RANGE = 400

local folder = Instance.new("Folder")
folder.Name = "_LegendaryFight"
folder.Parent = workspace

local function now(): number return workspace:GetServerTimeNow() end
local function clamp01(x) return math.clamp(x, 0, 1) end
local function ease(x) x = clamp01(x); return x * x * (3 - 2 * x) end

local function findAnchor(): BasePart?
	local a = workspace:FindFirstChild("LegendaryArena")
	local b = a and a:FindFirstChild("LegendaryBoss")
	local p = b and b:FindFirstChild("Anchor")
	return p and p:IsA("BasePart") and p or nil
end

local function myRoot(): BasePart?
	local c = player.Character
	return c and c:FindFirstChild("HumanoidRootPart") :: BasePart?
end

local function part(color: Color3, size: Vector3, cf: CFrame, props): Part
	local p = Instance.new("Part")
	p.Anchored = true
	p.CanCollide = false
	p.CanQuery = false
	p.CanTouch = false
	p.CastShadow = false
	p.Material = Enum.Material.Neon
	p.Color = color
	p.Size = size
	p.CFrame = cf
	for k, v in pairs(props or {}) do (p :: any)[k] = v end
	p.Parent = folder
	return p
end

---------------------------------------------------------------- ekran titrəməsi
local shake, shakeNear = CameraShake.add, CameraShake.near -- ortaq titrəmə (Shared/CameraShake)

---------------------------------------------------------------- skill adı xəbərdarlığı
local warnGui = Instance.new("ScreenGui")
warnGui.Name = "LegendarySkillWarn"
warnGui.ResetOnSpawn = false
warnGui.DisplayOrder = 31
warnGui.Parent = player:WaitForChild("PlayerGui")
local warnLbl = Instance.new("TextLabel")
warnLbl.AnchorPoint = Vector2.new(0.5, 0)
warnLbl.Position = UDim2.new(0.5, 0, 0, 340)
warnLbl.Size = UDim2.new(0.5, 0, 0, 30)
warnLbl.BackgroundTransparency = 1
warnLbl.Font = Enum.Font.GothamBlack
warnLbl.TextScaled = true
warnLbl.TextColor3 = WARN
warnLbl.TextTransparency = 1
warnLbl.Parent = warnGui
local warnStroke = Instance.new("UIStroke"); warnStroke.Thickness = 2.5; warnStroke.Transparency = 1; warnStroke.Parent = warnLbl
local function showWarn(text: string, rage: boolean)
	warnLbl.Text = "⚠  " .. string.upper(text) .. "  ⚠"
	warnLbl.TextColor3 = rage and RAGE or WARN
	warnLbl.TextTransparency = 0
	warnStroke.Transparency = 0
	task.delay(1.4, function()
		TweenService:Create(warnLbl, TweenInfo.new(0.4), { TextTransparency = 1 }):Play()
		TweenService:Create(warnStroke, TweenInfo.new(0.4), { Transparency = 1 }):Play()
	end)
end

---------------------------------------------------------------- boss görüntüsü
local boss = nil -- { rig, cf, cur = {pose}, action, phase, phaseT }
local BERSERK = Rig.Poses.Berserk
local BONES = {}
for _, b in ipairs(Rig.Bones) do table.insert(BONES, b.name) end

local function destroyBoss()
	if boss then boss.rig:Destroy() end
	boss = nil
end

local function copyPose(p)
	local out = { root = { pos = (p.root and p.root.pos) or V(0, Rig.ROOT_Y, 0), rot = (p.root and p.root.rot) or ZERO } }
	for _, n in ipairs(BONES) do out[n] = p[n] or ZERO end
	return out
end

local function over(base, root, bones)
	local p = copyPose(base)
	if root then
		if root.pos then p.root.pos = root.pos end
		if root.rot then p.root.rot = root.rot end
	end
	for k, v in pairs(bones or {}) do p[k] = v end
	return p
end

local function lerpRigPose(a, b, k: number)
	local out = {
		root = {
			pos = a.root.pos:Lerp(b.root.pos, k),
			rot = a.root.rot:Lerp(b.root.rot, k),
		},
	}
	for _, n in ipairs(BONES) do
		out[n] = a[n]:Lerp(b[n], k)
	end
	return out
end

local function addTremor(p, t: number, amp: number)
	if amp <= 0 then return p end
	p.Chest += V(math.sin(t * 58) * amp, math.cos(t * 47) * amp * 0.6, 0)
	p.Head += V(math.cos(t * 64) * amp * 0.8, math.sin(t * 52) * amp * 0.5, 0)
	p.ShoulderL += V(math.sin(t * 61) * amp * 0.7, 0, math.cos(t * 53) * amp * 0.7)
	p.ShoulderR += V(math.cos(t * 61) * amp * 0.7, 0, math.sin(t * 53) * amp * 0.7)
	return p
end

local P_IDLE = copyPose(BERSERK)
local SCREAM = { Chest = V(18, 0, 0), Head = V(35, 0, 0), ShoulderL = V(-10, 0, -55), ElbowL = V(25, 0, 0), ShoulderR = V(-10, 0, 55), ElbowR = V(25, 0, 0), HipL = V(5, 0, -14), HipR = V(5, 0, 14) }
local KNEEL = { root = { pos = V(0, 3.3, 0.4), rot = V(12, 0, 0) }, Chest = V(-30, 0, 0), Head = V(-12, 0, 0), HipL = V(88, 0, 0), KneeL = V(-88, 0, 0), HipR = V(-8, 0, 0), KneeR = V(-96, 0, 0), ShoulderR = V(42, 0, 10), ElbowR = V(32, 0, 0), ShoulderL = V(18, 0, -14), ElbowL = V(22, 0, 0) }
local LYING = { root = { pos = V(0, 0.95, 0.6), rot = V(88, 0, 0) }, Chest = V(3, 0, 0), Head = V(-6, 25, 0), ShoulderL = V(5, 0, -35), ElbowL = V(25, 0, 0), ShoulderR = V(-5, 0, 30), ElbowR = V(10, 0, 0), HipR = V(25, 0, 5), KneeR = V(-40, 0, 0) }

-- Skill pozaları (dərəcə). Dönmə: Chest / rot Y+ = sola (sağ çiyin önə, sağ əl zərbəsi), Y- = sağa.
-- Ayaqlar yerdə qalan pozalarda omba və diz bucaqları dabanın yerinə görə hesablanıb: root-u dəyişəndə onları da dəyiş.
local ERASER_COIL = over(BERSERK, { pos = V(0, 4.75, 0.6), rot = V(4, -28, 0) }, {
	Chest = V(4, -34, 0), Head = V(0, 55, 0),
	ShoulderR = V(20, 0, 78), ElbowR = V(85, 0, 0), ShoulderL = V(82, 0, -30), ElbowL = V(12, 0, 0),
	HipL = V(28, 0, -15), KneeL = V(-21, 0, 0), HipR = V(17, 0, 14), KneeR = V(-43, 0, 0),
})
local ERASER_FIRE = over(BERSERK, { pos = V(0, 4.6, -0.9), rot = V(-10, 16, 0) }, {
	Chest = V(-14, 28, 0), Head = V(18, -38, 0),
	ShoulderR = V(100, 0, 42), ElbowR = V(4, 0, 0), ShoulderL = V(-38, 0, -28), ElbowL = V(75, 0, 0),
	HipL = V(60, 0, -1), KneeL = V(-55, 0, 0), HipR = V(-25, 0, -3), KneeR = V(-4, 0, 0),
})
local ERASER_HOLD = over(BERSERK, { pos = V(0, 4.75, -0.55), rot = V(-6, 12, 0) }, {
	Chest = V(-6, 22, 0), Head = V(10, -30, 0),
	ShoulderR = V(100, 0, 32), ElbowR = V(14, 0, 0), ShoulderL = V(-28, 0, -28), ElbowL = V(70, 0, 0),
	HipL = V(50, 0, -1), KneeL = V(-43, 0, 0), HipR = V(-24, 0, 0), KneeR = V(-4, 0, 0),
})
local OMEGA_COIL = over(BERSERK, { pos = V(0, 4.5, 0.7), rot = V(2, -18, 0) }, {
	Chest = V(-6, -30, 0), Head = V(4, 44, 0),
	ShoulderR = V(20, 0, -8), ElbowR = V(85, 0, 0), ShoulderL = V(48, 0, 30), ElbowL = V(70, 0, 0),
	HipL = V(45, 0, -13), KneeL = V(-35, 0, 0), HipR = V(26, 0, 14), KneeR = V(-57, 0, 0),
})
local OMEGA_FIRE = over(BERSERK, { pos = V(0, 4.55, -0.95), rot = V(-12, 0, 0) }, {
	Chest = V(-14, 0, 0), Head = V(20, 0, 0),
	ShoulderR = V(108, 0, -14), ElbowR = V(6, 0, 0), ShoulderL = V(108, 0, 14), ElbowL = V(6, 0, 0),
	HipL = V(62, 0, -6), KneeL = V(-60, 0, 0), HipR = V(-21, 0, 6), KneeR = V(-4, 0, 0),
})
local OMEGA_HOLD = over(BERSERK, { pos = V(0, 4.7, -0.55), rot = V(-6, 0, 0) }, {
	Chest = V(-6, 0, 0), Head = V(10, 0, 0),
	ShoulderR = V(98, 0, -12), ElbowR = V(14, 0, 0), ShoulderL = V(98, 0, 12), ElbowL = V(14, 0, 0),
	HipL = V(52, 0, -5), KneeL = V(-48, 0, 0), HipR = V(-22, 0, 6), KneeR = V(-4, 0, 0),
})
local LARIAT_COIL = over(BERSERK, { pos = V(0, 4.3, 0.7), rot = V(-18, -22, 0) }, {
	Chest = V(-14, -34, 0), Head = V(26, 52, 0),
	ShoulderR = V(-20, 0, 70), ElbowR = V(35, 0, 0), ShoulderL = V(55, 0, -10), ElbowL = V(80, 0, 0),
	HipL = V(74, 0, -17), KneeL = V(-47, 0, 0), HipR = V(55, 0, 18), KneeR = V(-67, 0, 0),
})
local LARIAT_DASH = over(BERSERK, { pos = V(0, 5, -0.6), rot = V(-32, -14, 0) }, {
	Chest = V(-8, -22, 0), Head = V(30, 32, 0),
	ShoulderR = V(20, 0, 92), ElbowR = V(6, 0, 0), ShoulderL = V(-35, 0, -20), ElbowL = V(85, 0, 0),
	HipL = V(78, 0, -6), KneeL = V(-70, 0, 0), HipR = V(-22, 0, 6), KneeR = V(-30, 0, 0),
})
local LARIAT_HIT = over(BERSERK, { pos = V(0, 5, -0.8), rot = V(-30, 14, 0) }, {
	Chest = V(-8, 38, 0), Head = V(30, -48, 0),
	ShoulderR = V(62, 0, 74), ElbowR = V(6, 0, 0), ShoulderL = V(-45, 0, -24), ElbowL = V(80, 0, 0),
	HipL = V(66, 0, -6), KneeL = V(-60, 0, 0), HipR = V(-26, 0, 6), KneeR = V(-26, 0, 0),
})
local LARIAT_BRAKE = over(BERSERK, { pos = V(0, 4.35, 0.1), rot = V(4, 22, 0) }, {
	Chest = V(-14, 34, 0), Head = V(10, -50, 0),
	ShoulderR = V(70, 0, 20), ElbowR = V(30, 0, 0), ShoulderL = V(-20, 0, -40), ElbowL = V(50, 0, 0),
	HipL = V(17, 0, -18), KneeL = V(-56, 0, 0), HipR = V(53, 0, 15), KneeR = V(-59, 0, 0),
})
local METEOR_SQUAT = over(BERSERK, { pos = V(0, 4.1, 0.2), rot = V(-12, 0, 0) }, {
	Chest = V(-18, 0, 0), Head = V(24, 0, 0),
	ShoulderR = V(25, 0, 38), ElbowR = V(45, 0, 0), ShoulderL = V(25, 0, -38), ElbowL = V(45, 0, 0),
	HipL = V(70, 0, -25), KneeL = V(-74, 0, 0), HipR = V(67, 0, 25), KneeR = V(-75, 0, 0),
})
local METEOR_HOLD = over(BERSERK, { pos = V(0, 5, 0.15), rot = V(3, 0, 0) }, {
	Chest = V(6, 0, 0), Head = V(14, 0, 0),
	ShoulderR = V(166, 0, 26), ElbowR = V(20, 0, 0), ShoulderL = V(166, 0, -26), ElbowL = V(20, 0, 0),
	HipL = V(16, 0, -14), KneeL = V(-24, 0, 0), HipR = V(14, 0, 14), KneeR = V(-24, 0, 0),
})
local METEOR_THROW = over(BERSERK, { pos = V(0, 4.35, -1), rot = V(-20, 0, 0) }, {
	Chest = V(-26, 0, 0), Head = V(38, 0, 0),
	ShoulderR = V(98, 0, 4), ElbowR = V(6, 0, 0), ShoulderL = V(98, 0, -4), ElbowL = V(6, 0, 0),
	HipL = V(76, 0, -7), KneeL = V(-69, 0, 0), HipR = V(-13, 0, 6), KneeR = V(-4, 0, 0),
})
local CRUSH_SQUAT = over(BERSERK, { pos = V(0, 3.7, 0.3), rot = V(-16, 0, 0) }, {
	Chest = V(-24, 0, 0), Head = V(34, 0, 0),
	ShoulderR = V(-40, 0, 28), ElbowR = V(35, 0, 0), ShoulderL = V(-40, 0, -28), ElbowL = V(35, 0, 0),
	HipL = V(89, 0, -38), KneeL = V(-88, 0, 0), HipR = V(87, 0, 38), KneeR = V(-89, 0, 0),
})
local CRUSH_APEX = over(BERSERK, { pos = V(0, 16.4, 0), rot = V(4, 0, 0) }, {
	Chest = V(12, 0, 0), Head = V(-14, 0, 0),
	ShoulderR = V(168, 0, -6), ElbowR = V(35, 0, 0), ShoulderL = V(168, 0, 6), ElbowL = V(35, 0, 0),
	HipL = V(70, 0, -8), KneeL = V(-105, 0, 0), HipR = V(30, 0, 8), KneeR = V(-95, 0, 0),
})
local CRUSH_DIVE = over(BERSERK, { pos = V(0, 8.2, -0.3), rot = V(-34, 0, 0) }, {
	Chest = V(-12, 0, 0), Head = V(30, 0, 0),
	ShoulderR = V(150, 0, -4), ElbowR = V(10, 0, 0), ShoulderL = V(150, 0, 4), ElbowL = V(10, 0, 0),
	HipL = V(40, 0, -8), KneeL = V(-60, 0, 0), HipR = V(-8, 0, 8), KneeR = V(-40, 0, 0),
})
local CRUSH_SLAM = over(BERSERK, { pos = V(0, 3.5, -0.2), rot = V(-30, 0, 0) }, {
	Chest = V(-32, 0, 0), Head = V(44, 0, 0),
	ShoulderR = V(66, 0, -8), ElbowR = V(4, 0, 0), ShoulderL = V(66, 0, 8), ElbowL = V(4, 0, 0),
	HipL = V(115, 0, -32), KneeL = V(-93, 0, 0), HipR = V(54, 0, 22), KneeR = V(-78, 0, 0),
})
local ROAR_STAND = over(BERSERK, { pos = V(0, 4.75, 0), rot = V(2, 0, 0) }, {
	Chest = V(10, 0, 0), Head = V(18, 0, 0),
	ShoulderR = V(-8, 0, 58), ElbowR = V(62, 0, 0), ShoulderL = V(-8, 0, -58), ElbowL = V(62, 0, 0),
	HipL = V(29, 0, -16), KneeL = V(-44, 0, 0), HipR = V(27, 0, 16), KneeR = V(-44, 0, 0),
})
local ROAR_CURL = over(BERSERK, { pos = V(0, 4.15, 0.1), rot = V(-14, 0, 0) }, {
	Chest = V(-26, 0, 0), Head = V(8, 0, 0),
	ShoulderR = V(48, 0, -34), ElbowR = V(95, 0, 0), ShoulderL = V(48, 0, 34), ElbowL = V(95, 0, 0),
	HipL = V(69, 0, -24), KneeL = V(-73, 0, 0), HipR = V(66, 0, 24), KneeR = V(-73, 0, 0),
})
local ROAR_BURST = over(BERSERK, { pos = V(0, 4.75, -0.1), rot = V(4, 0, 0) }, {
	Chest = V(12, 0, 0), Head = V(20, 0, 0),
	ShoulderR = V(-22, 0, 72), ElbowR = V(40, 0, 0), ShoulderL = V(-22, 0, -72), ElbowL = V(40, 0, 0),
	HipL = V(26, 0, -16), KneeL = V(-44, 0, 0), HipR = V(23, 0, 16), KneeR = V(-44, 0, 0),
})
local NOVA_PULSE = over(BERSERK, { pos = V(0, 4.45, 0), rot = V(-6, 0, 0) }, {
	Chest = V(-8, 0, 0), Head = V(14, 0, 0),
	ShoulderR = V(10, 0, 48), ElbowR = V(75, 0, 0), ShoulderL = V(10, 0, -48), ElbowL = V(75, 0, 0),
	HipL = V(49, 0, -19), KneeL = V(-60, 0, 0), HipR = V(46, 0, 19), KneeR = V(-60, 0, 0),
})
local DOME_CURL = over(BERSERK, { pos = V(0, 7.6, 0), rot = V(-10, 0, 0) }, {
	Chest = V(-28, 0, 0), Head = V(-4, 0, 0),
	ShoulderR = V(52, 0, -36), ElbowR = V(100, 0, 0), ShoulderL = V(52, 0, 36), ElbowL = V(100, 0, 0),
	HipL = V(72, 0, -6), KneeL = V(-100, 0, 0), HipR = V(48, 0, 6), KneeR = V(-95, 0, 0),
})
local DOME_BURST = over(BERSERK, { pos = V(0, 8, 0), rot = V(5, 0, 0) }, {
	Chest = V(14, 0, 0), Head = V(20, 0, 0),
	ShoulderR = V(-14, 0, 92), ElbowR = V(14, 0, 0), ShoulderL = V(-14, 0, -92), ElbowL = V(14, 0, 0),
	HipL = V(28, 0, -6), KneeL = V(-62, 0, 0), HipR = V(-12, 0, 6), KneeR = V(-38, 0, 0),
})
local DOME_PULSE = over(BERSERK, { pos = V(0, 7.8, 0), rot = V(-2, 0, 0) }, {
	Chest = V(-6, 0, 0), Head = V(12, 0, 0),
	ShoulderR = V(20, 0, 62), ElbowR = V(55, 0, 0), ShoulderL = V(20, 0, -62), ElbowL = V(55, 0, 0),
	HipL = V(45, 0, -6), KneeL = V(-80, 0, 0), HipR = V(5, 0, 6), KneeR = V(-55, 0, 0),
})
local SHOT_R = over(BERSERK, { pos = V(0, 4.6, -0.5), rot = V(-8, 8, 0) }, {
	Chest = V(-10, 24, 0), Head = V(16, -28, 0),
	ShoulderR = V(98, 0, 28), ElbowR = V(4, 0, 0), ShoulderL = V(62, 0, -6), ElbowL = V(62, 0, 0),
	HipL = V(58, 0, -2), KneeL = V(-51, 0, 0), HipR = V(-21, 0, 2), KneeR = V(-4, 0, 0),
})
local SHOT_L = over(BERSERK, { pos = V(0, 4.6, -0.5), rot = V(-8, -8, 0) }, {
	Chest = V(-10, -24, 0), Head = V(16, 28, 0),
	ShoulderR = V(62, 0, 6), ElbowR = V(62, 0, 0), ShoulderL = V(98, 0, -28), ElbowL = V(4, 0, 0),
	HipL = V(57, 0, -8), KneeL = V(-54, 0, 0), HipR = V(-11, 0, 10), KneeR = V(-12, 0, 0),
})
local RAIN_UP = over(BERSERK, { pos = V(0, 6.6, 0), rot = V(3, 0, 0) }, {
	Chest = V(9, 0, 0), Head = V(16, 0, 0),
	ShoulderR = V(150, 0, 38), ElbowR = V(10, 0, 0), ShoulderL = V(150, 0, -38), ElbowL = V(10, 0, 0),
	HipL = V(28, 0, -6), KneeL = V(-62, 0, 0), HipR = V(-12, 0, 6), KneeR = V(-38, 0, 0),
})
local RAIN_PULL = over(BERSERK, { pos = V(0, 6.3, 0), rot = V(-3, 0, 0) }, {
	Chest = V(-4, 0, 0), Head = V(18, 0, 0),
	ShoulderR = V(100, 0, 58), ElbowR = V(58, 0, 0), ShoulderL = V(100, 0, -58), ElbowL = V(58, 0, 0),
	HipL = V(42, 0, -6), KneeL = V(-76, 0, 0), HipR = V(0, 0, 6), KneeR = V(-50, 0, 0),
})
local BLINK_RAISE = over(BERSERK, { pos = V(0, 5.9, 0.2), rot = V(4, 0, 0) }, {
	Chest = V(10, 0, 0), Head = V(-10, 0, 0),
	ShoulderR = V(166, 0, -8), ElbowR = V(35, 0, 0), ShoulderL = V(166, 0, 8), ElbowL = V(35, 0, 0),
	HipL = V(28, 0, -6), KneeL = V(-62, 0, 0), HipR = V(-12, 0, 6), KneeR = V(-38, 0, 0),
})
local BLINK_SLAM = over(BERSERK, { pos = V(0, 3.6, -0.6), rot = V(-28, 0, 0) }, {
	Chest = V(-28, 0, 0), Head = V(40, 0, 0),
	ShoulderR = V(74, 0, -8), ElbowR = V(4, 0, 0), ShoulderL = V(74, 0, 8), ElbowL = V(4, 0, 0),
	HipL = V(110, 0, -12), KneeL = V(-93, 0, 0), HipR = V(37, 0, 10), KneeR = V(-67, 0, 0),
})
local BLINK_R_COIL = over(BERSERK, { pos = V(0, 5.6, 0.3), rot = V(0, -20, 0) }, {
	Chest = V(6, -36, 0), Head = V(-6, 54, 0),
	ShoulderR = V(110, 0, 60), ElbowR = V(85, 0, 0), ShoulderL = V(60, 0, -10), ElbowL = V(25, 0, 0),
	HipL = V(28, 0, -6), KneeL = V(-62, 0, 0), HipR = V(-12, 0, 6), KneeR = V(-38, 0, 0),
})
local BLINK_R = over(BERSERK, { pos = V(0, 3.9, -0.9), rot = V(-24, 18, 0) }, {
	Chest = V(-24, 32, 0), Head = V(36, -40, 0),
	ShoulderR = V(84, 0, 30), ElbowR = V(4, 0, 0), ShoulderL = V(-40, 0, -30), ElbowL = V(70, 0, 0),
	HipL = V(97, 0, -1), KneeL = V(-84, 0, 0), HipR = V(9, 0, -5), KneeR = V(-37, 0, 0),
})
local BLINK_L_COIL = over(BERSERK, { pos = V(0, 5.6, 0.3), rot = V(0, 20, 0) }, {
	Chest = V(6, 36, 0), Head = V(-6, -54, 0),
	ShoulderR = V(60, 0, 10), ElbowR = V(25, 0, 0), ShoulderL = V(110, 0, -60), ElbowL = V(85, 0, 0),
	HipL = V(-12, 0, -6), KneeL = V(-38, 0, 0), HipR = V(28, 0, 6), KneeR = V(-62, 0, 0),
})
local BLINK_L = over(BERSERK, { pos = V(0, 3.9, -0.9), rot = V(-24, -18, 0) }, {
	Chest = V(-24, -32, 0), Head = V(36, 40, 0),
	ShoulderR = V(-40, 0, 30), ElbowR = V(70, 0, 0), ShoulderL = V(84, 0, -30), ElbowL = V(4, 0, 0),
	HipL = V(9, 0, 5), KneeL = V(-37, 0, 0), HipR = V(97, 0, 1), KneeR = V(-84, 0, 0),
})
local SWEEP_COIL = over(BERSERK, { pos = V(0, 4.4, 0.2), rot = V(-4, 45, 0) }, {
	Chest = V(-8, 38, 0), Head = V(4, -70, 0),
	ShoulderR = V(60, 0, -20), ElbowR = V(70, 0, 0), ShoulderL = V(-30, 0, -30), ElbowL = V(60, 0, 0),
	HipL = V(62, 0, -6), KneeL = V(-57, 0, 0), HipR = V(27, 0, 11), KneeR = V(-60, 0, 0),
})
local SWEEP_FIRE = over(BERSERK, { pos = V(0, 4.75, 0), rot = V(-4, 0, 0) }, {
	Chest = V(-6, 12, 0), Head = V(8, -8, 0),
	ShoulderR = V(94, 0, 14), ElbowR = V(4, 0, 0), ShoulderL = V(-10, 0, -72), ElbowL = V(20, 0, 0),
	HipL = V(35, 0, -16), KneeL = V(-44, 0, 0), HipR = V(33, 0, 16), KneeR = V(-44, 0, 0),
})
local STORM_R = over(BERSERK, { pos = V(0, 4.7, 0), rot = V(-4, 10, 0) }, {
	Chest = V(-6, 26, 0), Head = V(16, -28, 0),
	ShoulderR = V(92, 0, 30), ElbowR = V(6, 0, 0), ShoulderL = V(162, 0, -22), ElbowL = V(25, 0, 0),
	HipL = V(41, 0, -16), KneeL = V(-47, 0, 0), HipR = V(30, 0, 16), KneeR = V(-47, 0, 0),
})
local STORM_L = over(BERSERK, { pos = V(0, 4.7, 0), rot = V(-4, -10, 0) }, {
	Chest = V(-6, -26, 0), Head = V(16, 28, 0),
	ShoulderR = V(162, 0, 22), ElbowR = V(25, 0, 0), ShoulderL = V(92, 0, -30), ElbowL = V(6, 0, 0),
	HipL = V(33, 0, -16), KneeL = V(-47, 0, 0), HipR = V(39, 0, 16), KneeR = V(-47, 0, 0),
})
local GIGA_HOLD = over(BERSERK, { pos = V(0, 6.5, 0.2), rot = V(2, -14, 0) }, {
	Chest = V(8, -20, -4), Head = V(8, 30, 0),
	ShoulderR = V(172, 0, 6), ElbowR = V(8, 0, 0), ShoulderL = V(-18, 0, -36), ElbowL = V(75, 0, 0),
	HipL = V(28, 0, -6), KneeL = V(-62, 0, 0), HipR = V(-12, 0, 6), KneeR = V(-38, 0, 0),
})
local GIGA_THROW = over(BERSERK, { pos = V(0, 4.35, -1), rot = V(-16, 16, 0) }, {
	Chest = V(-24, 34, 0), Head = V(34, -42, 0),
	ShoulderR = V(104, 0, 34), ElbowR = V(4, 0, 0), ShoulderL = V(-45, 0, -28), ElbowL = V(60, 0, 0),
	HipL = V(74, 0, -2), KneeL = V(-68, 0, 0), HipR = V(-20, 0, -4), KneeR = V(-4, 0, 0),
})
local CROSS_CHARGE = over(BERSERK, { pos = V(0, 7.4, 0), rot = V(-4, 0, 0) }, {
	Chest = V(-14, 0, 0), Head = V(-14, 0, 0),
	ShoulderR = V(62, 0, -42), ElbowR = V(105, 0, 0), ShoulderL = V(62, 0, 42), ElbowL = V(105, 0, 0),
	HipL = V(30, 0, -3), KneeL = V(-60, 0, 0), HipR = V(12, 0, 3), KneeR = V(-50, 0, 0),
})
local CROSS_RELEASE = over(BERSERK, { pos = V(0, 8.2, 0), rot = V(2, 0, 0) }, {
	Chest = V(8, 0, 0), Head = V(10, 0, 0),
	ShoulderR = V(4, 0, 91), ElbowR = V(2, 0, 0), ShoulderL = V(4, 0, -91), ElbowL = V(2, 0, 0),
	HipL = V(4, 0, -3), KneeL = V(-10, 0, 0), HipR = V(-4, 0, 3), KneeR = V(-16, 0, 0),
})
local PILLAR_R = over(BERSERK, { pos = V(0, 3.7, -0.4), rot = V(-22, 12, 0) }, {
	Chest = V(-26, 30, 0), Head = V(36, -34, 0),
	ShoulderR = V(72, 0, 18), ElbowR = V(4, 0, 0), ShoulderL = V(150, 0, -30), ElbowL = V(55, 0, 0),
	HipL = V(92, 0, -39), KneeL = V(-89, 0, 0), HipR = V(73, 0, 31), KneeR = V(-88, 0, 0),
})
local PILLAR_L = over(BERSERK, { pos = V(0, 3.7, -0.4), rot = V(-22, -12, 0) }, {
	Chest = V(-26, -30, 0), Head = V(36, 34, 0),
	ShoulderR = V(150, 0, 30), ElbowR = V(55, 0, 0), ShoulderL = V(72, 0, -18), ElbowL = V(4, 0, 0),
	HipL = V(77, 0, -34), KneeL = V(-88, 0, 0), HipR = V(89, 0, 40), KneeR = V(-88, 0, 0),
})

-- skill animasiyası: (u = başlanğıcdan saniyə, w = windup) -> poza, ağız, snapSpeed?
local ACTION = {}
-- Zərbənin quruluşu: çəkil (coil) -> bir az da dərinə çök (gərginlik) -> təmas düz w anında -> ardını ver -> qayıt.
local HOLD = 0.12 -- təkanın müddəti
local function deeper(coil, hit, k: number) return lerpRigPose(coil, hit, -k) end -- hədəfin əks tərəfinə
local function strike(u: number, w: number, total: number, coil, hit, hold, holdT: number, coilAt: number?)
	return evalKeys({
		{ time = 0, pose = P_IDLE, mouth = 0.1 },
		{ time = w * (coilAt or 0.5), pose = coil, ease = "outCubic", mouth = 0.45 },
		{ time = w - HOLD, pose = deeper(coil, hit, 0.08), ease = "smooth", mouth = 0.6 },
		{ time = w - 0.01, pose = hit, ease = "inQuad", mouth = 1.0 },
		{ time = w + holdT, pose = hold, ease = "outCubic", mouth = 0.9 },
		{ time = total, pose = P_IDLE, ease = "smooth", mouth = 0.1 },
	}, u, lerpRigPose)
end
local function snapSpeed(u: number, w: number): number
	return (u >= w - HOLD - 0.02 and u <= w + 0.15) and 44 or 18
end
-- iki poza arasında növbə: hər tərəf beat saniyə, ortada qısa keçid (0 = a, 1 = b)
local function swap(u: number, beat: number): number
	return 0.5 - 0.5 * math.clamp(math.cos(u * math.pi / beat) * 1.8, -1, 1)
end

ACTION.EraserCannon = function(u, w)
	local total = w + 0.65
	if u >= total then return nil end
	local p, m = strike(u, w, total, ERASER_COIL, ERASER_FIRE, ERASER_HOLD, 0.34)
	return p, m, snapSpeed(u, w)
end

ACTION.OmegaBlaster = function(u, w)
	local total = w + 1.0
	if u >= total then return nil end
	local p, m = strike(u, w, total, OMEGA_COIL, OMEGA_FIRE, OMEGA_HOLD, 0.72)
	if u > w * 0.5 and u < w + 0.7 then addTremor(p, u, 0.9) end
	return p, m, snapSpeed(u, w)
end

ACTION.LariatRush = function(u, w)
	local total = w + 0.75
	if u >= total then return nil end
	local p, m = evalKeys({
		{ time = 0, pose = P_IDLE, mouth = 0.15 },
		{ time = w * 0.5, pose = LARIAT_COIL, ease = "outCubic", mouth = 0.5 },
		{ time = w - HOLD, pose = deeper(LARIAT_COIL, LARIAT_DASH, 0.08), ease = "smooth", mouth = 0.6 },
		{ time = w, pose = LARIAT_DASH, ease = "inQuad", mouth = 1.0 },
		{ time = w + 0.16, pose = LARIAT_DASH, ease = "linear", mouth = 1.0 },
		{ time = w + 0.36, pose = LARIAT_HIT, ease = "inOutCubic", mouth = 1.0 },
		{ time = w + 0.54, pose = LARIAT_BRAKE, ease = "outCubic", mouth = 0.5 },
		{ time = total, pose = P_IDLE, ease = "smooth", mouth = 0.1 },
	}, u, lerpRigPose)
	return p, m, (u >= w - HOLD) and 34 or 18
end

ACTION.GiganticMeteor = function(u, w)
	local total = w + 0.85
	if u >= total then return nil end
	local p, m = evalKeys({
		{ time = 0, pose = P_IDLE, mouth = 0.15 },
		{ time = w * 0.2, pose = METEOR_SQUAT, ease = "outCubic", mouth = 0.4 },
		{ time = w * 0.5, pose = METEOR_HOLD, ease = "smooth", mouth = 0.8 },
		{ time = w - HOLD, pose = deeper(METEOR_HOLD, METEOR_THROW, 0.08), ease = "smooth", mouth = 0.9 },
		{ time = w - 0.01, pose = METEOR_THROW, ease = "inQuad", mouth = 1.0 },
		{ time = w + 0.48, pose = deeper(METEOR_THROW, METEOR_HOLD, 0.04), ease = "outCubic", mouth = 0.85 },
		{ time = total, pose = P_IDLE, ease = "smooth", mouth = 0.1 },
	}, u, lerpRigPose)
	if u > w * 0.45 and u < w - HOLD then addTremor(p, u, 0.9) end
	return p, m, snapSpeed(u, w)
end

ACTION.PlanetCrusher = function(u, w)
	local ring = w + C.Skills.PlanetCrusher.ringDelay
	local total = ring + 0.75
	if u >= total then return nil end
	local p, m = evalKeys({
		{ time = 0, pose = P_IDLE, mouth = 0.15 },
		{ time = w * 0.22, pose = CRUSH_SQUAT, ease = "outCubic", mouth = 0.45 },
		{ time = w * 0.6, pose = CRUSH_APEX, ease = "outCubic", mouth = 0.85 },
		{ time = w * 0.72, pose = CRUSH_APEX, ease = "linear", mouth = 0.9 },
		{ time = w * 0.9, pose = CRUSH_DIVE, ease = "inQuad", mouth = 1.0 },
		{ time = w - 0.01, pose = CRUSH_SLAM, ease = "linear", mouth = 1.0 },
		{ time = ring - 0.14, pose = CRUSH_SLAM, ease = "linear", mouth = 0.7 },
		{ time = ring + 0.02, pose = ROAR_STAND, ease = "outCubic", mouth = 1.0 },
		{ time = ring + 0.4, pose = ROAR_STAND, ease = "linear", mouth = 1.0 },
		{ time = total, pose = P_IDLE, ease = "smooth", mouth = 0.1 },
	}, u, lerpRigPose)
	return p, m, (u >= w * 0.72 and u <= w + 0.15) and 48 or 24
end

-- növbəli atış: hər qol 2 mərmi dayanır, atan çiyin önə gedir
ACTION.BlasterBarrage = function(u, w)
	local sk = C.Skills.BlasterBarrage
	local fireEnd = w + sk.count * sk.stagger
	local total = fireEnd + 0.35
	if u >= total then return nil end
	if u < w then
		local p, m = evalKeys({
			{ time = 0, pose = P_IDLE, mouth = 0.2 },
			{ time = w * 0.55, pose = OMEGA_COIL, ease = "outCubic", mouth = 0.5 },
			{ time = w - HOLD, pose = deeper(OMEGA_COIL, SHOT_R, 0.08), ease = "smooth", mouth = 0.6 },
			{ time = w, pose = SHOT_R, ease = "inQuad", mouth = 1.0 },
		}, u, lerpRigPose)
		return p, m, snapSpeed(u, w)
	elseif u < fireEnd then
		return lerpRigPose(SHOT_R, SHOT_L, swap(u - w, sk.stagger * 2)), 0.9, 30
	end
	local k = Ease.smooth((u - fireEnd) / 0.35)
	return lerpRigPose(SHOT_R, P_IDLE, k), 0.4 * (1 - k), 18
end

-- havada asılı qalır, iki əli birgə göyə itələyir (hər 0.5 s bir dalğa)
ACTION.EraserRain = function(u, w)
	local sk = C.Skills.EraserRain
	local fireEnd = w + sk.count * sk.stagger + 0.25
	local total = fireEnd + 0.45
	if u >= total then return nil end
	if u < w then
		local p, m = evalKeys({
			{ time = 0, pose = P_IDLE, mouth = 0.2 },
			{ time = w * 0.45, pose = ROAR_CURL, ease = "outCubic", mouth = 0.5 },
			{ time = w - HOLD, pose = RAIN_PULL, ease = "smooth", mouth = 0.7 },
			{ time = w, pose = RAIN_UP, ease = "inQuad", mouth = 1.0 },
		}, u, lerpRigPose)
		return p, m, snapSpeed(u, w)
	elseif u < fireEnd then
		local beat = 0.5
		local p = evalKeys({
			{ time = 0, pose = RAIN_UP },
			{ time = beat * 0.35, pose = RAIN_UP, ease = "linear" },
			{ time = beat * 0.75, pose = RAIN_PULL, ease = "smooth" },
			{ time = beat, pose = RAIN_UP, ease = "inQuad" },
		}, (u - w) % beat, lerpRigPose)
		return p, 1.0, 26
	end
	local k = Ease.smooth((u - fireEnd) / 0.45)
	return lerpRigPose(RAIN_UP, P_IDLE, k), 1.0 - 0.9 * k, 18
end

ACTION.GiganticRoar = function(u, w)
	local total = w + 1.45
	if u >= total then return nil end
	local p, m = strike(u, w, total, ROAR_CURL, ROAR_BURST, ROAR_STAND, 1.05)
	if u > w and u < w + 1.05 then addTremor(p, u, 1.4) end
	return p, m, snapSpeed(u, w)
end

-- hər teleportda başqa zərbə: iki yumruq yuxarıdan, sağ, sol
local BLINK_HITS = { { BLINK_RAISE, BLINK_SLAM }, { BLINK_R_COIL, BLINK_R }, { BLINK_L_COIL, BLINK_L } }
ACTION.BlinkAssault = function(u, w)
	local sk = C.Skills.BlinkAssault
	local st = sk.stagger
	local last = w + (sk.count - 1) * st
	local total = w + sk.count * st + 0.35
	if u >= total then return nil end
	if u < w then
		local p, m = evalKeys({
			{ time = 0, pose = P_IDLE, mouth = 0.2 },
			{ time = w * 0.35, pose = CRUSH_SQUAT, ease = "outCubic", mouth = 0.4 },
			{ time = w - HOLD, pose = BLINK_RAISE, ease = "smooth", mouth = 0.8 },
			{ time = w, pose = BLINK_SLAM, ease = "inQuad", mouth = 1.0 },
		}, u, lerpRigPose)
		return p, m, snapSpeed(u, w)
	elseif u >= last then
		local hit = BLINK_HITS[(sk.count - 1) % #BLINK_HITS + 1][2]
		local p, m = evalKeys({
			{ time = last, pose = hit, mouth = 1.0 },
			{ time = last + 0.25, pose = hit, ease = "linear", mouth = 0.6 },
			{ time = total, pose = P_IDLE, ease = "smooth", mouth = 0.1 },
		}, u, lerpRigPose)
		return p, m, 30
	end
	local i = math.floor((u - w) / st)
	local hit, nxt = BLINK_HITS[i % #BLINK_HITS + 1], BLINK_HITS[(i + 1) % #BLINK_HITS + 1]
	local p, m = evalKeys({
		{ time = 0, pose = hit[2], mouth = 1.0 },
		{ time = st * 0.3, pose = hit[2], ease = "linear", mouth = 0.9 },
		{ time = st * 0.7, pose = nxt[1], ease = "smooth", mouth = 0.6 },
		{ time = st, pose = nxt[2], ease = "inQuad", mouth = 1.0 },
	}, (u - w) % st, lerpRigPose)
	return p, m, 44
end

-- hər halqa üçün bir partlayış: açıl -> yarımçıq yığıl -> yenə açıl
local function rings(u: number, w: number, sk, curl, burst, pulse)
	local n = #sk.rings
	local last = w + (n - 1) * sk.ringDelay
	local holdEnd = w + n * sk.ringDelay + 0.25
	local total = holdEnd + 0.45
	if u >= total then return nil end
	if u >= w and u < last then
		local d = sk.ringDelay
		local p = evalKeys({
			{ time = 0, pose = burst },
			{ time = d * 0.35, pose = burst, ease = "linear" },
			{ time = d - 0.09, pose = pulse, ease = "smooth" },
			{ time = d, pose = burst, ease = "inQuad" },
		}, (u - w) % d, lerpRigPose)
		return p, 1.0, 34
	end
	local p, m = evalKeys({
		{ time = 0, pose = P_IDLE, mouth = 0.15 },
		{ time = w * 0.5, pose = curl, ease = "outCubic", mouth = 0.3 },
		{ time = w - HOLD, pose = deeper(curl, burst, 0.08), ease = "smooth", mouth = 0.4 },
		{ time = w - 0.01, pose = burst, ease = "inQuad", mouth = 1.0 },
		{ time = holdEnd, pose = burst, ease = "linear", mouth = 1.0 },
		{ time = total, pose = P_IDLE, ease = "smooth", mouth = 0.1 },
	}, u, lerpRigPose)
	if (u > w * 0.45 and u < w - HOLD) or (u > last and u < holdEnd) then addTremor(p, u, 1.2) end
	return p, m, snapSpeed(u, w)
end

ACTION.GreenNova = function(u, w)
	return rings(u, w, C.Skills.GreenNova, ROAR_CURL, ROAR_BURST, NOVA_PULSE)
end

-- şüalar hədəfdən sağa doğru açılır (hər 0.06 s biri): qol hər şüanın üstünə baxır
ACTION.OmegaSweep = function(u, w)
	local sk = C.Skills.OmegaSweep
	local sweepT = sk.beams * 0.06
	local total = w + 1.05
	if u >= total then return nil end
	if u < w then
		local p, m = evalKeys({
			{ time = 0, pose = P_IDLE, mouth = 0.2 },
			{ time = w * 0.5, pose = SWEEP_COIL, ease = "outCubic", mouth = 0.4 },
			{ time = w - HOLD, pose = deeper(SWEEP_COIL, SWEEP_FIRE, 0.08), ease = "smooth", mouth = 0.6 },
			{ time = w, pose = SWEEP_FIRE, ease = "inQuad", mouth = 1.0 },
		}, u, lerpRigPose)
		return p, m, snapSpeed(u, w)
	end
	local k = Ease.smooth(clamp01((u - w - sweepT - 0.12) / (total - w - sweepT - 0.12)))
	local p = lerpRigPose(SWEEP_FIRE, P_IDLE, k)
	p.root.rot += V(0, -360 * clamp01((u - w) / sweepT), 0)
	return p, 1.0 - 0.9 * k, u < w + sweepT and 44 or 20
end

ACTION.MeteorStorm = function(u, w)
	local sk = C.Skills.MeteorStorm
	local endT = w + sk.count * sk.stagger
	local total = endT + 0.4
	if u >= total then return nil end
	if u < w then
		local p, m = evalKeys({
			{ time = 0, pose = P_IDLE, mouth = 0.2 },
			{ time = w * 0.3, pose = METEOR_SQUAT, ease = "outCubic", mouth = 0.5 },
			{ time = w * 0.75, pose = METEOR_HOLD, ease = "smooth", mouth = 1.0 },
			{ time = w - HOLD, pose = deeper(METEOR_HOLD, STORM_R, 0.08), ease = "smooth", mouth = 1.0 },
			{ time = w, pose = STORM_R, ease = "inQuad", mouth = 1.0 },
		}, u, lerpRigPose)
		return p, m, snapSpeed(u, w)
	elseif u < endT then
		return lerpRigPose(STORM_R, STORM_L, swap(u - w, sk.stagger * 4)), 1.0, 26
	end
	local k = Ease.smooth((u - endT) / 0.4)
	return lerpRigPose(STORM_L, P_IDLE, k), 1.0 - 0.9 * k, 18
end

-- PHASE 2 skill animasiyaları
ACTION.GigaEraser = function(u, w)
	local total = w + 1.05
	if u >= total then return nil end
	local p, m = evalKeys({
		{ time = 0, pose = P_IDLE, mouth = 0.2 },
		{ time = w * 0.2, pose = METEOR_SQUAT, ease = "outCubic", mouth = 0.5 },
		{ time = w * 0.5, pose = GIGA_HOLD, ease = "smooth", mouth = 0.85 },
		{ time = w - HOLD, pose = deeper(GIGA_HOLD, GIGA_THROW, 0.1), ease = "smooth", mouth = 0.95 },
		{ time = w - 0.01, pose = GIGA_THROW, ease = "inQuad", mouth = 1.0 },
		{ time = w + 0.65, pose = deeper(GIGA_THROW, GIGA_HOLD, 0.04), ease = "outCubic", mouth = 1.0 },
		{ time = total, pose = P_IDLE, ease = "smooth", mouth = 0.1 },
	}, u, lerpRigPose)
	if u > w * 0.5 and u < w - HOLD then addTremor(p, u, 1.0) end
	return p, m, snapSpeed(u, w)
end

ACTION.CosmicCross = function(u, w)
	local holdEnd = w + C.Skills.CosmicCross.ringDelay + 0.35
	local total = holdEnd + 0.45
	if u >= total then return nil end
	local p, m = strike(u, w, total, CROSS_CHARGE, CROSS_RELEASE, CROSS_RELEASE, holdEnd - w)
	if u > w * 0.5 and u < holdEnd then addTremor(p, u, 0.8) end
	return p, m, snapSpeed(u, w)
end

ACTION.KiDomeBurst = function(u, w)
	return rings(u, w, C.Skills.KiDomeBurst, DOME_CURL, DOME_BURST, DOME_PULSE)
end

-- yumruqlar növbə ilə yerə: hər zərbə 2 sütun
ACTION.PillarBarrage = function(u, w)
	local sk = C.Skills.PillarBarrage
	local endT = w + sk.count * sk.stagger
	local total = endT + 0.4
	if u >= total then return nil end
	if u < w then
		local p, m = evalKeys({
			{ time = 0, pose = P_IDLE, mouth = 0.2 },
			{ time = w * 0.3, pose = CRUSH_SQUAT, ease = "outCubic", mouth = 0.4 },
			{ time = w * 0.8, pose = BLINK_R_COIL, ease = "smooth", mouth = 0.8 },
			{ time = w - HOLD, pose = deeper(BLINK_R_COIL, PILLAR_R, 0.08), ease = "smooth", mouth = 0.8 },
			{ time = w, pose = PILLAR_R, ease = "inQuad", mouth = 1.0 },
		}, u, lerpRigPose)
		return p, m, snapSpeed(u, w)
	elseif u < endT then
		return lerpRigPose(PILLAR_R, PILLAR_L, swap(u - w, sk.stagger * 2)), 1.0, 36
	end
	local k = Ease.smooth((u - endT) / 0.4)
	return lerpRigPose(PILLAR_R, P_IDLE, k), 0.7 * (1 - k), 18
end

local function targetPose(t: number)
	local p, mouth, speed = nil, 0.08, 16
	if boss.phase == "Transform" then
		-- cutscene-i skip edənlər üçün: diz üstə nərə çəkir, aura çaxır (Phase 2 başlayana qədər)
		local u = os.clock() - boss.phaseT
		p = over(BERSERK, KNEEL.root, KNEEL)
		if u > 1.2 then
			p = over(BERSERK, { pos = V(0, 3.5, 0.4), rot = V(4, 0, 0) }, {
				Chest = V(16, 0, 0), Head = V(38, 0, 0), HipL = V(88, 0, 0), KneeL = V(-88, 0, 0), HipR = V(-8, 0, 0), KneeR = V(-96, 0, 0),
				ShoulderL = V(-10, 0, -55), ElbowL = V(30, 0, 0), ShoulderR = V(-10, 0, 55), ElbowR = V(30, 0, 0),
			})
		end
		mouth = u > 1.2 and 1 or 0.3
	elseif boss.phase == "Defeated" then
		local u = os.clock() - boss.phaseT
		if u < 1.5 then
			p = over(BERSERK, KNEEL.root, KNEEL)
		else
			p = over(BERSERK, LYING.root, LYING)
		end
		mouth = 0.3
	elseif boss.phase == "Escaped" then
		local u = os.clock() - boss.phaseT
		p = over(BERSERK, { pos = V(0, 5.3 + math.max(0, u - 1) ^ 2 * 12, 0) }, { Head = V(25, 0, 0), Chest = V(10, 0, 0), ShoulderL = V(-20, 0, -30), ShoulderR = V(-20, 0, 30) })
		mouth = 0.5
	elseif boss.dash or (boss.dashEnd and not boss.action and os.clock() - boss.dashEnd < 0.18) then
		-- dash pozası: irəli əyilib, qollar arxada, ayaqlar uçuşda; bitəndə qısa "frenləmə"
		if boss.dash then
			p = over(BERSERK, { pos = V(0, 5.6, 0), rot = V(-28, 0, 0) }, {
				Chest = V(-25, 0, 0), Head = V(20, 0, 0),
				ShoulderL = V(-55, 0, -25), ElbowL = V(20, 0, 0), ShoulderR = V(-55, 0, 25), ElbowR = V(20, 0, 0),
				HipL = V(-30, 0, -8), KneeL = V(-70, 0, 0), HipR = V(25, 0, 8), KneeR = V(-40, 0, 0),
			})
		else
			p = over(BERSERK, { pos = V(0, 4.6, 0), rot = V(10, 0, 0) }, {
				Chest = V(-30, 0, 0), ShoulderL = V(30, 0, -40), ElbowL = V(40, 0, 0), ShoulderR = V(30, 0, 40), ElbowR = V(40, 0, 0),
				HipL = V(45, 0, -20), KneeL = V(-60, 0, 0), HipR = V(-10, 0, 20), KneeR = V(-50, 0, 0),
			})
		end
		mouth = 0.7
		speed = 32
		if boss.action then
			local fn = ACTION[boss.action.name]
			if fn and not fn(now() - boss.action.start, boss.action.windup) then boss.action = nil end
		end
	elseif boss.action then
		local a = boss.action
		local fn = ACTION[a.name]
		if fn then
			local sp
			p, mouth, sp = fn(now() - a.start, a.windup)
			speed = sp or 22
		end
		if not p then boss.action = nil end
	end
	p = p or copyPose(BERSERK)
	-- nəfəs + rage titrəməsi
	local br = math.sin(t * 2.1) * 2.4
	p.Chest += V(br, 0, 0)
	p.ShoulderL += V(0, 0, -br * 0.5)
	p.ShoulderR += V(0, 0, br * 0.5)
	if boss.raging then
		for i, n in ipairs({ "Chest", "Head", "ShoulderL", "ShoulderR" }) do
			p[n] += V(math.noise(t * 14, i) * 4, math.noise(t * 13, i + 5) * 2, 0)
		end
	end
	return p, mouth or 0.08, speed
end

local onBlink -- (fromCF, toCF, scale) — aşağıda təyin olunur
local ghostAt -- (cf, scale, dur) — yaşıl afterimage siluet

local function stepBoss(anchor: BasePart, dt: number)
	local t = os.clock()
	local groundCF = anchor.CFrame * CFrame.new(0, -7, 0)
	if not boss then
		local rig = Rig.new(folder, groundCF, { noArmor = true, name = "LegendaryBossView" })
		CombatFx.setBossModel(rig.model)
		rig:SetPose(copyPose(BERSERK))
		rig:SetState({ s = 1.35, b = 1.3, hair = 1, eyeOpen = 1, eyeGlow = 1, mouth = 0.08, aura = 1 })
		boss = { rig = rig, cf = groundCF, cur = copyPose(BERSERK), phase = "Fight", phaseT = t, raging = false, blink = anchor:GetAttribute("Blink") or 0 }
	end
	local rig = boss.rig
	-- teleport: dərhal yeni yerə + afterimage VFX
	-- dash: köhnə yerdən yeniyə sürətlə sürüşür (əyilmiş poza + yolboyu afterimage-lər)
	local blink = anchor:GetAttribute("Blink") or 0
	if blink ~= boss.blink then
		boss.blink = blink
		local from = boss.dash and boss.dash.to or boss.cf
		local dist = (groundCF.Position - from.Position).Magnitude
		if onBlink then pcall(onBlink, from, groundCF, rig.s or 1.35) end
		local dir = groundCF.Position - from.Position
		local look = dir.Magnitude > 0.5 and CFrame.lookAt(from.Position, from.Position + V(dir.X, 0, dir.Z)) or from
		local speed = anchor:GetAttribute("Stage") == 2 and 330 or 220 -- Phase 2: daha sürətli dash
		boss.dash = { from = look, to = groundCF, t0 = t, dur = math.clamp(dist / speed, 0.08, 0.22), lastGhost = 0 }
	end
	if boss.dash then
		local d = boss.dash
		local k = clamp01((t - d.t0) / d.dur)
		local pos = d.from.Position:Lerp(d.to.Position, 1 - (1 - k) ^ 3)
		boss.cf = CFrame.new(pos) * d.from.Rotation
		if ghostAt and t - d.lastGhost > 0.035 then
			d.lastGhost = t
			pcall(ghostAt, boss.cf, rig.s or 1.35, 0.35)
		end
		if k >= 1 then
			boss.cf = CFrame.new(d.to.Position) * d.from.Rotation
			boss.dash = nil
			boss.dashEnd = t
		end
	else
		-- yer: sürətli izləmə (Lariat Rush), fırlanma yumşaq (dash-dan sonra çevrilmə daha sürətli)
		local a = 1 - math.exp(-12 * dt)
		boss.cf = boss.cf:Lerp(groundCF, a)
	end
	rig.origin = boss.cf

	boss.raging = now() < (anchor:GetAttribute("RageUntil") or 0)
	local phase = anchor:GetAttribute("Phase") or "Fight"
	if phase ~= boss.phase then
		boss.phase = phase
		boss.phaseT = t
	end

	-- pozaya yumşaq və kəskin keçid (hit-stop zamanı poza anlıq donur = anime zərbə ağırlığı)
	local target, mouth, blendSpd = targetPose(t)
	if not (boss.hitStopUntil and t < boss.hitStopUntil) then
		local k = 1 - math.exp(-(blendSpd or 16) * dt)
		local cur = boss.cur
		-- tam dövrədən sonra geri fırlanmasın: bucaq hədəfə ən yaxın dövrəyə keçirilir
		local turns = math.round((target.root.rot.Y - cur.root.rot.Y) / 360)
		if turns ~= 0 then cur.root.rot += V(0, turns * 360, 0) end
		cur.root.pos = cur.root.pos:Lerp(target.root.pos, k)
		cur.root.rot = cur.root.rot:Lerp(target.root.rot, k)
		for _, n in ipairs(BONES) do
			cur[n] = cur[n]:Lerp(target[n], k)
		end
	end
	rig:SetPose(boss.cur)
	local stage2 = anchor:GetAttribute("Stage") == 2
	local aura = boss.phase == "Defeated" and math.max(0, 1 - (t - boss.phaseT) / 3)
		or boss.phase == "Transform" and (1.2 + 0.4 * math.sin(t * 9))
		or (boss.raging and 1.6 or (stage2 and 1.3 or 1))
	-- Rage zamanı yumşaq böyüyür (C.Rage.sizeMult), bitəndə geri kiçilir; Phase 2-də daha böyük cüssə
	boss.rageGrow = (boss.rageGrow or 1) + (((boss.raging and boss.phase == "Fight") and (C.Rage.sizeMult or 1.2) or 1) - (boss.rageGrow or 1)) * (1 - math.exp(-4 * dt))
	boss.stageGrow = (boss.stageGrow or 1) + ((stage2 and C.Phase2.scale or 1) - (boss.stageGrow or 1)) * (1 - math.exp(-3 * dt))
	rig:SetState({ s = 1.35 * (anchor:GetAttribute("Scale") or 1) * boss.rageGrow * boss.stageGrow, mouth = mouth, aura = aura, hair = boss.phase == "Defeated" and math.max(0, 1 - (t - boss.phaseT) / 4) or 1 })
	rig:Update()

	-- rage / Phase 2: qırmızı-yaşıl şimşəklər
	if (boss.raging or stage2 or boss.phase == "Transform") and math.random() < dt * (boss.raging and 14 or 8) then
		local p0 = rig:ChestPoint() + V(math.random() - 0.5, math.random() - 0.2, math.random() - 0.5) * 7 * (rig.s / 1.35)
		local dir = V(math.random() - 0.5, math.random(), math.random() - 0.5).Unit
		for _ = 1, 4 do
			dir = (dir + V(math.random() - 0.5, math.random() - 0.5, math.random() - 0.5)).Unit
			local len = 1.5 + math.random() * 2.5
			local p1 = p0 + dir * len
			local seg = part(math.random() < 0.5 and RAGE or GREEN, V(0.16, 0.16, len), CFrame.lookAt((p0 + p1) / 2, p1))
			Debris:AddItem(seg, 0.08)
			p0 = p1
		end
	end
end

---------------------------------------------------------------- telegraph + VFX
local live = {} -- aktiv effektlər: { update(nowServer) -> bool }

-- yerdə çat izi + uçan qaya qırıqları + yuxarı qalxan Ki sütunu
local DARK = RGB(25, 30, 25)
local function debris(pos: Vector3, r: number, color: Color3)
	local crack = part(DARK, V(0.12, r * 2.1, r * 2.1), CFrame.new(pos.X, pos.Y - 0.75, pos.Z) * AXIS_Y, { Shape = Enum.PartType.Cylinder, Material = Enum.Material.Slate, Transparency = 0.25 })
	local glowRing = part(color, V(0.14, r * 2.2, r * 2.2), CFrame.new(pos.X, pos.Y - 0.72, pos.Z) * AXIS_Y, { Shape = Enum.PartType.Cylinder, Transparency = 0.5 })
	local column = part(color, V(r * 0.5, r * 0.5, r * 0.5), CFrame.new(pos), { Shape = Enum.PartType.Cylinder, Transparency = 0.3 })
	local shards = {}
	for _ = 1, math.clamp(math.floor(r / 1.8), 3, 12) do
		local a = math.random() * math.pi * 2
		local sz = 0.5 + math.random() * r * 0.07
		local rock = part(math.random() < 0.6 and RGB(70, 65, 60) or color, V(sz, sz, sz), CFrame.new(pos), { Material = math.random() < 0.6 and Enum.Material.Slate or Enum.Material.Neon })
		table.insert(shards, { p = rock, v = V(math.cos(a) * (12 + math.random() * r), 25 + math.random() * 30, math.sin(a) * (12 + math.random() * r)), spin = V(math.random(), math.random(), math.random()) * 12 })
	end
	local t0, last = os.clock(), os.clock()
	table.insert(live, function()
		local t = os.clock()
		local dt = t - last
		last = t
		local u = t - t0
		if u >= 1.6 then
			crack:Destroy(); glowRing:Destroy(); column:Destroy()
			for _, s in ipairs(shards) do s.p:Destroy() end
			return false
		end
		crack.Transparency = 0.25 + 0.75 * clamp01((u - 0.8) / 0.8)
		glowRing.Transparency = 0.5 + 0.5 * clamp01(u / 0.6)
		local ck = clamp01(u / 0.45)
		local h = r * 3.5 * ease(ck)
		column.Size = V(h, r * 0.6 * (1 - ck) + 0.1, r * 0.6 * (1 - ck) + 0.1)
		column.CFrame = CFrame.new(pos + V(0, h / 2, 0)) * AXIS_Y
		column.Transparency = 0.3 + 0.7 * ck
		for _, s in ipairs(shards) do
			s.v += V(0, -110 * dt, 0)
			s.p.CFrame = (s.p.CFrame + s.v * dt) * CFrame.Angles(s.spin.X * dt, s.spin.Y * dt, s.spin.Z * dt)
			s.p.Transparency = clamp01((u - 1.1) / 0.5)
		end
		return true
	end)
end

-- yerdə sürətlə genişlənən şok dalğası halqası (çoxqatlı anime shockwave)
local function shockwave(pos: Vector3, r: number, color: Color3, dur: number?, heavy: boolean?)
	BossFx.shockwaveStack(pos, r, color, Color3.new(1, 1, 1), dur, heavy)
end

local function explosion(pos: Vector3, r: number, color: Color3, noLight: boolean?, impact: string?)
	BossFx.enhancedExplosion(pos, r, color, Color3.new(1, 1, 1), nil, { noLight = noLight, impact = impact }, live)
end

-- zona = qırmızı kontur xətti + çox şəffaf qırmızı disk (bütün bosslar eyni)
local TELE_RED = RGB(255, 35, 35)
local function rimLine(p: BasePart, r: number)
	local a = Instance.new("CylinderHandleAdornment")
	a.Adornee = p
	a.Radius = r
	a.InnerRadius = math.max(0, r - math.clamp(r * 0.04, 0.25, 0.7))
	a.Height = 0.14
	a.CFrame = CFrame.Angles(0, math.pi / 2, 0)
	a.Color3 = TELE_RED
	a.Transparency = 0.1
	a.Parent = p
end

local function boxLines(base: CFrame, w: number, len: number): { BasePart }
	local t = math.clamp(w * 0.06, 0.25, 0.6)
	return {
		part(TELE_RED, V(t, 0.27, len), base * CFrame.new(-w / 2, 0, -len / 2), { Transparency = 0.1 }),
		part(TELE_RED, V(t, 0.27, len), base * CFrame.new(w / 2, 0, -len / 2), { Transparency = 0.1 }),
		part(TELE_RED, V(w, 0.27, t), base * CFrame.new(0, 0, -len), { Transparency = 0.1 }),
		part(TELE_RED, V(w, 0.27, t), base, { Transparency = 0.1 }),
	}
end

-- yerdə zona: qırmızı kontur + dolan şəffaf hissə
local function circleTelegraph(c: Vector3, r: number, t0: number, t1: number, _color: Color3)
	local edge = part(TELE_RED, V(0.2, r * 2, r * 2), CFrame.new(c + V(0, 0.22, 0)) * AXIS_Y, { Shape = Enum.PartType.Cylinder, Transparency = 0.88 })
	local fill = part(TELE_RED, V(0.25, 0.1, 0.1), CFrame.new(c + V(0, 0.25, 0)) * AXIS_Y, { Shape = Enum.PartType.Cylinder, Transparency = 0.8 })
	rimLine(edge, r)
	table.insert(live, function(n)
		local k = (n - t0) / (t1 - t0)
		if k >= 1 then edge:Destroy(); fill:Destroy(); return false end
		local d = math.max(0.1, r * 2 * clamp01(k))
		fill.Size = V(0.25, d, d)
		edge.Transparency = 0.86 + 0.06 * math.sin(os.clock() * 14)
		return true
	end)
end

local function ringTelegraph(c: Vector3, r0: number, r1: number, t0: number, t1: number, _color: Color3)
	local outer = part(TELE_RED, V(0.2, r1 * 2, r1 * 2), CFrame.new(c + V(0, 0.22, 0)) * AXIS_Y, { Shape = Enum.PartType.Cylinder, Transparency = 0.88 })
	local inner = part(RGB(30, 20, 30), V(0.24, r0 * 2, r0 * 2), CFrame.new(c + V(0, 0.24, 0)) * AXIS_Y, { Shape = Enum.PartType.Cylinder, Transparency = 0.75, Material = Enum.Material.SmoothPlastic })
	local wave = part(TELE_RED, V(0.3, r0 * 2, r0 * 2), CFrame.new(c + V(0, 0.2, 0)) * AXIS_Y, { Shape = Enum.PartType.Cylinder, Transparency = 0.8 })
	rimLine(outer, r1)
	rimLine(inner, r0)
	table.insert(live, function(n)
		local k = (n - t0) / (t1 - t0)
		if k >= 1 then outer:Destroy(); inner:Destroy(); wave:Destroy(); return false end
		local d = (r0 + (r1 - r0) * clamp01(k)) * 2
		wave.Size = V(0.3, d, d)
		outer.Transparency = 0.86 + 0.06 * math.sin(os.clock() * 14)
		return true
	end)
end

local function lineTelegraph(o: Vector3, d: Vector3, len: number, w: number, t0: number, t1: number, _color: Color3)
	local base = CFrame.lookAt(o + V(0, 0.25, 0), o + V(0, 0.25, 0) + d)
	local edge = part(TELE_RED, V(w, 0.2, len), base * CFrame.new(0, 0, -len / 2), { Transparency = 0.88 })
	local fill = part(TELE_RED, V(w * 0.9, 0.25, 0.1), base, { Transparency = 0.8 })
	local lines = boxLines(base, w, len)
	table.insert(live, function(n)
		local k = (n - t0) / (t1 - t0)
		if k >= 1 then
			edge:Destroy(); fill:Destroy()
			for _, p in ipairs(lines) do p:Destroy() end
			return false
		end
		local l = math.max(0.1, len * clamp01(k))
		fill.Size = V(w * 0.9, 0.25, l)
		fill.CFrame = base * CFrame.new(0, 0, -l / 2)
		edge.Transparency = 0.86 + 0.06 * math.sin(os.clock() * 14)
		return true
	end)
end

local function projectile(fromFn: () -> Vector3, to: Vector3, t0: number, t1: number, size: number, color: Color3, grow: number?)
	BossFx.enhancedProjectile(fromFn, to, t0, t1, size, color, Color3.new(1, 1, 1), nil, grow, live)
end

local function handPoint(side: string): Vector3
	if not boss then return ZERO end
	local rig = boss.rig
	return (rig:BoneCFrame("Elbow" .. side) * CFrame.new(0, -2.6 * rig.s, -0.3 * rig.s)).Position
end
local function aboveHead(): Vector3
	if not boss then return ZERO end
	return boss.rig:HeadCenter() + V(0, 9, 0)
end

local function chestPoint(): Vector3
	if not boss then return ZERO end
	return boss.rig:ChestPoint()
end

-- windup zamanı yüklənən Ki kürəsi + spiral enerji axınları + implosion halqalar + şimşək
local function charge(fromFn: () -> Vector3, t0: number, t1: number, size: number, color: Color3)
	BossFx.enhancedCharge(fromFn, t0, t1, size, color, Color3.new(1, 1, 1), nil, live, function() return boss ~= nil end)
end

-- Ki şüası: çoxqatlı nüvə + spiral enerji + şimşəklər + çıxış şok dalğaları
local function beam(from: Vector3, to: Vector3, w: number, color: Color3, dur: number?)
	BossFx.enhancedBeam(function() return from end, to, w, color, Color3.new(1, 1, 1), nil, dur or 0.8, live)
end

-- Phase 2: yerdən göyə çıxan yaşıl Ki sütunu (Pillar Barrage)
local function kiPillar(c: Vector3, r: number)
	BossFx.energyPillar(c, r, 150, GREEN, Color3.new(1, 1, 1), 0.95, live)
end

-- Phase 2: bossun ətrafında böyüyən Ki günbəzi (Ki Dome Burst), dalğalarla birgə genişlənir
local function domeBurst(fromFn: () -> Vector3, t0: number, t1: number, rMax: number)
	local shell = part(GREEN, V(1, 1, 1), CFrame.new(fromFn()), { Shape = Enum.PartType.Ball, Material = Enum.Material.ForceField, Transparency = 0.1 })
	local glow = part(RGB(60, 255, 120), V(1, 1, 1), CFrame.new(fromFn()), { Shape = Enum.PartType.Ball, Transparency = 0.75 })
	table.insert(live, function(n)
		if n >= t1 + 0.4 then shell:Destroy(); glow:Destroy(); return false end
		local c = fromFn()
		local d
		if n < t0 then
			d = 6
		else
			d = 6 + (rMax * 2 - 6) * (1 - (1 - clamp01((n - t0) / math.max(0.05, t1 - t0))) ^ 2)
		end
		local fade = clamp01((n - t1) / 0.4)
		shell.Size = V(d, d, d)
		shell.CFrame = CFrame.new(c.X, c.Y - 6, c.Z)
		shell.Transparency = 0.1 + 0.9 * fade
		glow.Size = V(d, d, d) * 0.97
		glow.CFrame = shell.CFrame
		glow.Transparency = 0.75 + 0.25 * fade
		return true
	end)
end

-- teleport: köhnə yerdə yaşıl afterimage siluet, iki yer arasında zolaq, yeni yerdə partlayış
ghostAt = function(cf: CFrame, s: number, dur: number)
	local lean = cf * CFrame.Angles(math.rad(-25), 0, 0)
	local ghost = {
		part(GREEN, V(3.2, 4.2, 2) * s, lean * CFrame.new(0, 6.3 * s, 0), { Transparency = 0.45 }),
		part(GREEN, V(2, 2, 2) * s, lean * CFrame.new(0, 9.2 * s, 0), { Shape = Enum.PartType.Ball, Transparency = 0.45 }),
		part(GREEN, V(2.6, 4, 1.6) * s, cf * CFrame.new(0, 2.6 * s, 0.6 * s), { Transparency = 0.55 }),
		part(GREEN, V(1, 4, 1) * s, lean * CFrame.new(-2.3 * s, 5.8 * s, 1 * s) * CFrame.Angles(math.rad(-50), 0, 0), { Transparency = 0.55 }),
		part(GREEN, V(1, 4, 1) * s, lean * CFrame.new(2.3 * s, 5.8 * s, 1 * s) * CFrame.Angles(math.rad(-50), 0, 0), { Transparency = 0.55 }),
	}
	local t0 = os.clock()
	table.insert(live, function()
		local k = (os.clock() - t0) / dur
		if k >= 1 then
			for _, g in ipairs(ghost) do g:Destroy() end
			return false
		end
		for _, g in ipairs(ghost) do g.Transparency = 0.45 + 0.55 * k end
		return true
	end)
end

-- dash başlanğıcı: köhnə yerdə siluet + toz partlayışı, yol boyu qalın Ki zolağı, sonda zərbə dalğası
onBlink = function(fromCF: CFrame, toCF: CFrame, s: number)
	local p0, p1 = fromCF.Position, toCF.Position
	local dist = (p1 - p0).Magnitude
	if dist < 2 then return end
	ghostAt(fromCF, s, 0.6)
	local mid = (p0 + p1) / 2 + V(0, 5 * s, 0)
	local streak = part(GREEN, V(3.2, 3.2, dist), CFrame.lookAt(mid, p1 + V(0, 5 * s, 0)), { Transparency = 0.25 })
	local white = part(Color3.new(1, 1, 1), V(1.1, 1.1, dist), streak.CFrame, { Transparency = 0.05 })
	local ground = part(GREEN, V(4, 0.2, dist), CFrame.lookAt((p0 + p1) / 2 + V(0, -0.6, 0), p1 + V(0, -0.6, 0)), { Transparency = 0.35 })
	debris(p0 + V(0, 1, 0), 7, GREEN)
	shockwave(p0 + V(0, 0.6, 0), 14, GREEN, 0.35)
	local dur = math.clamp(dist / 220, 0.1, 0.22)
	task.delay(dur, function()
		shockwave(p1 + V(0, 0.6, 0), 18, GREEN, 0.4)
		debris(p1 + V(0, 1, 0), 6, GREEN)
		shakeNear(p1, 60, 1.4, 0.35)
	end)
	local flash = part(Color3.new(1, 1, 1), V(1, 1, 1), CFrame.new(p0 + V(0, 5 * s, 0)), { Shape = Enum.PartType.Ball, Transparency = 0.1 })
	local t0 = os.clock()
	table.insert(live, function()
		local k = (os.clock() - t0) / 0.6
		if k >= 1 then
			streak:Destroy(); white:Destroy(); flash:Destroy(); ground:Destroy()
			return false
		end
		local th = 3.2 * (1 - k)
		streak.Size = V(th + 0.1, th + 0.1, dist)
		streak.Transparency = 0.25 + 0.75 * k
		white.Transparency = 0.05 + 0.95 * k
		ground.Transparency = 0.35 + 0.65 * k
		local d = 4 + 18 * k
		flash.Size = V(d, d, d)
		flash.Transparency = 0.1 + 0.9 * k
		return true
	end)
	shakeNear(p0, 45, 0.8, 0.25)
end

local function onSkill(data)
	if not boss then return end
	local color = data.rage and RAGE or WARN
	boss.action = { name = data.name, start = data.start, windup = data.windup }
	showWarn(data.label or data.name, data.rage)
	-- zərbə anında VFX + anime impact frame + rig hit-stop
	local HEAVY_HIT = { OmegaBlaster = true, PlanetCrusher = true, GreenNova = true, GiganticRoar = true, OmegaSweep = true }
	local ULT_HIT = { GiganticMeteor = true, GigaEraser = true, CosmicCross = true, KiDomeBurst = true }
	local hitFired = false
	for idx, s in ipairs(data.shapes or {}) do
		if s.kind == "circle" then
			circleTelegraph(s.c, s.r, data.start, s.t, color)
		elseif s.kind == "ring" then
			ringTelegraph(s.c, s.r0, s.r1, data.start, s.t, color)
		else
			lineTelegraph(s.o, s.d, s.len, s.w, data.start, s.t, color)
		end
		-- zərbə anında VFX
		local shape = s
		local isFirst = idx == 1
		task.delay(math.max(0, s.t - now()), function()
			if not hitFired and boss then
				hitFired = true
				if ULT_HIT[data.name] then
					boss.hitStopUntil = os.clock() + 0.085
				elseif HEAVY_HIT[data.name] then
					boss.hitStopUntil = os.clock() + 0.055
				end
			end
			if shape.kind == "circle" then
				local imp = (isFirst and ULT_HIT[data.name]) and "ultimate"
					or (isFirst and HEAVY_HIT[data.name]) and "heavy"
					or (isFirst and data.name == "EraserCannon") and "light"
					or nil
				explosion(shape.c + V(0, 1, 0), shape.r, GREEN, false, imp)
				if data.name == "PillarBarrage" then
					kiPillar(shape.c, shape.r)
				elseif data.name == "GigaEraser" then
					shockwave(shape.c + V(0, 1, 0), shape.r * 1.8, GREEN, 0.7, true)
					BossFx.energyPillar(shape.c, shape.r * 0.55, 190, GREEN, Color3.new(1, 1, 1), 1.15, live)
					shakeNear(shape.c, shape.r * 4.5, 3, 1.3)
				elseif data.name == "GiganticMeteor" then
					shockwave(shape.c + V(0, 1, 0), shape.r * 1.7, GREEN, 0.65, true)
					BossFx.energyPillar(shape.c, shape.r * 0.45, 160, GREEN, Color3.new(1, 1, 1), 1.0, live)
				end
				if data.knockback and player:GetAttribute("GodMode") ~= true then
					local r = myRoot()
					if r and (r.Position - shape.c).Magnitude < shape.r then
						local out = V(r.Position.X - shape.c.X, 0, r.Position.Z - shape.c.Z)
						out = out.Magnitude > 0.1 and out.Unit or V(0, 0, 1)
						r.AssemblyLinearVelocity = out * data.knockback + V(0, 35, 0)
					end
				end
			elseif shape.kind == "ring" then
				local rr = (shape.r0 + shape.r1) / 2
				local n = math.clamp(math.floor(2 * math.pi * rr / 14), 6, 16)
				for i = 0, n - 1 do
					local a = i / n * math.pi * 2
					explosion(shape.c + V(math.cos(a) * rr, 1, math.sin(a) * rr), (shape.r1 - shape.r0) / 2, GREEN, i % 3 ~= 0)
				end
				shockwave(shape.c + V(0, 1, 0), shape.r1, GREEN, 0.42, true)
				if isFirst and ULT_HIT[data.name] then
					BossFx.impactNear(shape.c, shape.r1 * 2.5, "ultimate", GREEN)
				elseif isFirst and HEAVY_HIT[data.name] then
					BossFx.impactNear(shape.c, shape.r1 * 2.5, "heavy", GREEN)
				end
				shakeNear(shape.c, shape.r1 * 2.2, 2.1, 0.55)
			else
				local finish = shape.o + shape.d * shape.len
				if data.name == "OmegaBlaster" or data.name == "OmegaSweep" or data.name == "CosmicCross" then
					-- şüa
					local from = (boss and boss.rig:ChestPoint()) or (shape.o + V(0, 8, 0))
					beam(from, finish + V(0, 2, 0), shape.w, GREEN, data.name == "OmegaSweep" and 0.6 or 0.9)
					explosion(finish + V(0, 1, 0), shape.w, GREEN, false, isFirst and (ULT_HIT[data.name] and "ultimate" or "heavy") or nil)
					for i = 1, 3 do
						debris(shape.o + shape.d * (shape.len * i / 4) + V(0, 1, 0), shape.w * 0.5, GREEN)
					end
					shakeNear(finish, 80, 1.8, 0.65)
				else
					-- Lariat: yaşıl iz + toz + şok dalğası
					for i = 1, 5 do
						explosion(shape.o + shape.d * (shape.len * i / 5) + V(0, 1, 0), shape.w * 0.45, GREEN, i % 2 == 0, i == 5 and "light" or nil)
					end
				end
			end
		end)
	end
	-- skill-ə xas mərmilər
	if data.name == "EraserCannon" then
		local s = data.shapes[1]
		projectile(function() return handPoint("R") end, s.c + V(0, 1, 0), data.start, s.t, 3, GREEN, s.t - 0.35)
	elseif data.name == "GiganticMeteor" then
		local s = data.shapes[1]
		projectile(aboveHead, s.c + V(0, 2, 0), data.start, s.t, 16, GREEN, s.t - 0.5)
	elseif data.name == "BlasterBarrage" or data.name == "EraserRain" then
		for i, s in ipairs(data.shapes) do
			local side = i % 2 == 0 and "L" or "R"
			projectile(function() return handPoint(side) end, s.c + V(0, 1, 0), data.start, s.t, 2, GREEN, s.t - 0.3)
		end
	elseif data.name == "GiganticRoar" then
		shakeNear(data.from, 120, 3, 1.2)
		for i = 0, 2 do
			task.delay(data.windup + i * 0.15, function() shockwave(data.from + V(0, 1, 0), C.Skills.GiganticRoar.radius * (0.6 + i * 0.25), GREEN, 0.5) end)
		end
	elseif data.name == "OmegaBlaster" then
		charge(function()
			return (handPoint("L") + handPoint("R")) / 2
		end, data.start, data.start + data.windup, 5, GREEN)
	elseif data.name == "OmegaSweep" then
		charge(chestPoint, data.start, data.start + data.windup, 9, GREEN)
	elseif data.name == "GreenNova" then
		charge(chestPoint, data.start, data.start + data.windup, 14, GREEN)
		shakeNear(data.from, 120, 1.2, data.windup)
	elseif data.name == "BlinkAssault" then
		charge(function() return handPoint("R") end, data.start, data.start + data.windup, 3, GREEN)
		charge(function() return handPoint("L") end, data.start, data.start + data.windup, 3, GREEN)
	elseif data.name == "MeteorStorm" then
		charge(aboveHead, data.start, data.start + data.windup, 12, GREEN)
		for _, s in ipairs(data.shapes) do
			local sky = s.c + V(math.random(-25, 25), 140, math.random(-25, 25))
			projectile(function() return sky end, s.c + V(0, 2, 0), data.start, s.t, 5, GREEN, s.t - 0.55)
		end
	elseif data.name == "LariatRush" or data.name == "PlanetCrusher" then
		charge(function() return handPoint("R") end, data.start, data.start + data.windup, 3.5, GREEN)
		charge(function() return handPoint("L") end, data.start, data.start + data.windup, 3.5, GREEN)
	-- PHASE 2
	elseif data.name == "GigaEraser" then
		local s = data.shapes[1]
		local function above() return (boss and boss.rig:HeadCenter() or data.from) + V(0, 22, 0) end
		projectile(above, s.c + V(0, 4, 0), data.start, s.t, 34, GREEN, s.t - 0.6)
		shakeNear(data.from, 150, 1.5, data.windup)
	elseif data.name == "CosmicCross" then
		charge(chestPoint, data.start, data.start + data.windup, 12, GREEN)
		shakeNear(data.from, 150, 1.4, data.windup + 0.6)
	elseif data.name == "KiDomeBurst" then
		local sk = C.Skills.KiDomeBurst
		charge(chestPoint, data.start, data.start + data.windup, 18, GREEN)
		domeBurst(function() return data.from + V(0, 6, 0) end, data.start + data.windup, data.start + data.windup + (#sk.rings - 1) * sk.ringDelay, sk.rings[#sk.rings][2])
		shakeNear(data.from, 160, 1.6, data.windup)
	elseif data.name == "PillarBarrage" then
		charge(aboveHead, data.start, data.start + data.windup, 8, GREEN)
	end
end

FX.OnClientEvent:Connect(function(kind: string, data)
	-- Rage cutscene-inə hələ baxan oyunçuya (başqası skip edib) skill effektləri göstərilmir
	if kind == "Skill" and RageCut and RageCut.Playing then return end
	if kind == "Skill" and type(data) == "table" then
		local ok, err = pcall(onSkill, data)
		if not ok then warn("[LegendaryFight] " .. tostring(err)) end
	elseif kind == "Rage" then
		shake(2.2, 1.1)
		if boss then
			BossFx.impactNear(boss.cf.Position, 200, "heavy", RAGE)
			BossFx.burstLightning(boss.rig:ChestPoint(), 28, 8, RAGE, GREEN, 0.14)
		end
	elseif kind == "Phase2" then
		-- dirilmə: böyük yaşıl partlayış + şok dalğası + ultimate impact frame
		shake(2.8, 1.3)
		if boss then
			local c = boss.rig:ChestPoint()
			explosion(c, 22, GREEN, false, "ultimate")
			shockwave(boss.cf.Position + V(0, 1, 0), 95, GREEN, 0.85, true)
			BossFx.energyPillar(boss.cf.Position, 16, 170, GREEN, Color3.new(1, 1, 1), 1.1, live)
		end
	elseif kind == "Defeat" then
		shake(3, 1.5)
		if boss then
			BossFx.impactNear(boss.cf.Position, 220, "ultimate", GREEN)
			for i = 0, 7 do
				task.delay(i * 0.25, function()
					if boss then explosion(boss.rig:ChestPoint() + V(math.random(-6, 6), math.random(-3, 5), math.random(-6, 6)), 7, GREEN) end
				end)
			end
		end
	end
end)

---------------------------------------------------------------- dövr
RunService.RenderStepped:Connect(function(dt)
	local anchor = findAnchor()
	local root = myRoot()
	local show = anchor ~= nil and player:GetAttribute("LegendaryState") ~= "Intro"
		and root ~= nil and (root.Position - anchor.Position).Magnitude < VIEW_RANGE
	-- Phase 2 kosmik səması (lokal, yalnız arenadakılar)
	if RageCut then
		local cosmic = show and anchor ~= nil and anchor:GetAttribute("Stage") == 2
		pcall(RageCut.SetCosmic, "fight", cosmic, cosmic and (RageCut.CosmicCenter() or anchor.Position) or nil)
		-- Broly Rage cutscene gedəndə döyüş bossu gizlidir (cutscene öz Broly-sini göstərir)
		show = show and not RageCut.Playing
	end
	if show and anchor then
		local ok, err = pcall(stepBoss, anchor, dt)
		if not ok then
			warn("[LegendaryFight] " .. tostring(err))
			destroyBoss()
		end
	else
		destroyBoss()
	end
	local n = now()
	for i = #live, 1, -1 do
		local ok, keep = pcall(live[i], n)
		if not ok or not keep then table.remove(live, i) end
	end
end)
