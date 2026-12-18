-- ModuleScript: Shared/Cutscene/SacrificeModels
-- Opening cutscene modelləri (FighterRig v2 skeleti: hər hissənin "Bone" atributu var; CalamityModels.Poser ilə pozalanır).
--   SacrificeModels.Kaizar(cf, scale)  -> Majin şahzadə (SSJ2): göy kombinezon, ağ zireh, ağ əlcək/çəkmə, qızılı alov saç, alnında "M"
--   SacrificeModels.Rion(cf, scale)    -> oğul: bənövşəyi saç, yaşıl gi, narıncı qurşaq
--   SacrificeModels.Gorrum(cf, scale)  -> çəhrayı canavar: kök gövdə, qara jilet, bənövşəyi plaş, antena
-- Xüsusi hissə adları (cutscene istifadə edir): "MajinM" (alındakı M), "EyeWhite"/"Iris"/"EyeShine" (açıq göz),
-- "EyeClosed" (yumulu göz, əvvəlcə görünməz), "Tear" (göz yaşı, görünməz), saç hissələri "Hair*",
-- Kaizar döyüş izləri (görünməz): "Smirk"/"SmirkTeeth", "Blood", "Bruise", "Rip", "ChestSkin"; zireh "Armor*".
-- İfadələr (görünməz): Kaizar "MouthTalk"/"MouthSoft"/"MouthScream"+"ScreamTeeth"/"BrowSad"/"TearB"/"TearC",
--   Rion "MouthTalk", Gorrum "MouthLaugh"+"MouthLaughIn"/"MouthFear".
-- Hamısı anchored, toqquşmasız, yalnız client-də qurulur.
local Rig = require(script.Parent.Parent:WaitForChild("FighterRig"))

local M = {}
local V = Vector3.new
local A = CFrame.Angles
local RGB = Color3.fromRGB
local PI = math.pi
local DARK = RGB(26, 24, 30)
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

-- pos nöqtəsində +Y oxu dir istiqamətinə baxan CFrame
local function alongY(pos: Vector3, dir: Vector3, xHint: Vector3?): CFrame
	local d = dir.Unit
	local ref = xHint or (math.abs(d.X) > 0.95 and V(0, 0, 1) or V(1, 0, 0))
	local x = ref - d * ref:Dot(d)
	if x.Magnitude < 1e-4 then x = d:Cross(V(0, 0, 1)) end
	return CFrame.fromMatrix(pos, x.Unit, d)
end

-- builder: hər hissəyə cari sümük adı yazılır
local function builder(name: string)
	local m = Instance.new("Model")
	m.Name = name
	m:SetAttribute("Rig", Rig.Version)
	local b = { m = m, bone = "Pelvis" }
	function b.P(n: string, size: Vector3, cf: CFrame, color: Color3, props: { [string]: any }?, class: string?): BasePart
		local p = newPart(m, n, size, cf, color, props, class)
		p:SetAttribute("Bone", b.bone)
		return p
	end
	-- tikan (iki çarpaz üçbucaq prizma). cf +Y = tikan istiqaməti, dib cf nöqtəsində
	function b.Spike(n: string, cf: CFrame, w: number, h: number, color: Color3, mode: string?, props: { [string]: any }?)
		local base = cf * CFrame.new(0, h / 2, 0)
		local t = math.max(0.05, w * 0.5)
		local yaws = mode == "F" and { PI / 2 } or mode == "S" and { 0 } or { 0, PI / 2 }
		for _, y in yaws do
			local c = base * A(0, y, 0)
			b.P(n, V(t, h, w / 2), c * CFrame.new(0, 0, -w / 4), color, props, "WedgePart")
			b.P(n, V(t, h, w / 2), c * CFrame.new(0, 0, w / 4) * A(0, PI, 0), color, props, "WedgePart")
		end
	end
	local root = newPart(m, "HumanoidRootPart", V(2, 5.6, 1), CFrame.new(0, ROOT_Y, 0), DARK, { Transparency = 1, CastShadow = false })
	root.PivotOffset = CFrame.new(0, -ROOT_Y, 0)
	m.PrimaryPart = root
	return b
end

local function place(m: Model, cf: CFrame, scale: number?): Model
	m:PivotTo(cf)
	if scale and scale ~= 1 then m:ScaleTo(scale) end
	return m
end

