-- ModuleScript: ReplicatedStorage/Shared/CalamityModels
-- "Zamasu's Wish" cutscene modelləri (ZamasuWishCutscene.client.lua lokal qurur; hamısı anchored, toqquşmasız).
--   CalamityModels.Zamasu(cf, scale)    -> Model  (FighterRig v2 skeleti: hər hissənin "Bone" atributu var)
--   CalamityModels.GokuBlack(cf, scale) -> Model  (eyni skelet; boss döyüşündə də istifadə oluna bilər)
--   CalamityModels.FarmShenron(place, scale, parent) -> eyni dragon obyekti: yaşıl, kiçik Shenron (HouseShenron.client.lua)
--   CalamityModels.Poser(model)         -> { Apply(pose, base?) }  Rig.Solve + BulkMoveTo ilə pozalama
--   CalamityModels.SuperShenron(origin, target) -> dragon { model, Update(t), jaw, headExtra, headNow, SetEyes(k), SetAlpha(a), MouthPos(), Sparkle(n) }
-- Modellər "KFF_Fighter" tag-ı ALMIR (FighterIdle onlara toxunmur).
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

function M.Zamasu(cf: CFrame, scale: number?): Model
	return place(humanoid(ZAMASU), cf, scale)
end

function M.GokuBlack(cf: CFrame, scale: number?): Model
	return place(humanoid(GOKU_BLACK), cf, scale)
end

-- Super Saiyan Rose (Phase 2): eyni bədən, çəhrayı (Rose) saç və qaşlar, boz-çəhrayı gözlər, saç 1.25x hündür
local GOKU_ROSE = table.clone(GOKU_BLACK)
GOKU_ROSE.name = "GokuBlackRose"
GOKU_ROSE.hair = RGB(255, 115, 190)
GOKU_ROSE.brow = RGB(255, 140, 205)
GOKU_ROSE.iris = RGB(150, 120, 150);
(GOKU_ROSE :: any).hairScale = 1.25

function M.GokuBlackRose(cf: CFrame, scale: number?): Model
	return place(humanoid(GOKU_ROSE), cf, scale)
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
function M.Poser(model: Model)
	local cap = Rig.Capture(model)
	if not cap then
		return nil
	end
	local frames = {}
	local self = { base = cap.base }
	function self.Apply(pose, base: CFrame?)
		if base then
			cap.base = base
		end
		Rig.Frames(cap, Rig.Solve(pose), frames)
		workspace:BulkMoveTo(cap.parts, frames, Enum.BulkMoveMode.FireCFrameChanged)
	end
	return self
end

