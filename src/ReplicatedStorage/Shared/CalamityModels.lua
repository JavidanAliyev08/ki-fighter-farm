-- ModuleScript: ReplicatedStorage/Shared/CalamityModels
-- "Zamasu's Wish" cutscene modelləri (ZamasuWishCutscene.client.lua lokal qurur; hamısı anchored, toqquşmasız).
--   CalamityModels.Zamasu(cf, scale)    -> Model  (FighterRig v2 skeleti: hər hissənin "Bone" atributu var)
--   CalamityModels.GokuBlack(cf, scale) -> Model  (eyni skelet; boss döyüşündə də istifadə oluna bilər)
--   CalamityModels.Poser(model)         -> { Apply(pose, base?) }  Rig.Solve + BulkMoveTo ilə pozalama
--   CalamityModels.SuperShenron(origin, target) -> dragon { model, Update(t), jaw, headExtra, headNow, SetEyes(k), SetAlpha(a), MouthPos(), Sparkle(n) }
-- Modellər "KFF_Fighter" tag-ı ALMIR (FighterIdle onlara toxunmur).
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Rig = require(script.Parent:WaitForChild("FighterRig"))

local M = {}
local V = Vector3.new
local A = CFrame.Angles
local RGB = Color3.fromRGB
local PI = math.pi

local DARK = RGB(30, 30, 36)
local MOUTH_C = RGB(110, 40, 40)
local ROOT_Y = 2.8

local function with(a: { [string]: any }?, b: { [string]: any }?): { [string]: any }
	local t = {}
	for k, v in pairs(a or {}) do t[k] = v end
	for k, v in pairs(b or {}) do t[k] = v end
	return t
end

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
	p.Material = Enum.Material.SmoothPlastic
	p.TopSurface = Enum.SurfaceType.Smooth
	p.BottomSurface = Enum.SurfaceType.Smooth
	if props then
		for k, v in pairs(props) do
			(p :: any)[k] = v
		end
	end
	p.Parent = parent
	return p
end

-- pos nöqtəsində +Y oxu dir istiqamətinə baxan CFrame (xHint = X oxunun təxmini istiqaməti)
local function alongY(pos: Vector3, dir: Vector3, xHint: Vector3?): CFrame
	local d = dir.Unit
	local ref = xHint or (math.abs(d.X) > 0.95 and V(0, 0, 1) or V(1, 0, 0))
	local x = ref - d * ref:Dot(d)
	if x.Magnitude < 1e-4 then
		x = d:Cross(V(0, 0, 1))
		if x.Magnitude < 1e-4 then x = d:Cross(V(1, 0, 0)) end
	end
	return CFrame.fromMatrix(pos, x.Unit, d)
end

-- Tikan: iki WedgePart = üçbucaq prizma. cf-in +Y oxu tikanın istiqamətidir (dib cf nöqtəsində).
-- mode nil = çarpaz (hər tərəfdən üçbucaq), "F" = XY müstəvisi, "S" = YZ müstəvisi
local function spikeCF(parent: Instance, name: string, cf: CFrame, w: number, h: number, color: Color3, mode: string?, props: { [string]: any }?): { BasePart }
	local base = cf * CFrame.new(0, h / 2, 0)
	local t = math.max(0.05, w * 0.5)
	local yaws = mode == "F" and { PI / 2 } or mode == "S" and { 0 } or { 0, PI / 2 }
	local out = {}
	for _, y in ipairs(yaws) do
		local c = base * A(0, y, 0)
		table.insert(out, newPart(parent, name, V(t, h, w / 2), c * CFrame.new(0, 0, -w / 4), color, props, "WedgePart"))
		table.insert(out, newPart(parent, name, V(t, h, w / 2), c * CFrame.new(0, 0, w / 4) * A(0, PI, 0), color, props, "WedgePart"))
	end
	return out
end

local function spike(parent: Instance, name: string, pos: Vector3, dir: Vector3, w: number, h: number, color: Color3, mode: string?, xHint: Vector3?, props: { [string]: any }?): { BasePart }
	return spikeCF(parent, name, alongY(pos, dir, xHint), w, h, color, mode, props)
end

-- iki nöqtə arası silindr CFrame-i (silindrin oxu X-dir)
local function rodCF(a: Vector3, b: Vector3): CFrame
	return CFrame.lookAt((a + b) / 2, b) * A(0, PI / 2, 0)
end

---------------------------------------------------------------- humanoid (Zamasu / Goku Black)
type Spec = {
	name: string,
	skin: Color3, top: Color3, trim: Color3, under: Color3, sash: Color3,
	pants: Color3, boot: Color3, bootTrim: Color3, hair: Color3, brow: Color3, iris: Color3,
	tunic: boolean, elfEars: boolean, smirk: boolean, hairStyle: string,
}

