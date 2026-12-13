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
local shakes = {}
local function shake(amp: number, dur: number) table.insert(shakes, { os.clock(), amp, dur }) end
local function shakeNear(pos: Vector3, radius: number, amp: number, dur: number)
	local r = myRoot()
	if not r then return end
	local d = (r.Position - pos).Magnitude
	if d < radius then shake(amp * (1 - d / radius * 0.7), dur) end
end
RunService:BindToRenderStep("LegendaryShake", Enum.RenderPriority.Camera.Value + 2, function()
	local t = os.clock()
	local amp = 0
	for i = #shakes, 1, -1 do
		local s = shakes[i]
		local k = (t - s[1]) / s[3]
		if k >= 1 then table.remove(shakes, i) else amp += s[2] * (1 - k) ^ 2 end
	end
	if amp > 0 then
		local cam = workspace.CurrentCamera
		cam.CFrame = cam.CFrame * CFrame.Angles(math.noise(t * 22, 1) * amp * 0.03, math.noise(t * 22, 2) * amp * 0.03, math.noise(t * 18, 3) * amp * 0.015)
	end
end)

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

local SCREAM = { Chest = V(18, 0, 0), Head = V(35, 0, 0), ShoulderL = V(-10, 0, -55), ElbowL = V(25, 0, 0), ShoulderR = V(-10, 0, 55), ElbowR = V(25, 0, 0), HipL = V(5, 0, -14), HipR = V(5, 0, 14) }
local KNEEL = { root = { pos = V(0, 3.3, 0.4), rot = V(12, 0, 0) }, Chest = V(-30, 0, 0), Head = V(-12, 0, 0), HipL = V(88, 0, 0), KneeL = V(-88, 0, 0), HipR = V(-8, 0, 0), KneeR = V(-96, 0, 0), ShoulderR = V(42, 0, 10), ElbowR = V(32, 0, 0), ShoulderL = V(18, 0, -14), ElbowL = V(22, 0, 0) }
local LYING = { root = { pos = V(0, 0.95, 0.6), rot = V(88, 0, 0) }, Chest = V(3, 0, 0), Head = V(-6, 25, 0), ShoulderL = V(5, 0, -35), ElbowL = V(25, 0, 0), ShoulderR = V(-5, 0, 30), ElbowR = V(10, 0, 0), HipR = V(25, 0, 5), KneeR = V(-40, 0, 0) }

-- skill animasiyası: (u = başlanğıcdan saniyə, w = windup) -> poza, ağız
local ACTION = {}
ACTION.EraserCannon = function(u, w)
	if u < w - 0.3 then
		return over(BERSERK, nil, { Chest = V(8, -15, 0), ShoulderR = V(150, 0, 25), ElbowR = V(40, 0, 0), Head = V(0, -10, 0) }), 0.2
	elseif u < w + 0.5 then
		return over(BERSERK, nil, { Chest = V(-15, 10, 0), ShoulderR = V(85, 0, 8), ElbowR = V(0, 0, 0) }), 0.8
	end
end
ACTION.OmegaBlaster = function(u, w)
	if u < w + 0.8 then
		local k = clamp01(u / 0.4)
		return over(BERSERK, nil, { Chest = V(-6, 0, 0), ShoulderL = V(80 * k, 0, 8), ElbowL = V(5, 0, 0), ShoulderR = V(80 * k, 0, -8), ElbowR = V(5, 0, 0) }), u > w and 1 or 0.4
	end
end
ACTION.LariatRush = function(u, w)
	if u < w + 0.6 then
		local dash = u > w
		return over(BERSERK, { pos = V(0, dash and 4.9 or 5.0, 0) }, {
			Chest = V(dash and -35 or -25, 0, 0), Head = V(10, 0, 0),
			ShoulderL = V(0, 0, -85), ElbowL = V(10, 0, 0), ShoulderR = V(0, 0, 85), ElbowR = V(10, 0, 0),
			HipL = V(dash and 40 or 20, 0, -10), KneeL = V(-40, 0, 0), HipR = V(dash and -20 or 20, 0, 10), KneeR = V(-30, 0, 0),
		}), dash and 1 or 0.3
	end
