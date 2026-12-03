-- ModuleScript: ReplicatedStorage/Shared/LegendaryBossRig
-- "The Legendary Super Saiyan" boss modeli: part-lardan qurulmuş sümüklü (FK) rig. Server (fight boss) və
-- client (cutscene) eyni modeli qurur. Bütün hissələr anchored; animasiya = poza (sümük bucaqları) + Update().
--
--   local rig = Rig.new(parent, originCFrame, { noArmor = false })
--   rig:SetPose(pose)                       -- pose = { root = { pos = V3, rot = V3(deg) }, Chest = V3(deg), ... }
--   rig:SetState({ s, b, hair, eyeOpen, eyeGlow, mouth, aura })
--   rig:Update()                            -- sümükləri hesablayır, hissələri yerləşdirir
--   rig:BreakArmor() -> { BasePart }        -- zireh hissələri qopub fizika ilə uçur
--
-- Oxlar: origin = ayaqların altı, boss origin-in -Z istiqamətinə baxır. Sağ = +X.
-- Bucaq işarələri: Shoulder/Hip/Elbow X+ = irəli qaldır, Knee X- = dizi bük, ShoulderL Z- / ShoulderR Z+ = qolu yana aç,
-- Chest X- = irəli əyil, X+ = arxaya əyil, Head X+ = başı arxaya at (yuxarı bax).
-- State: s = boy çarpanı (1 -> 1.35), b = əzələ (1 -> 1.3), hair = 0 qara -> 1 yaşıl Berserker,
-- eyeOpen 0..1, eyeGlow 0..1 (bəbəklər itir, gözlər parlayır), mouth 0..1 (nərə), aura 0..1.6.
local Rig = {}
Rig.__index = Rig

local V = Vector3.new
local RGB = Color3.fromRGB
local rad = math.rad

local function A(x: number, y: number, z: number): CFrame
	return CFrame.Angles(rad(x), rad(y), rad(z))
end
local AXIS_Y = CFrame.Angles(0, 0, math.pi / 2) -- Cylinder oxu X -> Y

Rig.ROOT_Y = 5.4

local SKIN = RGB(196, 140, 98)
local SKIN_DARK = SKIN:Lerp(RGB(60, 35, 25), 0.12)
local PANTS = RGB(236, 233, 226)
local SASH = RGB(165, 28, 38)
local GOLD = RGB(255, 196, 60)
local ARMOR = RGB(52, 48, 60)
local ARMOR_TRIM = RGB(140, 30, 40)
local BOOT = RGB(40, 36, 44)
local HAIR_BASE = RGB(22, 20, 24)
local HAIR_BERSERK = RGB(150, 255, 105)
local GREEN = RGB(80, 255, 110)
local WHITE = RGB(250, 250, 250)

Rig.Colors = { Green = GREEN, Hair = HAIR_BERSERK, Gold = GOLD }

---------------------------------------------------------------- skelet
-- { ad, valideyn, ofset (valideynin lokal fəzasında), wide = əzələ ilə genişlənir }
local BONES = {
	{ name = "Pelvis" },
	{ name = "Chest", parent = "Pelvis", offset = V(0, 0.8, 0) },
	{ name = "Neck", parent = "Chest", offset = V(0, 3.05, 0) },
	{ name = "Head", parent = "Neck", offset = V(0, 0.45, 0) },
	{ name = "ShoulderL", parent = "Chest", offset = V(-1.95, 2.55, 0), wide = true },
	{ name = "ElbowL", parent = "ShoulderL", offset = V(0, -2.2, 0) },
	{ name = "ShoulderR", parent = "Chest", offset = V(1.95, 2.55, 0), wide = true },
	{ name = "ElbowR", parent = "ShoulderR", offset = V(0, -2.2, 0) },
	{ name = "HipL", parent = "Pelvis", offset = V(-0.78, -0.15, 0) },
	{ name = "KneeL", parent = "HipL", offset = V(0, -2.4, 0) },
	{ name = "HipR", parent = "Pelvis", offset = V(0.78, -0.15, 0) },
	{ name = "KneeR", parent = "HipR", offset = V(0, -2.4, 0) },
}
Rig.Bones = BONES