local function humanoid(spec: Spec): Model
	local m = Instance.new("Model")
	m.Name = spec.name
	m:SetAttribute("Rig", Rig.Version)

	local bone = "Pelvis"
	local function P(name: string, size: Vector3, cf: CFrame, color: Color3, props: { [string]: any }?, class: string?): BasePart
		local p = newPart(m, name, size, cf, color, props, class)
		p:SetAttribute("Bone", bone)
		return p
	end
	local function SP(name: string, cf: CFrame, w: number, h: number, color: Color3, mode: string?)
		for _, p in ipairs(spikeCF(m, name, cf, w, h, color, mode)) do
			p:SetAttribute("Bone", bone)
		end
	end
	local at = CFrame.new
	local FAB = { Material = Enum.Material.Fabric }
	local BALL = { Shape = Enum.PartType.Ball }
	local BALLF = { Shape = Enum.PartType.Ball, Material = Enum.Material.Fabric }
	local CYL = { Shape = Enum.PartType.Cylinder }
	local skin, top, trim, under, sash = spec.skin, spec.top, spec.trim, spec.under, spec.sash
	local pants, boot, bootTrim, hair = spec.pants, spec.boot, spec.bootTrim, spec.hair

	local root = newPart(m, "HumanoidRootPart", V(2, 5.6, 1), at(0, ROOT_Y, 0), top, { Transparency = 1 })
	root.PivotOffset = CFrame.new(0, -ROOT_Y, 0)
	m.PrimaryPart = root

	-- Çanaq: şalvar, tunika ətəyi / gi ucu, qurşaq (düyün + sallanan uclar)
	bone = "Pelvis"
	P("Hips", V(2.05, 0.75, 1.1), at(0, 2.75, 0), pants, FAB)
	if spec.tunic then
		P("TunicSkirt", V(2.2, 1.05, 1.2), at(0, 2.5, 0), top, FAB)
		P("TunicHem", V(2.24, 0.14, 1.24), at(0, 1.96, 0), trim, FAB)
		P("TunicSlit", V(0.08, 0.9, 0.06), at(0, 2.45, -0.61), top:Lerp(DARK, 0.45), FAB)
	else
		P("GiTail", V(2.1, 0.42, 1.15), at(0, 2.85, 0), top, FAB)
	end
	P("Sash", V(2.16, 0.42, 1.18), at(0, 3.14, 0), sash, FAB)
	P("SashKnot", V(0.46, 0.42, 0.2), at(-0.52, 3.12, -0.62), sash, FAB)
	P("SashTail", V(0.24, 0.9, 0.08), at(-0.44, 2.62, -0.66) * A(0, 0, 0.1), sash, FAB)
	P("SashTail", V(0.24, 0.75, 0.08), at(-0.66, 2.68, -0.66) * A(0, 0, -0.14), sash, FAB)

	-- Ayaqlar: enli şalvar (diz altında qabarıq), çəkmə (burun, manjet, zolaq)
	for _, sx in ipairs({ -1, 1 }) do
		local s = sx > 0 and "R" or "L"
		bone = "ULeg" .. s
		P("Thigh", V(1.06, 1.2, 1.12), at(0.52 * sx, 2.25, 0), pants, FAB)
		bone = "LLeg" .. s
		P("Shin", V(0.98, 1.05, 1.02), at(0.53 * sx, 1.38, 0), pants, FAB)
		P("PantsBillow", V(1.16, 1.16, 1.16), at(0.53 * sx, 1.18, 0), pants, BALLF)
		P("BootCuff", V(1.02, 0.24, 1.1), at(0.53 * sx, 0.9, 0), bootTrim)
		bone = "Foot" .. s
		P("Boot", V(0.9, 0.82, 1.08), at(0.53 * sx, 0.41, 0.02), boot)
		P("BootToe", V(0.88, 0.44, 0.5), at(0.53 * sx, 0.22, -0.66), boot)
		P("BootStripe", V(0.92, 0.1, 1.1), at(0.53 * sx, 0.68, 0.02), bootTrim)
		P("BootSole", V(0.92, 0.1, 1.5), at(0.53 * sx, 0.05, -0.2), boot:Lerp(DARK, 0.5))
	end

	-- Gövdə
	bone = "Chest"
	P("Abdomen", V(1.75, 0.85, 1.0), at(0, 3.58, 0), top, FAB)
	P("Torso", V(2.3, 1.35, 1.15), at(0, 4.5, 0), top, FAB)
	P("Neck", V(0.66, 0.62, 0.62), at(0, 5.2, 0) * A(0, 0, PI / 2), skin, CYL)
	if spec.tunic then
		-- Kai tunikası: hündür yaxalıq, çiyin hissəsi, ön zolaq
		-- low, dark collar: a tall white one under the chin read as a beard
		P("Collar", V(0.32, 0.92, 0.92), at(0, 5.02, 0) * A(0, 0, PI / 2), under, with(CYL, FAB))
		P("Yoke", V(2.42, 0.3, 1.2), at(0, 5.08, 0), trim, FAB)
		P("ChestStripe", V(0.2, 1.55, 0.06), at(0, 4.3, -0.59), trim, FAB)
		for _, sx in ipairs({ -1, 1 }) do
			P("ChestPanel", V(0.06, 1.2, 0.06), at(0.62 * sx, 4.35, -0.585), trim:Lerp(top, 0.4), FAB)
		end
	else
		-- Gi: V-yaxa, qara alt köynək görünür
		P("Undershirt", V(0.82, 0.78, 0.06), at(0, 4.8, -0.59), under, FAB)
		for _, sx in ipairs({ -1, 1 }) do
			P("Lapel", V(0.18, 1.0, 0.07), at(0.25 * sx, 4.7, -0.6) * A(0, 0, -0.42 * sx), trim, FAB)
		end
		P("GiFold", V(2.32, 0.08, 0.06), at(0, 3.95, -0.59), trim, FAB)
	end

	-- Qollar: çiyin, qol (alt köynək / qol), manjet, açıq əl (ovuc + 4 barmaq + baş barmaq)
	for _, sx in ipairs({ -1, 1 }) do
		local s = sx > 0 and "R" or "L"
		bone = "UArm" .. s
		P("Shoulder", V(1.04, 1.04, 1.04), at(1.17 * sx, 4.8, 0), top, BALLF)
		P("UpperArm", V(0.74, 1.15, 0.74), at(1.3 * sx, 4.12, 0), under, FAB)
		P("Bicep", V(0.78, 0.78, 0.78), at(1.3 * sx, 4.15, -0.08), under, BALLF)
		bone = "LArm" .. s
		P("Forearm", V(0.7, 1.05, 0.7), at(1.33 * sx, 3.12, 0), under, FAB)
		P("Cuff", V(0.8, 0.3, 0.8), at(1.33 * sx, 2.7, 0), spec.tunic and trim or under:Lerp(DARK, 0.3), FAB)
		P("Palm", V(0.32, 0.58, 0.66), at(1.33 * sx, 2.3, 0), skin)
		for k = 0, 3 do
			local len = (k == 0 or k == 3) and 0.36 or 0.42
			P("Finger", V(0.24, len, 0.13), at(1.33 * sx, 2.01 - len / 2, -0.24 + k * 0.16) * A(0, 0, 0.1 * sx), skin)
		end
		P("Thumb", V(0.2, 0.36, 0.18), at(1.2 * sx, 2.28, -0.38) * A(0.5, 0, -0.2 * sx), skin)
	end

	-- Baş
	bone = "Head"
	local HC = V(0, 5.9, 0)
	local function hc(x: number, y: number, z: number): CFrame
		return CFrame.new(HC + V(x, y, z))
	end
	P("Head", V(1.38, 1.38, 1.38), hc(0, 0, 0), skin, BALL)
	P("Jaw", V(0.96, 0.56, 0.86), hc(0, -0.35, -0.1), skin)
	P("Chin", V(0.5, 0.25, 0.3), hc(0, -0.58, -0.42), skin)
	P("Nose", V(0.13, 0.22, 0.14), hc(0, -0.1, -0.69), skin:Lerp(DARK, 0.08))
	if spec.smirk then
		P("Mouth", V(0.26, 0.05, 0.04), hc(-0.03, -0.41, -0.57) * A(0, 0, 0.08), MOUTH_C)
		P("Smirk", V(0.12, 0.05, 0.04), hc(0.14, -0.37, -0.56) * A(0, -0.3, 0.45), MOUTH_C)
	else
		P("Mouth", V(0.26, 0.045, 0.04), hc(0, -0.41, -0.57), MOUTH_C)
	end
	for _, sx in ipairs({ -1, 1 }) do
		local yaw = A(0, -0.42 * sx, 0)
		P("EyeWhite", V(0.32, 0.16, 0.06), hc(0.26 * sx, 0, -0.62) * yaw * A(0, 0, 0.16 * sx), RGB(250, 250, 250))
		P("Iris", V(0.13, 0.15, 0.05), hc(0.23 * sx, -0.01, -0.65) * yaw, spec.iris)
		P("EyeShine", V(0.045, 0.045, 0.02), hc(0.21 * sx, 0.03, -0.675) * yaw, RGB(255, 255, 255))
		P("Lid", V(0.36, 0.06, 0.07), hc(0.26 * sx, 0.09, -0.63) * yaw * A(0, 0, 0.22 * sx), skin:Lerp(DARK, 0.25))
		P("Brow", V(0.4, 0.09, 0.08), hc(0.26 * sx, 0.18, -0.61) * yaw * A(0, 0, 0.38 * sx), spec.brow)
		P("Cheek", V(0.3, 0.12, 0.06), hc(0.36 * sx, -0.2, -0.57) * yaw * A(0, 0, -0.5 * sx), skin:Lerp(DARK, 0.12))
		if spec.elfEars then
			-- Kai ears: shorter, swept up and back (long sideways ones looked like horns)
			SP("Ear", alongY(HC + V(0.64 * sx, 0.02, 0.06), V(0.6 * sx, 0.75, 0.45)), 0.4, 0.72, skin, "F")
		else
			P("EarSide", V(0.14, 0.38, 0.24), hc(0.68 * sx, -0.05, 0.02), skin)
		end
	end
	-- Potara sırğası (sol qulaq)
	P("PotaraRing", V(0.07, 0.3, 0.3), hc(-0.74, -0.36, 0.04), RGB(230, 190, 70), { Shape = Enum.PartType.Cylinder, Material = Enum.Material.Metal })
	P("PotaraHook", V(0.05, 0.12, 0.05), hc(-0.75, -0.48, 0.04), RGB(230, 190, 70), { Material = Enum.Material.Metal })
	P("Potara", V(0.25, 0.25, 0.25), hc(-0.75, -0.6, 0.04), RGB(70, 220, 120), { Shape = Enum.PartType.Ball, Material = Enum.Material.Glass, Reflectance = 0.25 })

	-- Saç
	local hk = (spec :: any).hairScale or 1 -- Super Saiyan Rose: daha hündür, iti saç
	local function SR(name: string, base: Vector3, rot: CFrame, w: number, h: number, mode: string?)
		SP(name, CFrame.new(HC + base) * rot, w, h * hk, hair, mode)
	end
	local function mirror(name: string, base: Vector3, rx: number, rz: number, w: number, h: number, mode: string?)
		SR(name .. "R", base, A(rx, 0, rz), w, h, mode)
		SR(name .. "L", V(-base.X, base.Y, base.Z), A(rx, 0, -rz), w, h, mode)
	end
	if spec.hairStyle == "Mohawk" then
		-- Zamasu: ağ irokez (öndən arxaya), yanlar qırxıq
		P("HairBase", V(0.38, 0.32, 1.38), hc(0, 0.62, 0.04) * A(-0.12, 0, 0), hair)
		for k = 0, 5 do
			local h = 0.72 + (k == 1 and 0.18 or 0) - k * 0.05
			SP("Mohawk", alongY(HC + V(0, 0.7 - k * 0.04, -0.44 + k * 0.24), V(0, 1, 0.25 + k * 0.32), V(1, 0, 0)), 0.52, h, hair, "S")
		end
		SP("MohawkFront", alongY(HC + V(0, 0.66, -0.5), V(0, 1, -0.4), V(1, 0, 0)), 0.42, 0.62, hair, "S")
		SP("MohawkTail", alongY(HC + V(0, 0.32, 0.62), V(0, 0.1, 1), V(1, 0, 0)), 0.5, 0.55, hair, "S")
		for _, sx in ipairs({ -1, 1 }) do
			P("Sideburn", V(0.06, 0.32, 0.18), hc(0.66 * sx, 0.1, -0.12), hair:Lerp(skin, 0.3))
		end
	else
		-- Goku Black: qara, iti Saiyan saçı
		P("HairCap", V(1.56, 1.56, 1.56), hc(0, 0.3, 0.16), hair, BALL)
		SR("Spike1", V(0, 0.75, -0.1), A(-0.25, 0, 0), 0.62, 1.05)
		mirror("Spike2", V(0.35, 0.7, 0.05), 0, -0.6, 0.56, 1.0)
		mirror("Spike3", V(0.55, 0.35, 0.1), 0, -1.25, 0.5, 0.9, "F")
		SR("Spike4", V(0, 0.6, 0.45), A(0.7, 0, 0), 0.62, 1.05)
		mirror("Spike5", V(0.35, 0.25, 0.55), 1.4, -0.4, 0.5, 0.85, "F")
		SR("Spike6", V(0, 0.05, 0.62), A(2.0, 0, 0), 0.55, 0.75, "S")
		mirror("Spike7", V(0.62, -0.05, 0.35), 0.9, -1.0, 0.45, 0.7, "F")
		mirror("Spike8", V(0.2, 0.85, 0.25), 0.35, -0.3, 0.5, 0.95)
		SR("HairBang1", V(0.02, 0.55, -0.52), A(-2.75, 0, 0), 0.34, 0.45, "F")
		mirror("HairBang2", V(0.3, 0.5, -0.48), -2.55, -0.45, 0.3, 0.4, "F")
		SR("HairBang3", V(-0.12, 0.45, -0.58), A(-2.85, 0, 0.3), 0.28, 0.52, "F")
	end
	return m
end

local ZAMASU: Spec = {
	name = "Zamasu",
	skin = RGB(112, 190, 98), top = RGB(66, 62, 92), trim = RGB(228, 228, 236), under = RGB(34, 32, 44),
	sash = RGB(160, 34, 46), pants = RGB(212, 212, 226), boot = RGB(40, 38, 52), bootTrim = RGB(228, 228, 236),
	hair = RGB(246, 246, 250), brow = RGB(225, 228, 232), iris = RGB(118, 118, 132),
	tunic = true, elfEars = true, smirk = false, hairStyle = "Mohawk",
}
local GOKU_BLACK: Spec = {
	name = "GokuBlack",
	skin = RGB(238, 198, 158), top = RGB(58, 58, 64), trim = RGB(40, 40, 46), under = RGB(22, 22, 26),
	sash = RGB(150, 30, 42), pants = RGB(58, 58, 64), boot = RGB(24, 24, 28), bootTrim = RGB(110, 110, 120),
	hair = RGB(22, 20, 24), brow = RGB(22, 20, 24), iris = RGB(14, 14, 18),
	tunic = false, elfEars = false, smirk = true, hairStyle = "Goku",
}

local function place(m: Model, cf: CFrame, scale: number?): Model
	m:PivotTo(cf)
	if scale and scale ~= 1 then
		m:ScaleTo(scale)
	end
	return m
end

-- Mesh başların üzü: şablondakı yapışdırılmış gözlər səthdən aralı idi (bəbək havada qalırdı, Rosé-də iki cüt göz).
-- Nöqtələr mesh-ə şüa atıb ölçülüb: p = səth nöqtəsi, n = normal (model fəzası, baş ref ölçüsündə olanda).
-- Mesh dəyişsə (başqa MeshId) şablon olduğu kimi qalır: yeni mesh üçün nöqtələri yenidən ölçmək lazımdır.
local FACE_PARTS = {
	EyeWhite = true, LashTop = true, LashBot = true, Brow = true, EyeRim = true, Iris = true, Pupil = true,
	EyeShine = true, MouthMain = true, MouthSmirk = true, MouthCover = true,
}
local FACES: { [string]: any } = {
	Zamasu = {
		mesh = "rbxassetid://92220715735267",
		pos = V(0.10889, 6.37675, -0.26586), size = V(2.68943, 2.56044, 2.06617),
		eyes = { { p = V(0.29, 5.86, -1.025), n = V(0.33, -0.14, -0.93) }, { p = V(-0.29, 5.86, -1.018), n = V(-0.33, -0.14, -0.93) } },
		w = 0.42, h = 0.18, tilt = 0.18, iris = 0.135, white = RGB(250, 252, 255), lash = RGB(24, 28, 40), irisC = RGB(120, 132, 168),
		-- teksturadakı gözlər simmetrik deyil (x +0.21 / -0.39): hər ikisi dəri ilə örtülür, yeni gözlər lift qədər önə çıxır
		patch = {
			{ p = V(0.2, 5.88, -1.04), n = V(0.2, -0.1, -0.97), s = V(0.5, 0.25, 0.16), roll = -0.08 },
			{ p = V(-0.54, 5.95, -0.935), n = V(-0.5, -0.08, -0.86), s = V(0.8, 0.27, 0.16), roll = 0.2 },
			{ p = V(-0.76, 6, -0.74), n = V(-0.8, -0.05, -0.6), s = V(0.32, 0.17, 0.16), roll = 0.5 },
		},
		patchOut = 0.03, lift = 0.035, skin = RGB(136, 168, 106),
	},
	-- 2-ci import (19.12): 180° tərs gəlib, ayaq mesh-lərində yad çubuqlar var (ayaqlar Rosé modelindən götürülür)
	GokuBlack2 = {
		mesh = "rbxassetid://109230354625507", flip = true, legsFrom = "GokuBlackRose", socket = 0.74,
		pos = V(0.01221, 6.83185, 0.02869), size = V(2.81916, 3.06782, 2.93825),
		face = {
			scale = 1.12, center = V(0, 6.24, 0), hairOffset = V(0, 0.32, 0.28), hairScale = V(0.88, 1, 0.92),
			skin = RGB(216, 178, 144), brow = RGB(22, 20, 26), iris = RGB(58, 52, 78), hair = RGB(30, 28, 44),
		},
	},
	GokuBlack = {
		-- göz ağı və qaşlar teksturada düzgün çəkilib: yalnız bəbəklər
		mesh = "rbxassetid://99841330602180",
		pos = V(0.05755, 6.5838, 0.08567), size = V(3.68296, 2.98177, 2.71799),
		eyes = { { p = V(0.35, 5.815, -0.854), n = V(0.49, -0.08, -0.87) }, { p = V(-0.33, 5.815, -0.866), n = V(-0.46, -0.08, -0.88) } },
		iris = 0.11, irisC = RGB(48, 44, 58),
		handSkin = RGB(201, 155, 125), handZ = { R = -0.07, L = 0.05 },
	},
	GokuBlackRose = {
		mesh = "rbxassetid://84406456805371",
		pos = V(0.0623, 6.84063, 0.03881), size = V(2.8891, 3.15799, 2.73477),
		face = {
			scale = 1.12, center = V(0, 6.24, 0), hairOffset = V(0, 0.32, 0.2), hairScale = V(0.86, 1, 0.92),
			skin = RGB(204, 172, 156), brow = RGB(214, 92, 156), iris = RGB(138, 130, 172), hair = RGB(226, 140, 200), hairTop = true,
		},
		handSkin = RGB(196, 177, 159), handZ = { R = -0.07, L = 0.05 },
	},
}

