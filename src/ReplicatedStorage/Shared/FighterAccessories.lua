-- ModuleScript: ReplicatedStorage/Shared/FighterAccessories
-- Signature accessories per fighter id (lore looks): built from parts on the FighterRig bones.
-- FighterBuilder calls Accessories.Apply(model, fighterId, { body, skin, trim, aura, hasWeapon }).
-- Model space: feet at y=0, front = -Z, head centre (0, 5.9, 0).
local Acc = {}

local V = Vector3.new
local A = CFrame.Angles
local RGB = Color3.fromRGB
local HC = V(0, 5.9, 0)

-- id -> list of kinds (see BUILD below)
Acc.ById = {
	MonkRin = { "Cape" },                     -- Mr. Satan
	SproutGrunt = { "Shell" },                -- Master Roshi
	RakkusRaider = { "BackSword" },           -- Yajirobe
	PrinceVexar = { "Armor" }, ZarkonFirst = { "Armor" }, UnitNineteen = { "Armor" }, UnitTwenty = { "Armor" },
	ShellSageMax = { "Armor" }, CrimsonKairo = { "Armor" }, MoonbeastVexar = { "Armor" }, AscendedKairo = { "Armor" },
	RukkoHeavy = { "Armor", "Tail", "Scouter" }, -- Raditz
	GlimFreezer = { "Armor", "Tail", "Scouter" }, -- Nappa
	UnitEighteen = { "Armor", "Tail", "Scouter" }, -- Vegeta (Saiyan Saga)
	RivenBlade = { "Armor", "Scouter", "Headband" }, -- Bardock
	AscendedVexar = { "Cape" },               -- Nail
	ZarkonFinal = { "Cape" },                 -- Piccolo
	AzureKairex = { "Cape" },                 -- Orange Piccolo
	HiddenKid = { "BackSword" },              -- Future Trunks
	AscendedIIIKairo = { "Scarf" },           -- Android 17
	CorruptVexar = { "Armor" },               -- Android 16
	PerfectHexis = { "Tail" },                -- Frieza
	SuperBubbo = { "Armor" },                 -- Super Vegeta
	Kairex = { "Armor" },                     -- Majin Vegeta
	Vexkai = { "Wings" },                     -- Perfect Cell
	GoldenZarkon = { "Cape" },                -- Super Buu
	ToppGuard = { "Cape" },                   -- Dabura
	AzureVexar = { "GodRing", "Halo" },       -- Fused Zamasu
	JanembaDivine = { "Cape" },
	AzureVexkai = { "Cape" },                 -- Beast Gohan
	BeastKael = { "GodRing" },                -- Ultra Ego Vegeta
	EgoVexar = { "GodRing", "Tail" },         -- Black Frieza
	OzarPrime = { "GodRing" },                -- MUI Goku
	VoidZarkon = { "GodRing", "Halo" },       -- Beerus / Zeno
	-- Fusion (FusionConfig)
	BrakkBerserker = { "FusionVest" },        -- SSB Gogeta
	KidBubbo = { "FusionVest" },              -- Gotenks
	SuperGogeta = { "FusionVest" },
	SilverSignKairo = { "Potara", "Gloves" }, -- SSB Vegito
	SuperVegito = { "Potara", "Gloves" },
	PiccoloNail = { "SplitGi", "Turban", "Cape" },
	Tiencha = { "SplitGi", "ThirdEye", "Scar" },
	Gokule = { "SplitGi", "Mustache", "ChampBelt", "Cape" },
}

local function part(m: Model, bone: string, name: string, size: Vector3, cf: CFrame, color: Color3, props: { [string]: any }?, class: string?)
	local p = Instance.new(class or "Part") :: BasePart
	p.Name = "Acc_" .. name
	p.Size = size
	p.CFrame = cf
	p.Color = color
	p.Anchored = true
	p.CanCollide = false
	p.CanTouch = false
	p.CanQuery = false
	p.CastShadow = false
	p.Material = Enum.Material.SmoothPlastic
	p.TopSurface = Enum.SurfaceType.Smooth
	p.BottomSurface = Enum.SurfaceType.Smooth
	for k, v in pairs(props or {}) do (p :: any)[k] = v end
	p:SetAttribute("Bone", bone)
	p.Parent = m
	return p