---------------------------------------------------------------- hissələr
local PARTS = {}
-- opts: shape, material, muscle (əzələ ilə genişlənir), axisY (silindr Y oxu boyunca), flag, class, transparency
local function P(bone: string, name: string, size: Vector3, cf: CFrame, color: Color3, opts: { [string]: any }?)
	local spec = { bone = bone, name = name, size = size, cf = cf, color = color }
	for k, v in pairs(opts or {}) do
		spec[k] = v
	end
	table.insert(PARTS, spec)
end
local BALL = Enum.PartType.Ball
local CYL = Enum.PartType.Cylinder
local FABRIC = Enum.Material.Fabric
local METAL = Enum.Material.Metal
local NEON = Enum.Material.Neon

-- Çanaq: enli ağ şalvar, qırmızı qurşaq, qızıl kəmər
P("Pelvis", "Hips", V(2.7, 1.15, 1.65), CFrame.new(0, 0.15, 0), PANTS, { material = FABRIC, muscle = true })
P("Pelvis", "Sash", V(2.95, 0.55, 1.8), CFrame.new(0, 0.68, 0), SASH, { material = FABRIC, muscle = true })
P("Pelvis", "SashTail1", V(0.55, 1.5, 0.14), CFrame.new(-0.6, -0.1, -0.92) * A(0, 0, 8), SASH, { material = FABRIC })
P("Pelvis", "SashTail2", V(0.5, 1.25, 0.14), CFrame.new(-0.12, -0.05, -0.92) * A(0, 0, -6), SASH, { material = FABRIC })
P("Pelvis", "Belt", V(3.0, 0.22, 1.85), CFrame.new(0, 0.98, 0), GOLD, { material = METAL, muscle = true })
P("Pelvis", "BeltGem", V(0.42, 0.42, 0.42), CFrame.new(0, 0.98, -0.95), RGB(255, 60, 60), { shape = BALL, material = NEON })

-- Gövdə: qarın, press, döş qəfəsi, döşlər, enli kürək, trapesiya, boyunluq
P("Chest", "Abdomen", V(2.35, 1.5, 1.45), CFrame.new(0, 0.75, 0), SKIN, { muscle = true })
for row = 0, 2 do
	for _, sx in ipairs({ -1, 1 }) do
		P("Chest", "Abs" .. row .. (sx < 0 and "L" or "R"), V(0.62, 0.42, 0.22), CFrame.new(0.34 * sx, 0.38 + row * 0.47, -0.72), SKIN_DARK, { muscle = true })
	end
end
P("Chest", "Ribcage", V(3.15, 1.95, 1.85), CFrame.new(0, 2.15, 0), SKIN, { muscle = true })
for _, sx in ipairs({ -1, 1 }) do
	P("Chest", "Pec" .. (sx < 0 and "L" or "R"), V(1.5, 0.95, 0.6), CFrame.new(0.74 * sx, 2.4, -0.82), SKIN, { muscle = true })
end
P("Chest", "Lats", V(3.75, 1.25, 1.4), CFrame.new(0, 2.45, 0.18), SKIN, { muscle = true })
P("Chest", "Trap", V(2.2, 0.75, 1.25), CFrame.new(0, 3.0, 0.15), SKIN, { muscle = true })
P("Chest", "Necklace", V(0.35, 2.3, 2.3), CFrame.new(0, 3.1, -0.02) * AXIS_Y, GOLD, { shape = CYL, material = METAL, muscle = true, axisY = true })
P("Chest", "Scar1", V(0.9, 0.07, 0.05), CFrame.new(0.45, 0.95, -0.75) * A(0, 0, 25), RGB(110, 30, 30), { muscle = true })
P("Chest", "Scar2", V(0.6, 0.07, 0.05), CFrame.new(-0.35, 0.6, -0.75) * A(0, 0, -30), RGB(110, 30, 30), { muscle = true })
-- Zireh (transformasiyada qopur)
P("Chest", "ArmorChest", V(3.3, 1.75, 0.35), CFrame.new(0, 2.2, -1.03), ARMOR, { material = METAL, muscle = true, flag = "armor" })
P("Chest", "ArmorBack", V(3.3, 1.75, 0.35), CFrame.new(0, 2.2, 1.03), ARMOR, { material = METAL, muscle = true, flag = "armor" })
P("Chest", "ArmorTrim", V(3.4, 0.22, 0.45), CFrame.new(0, 1.38, -1.05), ARMOR_TRIM, { material = METAL, muscle = true, flag = "armor" })
P("Chest", "ArmorGem", V(0.5, 0.5, 0.5), CFrame.new(0, 2.4, -1.25), GREEN, { shape = BALL, material = NEON, muscle = true, flag = "armor" })