-- Mesh başın teksturadakı üzü korlanıb (cızıqlar, ikinci göz / ağız, yanaqda sırğa). f.face olanda üz intro cutscene-dəki
-- Vegeta üslubunda (SacrificeModels asterFace: yumru baş, maili kəskin gözlər) yenidən qurulur, mesh baş isə
-- yalnız saç kimi qalır: hairOffset / hairScale onu elə çəkir ki, öz üzü yumru başın içində gizlənsin.
local BODY_BULK = V(1.16, 1, 1.12)
local SHADE = 0.68
local function roundFace(m: Model, head: BasePart, face: any)
	head.Size *= face.hairScale
	head.CFrame += face.hairOffset
	local INK = RGB(18, 16, 28)
	local MOUTH = RGB(84, 28, 34)
	local GOLD = RGB(230, 190, 70)
	local k, skin = face.scale, face.skin
	local shade = skin:Lerp(INK, 0.18)
	local function P(name: string, size: Vector3, cf: CFrame, color: Color3, props: { [string]: any }?, class: string?): BasePart
		local p = newPart(m, name, size * k, cf.Rotation + face.center + cf.Position * k, color, with({ CastShadow = false }, props), class)
		p:SetAttribute("Bone", "Head")
		return p
	end
	local function S(name: string, size: Vector3, cf: CFrame, color: Color3, props: { [string]: any }?)
		local sm = Instance.new("SpecialMesh")
		sm.MeshType = Enum.MeshType.Sphere
		sm.Parent = P(name, size, cf, color, props)
	end
	local at = CFrame.new
	S("Head", V(1.66, 2, 1.54), at(0, 0.13, 0.02), skin) -- tək ellipsoid: bir neçəsi üst-üstə yanaqda zolaq salırdı
	S("HeadChin", V(0.78, 0.5, 0.68), at(0, -0.6, -0.23), skin)
	-- mesh saç başın yalnız ön-üstünü örtür: arxa/yan (və Rosé-də alın üstü) keçəl qalmasın
	S("HairBack", V(1.62, 2, 1.5), at(0, 0.05, 0.3), face.hair)
	if face.hairTop then S("HairTop", V(1.56, 0.9, 1.5), at(0, 0.7, 0.05), face.hair) end
	P("Nose", V(0.1, 0.23, 0.15), at(0, -0.1, -0.74) * A(0.16, 0, 0), shade, nil, "WedgePart")
	P("Mouth", V(0.26, 0.042, 0.06), at(0.03, -0.43, -0.625) * A(0.3, 0, 0.1), MOUTH)
	P("MouthSmirk", V(0.11, 0.04, 0.06), at(-0.135, -0.42, -0.615) * A(0.3, 0.2, -0.5), MOUTH)
	for _, sx in ipairs({ -1, 1 }) do
		local yaw = A(0, -0.26 * sx, 0)
		local eh, slant = 0.16, 0.22
		local e = at(0.33 * sx, 0, -0.7) * yaw
		P("EyeTop", V(0.42, 0.06, 0.055), e * at(0.01 * sx, eh * 0.56, -0.008) * A(0, 0, (slant + 0.06) * sx), INK)
		P("EyeBot", V(0.32, 0.022, 0.05), e * at(0, -eh * 0.52, -0.005) * A(0, 0, slant * 0.35 * sx), INK)
		P("EyeWhite", V(0.35, eh, 0.05), e * A(0, 0, slant * sx), RGB(246, 246, 250))
		S("Iris", V(0.155, eh * 0.94, 0.062), e * at(-0.02 * sx, -0.005, -0.016), face.iris)
		S("Pupil", V(0.07, 0.085, 0.062), e * at(-0.02 * sx, -0.005, -0.026), INK)
		S("EyeShine", V(0.046, 0.046, 0.045), e * at(0.034 * sx, 0.034, -0.036), RGB(255, 255, 255))
		P("Brow", V(0.46, 0.095, 0.08), at(0.31 * sx, 0.2, -0.7) * yaw * A(0, 0, 0.4 * sx), face.brow)
		S("Ear", V(0.21, 0.45, 0.3), at(0.81 * sx, -0.02, 0.04) * A(0, 0, -0.1 * sx), skin)
		S("EarIn", V(0.11, 0.25, 0.16), at(0.85 * sx, -0.03, 0), shade)
	end
	-- Potara sırğası: sol qulağın mərcəyindən asılır
	S("PotaraStud", V(0.09, 0.09, 0.09), at(-0.84, -0.24, 0.03), GOLD)
	P("PotaraHook", V(0.035, 0.1, 0.035), at(-0.85, -0.31, 0.03), GOLD, { Material = Enum.Material.Metal })
	S("Potara", V(0.19, 0.22, 0.19), at(-0.85, -0.45, 0.03), RGB(60, 205, 110), { Material = Enum.Material.Glass, Reflectance = 0.15 })
end

local function fitFace(m: Model, name: string)
	local head = m:FindFirstChild("head_geom", true)
	if not (head and head:IsA("MeshPart")) then return end
	local f = nil
	for key, spec in pairs(FACES) do
		if spec.mesh == head.MeshId and key:find(name, 1, true) == 1 then f = spec end
	end
	if not f then
		warn(("[CalamityModels] %s: yeni baş mesh-i (%s), FACES-də nöqtələri yoxdur"):format(name, head.MeshId))
		return
	end
	for _, d in ipairs(m:GetDescendants()) do
		if d:IsA("BasePart") and FACE_PARTS[d.Name] then d:Destroy() end
	end
	if f.flip then
		for _, d in ipairs(m:GetDescendants()) do
			if d:IsA("BasePart") and d:GetAttribute("Bone") and not d.Name:find("^Socket") then
				d.CFrame = A(0, PI, 0) * d.CFrame
			end
		end
	end
	if f.socket then
		for _, d in ipairs(m:GetDescendants()) do
			if d:IsA("BasePart") and d.Name:find("^SocketShoulder") then d.Size *= f.socket end
		end
	end
	local donor = f.legsFrom and ReplicatedStorage.GokuBlackMeshes:FindFirstChild(f.legsFrom)
	if donor then
		for _, nm in ipairs({ "left_leg_geom", "right_leg_geom" }) do
			local old, new = m:FindFirstChild(nm, true), donor:FindFirstChild(nm, true)
			if old and new then
				local leg = new:Clone()
				leg.Parent = old.Parent
				old:Destroy()
			end
		end
	end
	local k = head.Size / f.size
	-- out = səthdən çıxan hissə; ellipsoidin qalanı başın içində qalır, ona görə yandan da aralı görünmür
	local function blob(nm: string, e: any, x: number, y: number, size: Vector3, out: number, roll: number, color: Color3, neon: boolean?)
		local pos = head.Position + (e.p - f.pos) * k
		local cf = CFrame.lookAt(pos, pos + e.n) * A(0, 0, roll) * CFrame.new(x, y, size.Z / 2 - out)
		local p = newPart(m, nm, size, cf, color, { CastShadow = false, Material = neon and Enum.Material.Neon or Enum.Material.SmoothPlastic })
		local sm = Instance.new("SpecialMesh")
		sm.MeshType = Enum.MeshType.Sphere
		sm.Parent = p
		p:SetAttribute("Bone", "Head")
	end
	-- yumruqların çöl tərəfində tekstura ləkəsi var (mavi / metal zolaq): dəri rəngli hamar örtük
	for side, z in pairs(f.handZ or {}) do
		local arm = m:FindFirstChild(side == "R" and "right_arm_geom" or "left_arm_geom", true)
		if arm and arm:IsA("BasePart") then
			local sx = side == "R" and 1 or -1
			local p = newPart(m, "HandCover", V(0.52, 0.5, 1.08), CFrame.new(1.62 * sx, arm.Position.Y - arm.Size.Y / 2 + 0.17, z), f.handSkin, { CastShadow = false })
			local sm = Instance.new("SpecialMesh")
			sm.MeshType = Enum.MeshType.Sphere
			sm.Parent = p
			p:SetAttribute("Bone", "UArm" .. side)
		end
	end
	if f.face then
		-- bədən enləndirilir (baş yox): boss arıq görünməsin
		for _, d in ipairs(m:GetDescendants()) do
			local b = d:IsA("BasePart") and d:GetAttribute("Bone")
			if b and b ~= "Head" then
				d.Size *= BODY_BULK
				d.CFrame = d.CFrame.Rotation + d.Position * BODY_BULK
			end
		end
		roundFace(m, head, f.face)
		-- arena işığı güclüdür: açıq rənglər (üz, əl, paltar) ağappaq yanmasın
		for _, d in ipairs(m:GetDescendants()) do
			if d:IsA("BasePart") and d.Material ~= Enum.Material.Neon and d.Name ~= "EyeWhite"
				and d.Name ~= "HandCover" and not d.Name:find("^Hair") then -- bunlar teksturalı mesh-in rənginə uyğundur
				local c = d.Color
				d.Color = Color3.new(c.R * SHADE, c.G * SHADE, c.B * SHADE)
			end
		end
		return
	end
	for _, e in ipairs(f.patch or {}) do
		blob("FacePatch", e, 0, 0, e.s or f.patchSize, f.patchOut or 0.016, e.roll or 0, f.skin)
	end
	local lift = f.lift or 0
	for _, e in ipairs(f.eyes) do
		local sx = e.p.X > 0 and 1 or -1
		local i = f.iris
		if f.white then
			blob("EyeWhite", e, 0, 0, V(f.w, f.h, 0.08), 0.02 + lift, f.tilt * sx, f.white)
			blob("LashTop", e, 0.01 * sx, f.h * 0.4, V(f.w * 1.1, 0.075, 0.09), 0.034 + lift, f.tilt * sx, f.lash)
			blob("LashBot", e, 0, -f.h * 0.46, V(f.w * 0.72, 0.026, 0.08), 0.024 + lift, f.tilt * sx, f.lash)
		end
		blob("Iris", e, -0.02 * sx, 0, V(i, i * 1.08, 0.03), 0.034 + lift, 0, f.irisC)
		blob("Pupil", e, -0.02 * sx, 0, V(i * 0.5, i * 0.56, 0.02), 0.038 + lift, 0, RGB(12, 12, 16))
		blob("EyeShine", e, -0.02 * sx + i * 0.2, i * 0.24, V(i * 0.26, i * 0.26, 0.014), 0.042 + lift, 0, RGB(255, 255, 255), true)
	end
end