end
ACTION.GiganticMeteor = function(u, w)
	if u < w - 0.5 then
		return over(BERSERK, nil, { Head = V(25, 0, 0), Chest = V(10, 0, 0), ShoulderL = V(170, 0, -20), ElbowL = V(20, 0, 0), ShoulderR = V(170, 0, 20), ElbowR = V(20, 0, 0) }), 0.5
	elseif u < w + 0.6 then
		return over(BERSERK, nil, { Chest = V(-20, 0, 0), ShoulderL = V(70, 0, -10), ElbowL = V(0, 0, 0), ShoulderR = V(70, 0, 10), ElbowR = V(0, 0, 0) }), 1
	end
end
ACTION.PlanetCrusher = function(u, w)
	if u < w * 0.55 then
		local k = ease(u / (w * 0.55))
		return over(BERSERK, { pos = V(0, 5.3 + 10 * k, 0) }, { Chest = V(15, 0, 0), ShoulderL = V(160, 0, -10), ShoulderR = V(160, 0, 10), ElbowL = V(30, 0, 0), ElbowR = V(30, 0, 0), KneeL = V(-60, 0, 0), KneeR = V(-60, 0, 0), HipL = V(40, 0, 0), HipR = V(40, 0, 0) }), 0.6
	elseif u < w then
		local k = ease((u - w * 0.55) / (w * 0.45))
		return over(BERSERK, { pos = V(0, 15.3 - 11 * k, 0) }, { Chest = V(-30, 0, 0), ShoulderL = V(60, 0, -10), ShoulderR = V(60, 0, 10) }), 1
	elseif u < w + C.Skills.PlanetCrusher.ringDelay + 0.6 then
		return over(BERSERK, { pos = V(0, 4.3, 0) }, { Chest = V(-38, 0, 0), Head = V(-10, 0, 0), ShoulderL = V(-25, 0, -25), ElbowL = V(10, 0, 0), ShoulderR = V(-25, 0, 25), ElbowR = V(10, 0, 0), HipL = V(30, 0, -15), KneeL = V(-45, 0, 0), HipR = V(30, 0, 15), KneeR = V(-45, 0, 0) }), 1
	end
end
ACTION.BlasterBarrage = function(u, w)
	local sk = C.Skills.BlasterBarrage
	if u < w + sk.count * sk.stagger then
		local i = math.floor(u / 0.22)
		local right = i % 2 == 0
		return over(BERSERK, nil, {
			Chest = V(-8, right and -12 or 12, 0),
			ShoulderR = right and V(85, 0, 5) or V(10, 0, 20), ElbowR = right and V(0, 0, 0) or V(60, 0, 0),
			ShoulderL = right and V(10, 0, -20) or V(85, 0, -5), ElbowL = right and V(60, 0, 0) or V(0, 0, 0),
		}), 0.5
	end
end
ACTION.EraserRain = function(u, w)
	local sk = C.Skills.EraserRain
	if u < w + sk.count * sk.stagger + 0.6 then
		return over(BERSERK, nil, { Head = V(30, 0, 0), Chest = V(12, 0, 0), ShoulderL = V(130, 0, -60), ElbowL = V(10, 0, 0), ShoulderR = V(130, 0, 60), ElbowR = V(10, 0, 0) }), 1
	end
end
ACTION.GiganticRoar = function(u, w)
	if u < w + 1.4 then
		return over(BERSERK, { pos = V(0, 5.2, 0) }, SCREAM), 1
	end
end
-- Blink Assault: teleportdan sonra növbə ilə iki əllə yerə çırpma
ACTION.BlinkAssault = function(u, w)
	local sk = C.Skills.BlinkAssault
	if u < w then
		return over(BERSERK, { pos = V(0, 4.8, 0) }, { Chest = V(-20, 0, 0), ShoulderL = V(-40, 0, -30), ElbowL = V(70, 0, 0), ShoulderR = V(-40, 0, 30), ElbowR = V(70, 0, 0), HipL = V(30, 0, -12), KneeL = V(-45, 0, 0), HipR = V(30, 0, 12), KneeR = V(-45, 0, 0) }), 0.4
	elseif u < w + sk.count * sk.stagger + 0.3 then
		local k = ((u - w) % sk.stagger) / sk.stagger
		if k < 0.4 then
			return over(BERSERK, { pos = V(0, 4.2, 0) }, { Chest = V(-40, 0, 0), Head = V(-10, 0, 0), ShoulderL = V(55, 0, -8), ElbowL = V(0, 0, 0), ShoulderR = V(55, 0, 8), ElbowR = V(0, 0, 0), HipL = V(45, 0, -15), KneeL = V(-60, 0, 0), HipR = V(45, 0, 15), KneeR = V(-60, 0, 0) }), 1
		end
		return over(BERSERK, { pos = V(0, 5.6, 0) }, { Chest = V(15, 0, 0), Head = V(15, 0, 0), ShoulderL = V(175, 0, -12), ElbowL = V(20, 0, 0), ShoulderR = V(175, 0, 12), ElbowR = V(20, 0, 0) }), 0.6
	end
