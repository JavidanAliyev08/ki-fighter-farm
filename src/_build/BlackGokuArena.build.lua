-- ModuleScript (src/_build/BlackGokuArena.build.lua): "SOS from the future" boss arenası -> workspace.BlackGokuArena.
-- Edit rejimində bir dəfə işləyir, idempotent (köhnəsini silir). Xəritədən çox uzaqda, havada üzən geniş ada.
-- Mövzu: dağılmış gələcək (Future Trunks dövrü) — xaraba West City göydələnləri, Capsule Corp günbəzinin qalığı,
-- yıxılmış estakada, qəzaya uğramış kapsul maşınlar, çəhrayı (Rosé) alovlar, göydə zaman yarığı, Trunks-ın "HOPE!!"
-- zaman maşını. Mərkəz: Kami's Lookout üslubunda ağ mərmər meydan + 3 pilləli ritual qurbangahı, 7 Dragon Ball postamenti,
-- heptaqram (7 guşəli ulduz) enerji xətləri, 7 obelisk.
-- Markerlər (görünməz): Origin (qurbangahın üstü, mərkəz), Entry (giriş, mərkəzə baxır), BossSpawn, Altar (prompt),
-- BallSlots.Slot1..7 (topların yeri), RitualBeam (çağırışda görünür), ReturnPad (evə qayıdış prompt-u).
-- FightZone: kosmosda üzən dağılmış krater (boss fight), FightOrigin / FightBossSpawn / FightSpawns.Spawn1..8 /
-- ReturnPad, FloatingRocks (client yellədir). Kosmos fonu (ulduzlar, planetlər, dumanlıq) client-dədir: BlackGokuCosmos.client.lua.
-- Server: ServerScriptService/Modules/BlackGokuService. Client: BlackGokuAltar.client.lua.

local ORIGIN = Vector3.new(-2600, 260, 2600)
local FIGHT = ORIGIN + Vector3.new(760, 120, 640) -- döyüş krateri (kosmosda, arenadan görünür)
local R = 400 -- adanın radiusu (Broly arenası 150)
local PY = 0.6 -- meydanın üst səthi
local TOP = PY + 6 -- qurbangahın ən üst pilləsi
local PLAZA_R = 120

local RGB = Color3.fromRGB
local V = Vector3.new
local rad = math.rad
local AXIS_Y = CFrame.Angles(0, 0, math.pi / 2) -- silindri dik qoyur

local ROSE = RGB(255, 80, 190)
local ROSE_SOFT = RGB(255, 150, 220)
local VIOLET = RGB(150, 70, 230)
local MARBLE = RGB(226, 221, 212)
local OBSIDIAN = RGB(38, 32, 46)
local CONCRETE = RGB(118, 114, 112)
local ASPHALT = RGB(46, 45, 50)
local SCORCH = RGB(72, 62, 60)
local DB_ORANGE = RGB(255, 150, 30)