-- mesh-lər əvvəlcədən yüklənsin: yoxsa boss çıxanda baş görünmür, gözlər havada qalır
if game:GetService("RunService"):IsClient() then
	task.spawn(function()
		local folder = ReplicatedStorage:WaitForChild("GokuBlackMeshes", 60)
		if folder then
			pcall(function() game:GetService("ContentProvider"):PreloadAsync(folder:GetDescendants()) end)
		end
	end)
end

local function fromTemplate(name: string): Model?
	local folder = ReplicatedStorage:FindFirstChild("GokuBlackMeshes")
	local tpl = folder and folder:FindFirstChild(name)
	if tpl and tpl:IsA("Model") then
		local m = tpl:Clone()
		fitFace(m, name)
		return m
	end
	return nil
end

function M.Zamasu(cf: CFrame, scale: number?): Model
	return place(fromTemplate("Zamasu") or humanoid(ZAMASU), cf, scale)
end

local function meshTpl(name: string): MeshPart?
	for _, rootName in ipairs({ "FighterMeshes", "VerdantBossMeshes" }) do
		local root = ReplicatedStorage:FindFirstChild(rootName)
		local t = root and root:FindFirstChild(name, true)
		if t and t:IsA("MeshPart") then return t end
	end
	return nil
end

-- Ultra-detailed sculpted Goku Black (Base & Super Saiyan Rosé) matching Beerus/Frieza/Zamasu cel-shaded art style.
-- Uses Blender MeshParts (FHead, FChest, FBoot, FistL/R, BrowL/R, HairMass, HairSpike) + smooth sculpted SpecialMesh details.
-- Preserves FighterRig v2 Bone attributes, 2 "Palm" anchors (LArmL/R), and ^Spike/^Hair/Brow naming for BlackGokuRoseCutscene.
local function gokuBlackSculpt(isRose: boolean): Model
	local m = Instance.new("Model")
	m.Name = isRose and "GokuBlackRose" or "GokuBlack"
	m:SetAttribute("Rig", Rig.Version)
	m:SetAttribute("LookV", 1)

	local AT = CFrame.new
	local bone = "Pelvis"
	local function P(name: string, size: Vector3, cf: CFrame, color: Color3, props: { [string]: any }?, class: string?): BasePart
		local p = newPart(m, name, size, cf, color, props, class)
		p:SetAttribute("Bone", bone)
		return p
	end
	local function S(name: string, size: Vector3, cf: CFrame, color: Color3, props: { [string]: any }?): BasePart
		local p = P(name, size, cf, color, props)
		local sm = Instance.new("SpecialMesh")
		sm.MeshType = Enum.MeshType.Sphere
		sm.Parent = p
		return p
	end
	local function C(name: string, h: number, d: number, cf: CFrame, color: Color3, props: { [string]: any }?): BasePart
		local pr = props and table.clone(props) or {}
		pr.Shape = Enum.PartType.Cylinder
		return P(name, V(h, d, d), cf * A(0, 0, PI / 2), color, pr)
	end
	local function MPart(tplName: string, name: string, size: Vector3, cf: CFrame, color: Color3, props: { [string]: any }?): BasePart?
		local t = meshTpl(tplName)
		if not t then return nil end
		local p = t:Clone()
		p.Name = name
		p.Size = size
		p.CFrame = cf
		p.Color = color
		p.Material = Enum.Material.SmoothPlastic
		p.Anchored = true
		p.CanCollide = false
		p.CanTouch = false
		p.CanQuery = false
		p.Massless = true
		if props then
			for k, v in pairs(props) do (p :: any)[k] = v end
		end
		p:SetAttribute("Bone", bone)
		p.Parent = m
		return p
	end

	local INK        = RGB(14, 14, 20)
	local SKIN       = isRose and RGB(246, 208, 182) or RGB(242, 200, 162)
	local SKIN_SHADE = isRose and RGB(214, 170, 146) or RGB(206, 160, 124)
	local GI         = RGB(74, 78, 94)
	local GI_HI      = RGB(100, 106, 126)
	local GI_SHADE   = RGB(50, 54, 68)
	local GI_TRIM    = RGB(28, 30, 40)
	local UNDER      = RGB(24, 24, 32)
	local UNDER_HI   = RGB(42, 44, 56)
	local PANTS      = RGB(34, 36, 46)
	local PANTS_HI   = RGB(52, 56, 70)
	local SASH       = RGB(186, 24, 46)
	local SASH_HI    = RGB(224, 48, 72)
	local SASH_DK    = RGB(116, 12, 28)
	local BOOT_W     = RGB(240, 242, 250)
	local BOOT_SHADE = RGB(194, 198, 214)
	local BOOT_SOLE  = RGB(26, 28, 36)
	local GOLD       = RGB(248, 206, 72)
	local SILVER     = RGB(230, 238, 250)
	local EMERALD    = RGB(48, 236, 128)
	local EMERALD_HI = RGB(145, 255, 196)

	local HAIR_BASE  = isRose and RGB(248, 92, 168) or RGB(24, 24, 32)
	local HAIR_HI    = isRose and RGB(255, 182, 226) or RGB(58, 64, 86)
	local HAIR_DK    = isRose and RGB(178, 32, 108) or RGB(14, 14, 20)
	local BROW_C     = isRose and RGB(255, 118, 188) or RGB(18, 18, 24)
	local IRIS_C     = isRose and RGB(192, 174, 206) or RGB(44, 40, 54)
	local ROSE_GLOW  = RGB(255, 86, 182)

	local METAL      = { Material = Enum.Material.Metal, Reflectance = 0.24 }
	local NEON       = { Material = Enum.Material.Neon }
	local GLASS      = { Material = Enum.Material.Glass, Reflectance = 0.25 }

	local root = newPart(m, "HumanoidRootPart", V(2, 5.6, 1), AT(0, ROOT_Y, 0), GI, { Transparency = 1 })
	root.PivotOffset = AT(0, -ROOT_Y, 0)
	m.PrimaryPart = root

	-- 1. Pelvis: 22-segment flared sleeveless gi skirt + layered crimson obi sash & knot
	bone = "Pelvis"
	S("HipsCore", V(1.98, 0.88, 1.14), AT(0, 2.74, 0), PANTS)
	local segs = 22
	local y0, y1 = 1.94, 2.98
	local sh = y1 - y0
	local yMid = (y0 + y1) / 2
	for i = 1, segs do
		local a = (i - 0.5) / segs * PI * 2
		local sx, sz = math.sin(a), -math.cos(a)
		if not (sz < -0.955) then
			local pTop = V(sx * 1.02, y1, sz * 0.58)
			local pBot = V(sx * 1.14, y0, sz * 0.68)
			local mid = (pTop + pBot) / 2
			local outDir = V(sx / 1.14, 0, sz / 0.68).Unit
			local upDir = (pTop - pBot).Unit
			local rightDir = upDir:Cross(outDir).Unit
			local panelCF = CFrame.fromMatrix(mid, rightDir, upDir)
			local panelW = 2 * PI * 1.12 / segs + 0.04
			local col = (math.abs(sx) > 0.65) and GI_SHADE or ((sz < -0.4) and GI_HI or GI)
			P("GiSkirt", V(panelW, (pTop - pBot).Magnitude, 0.09), panelCF, col)
			P("GiSkirtHem", V(panelW + 0.01, 0.075, 0.11), panelCF * AT(0, -sh / 2 + 0.035, 0), GI_TRIM)
			P("GiSkirtInk", V(panelW + 0.01, 0.028, 0.115), panelCF * AT(0, -sh / 2 + 0.08, 0), INK)
		end
	end
	for _, sx in ipairs({ -1, 1 }) do
		P("GiSlitTrim", V(0.065, sh + 0.02, 0.12), AT(0.24 * sx, yMid, -0.63) * A(-0.09, -0.14 * sx, -0.05 * sx), INK)
	end

	S("SashMain",  V(2.18, 0.44, 1.28), AT(0, 3.12, 0), SASH)
	S("SashTop",   V(2.14, 0.13, 1.24), AT(0, 3.29, 0), SASH_HI)
	S("SashBot",   V(2.20, 0.11, 1.30), AT(0, 2.95, 0), SASH_DK)
	S("SashLine1", V(2.20, 0.04, 1.30), AT(0, 3.18, 0), SASH_DK)
	S("SashLine2", V(2.21, 0.04, 1.31), AT(0, 3.04, 0), SASH_DK)
	P("SashKnotBase", V(0.38, 0.36, 0.22), AT(-0.60, 3.10, -0.60) * A(0, 0.22, 0.08), SASH_HI)
	P("SashKnotWrap", V(0.18, 0.40, 0.26), AT(-0.60, 3.10, -0.62) * A(0, 0.22, -0.06), SASH_DK)
	P("SashKnotTop",  V(0.36, 0.06, 0.24), AT(-0.60, 3.28, -0.60) * A(0, 0.22, 0.08), INK)
	P("SashTailA",     V(0.24, 1.16, 0.07), AT(-0.54, 2.46, -0.71) * A(-0.11, 0.16, 0.10), SASH)
	P("SashTailAEdge", V(0.035, 1.16, 0.08), AT(-0.42, 2.46, -0.70) * A(-0.11, 0.16, 0.10), SASH_DK)
	P("SashTailATip",  V(0.24, 0.22, 0.07), AT(-0.48, 1.80, -0.78) * A(-0.11, 0.16, 0.10) * A(PI, 0, 0), SASH, nil, "WedgePart")
	P("SashTailB",     V(0.20, 0.88, 0.065), AT(-0.74, 2.58, -0.68) * A(-0.09, -0.16, -0.16), SASH_HI)
	P("SashTailBTip",  V(0.20, 0.18, 0.065), AT(-0.81, 2.08, -0.73) * A(-0.09, -0.16, -0.16) * A(PI, 0, 0), SASH_HI, nil, "WedgePart")

	-- 2. Legs: smooth baggy pants + canon white Kai boots (FBoot)
	for _, sx in ipairs({ -1, 1 }) do
		local side = sx > 0 and "R" or "L"
		bone = "ULeg" .. side
		S("Thigh",     V(0.98, 1.32, 1.06), AT(0.51 * sx, 2.22, 0), PANTS)
		S("ThighFold", V(0.58, 0.86, 0.78), AT(0.56 * sx, 2.18, -0.16), PANTS_HI)

		bone = "LLeg" .. side
		S("Shin",          V(1.00, 1.16, 1.04), AT(0.52 * sx, 1.38, 0), PANTS)
		S("PantsBillow",   V(1.08, 0.64, 1.08), AT(0.52 * sx, 1.04, 0), PANTS)
		C("BootCuffDark",  0.14, 0.94, AT(0.52 * sx, 0.88, 0.01), BOOT_SOLE)
		C("BootCuffWhite", 0.22, 0.90, AT(0.52 * sx, 0.74, 0.01), BOOT_W)
		C("BootCuffRim",   0.04, 0.93, AT(0.52 * sx, 0.83, 0.01), INK)

		bone = "Foot" .. side
		local boot = MPart("FBoot", "Boot", V(0.86, 0.76, 1.38), AT(0.52 * sx, 0.39, -0.14), BOOT_W)
		if not boot then
			S("Boot", V(0.86, 0.74, 1.34), AT(0.52 * sx, 0.38, -0.14), BOOT_W)
		end
		P("BootFrontLine", V(0.05, 0.38, 0.64), AT(0.52 * sx, 0.36, -0.44) * A(0.32, 0, 0), BOOT_SHADE)
		P("BootAnkleBand", V(0.88, 0.08, 0.94), AT(0.52 * sx, 0.64, 0.02), BOOT_SOLE)
		P("BootSole",      V(0.88, 0.11, 1.40), AT(0.52 * sx, 0.055, -0.15), BOOT_SOLE)
	end

	-- 3. Chest: sculpted FChest + V-lapels + black turtleneck
	bone = "Chest"
	S("Abdomen",  V(1.74, 0.96, 1.02), AT(0, 3.56, 0), GI_SHADE)
	P("AbCenter", V(0.055, 0.86, 0.08), AT(0, 3.64, -0.51), INK)

	local chest = MPart("FChest", "Torso", V(2.28, 1.34, 1.16), AT(0, 4.46, 0), GI)
	if not chest then
		S("Torso", V(2.26, 1.36, 1.16), AT(0, 4.46, 0), GI)
	end
	for _, sx in ipairs({ -1, 1 }) do
		P("GiShoulderTop",  V(0.72, 0.16, 1.16), AT(0.84 * sx, 5.06, 0) * A(0, 0, -0.12 * sx), GI_HI)
		P("GiShoulderTrim", V(0.08, 1.06, 1.16), AT(1.12 * sx, 4.56, 0), GI_TRIM)
		P("LapelBand",      V(0.26, 1.32, 0.09), AT(0.28 * sx, 4.50, -0.57) * A(0, 0, -0.34 * sx), GI_HI)
		P("LapelInnerInk",  V(0.05, 1.34, 0.10), AT(0.16 * sx, 4.50, -0.59) * A(0, 0, -0.34 * sx), INK)
		P("LapelOuterInk",  V(0.04, 1.30, 0.095), AT(0.40 * sx, 4.50, -0.575) * A(0, 0, -0.34 * sx), GI_SHADE)
		P("ChestFold",      V(0.42, 0.035, 0.06), AT(0.68 * sx, 4.30, -0.56) * A(0, 0, 0.16 * sx), GI_SHADE)
		P("BackSeam",       V(0.06, 1.24, 0.07), AT(0.46 * sx, 4.44, 0.56) * A(0, 0, 0.14 * sx), GI_TRIM)
	end
	P("UndershirtV",   V(0.68, 0.82, 0.08), AT(0, 4.78, -0.565), UNDER)
	C("Turtleneck",    0.58, 0.86, AT(0, 5.14, 0), UNDER)
	C("TurtleneckHi",  0.07, 0.89, AT(0, 5.38, 0), UNDER_HI)
	C("TurtleneckRim", 0.04, 0.90, AT(0, 5.42, 0), INK)
	C("Neck",          0.44, 0.62, AT(0, 5.44, 0), SKIN_SHADE)

	-- 4. Arms: tailored sleeveless shoulder cap + sleek black sleeves + sculpted fists + Time Ring
	for _, sx in ipairs({ -1, 1 }) do
		local side = sx > 0 and "R" or "L"
		bone = "UArm" .. side
		P("ShoulderCap",   V(0.64, 0.42, 1.02), AT(1.18 * sx, 4.86, 0) * A(0, 0, -0.28 * sx), GI)
		P("ShoulderCapHi", V(0.60, 0.09, 1.00), AT(1.16 * sx, 5.04, 0) * A(0, 0, -0.28 * sx), GI_HI)
		P("ShoulderInk",   V(0.66, 0.055, 1.04), AT(1.22 * sx, 4.65, 0) * A(0, 0, -0.28 * sx), INK)
		C("UpperArm",      1.16, 0.66, AT(1.32 * sx, 4.14, 0), UNDER)
		S("ElbowSmooth",   V(0.64, 0.56, 0.64), AT(1.33 * sx, 3.56, 0), UNDER)

		bone = "LArm" .. side
		C("Forearm",   0.98, 0.60, AT(1.33 * sx, 3.10, 0), UNDER)
		C("WristBand", 0.16, 0.65, AT(1.33 * sx, 2.64, 0), UNDER_HI)
		C("WristInk",  0.045, 0.67, AT(1.33 * sx, 2.57, 0), INK)

		local fist = MPart(sx > 0 and "FistL" or "FistR", "Hand", V(0.74, 0.72, 0.66), AT(1.33 * sx, 2.24, -0.02), SKIN)
		if not fist then
			S("Hand", V(0.66, 0.64, 0.66), AT(1.33 * sx, 2.24, 0), SKIN)
		end
		P("Palm", V(0.32, 0.32, 0.32), AT(1.33 * sx, 2.24, -0.06), SKIN, { Transparency = 1 })

		-- Canon Silver Time Ring on right index finger
		if sx > 0 then
			C("TimeRing", 0.065, 0.21, AT(1.22, 2.15, -0.24) * A(0.45, 0, 0.15), SILVER, METAL)
			S("TimeRingGlint", V(0.06, 0.06, 0.06), AT(1.21, 2.15, -0.33), RGB(255, 255, 255), NEON)
		end
	end

	-- 5. Head: sculpted FHead + sharp anime face + emerald Potara earring
	bone = "Head"
	local HC = V(0, 5.94, 0)
	local function hc(x: number, y: number, z: number): CFrame
		return AT(HC + V(x, y, z))
	end
	local head = MPart("FHead", "Head", V(1.38, 1.48, 1.38), hc(0, -0.04, 0), SKIN)
	if not head then
		S("Head", V(1.38, 1.46, 1.38), hc(0, 0, 0), SKIN)
	end
	P("Nose",       V(0.10, 0.22, 0.12), hc(0, -0.09, -0.66) * A(0.14, 0, 0), SKIN_SHADE, nil, "WedgePart")
	S("ChinShade",  V(0.24, 0.07, 0.07), hc(0, -0.50, -0.53), SKIN_SHADE)
	P("MouthMain",  V(0.24, 0.032, 0.04), hc(-0.04, -0.35, -0.59) * A(0, 0, 0.08), INK)
	P("MouthSmirk", V(0.13, 0.030, 0.04), hc(0.12, -0.315, -0.57) * A(0, -0.34, 0.42), INK)
	P("LowerLip",   V(0.12, 0.020, 0.04), hc(-0.02, -0.40, -0.58), SKIN_SHADE)

	for _, sx in ipairs({ -1, 1 }) do
		local yaw = A(0, -0.34 * sx, 0)
		local ec = hc(0.28 * sx, 0.00, -0.615) * yaw
		P("LashTop",  V(0.39, 0.056, 0.05), ec * AT(0.01 * sx, 0.105, -0.016) * A(0, 0, 0.20 * sx), INK)
		P("LashWing", V(0.13, 0.034, 0.05), ec * AT(0.20 * sx, 0.142, -0.012) * A(0, 0, 0.36 * sx), INK)
		P("LashBot",  V(0.30, 0.026, 0.05), ec * AT(0, -0.082, -0.012) * A(0, 0, 0.08 * sx), INK)
		S("EyeWhite", V(0.34, 0.185, 0.06), ec * AT(0, 0.008, 0), RGB(252, 252, 255))
		S("Iris",     V(0.16, 0.175, 0.06), ec * AT(-0.02 * sx, 0.005, -0.014), IRIS_C)
		S("Pupil",    V(0.075, 0.095, 0.06), ec * AT(-0.02 * sx, 0.005, -0.024), INK)
		S("EyeShine", V(0.050, 0.050, 0.04), ec * AT(0.025 * sx, 0.042, -0.034), RGB(255, 255, 255), NEON)
		P("EyeCrease",V(0.17, 0.020, 0.04), ec * AT(-0.02 * sx, -0.125, -0.005) * A(0, 0, 0.14 * sx), SKIN_SHADE)

		local brow = MPart(sx > 0 and "BrowL" or "BrowR", "Brow", V(0.44, 0.115, 0.10), hc(0.28 * sx, 0.185, -0.61) * yaw * A(0, 0, 0.24 * sx), BROW_C)
		if not brow then
			P("Brow", V(0.42, 0.085, 0.08), hc(0.28 * sx, 0.185, -0.61) * yaw * A(0, 0, 0.24 * sx), BROW_C)
		end
		S("EarOuter", V(0.17, 0.36, 0.24), hc(0.67 * sx, -0.05, 0.02) * A(0, 0, -0.08 * sx), SKIN)
		S("EarInner", V(0.09, 0.22, 0.14), hc(0.71 * sx, -0.06, -0.01), SKIN_SHADE)
	end

	-- Emerald & Gold Potara Earring (Left Ear: -X)
	C("PotaraRing", 0.05, 0.20, hc(-0.72, -0.27, 0.03) * A(0, PI / 2, 0), GOLD, METAL)
	C("PotaraStem", 0.12, 0.042, hc(-0.73, -0.37, 0.03), GOLD, METAL)
	S("PotaraGem",  V(0.22, 0.24, 0.22), hc(-0.73, -0.49, 0.03), EMERALD, GLASS)
	S("PotaraCore", V(0.12, 0.14, 0.12), hc(-0.73, -0.49, 0.03), EMERALD_HI, NEON)

	-- 6. Hair: sculpted curved HairMass + HairSpike clusters (Base vs Super Saiyan Rosé)
	local function addSpike(name: string, basePos: Vector3, rot: CFrame, w: number, h: number, depth: number, col: Color3, mat: Enum.Material?)
		local cf = AT(HC + basePos) * rot * AT(0, h * 0.44, 0)
		local p = MPart("HairSpike", name, V(w, h, depth), cf, col, mat and { Material = mat } or nil)
		if not p then
			S(name, V(w * 0.7, h, depth), cf, col, mat and { Material = mat } or nil)
		end
		return p
	end

	local cap = MPart("HairMass", "HairCap", V(1.62, 1.28, 1.66), hc(0, 0.28, 0.14), HAIR_DK)
	if not cap then
		S("HairCap", V(1.58, 1.50, 1.58), hc(0, 0.28, 0.16), HAIR_DK)
	end
	S("HairCrownFill", V(1.42, 0.72, 1.38), hc(0, 0.64, 0.12), HAIR_BASE)

	for _, sx in ipairs({ -1, 1 }) do
		addSpike("HairSideburn" .. (sx > 0 and "R" or "L"), V(0.61 * sx, 0.24, -0.22), A(-0.16, 0, -2.94 * sx), 0.24, 0.56, 0.18, HAIR_DK)
	end

	if isRose then
		addSpike("SpikeCrownC",  V(0.00, 0.74, -0.14), A(-0.10, 0, 0.03),   0.74, 1.88, 0.48, HAIR_HI)
		addSpike("SpikeCrownL1", V(-0.26, 0.70, -0.06),A(-0.08, 0.18, 0.30),0.66, 1.72, 0.46, HAIR_BASE)
		addSpike("SpikeCrownR1", V(0.26, 0.70, -0.06), A(-0.08, -0.18,-0.30),0.66, 1.72, 0.46, HAIR_BASE)
		addSpike("SpikeCrownL2", V(-0.52, 0.54, 0.04), A(0.04, 0.28, 0.62), 0.60, 1.52, 0.42, HAIR_HI)
		addSpike("SpikeCrownR2", V(0.52, 0.54, 0.04),  A(0.04, -0.28,-0.62),0.60, 1.52, 0.42, HAIR_HI)
		addSpike("SpikeSideL",   V(-0.62, 0.26, 0.14), A(0.16, 0.20, 0.98), 0.52, 1.26, 0.38, HAIR_DK)
		addSpike("SpikeSideR",   V(0.62, 0.26, 0.14),  A(0.16, -0.20,-0.98),0.52, 1.26, 0.38, HAIR_DK)
		addSpike("SpikeBackC1",  V(0.00, 0.76, 0.24),  A(0.30, 0, 0),       0.76, 1.84, 0.50, HAIR_BASE)
		addSpike("SpikeBackL1",  V(-0.34, 0.66, 0.30), A(0.40, 0.22, 0.34), 0.64, 1.60, 0.44, HAIR_DK)
		addSpike("SpikeBackR1",  V(0.34, 0.66, 0.30),  A(0.40, -0.22,-0.34),0.64, 1.60, 0.44, HAIR_DK)
		addSpike("SpikeBackC2",  V(0.00, 0.44, 0.52),  A(0.78, 0, 0),       0.70, 1.46, 0.46, HAIR_HI)
		addSpike("SpikeBackL2",  V(-0.42, 0.28, 0.52), A(0.92, 0.28, 0.44), 0.56, 1.22, 0.40, HAIR_BASE)
		addSpike("SpikeBackR2",  V(0.42, 0.28, 0.52),  A(0.92, -0.28,-0.44),0.56, 1.22, 0.40, HAIR_BASE)
		addSpike("SpikeNape",    V(0.00, 0.04, 0.62),  A(1.58, 0, 0),       0.60, 0.94, 0.38, HAIR_DK)
		addSpike("HairBangMain", V(0.08, 0.62, -0.58), A(-2.76, 0, -0.16),  0.30, 0.62, 0.18, HAIR_HI)
		addSpike("HairBangL",    V(-0.36, 0.56, -0.50),A(-2.58, 0, 0.42),   0.25, 0.48, 0.17, HAIR_BASE)
		addSpike("HairBangR",    V(0.40, 0.54, -0.48), A(-2.54, 0, -0.44),  0.24, 0.46, 0.17, HAIR_BASE)
		addSpike("SpikeGlowC",   V(0.00, 0.78, -0.02), A(0.08, 0, 0),       0.34, 1.56, 0.22, ROSE_GLOW, Enum.Material.Neon)
	else
		addSpike("SpikeTop1",   V(0.02, 0.72, -0.08), A(-0.20, 0, -0.12),  0.68, 1.44, 0.46, HAIR_BASE)
		addSpike("SpikeTop2",   V(-0.26, 0.68, 0.08), A(0.16, 0.20, 0.40), 0.62, 1.34, 0.44, HAIR_HI)
		addSpike("SpikeTop3",   V(0.28, 0.70, 0.12),  A(0.22, -0.20,-0.44),0.62, 1.40, 0.44, HAIR_BASE)
		addSpike("SpikeWingR1", V(0.56, 0.50, 0.06),  A(0.06, -0.14,-0.98),0.60, 1.44, 0.42, HAIR_HI)
		addSpike("SpikeWingR2", V(0.62, 0.18, 0.12),  A(0.12, -0.10,-1.34),0.56, 1.32, 0.40, HAIR_BASE)
		addSpike("SpikeWingR3", V(0.54, -0.08, 0.22), A(0.24, 0, -1.68),   0.48, 1.02, 0.36, HAIR_DK)
		addSpike("SpikeWingL1", V(-0.56, 0.46, 0.06), A(0.06, 0.14, 1.06), 0.60, 1.40, 0.42, HAIR_BASE)
		addSpike("SpikeWingL2", V(-0.60, 0.12, 0.14), A(0.14, 0.10, 1.44), 0.54, 1.22, 0.38, HAIR_HI)
		addSpike("SpikeBack1",  V(0.00, 0.58, 0.46),  A(0.72, 0, 0),       0.70, 1.38, 0.46, HAIR_DK)
		addSpike("SpikeBackL",  V(-0.38, 0.34, 0.50), A(1.04, 0.24, 0.44), 0.58, 1.18, 0.40, HAIR_BASE)
		addSpike("SpikeBackR",  V(0.38, 0.34, 0.50),  A(1.04, -0.24,-0.44),0.58, 1.18, 0.40, HAIR_HI)
		addSpike("SpikeNape",   V(0.00, 0.06, 0.60),  A(1.74, 0, 0),       0.60, 0.94, 0.38, HAIR_DK)
		addSpike("HairBang1",   V(0.06, 0.58, -0.57), A(-2.76, 0, -0.16),  0.28, 0.54, 0.18, HAIR_BASE)
		addSpike("HairBang2",   V(-0.34, 0.56, -0.50),A(-2.58, 0, 0.38),   0.26, 0.48, 0.17, HAIR_DK)
		addSpike("HairBang3",   V(0.38, 0.52, -0.48), A(-2.56, 0, -0.42),  0.25, 0.44, 0.17, HAIR_BASE)
	end

	return m