-- Qollar
for _, sx in ipairs({ -1, 1 }) do
	local s = sx < 0 and "L" or "R"
	local sh, el = "Shoulder" .. s, "Elbow" .. s
	P(sh, "Delt" .. s, V(1.75, 1.75, 1.75), CFrame.new(0.12 * sx, -0.1, 0), SKIN, { shape = BALL, muscle = true })
	P(sh, "UpperArm" .. s, V(1.3, 2.3, 1.3), CFrame.new(0, -1.1, 0), SKIN, { muscle = true })
	P(sh, "Bicep" .. s, V(1.3, 1.3, 1.3), CFrame.new(0, -1.0, -0.35), SKIN, { shape = BALL, muscle = true })
	P(sh, "Tricep" .. s, V(1.2, 1.2, 1.2), CFrame.new(0, -1.0, 0.35), SKIN, { shape = BALL, muscle = true })
	P(sh, "Pauldron" .. s, V(1.95, 0.5, 1.95), CFrame.new(0.15 * sx, 0.45, 0) * A(0, 0, -22 * sx), ARMOR, { material = METAL, muscle = true, flag = "armor" })
	P(sh, "PauldronTrim" .. s, V(2.05, 0.16, 2.05), CFrame.new(0.15 * sx, 0.24, 0) * A(0, 0, -22 * sx), ARMOR_TRIM, { material = METAL, muscle = true, flag = "armor" })
	P(el, "Forearm" .. s, V(1.2, 2.0, 1.2), CFrame.new(0, -1.0, 0), SKIN, { muscle = true })
	P(el, "ForearmMuscle" .. s, V(1.25, 1.25, 1.25), CFrame.new(0, -0.55, -0.15), SKIN, { shape = BALL, muscle = true })
	P(el, "Bracelet" .. s, V(0.6, 1.5, 1.5), CFrame.new(0, -1.6, 0) * AXIS_Y, GOLD, { shape = CYL, material = METAL, muscle = true, axisY = true })
	P(el, "Fist" .. s, V(1.3, 1.1, 1.35), CFrame.new(0, -2.5, 0), SKIN, { muscle = true })
	P(el, "Knuckles" .. s, V(1.32, 0.3, 0.4), CFrame.new(0, -2.75, -0.5), SKIN_DARK, { muscle = true })
end

-- Ayaqlar: enli ağ şalvar, çəkmələr
for _, sx in ipairs({ -1, 1 }) do
	local s = sx < 0 and "L" or "R"
	local hip, knee = "Hip" .. s, "Knee" .. s
	P(hip, "Thigh" .. s, V(1.65, 2.6, 1.65), CFrame.new(0, -1.2, 0), PANTS, { material = FABRIC, muscle = true })
	P(knee, "Shin" .. s, V(1.6, 2.0, 1.6), CFrame.new(0, -0.95, 0), PANTS, { material = FABRIC, muscle = true })
	P(knee, "Cuff" .. s, V(1.35, 0.4, 1.35), CFrame.new(0, -1.95, 0), PANTS:Lerp(RGB(120, 115, 110), 0.15), { material = FABRIC })
	P(knee, "Boot" .. s, V(1.2, 0.95, 1.8), CFrame.new(0, -2.38, -0.22), BOOT)
	P(knee, "BootTrim" .. s, V(1.25, 0.18, 1.85), CFrame.new(0, -1.98, -0.22), GOLD, { material = METAL })
end

