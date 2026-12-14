-- Opening cutscene səhnəsi (edit mode build):
--   workspace.OpeningSet      = krater (hər dəfə yenidən qurulur) + Origin + Actors (Kaizar / Rion / Gorrum, R15)
--   workspace.CutsceneShots   = Shot01..Shot16 kamera Part-ları (+ uşaq "End" / "Focus")
-- Actors və Shot-lar YALNIZ yoxdursa yaradılır: Studio-da əllə dəyişdiklərin silinmir.
-- Sıfırlamaq üçün: həmin Part-ı / aktyoru sil və bu faylı yenidən saxla.
-- Köhnə ReplicatedFirst.LoadingCutscene silinir (yerinə OpeningCutscene gəlir).
-- Test: Admin Panel > "Opening cutscene" və ya require(Shared.Cutscene.OpeningCutscene).play({ startShot = 13 })
return function()
	local Players = game:GetService("Players")
	local O = CFrame.new(0, 2500, 0)
	local RGB = Color3.fromRGB

	local old = game:GetService("ReplicatedFirst"):FindFirstChild("LoadingCutscene")
	if old then old:Destroy() end

	local function part(props, parent)
		local p = Instance.new("Part")
		p.Anchored = true
		p.TopSurface = Enum.SurfaceType.Smooth
		p.BottomSurface = Enum.SurfaceType.Smooth
		for k, v in props do p[k] = v end
		p.Parent = parent
		return p
	end

	------------------------------------------------------------ səhnə
	local set = workspace:FindFirstChild("OpeningSet")
	if not set then
		set = Instance.new("Model")
		set.Name = "OpeningSet"
		set.Parent = workspace
	end
	for _, n in { "Origin", "Crater" } do
		local o = set:FindFirstChild(n)
		if o then o:Destroy() end
	end
	part({ Name = "Origin", Size = Vector3.new(2, 0.2, 2), CFrame = O, Transparency = 1, CanCollide = false, CanQuery = false }, set)
	set.PrimaryPart = set.Origin

	local crater = Instance.new("Model")
	crater.Name = "Crater"
	-- yer
	part({ Name = "Ground", Shape = Enum.PartType.Cylinder, Size = Vector3.new(4, 320, 320), CFrame = O * CFrame.new(0, -2, 0) * CFrame.Angles(0, 0, math.rad(90)), Material = Enum.Material.Ground, Color = RGB(120, 96, 74) }, crater)
	part({ Name = "CraterFloor", Shape = Enum.PartType.Cylinder, Size = Vector3.new(0.6, 90, 90), CFrame = O * CFrame.new(0, -0.25, -10) * CFrame.Angles(0, 0, math.rad(90)), Material = Enum.Material.Slate, Color = RGB(92, 78, 66) }, crater)
	-- krater divarı (qırıq qayalar halqası)
	local rng = Random.new(7)
	for i = 1, 22 do
		local a = (i / 22) * math.pi * 2
		local r = 48 + rng:NextNumber(-3, 4)
		local h = rng:NextNumber(3, 9)
		part({
			Name = "Rim", Size = Vector3.new(rng:NextNumber(8, 14), h, rng:NextNumber(5, 9)),
			CFrame = O * CFrame.new(math.cos(a) * r, h / 2 - 1, -10 + math.sin(a) * r) * CFrame.Angles(rng:NextNumber(-0.3, 0.3), -a, rng:NextNumber(-0.25, 0.25)),
			Material = Enum.Material.Rock, Color = RGB(104, 86, 70),
		}, crater)
	end
	-- dağılmış daşlar
	for i = 1, 16 do
		local s = rng:NextNumber(1, 3.5)
		part({
			Name = "Rubble", Size = Vector3.new(s * 1.3, s, s),
			CFrame = O * CFrame.new(rng:NextNumber(-38, 38), s / 2 - 0.4, rng:NextNumber(-45, 25)) * CFrame.Angles(rng:NextNumber(0, 3), rng:NextNumber(0, 3), rng:NextNumber(0, 3)),
			Material = Enum.Material.Slate, Color = RGB(110, 96, 84), CanCollide = false,
		}, crater)
	end
	-- uzaqda qırıq sütunlar (siluet)
	for i, v in { { -70, -60, 26 }, { 60, -75, 34 }, { -95, 10, 18 }, { 85, 30, 22 } } do
		part({ Name = "Pillar" .. i, Size = Vector3.new(6, v[3], 6), CFrame = O * CFrame.new(v[1], v[3] / 2 - 1, v[2]) * CFrame.Angles(0, i, math.rad(i * 3)), Material = Enum.Material.Rock, Color = RGB(80, 68, 60) }, crater)
	end
	crater.Parent = set

	------------------------------------------------------------ aktyorlar (R15)
	local actors = set:FindFirstChild("Actors") or Instance.new("Folder")
	actors.Name = "Actors"
	actors.Parent = set

	local function attach(head, name, size, offset, color, material, shape)
		local p = Instance.new("Part")
		p.Name = name
		p.Size = size
		p.Color = color
		p.Material = material or Enum.Material.SmoothPlastic
		if shape then p.Shape = shape end
		p.Anchored = false
		p.Massless = true
		p.CanCollide = false
		p.CanQuery = false
		p.CFrame = head.CFrame * offset
		local w = Instance.new("WeldConstraint")
		w.Part0 = p
		w.Part1 = head
		w.Parent = p
		p.Parent = head.Parent
		return p
	end

	local function makeActor(name, colors, scale, spot, extras)
		if actors:FindFirstChild(name) then return end
		local d = Instance.new("HumanoidDescription")
		d.HeadColor = colors.head
		d.TorsoColor = colors.torso
		d.LeftArmColor, d.RightArmColor = colors.arms, colors.arms
		d.LeftLegColor, d.RightLegColor = colors.legs, colors.legs
		local ok, m = pcall(Players.CreateHumanoidModelFromDescription, Players, d, Enum.HumanoidRigType.R15)
		if not ok or not m then
			warn("[OpeningCutscene build] " .. name .. " rig yaradılmadı: " .. tostring(m))
			return
		end
		m.Name = name
		for _, s in m:GetDescendants() do
			if s:IsA("LuaSourceContainer") then s:Destroy() end
		end
		if scale ~= 1 then m:ScaleTo(scale) end
		local hum = m:FindFirstChildOfClass("Humanoid")
		local root = m:FindFirstChild("HumanoidRootPart")
		hum.DisplayDistanceType = Enum.HumanoidDisplayDistanceType.None
		hum.HealthDisplayType = Enum.HumanoidHealthDisplayType.AlwaysOff
		if not hum:FindFirstChildOfClass("Animator") then Instance.new("Animator").Parent = hum end
		root.Anchored = true
		local height = hum.HipHeight + root.Size.Y / 2
		m:PivotTo(O * CFrame.new(0, height, 0) * spot)
		local head = m:FindFirstChild("Head")
		if head and extras then extras(head) end
		m.Parent = actors
	end

	local function at(x, z, fx, fz)
		return CFrame.lookAt(Vector3.new(x, 0, z), Vector3.new(fx, 0, fz))
	end
	local SKIN = RGB(234, 190, 150)

	-- Kaizar: qürurlu şahzadə, tünd göy döyüş paltarı, dik qara saç, alında möhür
	makeActor("Kaizar", { head = SKIN, torso = RGB(32, 42, 96), arms = RGB(32, 42, 96), legs = RGB(32, 42, 96) }, 1, at(0, 0, 0, -28), function(head)
		local hs = head.Size
		-- yelpic kimi açılan dik tellər: { x, z, əyilmə Z (dərəcə), əyilmə X, hündürlük }
		for i, v in { { 0, 0, 0, 10, 1.0 }, { -0.28, 0.05, 22, 8, 0.85 }, { 0.28, 0.05, -22, 8, 0.85 }, { -0.4, 0.15, 40, 4, 0.6 }, { 0.4, 0.15, -40, 4, 0.6 }, { 0, 0.32, 0, 30, 0.75 } } do
			local h = hs.Y * v[5]
			attach(head, "Hair" .. i, Vector3.new(hs.X * 0.24, h, hs.Z * 0.24),
				CFrame.new(v[1] * hs.X, hs.Y * 0.4, v[2] * hs.Z) * CFrame.Angles(math.rad(v[4]), 0, math.rad(v[3])) * CFrame.new(0, h / 2, 0) * CFrame.Angles(0, math.rad(45), 0),
				RGB(20, 18, 24))
		end
		-- alında "M" yox, sivri saç xətti (widow's peak)
		attach(head, "Peak", Vector3.new(hs.X * 0.3, hs.X * 0.3, hs.Z * 0.1), CFrame.new(0, hs.Y * 0.3, -hs.Z * 0.5) * CFrame.Angles(0, 0, math.rad(45)), RGB(20, 18, 24))
		attach(head, "HairBase", Vector3.new(hs.X * 1.05, hs.Y * 0.28, hs.Z * 1.05), CFrame.new(0, hs.Y * 0.5, 0.08), RGB(20, 18, 24))
		local mark = attach(head, "Mark", Vector3.new(0.22, 0.22, 0.05), CFrame.new(0, hs.Y * 0.05, -hs.Z / 2 - 0.02) * CFrame.Angles(0, 0, math.rad(45)), RGB(255, 40, 60), Enum.Material.Neon)
		mark.Transparency = 1
		-- ağ əlcək / çəkmə
		local m = head.Parent
		for _, n in { "LeftHand", "RightHand", "LeftFoot", "RightFoot" } do
			local p = m:FindFirstChild(n)
			if p then p.Color = RGB(240, 240, 235) end
		end
	end)

	-- Rion: kiçik oğul, bənövşəyi saç, yaşıl köynək
	makeActor("Rion", { head = SKIN, torso = RGB(70, 140, 95), arms = SKIN, legs = RGB(60, 60, 70) }, 0.72, at(8, 6, 5, 3), function(head)
		local hs = head.Size
		attach(head, "Hair", Vector3.new(hs.X * 1.12, hs.Y * 0.6, hs.Z * 1.12), CFrame.new(0, hs.Y * 0.32, 0.06), RGB(175, 150, 225))
		attach(head, "Fringe", Vector3.new(hs.X * 1.05, hs.Y * 0.3, hs.Z * 0.25), CFrame.new(0, hs.Y * 0.2, -hs.Z * 0.45), RGB(175, 150, 225))
	end)

	-- Gorrum: iri çəhrayı canavar, başında antena, belində ağ kəmər (üz = standart face decal)
	local PINK = RGB(255, 150, 195)
	makeActor("Gorrum", { head = PINK, torso = PINK, arms = PINK, legs = RGB(250, 245, 240) }, 1.9, at(0, -28, 0, 0), function(head)
		local hs = head.Size
		attach(head, "Antenna", Vector3.new(hs.Y * 0.55, hs.X * 0.16, hs.X * 0.16), CFrame.new(0, hs.Y * 0.7, 0.15) * CFrame.Angles(math.rad(25), 0, 0) * CFrame.Angles(0, 0, math.rad(90)), PINK, nil, Enum.PartType.Cylinder)
		local m = head.Parent
		local torso = m:FindFirstChild("LowerTorso")
		if torso then
			attach(torso, "Belt", Vector3.new(torso.Size.X * 1.1, torso.Size.Y * 0.35, torso.Size.Z * 1.15), CFrame.new(0, torso.Size.Y * 0.25, 0), RGB(250, 245, 240))
		end
	end)

	------------------------------------------------------------ kamera planları
	local shots = workspace:FindFirstChild("CutsceneShots")
	if not shots then
		shots = Instance.new("Folder")
		shots.Name = "CutsceneShots"
		shots.Parent = workspace
	end

	local function L(x, y, z) return O.Position + Vector3.new(x, y, z) end
	-- { pos, look, endPos?, endLook?, Duration, Hold, FOV, FOVEnd?, Ease?, EaseDir?, Orbit?, Focus? }
	local DEFS = {
		Shot01 = { L(-55, 16, 45), L(0, 4, -14), L(-10, 12, 58), L(0, 4, -14), 4, 0, 50 },
		Shot02 = { L(0, 1.5, -12), L(0, 9, -28), L(0, 2.2, -15.5), L(0, 9.5, -28), 3.5, 0, 60, 57 },
		Shot03 = { L(2.6, 5.4, 7), L(0, 5, -28), L(2.3, 5.3, 5.8), L(0, 5, -28), 3.5, 0, 55 },
		Shot04 = { L(0, 4.75, -5.5), L(0, 4.6, 0), L(0, 4.7, -3.6), L(0, 4.6, 0), 3.5, 0, 40, 36 },
		Shot05 = { L(17, 4, -6), L(6.5, 3, 4.5), nil, nil, 3.5, 0, 45 },
		Shot06 = { L(5.6, 4, 3.6), L(8, 3.2, 6), L(6.2, 3.8, 4.2), L(8, 3.2, 6), 4.5, 0, 35, 32 },
		Shot07 = { L(9.8, 3.6, 4), L(7.6, 3.3, 5.6), L(9.6, 3.6, 4.2), L(7.6, 3.3, 5.6), 3.5, 0, 30 },
		Shot08 = { L(-12, 3, 22), L(8, 4, 6), L(-12, 3, 22), L(8, 40, 6), 3, 0, 55, nil, "Quad", "InOut" },
		Shot09 = { L(1.5, 4.4, 6.5), L(5, 5.2, 3), L(2, 4.5, 6), L(5, 5.4, 3), 3.5, 0, 40 },
		Shot10 = { L(0, 1.2, -9), L(0, 5, 0), L(0, 1.6, -5.5), L(0, 4.8, 0), 3.5, 0, 60, 50, "Quad", "Out" },
		Shot11 = { L(0, 4, -11), L(0, 4, 0), nil, nil, 3.5, 0, 50, nil, "Sine", "InOut", 180, L(0, 4, 0) },
		Shot12 = { L(0, 8.5, -19), L(0, 9, -28), nil, nil, 0.35, 2.15, 70, 55, "Quad", "Out" },
		Shot13 = { L(0, 4.7, -7.5), L(0, 4.65, 0), nil, nil, 2.5, 0, 14, 11 },
		Shot14 = { L(-60, 25, 80), L(0, 6, -10), L(-85, 35, 115), L(0, 6, -10), 3.5, 0, 70, nil, "Quad", "Out" },
		Shot15 = { L(-30, 40, 40), L(0, 0, -10), L(-30, 10, 40), L(0, 2, -10), 4, 0, 50 },
		Shot16 = { L(0, 10, 30), L(0, 60, -60), nil, nil, 5, 0, 50 },
	}

	local function camPart(name, cf, parent, color)
		return part({
			Name = name, Size = Vector3.new(1, 1, 2), CFrame = cf, Color = color, Material = Enum.Material.Neon,
			Transparency = 0.5, CanCollide = false, CanQuery = false, CanTouch = false, CastShadow = false,
		}, parent)
	end

	for name, d in DEFS do
		if not shots:FindFirstChild(name) then
			local p = camPart(name, CFrame.lookAt(d[1], d[2]), shots, RGB(255, 160, 40))
			p:SetAttribute("Duration", d[5])
			p:SetAttribute("Hold", d[6])
			p:SetAttribute("FOV", d[7])
			if d[8] then p:SetAttribute("FOVEnd", d[8]) end
			p:SetAttribute("Ease", d[9] or "Sine")
			p:SetAttribute("EaseDir", d[10] or "InOut")
			p:SetAttribute("Cut", true)
			if d[11] then p:SetAttribute("Orbit", d[11]) end
			if d[3] then
				local e = camPart("End", CFrame.lookAt(d[3], d[4]), p, RGB(80, 200, 255))
				e.Size = Vector3.new(0.7, 0.7, 1.4)
			end
			if d[12] then
				local f = camPart("Focus", CFrame.new(d[12]), p, RGB(255, 60, 200))
				f.Shape = Enum.PartType.Ball
				f.Size = Vector3.one * 0.8
			end
		end
	end
	print("[OpeningCutscene build] OpeningSet + CutsceneShots hazır")
end