end
-- Green Nova: əllər qarşıda çarpaz (yüklənir), sonra açılıb qışqırır
ACTION.GreenNova = function(u, w)
	local sk = C.Skills.GreenNova
	if u < w then
		local shake = math.sin(u * 60) * 3
		return over(BERSERK, { pos = V(0, 4.9, 0) }, { Chest = V(25 + shake, 0, 0), Head = V(-15, 0, 0), ShoulderL = V(70, 0, 40), ElbowL = V(80, 0, 0), ShoulderR = V(70, 0, -40), ElbowR = V(80, 0, 0), HipL = V(25, 0, -15), KneeL = V(-40, 0, 0), HipR = V(25, 0, 15), KneeR = V(-40, 0, 0) }), 0.2
	elseif u < w + #sk.rings * sk.ringDelay + 0.5 then
		return over(BERSERK, { pos = V(0, 5.6, 0) }, { Chest = V(-20, 0, 0), Head = V(-30, 0, 0), ShoulderL = V(10, 0, -110), ElbowL = V(5, 0, 0), ShoulderR = V(10, 0, 110), ElbowR = V(5, 0, 0), HipL = V(0, 0, -20), HipR = V(0, 0, 20) }), 1
	end
end
-- Omega Sweep: əllər bel yanında yüklənir, sonra fırlanaraq hər tərəfə şüa
ACTION.OmegaSweep = function(u, w)
	if u < w then
		return over(BERSERK, nil, { Chest = V(0, 40, 0), ShoulderR = V(-30, 0, 20), ElbowR = V(90, 0, 0), ShoulderL = V(-30, 0, -20), ElbowL = V(90, 0, 0), HipL = V(20, 0, -15), KneeL = V(-30, 0, 0), HipR = V(20, 0, 15), KneeR = V(-30, 0, 0) }), 0.3
	elseif u < w + 0.9 then
		local k = clamp01((u - w) / 0.6)
		return over(BERSERK, { rot = V(0, -360 * ease(k), 0) }, { Chest = V(-10, -30, 0), ShoulderL = V(85, 0, -15), ElbowL = V(0, 0, 0), ShoulderR = V(85, 0, 15), ElbowR = V(0, 0, 0) }), 1
	end
end
-- Meteor Storm: əllər göyə, sonra növbə ilə aşağı itələyir
ACTION.MeteorStorm = function(u, w)
	local sk = C.Skills.MeteorStorm
	if u < w then
		return over(BERSERK, nil, { Head = V(35, 0, 0), Chest = V(15, 0, 0), ShoulderL = V(175, 0, -25), ElbowL = V(10, 0, 0), ShoulderR = V(175, 0, 25), ElbowR = V(10, 0, 0) }), 1
	elseif u < w + sk.count * sk.stagger + 0.4 then
		local right = math.floor(u / 0.18) % 2 == 0
		return over(BERSERK, nil, {
			Head = V(20, 0, 0), Chest = V(-5, right and -15 or 15, 0),
			ShoulderR = right and V(120, 0, 15) or V(170, 0, 25), ElbowR = V(0, 0, 0),
			ShoulderL = right and V(170, 0, -25) or V(120, 0, -15), ElbowL = V(0, 0, 0),
		}), 1
	end
end

