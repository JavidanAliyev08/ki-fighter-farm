-- ModuleScript: ReplicatedStorage/Modules/BrolyRageCutscene
-- Shared config + helpers for the Broly rage cutscene (server + client).

local TweenService = game:GetService("TweenService")

local M = {}

---------------------------------------------------------------- General
M.RemoteName = "BrolyRageCutscene"
M.Duration = 50
M.ServerLead = 0.4 -- server fires Start this many seconds before t = 0
M.SkipButtonDelay = 1
M.LateJoinLimit = 3 -- clients that receive Start later than this do not play it

M.Paths = {
	Bosses = "Bosses",
	Broly = "Broly",
	Cutscenes = "Cutscenes",
	Folder = "BrolyRage",
	InjuredPosition = "BrolyInjuredPosition",
	Phase2Position = "BrolyPhase2Position",
	Sounds = "Sounds",
}

M.CameraNames = { "Cam1", "Cam2", "Cam3", "Cam4", "Cam5", "Cam6", "Cam7", "Cam8", "Cam9", "Cam10", "Cam11", "Cam12" }

---------------------------------------------------------------- Sounds (ReplicatedStorage > Sounds)
M.Sounds = {
	BrolyLowBreathing = "BrolyLowBreathing",
	GroundCrack = "GroundCrack",
	RageGrowl = "RageGrowl",
	PowerUp = "PowerUp",
	TransformScream = "TransformScream",
	CosmicBreak = "CosmicBreak",
	FinalBassHit = "FinalBassHit",
	Phase2BossTheme = "Phase2BossTheme",
}
-- Optional extras (played only if they exist in ReplicatedStorage > Sounds)
M.OptionalSounds = {
	Heartbeat = "Heartbeat",
	DarkAmbient = "DarkAmbient",
	CosmicAmbience = "CosmicAmbience",
	GlassBreak = "GlassBreak",
}

---------------------------------------------------------------- Dialogue
M.Dialogue = {
	{ t = 13.2, dur = 5.2, text = "THIS SHOULD NOT END HERE..." },
	{ t = 19.8, dur = 3.8, text = "I AM THE STRONGEST AMONG THE SAIYANS..." },
	{ t = 25.0, dur = 3.6, text = "HOW COULD I... LOSE?" },
	{ t = 34.0, dur = 3.8, text = "HERE, I WILL SURPASS THE LIMITS OF A SAIYAN... AND DEVOUR YOU ALL." },
	{ t = 46.3, dur = 1.6, text = "YOU ARE DEAD." },
}

