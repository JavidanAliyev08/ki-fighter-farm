-- ModuleScript: ReplicatedStorage/Shared/AttendantModels
-- Original attendants for the hungry-god event (own designs, low-poly with gold trim and diamond gems like the game's sculpts):
--   AttendantModels.Build("Astrelle", cf, scale?)  star seer: copper skin, night-blue gown, crescent crown, ribbon cape, orbiting stars
--   AttendantModels.Build("Quillon", cf, scale?)   palace steward: emerald tailcoat, auburn hair, monocle, covered silver dish
-- FighterRig v2 skeleton (attribute "Bone" on every part), already posed, anchored, no collisions, no KFF_Fighter tag.
local Rig = require(script.Parent:WaitForChild("FighterRig"))

local M = {}
local V, A, AT = Vector3.new, CFrame.Angles, CFrame.new
local RGB = Color3.fromRGB
local PI = math.pi
local GOLD, INK = RGB(240, 186, 70), RGB(18, 16, 30)
local NEON = { Material = Enum.Material.Neon }
local METAL = { Material = Enum.Material.Metal, Reflectance = 0.12 }

local function kit(name: string)
	local m = Instance.new("Model")
	m.Name = name
	m:SetAttribute("Rig", Rig.Version)
	local k = { model = m, bone = "Chest" }
	function k.P(n: string, size: Vector3, cf: CFrame, color: Color3, props: { [string]: any }?, class: string?): BasePart
		local p = Instance.new(class or "Part") :: BasePart
		p.Name, p.Size, p.CFrame, p.Color = n, size, cf, color
		p.Anchored, p.CanCollide, p.CanTouch, p.CanQuery = true, false, false, false
		p.Material = Enum.Material.SmoothPlastic
		p.TopSurface, p.BottomSurface = Enum.SurfaceType.Smooth, Enum.SurfaceType.Smooth
		for key, v in pairs(props or {}) do (p :: any)[key] = v end
		p:SetAttribute("Bone", k.bone)
		p.Parent = m
		return p
	end
	-- diamond gem with a gold setting, facing -Z
	function k.gem(pos: Vector3, s: number, color: Color3)
		local r = AT(pos) * A(0, 0, PI / 4)
		k.P("GemSet", V(s * 1.45, s * 1.45, 0.08), r, GOLD, METAL)
		k.P("Gem", V(s, s, 0.14), r, color, NEON)
	end
	-- faceted skirt / collar: n tilted panels between two radii
	function k.ring(n: string, count: number, y0: number, y1: number, r0: number, r1: number, depth: number, color: Color3, props: any?, from: number?, to: number?)
		local h = y1 - y0
		for i = from or 1, to or count do
			local a = (i - 0.5) / count * PI * 2
			local w = 2 * math.max(r0, r1) * math.tan(PI / count)
			k.P(n, V(w, math.sqrt(h * h + (r0 - r1) ^ 2), 0.12),
				CFrame.new(0, (y0 + y1) / 2, 0) * A(0, a, 0) * AT(0, 0, (r0 + r1) / 2 * depth) * A(math.atan2(r1 - r0, h), 0, 0), color, props)
		end
	end
	-- head: faceted skull, outlined eyes, brows, nose, mouth
	function k.face(skin: Color3, iris: Color3, brow: Color3, tilt: number)
		k.bone = "Head"
		local dark = skin:Lerp(INK, 0.22)
		k.P("Neck", V(0.5, 0.6, 0.5), AT(0, 5.2, 0), dark)
		k.P("Head", V(1.14, 0.78, 1.06), AT(0, 6.08, 0), skin)
		k.P("Cheeks", V(1.0, 0.42, 0.98), AT(0, 5.62, -0.02), skin)
		k.P("Chin", V(0.62, 0.24, 0.8), AT(0, 5.37, -0.1), skin)
		k.P("Nose", V(0.12, 0.26, 0.14), AT(0, 5.82, -0.56), dark, nil, "WedgePart")
		k.P("Mouth", V(0.3, 0.05, 0.04), AT(0, 5.54, -0.52), INK:Lerp(skin, 0.25))
		for _, s in ipairs({ -1, 1 }) do
			local e = AT(0.28 * s, 6.0, -0.54) * A(0, 0, tilt * s)
			k.P("EyeLine", V(0.38, 0.21, 0.04), e, INK)
			k.P("EyeWhite", V(0.3, 0.13, 0.05), e * AT(0, -0.01, -0.01), RGB(250, 246, 238))
			k.P("Iris", V(0.12, 0.13, 0.05), e * AT(-0.03 * s, -0.01, -0.02), iris)
			k.P("Pupil", V(0.05, 0.09, 0.05), e * AT(-0.03 * s, -0.01, -0.03), INK)
			k.P("Brow", V(0.4, 0.07, 0.07), e * AT(0.02 * s, 0.2, 0) * A(0, 0, tilt * s), brow)
			k.P("Ear", V(0.12, 0.34, 0.24), AT(0.6 * s, 5.92, 0.04), dark)
		end
	end
	function k.arms(sleeve: Color3, hand: Color3, cuff: Color3)
		for _, s in ipairs({ -1, 1 }) do
			local side = s > 0 and "R" or "L"
			k.bone = "UArm" .. side
			k.P("UpperArm", V(0.6, 1.25, 0.62), AT(1.22 * s, 4.2, 0), sleeve)
			k.bone = "LArm" .. side
			k.P("Forearm", V(0.54, 1.0, 0.56), AT(1.33 * s, 3.15, 0), sleeve)
			k.P("Cuff", V(0.68, 0.2, 0.7), AT(1.33 * s, 2.68, 0), cuff, METAL)
			k.P("Hand", V(0.36, 0.5, 0.46), AT(1.33 * s, 2.34, 0), hand)
		end
	end
	function k.done(cf: CFrame, scale: number?, pose: { [string]: Vector3 }): Model
		k.bone = "Pelvis"
		local root = k.P("HumanoidRootPart", V(2, 5.6, 1), AT(0, 2.8, 0), GOLD, { Transparency = 1 })
		root.PivotOffset = AT(0, -2.8, 0)
		m.PrimaryPart = root
		local p: any = Rig.RestPose()
		for key, v in pairs(pose) do p[key] = v end
		Rig.StaticPose(m, p)
		if scale then m:ScaleTo(scale) end
		m:PivotTo(cf)
		return m
	end
	return k
end

-- Star seer ---------------------------------------------------------------------------------------
local function astrelle(cf: CFrame, scale: number?): Model
	local k = kit("Astrelle")
	local P = k.P
	local NIGHT, INDIGO, SKIN, STAR = RGB(28, 30, 78), RGB(74, 56, 150), RGB(196, 124, 92), RGB(255, 214, 90)
	-- long gown that opens towards the ground, gold hem, indigo front panel with a falling line of stars
	k.bone = "Pelvis"
	k.ring("Gown", 10, 1.6, 3.2, 1.05, 0.66, 0.85, NIGHT)
	k.ring("GownLow", 10, 0.2, 1.65, 1.5, 1.04, 0.9, INDIGO)
	k.ring("Hem", 10, 0.1, 0.32, 1.56, 1.5, 0.9, GOLD, METAL)
	P("Panel", V(0.62, 1.7, 0.08), AT(0, 2.35, -0.84) * A(0.2, 0, 0), INDIGO)
	for i = 0, 3 do
		P("StarLine", V(0.16, 0.16, 0.08) * (1 - i * 0.12), AT(0, 2.95 - i * 0.42, -0.79 - i * 0.085) * A(0.2, 0, PI / 4), STAR, NEON)
	end
	P("Belt", V(1.5, 0.22, 1.2), AT(0, 3.2, 0), GOLD, METAL)
	k.gem(V(0, 3.2, -0.64), 0.26, RGB(120, 220, 255))
	k.bone = "Chest"
	P("Waist", V(1.3, 0.8, 0.86), AT(0, 3.6, 0), NIGHT)
	P("Bodice", V(1.78, 1.1, 1.0), AT(0, 4.45, 0), NIGHT)
	for _, s in ipairs({ -1, 1 }) do
		P("Neckline", V(0.12, 1.0, 0.08), AT(0.36 * s, 4.5, -0.53) * A(0, 0, -0.55 * s), GOLD, METAL)
		-- layered pointed shoulders and the two ribbon capes
		P("Shoulder", V(0.95, 0.2, 1.1), AT(1.05 * s, 5.0, 0) * A(0, 0, 0.16 * s), INDIGO)
		P("ShoulderTrim", V(1.02, 0.08, 1.18), AT(1.05 * s, 4.89, 0) * A(0, 0, 0.16 * s), GOLD, METAL)
		P("Ribbon", V(0.6, 2.6, 0.08), AT(0.95 * s, 3.65, 0.72) * A(-0.14, 0, 0.1 * s), INDIGO)
		P("RibbonLow", V(0.5, 1.6, 0.07), AT(1.18 * s, 1.75, 1.08) * A(-0.22, 0, 0.14 * s), NIGHT)
		P("RibbonEnd", V(0.52, 0.12, 0.1), AT(1.29 * s, 0.97, 1.26) * A(-0.22, 0, 0.14 * s), GOLD, METAL)
	end
	k.gem(V(0, 4.42, -0.55), 0.3, RGB(120, 220, 255))
	k.arms(NIGHT, SKIN, GOLD)
	k.face(SKIN, STAR, RGB(40, 24, 60), 0.12)
	-- plum bob hair, crescent crown built from short gold bars
	local HAIR = RGB(52, 26, 70)
	P("HairTop", V(1.28, 0.42, 1.24), AT(0, 6.5, 0.06), HAIR)
	P("HairBack", V(1.3, 1.5, 0.4), AT(0, 5.85, 0.56), HAIR)
	for _, s in ipairs({ -1, 1 }) do
		P("HairSide", V(0.2, 1.3, 0.8), AT(0.67 * s, 5.85, 0.22), HAIR)
		P("HairLock", V(0.22, 0.5, 0.26), AT(0.62 * s, 5.2, -0.16) * A(0, 0, -0.12 * s), HAIR)
		P("Fringe", V(0.62, 0.2, 0.14), AT(0.3 * s, 6.38, -0.56) * A(0, 0, -0.28 * s), HAIR)
	end
	for i = -4, 4 do
		local a = i * 0.3
		local w = 0.26 - math.abs(i) * 0.035
		P("Crescent", V(0.26, w, 0.12), AT(math.sin(a) * 0.72, 7.4 - math.cos(a) * 0.72, -0.5) * A(0, 0, a), GOLD, METAL)
	end
	k.gem(V(0, 6.72, -0.6), 0.2, RGB(120, 220, 255))
	-- little stars circling her
	k.bone = "Pelvis"
	for i = 0, 6 do
		local a = i / 7 * PI * 2 + 0.3
		local c = AT(math.cos(a) * 2.5, 3.6 + math.sin(a * 2) * 0.7, math.sin(a) * 2.2)
		for _, r in ipairs({ 0, PI / 4 }) do
			P("OrbitStar", V(0.2, 0.2, 0.06), c * A(0, 0, r), STAR, NEON)
		end
	end
	return k.done(cf, scale, {
		uaR = V(0.2, 1.0, 0), laR = V(1.3, 0, 0), uaL = V(0.2, -1.0, 0), laL = V(1.3, 0, 0), head = V(-0.03, 0, 0),
	})
end

-- Palace steward ----------------------------------------------------------------------------------
local function quillon(cf: CFrame, scale: number?): Model
	local k = kit("Quillon")
	local P = k.P
	local GREEN, DEEP, SKIN, IVORY = RGB(22, 120, 88), RGB(12, 66, 56), RGB(236, 190, 148), RGB(246, 238, 220)
	local SILVER, HAIR = RGB(206, 212, 224), RGB(150, 58, 34)
	k.bone = "Pelvis"
	P("Hips", V(1.45, 0.6, 0.9), AT(0, 2.85, 0), INK)
	for _, s in ipairs({ -1, 1 }) do
		local side = s > 0 and "R" or "L"
		-- coat tails (back) and short front flaps
		P("CoatTail", V(0.8, 2.2, 0.12), AT(0.46 * s, 2.1, 0.66) * A(-0.14, 0, 0.07 * s), GREEN)
		P("TailTrim", V(0.8, 0.12, 0.15), AT(0.54 * s, 1.05, 0.82) * A(-0.14, 0, 0.07 * s), GOLD, METAL)
		P("CoatSide", V(0.12, 1.1, 0.95), AT(0.84 * s, 2.65, 0.14) * A(0, 0, 0.1 * s), GREEN)
		k.bone = "ULeg" .. side
		P("Thigh", V(0.68, 1.15, 0.74), AT(0.46 * s, 2.25, 0), INK)
		k.bone = "LLeg" .. side
		P("Shin", V(0.58, 1.15, 0.64), AT(0.5 * s, 1.25, 0), INK)
		P("BootTop", V(0.68, 0.14, 0.74), AT(0.5 * s, 0.95, 0), GOLD, METAL)
		k.bone = "Foot" .. side
		P("Boot", V(0.6, 0.6, 0.7), AT(0.5 * s, 0.55, 0.02), DEEP)
		P("Shoe", V(0.6, 0.3, 1.1), AT(0.5 * s, 0.16, -0.2), DEEP)
		k.bone = "Pelvis"
	end
	k.bone = "Chest"
	P("Waist", V(1.36, 0.8, 0.9), AT(0, 3.55, 0), GREEN)
	P("Torso", V(1.84, 1.2, 1.04), AT(0, 4.45, 0), GREEN)
	P("Waistcoat", V(0.8, 1.5, 0.08), AT(0, 4.1, -0.53), IVORY)
	for i = 0, 2 do P("Button", V(0.11, 0.11, 0.06), AT(0, 4.2 - i * 0.32, -0.59) * A(0, 0, PI / 4), GOLD, METAL) end
	for _, s in ipairs({ -1, 1 }) do
		P("Lapel", V(0.28, 1.35, 0.1), AT(0.46 * s, 4.32, -0.56) * A(0, 0, -0.2 * s), DEEP)
		P("LapelTrim", V(0.06, 1.35, 0.12), AT(0.33 * s, 4.3, -0.57) * A(0, 0, -0.2 * s), GOLD, METAL)
		P("Epaulette", V(0.8, 0.16, 1.0), AT(1.1 * s, 4.98, 0) * A(0, 0, -0.1 * s), GOLD, METAL)
		P("CollarWing", V(0.5, 0.62, 0.12), AT(0.36 * s, 5.3, -0.26) * A(0, 0.75 * s, -0.16 * s), DEEP)
		P("Bow", V(0.34, 0.26, 0.12), AT(0.2 * s, 4.96, -0.6) * A(0, 0, 0.25 * s), RGB(206, 60, 70))
	end
	P("CollarBack", V(1.0, 0.62, 0.12), AT(0, 5.3, 0.36), DEEP)
	k.gem(V(0, 4.96, -0.66), 0.13, RGB(110, 255, 190))
	k.arms(GREEN, IVORY, GOLD)
	k.face(SKIN, RGB(70, 220, 150), HAIR, -0.06)
	-- swept auburn hair with a low tail, curled moustache, monocle with a chain
	P("HairTop", V(1.24, 0.36, 1.2), AT(0, 6.52, 0.1) * A(-0.1, 0, 0), HAIR)
	P("HairBack", V(1.22, 0.9, 0.3), AT(0, 6.1, 0.6), HAIR)
	P("Quiff", V(0.8, 0.42, 0.5), AT(-0.16, 6.72, -0.34) * A(0.35, 0, 0.14), HAIR)
	P("TailTie", V(0.34, 0.16, 0.34), AT(0, 5.62, 0.76), GOLD, METAL)
	P("HairTail", V(0.28, 1.0, 0.24), AT(0, 5.1, 0.84) * A(-0.12, 0, 0), HAIR)
	for _, s in ipairs({ -1, 1 }) do
		P("Sideburn", V(0.1, 0.6, 0.3), AT(0.58 * s, 5.98, -0.22), HAIR)
		P("Moustache", V(0.3, 0.09, 0.08), AT(0.16 * s, 5.63, -0.56) * A(0, 0, -0.15 * s), HAIR)
		P("MoustacheTip", V(0.08, 0.18, 0.08), AT(0.32 * s, 5.68, -0.56) * A(0, 0, -0.4 * s), HAIR)
	end
	for i = 0, 7 do
		local a = i / 8 * PI * 2
		P("Monocle", V(0.21, 0.05, 0.06), AT(0.28 + math.sin(a) * 0.24, 6.0 + math.cos(a) * 0.24, -0.62) * A(0, 0, -a), GOLD, METAL)
	end
	P("Chain", V(0.03, 0.9, 0.03), AT(0.52, 5.42, -0.58) * A(0, 0, 0.06), GOLD, METAL)
	-- covered dish over the raised right hand
	k.bone = "Pelvis"
	local D = V(1.2, 4.08, -1.85)
	local up = A(0, 0, PI / 2)
	local CYL = { Shape = Enum.PartType.Cylinder, Material = Enum.Material.Metal, Reflectance = 0.2 }
	P("Tray", V(0.1, 2.0, 2.0), AT(D) * up, GOLD, CYL)
	P("TrayTop", V(0.1, 1.8, 1.8), AT(D + V(0, 0.06, 0)) * up, SILVER, CYL)
	for i = 0, 9 do
		local h = (i + 0.5) / 10
		local r = 1.6 * math.sqrt(1 - h * h)
		P("Cloche", V(0.085, r, r), AT(D + V(0, 0.1 + h * 0.8, 0)) * up, SILVER, CYL)
	end
	P("Knob", V(0.2, 0.2, 0.2), AT(D + V(0, 0.98, 0)) * A(PI / 4, 0, PI / 4), GOLD, METAL)
	return k.done(cf, scale, {
		uaR = V(0.3, 0, 0), laR = V(1.3, 0, 0), uaL = V(0.12, -0.8, 0), laL = V(1.35, 0, 0), head = V(0.04, 0, 0),
	})
end

-- Whis (Angel attendant for Beerus — ultra-smooth sculpted & Beerus-detailed) ---------------------
local function whis(cf: CFrame, scale: number?): Model
	local k = kit("Whis")
	local P = k.P
	local SKIN       = RGB(196, 226, 250)
	local SKIN_SHADE = RGB(144, 184, 224)
	local HAIR       = RGB(246, 248, 255)
	local HAIR_SHADE = RGB(198, 208, 228)
	local EYE_IRIS   = RGB(184, 140, 236)
	local LIP        = RGB(166, 118, 214)
	local HALO_CYAN  = RGB(132, 228, 255)
	local MAROON     = RGB(126, 18, 70)
	local MAROON_HI  = RGB(154, 30, 88)
	local MAROON_DK  = RGB(78, 10, 44)
	local SLATE      = RGB(32, 34, 50)
	local SLATE_DK   = RGB(20, 22, 34)
	local WHITE      = RGB(246, 248, 255)
	local W_GOLD     = RGB(246, 208, 66)
	local ORANGE     = RGB(248, 142, 22)
	local SASH_BLUE  = RGB(32, 108, 218)
	local SASH_HI    = RGB(72, 152, 248)
	local STAFF_BLUE = RGB(22, 102, 212)
	local ORB_DARK   = RGB(14, 12, 24)
	local W_METAL    = { Material = Enum.Material.Metal, Reflectance = 0.20 }

	local function S(n: string, size: Vector3, cframe: CFrame, color: Color3, props: { [string]: any }?): BasePart
		local p = P(n, size, cframe, color, props)
		local sm = Instance.new("SpecialMesh")
		sm.MeshType = Enum.MeshType.Sphere
		sm.Parent = p
		return p
	end

	local function C(n: string, h: number, d: number, cframe: CFrame, color: Color3, props: { [string]: any }?): BasePart
		local pr = props and table.clone(props) or {}
		pr.Shape = Enum.PartType.Cylinder
		return P(n, V(h, d, d), cframe * A(0, 0, PI / 2), color, pr)
	end

	-- 1. Pelvis, silky-smooth 24-segment flared maroon gown, gold double hem, detailed tabard & royal blue sash
	k.bone = "Pelvis"
	k.ring("RobeUpper", 24, 2.05, 3.16, 0.96, 0.72, 0.86, MAROON)
	k.ring("RobeMid",   24, 1.05, 2.08, 1.24, 0.95, 0.88, MAROON)
	k.ring("RobeLow",   24, 0.34, 1.08, 1.46, 1.23, 0.90, MAROON_DK)
	k.ring("RobeHem",   24, 0.22, 0.36, 1.52, 1.46, 0.90, SLATE)
	k.ring("RobeGold1", 24, 0.35, 0.42, 1.48, 1.45, 0.91, W_GOLD, W_METAL)
	k.ring("RobeGold2", 24, 0.20, 0.25, 1.54, 1.52, 0.91, W_GOLD, W_METAL)

	P("TabardMid",    V(0.74, 2.60, 0.12), AT(0, 1.78, -0.95) * A(0.18, 0, 0), SLATE)
	P("TabardStripe", V(0.18, 2.42, 0.14), AT(0, 1.78, -0.97) * A(0.18, 0, 0), ORANGE)
	for _, s in ipairs({ -1, 1 }) do
		P("TabardGold",  V(0.08, 2.58, 0.14), AT(0.34 * s, 1.78, -0.96) * A(0.18, 0, 0), W_GOLD, W_METAL)
		P("TabardWhite", V(0.05, 2.54, 0.13), AT(0.40 * s, 1.78, -0.95) * A(0.18, 0, 0), WHITE)
	end
	P("TabardGemRim", V(0.28, 0.28, 0.08), AT(0, 1.04, -1.10) * A(0.18, 0, PI / 4), W_GOLD, W_METAL)
	P("TabardGem",    V(0.16, 0.16, 0.12), AT(0, 1.04, -1.11) * A(0.18, 0, PI / 4), HALO_CYAN, NEON)

	P("SashMain",   V(1.66, 0.36, 1.20), AT(0, 3.10, 0), SASH_BLUE)
	P("SashGoldT",  V(1.72, 0.06, 1.26), AT(0, 3.27, 0), W_GOLD, W_METAL)
	P("SashGoldB",  V(1.72, 0.05, 1.26), AT(0, 2.93, 0), W_GOLD, W_METAL)
	S("SashKnot",   V(0.44, 0.38, 0.34), AT(-0.48, 3.06, -0.62), SASH_HI)
	P("SashGemRim", V(0.22, 0.22, 0.08), AT(-0.48, 3.06, -0.76) * A(0, 0, PI / 4), W_GOLD, W_METAL)
	P("SashGem",    V(0.13, 0.13, 0.11), AT(-0.48, 3.06, -0.77) * A(0, 0, PI / 4), HALO_CYAN, NEON)
	P("SashTail1",  V(0.28, 1.42, 0.10), AT(-0.56, 2.28, -0.75) * A(0.16, 0.18, -0.10), SASH_BLUE)
	P("SashTail1G", V(0.30, 0.08, 0.12), AT(-0.62, 1.60, -0.86) * A(0.16, 0.18, -0.10), W_GOLD, W_METAL)
	P("SashTail2",  V(0.22, 1.10, 0.09), AT(-0.36, 2.44, -0.77) * A(0.16, 0.10, 0.08), SASH_BLUE:Lerp(INK, 0.18))

	for _, s in ipairs({ -1, 1 }) do
		local side = s > 0 and "R" or "L"
		k.bone = "ULeg" .. side
		P("Thigh", V(0.56, 1.1, 0.56), AT(0.42 * s, 2.25, 0), MAROON_DK)
		k.bone = "LLeg" .. side
		P("Shin", V(0.46, 1.1, 0.48), AT(0.44 * s, 1.20, 0), SLATE_DK)
		k.bone = "Foot" .. side
		P("BootUpper", V(0.48, 0.46, 0.62), AT(0.44 * s, 0.42, -0.02), SLATE_DK)
		P("BootToe",   V(0.46, 0.24, 0.88), AT(0.44 * s, 0.16, -0.24), SLATE_DK)
		P("BootSole",  V(0.48, 0.08, 0.92), AT(0.44 * s, 0.04, -0.24), WHITE)
		P("BootHeel",  V(0.26, 0.22, 0.26), AT(0.44 * s, 0.11, 0.16), WHITE)
	end

	-- 2. Chest, maroon turtleneck, pointed black-and-white shoulder mantle, gold yoke & cyan halo
	k.bone = "Chest"
	P("Waist",      V(1.36, 0.88, 0.90), AT(0, 3.60, 0), MAROON)
	P("TorsoCore",  V(1.74, 1.26, 1.02), AT(0, 4.46, 0), SLATE)
	P("ChestFront", V(1.56, 1.12, 0.18), AT(0, 4.46, -0.48), SLATE)

	C("Collar",     0.64, 0.82, AT(0, 5.20, 0), MAROON)
	C("CollarTrim", 0.08, 0.86, AT(0, 5.48, 0), W_GOLD, W_METAL)
	C("CollarMid",  0.08, 0.85, AT(0, 5.14, 0), MAROON_DK)

	P("GoldYoke",    V(0.18, 1.46, 1.32), AT(0, 4.98, -0.02) * A(0.08, 0, PI / 2), W_GOLD, { Shape = Enum.PartType.Cylinder, Material = Enum.Material.Metal, Reflectance = 0.20 })
	P("GoldYokeBar", V(0.76, 0.14, 0.12), AT(0, 4.86, -0.57), W_GOLD, W_METAL)

	for _, s in ipairs({ -1, 1 }) do
		P("MantleWing",     V(1.28, 0.24, 1.26), AT(1.16 * s, 4.96, 0.02) * A(0, 0, 0.14 * s), SLATE)
		P("MantleWingTip",  V(0.68, 0.18, 1.08), AT(1.90 * s, 5.08, 0.04) * A(0, 0, 0.26 * s), SLATE)
		P("MantleGoldTop",  V(1.24, 0.06, 1.22), AT(1.18 * s, 5.09, 0.02) * A(0, 0, 0.14 * s), W_GOLD, W_METAL)
		P("WhiteRimUnder",  V(1.36, 0.09, 1.32), AT(1.22 * s, 4.82, 0.02) * A(0, 0, 0.14 * s), WHITE)
		P("WhiteRimTip",    V(0.70, 0.08, 1.12), AT(1.92 * s, 4.96, 0.04) * A(0, 0, 0.26 * s), WHITE)
		P("WhiteRimFront",  V(0.11, 1.48, 0.12), AT(0.84 * s, 4.18, -0.56) * A(0, 0, 0.34 * s), WHITE)
		P("WhiteRimBack",   V(0.11, 1.48, 0.12), AT(0.84 * s, 4.18,  0.54) * A(0, 0, 0.34 * s), WHITE)
		P("GoldRail",       V(0.09, 1.58, 0.10), AT(0.32 * s, 4.10, -0.57), W_GOLD, W_METAL)
		P("GoldRailBack",   V(0.09, 1.42, 0.10), AT(0.32 * s, 4.14,  0.55), W_GOLD, W_METAL)
		P("ChestSideMaroon",V(0.42, 0.86, 0.92), AT(0.76 * s, 3.84, 0), MAROON_HI)
		P("MantleStud",     V(0.16, 0.16, 0.08), AT(0.58 * s, 4.54, -0.58) * A(0, 0, PI / 4), W_GOLD, W_METAL)
	end

	P("OrangeBar",   V(0.24, 1.48, 0.10), AT(0, 4.04, -0.58), ORANGE)
	P("ChestGemSet", V(0.38, 0.38, 0.08), AT(0, 4.46, -0.60) * A(0, 0, PI / 4), W_GOLD, W_METAL)
	P("ChestGem",    V(0.22, 0.22, 0.12), AT(0, 4.46, -0.61) * A(0, 0, PI / 4), HALO_CYAN, NEON)

	-- 48-segment ULTRA-SMOOTH floating cyan angel halo ring
	local haloCenter = AT(0, 5.26, 0.08) * A(-0.46, 0, 0.12)
	local haloR, haloSegs = 1.68, 48
	for i = 1, haloSegs do
		local a = (i - 0.5) / haloSegs * PI * 2
		local segLen = 2 * haloR * math.tan(PI / haloSegs) + 0.03
		local segCF = haloCenter * A(0, a, 0) * AT(0, 0, haloR)
		P("AngelHalo",     V(segLen, 0.13, 0.13), segCF, HALO_CYAN)
		P("AngelHaloGlow", V(segLen, 0.065, 0.065), segCF, HALO_CYAN, NEON)
	end

	-- 3. Smooth cylindrical slender maroon arms, double gold & white angel cuffs, sculpted hands
	local rightHand: BasePart? = nil
	for _, s in ipairs({ -1, 1 }) do
		local side = s > 0 and "R" or "L"
		k.bone = "UArm" .. side
		S("ShoulderCap", V(0.76, 0.66, 0.76), AT(1.16 * s, 4.68, 0), MAROON)
		C("UpperArm",    1.22, 0.50, AT(1.22 * s, 4.10, 0), MAROON)
		S("Elbow",       V(0.48, 0.44, 0.48), AT(1.28 * s, 3.56, 0), MAROON_DK)
		k.bone = "LArm" .. side
		C("Forearm",     1.04, 0.46, AT(1.30 * s, 3.06, 0), MAROON)
		C("CuffWhite",   0.22, 0.54, AT(1.30 * s, 2.56, 0), WHITE)
		C("CuffGoldT",   0.07, 0.58, AT(1.30 * s, 2.66, 0), W_GOLD, W_METAL)
		C("CuffGoldB",   0.07, 0.58, AT(1.30 * s, 2.46, 0), W_GOLD, W_METAL)
		local h = S("Hand", V(0.40, 0.50, 0.44), AT(1.30 * s, 2.22, 0), SKIN)
		if s > 0 then rightHand = h end
	end

	-- 4. Sculpted head, anime face & tall white ridged pompadour hair
	k.bone = "Head"
	P("Neck",       V(0.62, 0.54, 0.54), AT(0, 5.48, 0.02) * A(0, 0, PI / 2), SKIN_SHADE, { Shape = Enum.PartType.Cylinder })
	S("HeadUpper",  V(1.38, 1.32, 1.30), AT(0, 6.26, 0.04), SKIN)
	S("HeadLower",  V(1.12, 0.96, 1.12), AT(0, 5.88, -0.02), SKIN)
	S("ChinSculpt", V(0.60, 0.50, 0.72), AT(0, 5.56, -0.14), SKIN)
	S("ChinDimple", V(0.14, 0.07, 0.06), AT(0, 5.58, -0.49), SKIN_SHADE)
	P("Nose",       V(0.09, 0.24, 0.14), AT(0, 5.98, -0.60) * A(0.12, 0, 0), SKIN_SHADE, nil, "WedgePart")
	S("LipUpper",   V(0.28, 0.07, 0.08), AT(0, 5.72, -0.55), LIP)
	P("LipLine",    V(0.24, 0.02, 0.06), AT(0, 5.69, -0.57), INK)

	for _, s in ipairs({ -1, 1 }) do
		local e = AT(0.28 * s, 6.14, -0.55) * A(0, -0.22 * s, -0.04 * s)
		P("EyelinerTop", V(0.34, 0.052, 0.05), e * AT(0.01 * s, 0.092, 0), INK)
		P("EyelashWing", V(0.13, 0.036, 0.05), e * AT(0.18 * s, 0.112, 0) * A(0, 0, 0.28 * s), INK)
		P("EyelinerBot", V(0.28, 0.024, 0.05), e * AT(0, -0.072, 0), INK)
		P("EyeWhite",    V(0.28, 0.132, 0.05), e * AT(0, 0.01, -0.008), WHITE)
		S("Iris",        V(0.15, 0.136, 0.06), e * AT(-0.01 * s, 0.01, -0.016), EYE_IRIS)
		S("Pupil",       V(0.068, 0.078, 0.06), e * AT(-0.01 * s, 0.01, -0.024), INK)
		S("EyeShine",    V(0.042, 0.042, 0.05), e * AT(0.032 * s, 0.038, -0.032), WHITE)
		P("BrowInner",   V(0.19, 0.040, 0.05), e * AT(-0.06 * s, 0.235, -0.01) * A(0, 0, 0.22 * s), INK)
		P("BrowOuter",   V(0.17, 0.034, 0.05), e * AT(0.10 * s, 0.225, -0.01) * A(0, 0, -0.24 * s), INK)
		S("EarOuter",    V(0.18, 0.42, 0.28), AT(0.67 * s, 6.08, 0.06) * A(0, 0, -0.10 * s), SKIN)
		S("EarInner",    V(0.10, 0.26, 0.16), AT(0.71 * s, 6.06, 0.03), SKIN_SHADE)
	end

	S("HairBackCap",   V(1.46, 1.38, 1.14), AT(0, 6.44, 0.24), HAIR)
	S("HairTopBase",   V(1.42, 0.68, 1.30), AT(0, 6.72, 0.08), HAIR)
	for _, s in ipairs({ -1, 1 }) do
		S("HairSideSweep", V(0.34, 0.86, 0.96), AT(0.63 * s, 6.50, 0.16) * A(0, 0, 0.10 * s), HAIR)
		P("HairSideLine",  V(0.04, 0.52, 0.68), AT(0.77 * s, 6.54, 0.18) * A(0, 0, 0.10 * s), HAIR_SHADE)
	end
	S("HairTowerCore", V(1.42, 2.34, 1.28), AT(0, 7.60, 0.06) * A(-0.04, 0, 0), HAIR)
	S("HairTowerMid",  V(1.30, 1.66, 1.18), AT(0, 8.04, 0.08) * A(-0.05, 0, 0), HAIR)
	S("HairTowerTop",  V(1.12, 1.04, 1.02), AT(0, 8.44, 0.10) * A(-0.06, 0, 0), HAIR)
	for i = -2, 2 do
		local x = i * 0.21
		local h = 1.56 - math.abs(i) * 0.12
		S("HairRidgeF", V(0.24, h, 0.18), AT(x, 7.52, -0.44) * A(-0.04, 0, 0), HAIR)
		if i < 2 then
			P("HairGrooveF", V(0.026, h * 0.72, 0.045), AT(x + 0.105, 7.52, -0.51) * A(-0.04, 0, 0), HAIR_SHADE)
		end
	end

	-- Apply graceful attendant pose before placing upright Angel Staff through his right hand
	k.bone = "Pelvis"
	local root = P("HumanoidRootPart", V(2, 5.6, 1), AT(0, 2.8, 0), GOLD, { Transparency = 1 })
	root.PivotOffset = AT(0, -2.8, 0)
	k.model.PrimaryPart = root
	local pose: any = Rig.RestPose()
	pose.uaR = V(0.28, -0.14, -0.18)
	pose.laR = V(0.72, 0.0, -0.04)
	pose.uaL = V(0.18, -0.45, 0.08)
	pose.laL = V(1.18, 0.0, 0.10)
	pose.head = V(0.03, 0.14, 0.02)
	Rig.StaticPose(k.model, pose)

	-- 5. Ultra-smooth Angel Staff (14-step seamless gold flare, 36-seg seamless cyan ring, starlight obsidian orb)
	k.bone = "Chest"
	local hp = rightHand and rightHand.Position or V(1.56, 3.0, -0.60)
	local sx, sz = hp.X + 0.04, hp.Z - 0.10
	C("StaffShaft",    5.22, 0.22, AT(sx, 2.90, sz), STAFF_BLUE)
	C("StaffEndCap",   0.34, 0.25, AT(sx, 0.22, sz), W_GOLD, W_METAL)
	C("StaffMidRing1", 0.08, 0.26, AT(sx, 1.50, sz), W_GOLD, W_METAL)
	C("StaffMidRing2", 0.08, 0.26, AT(sx, 4.10, sz), W_GOLD, W_METAL)
	C("StaffGoldBand", 0.10, 0.28, AT(sx, 5.46, sz), W_GOLD, W_METAL)
	local flareY = 5.50
	for i = 0, 13 do
		local f = i / 13
		local r = 0.22 + (f * f) * 0.44
		C("StaffFlare", 0.12, r, AT(sx, flareY + i * 0.095, sz), W_GOLD, W_METAL)
	end
	local topY = flareY + 13 * 0.095 + 0.08
	local ringCenter = AT(sx, topY + 0.72, sz)
	local staffR, staffSegs = 0.66, 36
	for i = 1, staffSegs do
		local a = (i - 0.5) / staffSegs * PI * 2
		local segLen = 2 * staffR * math.tan(PI / staffSegs) + 0.025
		P("StaffRing",     V(segLen, 0.105, 0.105), ringCenter * A(0, 0, a) * AT(0, staffR, 0), HALO_CYAN)
		P("StaffRingGlow", V(segLen, 0.052, 0.052), ringCenter * A(0, 0, a) * AT(0, staffR, 0), HALO_CYAN, NEON)
	end
	S("StaffOrb",     V(0.72, 0.72, 0.72), AT(sx, topY + 0.72, sz), ORB_DARK, { Material = Enum.Material.Glass, Reflectance = 0.45 })
	S("StaffOrbCore", V(0.36, 0.36, 0.36), AT(sx, topY + 0.72, sz), RGB(90, 140, 210), { Material = Enum.Material.Neon, Transparency = 0.50 })

	-- Subtle angelic ForceField aura complementing Beerus's purple aura
	local aura = P("Aura", V(5.4, 5.4, 5.4), AT(0, 3.3, 0), HALO_CYAN, {
		Shape = Enum.PartType.Ball,
		Material = Enum.Material.ForceField,
		Transparency = 0.25,
	})
	aura:SetAttribute("Bone", nil)

	if scale then k.model:ScaleTo(scale) end
	k.model:PivotTo(cf)
	return k.model
end

local BUILD = { Astrelle = astrelle, Quillon = quillon, Whis = whis }
function M.Build(id: string, cf: CFrame, scale: number?): Model
	return BUILD[id](cf, scale)
end

return M
