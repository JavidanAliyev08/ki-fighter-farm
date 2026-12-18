-- src-managed: Rank effektləri. Fighter modelinə aura + saç rəngi (RankFX.Apply) və roll zamanı ekran effekti parametrləri.
-- Aura qatları: xarici alov, parlaq nüvə, işıq + rank-a görə qığılcım / köz / ildırım / tüstü / zərrə / halqa / halo.
-- İldırım titrəməsi və uzaqlıq LOD-u client-də AuraFX.client.lua edir.
local RankFX = {}

local RGB = Color3.fromRGB
local TEX_FIRE = "rbxasset://textures/particles/fire_main.dds"
local TEX_SPARK = "rbxasset://textures/particles/sparkles_main.dds"
local TEX_SMOKE = "rbxasset://textures/particles/smoke_main.dds"

local RAINBOW = ColorSequence.new({
	ColorSequenceKeypoint.new(0, RGB(255, 90, 90)),
	ColorSequenceKeypoint.new(0.25, RGB(255, 210, 80)),
	ColorSequenceKeypoint.new(0.5, RGB(90, 230, 120)),
	ColorSequenceKeypoint.new(0.75, RGB(80, 170, 255)),
	ColorSequenceKeypoint.new(1, RGB(190, 110, 255)),
})
RankFX.Rainbow = RAINBOW

-- scale = aura ölçüsü, rate = alov sıxlığı, wisp = alov şəffaflığı (0 = dolu, 1 = görünməz)
RankFX.Ranks = {
	D = { outer = RGB(255, 255, 255), core = RGB(255, 255, 255), scale = 0.85, rate = 18, wisp = 0.55, light = RGB(235, 240, 255) },
	C = { hair = RGB(255, 215, 60), outer = RGB(255, 185, 30), core = RGB(255, 245, 180), scale = 1.05, rate = 52, wisp = 0.15,
		sparks = RGB(255, 240, 160), wind = true, light = RGB(255, 200, 60) },
	B = { hair = RGB(255, 215, 60), outer = RGB(255, 175, 20), core = RGB(255, 245, 180), scale = 1.3, rate = 64, wisp = 0.12,
		sparks = RGB(255, 240, 160), bolts = RGB(140, 230, 255), wind = true, light = RGB(255, 200, 60) },
	A = { hair = RGB(220, 40, 70), outer = RGB(255, 60, 60), core = RGB(255, 175, 155), scale = 1.05, rate = 46, wisp = 0.2,
		embers = RGB(255, 140, 90), wind = true, light = RGB(255, 80, 80) },
	S = { hair = RGB(70, 200, 255), outer = RGB(30, 140, 255), core = RGB(215, 240, 255), scale = 1.15, rate = 58, wisp = 0.12,
		sparks = RGB(200, 240, 255), wind = true, light = RGB(60, 160, 255) },
	SS = { hair = RGB(205, 215, 235), outer = RGB(215, 228, 255), core = RGB(255, 255, 255), scale = 1.15, rate = 50, wisp = 0.22,
		motes = RGB(235, 245, 255), wind = true, light = RGB(190, 215, 255) },
	X = { hair = RGB(150, 60, 230), outer = RGB(170, 80, 255), core = RGB(230, 190, 255), scale = 1.2, rate = 58, wisp = 0.12,
		smoke = RGB(55, 15, 85), wind = true, light = RGB(170, 90, 255) },
	EX = { hair = RGB(0, 255, 70), outer = RGB(0, 255, 50), core = RGB(220, 255, 220), scale = 1.25, rate = 62, wisp = 0.15,
		motes = RGB(80, 255, 110), ring = RGB(0, 255, 90), wind = true, light = RGB(0, 255, 80) },
	UR = { hair = RGB(255, 255, 255), rainbow = true, core = RGB(255, 255, 255), scale = 1.35, rate = 70, wisp = 0.1, wind = true,
		motes = RGB(255, 245, 200), ring = RGB(255, 200, 255), halo = RGB(255, 215, 80), light = RGB(255, 230, 255) },
}

-- Roll zamanı ekran effekti: shake = titrəmə gücü, time = titrəmə müddəti, banner = banner müddəti, flash = çaxma gücü
RankFX.Screen = {
	SS = { shake = 0.25, time = 0.35, banner = 1.3, flash = 0.75 },
	X = { shake = 0.45, time = 0.55, banner = 1.6, flash = 0.65 },
	EX = { shake = 0.7, time = 0.9, banner = 2.2, flash = 0.5 },
	UR = { shake = 1.1, time = 1.5, banner = 3.2, flash = 0.2, epic = true },
}

