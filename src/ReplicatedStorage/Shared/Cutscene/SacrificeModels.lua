-- ModuleScript: Shared/Cutscene/SacrificeModels
-- Beerus/Aster-tier stylized anime sculpts for "The Prince's Sacrifice" (Buu Saga accurate).
-- FighterRig v2 skeleton (every part carries "Bone" attribute; posed via CalamityModels.Poser).
--   SacrificeModels.Kaizar(cf, scale)   -> Majin Vegeta (SSJ2): sleeveless royal-blue combat suit w/ gold V-piping,
--                                          razor-sharp 4-sided SSJ2 hair, Majin "M", twin gold-chevron Saiyan boots;
--                                          right thigh rips open & blood/smirk reveal at transformSSJ.
--   SacrificeModels.Rion(cf, scale)     -> Kid Trunks: lavender parted bob, gold-trimmed green gi, orange sash & wristbands.
--   SacrificeModels.Gorrum(cf, scale)   -> Fat Majin Buu: plump pink silhouette, gold "M" belt w/ diamond studs, layered cape.
--   SacrificeModels.Piccolo(cf, scale)  -> Piccolo: Namekian green skin, white weighted turban & shoulder cape, purple gi, red sash.
local Rig = require(script.Parent.Parent:WaitForChild("FighterRig"))

local M = {}
local V = Vector3.new
local A = CFrame.Angles
local AT = CFrame.new
local RGB = Color3.fromRGB
local PI = math.pi
local INK = RGB(18, 16, 28)
local GOLD = RGB(246, 206, 62)
local GOLD_D = RGB(178, 134, 28)
local METAL = { Material = Enum.Material.Metal, Reflectance = 0.20 }
local HIDE = { Transparency = 1 }
local ROOT_Y = 2.8

local function newPart(parent: Instance, name: string, size: Vector3, cf: CFrame, color: Color3, props: { [string]: any }?, class: string?): BasePart
	local p = Instance.new(class or "Part") :: BasePart
	p.Name = name
	p.Size = size
	p.CFrame = cf
	p.Color = color
	p.Anchored = true
	p.CanCollide = false
	p.CanTouch = false
	p.CanQuery = false
	p.CastShadow = true
	p.Material = Enum.Material.SmoothPlastic
	p.TopSurface = Enum.SurfaceType.Smooth
	p.BottomSurface = Enum.SurfaceType.Smooth
	if props then
		for k, v in props do (p :: any)[k] = v end
	end
	p.Parent = parent
	return p
end

local function alongY(pos: Vector3, dir: Vector3): CFrame
	local d = dir.Unit
	local ref = math.abs(d.X) > 0.95 and V(0, 0, 1) or V(1, 0, 0)
	local x = (ref - d * ref:Dot(d)).Unit
	return CFrame.fromMatrix(pos, x, d)
end

local function makeKit(name: string)
	local m = Instance.new("Model")
	m.Name = name
	m:SetAttribute("Rig", Rig.Version)
	local k = { m = m, bone = "Pelvis" }
	function k.P(n: string, size: Vector3, cf: CFrame, color: Color3, props: { [string]: any }?, class: string?): BasePart
		local p = newPart(m, n, size, cf, color, props, class)
		p:SetAttribute("Bone", k.bone)
		return p
	end
	function k.S(n: string, size: Vector3, cf: CFrame, color: Color3, props: { [string]: any }?): BasePart
		local p = k.P(n, size, cf, color, props)
		local sm = Instance.new("SpecialMesh")
		sm.MeshType = Enum.MeshType.Sphere
		sm.Parent = p
		return p
	end
	function k.C(n: string, h: number, dx: number, dz: number, cf: CFrame, color: Color3, props: { [string]: any }?): BasePart
		local pr = props and table.clone(props) or {}
		pr.Shape = Enum.PartType.Cylinder
		return k.P(n, V(h, dx, dz), cf * A(0, 0, PI / 2), color, pr)
	end
	-- Razor-sharp 4-sided faceted pyramid spike (CornerWedgePart x 4 -> true pointy anime hair tip!)
	function k.SharpSpike(n: string, cf: CFrame, w: number, h: number, color: Color3)
		local hw = w / 2
		local q = hw / 2
		local offs = { { q, q, 0 }, { -q, q, PI / 2 }, { -q, -q, PI }, { q, -q, -PI / 2 } }
		for i, o in ipairs(offs) do
			k.P(n .. "_" .. i, V(hw, h, hw), cf * AT(o[1], h / 2, o[2]) * A(0, o[3], 0), color, nil, "CornerWedgePart")
		end
	end
	function k.Chevron(n: string, cf: CFrame, w: number, thick: number, color: Color3, props: { [string]: any }?)
		for _, s in ipairs({ -1, 1 }) do
			k.P(n, V(w * 0.58, thick, 0.06), cf * AT(w * 0.22 * s, 0, 0) * A(0, 0, 0.48 * s), color, props)
		end
	end
	function k.Diamond(n: string, cf: CFrame, s: number, color: Color3, rimColor: Color3?)
		k.P(n .. "Rim", V(s * 1.42, s * 1.42, 0.06), cf * A(0, 0, PI / 4), rimColor or GOLD, METAL)
		k.P(n,          V(s, s, 0.10),               cf * A(0, 0, PI / 4), color, METAL)
	end
	-- Beerus/Aster-tier anime face with full cutscene expression hooks (EyeWhite/Iris/EyeShine/EyeClosed/Brow/Mouth/Tear)
	function k.asterFace(skin: Color3, iris: Color3, brow: Color3, opts: { [string]: any }?): Vector3
		local o = opts or {}
		k.bone = "Head"
		local shade = skin:Lerp(INK, 0.18)
		local HC = V(0, 6.08, 0)
		local function hc(x: number, y: number, z: number) return AT(HC + V(x, y, z)) end
		k.C("Neck", 0.56, 0.66, 0.66, AT(0, 5.28, 0), shade)
		k.S("Head",     V(1.66, 1.48, 1.54), hc(0, 0.10, 0.02), skin)
		k.S("HeadJaw",  V(1.34, 0.92, 1.30), hc(0, -0.32, -0.05), skin)
		k.S("HeadChin", V(0.66, 0.42, 0.78), hc(0, -0.62, -0.18), skin)
		k.P("Nose",     V(0.10, 0.23, 0.15), hc(0, -0.10, -0.73) * A(0.16, 0, 0), shade, nil, "WedgePart")
		k.P("Mouth",    V(o.mouthW or 0.28, 0.046, 0.045), hc(0, -0.43, -0.66), RGB(84, 28, 34))
		if o.frown then
			for _, sx in ipairs({ -1, 1 }) do
				k.P("MouthCorner", V(0.08, 0.04, 0.045), hc(0.15 * sx, -0.46, -0.65) * A(0, 0, 0.48 * sx), RGB(84, 28, 34))
			end
		end
		for _, sx in ipairs({ -1, 1 }) do
			local yaw = A(0, -0.26 * sx, 0)
			local slant = o.sharp and 0.24 or 0.06
			local eh = o.sharp and 0.14 or 0.195
			local e = hc(0.33 * sx, 0.00, -0.69) * yaw
			k.P("EyeTop",    V(0.42, o.sharp and 0.066 or 0.054, 0.055), e * AT(0.01 * sx, eh * 0.56, -0.008) * A(0, 0, (slant + 0.06) * sx), INK)
			k.P("EyeBot",    V(0.32, 0.022, 0.05), e * AT(0, -eh * 0.52, -0.005) * A(0, 0, slant * 0.35 * sx), INK)
			k.P("EyeWhite",  V(0.35, eh, 0.05), e * A(0, 0, slant * sx), RGB(252, 252, 255))
			k.S("Iris",      V(o.sharp and 0.145 or 0.19, eh * 0.92, 0.062), e * AT(-0.02 * sx, -0.005, -0.016), iris)
			k.S("Pupil",     V(0.068, 0.082, 0.062), e * AT(-0.02 * sx, -0.005, -0.026), INK)
			k.S("EyeShine",  V(0.046, 0.046, 0.045), e * AT(0.034 * sx, 0.034, -0.036), RGB(255, 255, 255))
			k.P("EyeClosed", V(0.38, 0.055, 0.06), e * AT(0, -0.02, -0.012) * A(0, 0, -0.06 * sx), INK, HIDE)
			k.P("Brow",      V(0.46, o.browH or 0.095, 0.08), hc(0.31 * sx, 0.20, -0.69) * yaw * A(0, 0, (o.browTilt or 0.42) * sx), brow)
			if o.pointedEars then
				k.P("Ear", V(0.22, 0.52, 0.36), hc(0.86 * sx, 0.02, 0.08) * A(0, -0.35 * sx, -0.35 * sx), skin, nil, "WedgePart")
			else
				k.S("Ear",   V(0.21, 0.45, 0.30), hc(0.81 * sx, -0.02, 0.04) * A(0, 0, -0.10 * sx), skin)
				k.S("EarIn", V(0.11, 0.25, 0.16), hc(0.85 * sx, -0.03, 0.00), shade)
			end
			k.S("Tear", V(0.06, 0.11, 0.04), hc(0.24 * sx, -0.16, -0.71) * yaw, RGB(192, 234, 255), { Transparency = 1, Material = Enum.Material.Glass })
		end
		return HC
	end
	local root = newPart(m, "HumanoidRootPart", V(2, 5.6, 1), AT(0, ROOT_Y, 0), INK, { Transparency = 1, CastShadow = false })
	root.PivotOffset = AT(0, -ROOT_Y, 0)
	m.PrimaryPart = root
	return k