-- Boyun + baş
P("Neck", "NeckPart", V(1.0, 1.1, 1.1), CFrame.new(0, 0.2, 0) * AXIS_Y, SKIN, { shape = CYL, muscle = true, axisY = true })
P("Head", "Skull", V(1.55, 1.55, 1.55), CFrame.new(0, 0.85, 0.05), SKIN, { shape = BALL })
P("Head", "Jaw", V(1.25, 0.75, 1.25), CFrame.new(0, 0.42, -0.08), SKIN)
P("Head", "Chin", V(0.7, 0.3, 0.4), CFrame.new(0, 0.14, -0.55), SKIN)
P("Head", "Nose", V(0.2, 0.3, 0.22), CFrame.new(0, 0.72, -0.8), SKIN_DARK)
P("Head", "Brow", V(1.3, 0.2, 0.3), CFrame.new(0, 1.1, -0.66), SKIN_DARK)
for _, sx in ipairs({ -1, 1 }) do
	local s = sx < 0 and "L" or "R"
	P("Head", "EyeWhite" .. s, V(0.34, 0.15, 0.06), CFrame.new(0.32 * sx, 0.92, -0.75), WHITE, { flag = "eyeWhite" })
	P("Head", "Pupil" .. s, V(0.12, 0.13, 0.05), CFrame.new(0.3 * sx, 0.92, -0.78), RGB(25, 20, 20), { flag = "pupil" })
	P("Head", "Lid" .. s, V(0.4, 0.22, 0.08), CFrame.new(0.32 * sx, 0.92, -0.8), SKIN, { flag = "lid" })
	P("Head", "Earring" .. s, V(0.28, 0.28, 0.28), CFrame.new(0.8 * sx, 0.55, 0), GOLD, { shape = BALL, material = METAL })
end
P("Head", "Mouth", V(0.55, 0.08, 0.06), CFrame.new(0, 0.42, -0.72), RGB(70, 15, 15), { flag = "mouth" })
P("Head", "Teeth", V(0.5, 0.07, 0.05), CFrame.new(0, 0.5, -0.73), WHITE, { flag = "teeth" })
-- nəzarət tacı (zirehlə birgə qırılır)
P("Head", "Crown", V(0.22, 1.68, 1.68), CFrame.new(0, 1.2, 0.05) * AXIS_Y, GOLD, { shape = CYL, material = METAL, axisY = true, flag = "armor" })
P("Head", "CrownGem", V(0.28, 0.28, 0.28), CFrame.new(0, 1.22, -0.84), GREEN, { shape = BALL, material = NEON, flag = "armor" })

-- Saç: qapaq + tikanlar (hər tikan iki paz = üçbucaq). Berserker-də böyüyür və yaşıl neon olur.
P("Head", "HairCap", V(1.75, 1.75, 1.75), CFrame.new(0, 1.1, 0.18), HAIR_BASE, { shape = BALL, flag = "hair" })
local SPIKES = {
	-- { baza, bucaq (deg), en, hündürlük, güzgü? }
	{ V(0, 1.75, 0.15), V(15, 0, 0), 0.9, 1.6 },
	{ V(0.45, 1.65, 0.2), V(20, 0, -28), 0.8, 1.45, true },
	{ V(0.75, 1.3, 0.25), V(25, 0, -62), 0.7, 1.25, true },
	{ V(0.85, 0.85, 0.3), V(30, 0, -95), 0.6, 1.0, true },
	{ V(0, 1.45, 0.65), V(65, 0, 0), 0.9, 1.7 },
	{ V(0.45, 1.25, 0.65), V(70, 0, -30), 0.75, 1.45, true },
	{ V(0, 0.95, 0.85), V(105, 0, 0), 0.85, 1.5 },
	{ V(0.4, 0.75, 0.8), V(110, 0, -25), 0.7, 1.25, true },
	{ V(0, 0.45, 0.8), V(140, 0, 0), 0.7, 1.1 },
	{ V(0, 1.5, -0.55), V(-150, 0, 0), 0.5, 0.55 },
	{ V(0.32, 1.45, -0.5), V(-150, 0, -25), 0.45, 0.5, true },
}
local spikeN = 0
local function addSpike(base: Vector3, rot: Vector3, w: number, h: number)
	spikeN += 1
	for _, side in ipairs({ -1, 1 }) do
		P("Head", "Spike" .. spikeN .. (side < 0 and "a" or "b"), V(1, 1, 1), CFrame.new(), HAIR_BASE,
			{ class = "WedgePart", flag = "hair", spike = { base = base, rot = rot, w = w, h = h, side = side } })
	end
end
for _, sp in ipairs(SPIKES) do
	addSpike(sp[1], sp[2], sp[3], sp[4])
	if sp[5] then
		addSpike(V(-sp[1].X, sp[1].Y, sp[1].Z), V(sp[2].X, -sp[2].Y, -sp[2].Z), sp[3], sp[4])
	end
end

-- Aura: görünməz həcm (alov hissəcikləri bədən siluetindən qalxır) + ForceField qabıq
P("Pelvis", "AuraVolume", V(4.6, 9, 4.6), CFrame.new(0, 2.8, 0), GREEN, { flag = "auraVolume", transparency = 1 })
P("Pelvis", "AuraShell", V(11, 11, 11), CFrame.new(0, 2.9, 0), GREEN, { shape = BALL, material = Enum.Material.ForceField, flag = "auraShell", transparency = 1 })