local at = CFrame.new
local FAB = { Material = Enum.Material.Fabric }
local BALL = { Shape = Enum.PartType.Ball }
local CYL = { Shape = Enum.PartType.Cylinder }
local HC = V(0, 5.9, 0)
local function hc(x: number, y: number, z: number): CFrame return CFrame.new(HC + V(x, y, z)) end

-- ümumi üz: göz (açıq + yumulu), qaş, burun, ağız, qulaq
local function face(b, skin: Color3, o: { [string]: any })
	b.bone = "Head"
	local P = b.P
	P("Head", V(1.38, 1.38, 1.38), hc(0, 0, 0), skin, BALL)
	P("Jaw", V(0.98, 0.56, 0.86), hc(0, -0.35, -0.1), skin)
	P("Chin", V(0.46, 0.25, 0.3), hc(0, -0.58, -0.42), skin)
	P("Nose", V(0.13, 0.22, 0.14), hc(0, -0.1, -0.69), skin:Lerp(DARK, 0.08))
	P("Mouth", V(o.mouthW or 0.26, 0.045, 0.04), hc(0, -0.41, -0.57), RGB(110, 40, 40))
	if o.frown then
		for _, sx in { -1, 1 } do
			P("MouthCorner", V(0.08, 0.045, 0.04), hc(0.15 * sx, -0.44, -0.555) * A(0, 0, 0.5 * sx), RGB(110, 40, 40))
		end
	end
	for _, sx in { -1, 1 } do
		local yaw = A(0, -0.42 * sx, 0)
		local slant = o.sharp and 0.3 or 0.16
		P("EyeWhite", V(0.32, o.sharp and 0.12 or 0.16, 0.06), hc(0.26 * sx, 0, -0.62) * yaw * A(0, 0, slant * sx), RGB(250, 250, 250))
		P("Iris", V(0.12, o.sharp and 0.11 or 0.15, 0.05), hc(0.23 * sx, -0.01, -0.65) * yaw, o.iris)
		P("EyeShine", V(0.045, 0.045, 0.02), hc(0.21 * sx, 0.02, -0.675) * yaw, RGB(255, 255, 255))
		P("EyeClosed", V(0.34, 0.05, 0.07), hc(0.26 * sx, -0.02, -0.63) * yaw * A(0, 0, -0.1 * sx), skin:Lerp(DARK, 0.55), { Transparency = 1 })
		P("Lid", V(0.36, 0.06, 0.07), hc(0.26 * sx, 0.07, -0.63) * yaw * A(0, 0, (slant + 0.06) * sx), skin:Lerp(DARK, 0.3))
		-- qaş: Majin üçün qalın və mərkəzə doğru aşağı (hirsli)
		P("Brow", V(0.42, o.browH or 0.09, 0.09), hc(0.25 * sx, o.browY or 0.17, -0.61) * yaw * A(0, 0, (o.browTilt or 0.38) * sx), o.brow)
		P("Cheek", V(0.3, 0.12, 0.06), hc(0.36 * sx, -0.2, -0.57) * yaw * A(0, 0, -0.5 * sx), skin:Lerp(DARK, 0.12))
		P("Ear", V(0.14, 0.38, 0.24), hc(0.68 * sx, -0.05, 0.02), skin)
		P("Tear", V(0.06, 0.1, 0.04), hc(0.2 * sx, -0.14, -0.665) * yaw, RGB(190, 230, 255), { Transparency = 1, Material = Enum.Material.Glass })
	end
end

---------------------------------------------------------------- Kaizar (Majin şahzadə)
local K = {
	skin = RGB(236, 194, 156), suit = RGB(28, 44, 112), armor = RGB(244, 244, 240), gold = RGB(232, 190, 70),
	-- Super Saiyan 2 (bütün cutscene boyu): qızılı saç/qaş, firuzəyi göz
	glove = RGB(246, 246, 244), hair = RGB(255, 212, 64), iris = RGB(40, 170, 140), mark = RGB(24, 10, 16),
}