-- PHASE 2 skill animasiyaları
-- Giga Eraser: iki əllə başı üstündə nəhəng kürə, sonra irəli atır
ACTION.GigaEraser = function(u, w)
	if u < w - 0.4 then
		return over(BERSERK, { pos = V(0, 5.5, 0) }, { Head = V(28, 0, 0), Chest = V(14, 0, 0), ShoulderL = V(175, 0, -28), ElbowL = V(25, 0, 0), ShoulderR = V(175, 0, 28), ElbowR = V(25, 0, 0) }), 0.6
	elseif u < w + 0.8 then
		return over(BERSERK, nil, { Chest = V(-25, 0, 0), Head = V(-5, 0, 0), ShoulderL = V(75, 0, -12), ElbowL = V(0, 0, 0), ShoulderR = V(75, 0, 12), ElbowR = V(0, 0, 0) }), 1
	end
end
-- Cosmic Cross: qollar yana açılır (xaç), bədən geri əyilib qışqırır
ACTION.CosmicCross = function(u, w)
	local sk = C.Skills.CosmicCross
	if u < w then
		local k = ease(u / w)
		return over(BERSERK, { pos = V(0, 5.3 + 2 * k, 0) }, { Chest = V(-15 + 30 * k, 0, 0), Head = V(10 * k, 0, 0), ShoulderL = V(20, 0, -40 - 50 * k), ElbowL = V(60 * (1 - k), 0, 0), ShoulderR = V(20, 0, 40 + 50 * k), ElbowR = V(60 * (1 - k), 0, 0) }), 0.4
	elseif u < w + sk.ringDelay + 0.7 then
		return over(BERSERK, { pos = V(0, 7.3, 0) }, { Chest = V(22, 0, 0), Head = V(40, 0, 0), ShoulderL = V(0, 0, -92), ElbowL = V(0, 0, 0), ShoulderR = V(0, 0, 92), ElbowR = V(0, 0, 0), HipL = V(5, 0, -10), HipR = V(5, 0, 10) }), 1
	end
end
-- Ki Dome Burst: çömbəlib güc toplayır, sonra günbəz partlayır
ACTION.KiDomeBurst = function(u, w)
	local sk = C.Skills.KiDomeBurst
	if u < w then
		local shake = math.sin(u * 70) * 3
		return over(BERSERK, { pos = V(0, 4.6, 0) }, { Chest = V(-30 + shake, 0, 0), Head = V(-20, 0, 0), ShoulderL = V(40, 0, -30), ElbowL = V(100, 0, 0), ShoulderR = V(40, 0, 30), ElbowR = V(100, 0, 0), HipL = V(35, 0, -18), KneeL = V(-55, 0, 0), HipR = V(35, 0, 18), KneeR = V(-55, 0, 0) }), 0.2
	elseif u < w + #sk.rings * sk.ringDelay + 0.5 then
		return over(BERSERK, { pos = V(0, 5.8, 0) }, { Chest = V(20, 0, 0), Head = V(40, 0, 0), ShoulderL = V(-15, 0, -100), ElbowL = V(10, 0, 0), ShoulderR = V(-15, 0, 100), ElbowR = V(10, 0, 0), HipL = V(0, 0, -20), HipR = V(0, 0, 20) }), 1
	end
end
-- Pillar Barrage: yumruqlarla yerə növbə ilə vurur, hər zərbədə sütun çıxır
ACTION.PillarBarrage = function(u, w)
	local sk = C.Skills.PillarBarrage
	if u < w then
		return over(BERSERK, { pos = V(0, 5.6, 0) }, { Head = V(25, 0, 0), Chest = V(12, 0, 0), ShoulderL = V(170, 0, -15), ElbowL = V(30, 0, 0), ShoulderR = V(170, 0, 15), ElbowR = V(30, 0, 0) }), 0.6
	elseif u < w + sk.count * sk.stagger + 0.4 then
		local right = math.floor((u - w) / sk.stagger) % 2 == 0
		return over(BERSERK, { pos = V(0, 4.3, 0) }, {
			Chest = V(-40, right and -12 or 12, 0), Head = V(-10, 0, 0),
			ShoulderR = right and V(55, 0, 8) or V(150, 0, 20), ElbowR = right and V(0, 0, 0) or V(30, 0, 0),
			ShoulderL = right and V(150, 0, -20) or V(55, 0, -8), ElbowL = right and V(30, 0, 0) or V(0, 0, 0),
			HipL = V(40, 0, -15), KneeL = V(-55, 0, 0), HipR = V(40, 0, 15), KneeR = V(-55, 0, 0),
		}), 1
	end
end