-- saç sayılan hissələr (FighterBuilder adları)
local HAIR_PREFIX = { "Hair", "Spike", "Mohawk", "Ponytail" }

function RankFX.Get(rank: string?)
	return rank and RankFX.Ranks[rank] or nil
end

local function emitter(parent: Instance, props)
	local pe = Instance.new("ParticleEmitter")
	pe.LightInfluence = 0
	for k, v in pairs(props) do
		(pe :: any)[k] = v
	end
	pe.Parent = parent
	return pe
end

local function hiddenPart(model: Model, name: string, size: Vector3, cf: CFrame)
	local p = Instance.new("Part")
	p.Name = name
	p.Size = size
	p.CFrame = cf
	p.Transparency = 1
	p.Anchored = true
	p.CanCollide = false
	p.CanQuery = false
	p.CanTouch = false
	p.CastShadow = false
	p.Parent = model
	return p
end

local function neonPart(model: Model, name: string, size: Vector3, cf: CFrame, color: Color3, transparency: number, shape)
	local p = hiddenPart(model, name, size, cf)
	p.Transparency = transparency
	p.Material = Enum.Material.Neon
	p.Color = color
	if shape then p.Shape = shape end
	return p
end

-- Model ayaqları Y=0-da, irəli -Z olan (ScaleTo/PivotTo-dan ƏVVƏL) çağırılmalıdır.
function RankFX.Apply(model: Model, rank: string?)
	local fx = RankFX.Get(rank)
	if not fx then
		return false
	end

	-- saç rəngi (parlayan forma saçı)
	if fx.hair then
		for _, p in ipairs(model:GetChildren()) do
			if p:IsA("BasePart") then
				for _, prefix in ipairs(HAIR_PREFIX) do
					if p.Name:sub(1, #prefix) == prefix then
						p.Color = fx.hair
						p.Material = Enum.Material.Neon
						break
					end
				end
			end
		end
	end

	local s = fx.scale or 1
	local vol = hiddenPart(model, "AuraVolume", Vector3.new(3.2, 5.4, 1.8) * s, CFrame.new(0, 2.8, 0))
	local flameColor = fx.rainbow and RAINBOW or ColorSequence.new({
		ColorSequenceKeypoint.new(0, fx.core),
		ColorSequenceKeypoint.new(0.3, fx.outer),
		ColorSequenceKeypoint.new(1, fx.outer),
	})
	local w = fx.wisp or 0.3

	-- xarici alov: bədənin hər yerindən yuxarı qalxan uzun dillər
	emitter(vol, {
		Name = "Flames",
		Texture = TEX_FIRE,
		Color = flameColor,
		LightEmission = 1,
		Shape = Enum.ParticleEmitterShape.Box,
		ShapeStyle = Enum.ParticleEmitterShapeStyle.Volume,
		EmissionDirection = Enum.NormalId.Top,
		Size = NumberSequence.new({ NumberSequenceKeypoint.new(0, 1.7 * s), NumberSequenceKeypoint.new(0.4, 2.9 * s), NumberSequenceKeypoint.new(1, 0.4 * s) }),
		Transparency = NumberSequence.new({ NumberSequenceKeypoint.new(0, 1), NumberSequenceKeypoint.new(0.15, w), NumberSequenceKeypoint.new(0.7, math.min(1, w + 0.2)), NumberSequenceKeypoint.new(1, 1) }),
		-- müsbət Squash = şaquli uzanır (alov dili); mənfi olanda alov yastılaşırdı
		Squash = NumberSequence.new({ NumberSequenceKeypoint.new(0, 0.2), NumberSequenceKeypoint.new(1, 1.1) }),
		Lifetime = NumberRange.new(0.55, 0.9),
		Rate = fx.rate,
		Speed = NumberRange.new(3, 6),
		Acceleration = Vector3.new(0, 8, 0),
		SpreadAngle = Vector2.new(12, 12),
		Rotation = NumberRange.new(-12, 12),
		RotSpeed = NumberRange.new(-25, 25),
		ZOffset = -0.6,
	})
	-- parlaq nüvə: bədənə yaxın, daha ağ
	emitter(vol, {
		Name = "Core",
		Texture = TEX_FIRE,
		Color = ColorSequence.new(fx.core),
		LightEmission = 1,
		Shape = Enum.ParticleEmitterShape.Box,
		ShapeStyle = Enum.ParticleEmitterShapeStyle.Volume,
		EmissionDirection = Enum.NormalId.Top,
		Size = NumberSequence.new({ NumberSequenceKeypoint.new(0, 0.9 * s), NumberSequenceKeypoint.new(1, 0.2 * s) }),
		Transparency = NumberSequence.new({ NumberSequenceKeypoint.new(0, 1), NumberSequenceKeypoint.new(0.2, math.min(1, w + 0.1)), NumberSequenceKeypoint.new(1, 1) }),
		Squash = NumberSequence.new(0.5),
		Lifetime = NumberRange.new(0.35, 0.55),
		Rate = math.floor(fx.rate * 0.6),
		Speed = NumberRange.new(2, 4),
		Acceleration = Vector3.new(0, 5, 0),
		SpreadAngle = Vector2.new(8, 8),
	})
	-- xarici qabıq: geniş, yumurta formalı alov pərdəsi (DB transformasiya aurası), başın üstünə qədər qalxır
	emitter(vol, {
		Name = "OuterFlames",
		Texture = TEX_FIRE,
		Color = flameColor,
		LightEmission = 1,
		Shape = Enum.ParticleEmitterShape.Cylinder,
		ShapeStyle = Enum.ParticleEmitterShapeStyle.Surface,
		ShapeInOut = Enum.ParticleEmitterShapeInOut.Outward,
		EmissionDirection = Enum.NormalId.Top,
		Size = NumberSequence.new({ NumberSequenceKeypoint.new(0, 2.2 * s), NumberSequenceKeypoint.new(0.5, 3.4 * s), NumberSequenceKeypoint.new(1, 0.5 * s) }),
		Transparency = NumberSequence.new({ NumberSequenceKeypoint.new(0, 1), NumberSequenceKeypoint.new(0.2, math.min(1, w + 0.15)), NumberSequenceKeypoint.new(0.75, math.min(1, w + 0.35)), NumberSequenceKeypoint.new(1, 1) }),
		Squash = NumberSequence.new({ NumberSequenceKeypoint.new(0, 0.3), NumberSequenceKeypoint.new(1, 1.2) }),
		Lifetime = NumberRange.new(0.6, 0.95),
		Rate = math.floor(fx.rate * 0.7),
		Speed = NumberRange.new(0.8, 1.6), -- silindr səthindən çölə (yavaş), yuxarı təcil alovu qaldırır
		Acceleration = Vector3.new(0, 14, 0),
		SpreadAngle = Vector2.new(6, 6),
		Rotation = NumberRange.new(-15, 15),
		ZOffset = -1.2,
	})
	-- yerdən qalxan külək/toz dalğası (güc açılanda ayaq altından çıxan)
	if fx.wind then
		local windPart = hiddenPart(model, "AuraWind", Vector3.new(2.5, 0.2, 2.5) * s, CFrame.new(0, 0.15, 0))
		emitter(windPart, {
			Name = "Wind",
			Texture = TEX_SMOKE,
			Color = fx.rainbow and RAINBOW or ColorSequence.new(fx.core),
			LightEmission = 0.6,
			Shape = Enum.ParticleEmitterShape.Disc,
			ShapeStyle = Enum.ParticleEmitterShapeStyle.Surface,
			ShapeInOut = Enum.ParticleEmitterShapeInOut.Outward,
			EmissionDirection = Enum.NormalId.Top,
			Size = NumberSequence.new({ NumberSequenceKeypoint.new(0, 0.8 * s), NumberSequenceKeypoint.new(1, 2.4 * s) }),
			Transparency = NumberSequence.new({ NumberSequenceKeypoint.new(0, 0.6), NumberSequenceKeypoint.new(1, 1) }),
			Squash = NumberSequence.new(-0.6),
			Lifetime = NumberRange.new(0.45, 0.75),
			Rate = 16,
			Speed = NumberRange.new(5, 8),
			Acceleration = Vector3.new(0, 1.5, 0),
			Drag = 3,
		})
	end

	if fx.light then
		local light = Instance.new("PointLight")
		light.Color = fx.light
		light.Range = 14 * s
		light.Brightness = 1.5 -- bir neçə fighter yan-yana duranda yer ağarmasın
		light.Parent = vol
	end
	if fx.sparks then
		emitter(vol, {
			Name = "Sparks",
			Texture = TEX_SPARK,
			Color = ColorSequence.new(fx.sparks),
			LightEmission = 1,
			Size = NumberSequence.new({ NumberSequenceKeypoint.new(0, 0.28), NumberSequenceKeypoint.new(1, 0) }),
			Lifetime = NumberRange.new(0.3, 0.6),
			Rate = 14,
			Speed = NumberRange.new(6, 12),
			SpreadAngle = Vector2.new(40, 40),
			EmissionDirection = Enum.NormalId.Top,
			Shape = Enum.ParticleEmitterShape.Box,
			ShapeStyle = Enum.ParticleEmitterShapeStyle.Volume,
		})
	end
	if fx.embers then
		emitter(vol, {
			Name = "Embers",
			Texture = TEX_SPARK,
			Color = ColorSequence.new(fx.embers),
			LightEmission = 1,
			Size = NumberSequence.new({ NumberSequenceKeypoint.new(0, 0.2), NumberSequenceKeypoint.new(1, 0.05) }),
			Lifetime = NumberRange.new(1, 1.6),
			Rate = 10,
			Speed = NumberRange.new(1.5, 3),
			Acceleration = Vector3.new(0, 2, 0),
			SpreadAngle = Vector2.new(60, 60),
			EmissionDirection = Enum.NormalId.Top,
			Shape = Enum.ParticleEmitterShape.Box,
			ShapeStyle = Enum.ParticleEmitterShapeStyle.Volume,
		})
	end
	if fx.smoke then
		emitter(vol, {
			Name = "Smoke",
			Texture = TEX_SMOKE,
			Color = ColorSequence.new(fx.smoke),
			LightEmission = 0,
			Size = NumberSequence.new({ NumberSequenceKeypoint.new(0, 2.5 * s), NumberSequenceKeypoint.new(1, 4.5 * s) }),
			Transparency = NumberSequence.new({ NumberSequenceKeypoint.new(0, 1), NumberSequenceKeypoint.new(0.3, 0.55), NumberSequenceKeypoint.new(1, 1) }),
			Lifetime = NumberRange.new(1.2, 1.8),
			Rate = 8,
			Speed = NumberRange.new(1, 2),
			Acceleration = Vector3.new(0, 2, 0),
			EmissionDirection = Enum.NormalId.Top,
			ZOffset = -1,
		})
	end
	if fx.motes then
		local moteVol = hiddenPart(model, "AuraMotes", Vector3.new(6, 6, 6) * s, CFrame.new(0, 3, 0))
		emitter(moteVol, {
			Name = "Motes",
			Texture = TEX_SPARK,
			Color = fx.rainbow and RAINBOW or ColorSequence.new(fx.motes),
			LightEmission = 1,
			Size = NumberSequence.new({ NumberSequenceKeypoint.new(0, 0), NumberSequenceKeypoint.new(0.3, 0.32), NumberSequenceKeypoint.new(1, 0) }),
			Lifetime = NumberRange.new(1.5, 2.5),
			Rate = 12,
			Speed = NumberRange.new(0.4, 1.2),
			SpreadAngle = Vector2.new(180, 180),
			Shape = Enum.ParticleEmitterShape.Sphere,
			ShapeStyle = Enum.ParticleEmitterShapeStyle.Volume,
		})
	end
	if fx.bolts then
		-- 3 ildırım: hər biri 2 attachment + Beam; AuraFX client mövqeləri titrədir
		local folder = Instance.new("Folder")
		folder.Name = "AuraBolts"
		folder.Parent = model
		for i = 1, 3 do
			local a0 = Instance.new("Attachment")
			a0.Name = "B" .. i .. "a"
			a0.Parent = vol
			local a1 = Instance.new("Attachment")
			a1.Name = "B" .. i .. "b"
			a1.Parent = vol
			local beam = Instance.new("Beam")
			beam.Name = "Bolt" .. i
			beam.Attachment0 = a0
			beam.Attachment1 = a1
			beam.Color = ColorSequence.new(fx.bolts)
			beam.LightEmission = 1
			beam.LightInfluence = 0
			beam.Width0 = 0.14
			beam.Width1 = 0.06
			beam.FaceCamera = true
			beam.Segments = 1
			beam.Transparency = NumberSequence.new(0.1)
			beam.Enabled = false
			beam.Parent = folder
		end
	end
	if fx.ring then
		neonPart(model, "AuraRing", Vector3.new(0.12, 7 * s, 7 * s), CFrame.new(0, 0.08, 0) * CFrame.Angles(0, 0, math.pi / 2),
			fx.ring, 0.72, Enum.PartType.Cylinder)
	end
	if fx.halo then
		local n, r = 14, 0.95
		for i = 1, n do
			local a = (i / n) * math.pi * 2
			neonPart(model, "Halo" .. i, Vector3.new(0.32, 0.14, 0.32), CFrame.new(math.cos(a) * r, 7.25, math.sin(a) * r), fx.halo, 0)
		end
	end
	return true
end

return RankFX