---------------------------------------------------------------- Camera shots (one per Cam part)
-- style: Dolly (start offset in camera space -> CamN), Orbit (rotates around focus into CamN),
--        Pan (start rotated by pitch -> CamN), BehindPlayer, ReturnToPlayer
-- Cam parts with attribute Track = "Head" | "Eyes" | "Chest" follow the animated Broly rig (TrackFrom = designed point);
-- Track = "Face" places the camera in front of Broly's face at FocusDistance.
M.Shots = {
	{ cam = "Cam1", t = 0.0, dur = 3.0, style = "Dolly", back = 8, rise = 0.5, fov = { 58, 50 }, ease = "Sine" },
	{ cam = "Cam2", t = 3.0, dur = 4.0, style = "Orbit", deg = 75, rise = 14, pull = 10, fov = { 58, 52 }, blend = 0.8, ease = "Sine" },
	{ cam = "Cam3", t = 7.0, dur = 5.0, style = "BehindPlayer", back = 6, rise = 1, fov = { 56, 52 }, blend = 1.0, ease = "Sine" },
	{ cam = "Cam4", t = 12.0, dur = 7.0, style = "Dolly", back = 6, rise = 1, fov = { 44, 24 }, blend = 0.9, ease = "Sine" },
	{ cam = "Cam5", t = 19.0, dur = 5.0, style = "Orbit", deg = -65, rise = 6, pull = 8, fov = { 62, 58 }, ease = "Sine" },
	{ cam = "Cam6", t = 24.0, dur = 5.0, style = "Dolly", back = 5, rise = -1, fov = { 56, 50 }, blend = 0.7, ease = "Quad" },
	-- 29-42: ki günbəzi -> qırmızı gözlər -> yaşıl sütun -> yuxarıdan görünüş -> xaç partlayışı -> səma
	{ cam = "Cam7", t = 29.0, dur = 2.2, style = "BehindPlayer", back = 14, rise = 5, lookY = 7, fallback = "Cam3", fov = { 62, 58 }, blend = 0.25, ease = "Sine" },
	{ cam = "Cam7", t = 31.2, dur = 1.8, style = "Pan", pitch = 4, face = 8, fov = { 34, 28 }, ease = "Sine" },
	{ cam = "Cam8", t = 33.0, dur = 3.0, style = "BehindPlayer", back = 16, rise = 4, lookY = 24, fallback = "Cam8", fov = { 64, 70 }, blend = 0.3, ease = "Sine" },
	{ cam = "Cam8", t = 36.0, dur = 2.0, style = "TopDown", height = 30, toHeight = 15, fov = { 62, 52 }, ease = "Quad", dir = "Out" },
	{ cam = "Cam9", t = 38.0, dur = 1.3, style = "Front", dist = 75, fov = { 70, 78 }, ease = "Quart", dir = "Out" },
	{ cam = "Cam9", t = 39.3, dur = 2.7, style = "Pan", pitch = -40, fov = { 82, 76 }, ease = "Sine" },
	{ cam = "Cam10", t = 42.0, dur = 4.0, style = "Dolly", back = 8, rise = -1, fov = { 72, 64 }, blend = 0.8, ease = "Sine" },
	{ cam = "Cam11", t = 46.0, dur = 2.0, style = "Dolly", back = 6, rise = 0, fov = { 40, 30 }, ease = "Quad", dir = "Out" },
	{ cam = "Cam12", t = 48.0, dur = 1.8, style = "ReturnToPlayer", fov = { 34, 70 }, ease = "Sine" },
}

---------------------------------------------------------------- Cutscene rig (client, same model as the Legendary intro: Shared/LegendaryBossRig)
M.Rig = {
	TransformScale = 2.1, -- rig boy çarpanı (s), "several times larger"
	Muscle = 1.3, -- əzələ (b)
	LevitateHeight = 8, -- rig vahidi (s ilə vurulur)
}

---------------------------------------------------------------- Broly
M.Broly = {
	LyingTilt = math.rad(90), -- extra tilt so Broly lies on his back; set 0 if LyingInjured already lays the rig down
	StruggleLift = 0.35, -- 0..1 how far he gets up while struggling
	TransformScale = 2.6, -- "several times larger"
	TransformTime = 2.4,
	LevitateHeight = 16,
	Phase2HealthMult = 1.5,
	Phase2WalkSpeed = 22,
	Phase2JumpPower = 50,
	DeathThreshold = 0, -- Health <= this triggers the cutscene
}

---------------------------------------------------------------- Player
M.Player = {
	ApproachRadius = 160, -- players closer than this walk to the crack edge (segment 3)
	ApproachWalkSpeed = 6,
	ApproachTime = 4.2,
}