local function targetPose(t: number)
	local p, mouth = nil, 0.08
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
	elseif boss.dash or (boss.dashEnd and os.clock() - boss.dashEnd < 0.18) then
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
		if boss.action then
			local fn = ACTION[boss.action.name]
			if fn and not fn(now() - boss.action.start, boss.action.windup) then boss.action = nil end
		end
	elseif boss.action then
		local a = boss.action
		local fn = ACTION[a.name]
		if fn then p, mouth = fn(now() - a.start, a.windup) end
		if not p then boss.action = nil end
	end
	p = p or copyPose(BERSERK)
	-- nəfəs + rage titrəməsi
	local br = math.sin(t * 1.8) * 2.2
	p.Chest += V(br, 0, 0)
	if boss.raging then
		for i, n in ipairs({ "Chest", "Head", "ShoulderL", "ShoulderR" }) do
			p[n] += V(math.noise(t * 14, i) * 4, math.noise(t * 13, i + 5) * 2, 0)
		end
	end
	return p, mouth or 0.08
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

	-- pozaya yumşaq keçid
	local target, mouth = targetPose(t)
	local k = 1 - math.exp(-14 * dt)
	local cur = boss.cur
	cur.root.pos = cur.root.pos:Lerp(target.root.pos, k)
	cur.root.rot = cur.root.rot:Lerp(target.root.rot, k)
	for _, n in ipairs(BONES) do
		cur[n] = cur[n]:Lerp(target[n], k)
	end
	rig:SetPose(cur)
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

-- yerdə sürətlə genişlənən şok dalğası halqası
local function shockwave(pos: Vector3, r: number, color: Color3, dur: number?)
	dur = dur or 0.4
	local w = part(color, V(0.5, 1, 1), CFrame.new(pos.X, pos.Y - 0.4, pos.Z) * AXIS_Y, { Shape = Enum.PartType.Cylinder, Transparency = 0.2 })
	local w2 = part(Color3.new(1, 1, 1), V(0.6, 1, 1), CFrame.new(pos.X, pos.Y - 0.38, pos.Z) * AXIS_Y, { Shape = Enum.PartType.Cylinder, Transparency = 0.5 })
	local t0 = os.clock()
	table.insert(live, function()
		local k = (os.clock() - t0) / dur
		if k >= 1 then w:Destroy(); w2:Destroy(); return false end
		local d = r * 2 * (1 - (1 - k) ^ 2)
		w.Size = V(0.5 + 2 * (1 - k), d, d)
		w.Transparency = 0.2 + 0.8 * k
		w2.Size = V(0.6, d * 0.92, d * 0.92)
		w2.Transparency = 0.5 + 0.5 * k
		return true
	end)
end

local function explosion(pos: Vector3, r: number, color: Color3, noLight: boolean?)
	local ball = part(color, V(1, 1, 1), CFrame.new(pos), { Shape = Enum.PartType.Ball, Transparency = 0.1 })
	local core = part(Color3.new(1, 1, 1), V(1, 1, 1), CFrame.new(pos), { Shape = Enum.PartType.Ball, Transparency = 0.05 })
	local ring = part(color, V(0.4, 1, 1), CFrame.new(pos + V(0, 0.3, 0)) * AXIS_Y, { Shape = Enum.PartType.Cylinder, Transparency = 0.2 })
	debris(pos, r, color)
	if r >= 10 then shockwave(pos, r * 1.6, color) end
	local light = Instance.new("PointLight")
	light.Color = color
	light.Range = r * 2
	light.Brightness = noLight and 0 or 6
	light.Enabled = not noLight
	light.Parent = core
	local t0 = os.clock()
	table.insert(live, function()
		local k = (os.clock() - t0) / 0.6
		if k >= 1 then
			ball:Destroy(); core:Destroy(); ring:Destroy()
			return false
		end
		local e = 1 - (1 - k) ^ 3
		local d = r * 2 * (0.3 + 0.8 * e)
		ball.Size = V(d, d, d)
		ball.Transparency = 0.1 + 0.9 * k
		local cd = d * 0.55 * (1 - k)
		core.Size = V(cd, cd, cd)
		core.Transparency = 0.05 + 0.95 * k
		local rd = r * 2.6 * e
		ring.Size = V(0.4, rd, rd)
		ring.Transparency = 0.2 + 0.8 * k
		light.Brightness = 6 * (1 - k)
		return true
	end)
	shakeNear(pos, r * 4, math.min(2.5, r / 10), 0.5)
