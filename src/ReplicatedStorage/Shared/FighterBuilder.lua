-- Kapsul döyüşçü modeli (GameServer refreshSlot bunu çağırır). Görünüş GameConfig.FighterById[id]-dən:
-- body, hair, hairStyle ("Spikes" "Upswept" "Long" "Short" "Mohawk" "Bald" "Visor" "Antenna" "Horns" "Ears"), aura.
-- FighterBuilder.Build(id, level, cframe, variant) -> Model? (ayaqlar cframe nöqtəsində, irəli = LookVector)
-- Model "KFF_Fighter" tag-ı alır (FighterIdle client skripti sümüklərlə animasiya edir). Bütün hissələr anchored.
local CollectionService = game:GetService("CollectionService")
local Config = require(script.Parent:WaitForChild("GameConfig"))
local RankConfig = require(script.Parent:WaitForChild("RankConfig"))
local RankFX = require(script.Parent:WaitForChild("RankFX"))
local Rig = require(script.Parent:WaitForChild("FighterRig"))
local Zenkai = require(script.Parent:WaitForChild("ZenkaiConfig"))
local WeaponConfig = require(script.Parent:WaitForChild("WeaponConfig"))
local TraitConfig = require(script.Parent:WaitForChild("TraitConfig"))
local WeaponModels = require(script.Parent:WaitForChild("WeaponModels"))
local Accessories = require(script.Parent:WaitForChild("FighterAccessories"))
local FusionDesigns = require(script.Parent:WaitForChild("FusionDesigns"))
local MajinConfig = require(script.Parent:WaitForChild("MajinConfig"))

local FighterBuilder = {}
local V = Vector3.new
local FAB = { Material = Enum.Material.Fabric }

local RGB = Color3.fromRGB
local SKIN = RGB(240, 200, 160)
local DARK = RGB(30, 30, 36)
local DEFAULT_HAIR = RGB(30, 25, 25)
local ROOT_Y = 2.8
local NONHUMAN = { Horns = true, Antenna = true, Ears = true } -- baş da bədən rəngində olur

local function newPart(model: Model, name: string, size: Vector3, cf: CFrame, color: Color3, props: { [string]: any }?, class: string?)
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
	p.Parent = model
	return p
end