end

local function place(m: Model, cf: CFrame, scale: number?): Model
	m:PivotTo(cf)
	if scale and scale ~= 1 then m:ScaleTo(scale) end
	return m
end

---------------------------------------------------------------- 1. Kaizar (Majin Vegeta — Beerus-Detailed SSJ2)
function M.Kaizar(cf: CFrame, scale: number?): Model
	local k = makeKit("Kaizar")
	local P, S, C = k.P, k.S, k.C
	local SKIN   = RGB(240, 194, 154)
	local SKIN_S = RGB(196, 146, 108)
	local SUIT   = RGB(22, 48, 146)
	local SUIT_D = RGB(12, 24, 78)
	local SUIT_H = RGB(44, 88, 214)
	local WHITE  = RGB(246, 248, 255)
	local WHITE_S= RGB(194, 204, 224)
	local HAIR   = RGB(255, 220, 56)
	local HAIR_H = RGB(255, 244, 136)
	local HAIR_S = RGB(224, 172, 26)
	local IRIS   = RGB(32, 214, 178)
	local BLOOD  = RGB(168, 18, 30)

	-- Pelvis: Royal Saiyan combat belt + gold trim + side hip plates + diamond clasp
	k.bone = "Pelvis"
	P("Hips",       V(1.98, 0.74, 1.14), AT(0, 2.74, 0), SUIT)
	P("WaistBand",  V(2.08, 0.24, 1.22), AT(0, 3.08, 0), SUIT_D)
	P("WaistGoldT", V(2.12, 0.06, 1.26), AT(0, 3.19, 0), GOLD, METAL)
	P("WaistGoldB", V(2.12, 0.05, 1.26), AT(0, 2.97, 0), GOLD, METAL)
	k.Diamond("BeltEmblem", AT(0, 3.08, -0.64), 0.16, SUIT_H, GOLD)
	for _, sx in ipairs({ -1, 1 }) do
		P("HipPlate",  V(0.14, 0.44, 0.84), AT(1.02 * sx, 2.74, 0), SUIT_D)
		P("HipPiping", V(0.16, 0.06, 0.86), AT(1.02 * sx, 2.54, 0), GOLD, METAL)
	end

	-- Legs: intact navy suit initially; at transformSSJ SuitIntact hides and Rip/Blood reveal the iconic torn right thigh!
	for _, sx in ipairs({ -1, 1 }) do
		local s = sx > 0 and "R" or "L"
		k.bone = "ULeg" .. s
		C("Thigh", 1.24, 0.94, 0.98, AT(0.52 * sx, 2.22, 0), SUIT)
		if sx > 0 then
			C("Rip",       0.84, 0.96, 1.00, AT(0.52, 2.02, 0), SKIN, HIDE)
			C("Rip",       0.08, 1.02, 1.06, AT(0.52, 2.44, 0), SUIT_D, HIDE)
			for j = -1, 1 do
				P("Rip", V(0.24, 0.22, 0.06), AT(0.52 + j * 0.24, 2.38, -0.49) * A(0, 0, j * 0.28), SUIT, HIDE)
			end
			P("Blood", V(0.06, 0.28, 0.03), AT(0.48, 2.08, -0.505) * A(0, 0, 0.22), BLOOD, HIDE)
		else
			P("LegStripe", V(0.08, 0.92, 0.10), AT(-0.98, 2.22, 0), SUIT_H)
			P("LegBand",   V(0.98, 0.08, 1.02), AT(-0.52, 2.46, 0), SUIT_D)
			S("Rip",       V(0.46, 0.38, 0.26), AT(-0.52, 1.96, -0.40), SKIN, HIDE)
			P("Blood",     V(0.05, 0.16, 0.03), AT(-0.52, 1.96, -0.525) * A(0, 0, 0.18), BLOOD, HIDE)
		end
		k.bone = "LLeg" .. s
		C("Shin", 0.98, 0.82, 0.86, AT(0.52 * sx, 1.42, 0), SUIT)
		if sx > 0 then
			C("Rip", 0.68, 0.84, 0.88, AT(0.52, 1.56, 0), SKIN, HIDE)
		end
		-- Beerus-detailed royal Saiyan boots: gold cuff, dark band, twin V-chevrons, gold sole rim!
		C("BootShin",  0.72, 0.94, 0.94, AT(0.52 * sx, 0.94, 0), WHITE)
		C("BootCuff",  0.18, 1.04, 1.04, AT(0.52 * sx, 1.26, 0), WHITE_S)
		C("BootGold1", 0.06, 1.06, 1.06, AT(0.52 * sx, 1.34, 0), GOLD, METAL)
		C("BootTrim",  0.07, 1.06, 1.06, AT(0.52 * sx, 1.15, 0), SUIT_D)
		k.Chevron("BootChev1", AT(0.52 * sx, 0.96, -0.48), 0.46, 0.075, GOLD, METAL)
		k.Chevron("BootChev2", AT(0.52 * sx, 0.78, -0.48), 0.34, 0.055, SUIT_D)
		k.bone = "Foot" .. s
		P("Boot",     V(0.86, 0.62, 1.04), AT(0.52 * sx, 0.34, -0.02), WHITE)
		S("BootToe",  V(0.84, 0.42, 0.76), AT(0.52 * sx, 0.21, -0.56), GOLD, METAL)
		P("BootRib1", V(0.82, 0.04, 0.04), AT(0.52 * sx, 0.34, -0.66), INK)
		P("BootRib2", V(0.76, 0.04, 0.04), AT(0.52 * sx, 0.24, -0.78), INK)
		P("BootSole", V(0.90, 0.09, 1.50), AT(0.52 * sx, 0.045, -0.18), INK)
		P("SoleGold", V(0.92, 0.04, 1.52), AT(0.52 * sx, 0.10,  -0.18), GOLD, METAL)
	end

	-- Torso: Beerus-detailed V-tapered royal compression suit
	k.bone = "Chest"
	P("Waist", V(1.88, 0.88, 1.06), AT(0, 3.52, 0), SUIT)
	P("Torso", V(2.26, 1.28, 1.16), AT(0, 4.46, 0), SUIT)
	k.Chevron("ChestV",     AT(0, 4.46, -0.61), 1.58, 0.08, SUIT_D)
	k.Chevron("ChestVGold", AT(0, 4.52, -0.62), 1.48, 0.045, GOLD, METAL)
	for _, sx in ipairs({ -1, 1 }) do
		P("PecPanel",  V(0.88, 0.56, 0.12), AT(0.50 * sx, 4.68, -0.56), SUIT_H)
		P("RibPanel",  V(0.28, 0.84, 0.94), AT(1.04 * sx, 4.18, 0.02) * A(0, 0, -0.14 * sx), SUIT_D)
		P("RibPiping", V(0.06, 0.80, 0.10), AT(0.96 * sx, 4.18, -0.50) * A(0, 0, -0.14 * sx), SUIT_H)
		C("ArmRim",    0.12, 0.94, 0.94, AT(1.14 * sx, 4.72, 0) * A(0, 0, PI / 2), SUIT_D)
		C("ArmGold",   0.05, 0.96, 0.96, AT(1.10 * sx, 4.72, 0) * A(0, 0, PI / 2), GOLD, METAL)
	end
	S("CollarSkin",   V(1.16, 0.50, 0.38), AT(0, 5.02, -0.42), SKIN)
	P("CollarPiping", V(1.14, 0.06, 0.10), AT(0, 4.82, -0.57), GOLD, METAL)
	for i = 0, 2 do
		P("AbPanel", V(1.06 - i * 0.12, 0.15, 0.07), AT(0, 4.06 - i * 0.24, -0.55), SUIT_D)
		P("AbHi",    V(0.92 - i * 0.10, 0.04, 0.08), AT(0, 4.12 - i * 0.24, -0.56), SUIT_H)
	end

	-- Bare muscular arms + Beerus-detailed white gauntlets with gold wrist bands
	for _, sx in ipairs({ -1, 1 }) do
		local s = sx > 0 and "R" or "L"
		k.bone = "UArm" .. s
		S("Deltoid",  V(1.00, 0.92, 0.96), AT(1.34 * sx, 4.72, 0), SKIN)
		C("UpperArm", 1.10, 0.78, 0.78, AT(1.38 * sx, 4.10, 0), SKIN)
		S("Bicep",    V(0.82, 0.80, 0.82), AT(1.40 * sx, 4.16, -0.06), SKIN)
		P("Blood",    V(0.055, 0.24, 0.03), AT(1.40 * sx, 4.56, -0.42) * A(0, 0, 0.28 * sx), BLOOD, HIDE)
		k.bone = "LArm" .. s
		C("Forearm",    0.64, 0.72, 0.72, AT(1.40 * sx, 3.40, 0), SKIN)
		C("Glove",      0.66, 0.80, 0.80, AT(1.40 * sx, 2.74, 0), WHITE)
		C("GloveCuff",  0.18, 0.92, 0.92, AT(1.40 * sx, 3.12, 0), WHITE_S)
		C("GloveGold",  0.06, 0.95, 0.95, AT(1.40 * sx, 3.20, 0), GOLD, METAL)
		C("GloveBand",  0.07, 0.94, 0.94, AT(1.40 * sx, 3.00, 0), SUIT_D)
		P("GloveGuard", V(0.10, 0.44, 0.36), AT(1.80 * sx, 2.74, 0), WHITE_S)
		S("Fist",       V(0.72, 0.64, 0.76), AT(1.40 * sx, 2.26, -0.02), WHITE)
		P("Knuckles",   V(0.62, 0.14, 0.50), AT(1.40 * sx, 2.02, -0.14), WHITE_S)
		-- Open knife-hand blade for the gentle neck chop on Trunks (hidden except during chop!)
		if sx > 0 then
			P("PointFinger", V(0.54, 0.46, 0.16), AT(1.40, 1.88, -0.06), WHITE, HIDE)
		end
	end

	-- Head, expressions, Majin "M", razor-sharp SSJ2 flame hair & hidden battle wounds/smirk
	local HC = k.asterFace(SKIN, IRIS, HAIR, { sharp = true, frown = true, browTilt = 0.44, browH = 0.105, mouthW = 0.26 })
	local function hc(x: number, y: number, z: number) return AT(HC + V(x, y, z)) end
	for _, sx in ipairs({ -1, 1 }) do
		local yaw = A(0, -0.26 * sx, 0)
		P("MajinUnder", V(0.32, 0.036, 0.045), hc(0.33 * sx, -0.11, -0.70) * yaw * A(0, 0, 0.14 * sx), INK)
		P("BrowSad",    V(0.46, 0.095, 0.08),  hc(0.31 * sx, 0.22, -0.69) * yaw * A(0, 0, -0.28 * sx), HAIR, HIDE)
		S("TearB",      V(0.055, 0.15, 0.04),  hc(0.24 * sx, -0.30, -0.69) * yaw, RGB(192, 234, 255), { Transparency = 1, Material = Enum.Material.Glass })
		S("TearC",      V(0.055, 0.15, 0.04),  hc(0.25 * sx, -0.46, -0.65) * yaw, RGB(192, 234, 255), { Transparency = 1, Material = Enum.Material.Glass })
	end
	P("MouthTalk",   V(0.24, 0.12, 0.045), hc(0, -0.43, -0.665), RGB(68, 18, 24), HIDE)
	for _, sx in ipairs({ -1, 1 }) do
		P("MouthSoft", V(0.16, 0.042, 0.045), hc(0.075 * sx, -0.425, -0.665) * A(0, 0, 0.22 * sx), RGB(96, 34, 38), HIDE)
	end
	P("MouthScream", V(0.34, 0.22, 0.045), hc(0, -0.47, -0.655), RGB(46, 10, 16), HIDE)
	P("ScreamTeeth", V(0.30, 0.044, 0.038), hc(0, -0.375, -0.66), RGB(252, 252, 248), HIDE)
	P("Smirk",       V(0.36, 0.052, 0.045), hc(0.04, -0.43, -0.665) * A(0, 0, 0.22), RGB(76, 20, 26), HIDE)
	P("SmirkTeeth",  V(0.24, 0.034, 0.045), hc(0.06, -0.435, -0.675) * A(0, 0, 0.22), RGB(252, 252, 255), HIDE)
	P("Blood",       V(0.044, 0.24, 0.035), hc(-0.15, -0.51, -0.67) * A(0, 0, -0.10), BLOOD, HIDE)
	P("Blood",       V(0.038, 0.16, 0.035), hc(0.29, -0.23, -0.69) * A(0, -0.24, 0.10), BLOOD, HIDE)
	P("Bruise",      V(0.025, 0.16, 0.025), hc(0.38, 0.30, -0.64) * A(0, -0.30, -0.22), SKIN_S, HIDE)
	P("Bruise",      V(0.025, 0.14, 0.025), hc(-0.38, 0.28, -0.64) * A(0, 0.30, 0.24), SKIN_S, HIDE)

	-- Crisp Majin "M" on forehead
	do
		local dir = V(0, 0.34, -0.94).Unit
		local F = CFrame.lookAt(HC + dir * 0.81, HC + dir * 2)
		local w, h, th = 0.175, 0.25, 0.048
		local function st(x0: number, y0: number, x1: number, y1: number)
			local p0, p1 = V(x0, y0, 0), V(x1, y1, 0)
			P("MajinM", V((p1 - p0).Magnitude + th * 0.7, th, 0.035), F * AT((p0 + p1) / 2) * A(0, 0, math.atan2(p1.Y - p0.Y, p1.X - p0.X)), INK)
		end
		st(-w, -h / 2, -w * 0.88, h / 2); st(w, -h / 2, w * 0.88, h / 2)
		st(-w * 0.88, h / 2, 0, -h * 0.16); st(w * 0.88, h / 2, 0, -h * 0.16)
	end

	-- Razor-sharp 4-sided faceted SSJ2 flame crown
	S("HairBase",  V(1.82, 1.60, 1.68), hc(0, 0.34, 0.24), HAIR_S)
	S("HairCrown", V(1.66, 1.08, 1.48), hc(0, 0.78, 0.12), HAIR)
	k.SharpSpike("HairPeak", alongY(HC + V(0, 0.82, -0.50), V(0, -1, -0.50)), 0.42, 0.44, HAIR)
	for _, sx in ipairs({ -1, 1 }) do
		k.SharpSpike("HairTemple", alongY(HC + V(0.58 * sx, 0.64, -0.36), V(0.18 * sx, -1, -0.36)), 0.34, 0.48, HAIR)
	end
	local locks = {
		{ 0.00, 0.84, 0.08,  0.00, 1.00, 0.18, 1.24, 2.38, HAIR_H },
		{ 0.00, 0.72, 0.44,  0.00, 0.88, 0.48, 1.12, 2.08, HAIR },
		{ 0.34, 0.78, 0.08,  0.20, 1.00, 0.18, 1.02, 2.04, HAIR_H },
		{-0.34, 0.78, 0.08, -0.20, 1.00, 0.18, 1.02, 2.04, HAIR_H },
		{ 0.58, 0.60, 0.18,  0.40, 0.94, 0.24, 0.86, 1.68, HAIR },
		{-0.58, 0.60, 0.18, -0.40, 0.94, 0.24, 0.86, 1.68, HAIR },
		{ 0.30, 0.64, 0.50,  0.20, 0.84, 0.54, 0.90, 1.78, HAIR_S },
		{-0.30, 0.64, 0.50, -0.20, 0.84, 0.54, 0.90, 1.78, HAIR_S },
	}
	for i, l in ipairs(locks) do
		k.SharpSpike("HairFlame" .. i, alongY(HC + V(l[1], l[2], l[3]), V(l[4], l[5], l[6])), l[7], l[8], l[9])
	end

	return place(k.m, cf, scale)