---------------------------------------------------------------- Cosmic environment (client-local via M.SetCosmic; stays for Phase 2 near the arena)
M.Cosmic = {
	ApplyAt = 38.6,
	SkyboxBk = "", SkyboxDn = "", SkyboxFt = "", SkyboxLf = "", SkyboxRt = "", SkyboxUp = "", -- optional cosmic skybox IDs
	StarCount = 5000,
	ClockTime = 0,
	Brightness = 3,
	ExposureCompensation = 0.5,
	Ambient = Color3.fromRGB(130, 120, 165),
	OutdoorAmbient = Color3.fromRGB(150, 140, 190),
	FogColor = Color3.fromRGB(20, 12, 40),
	Atmosphere = {
		Density = 0.12, -- az duman: uzaq planetlər görünsün
		Offset = 0,
		Color = Color3.fromRGB(90, 70, 150),
		Decay = Color3.fromRGB(60, 40, 120),
		Glare = 0.3,
		Haze = 0.6,
	},
	ColorCorrection = {
		Brightness = 0.06,
		Contrast = 0.12,
		Saturation = 0.2,
		TintColor = Color3.fromRGB(235, 240, 255),
	},
	Bloom = { Intensity = 0.8, Size = 32, Threshold = 1.4 },
	-- kosmik dekor (arenanın mərkəzinə nisbətən)
	Planets = {
		-- offset, diametr, rəng, material, halo rəngi, üzük
		{ offset = Vector3.new(-700, 320, -450), size = 380, color = Color3.fromRGB(230, 140, 70), material = Enum.Material.Sand, halo = Color3.fromRGB(255, 170, 90), ring = Color3.fromRGB(240, 200, 150) },
		{ offset = Vector3.new(650, 240, 520), size = 240, color = Color3.fromRGB(60, 120, 230), material = Enum.Material.Slate, halo = Color3.fromRGB(90, 170, 255) },
		{ offset = Vector3.new(300, 420, -800), size = 140, color = Color3.fromRGB(170, 60, 200), material = Enum.Material.Basalt, halo = Color3.fromRGB(210, 120, 255), ring = Color3.fromRGB(190, 140, 255) },
		{ offset = Vector3.new(-500, 180, 700), size = 90, color = Color3.fromRGB(190, 190, 200), material = Enum.Material.Slate, halo = Color3.fromRGB(220, 220, 240) },
		{ offset = Vector3.new(860, 520, -160), size = 60, color = Color3.fromRGB(80, 200, 140), material = Enum.Material.Rock, halo = Color3.fromRGB(120, 255, 170) },
	},
	Sun = { offset = Vector3.new(-200, 650, 950), size = 220, color = Color3.fromRGB(255, 235, 180) },
	AsteroidCount = 28,
	AsteroidRadius = { 190, 360 },
	AsteroidHeight = { 35, 170 },
	ShootingStarGap = { 1.2, 3.5 },
	RiftHeight = 190,
	RiftRadius = 120,
}

M.MaxShake = 0.45

---------------------------------------------------------------- Helpers
function M.ServerNow(): number
	return workspace:GetServerTimeNow()
end

function M.GetFolder(): Instance?
	local root = workspace:FindFirstChild(M.Paths.Cutscenes)
	return root and root:FindFirstChild(M.Paths.Folder)
end

function M.GetBroly(): Model?
	local bosses = workspace:FindFirstChild(M.Paths.Bosses)
	local m = bosses and bosses:FindFirstChild(M.Paths.Broly)
	if m and m:IsA("Model") then
		return m
	end
	return nil
end

function M.GetWaypoint(name: string): BasePart?
	local f = M.GetFolder()
	local p = f and f:FindFirstChild(name)
	if p and p:IsA("BasePart") then
		return p
	end
	return nil
end

function M.Ease(alpha: number, style: string?, dir: string?): number
	local ok, v = pcall(function()
		return TweenService:GetValue(
			math.clamp(alpha, 0, 1),
			Enum.EasingStyle[style or "Sine"],
			Enum.EasingDirection[dir or "InOut"]
		)
	end)
	return ok and v or alpha
end

function M.IsValidAssetId(id: string?): boolean
	return type(id) == "string" and id ~= "" and id:match("%d+") ~= nil and id:match("^rbxassetid://0+$") == nil
end

---------------------------------------------------------------- Janitor
local Janitor = {}
Janitor.__index = Janitor

function Janitor.new()
	return setmetatable({ _items = {}, _dead = false }, Janitor)
end