end

function M.GokuBlack(cf: CFrame, scale: number?): Model
	return place(fromTemplate("GokuBlack") or gokuBlackSculpt(false), cf, scale)
end

function M.GokuBlackRose(cf: CFrame, scale: number?): Model
	return place(fromTemplate("GokuBlackRose") or gokuBlackSculpt(true), cf, scale)
end

-- Rose-un scythe slash-ının göydə qoyduğu yarıq: uzun, linza formalı kosmik yırtıq.
-- cf = mərkəz, LookVector = uzun ox. Qara nüvə + çəhrayı parlayan kənarlar + çəhrayı duman + qığılcımlar.
-- Hamısı toqquşmasız / sorğusuz (oyunçulara mane olmur), kölgə salmır.
function M.RoseRift(cf: CFrame, length: number?, height: number?): Model
	local L = length or 380
	local H = height or 26
	local m = Instance.new("Model")
	m.Name = "RoseRift"
	local rng = Random.new(31)
	local PINK, PINK_L, HAZE, CORE = RGB(255, 55, 165), RGB(255, 175, 228), RGB(255, 120, 200), RGB(22, 4, 20)
	local GHOST = { CanCollide = false, CanQuery = false, CanTouch = false, CastShadow = false }
	local N = 28
	local seg = L / N
	for i = 0, N - 1 do
		local u = (i + 0.5) / N * 2 - 1 -- -1..1 boyunca
		local prof = (1 - u * u) ^ 0.9
		local h = math.max(0.8, H * prof * rng:NextNumber(0.75, 1.15))
		local c = cf * CFrame.new(0, rng:NextNumber(-0.6, 0.6) * prof, u * L / 2)
		local depth = 3 + 3 * prof
		newPart(m, "RiftCore", V(depth, h, seg + 0.4), c, CORE, with(GHOST, {}))
		for _, sy in ipairs({ -1, 1 }) do
			newPart(m, "RiftEdge", V(depth + 0.5, 0.5 + 0.7 * prof, seg + 0.5), c * CFrame.new(0, sy * h / 2, 0), PINK, with(GHOST, { Material = Enum.Material.Neon }))
		end
		newPart(m, "RiftGlow", V(depth * 0.6, h + 4 + 6 * prof, seg + 1), c, PINK_L, with(GHOST, { Material = Enum.Material.Neon, Transparency = 0.55 }))
		newPart(m, "RiftHaze", V(depth * 0.35, h * 2.4 + 12 * prof, seg * 1.3), c, HAZE, with(GHOST, { Material = Enum.Material.Neon, Transparency = 0.84 }))
		-- nüvənin içində qızaran "nebula" ləkələri
		if i % 3 == 1 and prof > 0.3 then
			local d = h * rng:NextNumber(0.3, 0.6)
			newPart(m, "RiftNebula", V(d, d, d), c * CFrame.new(0, rng:NextNumber(-0.2, 0.2) * h, rng:NextNumber(-0.3, 0.3) * seg), RGB(170, 30, 110),
				with(GHOST, { Material = Enum.Material.Neon, Shape = Enum.PartType.Ball, Transparency = 0.25 }))
		end
		-- qığılcımlar
		if i % 5 == 2 then
			local att = Instance.new("Attachment")
			local holder = newPart(m, "RiftSparks", V(0.2, 0.2, 0.2), c, PINK, with(GHOST, { Transparency = 1 }))
			att.Parent = holder
			local pe = Instance.new("ParticleEmitter")
			pe.Color = ColorSequence.new(PINK_L, PINK)
			pe.LightEmission = 1
			pe.Size = NumberSequence.new({ NumberSequenceKeypoint.new(0, 1.6), NumberSequenceKeypoint.new(1, 0) })
			pe.Transparency = NumberSequence.new(0.2, 1)
			pe.Lifetime = NumberRange.new(1.2, 2.4)
			pe.Speed = NumberRange.new(2, 6)
			pe.SpreadAngle = Vector2.new(180, 180)
			pe.Rate = 10
			pe.Parent = att
		end
	end
	local holder = newPart(m, "RiftLight", V(0.2, 0.2, 0.2), cf, PINK, with(GHOST, { Transparency = 1 }))
	local l = Instance.new("PointLight")
	l.Color = PINK
	l.Range = 60
	l.Brightness = 3
	l.Shadows = false
	l.Parent = holder
	return m