end

---------------------------------------------------------------- 2. Rion (Kid Trunks — Beerus-Detailed Gi)
function M.Rion(cf: CFrame, scale: number?): Model
	local k = makeKit("Rion")
	local P, S, C = k.P, k.S, k.C
	local SKIN    = RGB(246, 206, 170)
	local GI      = RGB(30, 134, 70)
	local GI_D    = RGB(14, 74, 38)
	local GI_H    = RGB(52, 168, 94)
	local SASH    = RGB(248, 134, 20)
	local SASH_H  = RGB(255, 178, 70)
	local PANTS   = RGB(28, 42, 92)
	local PANTS_H = RGB(48, 72, 146)
	local BOOT    = RGB(214, 158, 82)
	local BOOT_D  = RGB(136, 92, 40)
	local HAIR    = RGB(188, 162, 246)
	local HAIR_S  = RGB(144, 116, 208)
	local IRIS    = RGB(48, 144, 244)

	k.bone = "Pelvis"
	P("Hips",       V(1.94, 0.74, 1.12), AT(0, 2.74, 0), PANTS)
	P("Sash",       V(2.08, 0.42, 1.24), AT(0, 3.12, 0), SASH)
	P("SashGoldT",  V(2.12, 0.06, 1.28), AT(0, 3.31, 0), GOLD, METAL)
	P("SashGoldB",  V(2.12, 0.06, 1.28), AT(0, 2.93, 0), GOLD, METAL)
	S("SashKnot",   V(0.46, 0.40, 0.32), AT(0.50, 3.10, -0.62), SASH_H)
	k.Diamond("SashClasp", AT(0.50, 3.10, -0.74), 0.14, SASH, GOLD)
	P("SashTail1",  V(0.24, 0.92, 0.10), AT(0.42, 2.54, -0.66) * A(0.08, 0, -0.12), SASH)
	P("SashTail1G", V(0.26, 0.08, 0.12), AT(0.37, 2.10, -0.70) * A(0.08, 0, -0.12), GOLD, METAL)
	P("SashTail2",  V(0.20, 0.74, 0.09), AT(0.60, 2.62, -0.64) * A(0.08, 0,  0.14), SASH_H)

	for _, sx in ipairs({ -1, 1 }) do
		local s = sx > 0 and "R" or "L"
		k.bone = "ULeg" .. s
		C("Thigh",     1.22, 0.94, 0.98, AT(0.50 * sx, 2.22, 0), PANTS)
		P("PantStrip", V(0.10, 1.06, 0.12), AT(0.96 * sx, 2.22, 0), PANTS_H)
		k.bone = "LLeg" .. s
		C("Shin",      0.98, 0.88, 0.92, AT(0.50 * sx, 1.40, 0), PANTS)
		C("BootCuff",  0.24, 0.96, 0.96, AT(0.50 * sx, 0.88, 0), INK)
		C("BootGold1", 0.06, 0.99, 0.99, AT(0.50 * sx, 0.99, 0), GOLD, METAL)
		C("BootGold2", 0.05, 0.98, 0.98, AT(0.50 * sx, 0.77, 0), GOLD, METAL)
		k.Chevron("BootChev", AT(0.50 * sx, 0.64, -0.46), 0.40, 0.06, GOLD, METAL)
		k.bone = "Foot" .. s
		P("Boot",     V(0.86, 0.62, 1.04), AT(0.50 * sx, 0.34, -0.02), BOOT)
		P("BootStrap",V(0.90, 0.08, 0.24), AT(0.50 * sx, 0.44, -0.26), BOOT_D)
		S("BootToe",  V(0.84, 0.40, 0.68), AT(0.50 * sx, 0.20, -0.52), BOOT)
		P("BootSole", V(0.90, 0.09, 1.46), AT(0.50 * sx, 0.045, -0.18), INK)
		P("SoleGold", V(0.92, 0.04, 1.48), AT(0.50 * sx, 0.10,  -0.18), GOLD, METAL)
	end

	k.bone = "Chest"
	P("Abdomen",   V(1.86, 0.88, 1.04), AT(0, 3.52, 0), GI)
	P("Torso",     V(2.16, 1.26, 1.14), AT(0, 4.46, 0), GI)
	S("ChestSkin", V(0.76, 0.64, 0.24), AT(0, 4.82, -0.48), SKIN)
	for _, sx in ipairs({ -1, 1 }) do
		P("GiPanel",   V(0.68, 0.72, 0.10), AT(0.62 * sx, 4.46, -0.54), GI_H)
		P("Lapel",     V(0.24, 1.06, 0.14), AT(0.28 * sx, 4.64, -0.56) * A(0, 0, -0.38 * sx), GI_D)
		P("LapelGold", V(0.06, 1.06, 0.16), AT(0.19 * sx, 4.64, -0.57) * A(0, 0, -0.38 * sx), GOLD, METAL)
		P("LapelOut",  V(0.05, 1.02, 0.15), AT(0.37 * sx, 4.64, -0.56) * A(0, 0, -0.38 * sx), GOLD, METAL)
		P("GiSide",    V(0.18, 0.96, 0.90), AT(1.04 * sx, 4.18, 0), GI_D)
	end
	for _, sx in ipairs({ -1, 1 }) do
		local s = sx > 0 and "R" or "L"
		k.bone = "UArm" .. s
		S("Shoulder",  V(0.94, 0.86, 0.94), AT(1.24 * sx, 4.74, 0), GI)
		C("ShoulderG", 0.07, 0.84, 0.84, AT(1.30 * sx, 4.38, 0), GOLD, METAL)
		C("UpperArm",  1.04, 0.68, 0.68, AT(1.30 * sx, 4.08, 0), SKIN)
		k.bone = "LArm" .. s
		C("Forearm",   0.90, 0.62, 0.62, AT(1.32 * sx, 3.16, 0), SKIN)
		C("Wrap",      0.32, 0.72, 0.72, AT(1.32 * sx, 2.74, 0), SASH)
		C("WrapGoldT", 0.05, 0.75, 0.75, AT(1.32 * sx, 2.89, 0), GOLD, METAL)
		C("WrapGoldB", 0.05, 0.75, 0.75, AT(1.32 * sx, 2.59, 0), GOLD, METAL)
		S("Fist",      V(0.60, 0.56, 0.64), AT(1.32 * sx, 2.28, -0.02), SKIN)
	end

	local HC = k.asterFace(SKIN, IRIS, HAIR_S, { sharp = false, browTilt = 0.14, browH = 0.08 })
	local function hc(x: number, y: number, z: number) return AT(HC + V(x, y, z)) end
	P("MouthTalk", V(0.22, 0.11, 0.045), hc(0, -0.43, -0.665), RGB(84, 28, 34), HIDE)
	S("HairCap",  V(1.92, 1.56, 1.78), hc(0, 0.30, 0.12), HAIR)
	S("HairBack", V(1.86, 1.20, 0.92), hc(0, -0.06, 0.50), HAIR_S)
	for _, sx in ipairs({ -1, 1 }) do
		k.SharpSpike("HairBang",  alongY(HC + V(0.22 * sx, 0.78, -0.52), V(0.44 * sx, -1, -0.26)), 0.48, 0.74, HAIR)
		k.SharpSpike("HairBang2", alongY(HC + V(0.52 * sx, 0.66, -0.42), V(0.28 * sx, -1, -0.18)), 0.42, 0.78, HAIR)
		k.SharpSpike("HairSide",  alongY(HC + V(0.82 * sx, 0.44,  0.02), V(0.12 * sx, -1,  0.04)), 0.46, 0.92, HAIR_S)
	end

	return place(k.m, cf, scale)
