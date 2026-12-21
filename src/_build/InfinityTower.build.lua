-- Infinity Tower binası: workspace.InfinityTower yaradır (köhnəsini silir).
-- Giriş qapısında ProximityPrompt "OpenTower" -> TowerUI.client.lua pəncərəni açır.
-- Yer (prioritet): workspace.TowerSpot Part-ı -> TOWER_POS -> mərkəzin ətrafında avtomatik boş yer.
-- Qülləni köçürmək: Studio-da istədiyin yerə "TowerSpot" adlı Part qoy, sonra bu faylı yenidən build et.

local HUB = Vector3.new(-3, 0, 3) -- KI FIGHTER FARM yazısı / CubeShrine mərkəzi
local TOWER_POS: Vector3? = nil -- əl ilə yer: məs. Vector3.new(-70, 0, 10) (Y istifadə olunmur)
local FOOTPRINT = 42 -- yoxlanılan sahə (stud)

-- Tenkaichi Budokai palitrası
local TILE = Color3.fromRGB(236, 232, 218)
local TILE2 = Color3.fromRGB(214, 209, 194)
local RIM = Color3.fromRGB(168, 162, 148)
local WALL = Color3.fromRGB(246, 240, 224)
local RED = Color3.fromRGB(196, 44, 34)
local ROOF = Color3.fromRGB(214, 96, 32)
local WOOD = Color3.fromRGB(92, 52, 30)
local GRASS = Color3.fromRGB(96, 150, 70)
local TRIM = Color3.fromRGB(40, 30, 26)
local ORANGE = Color3.fromRGB(255, 150, 40)
local GOLD = Color3.fromRGB(255, 205, 70)

local function ignoreList(): { Instance }
	local list = {}
	for _, p in ipairs(game:GetService("Players"):GetPlayers()) do
		if p.Character then table.insert(list, p.Character) end
	end
	return list
end

local function groundY(x: number, z: number, ignore: { Instance }): number?
	local params = RaycastParams.new()
	params.FilterType = Enum.RaycastFilterType.Exclude
	local exclude = table.clone(ignore)
	for _ = 1, 20 do
		params.FilterDescendantsInstances = exclude
		local hit = workspace:Raycast(Vector3.new(x, 400, z), Vector3.new(0, -800, 0), params)
		if not hit then return nil end
		local inst = hit.Instance
		if inst:IsA("Terrain") or (inst.CanCollide and inst.Transparency < 0.9) then
			return hit.Position.Y
		end
		table.insert(exclude, inst)
	end
	return nil
end

-- Sahə boşdursa və yer təxminən düzdürsə yerin hündürlüyünü qaytarır
local function siteHeight(x: number, z: number, ignore: { Instance }): number?
	local h = FOOTPRINT / 2
	local ys = {}
	for _, o in ipairs({ { 0, 0 }, { h, h }, { -h, h }, { h, -h }, { -h, -h } }) do
		local y = groundY(x + o[1], z + o[2], ignore)
		if not y then return nil end
		table.insert(ys, y)
	end
	local lo, hi = math.min(table.unpack(ys)), math.max(table.unpack(ys))
	if hi - lo > 8 then return nil end
	-- yerin üstündə heç bir part olmasın (terrain sayılmır)
	local params = OverlapParams.new()
	params.FilterType = Enum.RaycastFilterType.Exclude
	params.FilterDescendantsInstances = ignore
	local box = CFrame.new(x, hi + 31, z)
	local hits = workspace:GetPartBoundsInBox(box, Vector3.new(FOOTPRINT, 60, FOOTPRINT), params)
	for _, p in ipairs(hits) do
		if p.Transparency < 0.95 or p.CanCollide then return nil end
	end
	return lo
end