function M.Kaizar(cf: CFrame, scale: number?): Model
	local b = builder("Kaizar")
	local P = b.P
	-- çanaq
	b.bone = "Pelvis"
	P("Hips", V(2.02, 0.75, 1.08), at(0, 2.75, 0), K.suit, FAB)
	P("ArmorWaist", V(2.12, 0.3, 1.16), at(0, 3.12, 0), K.gold)
	-- ayaqlar: göy kombinezon, ağ çəkmə qızılı burunla
	for _, sx in { -1, 1 } do
		local s = sx > 0 and "R" or "L"
		b.bone = "ULeg" .. s
		P("Thigh", V(0.98, 1.2, 1.02), at(0.52 * sx, 2.25, 0), K.suit, FAB)
		b.bone = "LLeg" .. s
		P("Shin", V(0.86, 1.05, 0.9), at(0.53 * sx, 1.42, 0), K.suit, FAB)
		P("BootTop", V(0.98, 0.5, 1.02), at(0.53 * sx, 0.98, 0), K.glove)
		P("BootRim", V(1.04, 0.12, 1.08), at(0.53 * sx, 1.24, 0), K.glove:Lerp(DARK, 0.08))
		b.bone = "Foot" .. s
		P("Boot", V(0.92, 0.82, 1.06), at(0.53 * sx, 0.41, 0.02), K.glove)
		P("BootToe", V(0.9, 0.46, 0.52), at(0.53 * sx, 0.24, -0.66), K.gold)
		P("BootSole", V(0.94, 0.1, 1.52), at(0.53 * sx, 0.05, -0.2), RGB(150, 120, 60))
	end
	-- gövdə: ağ zireh (sinə lövhəsi, qarın seqmentləri, çiyin qayışları)
	b.bone = "Chest"
	P("Abdomen", V(1.72, 0.85, 0.98), at(0, 3.58, 0), K.suit, FAB)
	P("Torso", V(2.24, 1.35, 1.1), at(0, 4.5, 0), K.suit, FAB)
	P("ArmorChest", V(2.42, 1.2, 1.28), at(0, 4.62, -0.01), K.armor)
	P("ArmorChestFront", V(2.1, 0.95, 0.1), at(0, 4.62, -0.66) * A(-0.05, 0, 0), K.armor)
	P("ArmorPec", V(0.06, 0.8, 0.12), at(0, 4.62, -0.7), K.armor:Lerp(DARK, 0.25))
	for i = 0, 2 do
		P("ArmorAb", V(1.86 - i * 0.12, 0.22, 1.16), at(0, 3.92 - i * 0.27, -0.02), K.armor)
		P("ArmorAbLine", V(1.88 - i * 0.12, 0.035, 1.18), at(0, 3.8 - i * 0.27, -0.02), K.armor:Lerp(DARK, 0.35))
	end
	P("ArmorBack", V(2.36, 1.6, 0.12), at(0, 4.3, 0.62), K.armor)
	for _, sx in { -1, 1 } do
		P("ArmorStrap", V(0.56, 0.2, 1.3), at(0.78 * sx, 5.16, 0), K.gold)
		P("ArmorStrapEdge", V(0.6, 0.06, 1.34), at(0.78 * sx, 5.07, 0), K.armor)
		P("ArmorSide", V(0.12, 1.1, 1.0), at(1.2 * sx, 4.45, 0), K.armor:Lerp(DARK, 0.06))
	end
	P("Neck", V(0.6, 0.64, 0.64), at(0, 5.2, 0) * A(0, 0, PI / 2), K.skin, CYL)
	P("Collar", V(0.3, 0.86, 0.86), at(0, 5.04, 0) * A(0, 0, PI / 2), K.suit, { Shape = Enum.PartType.Cylinder, Material = Enum.Material.Fabric })
	-- qollar: göy qol, ağ əlcək (manjet), sağ əldə iki barmaq açıq (toxunuş üçün)
	for _, sx in { -1, 1 } do
		local s = sx > 0 and "R" or "L"
		b.bone = "UArm" .. s
		P("Shoulder", V(0.98, 0.98, 0.98), at(1.17 * sx, 4.8, 0), K.suit, { Shape = Enum.PartType.Ball, Material = Enum.Material.Fabric })
		P("UpperArm", V(0.72, 1.15, 0.72), at(1.3 * sx, 4.12, 0), K.suit, FAB)
		P("Bicep", V(0.8, 0.8, 0.8), at(1.3 * sx, 4.18, -0.06), K.suit, { Shape = Enum.PartType.Ball, Material = Enum.Material.Fabric })
		b.bone = "LArm" .. s
		P("Forearm", V(0.68, 0.7, 0.68), at(1.33 * sx, 3.35, 0), K.suit, FAB)
		P("Glove", V(0.76, 0.62, 0.76), at(1.33 * sx, 2.86, 0), K.glove)
		P("GloveCuff", V(0.86, 0.18, 0.86), at(1.33 * sx, 3.14, 0), K.glove:Lerp(DARK, 0.06))
		P("Fist", V(0.5, 0.52, 0.64), at(1.33 * sx, 2.32, -0.02), K.glove)
		P("Knuckles", V(0.54, 0.2, 0.62), at(1.33 * sx, 2.1, -0.04), K.glove:Lerp(DARK, 0.05))
		P("Thumb", V(0.2, 0.32, 0.2), at(1.16 * sx, 2.36, -0.3) * A(0.3, 0, -0.2 * sx), K.glove)
		if sx > 0 then
			for k = 0, 1 do
				P("PointFinger", V(0.16, 0.5, 0.16), at(1.33, 1.82, -0.18 + k * 0.18), K.glove)
			end
		end
	end
	-- baş
	face(b, K.skin, { iris = K.iris, brow = K.hair, sharp = true, frown = true, browTilt = 0.5, browH = 0.12, browY = 0.16, mouthW = 0.22 })
	local P2 = b.P
	-- Majin xətləri (göz altı tünd cizgilər)
	for _, sx in { -1, 1 } do
		P2("MajinLine", V(0.22, 0.03, 0.03), hc(0.31 * sx, -0.11, -0.61) * A(0, -0.42 * sx, 0) * A(0, 0, -0.35 * sx), K.skin:Lerp(DARK, 0.5))
	end
	-- üz ifadələri (əvvəlcə görünməz; cutscene ağız/qaş dəstlərini dəyişir)
	local HID = { Transparency = 1 }
	P2("MouthTalk", V(0.2, 0.1, 0.04), hc(0, -0.42, -0.575), RGB(70, 20, 24), HID)
	for _, sx in { -1, 1 } do
		P2("MouthSoft", V(0.14, 0.04, 0.04), hc(0.065 * sx, -0.415, -0.575) * A(0, 0, 0.23 * sx), RGB(110, 40, 40), HID)
	end
	P2("MouthScream", V(0.3, 0.2, 0.04), hc(0, -0.46, -0.565), RGB(50, 10, 16), HID)
	P2("ScreamTeeth", V(0.26, 0.04, 0.03), hc(0, -0.375, -0.57), RGB(250, 250, 246), HID)
	for _, sx in { -1, 1 } do
		local yaw = A(0, -0.42 * sx, 0)
		-- kədərli qaş: içəri tərəf yuxarı
		P2("BrowSad", V(0.42, 0.1, 0.09), hc(0.25 * sx, 0.19, -0.61) * yaw * A(0, 0, -0.3 * sx), K.hair, HID)
		-- yanaqdan aşağı axan göz yaşı (Tear -> TearB -> TearC)
		P2("TearB", V(0.05, 0.14, 0.03), hc(0.2 * sx, -0.28, -0.645) * yaw, RGB(190, 230, 255), { Transparency = 1, Material = Enum.Material.Glass })
		P2("TearC", V(0.05, 0.14, 0.03), hc(0.21 * sx, -0.44, -0.6) * yaw, RGB(190, 230, 255), { Transparency = 1, Material = Enum.Material.Glass })
	end
	-- alındakı "M": 4 xətt (iki dik, iki çəp), başın səthinə yapışıq, yuxarı-irəli baxır
	do
		local dir = V(0, 0.36, -0.93).Unit
		local F = CFrame.lookAt(HC + dir * 0.7, HC + dir * 2)
		local w, h, th = 0.17, 0.26, 0.05
		local function stroke(x0: number, y0: number, x1: number, y1: number)
			local p0, p1 = V(x0, y0, 0), V(x1, y1, 0)
			local mid = (p0 + p1) / 2
			local len = (p1 - p0).Magnitude + th
			local ang = math.atan2(p1.Y - p0.Y, p1.X - p0.X)
			P2("MajinM", V(len, th, 0.03), F * CFrame.new(mid) * A(0, 0, ang), K.mark)
		end
		stroke(-w, -h / 2, -w, h / 2) -- sol dik
		stroke(w, -h / 2, w, h / 2) -- sağ dik
		stroke(-w, h / 2, 0, -h * 0.12) -- sol çəp
		stroke(w, h / 2, 0, -h * 0.12) -- sağ çəp
	end
	-- saç: yuxarı qalxan qara alov, alında sivri "widow's peak" (alın açıq qalır)
	local hair = K.hair
	P2("HairBack", V(1.5, 1.42, 1.4), hc(0, 0.28, 0.2), hair, BALL)
	P2("HairTop", V(1.3, 0.5, 1.2), hc(0, 0.62, 0.08), hair, BALL)
	b.Spike("HairPeak", alongY(HC + V(0, 0.72, -0.42), V(0, -1, -0.55)), 0.4, 0.5, hair, "F")
	for _, sx in { -1, 1 } do
		b.Spike("HairTemple", alongY(HC + V(0.42 * sx, 0.6, -0.35), V(0.25 * sx, -1, -0.5)), 0.32, 0.36, hair, "F")
		P2("HairSide", V(0.16, 0.5, 0.5), hc(0.67 * sx, 0.28, 0.05), hair)
	end
	local flame = {
		-- { x, y, z, dirX, dirY, dirZ, genişlik, hündürlük }
		{ 0, 0.78, 0.02, 0, 1, 0.12, 0.7, 2.15 },
		{ 0.3, 0.74, 0.06, 0.22, 1, 0.1, 0.6, 1.85 },
		{ -0.3, 0.74, 0.06, -0.22, 1, 0.1, 0.6, 1.85 },
		{ 0.52, 0.6, 0.1, 0.5, 1, 0.1, 0.52, 1.45 },
		{ -0.52, 0.6, 0.1, -0.5, 1, 0.1, 0.52, 1.45 },
		{ 0.15, 0.7, 0.38, 0.1, 1, 0.4, 0.62, 1.9 },
		{ -0.15, 0.7, 0.38, -0.1, 1, 0.4, 0.62, 1.9 },
		{ 0.42, 0.45, 0.42, 0.45, 1, 0.45, 0.5, 1.3 },
		{ -0.42, 0.45, 0.42, -0.45, 1, 0.45, 0.5, 1.3 },
		{ 0, 0.5, 0.6, 0, 1, 0.75, 0.6, 1.45 },
		{ 0.64, 0.3, 0.2, 1, 0.9, 0.1, 0.4, 0.8 },
		{ -0.64, 0.3, 0.2, -1, 0.9, 0.1, 0.4, 0.8 },
		{ 0.18, 0.78, -0.18, 0.12, 1, -0.05, 0.5, 1.6 },
		{ -0.18, 0.78, -0.18, -0.12, 1, -0.05, 0.5, 1.6 },
	}
	for i, f in flame do
		b.Spike("HairFlame" .. i, alongY(HC + V(f[1], f[2], f[3]), V(f[4], f[5], f[6])), f[7], f[8], hair)
	end
	-- döyüş izləri (əvvəlcə görünməz, "qürur" səhnəsində açılır): smirk + diş, qan, göyərmələr, cırıq kostyum
	local HIDE = { Transparency = 1 }
	local BRUISE = RGB(120, 70, 96)
	b.bone = "Head"
	P2("Smirk", V(0.3, 0.06, 0.04), hc(0.03, -0.4, -0.575) * A(0, 0, 0.2), RGB(90, 30, 34), HIDE)
	P2("SmirkTeeth", V(0.2, 0.045, 0.03), hc(0.05, -0.405, -0.585) * A(0, 0, 0.2), RGB(250, 250, 246), HIDE)
	P2("Blood", V(0.05, 0.24, 0.03), hc(-0.12, -0.52, -0.56) * A(0, 0, -0.12), RGB(180, 20, 30), HIDE)
	P2("Bruise", V(0.16, 0.12, 0.03), hc(-0.33, -0.12, -0.6) * A(0, 0.42, 0), BRUISE, HIDE)
	P2("Bruise", V(0.14, 0.05, 0.03), hc(0.2, 0.3, -0.6) * A(0, -0.3, 0.4), RGB(170, 40, 50), HIDE)
	b.bone = "Chest"
	P2("ChestSkin", V(1.0, 0.5, 0.06), at(0, 4.95, -0.57), K.skin, HIDE)
	for _, sx in { -1, 1 } do
		local s = sx > 0 and "R" or "L"
		b.bone = "UArm" .. s
		P2("Bruise", V(0.22, 0.26, 0.03), at(1.3 * sx, 4.3 - (sx > 0 and 0 or 0.2), -0.39), BRUISE, HIDE)
		b.bone = "LArm" .. s
		P2("Bruise", V(0.18, 0.16, 0.03), at(1.33 * sx, 3.4, -0.36), BRUISE, HIDE)
		b.bone = "ULeg" .. s
		P2("Rip", V(0.4, 0.42, 0.03), at(0.55 * sx, 2.1 + (sx > 0 and 0 or 0.15), -0.53), K.skin, HIDE)
		P2("Bruise", V(0.18, 0.14, 0.03), at(0.55 * sx, 2.1 + (sx > 0 and 0 or 0.15), -0.55), BRUISE, HIDE)
	end
	return place(b.m, cf, scale)