---------------------------------------------------------------- Super Shenron
-- Nəhəng qızılı əjdaha: arenanın üstündə zaman yarığının ətrafında qıvrılır (spiral bədən), başı qurbangaha
-- (target) doğru enir. Bədən hər kadr dalğalanır, bığlar yellənir, çənə danışanda açılır.
-- opts (istəyə bağlı): name, colors (GOLD/GOLD_D/GOLD_L/BELLY/BELLY_D/FIN/FIN_T/HORN), points (baş -> quyruq yolu), headCF,
-- limbs { ön, arxa seqment }, noFire, place + scale (bütün model 0,0,0 ətrafında qurulur, sonra kiçildilib place-ə qoyulur;
-- onda headNow / MouthPos hələ kiçildilməmiş koordinatdadır).
function M.SuperShenron(origin: CFrame, target: Vector3, opts: { [string]: any }?)
	local o: { [string]: any } = opts or {}
	local pal = o.colors or {}
	local model = Instance.new("Model")
	model.Name = o.name or "SuperShenron"

	local GOLD, GOLD_D, GOLD_L = pal.GOLD or RGB(238, 176, 40), pal.GOLD_D or RGB(196, 128, 26), pal.GOLD_L or RGB(255, 218, 110)
	local BELLY, BELLY_D = pal.BELLY or RGB(252, 230, 168), pal.BELLY_D or RGB(228, 194, 124)
	local FIN, FIN_T = pal.FIN or RGB(212, 52, 30), pal.FIN_T or RGB(255, 132, 36)
	local IVORY = RGB(246, 236, 206)
	local HORN = pal.HORN or IVORY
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
	local headCF: CFrame = o.headCF or CFrame.lookAt(headPos, target)
	local function helix(u: number): Vector3
		local ang = PI / 2 + u * 4.6 * PI
		local r = 125 - 45 * u
		return (origin * CFrame.new(math.cos(ang) * r, 100 + 230 * u, math.sin(ang) * r)).Position
	end
	local pts: { Vector3 } = o.points or {}
	if not o.points then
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
	end
	local n = #pts
	local function dia(i: number): number
		local s = (i - 1) / (n - 1)
		if s < 0.15 then
			return 14 + s / 0.15 * 5
		end
		return math.max(2.6, 19 * (1 - (s - 0.15) / 0.85) ^ 0.7)
	end

	-- hazır yol dik döngələrdən keçir: orada lookAt-ın "yuxarı"sı qəfil çevrilir, ona görə qonşu seqmentlərlə ortalanır
	local function segFrame(i: number): CFrame
		local x, y = pts[i], pts[i + 1]
		local mid = (x + y) / 2
		if not o.points then return CFrame.lookAt(mid, y) end
		local up = V(0, 0, 0)
		for j = math.max(1, i - 3), math.min(n - 1, i + 3) do
			up += CFrame.lookAt(pts[j], pts[j + 1]).UpVector * (4 - math.abs(j - i))
		end
		local look = (y - x).Unit
		local right = look:Cross(up)
		if right.Magnitude < 0.05 then return CFrame.lookAt(mid, y) end
		right = right.Unit
		return CFrame.fromMatrix(mid, right, right:Cross(look))
	end

	local segUp, segRight = {}, {}
	local emitters = {}
	for i = 1, n - 1 do
		local a, b = pts[i], pts[i + 1]
		local L = (b - a).Magnitude
		local mid = (a + b) / 2
		local mf = segFrame(i)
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
		limb(o.limbs and o.limbs[1] or 13, sx, true)
		limb(o.limbs and o.limbs[2] or 34, sx, false)
	end

	-- quyruq ucu: alov kimi narıncı tük
	do
		local tdir = (pts[n] - pts[n - 1]).Unit
		local rng = Random.new(7)
		local fr = CFrame.lookAt(pts[n], pts[n] + tdir)
		for k = 1, 8 do
			local ang = k / 8 * PI * 2
			local dir = (tdir + (fr.RightVector * math.cos(ang) + fr.UpVector * math.sin(ang)) * rng:NextNumber(0.4, 0.8)).Unit
			bspike("TailFlame", pts[n], dir, 3.6, rng:NextNumber(9, 15), k % 2 == 0 and FIN_T or FIN, nil, nil, n - 1, if o.noFire then nil else NEON)
		end
		if not o.noFire then
			local holder = bp("TailFire", V(2, 2, 2), CFrame.new(pts[n] + tdir * 3), GOLD, { Transparency = 1 }, n - 1)
			local fire = Instance.new("Fire")
			fire.Color = FIN_T
			fire.SecondaryColor = GOLD_L
			fire.Size = 12
			fire.Heat = 12
			fire.Parent = holder
		end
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
			hrod("Horn", pos, nxt, th, k % 2 == 0 and HORN or HORN:Lerp(GOLD_D, 0.25))
			hp("HornJoint", V(th, th, th), CFrame.new(nxt), HORN, BALL)
			pos = nxt
			dir = (dir + V(0, -0.1, 0.25)).Unit
		end
		hs("HornTip", pos, dir, 1.3, 5, HORN)
		local p2, d2 = V(sx * 7.5, 6.5, 8), V(sx * 0.9, 0.35, 0.45).Unit
		for k = 0, 2 do
			local nx = p2 + d2 * 4.2
			hrod("HornBranch", p2, nx, 2.2 - k * 0.5, HORN)
			p2 = nx
			d2 = (d2 + V(0, 0.1, 0.3)).Unit
		end
		hs("HornBranchTip", p2, d2, 1, 3.4, HORN)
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

	-- kiçik nüsxə: ölçülər, işıqlar və hissəciklər burada, mövqelər Update-də kiçildilir
	local place: CFrame?, scale: number = o.place, o.scale or 1
	if place then
		for _, d in ipairs(model:GetDescendants()) do
			if d:IsA("BasePart") then
				d.Size *= scale
			elseif d:IsA("PointLight") then
				d.Range *= scale
			elseif d:IsA("ParticleEmitter") then
				d.Size = NumberSequence.new({ NumberSequenceKeypoint.new(0, 2.2 * scale), NumberSequenceKeypoint.new(1, 0) })
				d.Speed = NumberRange.new(2 * scale, 6 * scale)
				d.Rate = 3
			end
		end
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
		if place then
			for i = 1, k do
				local c = cfs[i]
				cfs[i] = place * (c.Rotation + c.Position * scale)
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