local function pickSite(ignore: { Instance }): Vector3
	-- 1) Studio-da qoyulmuş marker: workspace.TowerSpot (istənilən Part)
	local spot = workspace:FindFirstChild("TowerSpot")
	if spot and spot:IsA("BasePart") then
		spot.Transparency = 1
		spot.CanCollide = false
		spot.CanQuery = false
		spot.CanTouch = false
		spot.Anchored = true
		local p = spot.Position
		local list = table.clone(ignore)
		table.insert(list, spot)
		local y = groundY(p.X, p.Z, list) or p.Y
		return Vector3.new(p.X, y, p.Z)
	end
	-- 2) koddakı TOWER_POS, 3) avtomatik axtarış
	if TOWER_POS then
		local y = groundY(TOWER_POS.X, TOWER_POS.Z, ignore) or 0
		return Vector3.new(TOWER_POS.X, y, TOWER_POS.Z)
	end
	for _, r in ipairs({ 60, 75, 90, 110, 130 }) do
		for i = 0, 11 do
			local a = math.rad(i * 30 + 15)
			local x, z = HUB.X + math.cos(a) * r, HUB.Z + math.sin(a) * r
			local y = siteHeight(x, z, ignore)
			if y then return Vector3.new(x, y, z) end
		end
	end
	warn("[InfinityTower] boş yer tapılmadı, TOWER_POS təyin et")
	return Vector3.new(HUB.X - 70, groundY(HUB.X - 70, HUB.Z, ignore) or 0, HUB.Z)
end

local function part(parent: Instance, name: string, size: Vector3, cf: CFrame, color: Color3, props: { [string]: any }?)
	local p = Instance.new("Part")
	p.Name = name
	p.Size = size
	p.CFrame = cf
	p.Color = color
	p.Anchored = true
	p.Material = Enum.Material.Slate
	p.TopSurface = Enum.SurfaceType.Smooth
	p.BottomSurface = Enum.SurfaceType.Smooth
	for k, v in pairs(props or {}) do
		(p :: any)[k] = v
	end
	p.Parent = parent
	return p
end

local function neon(props: { [string]: any }?)
	local t = { Material = Enum.Material.Neon, CanCollide = false, CastShadow = false }
	for k, v in pairs(props or {}) do t[k] = v end
	return t
end

local function textLabel(parent: Instance, text: string, color: Color3, height: number, font: Enum.Font?)
	local t = Instance.new("TextLabel")
	t.BackgroundTransparency = 1
	t.Size = UDim2.fromScale(1, height)
	t.Font = font or Enum.Font.FredokaOne
	t.TextScaled = true
	t.Text = text
	t.TextColor3 = color
	local s = Instance.new("UIStroke")
	s.Thickness = 3
	s.Color = Color3.fromRGB(20, 10, 30)
	s.Parent = t
	t.Parent = parent
	return t
end