end

-- Rig v2 pozalama: Apply(pose, base?) — base = modelin pivotu (ayaq altı, irəli = LookVector)
-- Bütöv qol / ayaq mesh-ləri (dirsəksiz, dizsiz): qol çiyindən həqiqi əl nöqtəsinə, ayaq isə topuq hədəfinə yönəlir.
-- Sükunət pozasında nəticə dəyişmir.
local HAND_Y = 2.24
local function aim(rest: Vector3, dir: Vector3): CFrame
	local axis = rest:Cross(dir)
	if axis.Magnitude < 1e-6 then return CFrame.identity end
	return CFrame.fromAxisAngle(axis.Unit, math.atan2(axis.Magnitude, rest:Dot(dir)))
end
local function aimArm(solved: { [string]: CFrame }, side: string)
	local u = solved["UArm" .. side]
	local j = Rig.Joints["UArm" .. side]
	local hand = V(Rig.Joints["LArm" .. side].X, HAND_Y, 0)
	local shoulder = u * j
	local rest = u:VectorToWorldSpace(hand - j)
	local dir = solved["LArm" .. side] * hand - shoulder
	if dir.Magnitude < 0.2 then return end
	solved["UArm" .. side] = CFrame.new(shoulder) * aim(rest, dir) * u.Rotation * CFrame.new(-j)
end
local function aimLeg(solved: { [string]: CFrame }, side: string)
	local hipR, footR = Rig.Joints["ULeg" .. side], Rig.Joints["Foot" .. side]
	local hip, ankle = solved.Pelvis * hipR, solved["Foot" .. side] * footR
	local pel = solved.Pelvis.Rotation
	local dir = ankle - hip
	if dir.Magnitude < 0.2 then return end
	solved["ULeg" .. side] = CFrame.new(ankle) * aim(pel * (footR - hipR), dir) * pel * CFrame.new(-footR)
end

function M.Poser(model: Model)
	local cap = Rig.Capture(model)
	if not cap then
		return nil
	end
	local frames = {}
	local has = {}
	for _, b in ipairs(cap.bones) do has[b] = true end
	local rigidArms, rigidLegs = {}, {}
	for _, side in ipairs({ "R", "L" }) do
		if has["UArm" .. side] and not has["LArm" .. side] then table.insert(rigidArms, side) end
		if has["ULeg" .. side] and not has["LLeg" .. side] then table.insert(rigidLegs, side) end
	end
	local self = { base = cap.base }
	function self.Apply(pose, base: CFrame?)
		if base then
			cap.base = base
		end
		local solved = Rig.Solve(pose)
		for _, side in ipairs(rigidArms) do aimArm(solved, side) end
		for _, side in ipairs(rigidLegs) do aimLeg(solved, side) end
		Rig.Frames(cap, solved, frames)
		workspace:BulkMoveTo(cap.parts, frames, Enum.BulkMoveMode.FireCFrameChanged)
	end
	return self
end