---------------------------------------------------------------- Farm Shenron
-- Bazadakı evin arxasında qıvrılan klassik yaşıl Shenron. place: evin arxasındakı yer səviyyəsi, +Z = baxan tərəf.
-- Yol stud ilə yazılıb (baş -> quyruq), Catmull-Rom ilə hamarlanır.
local FARM_PATH = {
	V(9, 29, 1), V(13, 31, -3), V(18, 28, -6), V(19, 21, -8), V(12, 15, -10), V(2, 15, -11),
	V(-8, 19, -10), V(-16, 18, -8), V(-20, 11, -6), V(-25, 8, -5), V(-31, 12, -5), V(-33, 18, -6),
}
local FARM_UNIT = 0.22 -- yol bu miqyas üçün yazılıb; scale dəyişəndə yol da onunla böyüyür
local FARM_COLORS = {
	GOLD = RGB(58, 158, 74), GOLD_D = RGB(34, 112, 56), GOLD_L = RGB(112, 200, 104),
	BELLY = RGB(246, 226, 150), BELLY_D = RGB(222, 192, 112),
	FIN = RGB(24, 92, 52), FIN_T = RGB(46, 128, 66), HORN = RGB(186, 142, 92),
}

function M.FarmShenron(place: CFrame, scale: number?, parent: Instance)
	local s = scale or FARM_UNIT
	local P = FARM_PATH
	local pts = {}
	for i = 1, #P - 1 do
		local a, b, c, d = P[math.max(1, i - 1)], P[i], P[i + 1], P[math.min(#P, i + 2)]
		for k = 0, 2 do
			local t = k / 3
			local q = (b * 2 + (c - a) * t + (a * 2 - b * 5 + c * 4 - d) * t ^ 2 + (b * 3 - a - c * 3 + d) * t ^ 3) / 2
			table.insert(pts, q / FARM_UNIT)
		end
	end
	table.insert(pts, P[#P] / FARM_UNIT)
	-- baş boynun ucundan qabağa: həyətə, bir az aşağı və mərkəzə baxır
	local dir = V(-0.42, -0.3, 1).Unit
	local headPos = pts[1] + dir * 9
	local dragon = M.SuperShenron(CFrame.identity, V(0, 0, 0), {
		name = "FarmShenron", colors = FARM_COLORS, points = pts, headCF = CFrame.lookAt(headPos, headPos + dir),
		limbs = { 6, 21 }, noFire = true, place = place, scale = s,
	})
	-- BulkMoveTo yalnız Workspace-dəki hissələr üçündür: əvvəl parent, sonra ilk Update
	dragon.model.Parent = parent
	dragon.Update(0)
	return dragon
end

return M