return function()
	local old = workspace:FindFirstChild("BlackGokuArena")
	if old then old:Destroy() end

	local rng = Random.new(2049)
	local model = Instance.new("Model")
	model.Name = "BlackGokuArena"
	local O = CFrame.new(ORIGIN)
	local function at(x: number, y: number, z: number): CFrame
		return O * CFrame.new(x, y, z)
	end
	local function wpos(x: number, y: number, z: number): Vector3
		return (O * CFrame.new(x, y, z)).Position
	end

	local function folder(name: string, parent: Instance?): Folder
		local f = Instance.new("Folder")
		f.Name = name
		f.Parent = parent or model
		return f
	end

	local function part(parent: Instance, name: string, size: Vector3, cf: CFrame, color: Color3, material: Enum.Material, props: { [string]: any }?): Part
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
		p.Parent = parent
		return p
	end
	local function wedge(parent: Instance, name: string, size: Vector3, cf: CFrame, color: Color3, material: Enum.Material): WedgePart
		local w = Instance.new("WedgePart")
		w.Name = name
		w.Size = size
		w.CFrame = cf
		w.Color = color
		w.Material = material
		w.Anchored = true
		w.Parent = parent
		return w
	end
	local CYL = { Shape = Enum.PartType.Cylinder }
	local BALL = { Shape = Enum.PartType.Ball }
	local GLOW = { CanCollide = false, CanQuery = false, CanTouch = false, CastShadow = false }
	local function glow(extra: { [string]: any }?): { [string]: any }
		local t = table.clone(GLOW)
		for k, v in pairs(extra or {}) do t[k] = v end
		return t
	end
	local function light(parent: Instance, color: Color3, range: number, brightness: number)
		local l = Instance.new("PointLight")
		l.Color = color
		l.Range = range
		l.Brightness = brightness
		l.Shadows = false
		l.Parent = parent
		return l
	end
	-- iki nöqtə arası düz zolaq (y hündürlüyündə)
	local function strip(parent: Instance, name: string, x1: number, z1: number, x2: number, z2: number, y: number, width: number, thick: number, color: Color3, material: Enum.Material, props: { [string]: any }?)
		local a, b = wpos(x1, y, z1), wpos(x2, y, z2)
		local len = (b - a).Magnitude
		return part(parent, name, V(width, thick, len), CFrame.lookAt((a + b) / 2, b), color, material, props)
	end
	-- seqmentli halqa (dairəvi neon xətt və ya divar)
	local function ring(parent: Instance, name: string, r: number, y: number, width: number, thick: number, n: number, color: Color3, material: Enum.Material, props: { [string]: any }?, cx: number?, cz: number?)
		local len = 2 * math.pi * r / n + 0.15
		local ox, oz = cx or 0, cz or 0
		for i = 0, n - 1 do
			local a = i / n * math.pi * 2
			local pos = wpos(ox + math.cos(a) * r, y, oz + math.sin(a) * r)
			part(parent, name, V(len, thick, width), CFrame.lookAt(pos, wpos(ox, y, oz)), color, material, props)
		end
	end
	-- dairəvi yer tutma siyahısı (obyektlər üst-üstə düşməsin)
	local occupied: { { number } } = {}
	local function free(x: number, z: number, r: number): boolean
		for _, o in ipairs(occupied) do
			if (x - o[1]) ^ 2 + (z - o[2]) ^ 2 < (r + o[3]) ^ 2 then return false end
		end
		return true
	end
	local function occupy(x: number, z: number, r: number)
		table.insert(occupied, { x, z, r })
	end
	-- giriş dəhlizi (-Z) və iki yol boş qalır
	local function inCorridor(x: number, z: number, pad: number): boolean
		if math.abs(x) < 36 + pad and z < -60 then return true end
		if math.abs(x) < 12 + pad or math.abs(z) < 12 + pad then return true end
		return false
	end

	---------------------------------------------------------------- 1. ada: zəmin + alt qatlar + sıldırım
	local island = folder("Island")
	part(island, "Ground", V(16, R * 2 + 24, R * 2 + 24), at(0, -8, 0) * AXIS_Y, SCORCH, Enum.Material.Ground, CYL)
	for i, d in ipairs({ 900, 780, 640, 480, 300 }) do
		part(island, "Underside", V(30, d, d), at(0, -18 - i * 26, 0) * AXIS_Y, RGB(58, 48, 46):Lerp(RGB(36, 30, 32), i / 5), Enum.Material.Rock, CYL)
	end
	-- aşağı sallanan qaya sünbülləri
	for _ = 1, 34 do
		local a, r = rng:NextNumber(0, math.pi * 2), rng:NextNumber(30, R - 20)
		local depth = 30 + (1 - r / R) * 110
		local h = rng:NextNumber(18, 46)
		part(island, "HangingRock", V(rng:NextNumber(8, 18), h, rng:NextNumber(8, 18)),
			at(math.cos(a) * r, -depth - h / 2 + 10, math.sin(a) * r) * CFrame.Angles(rng:NextNumber(-0.25, 0.25), rng:NextNumber(0, 6.28), rng:NextNumber(-0.25, 0.25)),
			RGB(50, 42, 42), Enum.Material.Rock)
	end
	-- kənar boyunca qayalar (sıldırım görünüşü)
	for i = 0, 71 do
		local a = i / 72 * math.pi * 2 + rng:NextNumber(-0.03, 0.03)
		local r = R + rng:NextNumber(-6, 6)
		local s = rng:NextNumber(10, 20)
		if not (math.abs(math.cos(a) * r) < 30 and math.sin(a) < 0) then -- giriş tərəfində alçaq
			part(island, "RimRock", V(s, rng:NextNumber(6, 16), s * rng:NextNumber(0.8, 1.4)),
				at(math.cos(a) * r, rng:NextNumber(-6, 2), math.sin(a) * r) * CFrame.Angles(rng:NextNumber(-0.3, 0.3), rng:NextNumber(0, 6.28), rng:NextNumber(-0.3, 0.3)),
				RGB(78, 66, 62):Lerp(RGB(48, 40, 40), rng:NextNumber()), Enum.Material.Slate)
		end
	end

	---------------------------------------------------------------- 2. meydan (Kami's Lookout ağ mərməri) + yollar
	local plaza = folder("Plaza")
	part(plaza, "PlazaFloor", V(PY, PLAZA_R * 2, PLAZA_R * 2), at(0, PY / 2, 0) * AXIS_Y, MARBLE, Enum.Material.Marble, CYL)
	-- daş naxışı: radial xətlər + konsentrik halqalar (səthdən bir az yuxarı -> z-fighting yoxdur)
	for i = 0, 23 do
		local a = i / 24 * math.pi * 2
		strip(plaza, "TileLine", math.cos(a) * 50, math.sin(a) * 50, math.cos(a) * (PLAZA_R - 1), math.sin(a) * (PLAZA_R - 1), PY + 0.03, 0.25, 0.06, RGB(170, 162, 150), Enum.Material.Marble, glow())
	end
	for _, r in ipairs({ 70, 90, 110 }) do
		ring(plaza, "TileRing", r, PY + 0.03, 0.3, 0.06, 48, RGB(170, 162, 150), Enum.Material.Marble, glow())
	end
	ring(plaza, "PlazaEdge", PLAZA_R - 0.6, PY + 0.3, 1.4, 0.6, 96, RGB(196, 188, 176), Enum.Material.Marble)
	ring(plaza, "PlazaRoseLine", 56, PY + 0.05, 0.6, 0.08, 56, ROSE, Enum.Material.Neon, glow({ Transparency = 0.2 }))
	-- meydanda çatlar
	for _ = 1, 14 do
		local a, r = rng:NextNumber(0, math.pi * 2), rng:NextNumber(60, PLAZA_R - 6)
		local x, z = math.cos(a) * r, math.sin(a) * r
		local b = a + rng:NextNumber(-1.2, 1.2)
		local l = rng:NextNumber(4, 10)
		strip(plaza, "Crack", x, z, x + math.cos(b) * l, z + math.sin(b) * l, PY + 0.04, rng:NextNumber(0.25, 0.5), 0.06, RGB(60, 52, 50), Enum.Material.Slate, glow())
	end
	occupy(0, 0, PLAZA_R + 6)

	-- iki kəsişən asfalt yol (meydandan kənara)
	local roads = folder("Roads")
	for _, dir in ipairs({ { 1, 0 }, { -1, 0 }, { 0, 1 }, { 0, -1 } }) do
		local x1, z1 = dir[1] * (PLAZA_R - 2), dir[2] * (PLAZA_R - 2)
		local x2, z2 = dir[1] * (R - 8), dir[2] * (R - 8)
		strip(roads, "Road", x1, z1, x2, z2, 0.15, 20, 0.3, ASPHALT, Enum.Material.Asphalt)
		-- qırıq ağ-sarı xətlər
		local len = R - PLAZA_R - 10
		for k = 0, math.floor(len / 10) - 1 do
			if rng:NextNumber() < 0.8 then
				local s = PLAZA_R + 2 + k * 10
				strip(roads, "RoadDash", dir[1] * s, dir[2] * s, dir[1] * (s + 5), dir[2] * (s + 5), 0.32, 0.6, 0.05, RGB(220, 190, 70), Enum.Material.SmoothPlastic, glow())
			end
		end
	end

	---------------------------------------------------------------- 3. ritual qurbangahı (mərkəz)
	local altar = folder("Altar")
	local tiers = { { r = 46, top = PY + 2 }, { r = 36, top = PY + 4 }, { r = 26, top = TOP } }
	for i, t in ipairs(tiers) do
		local h = 2
		part(altar, "Tier" .. i, V(h, t.r * 2, t.r * 2), at(0, t.top - h / 2, 0) * AXIS_Y, OBSIDIAN:Lerp(RGB(60, 50, 70), i / 4), Enum.Material.Slate, CYL)
		-- kənar boyunca çəhrayı parıltı + qızılı haşiyə
		ring(altar, "TierGlow", t.r - 0.5, t.top + 0.04, 0.5, 0.08, 56, ROSE, Enum.Material.Neon, glow({ Transparency = 0.15 }))
		ring(altar, "TierTrim", t.r + 0.15, t.top - h / 2, 0.35, h + 0.1, 56, RGB(200, 160, 70), Enum.Material.Metal)
	end
	-- 4 tərəfdən pilləkənlər (meydandan zirvəyə)
	local STEPS, S_OUT, S_IN = 10, 62, 26
	local stepDepth = (S_OUT - S_IN) / STEPS
	local rise = (TOP - PY) / STEPS
	for side = 0, 3 do
		local yaw = side * math.pi / 2
		local basis = at(0, 0, 0) * CFrame.Angles(0, yaw, 0)
		for k = 1, STEPS do
			local topK = PY + k * rise
			local rc = S_OUT - (k - 0.5) * stepDepth
			part(altar, "Step", V(12, topK - PY + 0.01, stepDepth), basis * CFrame.new(0, PY + (topK - PY) / 2, -rc), RGB(70, 62, 78), Enum.Material.Slate)
			part(altar, "StepEdge", V(12, 0.06, 0.25), basis * CFrame.new(0, topK + 0.03, -(rc + stepDepth / 2 - 0.15)), ROSE_SOFT, Enum.Material.Neon, glow({ Transparency = 0.35 }))
		end
		-- pilləkən yanlarında çəhrayı alovlu manqallar
		for _, sx in ipairs({ -1, 1 }) do
			local bcf = basis * CFrame.new(sx * 9, PY, -(S_OUT + 2))
			part(altar, "BrazierBase", V(3, 2.4, 3), bcf * CFrame.new(0, 1.2, 0), OBSIDIAN, Enum.Material.Slate)
			part(altar, "BrazierStem", V(3.2, 1.2, 1.2), bcf * CFrame.new(0, 4, 0) * AXIS_Y, RGB(200, 160, 70), Enum.Material.Metal, CYL)
			local bowl = part(altar, "BrazierBowl", V(1, 3.4, 3.4), bcf * CFrame.new(0, 6.1, 0) * AXIS_Y, RGB(170, 130, 60), Enum.Material.Metal, CYL)
			local f = Instance.new("Fire")
			f.Color = ROSE
			f.SecondaryColor = VIOLET
			f.Size = 5
			f.Heat = 9
			f.Parent = bowl
			light(bowl, ROSE, 18, 1.4)
		end
	end
	-- zirvə: mərkəz emblemi (narıncı Dragon Ball dairəsi + 4 qırmızı ulduz)
	part(altar, "Emblem", V(0.2, 10, 10), at(0, TOP + 0.1, 0) * AXIS_Y, DB_ORANGE, Enum.Material.Neon, glow({ Shape = Enum.PartType.Cylinder, Transparency = 0.35 }))
	part(altar, "EmblemRim", V(0.24, 11, 11), at(0, TOP + 0.08, 0) * AXIS_Y, RGB(200, 160, 70), Enum.Material.Metal, glow({ Shape = Enum.PartType.Cylinder }))
	for i = 0, 3 do
		local a = i / 4 * math.pi * 2 + math.pi / 4
		part(altar, "EmblemStar", V(1.2, 0.08, 1.2), at(math.cos(a) * 2.2, TOP + 0.24, math.sin(a) * 2.2) * CFrame.Angles(0, math.pi / 4, 0), RGB(220, 30, 30), Enum.Material.Neon, glow())
	end
	ring(altar, "RuneRing", 20, TOP + 0.05, 0.4, 0.08, 52, VIOLET, Enum.Material.Neon, glow({ Transparency = 0.1 }))
	ring(altar, "RuneRingOuter", 22.5, TOP + 0.05, 0.25, 0.08, 58, ROSE, Enum.Material.Neon, glow({ Transparency = 0.3 }))
	-- rune işarələri (halqalar arasında kiçik bloklar)
	for i = 0, 27 do
		local a = i / 28 * math.pi * 2
		part(altar, "Rune", V(0.5, 0.08, 1.1), CFrame.lookAt(wpos(math.cos(a) * 21.3, TOP + 0.06, math.sin(a) * 21.3), wpos(0, TOP + 0.06, 0)) * CFrame.Angles(0, rng:NextNumber(-0.6, 0.6), 0),
			ROSE_SOFT, Enum.Material.Neon, glow({ Transparency = 0.25 }))
	end

	-- 7 postament + top yerləri + heptaqram
	local slots = folder("BallSlots", model)
	local PED_R = 15
	local pedPos = {}
	for i = 1, 7 do
		local a = -math.pi / 2 + (i - 1) * math.pi * 2 / 7
		local x, z = math.cos(a) * PED_R, math.sin(a) * PED_R
		pedPos[i] = { x, z }
		local face = CFrame.lookAt(wpos(x, TOP, z), wpos(0, TOP, 0)) -- postament mərkəzə baxır
		local base = part(altar, "PedestalBase", V(3.6, 0.8, 3.6), face * CFrame.new(0, 0.4, 0), OBSIDIAN, Enum.Material.Slate)
		part(altar, "PedestalTrim", V(3.8, 0.2, 3.8), face * CFrame.new(0, 0.9, 0), RGB(200, 160, 70), Enum.Material.Metal)
		part(altar, "PedestalColumn", V(3.4, 1.6, 1.6), face * CFrame.new(0, 2.7, 0) * AXIS_Y, RGB(64, 56, 74), Enum.Material.Marble, CYL)
		part(altar, "PedestalBowl", V(0.7, 3.2, 3.2), face * CFrame.new(0, 4.75, 0) * AXIS_Y, RGB(200, 160, 70), Enum.Material.Metal, CYL)
		part(altar, "PedestalGlow", V(0.1, 2.6, 2.6), face * CFrame.new(0, 5.15, 0) * AXIS_Y, DB_ORANGE, Enum.Material.Neon, glow({ Shape = Enum.PartType.Cylinder, Transparency = 0.5 }))
		-- arxa tərəfdə ulduz sayı (çöldən baxana görünür)
		local sg = Instance.new("SurfaceGui")
		sg.Face = Enum.NormalId.Back
		sg.LightInfluence = 0
		sg.PixelsPerStud = 40
		sg.Parent = base
		local t = Instance.new("TextLabel")
		t.BackgroundTransparency = 1
		t.Size = UDim2.fromScale(1, 1)
		t.Font = Enum.Font.FredokaOne
		t.TextScaled = true
		t.Text = string.rep("★", i)
		t.TextColor3 = RGB(255, 70, 70)
		t.Parent = sg
		-- top yeri (server topları bura qoyur)
		local slot = part(slots, "Slot" .. i, V(1, 1, 1), face * CFrame.new(0, 6.3, 0), RGB(0, 255, 0), Enum.Material.SmoothPlastic,
			glow({ Transparency = 1 }))
		slot:SetAttribute("Stars", i)
	end
	for i = 1, 7 do
		local p, q = pedPos[i], pedPos[(i + 2) % 7 + 1] -- {7/3} heptaqram
		strip(altar, "Heptagram", p[1], p[2], q[1], q[2], TOP + 0.06, 0.35, 0.08, ROSE, Enum.Material.Neon, glow({ Transparency = 0.2 }))
		strip(altar, "EnergyLine", p[1], p[2], 0, 0, TOP + 0.07, 0.2, 0.08, DB_ORANGE, Enum.Material.Neon, glow({ Transparency = 0.45 }))
	end
	-- mərkəzdə üzən çəhrayı kristal
	local crystal = part(altar, "RitualCrystal", V(2.4, 4, 2.4), at(0, TOP + 9, 0) * CFrame.Angles(0, math.pi / 4, rad(8)), ROSE, Enum.Material.Neon, glow({ Transparency = 0.1 }))
	light(crystal, ROSE, 30, 2)
	part(altar, "CrystalShell", V(3.2, 5.2, 3.2), crystal.CFrame, ROSE_SOFT, Enum.Material.Glass, glow({ Transparency = 0.6 }))

	-- 7 obelisk (meydanda, postamentlərlə eyni bucaqda)
	for i = 1, 7 do
		local a = -math.pi / 2 + (i - 1) * math.pi * 2 / 7
		local x, z = math.cos(a) * 62, math.sin(a) * 62
		local face = CFrame.lookAt(wpos(x, PY, z), wpos(0, PY, 0))
		part(altar, "ObeliskBase", V(5, 1.4, 5), face * CFrame.new(0, 0.7, 0), OBSIDIAN, Enum.Material.Slate)
		part(altar, "ObeliskShaft", V(2.6, 18, 2.6), face * CFrame.new(0, 10.4, 0), RGB(52, 44, 62), Enum.Material.Slate)
		part(altar, "ObeliskBand", V(2.8, 0.5, 2.8), face * CFrame.new(0, 6, 0), RGB(200, 160, 70), Enum.Material.Metal)
		part(altar, "ObeliskRune", V(0.3, 9, 0.06), face * CFrame.new(0, 11, -1.34), ROSE, Enum.Material.Neon, glow({ Transparency = 0.15 }))
		local c = part(altar, "ObeliskCrystal", V(1.8, 3.6, 1.8), face * CFrame.new(0, 21.4, 0) * CFrame.Angles(0, math.pi / 4, 0), ROSE, Enum.Material.Neon, glow())
		light(c, ROSE, 16, 1.2)
	end

	-- palma ağacları (Kami's Lookout) — 4 diaqonal saxsıda
	for i = 0, 3 do
		local a = math.pi / 4 + i * math.pi / 2
		local x, z = math.cos(a) * 92, math.sin(a) * 92
		part(plaza, "Planter", V(2.4, 9, 9), at(x, PY + 1.2, z) * AXIS_Y, RGB(196, 188, 176), Enum.Material.Marble, CYL)
		part(plaza, "Soil", V(0.2, 8, 8), at(x, PY + 2.45, z) * AXIS_Y, RGB(70, 52, 40), Enum.Material.Ground, glow({ Shape = Enum.PartType.Cylinder }))
		local lean = rng:NextNumber(0.08, 0.18)
		local yaw = rng:NextNumber(0, 6.28)
		local cf = at(x, PY + 2.4, z) * CFrame.Angles(0, yaw, 0)
		for _ = 1, 6 do
			cf = cf * CFrame.Angles(lean * 0.4, 0, 0) * CFrame.new(0, 2.6, 0)
			part(plaza, "PalmTrunk", V(3, 1.5, 1.5), cf * AXIS_Y, RGB(120, 90, 60), Enum.Material.Wood, CYL)
		end
		local crown = cf * CFrame.new(0, 1.6, 0)
		for k = 0, 6 do
			local la = k / 7 * math.pi * 2
			part(plaza, "PalmLeaf", V(1.6, 0.25, 8), crown * CFrame.Angles(0, la, 0) * CFrame.new(0, 0, -4) * CFrame.Angles(rad(-28), 0, 0),
				RGB(60, 130, 60):Lerp(RGB(40, 95, 45), rng:NextNumber()), Enum.Material.Grass)
		end
	end

	---------------------------------------------------------------- 4. dağılmış gələcək şəhər
	local city = folder("RuinedCity")
	local function building(x: number, z: number, w: number, d: number, h: number)
		local yaw = rng:NextNumber(0, math.pi * 2)
		local bcf = at(x, 0, z) * CFrame.Angles(0, yaw, 0)
		local col = CONCRETE:Lerp(RGB(84, 82, 88), rng:NextNumber())
		local b = folder("Building", city)
		part(b, "Body", V(w, h, d), bcf * CFrame.new(0, h / 2 - 2, 0), col, Enum.Material.Concrete)
		-- pəncərə zolaqları (səthdən 0.1 kənarda)
		for y = 6, h - 6, 7 do
			for _, f in ipairs({ { 0, -1, w }, { 0, 1, w }, { -1, 0, d }, { 1, 0, d } }) do
				if rng:NextNumber() < 0.88 then
					local lit = rng:NextNumber() < 0.08
					local off = f[1] ~= 0 and V(f[1] * (w / 2 + 0.1), y - 2, 0) or V(0, y - 2, f[2] * (d / 2 + 0.1))
					local size = f[1] ~= 0 and V(0.2, 2.4, f[3] - 3) or V(f[3] - 3, 2.4, 0.2)
					part(b, "Windows", size, bcf * CFrame.new(off), lit and ROSE_SOFT or RGB(36, 44, 56), lit and Enum.Material.Neon or Enum.Material.Glass,
						glow({ Transparency = lit and 0.3 or 0.05 }))
				end
			end
		end
		-- qırıq zirvə: əyilmiş parça + polad dirəklər
		local topCf = bcf * CFrame.new(0, h - 2, 0)
		part(b, "BrokenTop", V(w * 0.7, rng:NextNumber(5, 10), d * 0.6), topCf * CFrame.new(w * 0.12, 2.5, 0) * CFrame.Angles(rng:NextNumber(-0.35, 0.35), 0, rng:NextNumber(0.15, 0.45)),
			col:Lerp(RGB(60, 58, 60), 0.3), Enum.Material.Concrete)
		for _ = 1, 4 do
			part(b, "Rebar", V(0.3, rng:NextNumber(3, 7), 0.3),
				topCf * CFrame.new(rng:NextNumber(-w / 2 + 1, w / 2 - 1), 2, rng:NextNumber(-d / 2 + 1, d / 2 - 1)) * CFrame.Angles(rng:NextNumber(-0.5, 0.5), 0, rng:NextNumber(-0.5, 0.5)),
				RGB(110, 70, 50), Enum.Material.CorrodedMetal)
		end
		-- yanında dağıntı yığını
		for _ = 1, 5 do
			local s = rng:NextNumber(2, 6)
			part(b, "Debris", V(s * 1.4, s * 0.7, s), bcf * CFrame.new(rng:NextNumber(-w, w) * 0.7, s * 0.25, (d / 2 + rng:NextNumber(1, 6)) * (rng:NextNumber() < 0.5 and -1 or 1))
				* CFrame.Angles(rng:NextNumber(-0.4, 0.4), rng:NextNumber(0, 6.28), rng:NextNumber(-0.4, 0.4)), col, Enum.Material.Concrete)
		end
		-- bəzi pəncərələrdən çəhrayı alov
		if rng:NextNumber() < 0.45 then
			local fp = part(b, "WindowFire", V(2, 2, 2), bcf * CFrame.new(0, rng:NextNumber(8, h * 0.7), -d / 2 - 1), RGB(0, 0, 0), Enum.Material.SmoothPlastic, glow({ Transparency = 1 }))
			local f = Instance.new("Fire")
			f.Color = ROSE
			f.SecondaryColor = VIOLET
			f.Size = 6
			f.Heat = 10
			f.Parent = fp
		end
	end
	local function collapsed(x: number, z: number, w: number, d: number, h: number)
		local yaw = rng:NextNumber(0, math.pi * 2)
		local bcf = at(x, 0, z) * CFrame.Angles(0, yaw, 0)
		local b = folder("CollapsedTower", city)
		part(b, "Stump", V(w, 10, d), bcf * CFrame.new(0, 3, 0), CONCRETE, Enum.Material.Concrete)
		local fallen = bcf * CFrame.new(h * 0.42, w * 0.3, 0) * CFrame.Angles(0, 0, rad(-74))
		part(b, "FallenBody", V(w * 0.9, h, d * 0.9), fallen, CONCRETE:Lerp(RGB(70, 68, 72), 0.4), Enum.Material.Concrete)
		-- pəncərələr yıxılmış gövdənin yan üzündə (gövdə uzunluğu boyunca)
		for k = 0, math.floor(h / 8) - 2 do
			part(b, "Windows", V(w * 0.9 - 2, 2.4, 0.2), fallen * CFrame.new(0, -h / 2 + 5 + k * 8, d * 0.45 + 0.1),
				RGB(36, 44, 56), Enum.Material.Glass, glow())
		end
	end
	-- Capsule Corp və estakadanın yeri əvvəlcədən tutulur (binalar üstünə düşməsin)
	local CC_X, CC_Z = math.cos(rad(38)) * 280, math.sin(rad(38)) * 280
	local OV_A = rad(205)
	occupy(CC_X, CC_Z, 42)
	occupy(math.cos(OV_A) * 290, math.sin(OV_A) * 290, 62)
	local placed = 0
	for _ = 1, 600 do
		if placed >= 40 then break end
		local a, r = rng:NextNumber(0, math.pi * 2), rng:NextNumber(PLAZA_R + 30, R - 30)
		local x, z = math.cos(a) * r, math.sin(a) * r
		local w, d = rng:NextNumber(16, 28), rng:NextNumber(16, 28)
		local fr = math.max(w, d) * 0.75
		if free(x, z, fr) and not inCorridor(x, z, fr) then
			occupy(x, z, fr)
			if placed % 5 == 4 then
				collapsed(x, z, w, d, rng:NextNumber(40, 70))
			else
				building(x, z, w, d, rng:NextNumber(36, 110))
			end
			placed += 1
		end
	end

	-- Capsule Corp günbəzi (xaraba)
	do
		local x, z = CC_X, CC_Z
		local cc = folder("CapsuleCorpRuin", city)
		part(cc, "Dome", V(66, 66, 66), at(x, -6, z), RGB(236, 232, 224), Enum.Material.SmoothPlastic, BALL)
		part(cc, "DomeBand", V(5, 68, 68), at(x, 2, z) * AXIS_Y, RGB(60, 120, 200), Enum.Material.SmoothPlastic, CYL)
		-- dağılmış hissə: qara yanıq + içəri düşmüş plitələr
		part(cc, "Breach", V(30, 30, 30), at(x - 20, 14, z - 14), RGB(30, 26, 28), Enum.Material.Basalt, BALL)
		for _ = 1, 10 do
			part(cc, "DomeShard", V(rng:NextNumber(4, 9), 0.8, rng:NextNumber(4, 9)),
				at(x - 30 + rng:NextNumber(-8, 8), rng:NextNumber(0.5, 3), z - 26 + rng:NextNumber(-8, 8)) * CFrame.Angles(rng:NextNumber(-0.6, 0.6), rng:NextNumber(0, 6.28), rng:NextNumber(-0.6, 0.6)),
				RGB(236, 232, 224), Enum.Material.SmoothPlastic)
		end
		-- yıxılmış "CAPSULE CORP." lövhəsi
		local sign = part(cc, "Sign", V(26, 6, 1.2), at(x - 34, 3.2, z + 6) * CFrame.Angles(0, rad(-52), rad(14)), RGB(240, 240, 240), Enum.Material.SmoothPlastic)
		local sg = Instance.new("SurfaceGui")
		sg.Face = Enum.NormalId.Front
		sg.PixelsPerStud = 30
		sg.Parent = sign
		local t = Instance.new("TextLabel")
		t.BackgroundTransparency = 1
		t.Size = UDim2.fromScale(1, 1)
		t.Font = Enum.Font.GothamBlack
		t.TextScaled = true
		t.Text = "CAPSULE CORP."
		t.TextColor3 = RGB(40, 90, 170)
		t.Parent = sg
	end

	-- yıxılmış estakada (yol körpüsü)
	do
		local a0 = OV_A
		local over = folder("BrokenOverpass", city)
		local cx, cz = math.cos(a0) * 290, math.sin(a0) * 290
		local dir = Vector3.new(-math.sin(a0), 0, math.cos(a0)) -- radiusa perpendikulyar
		local H = 20
		for k = -1, 1 do
			local mid = Vector3.new(cx, 0, cz) + dir * (k * 40)
			local yaw = math.atan2(-dir.X, -dir.Z)
			local deck = at(mid.X, H, mid.Z) * CFrame.Angles(0, yaw, 0)
			if k == 1 then
				-- çökmüş seqment: bir ucu yerdə
				deck = at(mid.X, H / 2, mid.Z) * CFrame.Angles(0, yaw, 0) * CFrame.Angles(rad(-26), 0, 0)
			else
				for _, s in ipairs({ -1, 1 }) do
					part(over, "Pillar", V(H, 4, 4), deck * CFrame.new(s * 4, -H / 2, 0) * AXIS_Y, CONCRETE, Enum.Material.Concrete, CYL)
				end
			end
			part(over, "Deck", V(16, 2, 40), deck, CONCRETE:Lerp(RGB(90, 88, 92), 0.3), Enum.Material.Concrete)
			part(over, "DeckRoad", V(14, 0.1, 40), deck * CFrame.new(0, 1.05, 0), ASPHALT, Enum.Material.Asphalt)
			for _, s in ipairs({ -1, 1 }) do
				part(over, "Rail", V(0.6, 1.4, 40), deck * CFrame.new(s * 7.7, 1.7, 0), RGB(140, 140, 146), Enum.Material.Metal)
			end
		end
	end

	-- qəzaya uğramış kapsul maşınlar
	local cars = folder("WreckedCars", city)
	local carColors = { RGB(200, 60, 60), RGB(60, 120, 200), RGB(230, 200, 70), RGB(240, 240, 240), RGB(90, 170, 110) }
	for _ = 1, 26 do
		local a, r = rng:NextNumber(0, math.pi * 2), rng:NextNumber(PLAZA_R + 10, R - 20)
		local x, z = math.cos(a) * r, math.sin(a) * r
		if free(x, z, 5) and not (math.abs(x) < 36 and z < -60) then
			occupy(x, z, 5)
			local flip = rng:NextNumber() < 0.3
			local cf = at(x, flip and 2.6 or 1.5, z) * CFrame.Angles(0, rng:NextNumber(0, 6.28), 0) * CFrame.Angles(0, 0, flip and math.pi or rng:NextNumber(-0.25, 0.25))
			local col = carColors[rng:NextInteger(1, #carColors)]
			local body = part(cars, "CarBody", V(7, 3, 3), cf, col:Lerp(RGB(60, 50, 50), 0.35), Enum.Material.SmoothPlastic, CYL)
			part(cars, "CarCockpit", V(2.8, 2.8, 2.8), cf * CFrame.new(-0.6, 1.1, 0), RGB(60, 70, 80), Enum.Material.Glass, { Shape = Enum.PartType.Ball, Transparency = 0.35 })
			wedge(cars, "CarFin", V(0.3, 1.4, 2), cf * CFrame.new(3.2, 1.4, 0) * CFrame.Angles(0, -math.pi / 2, 0), col, Enum.Material.SmoothPlastic)
			if rng:NextNumber() < 0.4 then
				local s = Instance.new("Smoke")
				s.Color = RGB(60, 50, 60)
				s.Opacity = 0.15
				s.RiseVelocity = 4
				s.Size = 4
				s.Parent = body
			end
		end
	end

	-- kraterlər
	local craters = folder("Craters", city)
	for _ = 1, 14 do
		local a, r = rng:NextNumber(0, math.pi * 2), rng:NextNumber(PLAZA_R + 14, R - 30)
		local x, z = math.cos(a) * r, math.sin(a) * r
		local cr = rng:NextNumber(8, 16)
		if free(x, z, cr) and not inCorridor(x, z, cr) then
			occupy(x, z, cr)
			part(craters, "CraterFloor", V(0.2, cr * 2, cr * 2), at(x, 0.1, z) * AXIS_Y, RGB(36, 30, 32), Enum.Material.Basalt, glow({ Shape = Enum.PartType.Cylinder }))
			part(craters, "CraterGlow", V(0.22, cr * 0.7, cr * 0.7), at(x, 0.12, z) * AXIS_Y, ROSE, Enum.Material.Neon, glow({ Shape = Enum.PartType.Cylinder, Transparency = 0.6 }))
			for i = 0, 11 do
				local b = i / 12 * math.pi * 2 + rng:NextNumber(-0.1, 0.1)
				local pos = wpos(x + math.cos(b) * cr, 0.6, z + math.sin(b) * cr)
				part(craters, "CraterRim", V(rng:NextNumber(3, 6), rng:NextNumber(1.2, 2.6), rng:NextNumber(2, 4)),
					CFrame.lookAt(pos, wpos(x, 0.6, z)) * CFrame.Angles(rad(rng:NextNumber(14, 30)), 0, 0), SCORCH:Lerp(RGB(40, 34, 34), rng:NextNumber()), Enum.Material.Slate)
			end
		end
	end

	-- dağıntı daşları (şəhər halqası)
	local rubble = folder("Rubble", city)
	for _ = 1, 300 do
		local a, r = rng:NextNumber(0, math.pi * 2), rng:NextNumber(PLAZA_R + 6, R - 10)
		local x, z = math.cos(a) * r, math.sin(a) * r
		if not (math.abs(x) < 30 and z < -60) then
			local s = rng:NextNumber(1, 5.5)
			part(rubble, "Rubble", V(s * rng:NextNumber(0.8, 1.6), s * rng:NextNumber(0.5, 1), s * rng:NextNumber(0.8, 1.5)),
				at(x, s * 0.3, z) * CFrame.Angles(rng:NextNumber(-0.5, 0.5), rng:NextNumber(0, 6.28), rng:NextNumber(-0.5, 0.5)),
				CONCRETE:Lerp(SCORCH, rng:NextNumber()), rng:NextNumber() < 0.5 and Enum.Material.Concrete or Enum.Material.Rock)
		end
	end

	-- çəhrayı (Rosé) alovlar + tüstü
	local fires = folder("RoseFires", city)
	for i = 0, 21 do
		local a = i / 22 * math.pi * 2 + rng:NextNumber(-0.15, 0.15)
		local r = rng:NextNumber(PLAZA_R + 12, R - 24)
		local x, z = math.cos(a) * r, math.sin(a) * r
		if not (math.abs(x) < 30 and z < -60) then
			local e = part(fires, "Embers", V(4, 1.2, 4), at(x, 0.6, z) * CFrame.Angles(0, rng:NextNumber(0, 6.28), 0), RGB(40, 24, 34), Enum.Material.CrackedLava)
			local f = Instance.new("Fire")
			f.Color = ROSE
			f.SecondaryColor = VIOLET
			f.Size = rng:NextNumber(5, 8)
			f.Heat = 8
			f.Parent = e
			local s = Instance.new("Smoke")
			s.Color = RGB(70, 50, 70)
			s.Opacity = 0.16
			s.RiseVelocity = 5
			s.Size = 9
			s.Parent = e
			light(e, ROSE, 22, 1.5)
		end
	end

	---------------------------------------------------------------- 5. Trunks-ın zaman maşını ("HOPE!!") — giriş yanında
	do
		local tm = folder("TimeMachine")
		local base = at(30, 0, -196) * CFrame.Angles(0, rad(-25), 0)
		local hull = RGB(232, 222, 176)
		local body = part(tm, "Body", V(5, 10, 10), base * CFrame.new(0, 6.5, 0) * AXIS_Y, hull, Enum.Material.SmoothPlastic, CYL)
		part(tm, "BodyBand", V(1, 10.4, 10.4), base * CFrame.new(0, 5, 0) * AXIS_Y, RGB(70, 70, 76), Enum.Material.Metal, CYL)
		part(tm, "Cockpit", V(9, 9, 9), base * CFrame.new(0, 9.5, 0), RGB(170, 210, 230), Enum.Material.Glass, { Shape = Enum.PartType.Ball, Transparency = 0.45 })
		part(tm, "Seat", V(2.4, 1.6, 2.4), base * CFrame.new(0, 9.4, 0.5), RGB(60, 60, 66), Enum.Material.Fabric)
		part(tm, "Antenna", V(4, 0.25, 0.25), base * CFrame.new(2.2, 15, 0) * AXIS_Y, RGB(140, 140, 146), Enum.Material.Metal, CYL)
		for k = 0, 3 do
			local a = k / 4 * math.pi * 2 + math.pi / 4
			local foot = base * CFrame.new(math.cos(a) * 7, 0.3, math.sin(a) * 7)
			local hip = base * CFrame.new(math.cos(a) * 4, 4, math.sin(a) * 4)
			local mid = (foot.Position + hip.Position) / 2
			part(tm, "Leg", V(0.8, 0.8, (hip.Position - foot.Position).Magnitude), CFrame.lookAt(mid, hip.Position), RGB(120, 120, 128), Enum.Material.Metal)
			part(tm, "Foot", V(0.6, 2.2, 2.2), foot * AXIS_Y, RGB(90, 90, 96), Enum.Material.Metal, CYL)
		end
		local sg = Instance.new("SurfaceGui")
		sg.Face = Enum.NormalId.Front
		sg.PixelsPerStud = 25
		sg.Parent = part(tm, "HopePlate", V(6, 2.2, 0.2), base * CFrame.new(0, 6.6, -5.05), hull, Enum.Material.SmoothPlastic)
		local t = Instance.new("TextLabel")
		t.BackgroundTransparency = 1
		t.Size = UDim2.fromScale(1, 1)
		t.Font = Enum.Font.GothamBlack
		t.TextScaled = true
		t.Text = "HOPE!!"
		t.TextColor3 = RGB(40, 40, 46)
		t.Parent = sg
		light(body, RGB(255, 240, 200), 12, 0.8)
	end

	-- giriş yanında sınıq holo-lövhə: "SOS FROM THE FUTURE"
	do
		local holo = folder("SOSBoard")
		local base = at(-26, 0, -206) * CFrame.Angles(0, rad(20), 0)
		part(holo, "Post", V(1.2, 16, 1.2), base * CFrame.new(-7, 8, 0), RGB(80, 80, 88), Enum.Material.Metal)
		part(holo, "Post", V(1.2, 13, 1.2), base * CFrame.new(7, 6.5, 0) * CFrame.Angles(0, 0, rad(-6)), RGB(80, 80, 88), Enum.Material.Metal)
		local screen = part(holo, "Screen", V(16, 6, 0.4), base * CFrame.new(0, 13, 0) * CFrame.Angles(0, 0, rad(-4)), RGB(30, 10, 36), Enum.Material.SmoothPlastic)
		local sg = Instance.new("SurfaceGui")
		sg.Face = Enum.NormalId.Back
		sg.LightInfluence = 0
		sg.PixelsPerStud = 30
		sg.Parent = screen
		local t = Instance.new("TextLabel")
		t.BackgroundTransparency = 1
		t.Size = UDim2.fromScale(1, 1)
		t.Font = Enum.Font.GothamBlack
		t.TextScaled = true
		t.Text = "S.O.S. FROM THE FUTURE"
		t.TextColor3 = ROSE
		t.TextStrokeColor3 = VIOLET
		t.TextStrokeTransparency = 0.3
		t.Parent = sg
		light(screen, ROSE, 14, 1)
	end

	---------------------------------------------------------------- 6. göy: zaman yarığı + üzən qayalar + düşən qığılcımlar
	local sky = folder("Sky")
	do
		local riftCF = at(0, 150, 0) * CFrame.Angles(rad(12), 0, rad(8))
		local RR = 70
		local n = 44
		for i = 0, n - 1 do
			local a = i / n * math.pi * 2
			local p = riftCF * CFrame.new(math.cos(a) * RR, 0, math.sin(a) * RR)
			local centerLocal = riftCF.Position
			part(sky, "RiftRing", V(2 * math.pi * RR / n + 0.6, 3, 4), CFrame.lookAt(p.Position, centerLocal, riftCF.UpVector),
				i % 2 == 0 and ROSE or VIOLET, Enum.Material.Neon, glow({ Transparency = 0.1 }))
		end
		local core = part(sky, "RiftCore", V(0.6, RR * 2 - 4, RR * 2 - 4), riftCF * AXIS_Y, RGB(70, 20, 90), Enum.Material.Neon, glow({ Shape = Enum.PartType.Cylinder, Transparency = 0.55 }))
		local att = Instance.new("Attachment")
		att.Parent = core
		local pe = Instance.new("ParticleEmitter")
		pe.Name = "RiftSwirl"
		pe.Color = ColorSequence.new(ROSE, VIOLET)
		pe.LightEmission = 1
		pe.Size = NumberSequence.new({ NumberSequenceKeypoint.new(0, 6), NumberSequenceKeypoint.new(1, 0) })
		pe.Transparency = NumberSequence.new(0.3, 1)
		pe.Lifetime = NumberRange.new(2, 4)
		pe.Speed = NumberRange.new(10, 25)
		pe.SpreadAngle = Vector2.new(180, 180)
		pe.RotSpeed = NumberRange.new(-60, 60)
		pe.Rate = 25
		pe.Parent = att
		light(core, ROSE, 60, 1.5)
	end
	-- çağırış şüası (yarıqdan qurbangaha) — server çağırışda görünən edir
	part(model, "RitualBeam", V(150 - TOP, 7, 7), at(0, TOP + (150 - TOP) / 2, 0) * AXIS_Y, ROSE, Enum.Material.Neon,
		glow({ Shape = Enum.PartType.Cylinder, Transparency = 1 }))
	-- adanın ətrafında üzən qayalar
	for _ = 1, 34 do
		local a, r = rng:NextNumber(0, math.pi * 2), rng:NextNumber(R + 25, R + 110)
		local s = rng:NextNumber(8, 22)
		part(sky, "FloatingRock", V(s, s * rng:NextNumber(0.6, 1.1), s * rng:NextNumber(0.7, 1.2)),
			at(math.cos(a) * r, rng:NextNumber(-30, 70), math.sin(a) * r) * CFrame.Angles(rng:NextNumber(0, 6.28), rng:NextNumber(0, 6.28), rng:NextNumber(0, 6.28)),
			RGB(72, 60, 60):Lerp(RGB(44, 38, 40), rng:NextNumber()), Enum.Material.Rock)
	end
	-- düşən çəhrayı qığılcımlar (həmişə)
	local embersSky = part(sky, "EmberSky", V(R * 1.6, 1, R * 1.6), at(0, 80, 0), RGB(0, 0, 0), Enum.Material.SmoothPlastic, glow({ Transparency = 1 }))
	local ep = Instance.new("ParticleEmitter")
	ep.Name = "RoseEmbers"
	ep.EmissionDirection = Enum.NormalId.Bottom
	ep.Rate = 55
	ep.Lifetime = NumberRange.new(10, 16)
	ep.Speed = NumberRange.new(2, 5)
	ep.Acceleration = V(0.8, -0.6, 0.4)
	ep.Size = NumberSequence.new(0.22, 0.08)
	ep.Color = ColorSequence.new(ROSE_SOFT, VIOLET)
	ep.LightEmission = 0.8
	ep.Transparency = NumberSequence.new({ NumberSequenceKeypoint.new(0, 1), NumberSequenceKeypoint.new(0.1, 0.2), NumberSequenceKeypoint.new(1, 1) })
	ep.RotSpeed = NumberRange.new(-90, 90)
	ep.SpreadAngle = Vector2.new(25, 25)
	ep.Parent = embersSky

	---------------------------------------------------------------- 7. görünməz sərhəd (adadan düşmək olmur)
	local boundary = folder("Boundary")
	local BR = R - 6
	local N = 96
	for i = 0, N - 1 do
		local a = i / N * math.pi * 2
		local pos = wpos(math.cos(a) * BR, 70, math.sin(a) * BR)
		part(boundary, "Boundary", V(2 * math.pi * BR / N + 2, 140, 2), CFrame.lookAt(pos, wpos(0, 70, 0)), RGB(0, 0, 0), Enum.Material.SmoothPlastic,
			{ Transparency = 1, CanQuery = false, CastShadow = false })
	end

	---------------------------------------------------------------- 8. markerlər + prompt-lar
	local function marker(name: string, cf: CFrame, size: Vector3?): Part
		return part(model, name, size or V(1, 1, 1), cf, RGB(0, 255, 0), Enum.Material.SmoothPlastic, glow({ Transparency = 1 }))
	end
	marker("Origin", at(0, TOP, 0))
	local entryPos = wpos(0, 3, -(R - 38))
	marker("Entry", CFrame.lookAt(entryPos, wpos(0, 3, 0)))
	local bossPos = wpos(0, PY, 60)
	marker("BossSpawn", CFrame.lookAt(bossPos, wpos(0, PY, 0)))

	-- qurbangah prompt-u (client təsdiq pəncərəsini göstərir, server yoxlayır)
	local altarPart = marker("Altar", at(0, TOP + 2.5, 0), V(4, 4, 4))
	local prompt = Instance.new("ProximityPrompt")
	prompt.Name = "PlaceDragonBalls"
	prompt.ActionText = "Place Dragon Balls"
	prompt.ObjectText = "Ritual Altar"
	prompt.HoldDuration = 0.6
	prompt.MaxActivationDistance = 20
	prompt.RequiresLineOfSight = false
	prompt.Parent = altarPart

	-- evə qayıdış meydançası (girişin arxasında)
	local padPos = at(0, 0, -(R - 22))
	part(model, "ReturnPadBase", V(0.6, 14, 14), padPos * CFrame.new(0, 0.3, 0) * AXIS_Y, RGB(60, 56, 70), Enum.Material.Metal, CYL)
	ring(model, "ReturnPadGlow", 6.4, 0.65, 0.5, 0.1, 28, RGB(120, 220, 255), Enum.Material.Neon, glow({ Transparency = 0.1 }), 0, -(R - 22))
	local pad = marker("ReturnPad", padPos * CFrame.new(0, 2.5, 0), V(10, 4, 10))
	local rp = Instance.new("ProximityPrompt")
	rp.Name = "ReturnHome"
	rp.ActionText = "Return Home"
	rp.ObjectText = "Time Gate"
	rp.HoldDuration = 0.3
	rp.MaxActivationDistance = 12
	rp.RequiresLineOfSight = false
	rp.Parent = pad

	---------------------------------------------------------------- 9. döyüş krateri (cutscene-dən sonra boss fight burada)
	-- Kosmosda üzən, dağılmış planet parçası: çökək krater, çəhrayı parlayan çatlar, ərimiş mərkəz,
	-- havada üzən qayalar (FloatingRocks — client yellədib fırladır, toqquşmur) + üstünə çıxıla bilən sabit qaya platformaları.
	do
		local fight = folder("FightZone")
		local FO = CFrame.new(FIGHT)
		local function fat(x: number, y: number, z: number): CFrame
			return FO * CFrame.new(x, y, z)
		end
		local function fpos(x: number, y: number, z: number): Vector3
			return (FO * CFrame.new(x, y, z)).Position
		end
		local FLOOR_R, SLOPE_R, RIM_R = 200, 250, 290 -- böyük krater (diametr ~580)
		local RIM_H = 14
		local CRATER_ROCK = RGB(64, 52, 58)
		local CRATER_DARK = RGB(34, 28, 34)

		-- əsas: qalın qaya diski (krater döşəməsi y=0) + alt qatlar
		part(fight, "Base", V(30, RIM_R * 2, RIM_R * 2), fat(0, -15, 0) * AXIS_Y, CRATER_DARK, Enum.Material.Basalt, CYL)
		for i, d in ipairs({ 520, 390, 230 }) do
			part(fight, "Underside", V(28, d, d), fat(0, -30 - i * 22, 0) * AXIS_Y, RGB(46, 38, 44):Lerp(RGB(28, 22, 28), i / 3), Enum.Material.Rock, CYL)
		end
		-- planetdən qopmuş kənar: altda sallanan qaya parçaları
		for _ = 1, 26 do
			local a, r = rng:NextNumber(0, math.pi * 2), rng:NextNumber(40, RIM_R - 10)
			local h = rng:NextNumber(16, 40)
			part(fight, "BrokenUnderside", V(rng:NextNumber(10, 22), h, rng:NextNumber(10, 22)),
				fat(math.cos(a) * r, -40 - (1 - r / RIM_R) * 70 - h / 2, math.sin(a) * r) * CFrame.Angles(rng:NextNumber(-0.3, 0.3), rng:NextNumber(0, 6.28), rng:NextNumber(-0.3, 0.3)),
				CRATER_ROCK:Lerp(CRATER_DARK, rng:NextNumber()), Enum.Material.Rock)
		end
		-- yamac: döşəmədən kənara qalxan wedge halqası (hündür tərəf çölə baxır)
		local n = 88 -- böyük halqa: seqmentlər sıx olsun
		for i = 0, n - 1 do
			local a = i / n * math.pi * 2
			local rm = (FLOOR_R + SLOPE_R) / 2
			local pos = fpos(math.cos(a) * rm, RIM_H / 2, math.sin(a) * rm)
			wedge(fight, "Slope", V(2 * math.pi * SLOPE_R / n + 1.5, RIM_H, SLOPE_R - FLOOR_R), CFrame.lookAt(pos, fpos(0, RIM_H / 2, 0)),
				CRATER_ROCK:Lerp(SCORCH, rng:NextNumber() * 0.5), Enum.Material.Slate)
			-- xarici düz kənar (yamacın üstündən diskin kənarına qədər)
			local ro = (SLOPE_R + RIM_R) / 2
			local p2 = fpos(math.cos(a) * ro, RIM_H / 2, math.sin(a) * ro)
			part(fight, "Plateau", V(2 * math.pi * RIM_R / n + 1.5, RIM_H, RIM_R - SLOPE_R), CFrame.lookAt(p2, fpos(0, RIM_H / 2, 0)), CRATER_DARK, Enum.Material.Basalt)
		end
		-- dişli kənar qayaları
		for i = 0, 63 do
			local a = i / 64 * math.pi * 2 + rng:NextNumber(-0.04, 0.04)
			local r = rng:NextNumber(SLOPE_R - 2, RIM_R - 4)
			local s = rng:NextNumber(6, 16)
			part(fight, "RimRock", V(s, rng:NextNumber(5, 18), s * rng:NextNumber(0.7, 1.3)),
				fat(math.cos(a) * r, RIM_H + rng:NextNumber(0, 4), math.sin(a) * r) * CFrame.Angles(rng:NextNumber(-0.4, 0.4), rng:NextNumber(0, 6.28), rng:NextNumber(-0.4, 0.4)),
				CRATER_ROCK:Lerp(RGB(90, 76, 80), rng:NextNumber()), Enum.Material.Slate)
		end
		-- döşəmə: yanıq bazalt + mərkəzdə ərimiş zərbə nöqtəsi
		part(fight, "CraterFloor", V(0.4, FLOOR_R * 2 + 2, FLOOR_R * 2 + 2), fat(0, 0.2, 0) * AXIS_Y, RGB(44, 36, 42), Enum.Material.Basalt, CYL)
		part(fight, "MoltenCore", V(0.3, 26, 26), fat(0, 0.5, 0) * AXIS_Y, RGB(70, 20, 50), Enum.Material.CrackedLava, CYL)
		local core = part(fight, "MoltenGlow", V(0.2, 16, 16), fat(0, 0.7, 0) * AXIS_Y, ROSE, Enum.Material.Neon, glow({ Shape = Enum.PartType.Cylinder, Transparency = 0.35 }))
		light(core, ROSE, 50, 2.2)
		-- çəhrayı parlayan çatlar (mərkəzdən hörümçək toru kimi)
		for i = 0, 15 do
			local a = i / 16 * math.pi * 2 + rng:NextNumber(-0.12, 0.12)
			local x, z, r = 0, 0, 10
			for _ = 1, 5 do
				local l = rng:NextNumber(10, 18)
				a += rng:NextNumber(-0.35, 0.35)
				local nx, nz = math.cos(a) * (r + l), math.sin(a) * (r + l)
				if r + l > FLOOR_R - 4 then break end
				local x0, z0 = math.cos(a) * r, math.sin(a) * r
				local p1, p2 = fpos(x0, 0.45, z0), fpos(nx, 0.45, nz)
				part(fight, "Crack", V(rng:NextNumber(0.5, 1.2), 0.1, (p2 - p1).Magnitude + 0.5), CFrame.lookAt((p1 + p2) / 2, p2), ROSE, Enum.Material.Neon,
					glow({ Transparency = 0.25 }))
				x, z, r = nx, nz, r + l
			end
		end
		-- döşəmədə dağıntı (planetin qalıqları)
		for _ = 1, 50 do
			local a, r = rng:NextNumber(0, math.pi * 2), rng:NextNumber(18, FLOOR_R - 6)
			local s = rng:NextNumber(1.5, 5)
			part(fight, "Debris", V(s * 1.3, s * 0.7, s), fat(math.cos(a) * r, s * 0.3, math.sin(a) * r) * CFrame.Angles(rng:NextNumber(-0.5, 0.5), rng:NextNumber(0, 6.28), rng:NextNumber(-0.5, 0.5)),
				CRATER_ROCK:Lerp(RGB(100, 86, 88), rng:NextNumber()), Enum.Material.Rock)
		end
		-- qırıq sütunlar (dağılmış şəhərdən qopub gəlmiş)
		for i = 0, 5 do
			local a = i / 6 * math.pi * 2 + 0.4
			local r = rng:NextNumber(110, 165)
			local h = rng:NextNumber(10, 22)
			part(fight, "BrokenPillar", V(4.5, h, 4.5), fat(math.cos(a) * r, h / 2 - 1, math.sin(a) * r) * CFrame.Angles(rng:NextNumber(-0.25, 0.25), rng:NextNumber(0, 6.28), rng:NextNumber(-0.25, 0.25)),
				RGB(130, 122, 118), Enum.Material.Concrete)
		end
		-- havada üzən qayalar (client animasiya edir, toqquşmur)
		local floating = folder("FloatingRocks", fight)
		for i = 1, 46 do
			local a, r = rng:NextNumber(0, math.pi * 2), rng:NextNumber(10, RIM_R + 40)
			local s = rng:NextNumber(2.5, i <= 8 and 26 or 12)
			local rock = part(floating, "FloatingRock", V(s, s * rng:NextNumber(0.6, 1.1), s * rng:NextNumber(0.7, 1.3)),
				fat(math.cos(a) * r, rng:NextNumber(18, 110), math.sin(a) * r) * CFrame.Angles(rng:NextNumber(0, 6.28), rng:NextNumber(0, 6.28), rng:NextNumber(0, 6.28)),
				CRATER_ROCK:Lerp(RGB(96, 80, 86), rng:NextNumber()), rng:NextNumber() < 0.5 and Enum.Material.Rock or Enum.Material.Slate,
				{ CanCollide = false, CanQuery = false, CanTouch = false })
			rock:SetAttribute("Bob", rng:NextNumber(1.5, 5))
			rock:SetAttribute("Speed", rng:NextNumber(0.3, 0.9))
			rock:SetAttribute("Spin", rng:NextNumber(-0.25, 0.25))
			if rng:NextNumber() < 0.25 then
				-- bəzilərinin altında çəhrayı enerji (qayanın uşağıdır, client birlikdə hərəkət etdirir)
				part(rock, "RockGlow", V(s * 0.5, 0.2, s * 0.5), rock.CFrame * CFrame.new(0, -s * 0.35, 0), ROSE, Enum.Material.Neon,
					glow({ Transparency = 0.5 }))
			end
		end
		-- üstünə tullanmaq olan sabit qaya platformaları (kraterin üstündə, pillə-pillə)
		for i = 0, 5 do
			local a = i / 6 * math.pi * 2 + 0.2
			local r = rng:NextNumber(120, 190)
			local y = 14 + (i % 3) * 9
			local s = rng:NextNumber(12, 18)
			part(fight, "SkyPlatform", V(s, 4, s * 0.8), fat(math.cos(a) * r, y, math.sin(a) * r) * CFrame.Angles(0, rng:NextNumber(0, 6.28), 0),
				CRATER_ROCK, Enum.Material.Slate)
			part(fight, "SkyPlatformUnder", V(s * 0.7, 6, s * 0.55), fat(math.cos(a) * r, y - 5, math.sin(a) * r) * CFrame.Angles(rng:NextNumber(-0.3, 0.3), rng:NextNumber(0, 6.28), rng:NextNumber(-0.3, 0.3)),
				CRATER_DARK, Enum.Material.Rock)
		end
		-- görünməz sərhəd (kosmosa düşmək olmur)
		local FB = RIM_R - 4
		for i = 0, 87 do
			local a = i / 88 * math.pi * 2
			local pos = fpos(math.cos(a) * FB, 90, math.sin(a) * FB)
			part(fight, "Boundary", V(2 * math.pi * FB / 88 + 2, 200, 2), CFrame.lookAt(pos, fpos(0, 90, 0)), RGB(0, 0, 0), Enum.Material.SmoothPlastic,
				{ Transparency = 1, CanQuery = false, CastShadow = false })
		end
		-- markerlər: mərkəz, boss yeri, 8 oyunçu girişi, evə qayıdış
		part(fight, "FightOrigin", V(1, 1, 1), fat(0, 0.6, 0), RGB(0, 255, 0), Enum.Material.SmoothPlastic, glow({ Transparency = 1 }))
		part(fight, "FightBossSpawn", V(1, 1, 1), CFrame.lookAt(fpos(0, 0.6, 60), fpos(0, 0.6, -120)), RGB(0, 255, 0), Enum.Material.SmoothPlastic, glow({ Transparency = 1 }))
		local spawns = folder("FightSpawns", fight)
		for i = 1, 8 do
			local a = -math.pi / 2 + (i - 4.5) * 0.16
			local p = fpos(math.cos(a) * 130, 3.6, math.sin(a) * 130)
			part(spawns, "Spawn" .. i, V(1, 1, 1), CFrame.lookAt(p, fpos(0, 3.6, 0)), RGB(0, 255, 0), Enum.Material.SmoothPlastic, glow({ Transparency = 1 }))
		end
		local padCF = fat(0, 0, -160)
		part(fight, "ReturnPadBase", V(0.6, 12, 12), padCF * CFrame.new(0, 0.7, 0) * AXIS_Y, RGB(60, 56, 70), Enum.Material.Metal, CYL)
		local fpad = part(fight, "ReturnPad", V(9, 4, 9), padCF * CFrame.new(0, 3, 0), RGB(0, 255, 0), Enum.Material.SmoothPlastic, glow({ Transparency = 1 }))
		local frp = Instance.new("ProximityPrompt")
		frp.Name = "ReturnHome"
		frp.ActionText = "Return Home"
		frp.ObjectText = "Time Gate"
		frp.HoldDuration = 0.6
		frp.MaxActivationDistance = 10
		frp.RequiresLineOfSight = false
		frp.Parent = fpad
	end

	model:SetAttribute("AltarState", "Idle")
	model.Parent = workspace
	print(("[BlackGokuArena] built at (%.0f, %.0f, %.0f), radius %d"):format(ORIGIN.X, ORIGIN.Y, ORIGIN.Z, R))
end