end

---------------------------------------------------------------- Rion (oğul)
local R = {
	skin = RGB(240, 200, 164), gi = RGB(52, 128, 70), sash = RGB(236, 140, 40), pants = RGB(54, 62, 88),
	boot = RGB(196, 150, 92), hair = RGB(186, 160, 230), iris = RGB(80, 110, 200),
}

function M.Rion(cf: CFrame, scale: number?): Model
	local b = builder("Rion")
	local P = b.P
	b.bone = "Pelvis"
	P("Hips", V(2.0, 0.75, 1.08), at(0, 2.75, 0), R.pants, FAB)
	P("Sash", V(2.1, 0.42, 1.16), at(0, 3.12, 0), R.sash, FAB)
	P("SashKnot", V(0.4, 0.4, 0.2), at(0.5, 3.1, -0.6), R.sash, FAB)
	P("SashTail", V(0.22, 0.8, 0.08), at(0.45, 2.62, -0.64) * A(0, 0, -0.1), R.sash, FAB)
	for _, sx in { -1, 1 } do
		local s = sx > 0 and "R" or "L"
		b.bone = "ULeg" .. s
		P("Thigh", V(1.04, 1.2, 1.1), at(0.52 * sx, 2.25, 0), R.pants, FAB)
		b.bone = "LLeg" .. s
		P("Shin", V(0.96, 1.05, 1.0), at(0.53 * sx, 1.38, 0), R.pants, FAB)
		P("Billow", V(1.1, 1.1, 1.1), at(0.53 * sx, 1.2, 0), R.pants, { Shape = Enum.PartType.Ball, Material = Enum.Material.Fabric })
		b.bone = "Foot" .. s
		P("Boot", V(0.9, 0.8, 1.06), at(0.53 * sx, 0.41, 0.02), R.boot)
		P("BootToe", V(0.86, 0.42, 0.5), at(0.53 * sx, 0.22, -0.64), R.boot)
		P("BootTop", V(0.98, 0.22, 1.08), at(0.53 * sx, 0.86, 0), R.boot:Lerp(DARK, 0.2))
	end
	b.bone = "Chest"
	P("Abdomen", V(1.72, 0.85, 0.98), at(0, 3.58, 0), R.gi, FAB)
	P("Torso", V(2.26, 1.35, 1.12), at(0, 4.5, 0), R.gi, FAB)
	P("Undershirt", V(0.7, 0.72, 0.06), at(0, 4.8, -0.58), R.skin, FAB)
	for _, sx in { -1, 1 } do
		P("Lapel", V(0.18, 1.0, 0.07), at(0.24 * sx, 4.7, -0.59) * A(0, 0, -0.42 * sx), R.gi:Lerp(DARK, 0.2), FAB)
	end
	P("Neck", V(0.6, 0.6, 0.6), at(0, 5.2, 0) * A(0, 0, PI / 2), R.skin, CYL)
	-- qolsuz gi: çılpaq qollar, bilək sarğısı
	for _, sx in { -1, 1 } do
		local s = sx > 0 and "R" or "L"
		b.bone = "UArm" .. s
		P("Shoulder", V(0.98, 0.98, 0.98), at(1.17 * sx, 4.8, 0), R.gi, { Shape = Enum.PartType.Ball, Material = Enum.Material.Fabric })
		P("UpperArm", V(0.66, 1.15, 0.66), at(1.3 * sx, 4.1, 0), R.skin)
		b.bone = "LArm" .. s
		P("Forearm", V(0.62, 1.0, 0.62), at(1.33 * sx, 3.15, 0), R.skin)
		P("Wrap", V(0.7, 0.3, 0.7), at(1.33 * sx, 2.72, 0), R.sash:Lerp(DARK, 0.15), FAB)
		P("Fist", V(0.48, 0.52, 0.6), at(1.33 * sx, 2.32, -0.02), R.skin)
	end
	face(b, R.skin, { iris = R.iris, brow = R.hair:Lerp(DARK, 0.2), browTilt = 0.2 })
	b.P("MouthTalk", V(0.18, 0.1, 0.04), hc(0, -0.42, -0.575), RGB(90, 30, 34), { Transparency = 1 })
	-- bənövşəyi "kasa" saç + düz kəsilmiş qabaq tellər
	local P2 = b.P
	local hair = R.hair
	P2("HairCap", V(1.56, 1.5, 1.56), hc(0, 0.2, 0.12), hair, BALL)
	P2("HairBack", V(1.5, 1.0, 0.6), hc(0, -0.15, 0.5), hair, BALL)
	for i = -2, 2 do
		b.Spike("HairBang", alongY(HC + V(i * 0.2, 0.62, -0.5), V(i * 0.08, -1, -0.35)), 0.32, 0.42 - math.abs(i) * 0.04, hair, "F")
	end
	for _, sx in { -1, 1 } do
		b.Spike("HairSide", alongY(HC + V(0.66 * sx, 0.35, -0.05), V(0.15 * sx, -1, 0)), 0.36, 0.55, hair, "S")
	end
	return place(b.m, cf, scale)