end

-- yerdə zona: kontur + dolan hissə (zərbəyə qədər)
local function circleTelegraph(c: Vector3, r: number, t0: number, t1: number, color: Color3)
	local edge = part(color, V(0.2, r * 2, r * 2), CFrame.new(c + V(0, 0.22, 0)) * AXIS_Y, { Shape = Enum.PartType.Cylinder, Transparency = 0.65 })
	local fill = part(color, V(0.25, 0.1, 0.1), CFrame.new(c + V(0, 0.25, 0)) * AXIS_Y, { Shape = Enum.PartType.Cylinder, Transparency = 0.35 })
	table.insert(live, function(n)
		local k = (n - t0) / (t1 - t0)
		if k >= 1 then
			edge:Destroy(); fill:Destroy()
			return false
		end
		local d = math.max(0.1, r * 2 * clamp01(k))
		fill.Size = V(0.25, d, d)
		edge.Transparency = 0.45 + 0.25 * math.sin(os.clock() * 14)
		return true
	end)
end

local function ringTelegraph(c: Vector3, r0: number, r1: number, t0: number, t1: number, color: Color3)
	local outer = part(color, V(0.2, r1 * 2, r1 * 2), CFrame.new(c + V(0, 0.22, 0)) * AXIS_Y, { Shape = Enum.PartType.Cylinder, Transparency = 0.7 })
	local inner = part(Color3.fromRGB(40, 40, 40), V(0.24, r0 * 2, r0 * 2), CFrame.new(c + V(0, 0.24, 0)) * AXIS_Y, { Shape = Enum.PartType.Cylinder, Transparency = 0.4, Material = Enum.Material.SmoothPlastic })
	local wave = part(color, V(0.3, r0 * 2, r0 * 2), CFrame.new(c + V(0, 0.2, 0)) * AXIS_Y, { Shape = Enum.PartType.Cylinder, Transparency = 0.4 })
	table.insert(live, function(n)
		local k = (n - t0) / (t1 - t0)
		if k >= 1 then
			outer:Destroy(); inner:Destroy(); wave:Destroy()
			return false
		end
		local d = (r0 + (r1 - r0) * clamp01(k)) * 2
		wave.Size = V(0.3, d, d)
		outer.Transparency = 0.5 + 0.25 * math.sin(os.clock() * 14)
		return true
	end)
end

local function lineTelegraph(o: Vector3, d: Vector3, len: number, w: number, t0: number, t1: number, color: Color3)
	local base = CFrame.lookAt(o + V(0, 0.25, 0), o + V(0, 0.25, 0) + d)
	local edge = part(color, V(w, 0.2, len), base * CFrame.new(0, 0, -len / 2), { Transparency = 0.65 })
	local fill = part(color, V(w * 0.9, 0.25, 0.1), base, { Transparency = 0.35 })
	table.insert(live, function(n)
		local k = (n - t0) / (t1 - t0)
		if k >= 1 then
			edge:Destroy(); fill:Destroy()
			return false
		end
		local l = math.max(0.1, len * clamp01(k))
		fill.Size = V(w * 0.9, 0.25, l)
		fill.CFrame = base * CFrame.new(0, 0, -l / 2)
		edge.Transparency = 0.45 + 0.25 * math.sin(os.clock() * 14)
		return true
	end)
end

-- bossun əlindən hədəfə uçan Ki kürəsi
local function projectile(fromFn: () -> Vector3, to: Vector3, t0: number, t1: number, size: number, color: Color3, grow: number?)
	local ball = part(color, V(size, size, size), CFrame.new(fromFn()), { Shape = Enum.PartType.Ball, Transparency = 0.05 })
	local glow = Instance.new("PointLight")
	glow.Color = color
	glow.Range = size * 4
	glow.Brightness = 3
	glow.Parent = ball
	local growEnd = grow or t0
	table.insert(live, function(n)
		if n >= t1 then
			ball:Destroy()
			return false
		end
		if n < growEnd then
			local k = clamp01((n - (growEnd - 1.6)) / 1.6)
			local d = size * (0.2 + 0.8 * k)
			ball.Size = V(d, d, d)
			ball.CFrame = CFrame.new(fromFn())
		else
			local k = clamp01((n - growEnd) / (t1 - growEnd))
			ball.Size = V(size, size, size)
			ball.CFrame = CFrame.new(fromFn():Lerp(to, k * k))
		end
		return true
	end)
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