end

local BALL = { Shape = Enum.PartType.Ball }
local CYL = { Shape = Enum.PartType.Cylinder }
local NEON = { Material = Enum.Material.Neon }
local FAB = { Material = Enum.Material.Fabric }
local VERT = A(0, 0, math.pi / 2) -- cylinder axis X -> Y

-- ring of small balls (no hollow cylinder part in Roblox)
local function ballRing(m: Model, bone: string, name: string, center: CFrame, radius: number, n: number, d: number, color: Color3)
	for i = 1, n do
		local a = (i / n) * math.pi * 2
		part(m, bone, name, V(d, d, d), center * CFrame.new(math.cos(a) * radius, math.sin(a) * radius, 0), color, { Shape = Enum.PartType.Ball, Material = Enum.Material.Neon })
	end
end

local BUILD = {}

function BUILD.Cape(m, c)
	local col = c.capeColor or RGB(245, 245, 245)
	part(m, "Chest", "CapeCollar", V(2.5, 0.35, 1.3), CFrame.new(0, 5.05, 0.05), col, FAB)
	part(m, "Chest", "Cape", V(2.3, 4.1, 0.14), CFrame.new(0, 3.05, 0.78) * A(0.1, 0, 0), col, FAB)
	part(m, "Chest", "CapeHem", V(2.4, 0.2, 0.16), CFrame.new(0, 1.05, 0.98) * A(0.1, 0, 0), col:Lerp(RGB(0, 0, 0), 0.15), FAB)
end

function BUILD.Shell(m, _c)
	part(m, "Chest", "Shell", V(2.1, 2.1, 2.1), CFrame.new(0, 4.15, 1.0), RGB(70, 140, 70), BALL)
	part(m, "Chest", "ShellRim", V(0.25, 2.3, 2.3), CFrame.new(0, 4.15, 0.62) * A(0, math.pi / 2, 0), RGB(220, 200, 120), CYL)
	for _, sx in ipairs({ -1, 1 }) do
		part(m, "Chest", "ShellStrap", V(0.22, 1.6, 0.12), CFrame.new(0.55 * sx, 4.5, -0.6) * A(0, 0, 0.25 * sx), RGB(150, 110, 60), FAB)
	end
end

function BUILD.Armor(m, c)
	local plate = c.armorColor or RGB(235, 235, 240)
	local pad = c.padColor or RGB(205, 170, 70)
	part(m, "Chest", "ArmorPlate", V(2.4, 1.45, 1.26), CFrame.new(0, 4.48, 0), plate)
	part(m, "Chest", "ArmorBelly", V(1.85, 0.45, 1.08), CFrame.new(0, 3.62, 0), pad)
	for _, sx in ipairs({ -1, 1 }) do
		part(m, "Chest", "ArmorPad", V(1.05, 0.28, 1.3), CFrame.new(1.25 * sx, 5.2, 0) * A(0, 0, -0.4 * sx), pad)
		part(m, "Chest", "ArmorPadTip", V(0.3, 0.24, 1.24), CFrame.new(1.72 * sx, 4.95, 0) * A(0, 0, -0.9 * sx), pad:Lerp(RGB(0, 0, 0), 0.15))
	end
end

function BUILD.Tail(m, c)
	local col = c.tailColor or RGB(115, 72, 40)
	-- curls down and out behind the hips
	local segs = {
		{ V(0, 2.85, 0.6), 0.5, 0.0 }, { V(0, 2.35, 0.95), 0.46, 0.6 }, { V(0.15, 1.75, 1.15), 0.42, 0.25 },
		{ V(0.4, 1.2, 1.05), 0.38, -0.5 }, { V(0.62, 0.85, 0.75), 0.34, -1.1 },
	}
	for i, s in ipairs(segs) do
		part(m, "Pelvis", "Tail" .. i, V(0.72, s[2], s[2]), CFrame.new(s[1]) * VERT * A(s[3], 0, 0), col, CYL)
	end
	part(m, "Pelvis", "TailTip", V(0.4, 0.4, 0.4), CFrame.new(0.72, 0.6, 0.55), col, BALL)