end

---------------------------------------------------------------- 3. Gorrum (Fat Majin Buu — Beerus-Detailed Regalia)
function M.Gorrum(cf: CFrame, scale: number?): Model
	local k = makeKit("Gorrum")
	local P, S, C = k.P, k.S, k.C
	local PINK   = RGB(255, 152, 198)
	local PINK_S = RGB(218, 110, 160)
	local VEST   = RGB(26, 24, 38)
	local CAPE   = RGB(130, 48, 174)
	local CAPE_D = RGB(82, 24, 118)
	local WHITE  = RGB(246, 246, 252)

	k.bone = "Pelvis"
	S("Hips",      V(2.74, 1.14, 1.88), AT(0, 2.70, 0), WHITE)
	P("Belt",      V(2.88, 0.44, 2.18), AT(0, 3.04, -0.10), VEST)
	P("BeltGoldT", V(2.94, 0.08, 2.24), AT(0, 3.25, -0.10), GOLD, METAL)
	P("BeltGoldB", V(2.94, 0.07, 2.24), AT(0, 2.83, -0.10), GOLD, METAL)
	P("Buckle",    V(0.88, 0.64, 0.16), AT(0, 3.02, -1.20), GOLD, METAL)
	P("BuckleIn",  V(0.66, 0.46, 0.18), AT(0, 3.02, -1.21), VEST)
	P("BuckleM1",  V(0.08, 0.34, 0.20), AT(-0.19, 3.02, -1.22), GOLD, METAL)
	P("BuckleM2",  V(0.08, 0.34, 0.20), AT( 0.19, 3.02, -1.22), GOLD, METAL)
	P("BuckleM3",  V(0.24, 0.08, 0.20), AT(-0.09, 3.06, -1.22) * A(0, 0, -0.65), GOLD, METAL)
	P("BuckleM4",  V(0.24, 0.08, 0.20), AT( 0.09, 3.06, -1.22) * A(0, 0,  0.65), GOLD, METAL)
	for _, sx in ipairs({ -1, 1 }) do
		k.Diamond("BeltStud", AT(0.96 * sx, 3.04, -1.20), 0.14, GOLD, GOLD_D)
	end

	for _, sx in ipairs({ -1, 1 }) do
		local s = sx > 0 and "R" or "L"
		k.bone = "ULeg" .. s
		S("Thigh",     V(1.42, 1.40, 1.42), AT(0.62 * sx, 2.24, 0), WHITE)
		k.bone = "LLeg" .. s
		S("Shin",      V(1.36, 1.24, 1.36), AT(0.58 * sx, 1.36, 0), WHITE)
		C("BootCuff",  0.28, 1.14, 1.14, AT(0.56 * sx, 0.82, 0), VEST)
		C("BootGoldT", 0.07, 1.18, 1.18, AT(0.56 * sx, 0.96, 0), GOLD, METAL)
		C("BootGoldB", 0.06, 1.18, 1.18, AT(0.56 * sx, 0.69, 0), GOLD, METAL)
		k.bone = "Foot" .. s
		P("Boot",      V(0.98, 0.68, 1.12), AT(0.56 * sx, 0.36, -0.02), GOLD, METAL)
		S("BootToe",   V(0.94, 0.52, 0.78), AT(0.56 * sx, 0.28, -0.64) * A(0.24, 0, 0), GOLD, METAL)
		P("BootRidge", V(0.14, 0.38, 0.14), AT(0.56 * sx, 0.44, -0.56) * A(0.3, 0, 0), VEST)
		P("BootSole",  V(1.04, 0.10, 1.52), AT(0.56 * sx, 0.05, -0.20), VEST)
	end

	k.bone = "Chest"
	S("Belly", V(3.26, 2.86, 2.66), AT(0, 4.10, -0.10), PINK)
	S("Chest", V(2.76, 1.54, 2.04), AT(0, 4.86, 0), PINK)
	S("Navel", V(0.22, 0.16, 0.10), AT(0, 3.86, -1.42), PINK_S)
	for _, sx in ipairs({ -1, 1 }) do
		P("Vest",      V(0.30, 1.44, 1.62), AT(1.26 * sx, 4.78, -0.18) * A(0, 0.54 * sx, 0.12 * sx), VEST)
		P("VestGold",  V(0.12, 1.44, 0.16), AT(0.86 * sx, 4.78, -0.88) * A(0, 0.54 * sx, 0.12 * sx), GOLD, METAL)
		P("VestGoldB", V(0.34, 0.09, 1.66), AT(1.30 * sx, 4.08, -0.18) * A(0, 0.54 * sx, 0.12 * sx), GOLD, METAL)
		k.Diamond("CapeClasp", AT(0.90 * sx, 5.20, -0.74), 0.20, CAPE, GOLD)
	end
	P("VestBack",  V(2.48, 1.56, 0.26), AT(0, 4.68, 1.00), VEST)
	P("CapeMid",   V(2.26, 4.42, 0.16), AT(0, 3.00, 1.40) * A(0.10, 0, 0), CAPE)
	P("CapeHem",   V(2.30, 0.14, 0.18), AT(0, 0.84, 1.62) * A(0.10, 0, 0), GOLD, METAL)
	for _, sx in ipairs({ -1, 1 }) do
		P("CapeWing",  V(1.16, 4.28, 0.14), AT(1.30 * sx, 2.96, 1.22) * A(0.10, -0.34 * sx, -0.06 * sx), CAPE_D)
		P("CapeWingG", V(1.18, 0.12, 0.16), AT(1.42 * sx, 0.88, 1.44) * A(0.10, -0.34 * sx, -0.06 * sx), GOLD, METAL)
	end
	S("CapeCollar", V(2.82, 0.54, 0.98), AT(0, 5.28, 0.94), CAPE_D)
	C("Neck",       0.68, 1.12, 1.12, AT(0, 5.30, 0), PINK)

	for _, sx in ipairs({ -1, 1 }) do
		local s = sx > 0 and "R" or "L"
		k.bone = "UArm" .. s
		S("Shoulder",   V(1.14, 1.04, 1.14), AT(1.40 * sx, 4.80, 0), PINK)
		C("UpperArm",   1.18, 0.92, 0.92, AT(1.48 * sx, 4.10, 0), PINK)
		k.bone = "LArm" .. s
		C("Forearm",    0.86, 0.86, 0.86, AT(1.46 * sx, 3.30, 0), PINK)
		C("GloveCuff",  0.28, 1.04, 1.04, AT(1.44 * sx, 3.04, 0), VEST)
		C("GloveGoldT", 0.08, 1.08, 1.08, AT(1.44 * sx, 3.19, 0), GOLD, METAL)
		C("GloveGoldB", 0.07, 1.08, 1.08, AT(1.44 * sx, 2.90, 0), GOLD, METAL)
		C("Glove",      0.66, 0.90, 0.90, AT(1.44 * sx, 2.66, 0), WHITE)
		S("Fist",       V(0.78, 0.70, 0.80), AT(1.44 * sx, 2.18, -0.02), WHITE)
	end

	k.bone = "Head"
	local HC = V(0, 6.16, 0)
	local function hc(x: number, y: number, z: number) return AT(HC + V(x, y, z)) end
	S("Head",         V(1.88, 1.72, 1.78), hc(0, 0.02, 0), PINK)
	S("Jowl",         V(1.74, 0.96, 1.48), hc(0, -0.40, -0.08), PINK)
	P("Mouth",        V(0.76, 0.18, 0.08), hc(0, -0.46, -0.80), RGB(80, 14, 38))
	P("MouthIn",      V(0.58, 0.12, 0.06), hc(0, -0.52, -0.79), RGB(230, 60, 96))
	P("MouthLaugh",   V(0.78, 0.42, 0.07), hc(0, -0.49, -0.79), RGB(80, 14, 38), HIDE)
	P("MouthLaughIn", V(0.58, 0.22, 0.06), hc(0, -0.55, -0.795), RGB(230, 60, 96), HIDE)
	P("MouthFear",    V(0.28, 0.32, 0.07), hc(0, -0.49, -0.80), RGB(56, 10, 28), HIDE)
	for _, sx in ipairs({ -1, 1 }) do
		P("EyeArc1", V(0.36, 0.08, 0.07), hc(0.32 * sx, 0.12, -0.82) * A(0, -0.32 * sx, 0.34 * sx), INK)
		P("EyeArc2", V(0.24, 0.08, 0.07), hc(0.50 * sx, 0.04, -0.75) * A(0, -0.44 * sx, -0.48 * sx), INK)
		P("Brow",    V(0.42, 0.09, 0.07), hc(0.32 * sx, 0.36, -0.78) * A(0, -0.32 * sx, -0.22 * sx), INK)
		S("Hole",    V(0.20, 0.08, 0.20), hc(0.48 * sx, 0.72, 0.08) * A(0, 0, -0.5 * sx), PINK_S)
	end
	local p0 = HC + V(0, 0.74, -0.04)
	local dirs = { V(0, 1, 0.22), V(0, 0.76, 0.70), V(0, 0.16, 1), V(0, -0.38, 0.90) }
	local thick = 0.44
	for i, d in ipairs(dirs) do
		local len = 0.66 - i * 0.07
		local p1 = p0 + d.Unit * len
		P("Antenna",      V(len + 0.14, thick, thick), CFrame.lookAt((p0 + p1) / 2, p1) * A(0, PI / 2, 0), PINK, { Shape = Enum.PartType.Cylinder })
		S("AntennaJoint", V(thick, thick, thick), AT(p1), PINK)
		p0 = p1
		thick *= 0.82
	end
	return place(k.m, cf, scale)