local function build()
	local ignore = ignoreList()
	local site = pickSite(ignore)
	local look = Vector3.new(HUB.X, site.Y, HUB.Z) - site
	look = look.Magnitude > 1 and look.Unit or Vector3.new(0, 0, 1)
	-- F: yerə oturur, irəli (-Z lokal) mərkəzə baxır
	local F = CFrame.lookAt(site, site + look)
	local function at(x: number, y: number, z: number): CFrame
		return F * CFrame.new(x, y, z)
	end

	local model = Instance.new("Model")
	model.Name = "InfinityTower" -- ad saxlanılır (Travel/TowerUI/Tutorial bu ada baxır)

	local function wedge(name: string, size: Vector3, cf: CFrame, color: Color3)
		local w = Instance.new("WedgePart")
		w.Name = name
		w.Size = size
		w.CFrame = cf
		w.Color = color
		w.Anchored = true
		w.Material = Enum.Material.SmoothPlastic
		w.Parent = model
		return w
	end

	-- Özül: ot sahəsi (yamaclarda havada qalmasın deyə aşağı uzanır)
	part(model, "Foundation", Vector3.new(42, 10, 42), at(0, -4, 0), GRASS, { Material = Enum.Material.Grass })

	-- Döyüş meydançası (24x24, ağ daş plitələr)
	local RZ = -5
	part(model, "RingBase", Vector3.new(24, 3, 24), at(0, 2.5, RZ), RIM, { Material = Enum.Material.Concrete })
	part(model, "RingRim", Vector3.new(24.6, 0.4, 24.6), at(0, 3.7, RZ), TRIM, { Material = Enum.Material.SmoothPlastic })
	for ix = 0, 5 do
		for iz = 0, 5 do
			local x, z = -10 + ix * 4, RZ - 10 + iz * 4
			part(model, "Tile", Vector3.new(3.88, 0.4, 3.88), at(x, 4, z), ((ix + iz) % 2 == 0) and TILE or TILE2, { Material = Enum.Material.Marble })
		end
	end
	-- qabaq və arxa pilləkənlər
	for s = 0, 2 do
		for _, side in ipairs({ -1, 1 }) do
			local z = RZ + side * (12 + 0.75 + (2 - s) * 1.5)
			part(model, "Step", Vector3.new(8, 1, 1.5), at(0, 1.54 + s, z), TILE2, { Material = Enum.Material.Marble })
		end
	end

	-- Yan tribunalar
	for _, sx in ipairs({ -1, 1 }) do
		for t = 1, 3 do
			part(model, "Stand", Vector3.new(2, t, 20), at(sx * (13.5 + t * 2), 1 + t / 2, RZ), (t % 2 == 1) and TILE2 or RIM, { Material = Enum.Material.Concrete })
			part(model, "StandSeat", Vector3.new(2, 0.2, 20), at(sx * (13.5 + t * 2), 1 + t + 0.1, RZ), RED, { Material = Enum.Material.Fabric })
		end
	end

	-- Bayraq dirəkləri (künclərdə)
	local flagColors = { RED, Color3.fromRGB(255, 200, 40), Color3.fromRGB(50, 110, 220), Color3.fromRGB(60, 170, 80) }
	local corners = { { -19.5, -19.5 }, { 19.5, -19.5 }, { -19.5, 19.5 }, { 19.5, 19.5 } }
	for i, c in ipairs(corners) do
		part(model, "FlagPole", Vector3.new(0.5, 16, 0.5), at(c[1], 9, c[2]), WOOD, { Material = Enum.Material.Wood })
		part(model, "FlagTop", Vector3.new(0.9, 0.9, 0.9), at(c[1], 17.2, c[2]), GOLD, { Material = Enum.Material.Metal, Shape = Enum.PartType.Ball })
		local dir = c[1] > 0 and -1 or 1
		part(model, "Flag", Vector3.new(4, 2.6, 0.15), at(c[1] + dir * 2.25, 15.4, c[2]), flagColors[i], { Material = Enum.Material.Fabric, CanCollide = false })
	end

	-- Məbəd binası (arxada, qapı meydançaya baxır)
	local BZ, BW, BD, BH = 16, 26, 10, 12 -- mərkəz Z, en, dərinlik, hündürlük
	local bFront = BZ - BD / 2
	part(model, "Veranda", Vector3.new(BW + 4, 1, BD + 4), at(0, 1.5, BZ), RIM, { Material = Enum.Material.Concrete })
	part(model, "Hall", Vector3.new(BW, BH - 0.1, BD), at(0, 2.05 + (BH - 0.1) / 2, BZ), WALL, { Material = Enum.Material.Plaster })
	part(model, "HallBeam", Vector3.new(BW + 0.4, 0.8, BD + 0.4), at(0, 2 + BH - 0.35, BZ), WOOD, { Material = Enum.Material.Wood })
	part(model, "HallBase", Vector3.new(BW + 0.4, 1, BD + 0.4), at(0, 2.5, BZ), RED, { Material = Enum.Material.SmoothPlastic })
	for _, x in ipairs({ -12, -7, 7, 12 }) do
		part(model, "Column", Vector3.new(1.4, BH - 0.1, 1.4), at(x, 2 + (BH - 0.1) / 2, bFront - 1.2), RED, { Material = Enum.Material.SmoothPlastic })
		part(model, "ColumnCap", Vector3.new(2, 0.6, 2), at(x, 2 + BH - 0.25, bFront - 1.2), GOLD, { Material = Enum.Material.Metal })
	end
	-- pəncərələr (taxta barmaqlıqlı)
	for _, x in ipairs({ -9.5, 9.5 }) do
		part(model, "Window", Vector3.new(3, 4, 0.3), at(x, 8, bFront - 0.1), WOOD, { Material = Enum.Material.Wood })
		part(model, "WindowPaper", Vector3.new(2.4, 3.4, 0.2), at(x, 8, bFront - 0.25), Color3.fromRGB(255, 236, 190), neon({ Transparency = 0.2 }))
	end

	-- Dam (2 qat, narıncı kirəmit)
	local roofY = 2 + BH
	wedge("Roof1F", Vector3.new(BW + 6, 4, BD / 2 + 3), at(0, roofY + 2, BZ - (BD / 2 + 3) / 2), ROOF)
	wedge("Roof1B", Vector3.new(BW + 6, 4, BD / 2 + 3), at(0, roofY + 2, BZ + (BD / 2 + 3) / 2) * CFrame.Angles(0, math.pi, 0), ROOF)
	part(model, "Eave1", Vector3.new(BW + 6.4, 0.4, BD + 6.4), at(0, roofY + 0.2, BZ), TRIM, { Material = Enum.Material.Wood })
	part(model, "Upper", Vector3.new(16, 4.9, 6), at(0, roofY + 4.45, BZ), WALL, { Material = Enum.Material.Plaster })
	part(model, "UpperBeam", Vector3.new(16.4, 0.6, 6.4), at(0, roofY + 6.75, BZ), WOOD, { Material = Enum.Material.Wood })
	wedge("Roof2F", Vector3.new(20, 3, 5), at(0, roofY + 8.5, BZ - 2.5), ROOF)
	wedge("Roof2B", Vector3.new(20, 3, 5), at(0, roofY + 8.5, BZ + 2.5) * CFrame.Angles(0, math.pi, 0), ROOF)
	part(model, "Ridge", Vector3.new(21, 0.7, 0.9), at(0, roofY + 10.3, BZ), TRIM, { Material = Enum.Material.Wood })
	for _, x in ipairs({ -10.5, 10.5 }) do
		part(model, "RidgeHorn", Vector3.new(0.8, 2, 0.8), at(x, roofY + 11.2, BZ) * CFrame.Angles(0, 0, x > 0 and -0.4 or 0.4), GOLD, { Material = Enum.Material.Metal })
	end
	local top = part(model, "RoofOrb", Vector3.new(2.2, 2.2, 2.2), at(0, roofY + 11.8, BZ), ORANGE, neon({ Shape = Enum.PartType.Ball }))
	local light = Instance.new("PointLight")
	light.Color = ORANGE
	light.Range = 40
	light.Brightness = 2
	light.Parent = top

	-- Uzaqdan görünən ad
	local bb = Instance.new("BillboardGui")
	bb.Name = "TowerTitle"
	bb.Size = UDim2.fromScale(34, 10)
	bb.StudsOffset = Vector3.new(0, 7, 0)
	bb.LightInfluence = 0
	bb.MaxDistance = 600
	local list = Instance.new("UIListLayout")
	list.HorizontalAlignment = Enum.HorizontalAlignment.Center
	list.Parent = bb
	textLabel(bb, "天下一武道会", GOLD, 0.28)
	textLabel(bb, "TENKAICHI BUDOKAI", ORANGE, 0.47)
	textLabel(bb, "200 Floors", Color3.fromRGB(255, 240, 210), 0.25)
	bb.Parent = top

	-- Giriş qapısı (veranda üzərində)
	local front = bFront
	local door = part(model, "Door", Vector3.new(7, 8, 0.4), at(0, 6, front - 0.1), Color3.fromRGB(30, 14, 8), {
		Material = Enum.Material.Wood,
	})
	door.CanCollide = false
	part(model, "DoorGlow", Vector3.new(6.2, 7.2, 0.2), at(0, 6, front - 0.35), Color3.fromRGB(255, 170, 60), neon({ Transparency = 0.6 }))
	for _, x in ipairs({ -4, 4 }) do
		part(model, "DoorPost", Vector3.new(1, 9, 1.2), at(x, 6.5, front - 0.4), RED, { Material = Enum.Material.SmoothPlastic })
	end
	part(model, "DoorTop", Vector3.new(10, 1, 1.4), at(0, 10.5, front - 0.4), RED, { Material = Enum.Material.SmoothPlastic })
	-- torii tipli giriş qapısı (meydançanın qabağında)
	local gz = -20
	for _, x in ipairs({ -5.5, 5.5 }) do
		part(model, "GatePost", Vector3.new(1.2, 11, 1.2), at(x, 6.5, gz), RED, { Material = Enum.Material.SmoothPlastic })
	end
	part(model, "GateBeam", Vector3.new(14, 1, 1.4), at(0, 12.3, gz), TRIM, { Material = Enum.Material.Wood })
	part(model, "GateBeam2", Vector3.new(12, 0.7, 1), at(0, 10.6, gz), RED, { Material = Enum.Material.SmoothPlastic })
	for _, x in ipairs({ -7.5, 7.5 }) do
		part(model, "Brazier", Vector3.new(1.6, 3, 1.6), at(x, 2.5, gz), TRIM)
		local fire = part(model, "BrazierFire", Vector3.new(1.2, 1.2, 1.2), at(x, 4.4, gz), ORANGE, neon({ Shape = Enum.PartType.Ball }))
		local f = Instance.new("Fire")
		f.Color = ORANGE
		f.SecondaryColor = GOLD
		f.Size = 4
		f.Heat = 8
		f.Parent = fire
	end

	-- Qapının üstündəki lövhə
	local sign = part(model, "Sign", Vector3.new(14, 2.4, 0.5), at(0, 12, front - 0.5), TRIM, { Material = Enum.Material.Wood })
	part(model, "SignFrame", Vector3.new(14.8, 3, 0.3), at(0, 12, front - 0.3), GOLD, { Material = Enum.Material.Metal })
	local sg = Instance.new("SurfaceGui")
	sg.Face = Enum.NormalId.Front
	sg.LightInfluence = 0
	sg.PixelsPerStud = 40
	sg.Parent = sign
	textLabel(sg, "TENKAICHI BUDOKAI", GOLD, 1)

	local prompt = Instance.new("ProximityPrompt")
	prompt.Name = "OpenTower"
	prompt.ActionText = "Enter"
	prompt.ObjectText = "Tenkaichi Budokai"
	prompt.HoldDuration = 0
	prompt.MaxActivationDistance = 16
	prompt.RequiresLineOfSight = false
	prompt.Parent = door

	-- teleport nöqtəsi (Travel "Tower"): meydançanın ortası (plitələrin üstü 4.2), məbədə baxır
	part(model, "TeleportPoint", Vector3.new(1, 1, 1), at(0, 7.5, RZ) * CFrame.Angles(0, math.pi, 0), TRIM, {
		Transparency = 1, CanCollide = false, CanQuery = false, CanTouch = false,
	})

	model.PrimaryPart = door
	model.Parent = workspace
	print(("[InfinityTower] built at (%.0f, %.0f, %.0f)"):format(site.X, site.Y, site.Z))
end

return function()
	-- bütün köhnə nüsxələri sil (qalan nüsxə yer kimi ölçülürdü -> arena havada qalırdı); yeri saxla
	local keep: Vector3? = nil
	for _, c in ipairs(workspace:GetChildren()) do
		if c.Name == "InfinityTower" then
			local fnd = c:FindFirstChild("Foundation") or c:FindFirstChild("Foundation1")
			if not keep and fnd and fnd:IsA("BasePart") then keep = fnd.Position end
			c:Destroy()
		end
	end
	if keep and not TOWER_POS then TOWER_POS = Vector3.new(keep.X, 0, keep.Z) end
	build()
end