end

function BUILD.Scouter(m, _c)
	part(m, "Head", "ScouterEar", V(0.22, 0.5, 0.5), CFrame.new(HC + V(-0.72, -0.02, 0.02)), RGB(230, 230, 230))
	part(m, "Head", "ScouterArm", V(0.08, 0.1, 0.62), CFrame.new(HC + V(-0.66, 0.05, -0.38)), RGB(210, 210, 210))
	part(m, "Head", "ScouterLens", V(0.36, 0.28, 0.04), CFrame.new(HC + V(-0.38, 0.03, -0.74)) * A(0, 0.35, 0), RGB(80, 255, 120), { Material = Enum.Material.Neon, Transparency = 0.35 })
end

function BUILD.Headband(m, _c)
	local red = RGB(200, 30, 40)
	part(m, "Head", "Headband", V(0.2, 1.44, 1.44), CFrame.new(HC + V(0, 0.22, 0)) * VERT, red, { Shape = Enum.PartType.Cylinder, Material = Enum.Material.Fabric })
	part(m, "Head", "HeadbandTail", V(0.16, 0.85, 0.06), CFrame.new(HC + V(0.12, -0.25, 0.74)) * A(0.25, 0, 0.18), red, FAB)
	part(m, "Head", "HeadbandTail", V(0.16, 0.7, 0.06), CFrame.new(HC + V(-0.1, -0.2, 0.74)) * A(0.25, 0, -0.22), red, FAB)
end

function BUILD.Halo(m, c)
	ballRing(m, "Head", "Halo", CFrame.new(HC + V(0, 1.3, 0.1)) * A(math.pi / 2, 0, 0), 0.62, 12, 0.2, c.haloColor or RGB(255, 235, 130))
end

function BUILD.GodRing(m, c)
	ballRing(m, "Chest", "GodRing", CFrame.new(0, 5.0, 1.25), 1.75, 16, 0.26, c.aura or RGB(180, 120, 255))
end

function BUILD.Wings(m, _c)
	local col = RGB(40, 70, 40)
	for _, sx in ipairs({ -1, 1 }) do
		part(m, "Chest", "Wing", V(0.12, 2.6, 1.0), CFrame.new(0.75 * sx, 4.3, 0.85) * A(0, 0.35 * sx, 0.25 * sx), col, nil, "WedgePart")
	end
end

function BUILD.BackSword(m, c)
	if c.hasWeapon then return end
	local cf = CFrame.new(0, 4.6, 0.78) * A(0, 0, 0.62)
	part(m, "Chest", "SwordBlade", V(0.12, 3.1, 0.38), cf * CFrame.new(0, -0.35, 0), RGB(215, 220, 230), { Material = Enum.Material.Metal })
	part(m, "Chest", "SwordGuard", V(0.2, 0.16, 0.8), cf * CFrame.new(0, 1.25, 0), RGB(200, 170, 70), { Material = Enum.Material.Metal })
	part(m, "Chest", "SwordHilt", V(0.18, 0.7, 0.2), cf * CFrame.new(0, 1.68, 0), RGB(70, 50, 40), FAB)
end

function BUILD.Scarf(m, _c)
	local col = RGB(240, 140, 40)
	part(m, "Chest", "Scarf", V(0.42, 1.05, 1.05), CFrame.new(0, 5.12, 0) * VERT, col, { Shape = Enum.PartType.Cylinder, Material = Enum.Material.Fabric })
	part(m, "Chest", "ScarfTail", V(0.32, 1.2, 0.08), CFrame.new(0.38, 4.5, 0.6) * A(0.2, 0, 0.1), col, FAB)
end