local function cleanItem(item: any, method: any)
	if type(method) == "string" then
		item[method](item)
		return
	end
	local kind = typeof(item)
	if kind == "RBXScriptConnection" then
		item:Disconnect()
	elseif kind == "thread" then
		if item ~= coroutine.running() and coroutine.status(item) ~= "dead" then
			task.cancel(item)
		end
	elseif kind == "function" then
		item()
	elseif kind == "Instance" then
		if item:IsA("Tween") then
			item:Cancel()
		elseif item:IsA("Sound") then
			item:Stop()
		elseif item:IsA("AnimationTrack") then
			item:Stop(0.2)
		elseif item:IsA("ParticleEmitter") then
			item.Enabled = false
			item:Clear()
		end
		item:Destroy()
	elseif type(item) == "table" then
		if type(item.Destroy) == "function" then
			item:Destroy()
		elseif type(item.Cleanup) == "function" then
			item:Cleanup()
		end
	end
end

function Janitor:Add(item: any, method: any?): any
	if self._dead then
		pcall(cleanItem, item, method)
		return item
	end
	table.insert(self._items, { item, method })
	return item
end

function Janitor:Cleanup()
	local items = self._items
	self._items = {}
	for i = #items, 1, -1 do
		local ok, err = pcall(cleanItem, items[i][1], items[i][2])
		if not ok then
			warn("[BrolyRageCutscene] cleanup: " .. tostring(err))
		end
	end
end

function Janitor:Destroy()
	self:Cleanup()
	self._dead = true
end

M.Janitor = Janitor

---------------------------------------------------------------- Kosmik səma (CLIENT, lokal)
-- M.SetCosmic(owner, on, center): bir neçə sahib (cutscene, Phase 2 döyüşü) eyni anda istəyə bilər; hamısı buraxanda bərpa olunur.
local cosmicOwners: { [string]: boolean } = {}
local cosmicJan = nil