end

---------------------------------------------------------------- 4. Piccolo (Namekian Mentor — Beerus-Detailed Weighted Gear!)
function M.Piccolo(cf: CFrame, scale: number?): Model
	local k = makeKit("Piccolo")
	local P, S, C = k.P, k.S, k.C
	local GREEN   = RGB(82, 168, 76)
	local GREEN_D = RGB(52, 118, 48)
	local PATCH   = RGB(224, 152, 158)
	local GI      = RGB(74, 42, 128)
	local GI_D    = RGB(46, 22, 86)
	local SASH    = RGB(196, 36, 54)
	local WHITE   = RGB(246, 246, 252)
	local WHITE_S = RGB(204, 208, 222)
	local SHOE    = RGB(156, 102, 54)

	-- Pelvis: Purple Namekian gi pants + crimson waist sash with gold trim + diamond buckle
	k.bone = "Pelvis"
	P("Hips",       V(2.04, 0.76, 1.18), AT(0, 2.74, 0), GI)
	P("Sash",       V(2.14, 0.42, 1.28), AT(0, 3.12, 0), SASH)
	P("SashGoldT",  V(2.18, 0.06, 1.32), AT(0, 3.31, 0), GOLD, METAL)
	P("SashGoldB",  V(2.18, 0.06, 1.32), AT(0, 2.93, 0), GOLD, METAL)
	k.Diamond("SashEmblem", AT(0, 3.12, -0.68), 0.16, SASH, GOLD)

	for _, sx in ipairs({ -1, 1 }) do
		local s = sx > 0 and "R" or "L"
		k.bone = "ULeg" .. s
		C("Thigh", 1.24, 1.00, 1.04, AT(0.52 * sx, 2.22, 0), GI)
		k.bone = "LLeg" .. s
		C("Shin",     1.00, 0.96, 0.98, AT(0.52 * sx, 1.40, 0), GI)
		C("ShoeCuff", 0.22, 0.92, 0.92, AT(0.52 * sx, 0.86, 0), GI_D)
		C("ShoeGold", 0.05, 0.95, 0.95, AT(0.52 * sx, 0.96, 0), GOLD, METAL)
		k.bone = "Foot" .. s
		P("Boot",     V(0.86, 0.62, 1.06), AT(0.52 * sx, 0.34, -0.02), SHOE)
		S("BootToe",  V(0.82, 0.42, 0.76), AT(0.52 * sx, 0.22, -0.58) * A(0.18, 0, 0), SHOE)
		P("BootSole", V(0.90, 0.09, 1.48), AT(0.52 * sx, 0.045, -0.18), INK)
	end

	-- Chest: Purple gi + iconic WHITE WEIGHTED SHOULDER MANTLE & BILLOWING WHITE CAPE with gold trim!
	k.bone = "Chest"
	P("Abdomen", V(1.88, 0.88, 1.06), AT(0, 3.52, 0), GI)
	P("Torso",   V(2.26, 1.28, 1.16), AT(0, 4.46, 0), GI)
	P("GiCut",   V(0.62, 0.66, 0.12), AT(0, 4.74, -0.55), GI_D)
	-- Weighted white mantle & pointed shoulder pauldrons
	P("MantleFront", V(2.34, 0.68, 1.28), AT(0, 4.92, 0.02), WHITE)
	P("MantleRim",   V(2.38, 0.08, 1.32), AT(0, 4.58, 0.02), GOLD, METAL)
	for _, sx in ipairs({ -1, 1 }) do
		P("Pauldron",     V(1.18, 0.26, 1.28), AT(1.48 * sx, 5.14, 0.02) * A(0, 0, 0.18 * sx), WHITE)
		P("PauldronGold", V(1.22, 0.08, 1.32), AT(1.50 * sx, 5.00, 0.02) * A(0, 0, 0.18 * sx), GOLD, METAL)
	end
	-- Flowing layered white cape with gold bottom hem
	P("CapeMid", V(2.14, 4.50, 0.14), AT(0, 2.86, 0.86) * A(0.10, 0, 0), WHITE)
	P("CapeHem", V(2.18, 0.12, 0.16), AT(0, 0.66, 1.08) * A(0.10, 0, 0), GOLD, METAL)
	for _, sx in ipairs({ -1, 1 }) do
		P("CapeWing", V(0.94, 4.38, 0.12), AT(1.18 * sx, 2.84, 0.74) * A(0.10, -0.28 * sx, -0.05 * sx), WHITE_S)
	end

	-- Green Namekian arms with iconic pink forearm/bicep patches & gold wrist cuffs
	for _, sx in ipairs({ -1, 1 }) do
		local s = sx > 0 and "R" or "L"
		k.bone = "UArm" .. s
		S("Shoulder", V(0.96, 0.88, 0.94), AT(1.32 * sx, 4.72, 0), GI)
		C("UpperArm", 1.08, 0.76, 0.76, AT(1.36 * sx, 4.10, 0), GREEN)
		C("ArmPatch", 0.44, 0.80, 0.80, AT(1.36 * sx, 4.14, 0), PATCH)
		k.bone = "LArm" .. s
		C("Forearm",  0.96, 0.70, 0.70, AT(1.38 * sx, 3.16, 0), GREEN)
		C("ForePatch",0.44, 0.74, 0.74, AT(1.38 * sx, 3.12, 0), PATCH)
		C("WristRim", 0.14, 0.76, 0.76, AT(1.38 * sx, 2.74, 0), GOLD, METAL)
		S("Fist",     V(0.68, 0.62, 0.72), AT(1.38 * sx, 2.28, -0.02), GREEN)
	end

	-- Namekian head, pointed ears, antennae & iconic WHITE WEIGHTED TURBAN with gold band!
	local HC = k.asterFace(GREEN, INK, GREEN_D, { sharp = true, frown = true, pointedEars = true, browTilt = 0.40, browH = 0.10 })
	local function hc(x: number, y: number, z: number) return AT(HC + V(x, y, z)) end
	-- Weighted white turban wrapping the crown
	S("TurbanMain",  V(1.92, 1.18, 1.88), hc(0, 0.64, 0.06), WHITE)
	S("TurbanTop",   V(1.66, 0.74, 1.62), hc(0, 1.04, 0.08), WHITE)
	C("TurbanBand",  0.22, 1.84, 1.78, hc(0, 0.42, 0.04), WHITE_S)
	C("TurbanGold",  0.07, 1.88, 1.82, hc(0, 0.34, 0.04), GOLD, METAL)
	k.Diamond("TurbanGem", hc(0, 0.56, -0.92), 0.18, SASH, GOLD)
	-- Namekian antennae peeking out below the turban front
	for _, sx in ipairs({ -1, 1 }) do
		P("Antenna", V(0.08, 0.42, 0.08), hc(0.26 * sx, 0.26, -0.82) * A(0.65, 0, -0.25 * sx), GREEN_D)
	end

	return place(k.m, cf, scale)
end

return M