-- Fusion görünüşləri ---------------------------------------------------------
local function remove(m: Model, names: { string })
	for _, c in ipairs(m:GetChildren()) do
		if table.find(names, c.Name) then c:Destroy() end
	end
end

-- Metamoran yeleği: açıq sinə, yastıqlı çiyinlər və kənarlar
function BUILD.FusionVest(m, c)
	local col = c.vest or RGB(240, 120, 40)
	remove(m, { "Undershirt", "Lapel", "Emblem", "EmblemMark" })
	part(m, "Chest", "VestSkin", V(0.8, 1.5, 0.08), CFrame.new(0, 4.4, -0.57), c.skin)
	part(m, "Chest", "VestAbs", V(0.6, 0.7, 0.08), CFrame.new(0, 3.5, -0.48), c.skin)
	part(m, "Chest", "VestLine", V(0.05, 1.3, 0.03), CFrame.new(0, 4.35, -0.62), c.skin:Lerp(RGB(0, 0, 0), 0.25))
	part(m, "Chest", "VestCollar", V(1.5, 0.34, 0.5), CFrame.new(0, 5.12, 0.42), col, FAB)
	for _, sx in ipairs({ -1, 1 }) do
		part(m, "Chest", "VestEdge", V(0.3, 1.75, 0.18), CFrame.new(0.52 * sx, 4.35, -0.58) * A(0, 0, 0.1 * sx), col, FAB)
		part(m, "Chest", "VestPad", V(1.05, 0.42, 1.36), CFrame.new(1.05 * sx, 5.18, 0) * A(0, 0, -0.3 * sx), col, FAB)
		part(m, "Chest", "VestPadEnd", V(1.3, 0.46, 0.46), CFrame.new(1.55 * sx, 5.0, 0) * A(0, math.pi / 2, 0), col, { Shape = Enum.PartType.Cylinder, Material = Enum.Material.Fabric })
	end
end

-- Potara sırğaları
function BUILD.Potara(m, _c)
	for _, sx in ipairs({ -1, 1 }) do
		part(m, "Head", "PotaraStud", V(0.12, 0.16, 0.12), CFrame.new(HC + V(0.76 * sx, -0.26, 0.02)), RGB(255, 215, 90), { Material = Enum.Material.Metal })
		part(m, "Head", "PotaraOrb", V(0.28, 0.28, 0.28), CFrame.new(HC + V(0.78 * sx, -0.47, 0.02)), RGB(255, 190, 50), { Shape = Enum.PartType.Ball, Material = Enum.Material.Neon })
	end
end

-- ağ əlcəklər (dirsəyə yaxın)
function BUILD.Gloves(m, _c)
	for _, p in ipairs(m:GetChildren()) do
		if p:IsA("BasePart") and (p.Name == "Hand" or p.Name == "Thumb" or p.Name == "Knuckles" or p.Name == "Wristband") then p.Color = RGB(245, 245, 250) end
	end
	for _, sx in ipairs({ -1, 1 }) do
		part(m, sx > 0 and "LArmR" or "LArmL", "Glove", V(0.82, 0.42, 0.82), CFrame.new(1.33 * sx, 3.05, 0), RGB(245, 245, 250), FAB)
	end
end

-- bədənin sağ yarısı ikinci valideynin paltarında
function BUILD.SplitGi(m, c)
	local s = c.split
	if not s then return end
	for _, p in ipairs(m:GetChildren()) do
		if p:IsA("BasePart") and p.Position.X > 0.2 then
			if p.Name == "Shoulder" then p.Color = s[1] elseif p.Name == "Thigh" or p.Name == "Shin" then p.Color = s[2] end
		end
	end
	part(m, "Chest", "SplitTorso", V(1.16, 1.36, 1.2), CFrame.new(0.58, 4.5, 0), s[1], FAB)
	part(m, "Chest", "SplitBelly", V(0.88, 0.82, 1.0), CFrame.new(0.44, 3.55, 0), s[1], FAB)
	part(m, "Pelvis", "SplitHip", V(1.02, 0.62, 1.1), CFrame.new(0.51, 2.72, 0), s[2], FAB)