---------------------------------------------------------------- pozalar
Rig.Poses = {
	Stand = {
		root = { pos = V(0, Rig.ROOT_Y, 0), rot = V() },
		ShoulderL = V(0, 0, -10), ShoulderR = V(0, 0, 10), ElbowL = V(10, 0, 0), ElbowR = V(10, 0, 0),
	},
	-- fight boss / cutscene sonu: başı aşağı, baxışı oyunçuda, qollar gərgin
	Berserk = {
		root = { pos = V(0, 5.35, 0), rot = V() },
		Chest = V(4, 0, 0), Head = V(-8, 0, 0),
		ShoulderL = V(0, 0, -20), ElbowL = V(25, 0, 0), ShoulderR = V(0, 0, 20), ElbowR = V(25, 0, 0),
		HipL = V(3, 0, -8), KneeL = V(-5, 0, 0), HipR = V(3, 0, 8), KneeR = V(-5, 0, 0),
	},
}

---------------------------------------------------------------- qurma
local function rotOf(v: Vector3?): CFrame
	if not v then return CFrame.identity end
	return CFrame.Angles(rad(v.X), rad(v.Y), rad(v.Z))
end

function Rig.new(parent: Instance, origin: CFrame, opts: { [string]: any }?)
	opts = opts or {}
	local self = setmetatable({}, Rig)
	self.origin = origin
	self.s, self.b, self.hair, self.eyeOpen, self.eyeGlow, self.mouth, self.aura = 1, 1, 0, 1, 0, 0, 0
	self.pose = Rig.Poses.Stand
	self.world = {}
	self.items = {}
	self.byFlag = {}

	local model = Instance.new("Model")
	model.Name = opts.name or "LegendaryBoss"
	self.model = model
	for _, spec in ipairs(PARTS) do
		if not (opts.noArmor and spec.flag == "armor") then
			local p = Instance.new(spec.class or "Part") :: BasePart
			p.Name = spec.name
			p.Size = spec.size
			p.Color = spec.color
			p.Material = spec.material or Enum.Material.SmoothPlastic
			if spec.shape then (p :: Part).Shape = spec.shape end
			p.Anchored = true
			p.CanCollide = false
			p.CanTouch = false
			p.CanQuery = false
			p.Massless = true
			p.TopSurface = Enum.SurfaceType.Smooth
			p.BottomSurface = Enum.SurfaceType.Smooth
			p.Transparency = spec.transparency or 0
			p.CastShadow = spec.flag ~= "auraShell" and spec.flag ~= "auraVolume"
			p.Parent = model
			local it = { part = p, spec = spec }
			table.insert(self.items, it)
			if spec.flag then
				self.byFlag[spec.flag] = self.byFlag[spec.flag] or {}
				table.insert(self.byFlag[spec.flag], it)
			end
			if spec.name == "Ribcage" then self.ribcage = p end
			if spec.flag == "auraVolume" then self.auraVolume = p end
			if spec.flag == "auraShell" then self.auraShell = p end
		end
	end
	model.PrimaryPart = self.ribcage

	-- aura hissəcikləri + işıq
	local flame = Instance.new("ParticleEmitter")
	flame.Name = "AuraFlame"
	flame.Texture = "rbxasset://textures/particles/fire_main.dds"
	flame.Color = ColorSequence.new({ ColorSequenceKeypoint.new(0, RGB(220, 255, 200)), ColorSequenceKeypoint.new(0.4, GREEN), ColorSequenceKeypoint.new(1, RGB(20, 120, 40)) })
	flame.LightEmission = 1
	flame.LightInfluence = 0
	flame.Transparency = NumberSequence.new({ NumberSequenceKeypoint.new(0, 0.5), NumberSequenceKeypoint.new(0.3, 0.15), NumberSequenceKeypoint.new(1, 1) })
	flame.Lifetime = NumberRange.new(0.5, 0.9)
	flame.Speed = NumberRange.new(5, 10)
	flame.Acceleration = V(0, 14, 0)
	flame.EmissionDirection = Enum.NormalId.Top
	flame.SpreadAngle = Vector2.new(12, 12)
	flame.Shape = Enum.ParticleEmitterShape.Cylinder
	flame.ShapeStyle = Enum.ParticleEmitterShapeStyle.Surface
	flame.Rotation = NumberRange.new(-20, 20)
	flame.Rate = 0
	flame.Parent = self.auraVolume
	self.flame = flame
	local sparks = Instance.new("ParticleEmitter")
	sparks.Name = "AuraSparks"
	sparks.Texture = "rbxasset://textures/particles/sparkles_main.dds"
	sparks.Color = ColorSequence.new(RGB(200, 255, 200), GREEN)
	sparks.LightEmission = 1
	sparks.LightInfluence = 0
	sparks.Size = NumberSequence.new(0.5, 0)
	sparks.Lifetime = NumberRange.new(0.3, 0.6)
	sparks.Speed = NumberRange.new(10, 18)
	sparks.SpreadAngle = Vector2.new(180, 180)
	sparks.Shape = Enum.ParticleEmitterShape.Box
	sparks.ShapeStyle = Enum.ParticleEmitterShapeStyle.Volume
	sparks.Rate = 0
	sparks.Parent = self.auraVolume
	self.sparks = sparks
	local light = Instance.new("PointLight")
	light.Name = "AuraLight"
	light.Color = GREEN
	light.Shadows = false
	light.Brightness = 0
	light.Range = 24
	light.Parent = self.ribcage
	self.light = light

	model.Parent = parent
	self:_visuals(true)
	self:Update()
	return self