-- windup zamanı yüklənən Ki kürəsi + içəri çəkilən hissəciklər
local function charge(fromFn: () -> Vector3, t0: number, t1: number, size: number, color: Color3)
	local ball = part(color, V(0.3, 0.3, 0.3), CFrame.new(fromFn()), { Shape = Enum.PartType.Ball, Transparency = 0.15 })
	local core = part(Color3.new(1, 1, 1), V(0.2, 0.2, 0.2), CFrame.new(fromFn()), { Shape = Enum.PartType.Ball, Transparency = 0.05 })
	local light = Instance.new("PointLight")
	light.Color = color
	light.Range = size * 3
	light.Brightness = 4
	light.Parent = core
	local motes = {}
	for i = 1, 10 do
		local m = part(i % 3 == 0 and Color3.new(1, 1, 1) or color, V(0.35, 0.35, 1.4), CFrame.new(fromFn()))
		table.insert(motes, { p = m, dir = V(math.random() - 0.5, math.random() - 0.5, math.random() - 0.5).Unit, ph = math.random() })
	end
	table.insert(live, function(n)
		if n >= t1 or not boss then
			ball:Destroy(); core:Destroy()
			for _, m in ipairs(motes) do m.p:Destroy() end
			return false
		end
		local k = clamp01((n - t0) / math.max(0.05, t1 - t0))
		local c = fromFn()
		local d = size * (0.15 + 0.85 * ease(k)) * (1 + math.sin(os.clock() * 40) * 0.06)
		ball.Size = V(d, d, d)
		ball.CFrame = CFrame.new(c)
		core.Size = V(d * 0.55, d * 0.55, d * 0.55)
		core.CFrame = ball.CFrame
		light.Brightness = 2 + 6 * k
		for _, m in ipairs(motes) do
			local f = (os.clock() * 2.2 + m.ph) % 1
			local p = c + m.dir * (size * 2.5 * (1 - f) + d * 0.4)
			m.p.CFrame = CFrame.lookAt(p, c)
			m.p.Transparency = 0.2 + 0.8 * f
		end
		return true
	end)
end