---------------------------------------------------------------- Super Shenron
-- Nəhəng qızılı əjdaha: arenanın üstündə zaman yarığının ətrafında qıvrılır (spiral bədən), başı qurbangaha
-- (target) doğru enir. Bədən hər kadr dalğalanır, bığlar yellənir, çənə danışanda açılır.
function M.SuperShenron(origin: CFrame, target: Vector3)
	local model = Instance.new("Model")
	model.Name = "SuperShenron"

	local GOLD, GOLD_D, GOLD_L = RGB(238, 176, 40), RGB(196, 128, 26), RGB(255, 218, 110)
	local BELLY, BELLY_D = RGB(252, 230, 168), RGB(228, 194, 124)
	local FIN, FIN_T = RGB(212, 52, 30), RGB(255, 132, 36)
	local IVORY = RGB(246, 236, 206)
	local EYE = RGB(255, 34, 34)
	local MOUTH = RGB(96, 18, 26)
	local NOSH = { CastShadow = false }
	local BALLR = { Shape = Enum.PartType.Ball, Reflectance = 0.12 }
	local CYLR = { Shape = Enum.PartType.Cylinder, Reflectance = 0.12 }
	local BALL = { Shape = Enum.PartType.Ball }
	local CYL = { Shape = Enum.PartType.Cylinder }
	local NEON = { Material = Enum.Material.Neon }

	-- bədən hissələri: hər biri seqment indeksinə bağlıdır (dalğa yerdəyişməsi)
	local bodyParts, bodyRest, bodySeg = {}, {}, {}
	local function body(p: BasePart, seg: number)
		table.insert(bodyParts, p)
		table.insert(bodyRest, p.CFrame)
		table.insert(bodySeg, seg)
	end
	local function bp(name: string, size: Vector3, cf: CFrame, color: Color3, props: { [string]: any }?, seg: number, class: string?): BasePart
		local p = newPart(model, name, size, cf, color, with(NOSH, props), class)
		body(p, seg)
		return p
	end
	local function bspike(name: string, pos: Vector3, dir: Vector3, w: number, h: number, color: Color3, mode: string?, xHint: Vector3?, seg: number, props: { [string]: any }?)
		for _, p in ipairs(spike(model, name, pos, dir, w, h, color, mode, xHint, with(NOSH, props))) do
			body(p, seg)
		end
	end
	local function brod(name: string, a: Vector3, b: Vector3, dia: number, color: Color3, seg: number)
		bp(name, V((b - a).Magnitude + dia * 0.3, dia, dia), rodCF(a, b), color, CYLR, seg)
	end

	-- yol: baş -> (Bezier boyun) -> spiral bədən -> quyruq
	local headPos = (origin * CFrame.new(0, 70, 62)).Position
	local headCF = CFrame.lookAt(headPos, target)
	local function helix(u: number): Vector3
		local ang = PI / 2 + u * 4.6 * PI
		local r = 125 - 45 * u
		return (origin * CFrame.new(math.cos(ang) * r, 100 + 230 * u, math.sin(ang) * r)).Position
	end
	local pts = {}
	local P0 = headPos - headCF.LookVector * 15
	local P3 = helix(0)
	local T0 = (helix(0.01) - P3).Unit
	local P1 = P0 - headCF.LookVector * 30
	local P2 = P3 - T0 * 40
	for k = 0, 9 do
		local s = k / 10
		local q = P0 * (1 - s) ^ 3 + P1 * (3 * (1 - s) ^ 2 * s) + P2 * (3 * (1 - s) * s ^ 2) + P3 * (s ^ 3)
		table.insert(pts, q)
	end
	for j = 0, 53 do
		table.insert(pts, helix(j / 53))
	end
	local n = #pts
	local function dia(i: number): number
		local s = (i - 1) / (n - 1)
		if s < 0.15 then
			return 14 + s / 0.15 * 5
		end
		return math.max(2.6, 19 * (1 - (s - 0.15) / 0.85) ^ 0.7)
	end

	local segUp, segRight = {}, {}
	local emitters = {}
	for i = 1, n - 1 do
		local a, b = pts[i], pts[i + 1]
		local L = (b - a).Magnitude
		local mid = (a + b) / 2
		local mf = CFrame.lookAt(mid, b)
		segUp[i], segRight[i] = mf.UpVector, mf.RightVector
		local d = dia(i)
		local dm = (d + dia(i + 1)) / 2
		local ball = bp("Scale", V(d, d, d), CFrame.new(a), GOLD, BALLR, i)
		bp("Body", V(L + 0.3, dm * 0.97, dm * 0.97), mf * A(0, PI / 2, 0), GOLD, CYLR, i)
		bp("Belly", V(dm * 0.62, dm * 0.22, L * 0.94), mf * CFrame.new(0, -dm * 0.39, 0), i % 2 == 0 and BELLY or BELLY_D, nil, i)
		for _, sx in ipairs({ -1, 1 }) do
			bp("ScaleRow", V(dm * 0.1, dm * 0.32, L * 0.82), mf * CFrame.new(sx * dm * 0.47, dm * 0.1, 0) * A(0, 0, sx * 0.3), GOLD_D, nil, i)
		end
		local fd = (mf.UpVector + mf.LookVector * 0.7).Unit
		bspike("Fin", mid + mf.UpVector * dm * 0.4, fd, dm * 0.45, dm * (0.5 + 0.12 * math.sin(i * 1.7)), i % 3 == 0 and FIN_T or FIN, "S", mf.RightVector, i)
		if i % 8 == 4 then
			local att = Instance.new("Attachment")
			att.Parent = ball
			local pe = Instance.new("ParticleEmitter")
			pe.Color = ColorSequence.new(GOLD_L, RGB(255, 255, 230))
			pe.LightEmission = 1
			pe.Size = NumberSequence.new({ NumberSequenceKeypoint.new(0, 2.2), NumberSequenceKeypoint.new(1, 0) })
			pe.Transparency = NumberSequence.new(0.2, 1)
			pe.Lifetime = NumberRange.new(1.2, 2.2)
			pe.Speed = NumberRange.new(2, 6)
			pe.SpreadAngle = Vector2.new(180, 180)
			pe.Rate = 8
			pe.Parent = att
			table.insert(emitters, pe)
		end
	end
	bp("TailBall", V(dia(n), dia(n), dia(n)), CFrame.new(pts[n]), GOLD, BALLR, n - 1)

	-- 4 pəncə (ön cüt boynun dibində, arxa cüt spiralın ortasında)
	local function limb(li: number, sx: number, front: boolean)
		local a = pts[li]
		local f = CFrame.lookAt(a, pts[li + 1])
		local d = dia(li)
		local toHead = -f.LookVector
		local sh = a + f.RightVector * sx * d * 0.42 - f.UpVector * d * 0.12
		local el = sh + f.RightVector * sx * d * 0.62 - f.UpVector * d * 0.3 + toHead * d * (front and 0.35 or -0.1)
		local wr = el - f.UpVector * d * 0.55 + toHead * d * (front and 0.35 or 0.2)
		bp("ShoulderBall", V(d * 0.46, d * 0.46, d * 0.46), CFrame.new(sh), GOLD, BALLR, li)
		brod("UpperLeg", sh, el, d * 0.36, GOLD, li)
		bp("Elbow", V(d * 0.38, d * 0.38, d * 0.38), CFrame.new(el), GOLD, BALLR, li)
		brod("LowerLeg", el, wr, d * 0.3, GOLD, li)
		bp("LegBelly", V(d * 0.12, d * 0.2, (wr - el).Magnitude * 0.8), CFrame.lookAt((el + wr) / 2, wr) * CFrame.new(-sx * d * 0.12, 0, 0), BELLY, nil, li)
		bspike("ElbowSpike", el, (f.RightVector * sx * 0.5 - toHead * 0.8 + f.UpVector * 0.3).Unit, d * 0.2, d * 0.5, FIN, nil, nil, li)
		bp("Paw", V(d * 0.38, d * 0.38, d * 0.38), CFrame.new(wr), GOLD, BALLR, li)
		for _, spread in ipairs({ -0.5, -0.17, 0.17, 0.5 }) do
			local dir = (toHead * 0.75 - f.UpVector * 0.75 + f.RightVector * spread).Unit
			bp("Knuckle", V(d * 0.14, d * 0.14, d * 0.14), CFrame.new(wr + dir * d * 0.18), GOLD_D, BALL, li)
			bspike("Talon", wr + dir * d * 0.22, dir, d * 0.1, d * 0.34, IVORY, nil, nil, li)
		end
		bspike("ThumbTalon", wr, (-toHead * 0.6 - f.UpVector * 0.6 + f.RightVector * sx * 0.4).Unit, d * 0.1, d * 0.28, IVORY, nil, nil, li)
	end
	for _, sx in ipairs({ -1, 1 }) do
		limb(13, sx, true)
		limb(34, sx, false)
	end

	-- quyruq ucu: alov kimi narıncı tük
	do
		local tdir = (pts[n] - pts[n - 1]).Unit
		local rng = Random.new(7)
		local fr = CFrame.lookAt(pts[n], pts[n] + tdir)
		for k = 1, 8 do
			local ang = k / 8 * PI * 2
			local dir = (tdir + (fr.RightVector * math.cos(ang) + fr.UpVector * math.sin(ang)) * rng:NextNumber(0.4, 0.8)).Unit
			bspike("TailFlame", pts[n], dir, 3.6, rng:NextNumber(9, 15), k % 2 == 0 and FIN_T or FIN, nil, nil, n - 1, NEON)
		end
		local holder = bp("TailFire", V(2, 2, 2), CFrame.new(pts[n] + tdir * 3), GOLD, { Transparency = 1 }, n - 1)
		local fire = Instance.new("Fire")
		fire.Color = FIN_T
		fire.SecondaryColor = GOLD_L
		fire.Size = 12
		fire.Heat = 12
		fire.Parent = holder
	end

	---------------------------------------------------------------- baş (lokal koordinatlar: -Z = burun, +Y = yuxarı)
	local HINGE = CFrame.new(0, -4.6, 2)
	local headParts, headLocal, jawParts, jawLocal = {}, {}, {}, {}
	local eyes, eyeLights = {}, {}
	local function hp(name: string, size: Vector3, lcf: CFrame, color: Color3, props: { [string]: any }?, class: string?): BasePart
		local p = newPart(model, name, size, headCF * lcf, color, with(NOSH, props), class)
		table.insert(headParts, p)
		table.insert(headLocal, lcf)
		return p
	end
	local function hrod(name: string, a: Vector3, b: Vector3, d: number, color: Color3)
		hp(name, V((b - a).Magnitude + d * 0.3, d, d), rodCF(a, b), color, CYLR)
	end
	local function hs(name: string, lpos: Vector3, ldir: Vector3, w: number, h: number, color: Color3, mode: string?, props: { [string]: any }?)
		local ps = spike(model, name, headCF * lpos, headCF:VectorToWorldSpace(ldir), w, h, color, mode, headCF.RightVector, with(NOSH, props))
		for _, p in ipairs(ps) do
			table.insert(headParts, p)
			table.insert(headLocal, headCF:ToObjectSpace(p.CFrame))
		end
	end
	local JB = headCF * HINGE
	local function jp(name: string, size: Vector3, lcf: CFrame, color: Color3, props: { [string]: any }?)
		local p = newPart(model, name, size, JB * lcf, color, with(NOSH, props))
		table.insert(jawParts, p)
		table.insert(jawLocal, lcf)
		return p
	end
	local function js(name: string, lpos: Vector3, ldir: Vector3, w: number, h: number, color: Color3, mode: string?)
		for _, p in ipairs(spike(model, name, JB * lpos, JB:VectorToWorldSpace(ldir), w, h, color, mode, JB.RightVector, NOSH)) do
			table.insert(jawParts, p)
			table.insert(jawLocal, JB:ToObjectSpace(p.CFrame))
		end
	end

	-- kəllə + alın
	local cranium = hp("Cranium", V(21, 21, 21), CFrame.new(0, 1, 3), GOLD, BALLR)
	hp("BrowPlate", V(19, 5, 10), CFrame.new(0, 6, -6) * A(-0.22, 0, 0), GOLD)
	hp("Forehead", V(12, 3, 8), CFrame.new(0, 8.4, -2) * A(-0.3, 0, 0), GOLD_L)
	for k = 0, 3 do
		hp("CrownScale", V(9 - k * 1.4, 1, 3.2), CFrame.new(0, 10.6 - k * 0.6, 1 + k * 3.4) * A(0.25 + k * 0.12, 0, 0), GOLD_D)
	end
	-- burun / ağız
	hp("Snout", V(12.5, 8, 24), CFrame.new(0, -0.5, -17), GOLD)
	hp("SnoutBridge", V(7, 2.4, 22), CFrame.new(0, 3.9, -17) * A(0.05, 0, 0), GOLD_L)
	for k = 0, 4 do
		hp("SnoutScale", V(5.6 - k * 0.4, 0.9, 3.2), CFrame.new(0, 5.2, -8.5 - k * 4.3) * A(0.05, 0, 0), GOLD_D)
	end
	hp("SnoutTip", V(12, 12, 12), CFrame.new(0, -0.6, -28), GOLD, BALLR)
	hp("NosePad", V(8, 3.5, 3), CFrame.new(0, 2.2, -32.4) * A(-0.3, 0, 0), GOLD_D)
	hp("UpperLip", V(13, 1.4, 23), CFrame.new(0, -4.3, -17.5), GOLD_D)
	hp("MouthRoof", V(11, 0.6, 22), CFrame.new(0, -4.95, -16.5), MOUTH)
	for _, sx in ipairs({ -1, 1 }) do
		hp("Nostril", V(1, 2.4, 2.4), CFrame.new(sx * 2.7, 3.9, -31) * A(0, 0, PI / 2), RGB(70, 30, 18), CYL)
		hs("NostrilCurl", V(sx * 3.6, 4.2, -30.5), V(sx * 0.35, 1, 0.7), 1.8, 4.5, GOLD_L, "F")
		for k = 0, 7 do
			hs("Tooth", V(sx * 5.6, -4.9, -8.5 - k * 2.55), V(0, -1, 0), 1.1, 1.9, IVORY)
		end
		hs("Fang", V(sx * 5.1, -4.9, -27), V(0, -1, -0.15), 1.9, 5, IVORY)
		-- gözlər: qırmızı, parlayan, şaquli bəbək
		local eyeCF = CFrame.new(sx * 6.45, 4.2, -10.25) * A(0, -sx * 0.5, sx * 0.2)
		hp("EyeSocket", V(6.4, 4.2, 1.6), eyeCF * CFrame.new(0, 0, 0.55), GOLD_D)
		local eye = hp("Eye", V(4.8, 2.6, 1), eyeCF, EYE, NEON)
		table.insert(eyes, eye)
		hp("Pupil", V(0.7, 2.3, 0.3), eyeCF * CFrame.new(0, 0, -0.55), RGB(20, 0, 0))
		hp("EyeRim", V(5.4, 0.5, 1.1), eyeCF * CFrame.new(0, -1.45, -0.05), GOLD_D)
		local l = Instance.new("PointLight")
		l.Color = EYE
		l.Range = 40
		l.Brightness = 3
		l.Shadows = false
		l.Parent = eye
		table.insert(eyeLights, l)
		hp("Brow", V(7.5, 2.4, 4.5), CFrame.new(sx * 6.4, 6.9, -9.2) * A(0.2, -sx * 0.5, sx * 0.3), GOLD_D)
		hs("BrowSpike", V(sx * 9.5, 7.5, -7), V(sx * 0.8, 0.45, 0.6), 2.4, 7, GOLD_L)
		-- buynuzlar: əsas (6 həlqə, arxaya əyilir) + kiçik budaq
		local pos, dir = V(sx * 5.5, 9.5, 5), V(sx * 0.35, 0.8, 0.5).Unit
		for k = 0, 5 do
			local th = 3.4 - k * 0.45
			local nxt = pos + dir * 5.2
			hrod("Horn", pos, nxt, th, k % 2 == 0 and IVORY or IVORY:Lerp(GOLD_D, 0.25))
			hp("HornJoint", V(th, th, th), CFrame.new(nxt), IVORY, BALL)
			pos = nxt
			dir = (dir + V(0, -0.1, 0.25)).Unit
		end
		hs("HornTip", pos, dir, 1.3, 5, IVORY)
		local p2, d2 = V(sx * 7.5, 6.5, 8), V(sx * 0.9, 0.35, 0.45).Unit
		for k = 0, 2 do
			local nx = p2 + d2 * 4.2
			hrod("HornBranch", p2, nx, 2.2 - k * 0.5, IVORY)
			p2 = nx
			d2 = (d2 + V(0, 0.1, 0.3)).Unit
		end
		hs("HornBranchTip", p2, d2, 1, 3.4, IVORY)
		-- qulaq üzgəci + yanaq yalı
		hs("EarFin", V(sx * 10, 3, 5), V(sx * 0.9, 0.35, 0.65), 5.5, 10, FIN, "F")
		for k = 0, 4 do
			hs("CheekMane", V(sx * 9.6, -1 - k * 1.5, k * 2.2), V(sx * 0.85, -0.25, 0.75), 3.2, 8 - k * 0.8, k % 2 == 0 and FIN or FIN_T)
		end
	end
	-- arxa yal (başdan boyuna)
	for k = 0, 5 do
		hs("BackMane", V(0, 9.5 - k * 1.6, 8 + k * 2.4), V(0, 0.65, 1), 4.6, 10 - k * 0.7, k % 2 == 0 and FIN or FIN_T, "S")
	end
	local headLight = Instance.new("PointLight")
	headLight.Color = GOLD_L
	headLight.Range = 60
	headLight.Brightness = 2
	headLight.Shadows = false
	headLight.Parent = cranium

	-- alt çənə (HINGE ətrafında açılır)
	jp("Jaw", V(11.5, 3.4, 25), CFrame.new(0, -1.7, -13.5), GOLD, { Reflectance = 0.12 })
	jp("JawTip", V(7.5, 7.5, 7.5), CFrame.new(0, -1.9, -25.5), GOLD, BALLR)
	jp("ChinPlate", V(8.5, 0.8, 21), CFrame.new(0, -3.45, -13), BELLY)
	jp("JawInner", V(10.2, 0.4, 23), CFrame.new(0, 0.05, -13.5), MOUTH)
	jp("Tongue", V(5.5, 0.9, 17), CFrame.new(0, 0.5, -12), RGB(205, 72, 92))
	for _, sx in ipairs({ -1, 1 }) do
		for k = 0, 6 do
			js("LowerTooth", V(sx * 4.9, 0.2, -6 - k * 2.7), V(0, 1, 0), 1, 1.6, IVORY)
		end
		js("LowerFang", V(sx * 4.4, 0.2, -24.2), V(0, 1, 0.1), 1.6, 3.6, IVORY)
	end
	for k = 0, 3 do
		js("Beard", V(0, -3.6, -6 - k * 4.5), V(0, -1, 0.55), 3, 6.5 - k * 0.8, FIN_T, "S")
	end

	-- bığlar: uzun, dalğalanan (hər kadr yenidən qurulur)
	local whiskers = {}
	for _, sx in ipairs({ -1, 1 }) do
		local wh = { start = V(sx * 6.4, -1.2, -29.5), dir = V(sx * 0.85, -0.2, 0.5).Unit, len = 4.4, sx = sx, segs = {} }
		for j = 1, 15 do
			local th = 1.5 - j * 0.075
			table.insert(wh.segs, newPart(model, "Whisker", V(wh.len + th * 0.5, th, th), headCF, GOLD_L, with(NOSH, CYL)))
		end
		table.insert(whiskers, wh)
	end

	-- BulkMoveTo siyahısı (sabit sıra)
	local list, cfs = {}, {}
	for _, p in ipairs(bodyParts) do table.insert(list, p) end
	for _, p in ipairs(headParts) do table.insert(list, p) end
	for _, p in ipairs(jawParts) do table.insert(list, p) end
	for _, wh in ipairs(whiskers) do
		for _, p in ipairs(wh.segs) do table.insert(list, p) end
	end

	local baseT = {}
	for _, d in ipairs(model:GetDescendants()) do
		if d:IsA("BasePart") then
			baseT[d] = d.Transparency
		end
	end

	local self = { model = model, jaw = 0.05, headExtra = CFrame.identity, headNow = headCF, alpha = 0 }
	local wave = {}

	function self.Update(t: number)
		for i = 1, n - 1 do
			local s = (i - 1) / (n - 1)
			local amp = 0.5 + 2.2 * s
			wave[i] = segUp[i] * (math.sin(t * 0.9 - i * 0.32) * amp) + segRight[i] * (math.cos(t * 0.7 - i * 0.27) * amp * 0.6)
		end
		local k = 0
		for idx = 1, #bodyParts do
			k += 1
			cfs[k] = bodyRest[idx] + wave[bodySeg[idx]]
		end
		local hcf = headCF * CFrame.new(0, math.sin(t * 0.6) * 1.4, 0) * A(math.sin(t * 0.45) * 0.03, math.sin(t * 0.33) * 0.05, 0) * self.headExtra
		self.headNow = hcf
		for i = 1, #headParts do
			k += 1
			cfs[k] = hcf * headLocal[i]
		end
		local jcf = hcf * HINGE * A(-self.jaw, 0, 0)
		for i = 1, #jawParts do
			k += 1
			cfs[k] = jcf * jawLocal[i]
		end
		for _, wh in ipairs(whiskers) do
			local prev = hcf * wh.start
			local nseg = #wh.segs
			for j = 1, nseg do
				local f = j / nseg
				local ldir = (wh.dir + V(0, -0.03 * j + math.sin(t * 1.7 - j * 0.5) * 0.35 * (0.2 + f), 0.06 * j + math.cos(t * 1.2 - j * 0.45) * 0.25 * f)).Unit
				local nxt = prev + hcf:VectorToWorldSpace(ldir) * wh.len
				k += 1
				cfs[k] = rodCF(prev, nxt)
				prev = nxt
			end
		end
		workspace:BulkMoveTo(list, cfs, Enum.BulkMoveMode.FireCFrameChanged)
	end

	-- gözlərin parlaması (0..1)
	function self.SetEyes(kk: number)
		for _, e in ipairs(eyes) do
			e.Color = EYE:Lerp(RGB(255, 225, 205), kk * 0.6)
		end
		for _, l in ipairs(eyeLights) do
			l.Brightness = 3 + 10 * kk
			l.Range = 40 + 30 * kk
		end
	end

	-- bütöv şəffaflıq (0 = görünür, 1 = yox)
	function self.SetAlpha(a: number)
		self.alpha = a
		for p, t0 in pairs(baseT) do
			if p.Parent then
				p.Transparency = math.max(t0, a)
			end
		end
		local on = a < 0.95
		for _, d in ipairs(model:GetDescendants()) do
			if d:IsA("Light") or d:IsA("Fire") then
				(d :: any).Enabled = on
			elseif d:IsA("ParticleEmitter") then
				d.Enabled = on
			end
		end
	end

	function self.MouthPos(): Vector3
		return (self.headNow * HINGE * A(-self.jaw, 0, 0) * CFrame.new(0, 2, -24)).Position
	end

	function self.Sparkle(count: number)
		for _, e in ipairs(emitters) do
			e:Emit(count)
		end
	end

	return self
end

return M