end

---------------------------------------------------------------- vəziyyət
function Rig:SetPose(pose)
	self.pose = pose
end

function Rig:SetState(t: { [string]: number })
	for k, v in pairs(t) do
		self[k] = v
	end
	self:_visuals(false)
end

local function eachFlag(self, flag: string, fn)
	for _, it in ipairs(self.byFlag[flag] or {}) do
		if not it.detached then fn(it.part) end
	end
end

-- rəng / şəffaflıq / hissəciklər (yalnız dəyişəndə)
function Rig:_visuals(force: boolean)
	local key = ("%.3f|%.3f|%.3f|%.3f|%.3f"):format(self.hair, self.eyeGlow, self.mouth, self.aura, self.s)
	if not force and key == self._visKey then return end
	self._visKey = key
	local h = math.clamp(self.hair, 0, 1)
	local hairColor = HAIR_BASE:Lerp(HAIR_BERSERK, h)
	local hairMat = h > 0.55 and NEON or Enum.Material.SmoothPlastic
	eachFlag(self, "hair", function(p)
		p.Color = hairColor
		p.Material = hairMat
	end)
	local g = math.clamp(self.eyeGlow, 0, 1)
	eachFlag(self, "pupil", function(p) p.Transparency = g end)
	eachFlag(self, "eyeWhite", function(p)
		p.Color = WHITE:Lerp(RGB(190, 255, 190), g)
		p.Material = g > 0.4 and NEON or Enum.Material.SmoothPlastic
	end)
	eachFlag(self, "teeth", function(p) p.Transparency = self.mouth > 0.2 and 0 or 1 end)
	local a = math.max(0, self.aura)
	if self.flame then
		self.flame.Rate = 90 * a
		self.flame.Size = NumberSequence.new({ NumberSequenceKeypoint.new(0, 1.6 * self.s), NumberSequenceKeypoint.new(0.4, 2.6 * self.s), NumberSequenceKeypoint.new(1, 0.4) })
		self.sparks.Rate = 30 * a
		self.light.Brightness = 4 * a
		self.light.Range = 18 + 14 * math.min(a, 1.6)
	end
	if self.auraShell then
		self.auraShell.Transparency = a <= 0.02 and 1 or math.clamp(1 - 0.5 * math.min(a, 1.4), 0.3, 1)
	end
end

---------------------------------------------------------------- FK
function Rig:BoneCFrame(name: string): CFrame
	return self.world[name] or self.origin
end

-- başın mərkəzi (dünya)
function Rig:HeadCenter(): Vector3
	return (self:BoneCFrame("Head") * CFrame.new(0, 0.85 * self.s, 0)).Position
end

-- gözlərin ortası (dünya)
function Rig:EyePoint(): Vector3
	return (self:BoneCFrame("Head") * CFrame.new(0, 0.92 * self.s, -0.75 * self.s)).Position
end

function Rig:ChestPoint(): Vector3
	return (self:BoneCFrame("Chest") * CFrame.new(0, 2.0 * self.s, 0)).Position