end

---------------------------------------------------------------- Gorrum (çəhrayı canavar)
local G = {
	skin = RGB(255, 152, 196), pants = RGB(246, 244, 248), vest = RGB(32, 28, 40), trim = RGB(236, 196, 70),
	cape = RGB(118, 62, 150), boot = RGB(240, 200, 70), glove = RGB(246, 244, 248),
}

function M.Gorrum(cf: CFrame, scale: number?): Model
	local b = builder("Gorrum")
	local P = b.P
	b.bone = "Pelvis"
	P("Hips", V(2.5, 0.9, 1.6), at(0, 2.7, 0), G.pants, FAB)
	P("Belt", V(2.6, 0.36, 1.7), at(0, 3.12, 0), G.trim)
	P("Buckle", V(0.5, 0.42, 0.1), at(0, 3.12, -0.88), G.vest)
	for _, sx in { -1, 1 } do
		local s = sx > 0 and "R" or "L"
		b.bone = "ULeg" .. s
		P("Thigh", V(1.35, 1.35, 1.35), at(0.58 * sx, 2.25, 0), G.pants, { Shape = Enum.PartType.Ball, Material = Enum.Material.Fabric })
		b.bone = "LLeg" .. s
		P("Shin", V(1.3, 1.25, 1.3), at(0.55 * sx, 1.35, 0), G.pants, { Shape = Enum.PartType.Ball, Material = Enum.Material.Fabric })
		b.bone = "Foot" .. s
		P("Boot", V(0.95, 0.75, 1.1), at(0.53 * sx, 0.38, 0.02), G.boot)
		P("BootToe", V(0.8, 0.5, 0.6), at(0.53 * sx, 0.3, -0.7) * A(0.3, 0, 0), G.boot)
		P("BootCuff", V(1.08, 0.26, 1.16), at(0.53 * sx, 0.78, 0), G.boot:Lerp(DARK, 0.15))
	end
	b.bone = "Chest"
	P("Belly", V(3.1, 2.9, 2.6), at(0, 3.95, -0.12), G.skin, BALL)
	P("Chest", V(2.6, 1.4, 1.9), at(0, 4.75, 0), G.skin, BALL)
	P("Navel", V(0.16, 0.16, 0.06), at(0, 3.75, -1.42), G.skin:Lerp(DARK, 0.35))
	-- açıq qara jilet: göbəyi örtmür, yalnız sinənin yanlarında nazik panellər
	for _, sx in { -1, 1 } do
		P("Vest", V(0.22, 1.3, 1.5), at(1.18 * sx, 4.7, -0.2) * A(0, 0.55 * sx, 0.12 * sx), G.vest, FAB)
		P("VestTrim", V(0.08, 1.3, 0.1), at(0.82 * sx, 4.7, -0.86) * A(0, 0.55 * sx, 0.12 * sx), G.trim)
	end
	P("VestBack", V(2.3, 1.5, 0.2), at(0, 4.6, 0.98), G.vest, FAB)
	P("Cape", V(2.9, 4.4, 0.14), at(0, 2.95, 1.32) * A(0.08, 0, 0), G.cape, FAB)
	P("CapeCollar", V(2.6, 0.3, 0.5), at(0, 5.15, 1.0), G.cape:Lerp(DARK, 0.2), FAB)
	P("Neck", V(0.7, 0.9, 0.9), at(0, 5.2, 0) * A(0, 0, PI / 2), G.skin, CYL)
	for _, sx in { -1, 1 } do
		local s = sx > 0 and "R" or "L"
		b.bone = "UArm" .. s
		P("Shoulder", V(1.1, 1.1, 1.1), at(1.3 * sx, 4.75, 0), G.skin, BALL)
		P("UpperArm", V(0.95, 1.2, 0.95), at(1.4 * sx, 4.1, 0), G.skin, BALL)
		b.bone = "LArm" .. s
		P("Forearm", V(0.85, 0.85, 0.85), at(1.38 * sx, 3.3, 0), G.skin, BALL)
		P("Glove", V(0.8, 0.7, 0.8), at(1.36 * sx, 2.75, 0), G.glove)
		P("GloveCuff", V(0.92, 0.24, 0.92), at(1.36 * sx, 3.05, 0), G.glove)
		P("Fist", V(0.62, 0.62, 0.7), at(1.36 * sx, 2.3, -0.02), G.glove)
	end
	b.bone = "Head"
	P("Head", V(1.5, 1.45, 1.45), hc(0, -0.05, 0), G.skin, BALL)
	P("Jowl", V(1.3, 0.7, 1.15), hc(0, -0.4, -0.05), G.skin, BALL)
	-- gülümsəyən geniş ağız, yumulu "qövs" gözlər
	P("Mouth", V(0.6, 0.12, 0.06), hc(0, -0.45, -0.67), RGB(90, 20, 40))
	P("MouthIn", V(0.46, 0.08, 0.04), hc(0, -0.5, -0.66), RGB(220, 60, 90))
	-- gülüş (geniş açıq) və qorxu ("O") ağızları, əvvəlcə görünməz
	P("MouthLaugh", V(0.62, 0.32, 0.05), hc(0, -0.48, -0.66), RGB(90, 20, 40), { Transparency = 1 })
	P("MouthLaughIn", V(0.46, 0.16, 0.04), hc(0, -0.52, -0.665), RGB(220, 60, 90), { Transparency = 1 })
	P("MouthFear", V(0.2, 0.24, 0.05), hc(0, -0.48, -0.67), RGB(60, 10, 30), { Transparency = 1 })
	for _, sx in { -1, 1 } do
		P("EyeArc", V(0.28, 0.06, 0.05), hc(0.27 * sx, 0.08, -0.67) * A(0, -0.35 * sx, 0) * A(0, 0, 0.35 * sx), RGB(30, 10, 25))
		P("EyeArc", V(0.16, 0.06, 0.05), hc(0.4 * sx, 0.03, -0.62) * A(0, -0.45 * sx, 0) * A(0, 0, -0.5 * sx), RGB(30, 10, 25))
		P("Brow", V(0.3, 0.07, 0.05), hc(0.27 * sx, 0.28, -0.64) * A(0, -0.35 * sx, 0) * A(0, 0, -0.2 * sx), RGB(30, 10, 25))
		-- başdakı buxar dəlikləri
		P("Hole", V(0.14, 0.04, 0.14), hc(0.38 * sx, 0.62, 0.05) * A(0, 0, -0.5 * sx), G.skin:Lerp(DARK, 0.45))
	end
	-- antena: 3 seqmentli, arxaya əyilir
	local p0 = HC + V(0, 0.62, -0.05)
	local dirs = { V(0, 1, 0.25), V(0, 0.8, 0.7), V(0, 0.2, 1) }
	local thick = 0.36
	for i, d in dirs do
		local len = 0.6 - i * 0.08
		local p1 = p0 + d.Unit * len
		P("Antenna", V(len + 0.12, thick, thick), CFrame.lookAt((p0 + p1) / 2, p1) * A(0, PI / 2, 0), G.skin, CYL)
		P("AntennaJoint", V(thick, thick, thick), CFrame.new(p1), G.skin, BALL)
		p0 = p1
		thick *= 0.8
	end
	return place(b.m, cf, scale)
end

return M