-- Ki şüası: əsas silindr + ağ nüvə + boyunca axan halqalar
local function beam(from: Vector3, to: Vector3, w: number, color: Color3, dur: number?)
	dur = dur or 0.7
	local len = (to - from).Magnitude
	local look = CFrame.lookAt(from, to)
	local cf = look * CFrame.new(0, 0, -len / 2) * CFrame.Angles(0, math.pi / 2, 0)
	local b = part(color, V(len, w, w), cf, { Shape = Enum.PartType.Cylinder, Transparency = 0.15 })
	local core = part(Color3.new(1, 1, 1), V(len, w * 0.4, w * 0.4), cf, { Shape = Enum.PartType.Cylinder, Transparency = 0.05 })
	local rings = {}
	for i = 1, 5 do
		rings[i] = part(color, V(0.5, w * 1.6, w * 1.6), look, { Shape = Enum.PartType.Cylinder, Transparency = 0.4 })
	end
	local t0 = os.clock()
	table.insert(live, function()
		local u = os.clock() - t0
		local k = u / dur
		if k >= 1 then
			b:Destroy(); core:Destroy()
			for _, r in ipairs(rings) do r:Destroy() end
			return false
		end
		local pulse = 1 + math.sin(u * 50) * 0.08
		local ww = w * pulse * (1 - k * 0.6)
		b.Size = V(len, ww, ww)
		core.Size = V(len, ww * 0.4, ww * 0.4)
		b.Transparency = 0.15 + 0.85 * k
		core.Transparency = 0.05 + 0.95 * k
		for i, r in ipairs(rings) do
			local f = (u * 2.5 + i / #rings) % 1
			r.CFrame = look * CFrame.new(0, 0, -len * f) * CFrame.Angles(0, math.pi / 2, 0) * CFrame.Angles(u * 10, 0, 0)
			r.Transparency = 0.4 + 0.6 * math.max(k, 1 - math.sin(f * math.pi))
		end
		return true
	end)
end

-- Phase 2: yerdən göyə çıxan yaşıl Ki sütunu (Pillar Barrage)
local function kiPillar(c: Vector3, r: number)
	local H = 140
	local col = part(GREEN, V(1, r * 1.4, r * 1.4), CFrame.new(c) * AXIS_Y, { Shape = Enum.PartType.Cylinder, Transparency = 0.3 })
	local core = part(Color3.new(1, 1, 1), V(1, r * 0.5, r * 0.5), CFrame.new(c) * AXIS_Y, { Shape = Enum.PartType.Cylinder, Transparency = 0.1 })
	local t0 = os.clock()
	table.insert(live, function()
		local k = (os.clock() - t0) / 0.9
		if k >= 1 then col:Destroy(); core:Destroy(); return false end
		local h = H * (1 - (1 - math.min(1, k * 3)) ^ 3)
		local w = r * 1.4 * (1 - k * 0.7)
		col.Size = V(h, w, w)
		col.CFrame = CFrame.new(c + V(0, h / 2, 0)) * AXIS_Y
		col.Transparency = 0.3 + 0.7 * k
		core.Size = V(h, w * 0.35, w * 0.35)
		core.CFrame = col.CFrame
		core.Transparency = 0.1 + 0.9 * k
		return true
	end)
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
	for _, s in ipairs(data.shapes or {}) do
		if s.kind == "circle" then
			circleTelegraph(s.c, s.r, data.start, s.t, color)
		elseif s.kind == "ring" then
			ringTelegraph(s.c, s.r0, s.r1, data.start, s.t, color)
		else
			lineTelegraph(s.o, s.d, s.len, s.w, data.start, s.t, color)
		end
		-- zərbə anında VFX
		local shape = s
		task.delay(math.max(0, s.t - now()), function()
			if shape.kind == "circle" then
				explosion(shape.c + V(0, 1, 0), shape.r, GREEN)
				if data.name == "PillarBarrage" then
					kiPillar(shape.c, shape.r)
				elseif data.name == "GigaEraser" then
					shockwave(shape.c + V(0, 1, 0), shape.r * 1.5, GREEN, 0.6)
					shakeNear(shape.c, shape.r * 4, 3, 1.2)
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
				shockwave(shape.c + V(0, 1, 0), shape.r1, GREEN, 0.35)
				shakeNear(shape.c, shape.r1 * 2, 1.8, 0.5)
			else
				local finish = shape.o + shape.d * shape.len
				if data.name == "OmegaBlaster" or data.name == "OmegaSweep" or data.name == "CosmicCross" then
					-- şüa
					local from = (boss and boss.rig:ChestPoint()) or (shape.o + V(0, 8, 0))
					beam(from, finish + V(0, 2, 0), shape.w, GREEN, data.name == "OmegaSweep" and 0.55 or 0.8)
					explosion(finish + V(0, 1, 0), shape.w, GREEN)
					for i = 1, 3 do
						debris(shape.o + shape.d * (shape.len * i / 4) + V(0, 1, 0), shape.w * 0.5, GREEN)
					end
					shakeNear(finish, 60, 1.5, 0.6)
				else
					-- Lariat: yaşıl iz + toz
					for i = 1, 5 do
						explosion(shape.o + shape.d * (shape.len * i / 5) + V(0, 1, 0), shape.w * 0.45, GREEN)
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
	if kind == "Skill" and type(data) == "table" then
		local ok, err = pcall(onSkill, data)
		if not ok then warn("[LegendaryFight] " .. tostring(err)) end
	elseif kind == "Rage" then
		shake(2, 1)
	elseif kind == "Phase2" then
		-- dirilmə: böyük yaşıl partlayış + şok dalğası
		shake(2.5, 1.2)
		if boss then
			local c = boss.rig:ChestPoint()
			explosion(c, 18, GREEN)
			shockwave(boss.cf.Position + V(0, 1, 0), 90, GREEN, 0.8)
		end
	elseif kind == "Defeat" then
		shake(3, 1.5)
		if boss then
			for i = 0, 7 do
				task.delay(i * 0.25, function()
					if boss then explosion(boss.rig:ChestPoint() + V(math.random(-6, 6), math.random(-3, 5), math.random(-6, 6)), 6, GREEN) end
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
