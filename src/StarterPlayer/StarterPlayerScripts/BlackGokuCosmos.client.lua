-- LocalScript: StarterPlayer/StarterPlayerScripts/BlackGokuCosmos (yalnız client)
-- "SOS from the future" arenası və döyüş krateri kosmosdadır. Oyunçu oraya yaxın olanda (yalnız onun ekranında):
--   * göy kosmosa çevrilir: gecə, ulduzlu Sky, atmosfer/duman söndürülür, bənövşəyi işıqlandırma + çəhrayı rəng tonu
--   * kamerada ulduzlar, planetlər (üzüklü nəhəng, mavi planet, ay, dağılmış planet), dumanlıqlar qurulur
--   * döyüş kraterindəki FloatingRocks havada yellənir və yavaş fırlanır
-- Uzaqlaşanda hər şey əvvəlki vəziyyətinə qayıdır. Digər skriptlər üçün: LocalPlayer atributu KFF_InCosmos.
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Lighting = game:GetService("Lighting")
local RunService = game:GetService("RunService")
local TweenService = game:GetService("TweenService")

local CombatFx = require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("CombatFx"))
local player = Players.LocalPlayer
local C = require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("BlackGokuConfig"))

local V = Vector3.new
local RGB = Color3.fromRGB

local function arena(): Instance?
	return workspace:FindFirstChild(C.ArenaName)
end

local function centers(): (Vector3?, Vector3?)
	local a = arena()
	if not a then return nil, nil end
	local o = a:FindFirstChild("Origin") :: BasePart?
	local fz = a:FindFirstChild("FightZone")
	local f = fz and fz:FindFirstChild("FightOrigin") :: BasePart?
	return o and o.Position, f and f.Position
end

---------------------------------------------------------------- kosmos fonu (kamerada, yalnız lokal)
local backdrop: Model? = nil

local function bpart(parent: Instance, name: string, size: Vector3, cf: CFrame, color: Color3, material: Enum.Material, props: { [string]: any }?): Part
	local p = Instance.new("Part")
	p.Name = name
	p.Size = size
	p.CFrame = cf
	p.Color = color
	p.Material = material
	p.Anchored = true
	p.CanCollide = false
	p.CanQuery = false
	p.CanTouch = false
	p.CastShadow = false
	for k, v in pairs(props or {}) do
		(p :: any)[k] = v
	end
	p.Parent = parent
	return p
end

