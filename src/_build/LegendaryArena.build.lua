-- Legendary Super Saiyan boss arenası: workspace.LegendaryArena (köhnəsini silir, idempotent).
-- Xəritədən çox uzaqda, havada üzən dağılmış ərazi: kraterli zəmin, qırıq sütunlar, daşlar, yanğın + tüstü, kül.
-- Markerlər (görünməz): "Origin" = bossun yeri (boss -Z-ə baxır), "Entry" = oyunçunun girişi (bossa baxır).
-- LegendaryBossService (server) bu markerləri oxuyur, cutscene (client) Origin-ə görə qurulur.
local ORIGIN = Vector3.new(2400, 220, -2400)
local RADIUS = 150

local RGB = Color3.fromRGB
local V = Vector3.new
local AXIS_Y = CFrame.Angles(0, 0, math.pi / 2)

return function()
	local old = workspace:FindFirstChild("LegendaryArena")
	if old then old:Destroy() end

	local rng = Random.new(1337)
	local model = Instance.new("Model")
	model.Name = "LegendaryArena"
	local O = CFrame.new(ORIGIN)
	local function at(x: number, y: number, z: number): CFrame
		return O * CFrame.new(x, y, z)
	end

	local function part(name: string, size: Vector3, cf: CFrame, color: Color3, material: Enum.Material, props: { [string]: any }?)
		local p = Instance.new("Part")
		p.Name = name
		p.Size = size
		p.CFrame = cf
		p.Color = color
		p.Material = material
		p.Anchored = true
		p.TopSurface = Enum.SurfaceType.Smooth
		p.BottomSurface = Enum.SurfaceType.Smooth
		for k, v in pairs(props or {}) do
			(p :: any)[k] = v
		end
		p.Parent = model
		return p
	end
	local CYL = { Shape = Enum.PartType.Cylinder }

	---------------------------------------------------------------- zəmin (üzən qaya adası)
	part("Ground", V(14, RADIUS * 2 + 20, RADIUS * 2 + 20), at(0, -7, 0) * AXIS_Y, RGB(84, 70, 58), Enum.Material.Ground, CYL)
	for i, d in ipairs({ 300, 230, 150, 70 }) do
		part("Underside", V(26, d, d), at(0, -14 - i * 22, 0) * AXIS_Y, RGB(58, 48, 42), Enum.Material.Rock, CYL)
	end
	-- yanıq krater
	part("Scorch", V(0.2, 52, 52), at(0, 0.05, 0) * AXIS_Y, RGB(40, 33, 30), Enum.Material.Slate, { Shape = Enum.PartType.Cylinder, CanCollide = false })
	part("ScorchInner", V(0.22, 24, 24), at(0, 0.08, 0) * AXIS_Y, RGB(24, 20, 19), Enum.Material.Basalt, { Shape = Enum.PartType.Cylinder, CanCollide = false })

	-- krater kənarındakı qalxmış plitələr
	for i = 0, 17 do
		local a = i / 18 * math.pi * 2 + rng:NextNumber(-0.08, 0.08)
		local r = rng:NextNumber(21, 25)
		local pos = (O * CFrame.new(math.cos(a) * r, 0.4, math.sin(a) * r)).Position
		local cf = CFrame.lookAt(pos, ORIGIN + V(0, 0.4, 0)) * CFrame.Angles(math.rad(rng:NextNumber(18, 34)), 0, math.rad(rng:NextNumber(-10, 10)))
		part("CraterSlab", V(rng:NextNumber(5, 9), rng:NextNumber(1.6, 3.2), rng:NextNumber(3, 5.5)), cf,
			RGB(70, 60, 52):Lerp(RGB(40, 34, 30), rng:NextNumber()), Enum.Material.Slate)
	end

	---------------------------------------------------------------- daşlar (giriş yolu boş qalır)
	for _ = 1, 80 do
		local a = rng:NextNumber(0, math.pi * 2)
		local r = rng:NextNumber(28, RADIUS - 8)
		local x, z = math.cos(a) * r, math.sin(a) * r
		if not (math.abs(x) < 12 and z < -20) then
			local s = rng:NextNumber(1, 6.5)
			part("Rubble", V(s * rng:NextNumber(0.8, 1.6), s * rng:NextNumber(0.5, 1.1), s * rng:NextNumber(0.8, 1.5)),
				at(x, s * 0.3, z) * CFrame.Angles(rng:NextNumber(-0.5, 0.5), rng:NextNumber(0, 6.28), rng:NextNumber(-0.5, 0.5)),
				RGB(92, 80, 70):Lerp(RGB(52, 45, 40), rng:NextNumber()), rng:NextNumber() < 0.5 and Enum.Material.Rock or Enum.Material.Basalt)
		end
	end

	---------------------------------------------------------------- qırıq sütunlar + yıxılmış hissələr
	for i = 0, 8 do
		local a = i / 9 * math.pi * 2 + 0.3
		local r = rng:NextNumber(42, 78)
		local x, z = math.cos(a) * r, math.sin(a) * r
		if not (math.abs(x) < 14 and z < -20) then
			local h = rng:NextNumber(8, 24)
			local tilt = CFrame.Angles(math.rad(rng:NextNumber(-10, 10)), rng:NextNumber(0, 6.28), math.rad(rng:NextNumber(-10, 10)))
			local base = at(x, 0, z) * tilt
			local col = RGB(128, 118, 108):Lerp(RGB(90, 82, 76), rng:NextNumber())
			part("Pillar", V(4, h, 4), base * CFrame.new(0, h / 2, 0), col, Enum.Material.Concrete)
			part("PillarBase", V(5.6, 1.6, 5.6), base * CFrame.new(0, 0.8, 0), col:Lerp(RGB(60, 55, 50), 0.3), Enum.Material.Concrete)
			local w = Instance.new("WedgePart")
			w.Name = "PillarBreak"
			w.Size = V(4, rng:NextNumber(1.5, 3.5), 4)
			w.CFrame = base * CFrame.new(0, h + w.Size.Y / 2, 0) * CFrame.Angles(0, rng:NextNumber(0, 6.28), 0)
			w.Color = col
			w.Material = Enum.Material.Concrete
			w.Anchored = true
			w.Parent = model
			-- yerə düşmüş seqmentlər
			for _ = 1, 2 do
				local l = rng:NextNumber(4, 8)
				part("PillarChunk", V(3.8, l, 3.8),
					base * CFrame.new(rng:NextNumber(-7, 7), 1.9, rng:NextNumber(-7, 7)) * CFrame.Angles(math.pi / 2, rng:NextNumber(0, 6.28), 0) * CFrame.Angles(0, 0, rng:NextNumber(0, 6.28)),
					col, Enum.Material.Concrete)
			end
		end
	end

	---------------------------------------------------------------- dağılmış divarlar
	for i = 0, 5 do
		local a = i / 6 * math.pi * 2 + 1.1
		local r = rng:NextNumber(95, 125)
		local pos = (O * CFrame.new(math.cos(a) * r, 0, math.sin(a) * r)).Position
		local cf = CFrame.lookAt(pos, ORIGIN) * CFrame.Angles(0, math.pi / 2, 0)
		local len = rng:NextNumber(14, 26)
		for k = 0, 3 do
			local h = rng:NextNumber(3, 12)
			part("RuinWall", V(len / 4, h, 2.2), cf * CFrame.new((k - 1.5) * len / 4, h / 2, 0), RGB(118, 96, 82), Enum.Material.Brick)
		end
	end

	---------------------------------------------------------------- yanğın + tüstü
	for i = 0, 7 do
		local a = i / 8 * math.pi * 2 + 0.7
		local r = rng:NextNumber(32, 110)
		local x, z = math.cos(a) * r, math.sin(a) * r
		local ember = part("Embers", V(4, 1.2, 4), at(x, 0.6, z) * CFrame.Angles(0, rng:NextNumber(0, 6.28), 0), RGB(36, 26, 22), Enum.Material.CrackedLava)
		local fire = Instance.new("Fire")
		fire.Size = rng:NextNumber(4, 7)
		fire.Heat = 7
		fire.Color = RGB(255, 120, 40)
		fire.SecondaryColor = RGB(255, 40, 10)
		fire.Parent = ember
		local smoke = Instance.new("Smoke")
		smoke.Color = RGB(45, 40, 38)
		smoke.Opacity = 0.18
		smoke.RiseVelocity = 5
		smoke.Size = 8
		smoke.Parent = ember
		local light = Instance.new("PointLight")
		light.Color = RGB(255, 130, 60)
		light.Range = 18
		light.Brightness = 1.4
		light.Parent = ember
	end

	---------------------------------------------------------------- düşən kül (həmişə)
	local ash = part("AshSky", V(RADIUS * 2, 1, RADIUS * 2), at(0, 55, 0), RGB(0, 0, 0), Enum.Material.SmoothPlastic,
		{ Transparency = 1, CanCollide = false, CanQuery = false, CanTouch = false, CastShadow = false })
	local pe = Instance.new("ParticleEmitter")
	pe.Name = "Ash"
	pe.EmissionDirection = Enum.NormalId.Bottom
	pe.Rate = 45
	pe.Lifetime = NumberRange.new(12, 18)
	pe.Speed = NumberRange.new(1, 3)
	pe.Acceleration = V(0.6, -0.8, 0.3)
	pe.Size = NumberSequence.new(0.18, 0.1)
	pe.Color = ColorSequence.new(RGB(170, 165, 160), RGB(90, 86, 82))
	pe.Transparency = NumberSequence.new({ NumberSequenceKeypoint.new(0, 1), NumberSequenceKeypoint.new(0.1, 0.2), NumberSequenceKeypoint.new(1, 1) })
	pe.Rotation = NumberRange.new(0, 360)
	pe.RotSpeed = NumberRange.new(-90, 90)
	pe.SpreadAngle = Vector2.new(25, 25)
	pe.Parent = ash

	---------------------------------------------------------------- görünməz sərhəd (adadan düşmək olmur)
	-- Zəmin diski RADIUS+10 (160) radiusundadır; divar onun KƏNARINDA (158) olmalıdır ki, oyunçu boşluğa düşməsin.
	-- Divar tam qapalı halqa: 40 seqment, qalın (4), hündür (140), görünməz, toqquşur.
	local WALL_R = RADIUS + 8
	local WALL_SEG = 40
	for i = 0, WALL_SEG - 1 do
		local a = i / WALL_SEG * math.pi * 2
		local pos = (O * CFrame.new(math.cos(a) * WALL_R, 60, math.sin(a) * WALL_R)).Position
		part("Boundary", V(2 * math.pi * WALL_R / WALL_SEG + 3, 140, 4), CFrame.lookAt(pos, V(ORIGIN.X, pos.Y, ORIGIN.Z)), RGB(0, 0, 0),
			Enum.Material.SmoothPlastic, { Transparency = 1, CanQuery = false, CastShadow = false, CanCollide = true })
	end

	---------------------------------------------------------------- markerlər
	local function marker(name: string, cf: CFrame)
		part(name, V(1, 1, 1), cf, RGB(0, 255, 0), Enum.Material.SmoothPlastic,
			{ Transparency = 1, CanCollide = false, CanQuery = false, CanTouch = false, CastShadow = false })
	end
	marker("Origin", O) -- boss -Z-ə (girişə) baxır
	local entryPos = (O * CFrame.new(0, 0, -78)).Position
	marker("Entry", CFrame.lookAt(entryPos, V(ORIGIN.X, entryPos.Y, ORIGIN.Z)))

	model.Parent = workspace
	print(("[LegendaryArena] built at (%.0f, %.0f, %.0f)"):format(ORIGIN.X, ORIGIN.Y, ORIGIN.Z))
end