function FighterBuilder.Build(id: string, level: number?, cframe: CFrame?, variant: string?, rank: string?, zk: number?, weapon: string?, auraPower: number?, trait: string?, evo: { kiId: string?, kiMult: number?, evoP: number? }?): Model?
	local f = Config.FighterById[id]
	if not f then
		warn("[FighterBuilder] unknown fighter " .. tostring(id))
		return nil
	end
	local v = variant and Config.VariantById and Config.VariantById[variant] or nil
	local tint = (v and v.id ~= "Normal") and v.color or nil
	local function T(c: Color3): Color3
		return tint and c:Lerp(tint, 0.35) or c
	end

	local style = f.hairStyle or "Short"
	local body = T(f.body)
	-- ixtiyari görünüş sahələri (GameConfig Looks): pants = alt paltar, skin = dəri, trim = kəmər/bilərzik
	local pants = T(f.pants or f.body:Lerp(DARK, 0.45))
	local hairC = T(f.hair or DEFAULT_HAIR)
	local skin = T(f.skin or (NONHUMAN[style] and f.body or SKIN))
	local accent = f.aura and T(f.aura) or DARK

	local m = Instance.new("Model")
	m.Name = f.name or id
	m:SetAttribute("FighterId", id)

	local function at(x: number, y: number, z: number): CFrame
		return CFrame.new(x, y, z)
	end

	-- Rig v2: hər hissənin "Bone" atributu var (FighterRig / FighterIdle animasiya edir)
	local trim = T(f.trim or (f.aura and f.aura:Lerp(DARK, 0.35) or RGB(45, 70, 150)))
	local bootC = T(RGB(38, 42, 62))
	local lapel = body:Lerp(DARK, 0.3)
	local browC = (style == "Bald" or NONHUMAN[style]) and skin:Lerp(DARK, 0.55) or hairC
	m:SetAttribute("Rig", Rig.Version)
	m:SetAttribute("KiColor", f.aura and T(f.aura) or RGB(120, 200, 255))

	local bone = "Pelvis"
	local function P(name: string, size: Vector3, cf: CFrame, color: Color3, props: { [string]: any }?, class: string?)
		local p = newPart(m, name, size, cf, color, props, class)
		p:SetAttribute("Bone", bone)
		return p
	end
	local BALL = { Shape = Enum.PartType.Ball }
	local BALLF = { Shape = Enum.PartType.Ball, Material = Enum.Material.Fabric }
	local CYL = { Shape = Enum.PartType.Cylinder }
	local NEON = { Material = Enum.Material.Neon }
	local A = CFrame.Angles

	-- Kök (görünməz, hərəkət etmir; pivot ayaq altında)
	local root = newPart(m, "HumanoidRootPart", V(2, 5.6, 1), at(0, ROOT_Y, 0), body, { Transparency = 1 })
	root.PivotOffset = CFrame.new(0, -ROOT_Y, 0)
	m.PrimaryPart = root

	-- Çanaq + kəmər (düyün və sallanan uclar)
	bone = "Pelvis"
	P("LowerTorso", V(2.0, 0.7, 1.05), at(0, 2.75, 0), pants, FAB)
	P("Belt", V(2.1, 0.34, 1.12), at(0, 3.12, 0), trim, FAB)
	P("BeltKnot", V(0.4, 0.36, 0.16), at(0.55, 3.1, -0.6), trim, FAB)
	P("BeltTail", V(0.2, 0.72, 0.08), at(0.47, 2.7, -0.62) * A(0, 0, 0.12), trim, FAB)
	P("BeltTail", V(0.2, 0.6, 0.08), at(0.66, 2.75, -0.62) * A(0, 0, -0.15), trim, FAB)

	-- Ayaqlar: bud / baldır / çəkmə (diz və topuq oynaqları)
	for _, sx in ipairs({ -1, 1 }) do
		local s = sx > 0 and "R" or "L"
		bone = "ULeg" .. s
		P("Thigh", V(1.0, 1.15, 1.08), at(0.52 * sx, 2.25, 0), pants, FAB)
		bone = "LLeg" .. s
		P("Shin", V(0.92, 1.05, 0.98), at(0.53 * sx, 1.35, 0), pants, FAB)
		P("BootCuff", V(1.0, 0.3, 1.06), at(0.53 * sx, 0.92, 0), trim, FAB)
		bone = "Foot" .. s
		P("Boot", V(0.86, 0.78, 1.05), at(0.53 * sx, 0.39, 0.02), bootC)
		P("BootToe", V(0.84, 0.42, 0.42), at(0.53 * sx, 0.21, -0.62), bootC)
		P("BootStripe", V(0.88, 0.1, 1.07), at(0.53 * sx, 0.7, 0.02), trim)
	end

	-- Gövdə: qarın, döş, gi yaxası, alt köynək, emblem, boyun
	bone = "Chest"
	P("Abdomen", V(1.7, 0.8, 0.95), at(0, 3.55, 0), body, FAB)
	P("Torso", V(2.25, 1.3, 1.12), at(0, 4.5, 0), body, FAB)
	P("Undershirt", V(0.75, 0.7, 0.06), at(0, 4.82, -0.56), trim, FAB)
	for _, sx in ipairs({ -1, 1 }) do
		P("Lapel", V(0.16, 0.95, 0.07), at(0.24 * sx, 4.72, -0.575) * A(0, 0, -0.42 * sx), lapel, FAB)
	end
	P("Emblem", V(0.06, 0.46, 0.46), at(-0.58, 4.55, -0.57) * A(0, math.pi / 2, 0), RGB(245, 245, 245), CYL)
	P("EmblemMark", V(0.07, 0.26, 0.26), at(-0.58, 4.55, -0.585) * A(0, math.pi / 2, 0), trim, CYL)
	P("Neck", V(0.5, 0.62, 0.62), at(0, 5.2, 0) * A(0, 0, math.pi / 2), skin, CYL)

	-- Qollar: çiyin + biseps (yuxarı qol), qol + bilərzik + yumruq (aşağı qol)
	local rightHand: BasePart? = nil
	for _, sx in ipairs({ -1, 1 }) do
		local s = sx > 0 and "R" or "L"
		bone = "UArm" .. s
		P("Shoulder", V(1.0, 1.0, 1.0), at(1.17 * sx, 4.8, 0), body, BALLF)
		P("UpperArm", V(0.72, 1.1, 0.72), at(1.3 * sx, 4.12, 0), skin)
		P("Bicep", V(0.74, 0.74, 0.74), at(1.3 * sx, 4.15, -0.1), skin, BALL)
		bone = "LArm" .. s
		P("Forearm", V(0.68, 1.0, 0.68), at(1.33 * sx, 3.12, 0), skin)
		P("Wristband", V(0.8, 0.38, 0.8), at(1.33 * sx, 2.72, 0), trim, FAB)
		local hand = P("Hand", V(0.72, 0.62, 0.76), at(1.33 * sx, 2.3, 0), skin)
		if sx > 0 then rightHand = hand end
		P("Thumb", V(0.2, 0.32, 0.26), at(1.0 * sx, 2.38, -0.22), skin)
		P("Knuckles", V(0.74, 0.2, 0.22), at(1.33 * sx, 2.13, -0.18), skin:Lerp(DARK, 0.08))
	end

	-- Baş: kürə + çənə, burun, ağız, gözlər (ağ + bəbək + parıltı), qaşlar, qulaqlar
	bone = "Head"
	local HC = V(0, 5.9, 0)
	local head = P("Head", V(1.36, 1.36, 1.36), CFrame.new(HC), skin, BALL)
	P("Jaw", V(0.95, 0.55, 0.85), CFrame.new(HC + V(0, -0.35, -0.1)), skin)
	P("Chin", V(0.5, 0.24, 0.3), CFrame.new(HC + V(0, -0.57, -0.42)), skin)
	P("Nose", V(0.12, 0.2, 0.12), CFrame.new(HC + V(0, -0.1, -0.68)), skin:Lerp(DARK, 0.06))
	P("Mouth", V(0.28, 0.05, 0.04), CFrame.new(HC + V(0, -0.4, -0.565)), RGB(110, 40, 40))
	for _, sx in ipairs({ -1, 1 }) do
		local yaw = A(0, -0.42 * sx, 0)
		P("EyeWhite", V(0.3, 0.2, 0.06), CFrame.new(HC + V(0.26 * sx, 0, -0.62)) * yaw, RGB(250, 250, 250))
		P("Iris", V(0.14, 0.18, 0.05), CFrame.new(HC + V(0.23 * sx, -0.01, -0.65)) * yaw, DARK)
		P("EyeShine", V(0.05, 0.05, 0.02), CFrame.new(HC + V(0.21 * sx, 0.04, -0.675)) * yaw, RGB(255, 255, 255))
		P("Brow", V(0.36, 0.08, 0.07), CFrame.new(HC + V(0.26 * sx, 0.17, -0.6)) * yaw * A(0, 0, 0.28 * sx), browC)
		if not NONHUMAN[style] then
			P("EarSide", V(0.14, 0.38, 0.24), CFrame.new(HC + V(0.68 * sx, -0.05, 0.02)), skin)
		end
	end
	-- Alında 3D "M" Majin damğası (Babidi's Majin Altar)
	local majinTier = type(evo) == "table" and math.floor(tonumber((evo :: any).majin) or 0) or 0
	if majinTier >= 1 then
		local mc = majinTier >= 2 and RGB(255, 45, 115) or RGB(25, 15, 30)
		local matProp = majinTier >= 2 and NEON or nil
		local mPos = HC + V(0, 0.26, -0.665)
		P("MajinML", V(0.035, 0.19, 0.025), CFrame.new(mPos + V(-0.10, 0, 0)) * A(0, 0, math.rad(-14)), mc, matProp)
		P("MajinMR", V(0.035, 0.19, 0.025), CFrame.new(mPos + V(0.10, 0, 0)) * A(0, 0, math.rad(14)), mc, matProp)
		P("MajinMCL", V(0.032, 0.13, 0.025), CFrame.new(mPos + V(-0.038, -0.01, -0.004)) * A(0, 0, math.rad(25)), mc, matProp)
		P("MajinMCR", V(0.032, 0.13, 0.025), CFrame.new(mPos + V(0.038, -0.01, -0.004)) * A(0, 0, math.rad(-25)), mc, matProp)
	end

	-- Saç tikanı: iki paz (WedgePart) = üçbucaq prizma. mode nil = çarpaz (hər tərəfdən üçbucaq),
	-- "F" = öndən üçbucaq görünür, "S" = yandan. rot +Y oxunu tikanın istiqamətinə çevirir.
	local function spike(name: string, base: Vector3, rot: CFrame, w: number, h: number, mode: string?, color: Color3?)
		local c = CFrame.new(HC + base) * rot * CFrame.new(0, h / 2, 0)
		local t = w * 0.55
		local yaws = mode == "F" and { math.pi / 2 } or mode == "S" and { 0 } or { 0, math.pi / 2 }
		for i, y in ipairs(yaws) do
			local cc = c * A(0, y, 0)
			P(name .. i .. "a", V(t, h, w / 2), cc * CFrame.new(0, 0, -w / 4), color or hairC, nil, "WedgePart")
			P(name .. i .. "b", V(t, h, w / 2), cc * CFrame.new(0, 0, w / 4) * A(0, math.pi, 0), color or hairC, nil, "WedgePart")
		end
	end
	local function mirror(name: string, base: Vector3, rx: number, rz: number, w: number, h: number, mode: string?, color: Color3?)
		spike(name .. "R", base, A(rx, 0, rz), w, h, mode, color)
		spike(name .. "L", V(-base.X, base.Y, base.Z), A(rx, 0, -rz), w, h, mode, color)
	end
	local function cap(off: Vector3?, d: number?)
		local s = d or 1.5
		P("HairCap", V(s, s, s), CFrame.new(HC + (off or V(0, 0.28, 0.16))), hairC, BALL)
	end
	local function gokuSpikes(k: number)
		cap()
		spike("Spike1", V(0, 0.75, -0.1), A(-0.25, 0, 0), 0.6, 1.0 * k)
		mirror("Spike2", V(0.35, 0.7, 0.05), 0, -0.6, 0.55, 0.95 * k)
		mirror("Spike3", V(0.55, 0.35, 0.1), 0, -1.25, 0.5, 0.85 * k, "F")
		spike("Spike4", V(0, 0.6, 0.45), A(0.7, 0, 0), 0.6, 1.0 * k)
		mirror("Spike5", V(0.35, 0.25, 0.55), 1.4, -0.4, 0.5, 0.8 * k, "F")
		spike("Spike6", V(0, 0.05, 0.62), A(2.0, 0, 0), 0.55, 0.7 * k, "S")
		spike("HairBang1", V(0.02, 0.55, -0.52), A(-2.75, 0, 0), 0.32, 0.4, "F")
		mirror("HairBang2", V(0.3, 0.5, -0.48), -2.55, -0.45, 0.3, 0.36, "F")
	end

	if style == "Spikes" then
		gokuSpikes(1)
	elseif style == "TallSpikes" then
		gokuSpikes(1.3)
		spike("HairMane1", V(0, 0.1, 0.6), A(2.75, 0, 0), 0.9, 2.6)
		mirror("HairMane2", V(0.35, 0.15, 0.55), 2.7, -0.3, 0.7, 2.1, "F")
	elseif style == "Upswept" then
		cap(V(0, 0.32, 0.22))
		spike("Spike1", V(0, 0.72, 0.05), A(0.15, 0, 0), 0.65, 1.5)
		mirror("Spike2", V(0.3, 0.65, 0.1), 0.2, -0.25, 0.58, 1.35)
		mirror("Spike3", V(0.5, 0.45, 0.15), 0.25, -0.55, 0.5, 1.1, "F")
		spike("Spike4", V(0, 0.6, 0.42), A(0.5, 0, 0), 0.6, 1.3)
		spike("HairPeak", V(0, 0.48, -0.55), A(-2.9, 0, 0), 0.42, 0.38, "F")
	elseif style == "Long" then
		cap()
		P("HairBack", V(1.35, 1.9, 0.45), CFrame.new(HC + V(0, -0.6, 0.55)), hairC)
		for _, sx in ipairs({ -1, 1 }) do
			P("HairSide", V(0.28, 1.1, 0.55), CFrame.new(HC + V(0.66 * sx, -0.25, 0.15)), hairC)
		end
		spike("HairTip1", V(0, -1.5, 0.55), A(math.pi, 0, 0), 0.7, 0.5, "F")
		mirror("HairTip2", V(0.42, -1.45, 0.55), math.pi, 0.2, 0.5, 0.45, "F")
		spike("HairBang1", V(0.15, 0.55, -0.52), A(-2.7, 0, -0.2), 0.45, 0.35, "F")
		spike("HairBang2", V(-0.18, 0.55, -0.52), A(-2.7, 0, 0.25), 0.45, 0.32, "F")
	elseif style == "Short" then
		cap(V(0, 0.26, 0.12), 1.46)
		P("HairBack", V(1.3, 0.7, 0.35), CFrame.new(HC + V(0, -0.05, 0.55)), hairC)
		spike("Spike1", V(0.1, 0.7, -0.2), A(-0.4, 0, -0.2), 0.45, 0.5)
		mirror("Spike2", V(0.4, 0.55, 0), 0, -0.9, 0.4, 0.45, "F")
		spike("HairBang1", V(0.05, 0.55, -0.5), A(-2.6, 0, -0.3), 0.4, 0.35, "F")
	elseif style == "Mohawk" then
		for i = 0, 3 do
			local e = math.abs(i - 1.5)
			spike("Mohawk" .. i, V(0, 0.68 - e * 0.05, -0.4 + i * 0.32), A(-0.3 + i * 0.25, 0, 0), 0.42, 0.85 - e * 0.15, "S")
		end
	elseif style == "Visor" then
		local visorC = f.aura and accent or RGB(80, 230, 255)
		P("Helmet", V(1.56, 1.56, 1.56), CFrame.new(HC + V(0, 0.18, 0.08)), hairC, BALL)
		P("HelmetCrest", V(0.25, 0.3, 1.2), CFrame.new(HC + V(0, 0.95, 0.05)), hairC:Lerp(DARK, 0.3))
		P("Visor", V(1.2, 0.32, 0.12), CFrame.new(HC + V(0, 0.02, -0.71)), visorC, NEON)
		for _, sx in ipairs({ -1, 1 }) do
			P("Visor", V(0.45, 0.32, 0.12), CFrame.new(HC + V(0.62 * sx, 0.02, -0.5)) * A(0, -0.75 * sx, 0), visorC, NEON)
		end
	elseif style == "Antenna" then
		for _, sx in ipairs({ -1, 1 }) do
			P("Antenna", V(0.12, 0.9, 0.12), CFrame.new(HC + V(0.3 * sx, 1.0, -0.05)) * A(0, 0, -0.3 * sx), hairC)
			P("AntennaTip", V(0.28, 0.28, 0.28), CFrame.new(HC + V(0.44 * sx, 1.42, -0.05)), hairC, BALL)
		end
		mirror("EarP", V(0.62, 0, 0.05), 0, -1.35, 0.3, 0.45, "F", skin)
	elseif style == "Horns" then
		mirror("Horn", V(0.42, 0.45, 0), 0, -0.45, 0.4, 0.85, nil, f.hair and hairC or RGB(240, 235, 220))
	elseif style == "Ears" then
		cap()
		mirror("Ear", V(0.42, 0.55, 0.05), 0, -0.3, 0.5, 0.75, "F", hairC)
	elseif style == "Crown" then
		P("Crown", V(1.5, 1.5, 1.5), CFrame.new(HC + V(0, 0.3, 0.2)), hairC, BALL)
		spike("Crest1", V(0, 0.7, 0.2), A(0.85, 0, 0), 0.45, 1.0, "S", hairC)
		mirror("Crest2", V(0.35, 0.55, 0.3), 1.0, -0.35, 0.42, 0.9, "S", hairC)
	end -- "Bald": heç nə

	-- Silah: sağ əldə, tiyə irəli-yuxarı. Hissələr "LArmR" sümüyünə bağlıdır (idle animasiyada əllə birgə hərəkət edir)
	local weaponDef = WeaponConfig.Get(weapon)
	if weaponDef and rightHand then
		local wm = WeaponModels.Build(weaponDef.id)
		if wm then
			wm:PivotTo(rightHand.CFrame * CFrame.new(0, -0.05, -0.05) * A(-math.rad(60), 0, 0))
			for _, d in ipairs(wm:GetDescendants()) do
				if d:IsA("BasePart") then
					d:SetAttribute("Bone", "LArmR")
				end
			end
			wm.Name = "Weapon"
			wm.Parent = m
		end
	end

	-- Signature accessories (cape, armor, tail, scouter, halo ...) from FighterAccessories
	Accessories.Apply(m, id, { body = body, skin = skin, trim = trim, aura = f.aura and accent or nil, hasWeapon = weaponDef ~= nil,
		split = f.split and { T(f.split[1]), T(f.split[2]) } or nil, vest = f.vest and T(f.vest) or nil, capeColor = f.cape and T(f.cape) or nil,
		tailColor = (id == "PerfectHexis" or id == "EgoVexar") and body or nil })

	-- Fusion fighterləri: iki valideynin detallı meshlərindən (Studio kitabxanası varsa)
	head = FusionDesigns.Apply(m, id, script:FindFirstChild("AsterMeshes"), T) or head

	-- Məlumat paneli: başın üstündə, divardan keçərək görünür (GameServer ilə eyni düsturlar)
	local lv = math.max(1, math.floor(tonumber(level) or 1))
	local okV, vm = pcall(Config.VariantMult, variant)
	local vmult = (okV and type(vm) == "number") and vm or 1
	local power = math.floor(f.power * (1 + 0.25 * (lv - 1)) * vmult)
	local okI, income = pcall(Config.GetIncome, id, lv, variant)
	if not (okI and type(income) == "number") then
		income = f.income
	end
	if type(evo) == "table" then -- King Kai Evolution + Scale + Majin
		local okE, ei = pcall(Config.ItemBaseIncome, { id = id, level = lv, variant = variant, kiId = evo.kiId, kiMult = evo.kiMult, scale = (evo :: any).scale })
		if okE and type(ei) == "number" then income = ei end
		income *= MajinConfig.KiMult((evo :: any).majin)
		power = math.floor(power * (tonumber(evo.evoP) or 1) * Config.ScaleMult((evo :: any).scale) * MajinConfig.PowerMult((evo :: any).majin))
	end
	local rankInfo = RankConfig.Get(rank)
	income *= rankInfo.mult
	power = math.floor(power * rankInfo.mult) -- Tower gücü (TowerConfig.ItemPower) rankı da sayır
	local zkLv = math.max(0, math.floor(tonumber(zk) or 0))
	income *= Zenkai.FighterIncomeMult(zkLv)
	power = math.floor(power * Zenkai.FighterPowerMult(zkLv))
	if weaponDef then -- silah bonusu (GameServer itemIncome / tower gücü ilə eyni)
		income *= WeaponConfig.KiMult(weaponDef.id)
		power = math.floor(power * WeaponConfig.PowerMult(weaponDef.id))
	end
	local traitDef = TraitConfig.Get(trait) -- trait bonusu (GameServer itemIncome / tower gücü ilə eyni)
	if traitDef then
		income *= TraitConfig.KiMult(traitDef.id)
		power = math.floor(power * TraitConfig.PowerMult(traitDef.id))
	end
	local auraMult = tonumber(auraPower) or 1 -- oyunçunun taxdığı auranın Power bonusu (bütün fighterlərə)
	power = math.floor(power * auraMult)
	local fmt = Config.FormatNumber or tostring
	local rarityColor = (Config.RarityById[f.rarity] or {}).color or Color3.new(1, 1, 1)
	local info = Instance.new("BillboardGui")
	info.Name = "Info"
	info.Adornee = head
	info.AlwaysOnTop = true
	info.LightInfluence = 0
	info.MaxDistance = 150
	-- silah sətri üçün panel hündürləşir, qalan sətirlər eyni piksel ölçüsündə qalır
	local scaleLabel = type(evo) == "table" and Config.ScaleLabel((evo :: any).scale) or ""
	local scaleTier = type(evo) == "table" and Config.ScaleTierOf((evo :: any).scale) or nil
	local hasScaleTag = scaleLabel ~= ""
	local majinDef = MajinConfig.Get(majinTier)
	local hasVariantBuff = v ~= nil and v.id ~= "Normal"
	local infoH = 118 + (weaponDef and 20 or 0) + (hasVariantBuff and 18 or 0) + (traitDef and 22 or 0) + (hasScaleTag and 18 or 0) + (majinDef and 19 or 0)
	local k = 118 / infoH
	info.Size = UDim2.fromOffset(240, infoH)
	info.StudsOffset = Vector3.new(0, 2.4, 0)
	local layout = Instance.new("UIListLayout")
	layout.HorizontalAlignment = Enum.HorizontalAlignment.Center
	layout.SortOrder = Enum.SortOrder.LayoutOrder
	layout.Parent = info
	local function line(order: number, text: string, color: Color3, h: number)
		local t = Instance.new("TextLabel")
		t.LayoutOrder = order
		t.BackgroundTransparency = 1
		t.Size = UDim2.new(1, 0, h * k, 0)
		t.Font = Enum.Font.GothamBold
		t.TextScaled = true
		t.Text = text
		t.TextColor3 = color
		t.TextStrokeTransparency = 0.3
		t.TextStrokeColor3 = Color3.new(0, 0, 0)
		t.Parent = info
	end
	local variantTag = (v and v.id ~= "Normal") and ("  •  " .. v.id) or ""
	line(1, f.name, rarityColor, 0.24)
	line(2, "[" .. rankInfo.id .. "] " .. rankInfo.form, rankInfo.color, 0.18)
	local zkTag = zkLv > 0 and ("  •  Zenkai " .. zkLv) or ""
	line(3, ("Lv %d  •  %s%s%s"):format(lv, f.rarity, variantTag, zkTag), zkLv > 0 and Color3.fromRGB(255, 200, 90) or Color3.fromRGB(230, 230, 240), 0.17)
	line(4, "Power " .. fmt(power) .. (auraMult > 1 and ("  (Aura x" .. auraMult .. ")") or ""), Color3.fromRGB(255, 230, 120), 0.18)
	line(5, "+" .. (Config.FormatKi or fmt)(income) .. " Ki/s", Color3.fromRGB(90, 255, 120), 0.23)
	if hasVariantBuff then
		line(6, "✦ " .. v.id .. ":  " .. Config.VariantBuffText(v.id), v.color, 18 / 118)
	end
	if weaponDef then
		line(7, ("⚔ %s  •  Ki x%.2f"):format(weaponDef.name, weaponDef.ki), WeaponConfig.TierColor(weaponDef.id), 20 / 118)
	end
	if traitDef then
		line(8, (traitDef.icon or "🔮") .. " " .. traitDef.name .. "  (" .. traitDef.tier .. ")", TraitConfig.TierColor(traitDef.id), 22 / 118)
	end
	if hasScaleTag and scaleTier then
		line(9, "🔥 " .. scaleLabel .. "  (x" .. scaleTier.mult .. " Ki & Power)", scaleTier.color, 18 / 118)
	end
	if majinDef then
		line(10, majinDef.icon .. " " .. majinDef.name .. "  (x" .. majinDef.ki .. " Ki • x" .. majinDef.power .. " Power)", majinDef.color, 19 / 118)
	end
	info.Parent = m

	-- Rank aurası + saç rəngi (D və yuxarı). Varsa fighterin öz ümumi aurası göstərilmir.
	local hasRankAura = RankFX.Apply(m, rank)

	-- Aura (ForceField parıltısı + qalxan hissəciklər)
	if f.aura and not hasRankAura then
		local aura = newPart(m, "Aura", Vector3.new(5.4, 5.4, 5.4), at(0, 3, 0), accent, {
			Shape = Enum.PartType.Ball,
			Material = Enum.Material.ForceField,
			Transparency = 0.2,
			CastShadow = false,
		})
		local pe = Instance.new("ParticleEmitter")
		pe.Color = ColorSequence.new(accent)
		pe.LightEmission = 1
		pe.Size = NumberSequence.new({ NumberSequenceKeypoint.new(0, 0.5), NumberSequenceKeypoint.new(1, 0) })
		pe.Transparency = NumberSequence.new(0.3, 1)
		pe.Lifetime = NumberRange.new(0.6, 1.1)
		pe.Rate = 14
		pe.Speed = NumberRange.new(2, 4)
		pe.SpreadAngle = Vector2.new(25, 25)
		pe.EmissionDirection = Enum.NormalId.Top
		pe.Parent = aura
	end

	-- Variant: ayaq altında neon halqa (+ Shiny/Cosmic parıltı)
	if v and v.id ~= "Normal" then
		newPart(m, "VariantRing", Vector3.new(0.15, 4, 4), at(0, 0.08, 0) * CFrame.Angles(0, 0, math.pi / 2), v.color, {
			Shape = Enum.PartType.Cylinder,
			Material = Enum.Material.Neon,
			Transparency = 0.3,
			CastShadow = false,
		})
		if v.id == "Shiny" or v.id == "Cosmic" then
			local sp = Instance.new("Sparkles")
			sp.SparkleColor = v.color
			sp.Parent = head
		end
	end

	-- Rarity glow ring on the ground (Rare+): outer soft disc + bright edge; Secret is white
	local rInfo = Config.RarityById[f.rarity]
	local rOrder = rInfo and rInfo.order or 1
	if rOrder >= Accessories.RingFrom then
		local rc = rInfo.rainbow and Color3.fromRGB(255, 255, 255) or rarityColor
		local d = 4.6 + (rOrder - 3) * 0.35
		local ring = newPart(m, "RarityRing", Vector3.new(0.06, d, d), at(0, 0.05, 0) * CFrame.Angles(0, 0, math.pi / 2), rc, {
			Shape = Enum.PartType.Cylinder, Material = Enum.Material.Neon, Transparency = 0.84, CastShadow = false,
		})
		ring:SetAttribute("RarityOrder", rOrder)
		if rOrder >= 5 then
			local l = Instance.new("PointLight")
			l.Name = "RarityGlow"
			l.Color = rc
			l.Range = 7 + rOrder
			l.Brightness = 0.6
			l.Shadows = false
			l.Parent = ring
		end
	end

	-- Səviyyə: hər level +0.5% ölçü (maks. ~1.25x); rarity Legendary+ adds presence (FighterAccessories.RarityScale)
	local s = (1 + math.clamp((tonumber(level) or 1) - 1, 0, 49) * 0.005) * (Accessories.RarityScale[rOrder] or 1) * (tonumber(m:GetAttribute("DesignHeight")) or 1)
	-- Zenkai: hər səviyyə +5% ölçü (maks +50%) + qızılı parıltı
	local zs = 1 + math.min(zkLv, 10) * 0.05
	-- Variant: hər pillə +4% ölçü (Shiny 1.04 ... Cosmic 1.16); Latent Scale: Large/Giant/Titanic (evo.scale)
	local vs = 1 + ((v and v.order or 1) - 1) * 0.04
	local ls = (type(evo) == "table" and tonumber((evo :: any).scale)) and math.clamp(tonumber((evo :: any).scale) :: number, 0.8, 2.5) or 1
	if s * zs * vs * ls ~= 1 then
		m:ScaleTo(s * zs * vs * ls)
	end
	if zkLv > 0 then
		local glow = Instance.new("PointLight")
		glow.Name = "ZenkaiGlow"
		glow.Color = Color3.fromRGB(255, 200, 70)
		glow.Brightness = 0.4 + 0.2 * math.min(zkLv, 10)
		glow.Range = 6 + zkLv
		glow.Shadows = false
		glow.Parent = root
	end	m:PivotTo(cframe or CFrame.new())
	CollectionService:AddTag(m, "KFF_Fighter")
	return m
end

-- Statik döyüş duruşu (UI ViewportFrame və əldə tutulan alət modelləri üçün; animasiya olunan pad modellərinə çağırmayın)
function FighterBuilder.Pose(m: Model)
	pcall(Rig.StaticPose, m)
end

return FighterBuilder
