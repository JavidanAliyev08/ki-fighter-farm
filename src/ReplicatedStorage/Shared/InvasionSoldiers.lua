-- ModuleScript: ReplicatedStorage/Shared/InvasionSoldiers
-- Frieza Force soldiers in the same art as the fighters: pieces of the Studio mesh library
-- (Shared.FighterBuilder.AsterMeshes, codes explained in FusionDesigns) on the FighterRig v2 skeleton,
-- plus a legion kit made of parts (arm cannon, scouter, helmet).
--   Soldiers.Ready() -> boolean                     the mesh library is in the place
--   Soldiers.New(look, elite) -> soldier?           { model, cap, scale }, feet at the pivot
--   Soldiers.Stance(t, ph) -> pose                  cannon forward, breathing; Run / Shoot / Crouch / Hurt change it
--   soldier:Apply(pose, feetCF)                     moves all parts
--   Soldiers.NewBoss() -> soldier?                  Golden Frieza = the LordBast fighter, as in FriezaCutscene (boss = true);
--                                                   BossStance / BossShoot are its poses
-- Server (Invasion.server.lua) walks an invisible Humanoid with attributes SoldierLook / SoldierElite / SoldierBoss;
-- InvasionSoldiers.client.lua and FriezaCutscene.client.lua draw the body.
local Shared = script.Parent
local Rig = require(Shared:WaitForChild("FighterRig"))

local V, A, AT = Vector3.new, CFrame.Angles, CFrame.new
local RGB = Color3.fromRGB
local INK, WHITE, STEEL = RGB(14, 18, 44), RGB(214, 224, 240), RGB(120, 134, 168)
local TRIM, TRIM_E = RGB(60, 120, 235), RGB(250, 190, 60)
local GLASS, GLASS_E = RGB(70, 235, 170), RGB(255, 90, 80)

local Soldiers = {}
Soldiers.__index = Soldiers

-- head = F number, width = shoulder width, scouter / helmet = parts worn on the head
Soldiers.Looks = {
	{ head = 24, width = 1.04, helmet = true },
	{ head = 63, width = 0.94, scouter = true },
	{ head = 38, width = 1.0, scouter = true },
	{ head = 55, width = 1.08, scouter = true },
	{ head = 17, width = 0.97 }, -- the sculpt already has a visor
	{ head = 61, width = 1.0, helmet = true },
}
local UNIFORM = { torso = 54, kit = 10, scale = 0.88 }
local UNIFORM_ELITE = { torso = 35, kit = 5, scale = 1.02 }

-- where a shot leaves the cannon, measured from the feet, before scale
Soldiers.Muzzle = V(-1.3, 4.5, -3.2)
function Soldiers.ScaleOf(elite: boolean?): number
	return (elite and UNIFORM_ELITE or UNIFORM).scale
end

-- the boss floats this high; its shots leave the right hand
Soldiers.BossScale = 1.57
Soldiers.BossHover = 0.7
Soldiers.BossMuzzle = V(0.7, 5.7, -3.0)

local function bank(): Instance?
	local b = Shared:FindFirstChild("FighterBuilder")
	return b and b:FindFirstChild("AsterMeshes")
end

function Soldiers.Ready(): boolean
	local b = bank()
	return b ~= nil and b:FindFirstChild("F54T") ~= nil
end