local function buildCosmic(center: Vector3)
	local Lighting = game:GetService("Lighting")
	local COSMIC = M.Cosmic
	local jan = Janitor.new()
	local props = { "ClockTime", "Brightness", "Ambient", "OutdoorAmbient", "FogColor", "ExposureCompensation" }
	local saved = {}
	for _, p in ipairs(props) do
		saved[p] = (Lighting :: any)[p]
	end
	local moved = {}
	for _, child in ipairs(Lighting:GetChildren()) do
		if child:IsA("Sky") or child:IsA("Atmosphere") then
			table.insert(moved, child)
			child.Parent = nil
		end
	end
	jan:Add(function()
		for p, v in pairs(saved) do
			(Lighting :: any)[p] = v
		end
		for _, child in ipairs(moved) do
			pcall(function()
				child.Parent = Lighting
			end)
		end
	end)

	local sky = Instance.new("Sky")
	sky.Name = "BrolyCosmicSky"
	sky.StarCount = COSMIC.StarCount
	sky.CelestialBodiesShown = false
	for _, face in ipairs({ "SkyboxBk", "SkyboxDn", "SkyboxFt", "SkyboxLf", "SkyboxRt", "SkyboxUp" }) do
		if COSMIC[face] ~= "" then
			(sky :: any)[face] = COSMIC[face]
		end
	end
	sky.Parent = Lighting
	jan:Add(sky)

	local atmo = Instance.new("Atmosphere")
	atmo.Name = "BrolyCosmicAtmosphere"
	atmo.Density = 0
	atmo.Offset = COSMIC.Atmosphere.Offset
	atmo.Color = COSMIC.Atmosphere.Color
	atmo.Decay = COSMIC.Atmosphere.Decay
	atmo.Glare = COSMIC.Atmosphere.Glare
	atmo.Haze = COSMIC.Atmosphere.Haze
	atmo.Parent = Lighting
	jan:Add(atmo)

	local cc = Instance.new("ColorCorrectionEffect")
	cc.Name = "BrolyCosmicColor"
	cc.Parent = Lighting
	jan:Add(cc)

	local bloom = Instance.new("BloomEffect")
	bloom.Name = "BrolyCosmicBloom"
	bloom.Intensity = COSMIC.Bloom.Intensity
	bloom.Size = COSMIC.Bloom.Size
	bloom.Threshold = COSMIC.Bloom.Threshold
	bloom.Parent = Lighting
	jan:Add(bloom)

	Lighting.ClockTime = COSMIC.ClockTime
	local info = TweenInfo.new(2.5, Enum.EasingStyle.Sine, Enum.EasingDirection.Out)
	for _, tw in ipairs({
		TweenService:Create(atmo, info, { Density = COSMIC.Atmosphere.Density }),
		TweenService:Create(cc, info, COSMIC.ColorCorrection),
		TweenService:Create(Lighting, info, {
			Brightness = COSMIC.Brightness,
			ExposureCompensation = COSMIC.ExposureCompensation,
			Ambient = COSMIC.Ambient,
			OutdoorAmbient = COSMIC.OutdoorAmbient,
			FogColor = COSMIC.FogColor,
		}),
	}) do
		jan:Add(tw)
		tw:Play()
	end

	-- arenanın üstündə qırılmış səma (arena yerindən tərpənmir)
	local rift = Instance.new("Model")
	rift.Name = "BrolyCosmicRift"
	local rng = Random.new(1337)
	local top = center + Vector3.new(0, COSMIC.RiftHeight, 0)
	local function riftPart(name: string, size: Vector3, cf: CFrame, color: Color3, material: Enum.Material, transparency: number): Part
		local p = Instance.new("Part")
		p.Name = name
		p.Anchored = true
		p.CanCollide = false
		p.CanQuery = false
		p.CanTouch = false
		p.CastShadow = false
		p.Size = size
		p.CFrame = cf
		p.Color = color
		p.Material = material
		p.Transparency = transparency
		p.Parent = rift
		return p
	end
	local void = riftPart("Void", Vector3.new(1, COSMIC.RiftRadius * 1.7, COSMIC.RiftRadius * 1.7), CFrame.new(top) * CFrame.Angles(0, 0, math.rad(90)), Color3.fromRGB(14, 4, 28), Enum.Material.Neon, 0.05)
	void.Shape = Enum.PartType.Cylinder
	local light = Instance.new("PointLight")
	light.Color = Color3.fromRGB(120, 255, 150)
	light.Range = 60
	light.Brightness = 3
	light.Parent = void
	local stars = Instance.new("ParticleEmitter")
	stars.Texture = "rbxasset://textures/particles/sparkles_main.dds"
	stars.Color = ColorSequence.new(Color3.fromRGB(220, 210, 255), Color3.fromRGB(120, 255, 170))
	stars.Size = NumberSequence.new({ NumberSequenceKeypoint.new(0, 0), NumberSequenceKeypoint.new(0.5, 3), NumberSequenceKeypoint.new(1, 0) })
	stars.Lifetime = NumberRange.new(4, 8)
	stars.Rate = 40
	stars.Speed = NumberRange.new(0.5, 2)
	stars.SpreadAngle = Vector2.new(180, 180)
	stars.LightEmission = 1
	stars.Parent = void
	local nebula = Instance.new("ParticleEmitter")
	nebula.Texture = "rbxasset://textures/particles/smoke_main.dds"
	nebula.Color = ColorSequence.new(Color3.fromRGB(150, 60, 220), Color3.fromRGB(40, 200, 120))
	nebula.Size = NumberSequence.new(30, 60)
	nebula.Transparency = NumberSequence.new({ NumberSequenceKeypoint.new(0, 1), NumberSequenceKeypoint.new(0.5, 0.6), NumberSequenceKeypoint.new(1, 1) })
	nebula.Lifetime = NumberRange.new(8, 12)
	nebula.Rate = 3
	nebula.Speed = NumberRange.new(1, 3)
	nebula.Rotation = NumberRange.new(0, 360)
	nebula.RotSpeed = NumberRange.new(-8, 8)
	nebula.LightEmission = 0.6
	nebula.Parent = void
	local atts = {}
	for i = 1, 16 do
		local a = (i / 16) * math.pi * 2 + rng:NextNumber(-0.12, 0.12)
		local r = COSMIC.RiftRadius * rng:NextNumber(0.8, 1.0)
		local pos = top + Vector3.new(math.cos(a) * r, rng:NextNumber(-8, 8), math.sin(a) * r)
		local shard = riftPart("Shard", Vector3.new(rng:NextNumber(18, 40), 2, rng:NextNumber(10, 22)),
			CFrame.lookAt(pos, top) * CFrame.Angles(rng:NextNumber(-0.6, 0.6), rng:NextNumber(-0.4, 0.4), rng:NextNumber(-0.8, 0.8)),
			Color3.fromRGB(120, 150, 200), Enum.Material.Glass, 0.35)
		riftPart("Edge", Vector3.new(0.8, 0.8, rng:NextNumber(30, 70)),
			CFrame.lookAt(pos, top) * CFrame.Angles(0, rng:NextNumber(-0.5, 0.5), 0),
			Color3.fromRGB(110, 255, 140), Enum.Material.Neon, 0.1)
		local att = Instance.new("Attachment")
		att.Parent = shard
		table.insert(atts, att)
	end
	for i = 1, #atts, 2 do
		local beam = Instance.new("Beam")
		beam.Attachment0 = atts[i]
		beam.Attachment1 = atts[(i % #atts) + 1]
		beam.Color = ColorSequence.new(Color3.fromRGB(160, 255, 180))
		beam.LightEmission = 1
		beam.Width0 = 1.5
		beam.Width1 = 0.4
		beam.Segments = 20
		beam.CurveSize0 = rng:NextNumber(-25, 25)
		beam.CurveSize1 = rng:NextNumber(-25, 25)
		beam.Texture = "rbxasset://textures/particles/sparkles_main.dds"
		beam.TextureSpeed = 2
		beam.FaceCamera = true
		beam.Parent = atts[i]
	end
	rift.Parent = workspace
	jan:Add(rift)

	---------------------------------------------------------------- kosmos dekoru: planetlər, günəş, asteroidlər, ulduz tozu, axan ulduzlar
	local space = Instance.new("Model")
	space.Name = "BrolyCosmicSpace"
	local function spacePart(name: string, size: Vector3, cf: CFrame, color: Color3, material: Enum.Material, transparency: number, shape: Enum.PartType?): Part
		local p = Instance.new("Part")
		p.Name = name
		p.Anchored = true
		p.CanCollide = false
		p.CanQuery = false
		p.CanTouch = false
		p.CastShadow = false
		if shape then p.Shape = shape end
		p.Size = size
		p.CFrame = cf
		p.Color = color
		p.Material = material
		p.Transparency = transparency
		p.Parent = space
		return p
	end

	local spinners = {} -- { part, axis, speed, baseCF }
	for i, pl in ipairs(COSMIC.Planets) do
		local pos = center + pl.offset
		local cf = CFrame.new(pos) * CFrame.Angles(rng:NextNumber(-0.4, 0.4), rng:NextNumber(0, math.pi * 2), rng:NextNumber(-0.4, 0.4))
		local body = spacePart("Planet" .. i, Vector3.one * pl.size, cf, pl.color, pl.material, 0, Enum.PartType.Ball)
		table.insert(spinners, { body, 0.02 + rng:NextNumber(0, 0.03), cf })
		-- atmosfer halosu (parlayan nazik qabıq)
		spacePart("Halo" .. i, Vector3.one * pl.size * 1.08, CFrame.new(pos), pl.halo, Enum.Material.Neon, 0.82, Enum.PartType.Ball)
		spacePart("Glow" .. i, Vector3.one * pl.size * 1.22, CFrame.new(pos), pl.halo, Enum.Material.Neon, 0.94, Enum.PartType.Ball)
		if pl.ring then
			local tilt = CFrame.new(pos) * CFrame.Angles(math.rad(rng:NextNumber(14, 28)), 0, math.rad(rng:NextNumber(-20, 20)))
			for k, r in ipairs({ 2.3, 1.95, 1.7 }) do
				spacePart("Ring" .. i .. "_" .. k, Vector3.new(0.6, pl.size * r, pl.size * r), tilt * CFrame.Angles(0, 0, math.rad(90)), pl.ring, Enum.Material.Neon, 0.6 + k * 0.1, Enum.PartType.Cylinder)
			end
		end
	end

	-- uzaq günəş
	local sunPos = center + COSMIC.Sun.offset
	spacePart("Sun", Vector3.one * COSMIC.Sun.size, CFrame.new(sunPos), COSMIC.Sun.color, Enum.Material.Neon, 0, Enum.PartType.Ball)
	spacePart("SunCorona", Vector3.one * COSMIC.Sun.size * 1.35, CFrame.new(sunPos), Color3.fromRGB(255, 190, 110), Enum.Material.Neon, 0.75, Enum.PartType.Ball)
	spacePart("SunCorona2", Vector3.one * COSMIC.Sun.size * 1.8, CFrame.new(sunPos), Color3.fromRGB(255, 150, 80), Enum.Material.Neon, 0.9, Enum.PartType.Ball)

	-- dumanlıq (nebula) buludları
	for i = 1, 7 do
		local a = rng:NextNumber(0, math.pi * 2)
		local r = rng:NextNumber(900, 1300)
		local pos = center + Vector3.new(math.cos(a) * r, rng:NextNumber(250, 700), math.sin(a) * r)
		local col = (i % 2 == 0) and Color3.fromRGB(170, 70, 230) or Color3.fromRGB(60, 140, 255)
		spacePart("Nebula" .. i, Vector3.one * rng:NextNumber(300, 520), CFrame.new(pos), col, Enum.Material.Neon, 0.93, Enum.PartType.Ball)
	end

	-- asteroid kəməri: arenanın ətrafında yavaş fırlanan qayalar
	local asteroids = {}
	for i = 1, COSMIC.AsteroidCount do
		local a = (i / COSMIC.AsteroidCount) * math.pi * 2 + rng:NextNumber(-0.15, 0.15)
		local r = rng:NextNumber(COSMIC.AsteroidRadius[1], COSMIC.AsteroidRadius[2])
		local h = rng:NextNumber(COSMIC.AsteroidHeight[1], COSMIC.AsteroidHeight[2])
		local s = rng:NextNumber(4, 16)
		local rock = spacePart("Asteroid" .. i, Vector3.new(s, s * rng:NextNumber(0.6, 1), s * rng:NextNumber(0.7, 1.2)), CFrame.new(), Color3.fromRGB(rng:NextInteger(80, 120), rng:NextInteger(70, 100), rng:NextInteger(90, 130)), Enum.Material.Slate, 0)
		table.insert(asteroids, { rock, a, r, h, rng:NextNumber(0.01, 0.03), Vector3.new(rng:NextNumber(-1, 1), rng:NextNumber(-1, 1), rng:NextNumber(-1, 1)).Unit, rng:NextNumber(0.2, 0.8) })
	end

	-- ulduz tozu: arenanın ətrafında yanıb-sönən kiçik ulduzlar
	local dust = spacePart("StarDust", Vector3.new(700, 220, 700), CFrame.new(center + Vector3.new(0, 110, 0)), Color3.new(1, 1, 1), Enum.Material.SmoothPlastic, 1)
	local twinkle = Instance.new("ParticleEmitter")
	twinkle.Texture = "rbxasset://textures/particles/sparkles_main.dds"
	twinkle.Shape = Enum.ParticleEmitterShape.Box
	twinkle.ShapeStyle = Enum.ParticleEmitterShapeStyle.Volume
	twinkle.Color = ColorSequence.new(Color3.fromRGB(255, 255, 255), Color3.fromRGB(170, 200, 255))
	twinkle.Size = NumberSequence.new({ NumberSequenceKeypoint.new(0, 0), NumberSequenceKeypoint.new(0.5, 1.4), NumberSequenceKeypoint.new(1, 0) })
	twinkle.Lifetime = NumberRange.new(3, 6)
	twinkle.Rate = 120
	twinkle.Speed = NumberRange.new(0, 0.5)
	twinkle.LightEmission = 1
	twinkle.Parent = dust

	space.Parent = workspace
	jan:Add(space)

	local t0 = os.clock()
	jan:Add(game:GetService("RunService").RenderStepped:Connect(function()
		local t = os.clock() - t0
		for _, sp in ipairs(spinners) do
			sp[1].CFrame = sp[3] * CFrame.Angles(0, t * sp[2], 0)
		end
		for _, as in ipairs(asteroids) do
			local a = as[2] + t * as[5]
			local pos = center + Vector3.new(math.cos(a) * as[3], as[4] + math.sin(t * 0.5 + as[2]) * 4, math.sin(a) * as[3])
			as[1].CFrame = CFrame.new(pos) * CFrame.fromAxisAngle(as[6], t * as[7])
		end
	end))

	-- axan ulduzlar: səmada ara-sıra parlaq iz
	jan:Add(task.spawn(function()
		local srng = Random.new()
		while true do
			task.wait(srng:NextNumber(COSMIC.ShootingStarGap[1], COSMIC.ShootingStarGap[2]))
			local a = srng:NextNumber(0, math.pi * 2)
			local r = srng:NextNumber(300, 700)
			local from = center + Vector3.new(math.cos(a) * r, srng:NextNumber(250, 450), math.sin(a) * r)
			local dir = Vector3.new(srng:NextNumber(-1, 1), srng:NextNumber(-0.5, -0.15), srng:NextNumber(-1, 1)).Unit
			local star = spacePart("ShootingStar", Vector3.one * 2, CFrame.new(from), Color3.fromRGB(220, 235, 255), Enum.Material.Neon, 0, Enum.PartType.Ball)
			local a0 = Instance.new("Attachment"); a0.Position = Vector3.new(0, 0.9, 0); a0.Parent = star
			local a1 = Instance.new("Attachment"); a1.Position = Vector3.new(0, -0.9, 0); a1.Parent = star
			local trail = Instance.new("Trail")
			trail.Attachment0 = a0
			trail.Attachment1 = a1
			trail.Lifetime = 0.6
			trail.LightEmission = 1
			trail.FaceCamera = true
			trail.Color = ColorSequence.new(Color3.fromRGB(200, 220, 255), Color3.fromRGB(150, 110, 255))
			trail.Transparency = NumberSequence.new(0, 1)
			trail.WidthScale = NumberSequence.new(1, 0)
			trail.Parent = star
			local tw = TweenService:Create(star, TweenInfo.new(1.4, Enum.EasingStyle.Linear), { CFrame = CFrame.new(from + dir * 600) })
			tw:Play()
			task.delay(2.2, function()
				star:Destroy()
			end)
		end
	end))
	return jan
end

function M.SetCosmic(owner: string, on: boolean, center: Vector3?)
	cosmicOwners[owner] = on and true or nil
	local any = next(cosmicOwners) ~= nil
	if any and not cosmicJan and center then
		local ok, res = pcall(buildCosmic, center)
		if ok then
			cosmicJan = res
		else
			warn("[BrolyRageCutscene] cosmic: " .. tostring(res))
		end
	elseif not any and cosmicJan then
		cosmicJan:Destroy()
		cosmicJan = nil
	end
end

function M.CosmicCenter(): Vector3?
	local p = M.GetWaypoint(M.Paths.InjuredPosition)
	if not p then return nil end
	return Vector3.new(p.Position.X, tonumber(p:GetAttribute("FloorY")) or p.Position.Y, p.Position.Z)
end

return M