local function buildBackdrop(mid: Vector3): Model
	local rng = Random.new(77)
	local m = Instance.new("Model")
	m.Name = "KFF_Cosmos"
	local BALL = Enum.PartType.Ball
	-- ulduzlar
	local starColors = { RGB(255, 255, 255), RGB(200, 220, 255), RGB(255, 210, 240), RGB(255, 240, 200) }
	for _ = 1, 650 do
		local dir = rng:NextUnitVector()
		local s = rng:NextNumber(2.5, 7)
		bpart(m, "Star", V(s, s, s), CFrame.new(mid + dir * rng:NextNumber(1300, 1700)), starColors[rng:NextInteger(1, #starColors)], Enum.Material.Neon,
			{ Shape = BALL, Transparency = rng:NextNumber(0, 0.35) })
	end
	-- dumanlıqlar (nəhəng, çox şəffaf neon kürələr)
	local nebula = { RGB(255, 80, 190), RGB(150, 70, 230), RGB(70, 90, 220), RGB(255, 120, 220) }
	for i = 1, 9 do
		local dir = (V(rng:NextNumber(-1, 1), rng:NextNumber(-0.3, 0.6), rng:NextNumber(-1, 1))).Unit
		local s = rng:NextNumber(500, 900)
		bpart(m, "Nebula", V(s, s, s), CFrame.new(mid + dir * rng:NextNumber(1450, 1650)), nebula[(i - 1) % #nebula + 1], Enum.Material.Neon,
			{ Shape = BALL, Transparency = rng:NextNumber(0.9, 0.95) })
	end
	-- üzüklü nəhəng planet
	local giantPos = mid + V(-900, 380, -700)
	bpart(m, "GiantPlanet", V(420, 420, 420), CFrame.new(giantPos), RGB(190, 110, 170), Enum.Material.SmoothPlastic, { Shape = BALL })
	bpart(m, "GiantAtmosphere", V(440, 440, 440), CFrame.new(giantPos), RGB(255, 150, 220), Enum.Material.Neon, { Shape = BALL, Transparency = 0.88 })
	local ringCF = CFrame.new(giantPos) * CFrame.Angles(math.rad(70), 0, math.rad(18))
	local n = 72
	for i = 0, n - 1 do
		local a = i / n * math.pi * 2
		for _, r in ipairs({ 330, 370 }) do
			local p = (ringCF * CFrame.new(math.cos(a) * r, 0, math.sin(a) * r)).Position
			bpart(m, "PlanetRing", V(2 * math.pi * r / n + 2, 2, r == 330 and 34 or 22), CFrame.lookAt(p, giantPos, ringCF.UpVector),
				r == 330 and RGB(230, 190, 230) or RGB(170, 130, 210), Enum.Material.Neon, { Transparency = r == 330 and 0.45 or 0.6 })
		end
	end
	-- mavi planet + ay
	local bluePos = mid + V(1100, 160, -500)
	bpart(m, "BluePlanet", V(260, 260, 260), CFrame.new(bluePos), RGB(50, 110, 200), Enum.Material.SmoothPlastic, { Shape = BALL })
	for _ = 1, 7 do
		local d = rng:NextUnitVector()
		bpart(m, "Continent", V(70, 70, 70) * rng:NextNumber(0.6, 1.2), CFrame.new(bluePos + d * 100), RGB(70, 150, 80), Enum.Material.SmoothPlastic, { Shape = BALL })
	end
	bpart(m, "BlueAtmosphere", V(280, 280, 280), CFrame.new(bluePos), RGB(140, 200, 255), Enum.Material.Neon, { Shape = BALL, Transparency = 0.85 })
	bpart(m, "Moon", V(70, 70, 70), CFrame.new(bluePos + V(-230, 120, 140)), RGB(170, 170, 176), Enum.Material.Slate, { Shape = BALL })
	-- dağılmış planet (Zamasu-nun məhv etdiyi gələcək): parçalara bölünmüş kürə
	local brokenPos = mid + V(250, -260, 1250)
	for i = 1, 14 do
		local d = rng:NextUnitVector()
		local s = rng:NextNumber(50, 130)
		bpart(m, "PlanetShard", V(s, s * rng:NextNumber(0.5, 0.9), s * rng:NextNumber(0.6, 1)), CFrame.new(brokenPos + d * rng:NextNumber(60, 170 + i * 6))
			* CFrame.Angles(rng:NextNumber(0, 6.28), rng:NextNumber(0, 6.28), rng:NextNumber(0, 6.28)),
			RGB(90, 70, 80):Lerp(RGB(150, 90, 100), rng:NextNumber()), Enum.Material.Rock)
	end
	bpart(m, "PlanetCore", V(90, 90, 90), CFrame.new(brokenPos), RGB(255, 90, 170), Enum.Material.Neon, { Shape = BALL, Transparency = 0.1 })
	bpart(m, "CoreGlow", V(170, 170, 170), CFrame.new(brokenPos), RGB(255, 120, 200), Enum.Material.Neon, { Shape = BALL, Transparency = 0.82 })
	-- uzaq ulduz (günəş)
	bpart(m, "DistantSun", V(120, 120, 120), CFrame.new(mid + V(600, 900, 1100)), RGB(255, 235, 200), Enum.Material.Neon, { Shape = BALL })
	bpart(m, "SunGlow", V(260, 260, 260), CFrame.new(mid + V(600, 900, 1100)), RGB(255, 200, 150), Enum.Material.Neon, { Shape = BALL, Transparency = 0.85 })
	return m
end

---------------------------------------------------------------- üzən işıq fənərləri (səth tam görünsün)
-- Meydanın və döyüş kraterinin üstündə dairəvi düzülmüş parlayan kristal fənərlər (PointLight, maks. radius 60).
-- Krater: döşəmə r=200, yamac 250-yə qədər. Meydan: qurbangahın zirvəsindən 6 stud aşağı, r=120.
local lights: Model? = nil
local LAMP_WARM = RGB(255, 236, 246)
local LAMP_ROSE = RGB(255, 170, 225)

local function lantern(m: Model, pos: Vector3, color: Color3)
	bpart(m, "LanternCore", V(1.6, 1.6, 1.6), CFrame.new(pos), color, Enum.Material.Neon, { Shape = Enum.PartType.Ball })
	bpart(m, "LanternShell", V(3.4, 3.4, 3.4), CFrame.new(pos), color, Enum.Material.Glass, { Shape = Enum.PartType.Ball, Transparency = 0.75 })
	local holder = bpart(m, "LanternLight", V(0.2, 0.2, 0.2), CFrame.new(pos), color, Enum.Material.SmoothPlastic, { Transparency = 1 })
	local l = Instance.new("PointLight")
	l.Color = color
	l.Range = 60
	l.Brightness = 0.9 -- güclü olanda boss-un üzü ağappaq yanırdı
	l.Shadows = false
	l.Parent = holder
end

-- rings = { { radius, count, extraHeight } }
local function lanternRings(m: Model, center: Vector3, height: number, rings: { { number } })
	for ri, ring in ipairs(rings) do
		local r, n, extra = ring[1], ring[2], ring[3] or 0
		for i = 0, n - 1 do
			local a = i / n * math.pi * 2 + ri * 0.37
			local pos = center + V(math.cos(a) * r, height + extra, math.sin(a) * r)
			lantern(m, pos, (i + ri) % 3 == 0 and LAMP_ROSE or LAMP_WARM)
		end
	end
end

local function buildLights(arenaOrigin: Vector3?, fightOrigin: Vector3?): Model
	local m = Instance.new("Model")
	m.Name = "KFF_CosmosLights"
	if fightOrigin then
		-- krater: mərkəz + 4 halqa (yamac üzərindəki halqa bir az yuxarıda)
		lanternRings(m, fightOrigin, 30, { { 0, 1 }, { 60, 6 }, { 120, 10 }, { 180, 14 }, { 235, 16, 8 } })
	end
	if arenaOrigin then
		-- meydan (qurbangahın ətrafı) + xaraba şəhərin daxili halqası
		lanternRings(m, arenaOrigin + V(0, -6, 0), 28, { { 75, 8 }, { 110, 12 }, { 170, 12, 6 } })
	end
	return m
end

---------------------------------------------------------------- işıqlandırma (girəndə saxlanır, çıxanda qaytarılır)
local LIGHT_PROPS = { "ClockTime", "Brightness", "Ambient", "OutdoorAmbient", "FogStart", "FogEnd", "ExposureCompensation", "EnvironmentDiffuseScale" }
local SPACE = {
	-- (köhnə: Brightness 2, Ambient 70,55,95, OutdoorAmbient 120,95,150, Exposure 0.1, Diffuse 0.3 — çox qaranlıq idi)
	ClockTime = 0, Brightness = 2.6, Ambient = RGB(118, 100, 140), OutdoorAmbient = RGB(170, 145, 195),
	FogStart = 99000, FogEnd = 100000, ExposureCompensation = 0.4, EnvironmentDiffuseScale = 0.55,
}
local saved: { [string]: any } = {}
local savedAtmos: { [Atmosphere]: number } = {}
local movedSkies: { Sky } = {}
local mySky: Sky? = nil
local tint: ColorCorrectionEffect? = nil

local function applySpace()
	for k, v in pairs(SPACE) do
		pcall(function() (Lighting :: any)[k] = v end)
	end
	for _, d in ipairs(Lighting:GetChildren()) do
		if d:IsA("Atmosphere") and d.Density > 0 then
			if savedAtmos[d] == nil then
				savedAtmos[d] = d.Density
				d:SetAttribute("KFF_BaseDensity", d.Density)
			end
			d.Density = 0
		elseif d:IsA("Sky") and d ~= mySky then
			table.insert(movedSkies, d)
			d.Parent = nil
		end
	end
end

local function enter()
	player:SetAttribute("KFF_InCosmos", true)
	for _, k in ipairs(LIGHT_PROPS) do
		local ok, v = pcall(function() return (Lighting :: any)[k] end)
		if ok then
			saved[k] = v
			Lighting:SetAttribute("KFF_Base" .. k, v) -- kosmosdayken başlayan kino əsl işığı buradan oxuyur
		end
	end
	mySky = Instance.new("Sky")
	mySky.Name = "KFF_SpaceSky"
	mySky.StarCount = 5000
	mySky.CelestialBodiesShown = false
	applySpace()
	mySky.Parent = Lighting
	tint = Instance.new("ColorCorrectionEffect")
	tint.Name = "KFF_FutureTint"
	tint.TintColor = Color3.new(1, 1, 1)
	tint.Parent = Lighting
	TweenService:Create(tint, TweenInfo.new(1.2, Enum.EasingStyle.Sine), { TintColor = RGB(255, 225, 242), Saturation = 0.05, Contrast = 0.12 }):Play()
	local a, f = centers()
	if a and not backdrop then
		backdrop = buildBackdrop(f and (a + f) / 2 or a)
	end
	if backdrop then backdrop.Parent = workspace.CurrentCamera end
	if a and not lights then
		lights = buildLights(a, f)
	end
	if lights then lights.Parent = workspace end
end

local function leave()
	player:SetAttribute("KFF_InCosmos", false)
	for k, v in pairs(saved) do
		pcall(function() (Lighting :: any)[k] = v end)
		Lighting:SetAttribute("KFF_Base" .. k, nil)
	end
	saved = {}
	for atm, d in pairs(savedAtmos) do
		atm:SetAttribute("KFF_BaseDensity", nil)
		if atm.Parent then atm.Density = d end
	end
	savedAtmos = {}
	for _, s in ipairs(movedSkies) do
		s.Parent = Lighting
	end
	movedSkies = {}
	if mySky then mySky:Destroy() mySky = nil end
	if tint then tint:Destroy() tint = nil end
	if backdrop then backdrop.Parent = nil end
	if lights then lights.Parent = nil end
end

---------------------------------------------------------------- üzən qayalar
type Rock = { p: BasePart, base: CFrame, kids: { { BasePart | CFrame } }, bob: number, speed: number, spin: number, phase: number, half: number, off: Vector3 }
local rocks: { Rock }? = nil

local function collectRocks(): { Rock }
	local list = {}
	local a = arena()
	local fz = a and a:FindFirstChild("FightZone")
	local folder = fz and fz:FindFirstChild("FloatingRocks")
	if not folder then return list end
	local rng = Random.new(5)
	for _, p in ipairs(folder:GetChildren()) do
		if p:IsA("BasePart") then
			local kids = {}
			for _, k in ipairs(p:GetChildren()) do
				if k:IsA("BasePart") then table.insert(kids, { k, p.CFrame:ToObjectSpace(k.CFrame) }) end
			end
			table.insert(list, {
				p = p, base = p.CFrame, kids = kids,
				bob = tonumber(p:GetAttribute("Bob")) or 3, speed = tonumber(p:GetAttribute("Speed")) or 0.5,
				spin = tonumber(p:GetAttribute("Spin")) or 0.1, phase = rng:NextNumber(0, math.pi * 2),
				half = p.Size.Magnitude / 2, off = Vector3.zero,
			})
		end
	end
	return list
end

-- Boss (~33 stud) qayaların hündürlüyündədir: qayalar ondan kənara itələnir, kinoda isə bütün səhnə boşaldılır.
local BODY_R = 15      -- boss gövdəsi + qolları
local BODY_UP = 32     -- gövdə mərkəzindən yuxarı / aşağı
local SCENE_R = 82     -- Rose kinosunda kameranın dövrə vurduğu sahə
local solids: { BasePart }? = nil

local function collectSolids(): { BasePart }
	local list = {}
	local a = arena()
	local fz = a and a:FindFirstChild("FightZone")
	for _, p in ipairs(fz and fz:GetChildren() or {}) do
		if p:IsA("BasePart") and (p.Name == "SkyPlatform" or p.Name == "SkyPlatformUnder" or p.Name == "BrokenPillar") then table.insert(list, p) end
	end
	return list
end

-- qaytarır: mərkəz, radius, şaquli hədd (kinoda sonsuz), kino gedirmi
local function clearZone(): (Vector3?, number, number, boolean)
	local scene = workspace:FindFirstChild("KFF_RoseCutscene")
	local c = scene and scene:GetAttribute("Center")
	if typeof(c) == "Vector3" then return c, SCENE_R, math.huge, true end
	local m = CombatFx.getBossModel()
	if m and m.Parent and m.PrimaryPart then return m.PrimaryPart.Position, BODY_R, BODY_UP, false end
	return nil, 0, 0, false
end

local function pushOut(pos: Vector3, half: number, c: Vector3?, r: number, up: number): Vector3
	if not c or math.abs(pos.Y - c.Y) > up + half then return Vector3.zero end
	local d = V(pos.X - c.X, 0, pos.Z - c.Z)
	local need = r + half
	if d.Magnitude >= need then return Vector3.zero end
	local dir = d.Magnitude > 0.1 and d.Unit or Vector3.xAxis
	return dir * (need - d.Magnitude)
end

local function fadeSolids(c: Vector3?, r: number, up: number, scene: boolean)
	if not solids then solids = collectSolids() end
	for _, p in ipairs(solids :: { BasePart }) do
		local hit = pushOut(p.Position, p.Size.Magnitude / 2, c, r, up) ~= Vector3.zero
		p.LocalTransparencyModifier = hit and (scene and 1 or 0.7) or 0
	end
end

local function resetRocks()
	fadeSolids(nil, 0, 0, false)
	for _, r in ipairs(rocks or {}) do
		if r.p.Parent then
			r.p.CFrame = r.base
			for _, k in ipairs(r.kids) do (k[1] :: BasePart).CFrame = r.base * (k[2] :: CFrame) end
		end
	end
end

---------------------------------------------------------------- vəziyyət
local inside = false

RunService.RenderStepped:Connect(function(dt: number)
	if not inside then return end
	if not rocks then rocks = collectRocks() end
	local t = os.clock()
	local c, rad, up, scene = clearZone()
	fadeSolids(c, rad, up, scene)
	local k = scene and 1 or 1 - math.exp(-dt * 10)
	for _, r in ipairs(rocks :: { Rock }) do
		if r.p.Parent then
			r.off = r.off:Lerp(pushOut(r.base.Position, r.half + r.bob, c, rad, up), k)
			local cf = (r.base + r.off) * CFrame.new(0, math.sin(t * r.speed + r.phase) * r.bob, 0) * CFrame.Angles(t * r.spin * 0.4, t * r.spin, 0)
			r.p.CFrame = cf
			for _, k in ipairs(r.kids) do (k[1] :: BasePart).CFrame = cf * (k[2] :: CFrame) end
		end
	end
end)

while true do
	task.wait(0.5)
	local a, f = centers()
	local char = player.Character
	local hrp = char and char:FindFirstChild("HumanoidRootPart") :: BasePart?
	local now = false
	if hrp then
		if a and (hrp.Position - a).Magnitude < C.ArenaRadius then now = true end
		if f and (hrp.Position - f).Magnitude < C.FightRadius then now = true end
	end
	if now ~= inside then
		inside = now
		if inside then
			enter()
		else
			leave()
			resetRocks()
		end
	elseif inside then
		applySpace() -- başqa skript (gün/gecə və s.) işığı dəyişsə, kosmosu saxla
	end
end