end

-- Piccolo-nun ağ çalması (antenalar altında qalır)
function BUILD.Turban(m, _c)
	remove(m, { "Antenna", "AntennaTip" })
	part(m, "Head", "TurbanBand", V(0.5, 1.62, 1.62), CFrame.new(HC + V(0, 0.45, 0.03)) * VERT, RGB(242, 242, 246), { Shape = Enum.PartType.Cylinder, Material = Enum.Material.Fabric })
	part(m, "Head", "TurbanTop", V(1.3, 1.3, 1.3), CFrame.new(HC + V(0, 0.72, 0.05)), RGB(110, 60, 160), { Shape = Enum.PartType.Ball, Material = Enum.Material.Fabric })
end

function BUILD.ThirdEye(m, _c)
	part(m, "Head", "ThirdEye", V(0.2, 0.3, 0.08), CFrame.new(HC + V(0, 0.36, -0.6)) * A(0.35, 0, 0), RGB(250, 250, 250))
	part(m, "Head", "ThirdIris", V(0.1, 0.16, 0.05), CFrame.new(HC + V(0, 0.36, -0.645)) * A(0.35, 0, 0), RGB(25, 22, 28))
end

function BUILD.Scar(m, _c)
	for _, r in ipairs({ 0.75, -0.75 }) do
		part(m, "Head", "Scar", V(0.05, 0.28, 0.04), CFrame.new(HC + V(0.4, -0.24, -0.57)) * A(0, -0.6, 0) * A(0, 0, r), RGB(170, 95, 80))
	end
	part(m, "Head", "Scar", V(0.05, 0.36, 0.04), CFrame.new(HC + V(-0.33, 0.02, -0.67)) * A(0, 0.5, 0), RGB(170, 95, 80))
end

-- Mr. Satan: bığ + saqqal, çempion kəməri
function BUILD.Mustache(m, _c)
	local col = RGB(35, 26, 24)
	for _, sx in ipairs({ -1, 1 }) do
		part(m, "Head", "Mustache", V(0.34, 0.13, 0.12), CFrame.new(HC + V(0.17 * sx, -0.27, -0.66)) * A(0, -0.2 * sx, -0.35 * sx), col)
		part(m, "Head", "Sideburn", V(0.1, 0.55, 0.3), CFrame.new(HC + V(0.63 * sx, -0.25, -0.2)), col)
	end
	part(m, "Head", "Beard", V(0.42, 0.26, 0.2), CFrame.new(HC + V(0, -0.6, -0.5)), col)
end

function BUILD.ChampBelt(m, _c)
	remove(m, { "BeltKnot", "BeltTail" })
	local gold = { Material = Enum.Material.Metal }
	part(m, "Pelvis", "BeltPlate", V(0.14, 0.95, 0.95), CFrame.new(0, 3.12, -0.64) * A(0, math.pi / 2, 0), RGB(240, 190, 60), { Shape = Enum.PartType.Cylinder, Material = Enum.Material.Metal })
	part(m, "Pelvis", "BeltGem", V(0.36, 0.36, 0.2), CFrame.new(0, 3.12, -0.72), RGB(220, 40, 50), NEON)
	for _, sx in ipairs({ -1, 1 }) do
		part(m, "Pelvis", "BeltSide", V(0.42, 0.4, 0.12), CFrame.new(0.72 * sx, 3.12, -0.6), RGB(240, 190, 60), gold)
	end
end

function Acc.Apply(m: Model, id: string, c: { [string]: any })
	local list = Acc.ById[id]
	if not list then return end
	for _, kind in ipairs(list) do
		local fn = BUILD[kind]
		if fn then pcall(fn, m, c) end
	end
end

-- Rarity presence: scale and ground ring per rarity order (Common=1 ... Secret=8)
Acc.RarityScale = { [5] = 1.05, [6] = 1.1, [7] = 1.15, [8] = 1.22 }
Acc.RingFrom = 3 -- Rare and above get a glow ring

return Acc