function Soldiers.New(look: number, elite: boolean?)
	local lib = bank()
	if not lib then return nil end
	local d = Soldiers.Looks[(look - 1) % #Soldiers.Looks + 1]
	local uni = elite and UNIFORM_ELITE or UNIFORM
	local m = Instance.new("Model")
	m.Name = elite and "EliteBody" or "SoldierBody"
	m.WorldPivot = CFrame.identity
	m:SetAttribute("Rig", Rig.Version)

	local function piece(code: string, name: string, bone: string, x: number?): BasePart?
		local src = lib:FindFirstChild(code)
		if not src or not src:IsA("MeshPart") then return nil end
		local p = src:Clone()
		p.Name = name
		p.CFrame += V(x or 0, 0, 0)
		p:SetAttribute("Bone", bone)
		p.Parent = m
		return p
	end
	local function part(name: string, bone: string, size: Vector3, cf: CFrame, color: Color3, props: { [string]: any }?): BasePart
		local p = Instance.new("Part")
		p.Name, p.Size, p.CFrame, p.Color = name, size, cf, color
		p.Material = Enum.Material.SmoothPlastic
		p.TopSurface, p.BottomSurface = Enum.SurfaceType.Smooth, Enum.SurfaceType.Smooth
		for k, v in pairs(props or {}) do (p :: any)[k] = v end
		p:SetAttribute("Bone", bone)
		p.Parent = m
		return p
	end
	local function F(n: number, c: string): string return ("F%02d%s"):format(n, c) end
	local K = ("K%02d"):format(uni.kit)

	piece(F(d.head, "H"), "Head", "Head")
	piece(F(uni.torso, "T"), "UpperTorso", "Chest")
	local hips = piece(K .. "P", "LowerTorso", "Pelvis")
	if hips then hips.Size *= V(math.clamp(d.width, 0.919, 1.112), 1, 1) end
	local ax = 0.96 * d.width + 0.41
	for _, s in ipairs({ -1, 1 }) do
		local n = s > 0 and "R" or "L"
		piece(K .. "U", "Thigh", "ULeg" .. n, 0.525 * s)
		piece(K .. "S", "Shin", "LLeg" .. n, 0.525 * s)
		piece(K .. "F", "Boot", "Foot" .. n, 0.525 * s)
		piece(K .. "A", "UpperArm", "UArm" .. n, ax * s)
		piece(F(uni.torso, "Q"), "Pauldron", "UArm" .. n, ax * s)
		piece(K .. n, "Forearm", "LArm" .. n, ax * s)
	end

	local NEON = { Material = Enum.Material.Neon }
	local trim, glass = elite and TRIM_E or TRIM, elite and GLASS_E or GLASS
	-- arm cannon over the left forearm: the arm points down at rest, so the muzzle is at the bottom
	local CYL = A(0, 0, math.pi / 2)
	local function ring(name: string, y: number, dia: number, h: number, color: Color3, props: any?)
		local p = part(name, "LArmL", V(h, dia, dia), AT(-ax, y, 0) * CYL, color, props)
		;(p :: any).Shape = Enum.PartType.Cylinder
	end
	ring("CannonBack", 3.2, 1.2, 0.14, INK)
	ring("Cannon", 2.72, 1.12, 0.84, WHITE)
	ring("CannonBand", 2.86, 1.18, 0.16, trim)
	ring("CannonNeck", 2.2, 0.98, 0.24, INK)
	ring("CannonMuzzle", 1.92, 1.16, 0.36, STEEL)
	ring("CannonGlow", 1.73, 0.78, 0.06, glass, NEON)

	-- collar: hides the human neck that is part of the torso sculpt
	part("Collar", "Chest", V(1.0, 0.34, 0.96), AT(0, 5.26, -0.02), INK)

	local HY = 6.0
	if d.scouter then
		-- ear cup on the right side, lens in front of the right eye
		part("ScouterCup", "Head", V(0.22, 0.52, 0.5), AT(0.9, HY, -0.02), INK)
		part("ScouterCap", "Head", V(0.12, 0.34, 0.32), AT(1.02, HY, -0.02), WHITE)
		part("ScouterArm", "Head", V(0.1, 0.12, 0.9), AT(0.9, HY + 0.08, -0.46), INK)
		part("ScouterFrame", "Head", V(0.6, 0.42, 0.05), AT(0.56, HY + 0.02, -0.92) * A(0, -0.12, 0), INK)
		part("ScouterLens", "Head", V(0.5, 0.32, 0.07), AT(0.56, HY + 0.02, -0.935) * A(0, -0.12, 0), glass, { Material = Enum.Material.Neon, Transparency = 0.15 })
	end
	if d.helmet then
		-- faceted shell over the skull, open face
		part("HelmetTop", "Head", V(1.3, 0.3, 1.2), AT(0, HY + 0.98, 0.02), WHITE)
		part("HelmetDome", "Head", V(1.74, 0.42, 1.62), AT(0, HY + 0.68, 0.02), WHITE)
		part("HelmetBack", "Head", V(1.7, 1.1, 0.5), AT(0, HY + 0.02, 0.62), WHITE)
		part("HelmetRim", "Head", V(1.82, 0.14, 1.72), AT(0, HY + 0.42, 0.0), INK)
		part("HelmetCrest", "Head", V(0.3, 0.2, 1.5), AT(0, HY + 1.06, 0.06), trim)
		part("HelmetGemSet", "Head", V(0.34, 0.34, 0.1), AT(0, HY + 0.68, -0.8) * A(0, 0, math.pi / 4), INK)
		part("HelmetGem", "Head", V(0.23, 0.23, 0.14), AT(0, HY + 0.68, -0.81) * A(0, 0, math.pi / 4), glass, NEON)
		for _, s in ipairs({ -1, 1 }) do
			part("HelmetCheek", "Head", V(0.16, 0.9, 0.9), AT(0.9 * s, HY - 0.02, 0.1), WHITE)
			part("HelmetEar", "Head", V(0.14, 0.44, 0.44), AT(1.0 * s, HY - 0.02, 0.08) * A(math.pi / 4, 0, 0), INK)
			part("HelmetEarGem", "Head", V(0.16, 0.24, 0.24), AT(1.02 * s, HY - 0.02, 0.08) * A(math.pi / 4, 0, 0), trim)
		end
	end

	for _, p in ipairs(m:GetChildren()) do
		if p:IsA("BasePart") then
			p.Anchored, p.CanCollide, p.CanTouch, p.CanQuery, p.Massless = true, false, false, false, true
		end
	end
	m:ScaleTo(uni.scale)
	local cap = Rig.Capture(m)
	if not cap then return nil end
	return setmetatable({ model = m, cap = cap, scale = uni.scale, solved = {}, frames = {} }, Soldiers)
end

function Soldiers.NewBoss()
	local ok, m = pcall(function() return (require(Shared:WaitForChild("FighterBuilder")) :: any).Build("LordBast", 1) end)
	if not ok or not m then return nil end
	game:GetService("CollectionService"):RemoveTag(m, "KFF_Fighter")
	m.Name = "BossBody"
	m:ScaleTo(Soldiers.BossScale)
	m:PivotTo(CFrame.identity)
	-- only the body: label, floor ring and aura ball would stay behind
	for _, d in ipairs(m:GetChildren()) do
		if d:IsA("BillboardGui") or (d:IsA("BasePart") and not d:GetAttribute("Bone") and d ~= m.PrimaryPart) then d:Destroy() end
	end
	local cap = Rig.Capture(m)
	if not cap then m:Destroy() return nil end
	local chest = m:FindFirstChild("UpperTorso")
	if chest then
		local e = Instance.new("ParticleEmitter") -- golden ki
		e.Color = ColorSequence.new(RGB(255, 225, 120), RGB(255, 170, 40))
		e.LightEmission, e.Rate = 1, 16
		e.Size = NumberSequence.new(0.45, 0)
		e.Transparency = NumberSequence.new(0.25, 1)
		e.Lifetime, e.Speed = NumberRange.new(0.6, 1.1), NumberRange.new(2, 5)
		e.SpreadAngle = Vector2.new(35, 35)
		e.Parent = chest
		local l = Instance.new("PointLight")
		l.Color, l.Range, l.Brightness = RGB(255, 205, 90), 16, 1.2
		l.Parent = chest
	end
	return setmetatable({ model = m, cap = cap, scale = Soldiers.BossScale, boss = true, solved = {}, frames = {} }, Soldiers)
end

function Soldiers:Apply(pose, feet: CFrame)
	self.cap.base = feet
	Rig.Frames(self.cap, Rig.Solve(pose, self.solved), self.frames)
	workspace:BulkMoveTo(self.cap.parts, self.frames, Enum.BulkMoveMode.FireCFrameChanged)
end

---------------------------------------------------------------- poses
function Soldiers.Stance(t: number, ph: number)
	local p = Rig.GuardPose()
	local br, sway = math.sin(t * 2.1 + ph), math.sin(t * 1.1 + ph)
	p.pel += V(sway * 0.08, br * 0.04 + 0.08, 0)
	p.chest += V(br * 0.03, -0.05 + sway * 0.05, 0)
	p.head += V(0, math.sin(t * 0.6 + ph) * 0.2, 0)
	p.uaL, p.laL = V(0.95 + br * 0.04, 0, -0.06), V(0.5, 0, 0.08) -- cannon arm
	p.uaR, p.laR = V(0.35 + br * 0.04, 0, 0.28), V(1.35, 0, -0.15)
	return p
end

function Soldiers.Run(p, t: number, speed: number, ph: number)
	local k = math.clamp(speed / 12, 0, 1)
	if k < 0.08 then return end
	local w = math.sin(t * 11 + ph)
	p.fR += V(0, math.max(0, w) * 0.6 * k, w * 0.8 * k)
	p.fL += V(0, math.max(0, -w) * 0.6 * k, -w * 0.8 * k)
	p.pel += V(0, math.abs(math.cos(t * 11 + ph)) * 0.12 * k, 0)
	p.chest += V(-0.18 * k, w * 0.12 * k, 0)
	p.uaR += V(-w * 0.6 * k, 0, 0)
end

-- u = seconds since the shot: arm straight, then the recoil
function Soldiers.Shoot(p, u: number)
	local k = u < 0.5 and 1 or 1 - math.clamp((u - 0.5) / 0.3, 0, 1)
	p.uaL, p.laL = p.uaL:Lerp(V(1.5, 0, 0.04), k), p.laL:Lerp(V(0.06, 0, 0), k)
	local kick = math.exp(-u * 9) * math.min(1, u * 30)
	p.uaL += V(0.45 * kick, 0, 0)
	p.chest += V(0.16 * kick, -0.2 * k, 0)
	p.pel += V(0, 0, 0.18 * kick)
end

-- arms crossed, floating; leans into its flight
function Soldiers.BossStance(t: number, speed: number)
	local p = Rig.RestPose()
	local br, k = math.sin(t * 1.6), math.clamp(speed / 10, 0, 1)
	p.pel = V(0, Soldiers.BossHover + br * 0.12, 0)
	p.pelR = V(-0.22 * k, 0, 0)
	p.chest = V(-0.04 + br * 0.02, 0, 0)
	p.head = V(-0.1 + 0.2 * k, math.sin(t * 0.5) * 0.12, 0)
	p.uaR, p.laR = V(0.35, 0.6, -0.2), V(1.5, 0, 0)
	p.uaL, p.laL = V(0.35, -0.6, 0.2), V(1.5, 0, 0)
	p.fR = V(0.45, 1.0 + br * 0.1, 0.25 + 0.6 * k)
	p.fL = V(-0.45, 1.25 + br * 0.1, 0.05 + 0.6 * k)
	p.frR, p.frL = V(-0.5, 0, 0), V(-0.6, 0, 0)
	return p
end

-- right arm snaps out of the crossed arms and points at the target
function Soldiers.BossShoot(p, u: number)
	local k = u < 0.45 and 1 or 1 - math.clamp((u - 0.45) / 0.35, 0, 1)
	local kick = math.exp(-u * 9) * math.min(1, u * 30)
	p.uaR, p.laR = p.uaR:Lerp(V(1.5 + 0.35 * kick, 0, -0.04), k), p.laR:Lerp(V(0.06, 0, 0), k)
	p.uaL, p.laL = p.uaL:Lerp(V(-0.1, 0, -0.25), k), p.laL:Lerp(V(0.4, 0, 0), k)
	p.chest += V(0.1 * kick, 0.25 * k, 0)
end

function Soldiers.Hurt(p, u: number)
	local e = math.exp(-u * 7) * math.sin(math.min(u * 22, math.pi / 2 + u * 4))
	p.chest += V(0.5 * e, 0.2 * e, 0)
	p.head += V(0.45 * e, 0, 0.15 * e)
	p.uaR += V(0, 0, 0.5 * e)
	p.pel += V(0, -0.1 * e, 0.35 * e)
end

function Soldiers.Crouch(p, k: number) -- landing: 1 = deep
	p.pel += V(0, -0.95 * k, 0)
	p.chest += V(-0.5 * k, 0, 0)
	p.head += V(0.3 * k, 0, 0)
end

return Soldiers