end

function Rig:_partFrame(spec, world): (CFrame, Vector3)
	local s, b = self.s, self.b
	local bone = world[spec.bone]
	local sp = spec.spike
	if sp then
		local grow = 1 + 0.55 * math.clamp(self.hair, 0, 1)
		local h = sp.h * grow * s
		local w = sp.w * (1 + 0.2 * math.clamp(self.hair, 0, 1)) * s
		local c = bone * CFrame.new(sp.base * s) * A(sp.rot.X, sp.rot.Y, sp.rot.Z) * CFrame.new(0, h / 2, 0)
		if sp.side < 0 then
			return c * CFrame.new(0, 0, -w / 4), V(w * 0.55, h, w / 2)
		end
		return c * CFrame.new(0, 0, w / 4) * CFrame.Angles(0, math.pi, 0), V(w * 0.55, h, w / 2)
	end
	local m = spec.muscle and b or 1
	local pos = spec.cf.Position
	local cf = bone * CFrame.new(pos.X * s * m, pos.Y * s, pos.Z * s * m) * spec.cf.Rotation
	local size = spec.size * (spec.axisY and V(s, s * m, s * m) or V(s * m, s, s * m))
	local flag = spec.flag
	if flag == "lid" then
		local o = math.clamp(self.eyeOpen, 0, 1)
		cf *= CFrame.new(0, 0.13 * o * s, 0)
		size = V(size.X, size.Y * (1 - 0.75 * o), size.Z)
	elseif flag == "mouth" then
		local mo = math.clamp(self.mouth, 0, 1)
		size = V(size.X * (1 + 0.25 * mo), size.Y + 0.42 * mo * s, size.Z)
		cf *= CFrame.new(0, -0.17 * mo * s, 0)
	elseif flag == "auraShell" then
		size *= 1 + 0.25 * math.min(math.max(self.aura, 0), 1.6)
	end
	return cf, size
end

function Rig:Update()
	local pose = self.pose or {}
	local s, b = self.s, self.b
	local world = self.world
	local root = pose.root or {}
	local rp = root.pos or V(0, Rig.ROOT_Y, 0)
	local rr = root.rot or V()
	world.Pelvis = self.origin * CFrame.new(rp * s) * CFrame.Angles(0, rad(rr.Y), 0) * CFrame.Angles(rad(rr.X), 0, rad(rr.Z)) * rotOf(pose.Pelvis)
	for i = 2, #BONES do
		local bd = BONES[i]
		local o = bd.offset
		world[bd.name] = world[bd.parent] * CFrame.new(o.X * s * (bd.wide and b or 1), o.Y * s, o.Z * s) * rotOf(pose[bd.name])
	end
	local parts, cfs = {}, {}
	for _, it in ipairs(self.items) do
		if not it.detached then
			local cf, size = self:_partFrame(it.spec, world)
			local p = it.part
			if (p.Size - size).Magnitude > 1e-3 then
				p.Size = size
			end
			table.insert(parts, p)
			table.insert(cfs, cf)
		end
	end
	local ok = pcall(function()
		workspace:BulkMoveTo(parts, cfs, Enum.BulkMoveMode.FireCFrameChanged)
	end)
	if not ok then
		for i, p in ipairs(parts) do p.CFrame = cfs[i] end
	end
end

---------------------------------------------------------------- zireh
-- Zireh hissələri qopub ətrafa uçur (yalnız fizika simulyasiya edən tərəfdə: client cutscene).
function Rig:BreakArmor(): { BasePart }
	local center = self:ChestPoint()
	local out = {}
	for _, it in ipairs(self.byFlag.armor or {}) do
		if not it.detached then
			it.detached = true
			local p = it.part
			p.Anchored = false
			p.CanCollide = true
			p.Massless = false
			local d = p.Position - center
			d = V(d.X, 0, d.Z)
			d = d.Magnitude > 0.05 and d.Unit or V(math.random() - 0.5, 0, math.random() - 0.5).Unit
			p.AssemblyLinearVelocity = d * (35 + math.random() * 30) + V(0, 28 + math.random() * 22, 0)
			p.AssemblyAngularVelocity = V(math.random() - 0.5, math.random() - 0.5, math.random() - 0.5) * 30
			table.insert(out, p)
		end
	end
	return out
end

function Rig:Destroy()
	if self.model then self.model:Destroy() end
	self.model = nil
end

return Rig
