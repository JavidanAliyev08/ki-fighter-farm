-- Hər Plot-a "Conveyor" maşını qurur (edit rejimdə, KFF Sync plugin tərəfindən).
-- Koordinatlar Plot.Base-ə nisbətəndir (Base üstü local Y = 2, giriş local -Z tərəfdədir).
-- Maşın girişə (oyunçuya) baxır: iki qülləli darvaza, ortada böyük ekran, ekranın önündə qısa lent.
-- Crate sağ qüllənin portalından çıxır, ortada dayanır, gedəndə sol qüllənin portalına girir.
-- Plot.Pads (Z -17..19) üzərinə heç nə qurulmur.

local Z_BACK = -19          -- maşının arxa üzü (pad-lərdən əvvəl)
local TOWER_D = 8           -- qüllə dərinliyi (lent qüllələrin arasında qalır)
local X_LEFT = 12           -- sol qüllənin xarici kənarı (mərkəzi yol və Collector boş qalsın)
local X_RIGHT = 44          -- sağ qüllənin xarici kənarı
local TOWER_W = 7
local SCREEN_W = 18         -- ekranın eni = qüllələr arası boşluq (X_RIGHT - X_LEFT - 2 * TOWER_W)
local TOWER_H = 18
local BELT_W = 5
local GROUND = 2.02         -- Base üstündən bir az yuxarı (z-fighting olmasın)
local BELT_TOP = GROUND + 2.5
local CRATE = 5             -- ConveyorConfig.CrateSize ilə eyni olmalıdır

local DARK = Color3.fromRGB(22, 26, 48)
local DARK2 = Color3.fromRGB(38, 44, 78)
local TRIM = Color3.fromRGB(70, 78, 120)
local SCREEN = Color3.fromRGB(150, 200, 235)
local CYAN = Color3.fromRGB(0, 215, 255)
local ORANGE = Color3.fromRGB(255, 150, 30)
local GOLD = Color3.fromRGB(255, 205, 50)
local GREEN = Color3.fromRGB(70, 255, 100)

local function part(parent, name, size, cf, props)
	local p = Instance.new("Part")
	p.Name = name
	p.Size = size
	p.CFrame = cf
	p.Anchored = true
	p.TopSurface = Enum.SurfaceType.Smooth
	p.BottomSurface = Enum.SurfaceType.Smooth
	p.Material = Enum.Material.SmoothPlastic
	p.Color = DARK
	for k, v in pairs(props or {}) do
		p[k] = v
	end
	p.Parent = parent
	return p
end

local function neon(parent, name, size, cf, color, extra)
	local props = { Material = Enum.Material.Neon, Color = color or CYAN, CanCollide = false, CastShadow = false }
	for k, v in pairs(extra or {}) do
		props[k] = v
	end
	return part(parent, name, size, cf, props)
end

local function textLabel(parent, name, text, color, height, order)
	local t = Instance.new("TextLabel")
	t.Name = name
	t.LayoutOrder = order
	t.BackgroundTransparency = 1
	t.Size = UDim2.new(1, 0, height, 0)
	t.Font = Enum.Font.FredokaOne
	t.TextScaled = true
	t.Text = text
	t.TextColor3 = color
	local s = Instance.new("UIStroke")
	s.Thickness = 3
	s.Color = Color3.fromRGB(10, 10, 20)
	s.Parent = t
	t.Parent = parent
	return t
end

local function list(parent, padding)
	local l = Instance.new("UIListLayout")
	l.HorizontalAlignment = Enum.HorizontalAlignment.Center
	l.SortOrder = Enum.SortOrder.LayoutOrder
	l.Padding = UDim.new(padding or 0, 0)
	l.Parent = parent
end

local function billboard(adornee, name, size, offset)
	local gui = Instance.new("BillboardGui")
	gui.Name = name
	gui.Size = size
	gui.StudsOffset = offset
	gui.LightInfluence = 0
	gui.MaxDistance = 120
	list(gui)
	gui.Parent = adornee
	return gui
end

local function prompt(parent, name, action)
	local pp = Instance.new("ProximityPrompt")
	pp.Name = name
	pp.ActionText = action
	pp.ObjectText = "Conveyor"
	pp.HoldDuration = 0
	pp.MaxActivationDistance = 10
	pp.RequiresLineOfSight = false
	pp.Parent = parent
	return pp
end

local function buildConveyor(plot)
	local base = plot:FindFirstChild("Base")
	if not base then
		warn("[Conveyors] Base missing in " .. plot.Name)
		return
	end
	local old = plot:FindFirstChild("Conveyor")
	if old then
		old:Destroy()
	end

	local bcf = base.CFrame
	local function at(x, y, z)
		return bcf * CFrame.new(x, y, z)
	end

	local model = Instance.new("Model")
	model.Name = "Conveyor"

	local towerZ = Z_BACK - TOWER_D / 2
	local zFront = Z_BACK - TOWER_D
	local innerL = X_LEFT + TOWER_W
	local innerR = X_RIGHT - TOWER_W
	local midX = (innerL + innerR) / 2
	local gapW = innerR - innerL
	local beltZ = zFront + BELT_W / 2 -- fırlanan crate ekrana dəyməsin deyə öndə
	local crateY = BELT_TOP + CRATE / 2 + 0.6

	---------------------------------------------------------------- Qüllələr
	for _, side in ipairs({ -1, 1 }) do
		local tx = side < 0 and X_LEFT + TOWER_W / 2 or X_RIGHT - TOWER_W / 2
		local tower = part(model, "Tower", Vector3.new(TOWER_W, TOWER_H, TOWER_D), at(tx, GROUND + TOWER_H / 2, towerZ), { Color = DARK })
		if side < 0 then
			model.PrimaryPart = tower
		end
		-- ön üzdə neon kənarlar
		for _, ex in ipairs({ -1, 1 }) do
			neon(model, "TowerEdge", Vector3.new(0.4, TOWER_H - 1, 0.4), at(tx + ex * (TOWER_W / 2 - 0.2), GROUND + TOWER_H / 2, zFront - 0.15))
		end
		neon(model, "TowerBand", Vector3.new(TOWER_W + 0.2, 0.4, TOWER_D + 0.2), at(tx, GROUND + 3, towerZ))
		-- Ki kürəsi emblemi
		local orbY = GROUND + TOWER_H * 0.62
		neon(model, "EmblemRing", Vector3.new(0.4, 5.6, 5.6), at(tx, orbY, zFront - 0.25) * CFrame.Angles(0, math.rad(90), 0), CYAN, { Shape = Enum.PartType.Cylinder })
		part(model, "EmblemBack", Vector3.new(0.3, 4.8, 4.8), at(tx, orbY, zFront - 0.2) * CFrame.Angles(0, math.rad(90), 0), { Shape = Enum.PartType.Cylinder, Color = DARK2, CanCollide = false })
		neon(model, "EmblemOrb", Vector3.new(3.2, 3.2, 3.2), at(tx, orbY, zFront - 0.3), ORANGE, { Shape = Enum.PartType.Ball })
		-- alt panel
		part(model, "TowerPanel", Vector3.new(TOWER_W - 2, 4, 0.3), at(tx, GROUND + 6.5, zFront - 0.15), { Color = DARK2 })
		-- qüllə başlığı
		part(model, "TowerCap", Vector3.new(TOWER_W + 0.8, 0.8, TOWER_D + 0.8), at(tx, GROUND + TOWER_H + 0.4, towerZ), { Color = GOLD, Material = Enum.Material.SmoothPlastic })
		-- portal (lent səviyyəsində, qüllənin daxili üzündə)
		local px = side < 0 and innerL + 0.15 or innerR - 0.15
		neon(model, "Portal", Vector3.new(0.2, CRATE + 1.6, BELT_W), at(px, BELT_TOP + (CRATE + 1.6) / 2, beltZ), CYAN, { Transparency = 0.25 })
	end

	---------------------------------------------------------------- Üst tir
	local beamY = GROUND + TOWER_H + 1.6
	part(model, "TopBeam", Vector3.new(X_RIGHT - X_LEFT + 2, 1.6, 2.4), at(midX, beamY, towerZ), { Color = DARK2 })
	neon(model, "TopBeamGlow", Vector3.new(X_RIGHT - X_LEFT + 2.2, 0.35, 2.6), at(midX, beamY - 0.95, towerZ), CYAN)
	for _, x in ipairs({ X_LEFT - 0.5, X_RIGHT + 0.5 }) do
		part(model, "BeamCap", Vector3.new(2, 2.2, 3), at(x, beamY, towerZ), { Color = GOLD })
	end
	-- asılı Ki kürələri
	local orbCount = math.floor(gapW / 4)
	for i = 1, orbCount do
		local x = innerL + gapW * (i - 0.5) / orbCount
		part(model, "OrbChain", Vector3.new(0.2, 1.6, 0.2), at(x, beamY - 1.6, zFront + 0.6), { Color = TRIM, CanCollide = false })
		neon(model, "HangingOrb", Vector3.new(1.4, 1.4, 1.4), at(x, beamY - 3, zFront + 0.6), ORANGE, { Shape = Enum.PartType.Ball })
	end

	---------------------------------------------------------------- Ekran
	---------------------------------------------------------------- Arxa divar: sıx slatlar
	local slatY = GROUND + (TOWER_H - 1.2) / 2 + 0.6
	for x = X_LEFT + 1, X_RIGHT - 1, 1.8 do
		local dark = math.floor((x - X_LEFT) / 1.8) % 2 == 0
		part(model, "Slat", Vector3.new(1.1, TOWER_H - 1.2, 0.8), at(x, slatY, -18.6), { Color = dark and DARK2 or TRIM })
	end
	neon(model, "SlatGlow", Vector3.new(X_RIGHT - X_LEFT, 0.3, 0.3), at(midX, GROUND + TOWER_H - 0.6, -18.2), CYAN)

	---------------------------------------------------------------- Ön korkuluq: sıx dirəklər
	for x = X_LEFT + 1, X_RIGHT - 1, 2.2 do
		part(model, "RailPost", Vector3.new(0.8, BELT_TOP - GROUND + 0.5, 0.8), at(x, GROUND + (BELT_TOP - GROUND + 0.5) / 2, zFront - 0.6), { Color = TRIM })
	end
	neon(model, "RailTop", Vector3.new(X_RIGHT - X_LEFT, 0.3, 0.6), at(midX, BELT_TOP + 0.1, zFront - 0.6), CYAN)

	local screenBottom = BELT_TOP + 0.2
	local screenTop = GROUND + TOWER_H - 0.5
	local screenH = screenTop - screenBottom
	part(model, "ScreenFrame", Vector3.new(SCREEN_W, screenH + 1, 1), at(midX, screenBottom + screenH / 2, Z_BACK - 0.5), { Color = DARK2 })
	local screen = part(model, "Screen", Vector3.new(SCREEN_W - 1, screenH, 0.3), at(midX, screenBottom + screenH / 2, Z_BACK - 1.2), {
		Color = SCREEN,
		Material = Enum.Material.Glass,
		Transparency = 0.05,
	})
	local sg = Instance.new("SurfaceGui")
	sg.Name = "ScreenGui"
	sg.Face = Enum.NormalId.Front
	sg.LightInfluence = 0
	sg.PixelsPerStud = 24
	local pad = Instance.new("UIPadding")
	pad.PaddingTop = UDim.new(0.04, 0)
	pad.PaddingBottom = UDim.new(0.44, 0) -- alt hissəni crate örtür
	pad.PaddingLeft = UDim.new(0.04, 0)
	pad.PaddingRight = UDim.new(0.04, 0)
	pad.Parent = sg
	list(sg, 0.02)
	textLabel(sg, "Title", "CRATE CONVEYOR", Color3.new(1, 1, 1), 0.22, 1)
	textLabel(sg, "Level", "CONVEYOR LEVEL 1/25", GOLD, 0.24, 2)
	textLabel(sg, "Luck", "LUCK x1.00", GREEN, 0.2, 3)
	textLabel(sg, "Crate", "PRESS ROLL!", CYAN, 0.24, 4)
	sg.Parent = screen

	---------------------------------------------------------------- Lent
	part(model, "BeltBase", Vector3.new(gapW, BELT_TOP - 1 - GROUND, BELT_W + 1), at(midX, GROUND + (BELT_TOP - 1 - GROUND) / 2, beltZ), {
		Color = DARK2,
		Material = Enum.Material.Metal,
	})
	neon(model, "BeltBaseGlow", Vector3.new(gapW, 0.3, 0.2), at(midX, GROUND + 0.8, beltZ - (BELT_W + 1) / 2 - 0.05))
	part(model, "Belt", Vector3.new(gapW, 1, BELT_W), at(midX, BELT_TOP - 0.5, beltZ), {
		Material = Enum.Material.DiamondPlate,
		Color = TRIM,
	})
	for _, side in ipairs({ -1, 1 }) do
		neon(model, "Rail", Vector3.new(gapW, 0.4, 0.5), at(midX, BELT_TOP + 0.2, beltZ + side * (BELT_W / 2 + 0.25)))
	end
	-- ox işarələri (sağdan sola), mərkəzin yanında yox
	local arrows = Instance.new("Folder")
	arrows.Name = "Arrows"
	arrows.Parent = model
	for x = innerR - 2, innerL + 1.5, -3 do
		if math.abs(x - midX) > 3.6 then
			for _, side in ipairs({ -1, 1 }) do
				neon(arrows, "Arrow", Vector3.new(1.8, 0.2, 0.4),
					at(x, BELT_TOP + 0.05, beltZ + side * 0.65) * CFrame.Angles(0, -side * math.rad(35), 0),
					CYAN, { CanQuery = false })
			end
		end
	end

	-- crate yolunun nöqtələri (görünməz)
	local hidden = { Transparency = 1, CanCollide = false, CanQuery = false, CanTouch = false }
	part(model, "Start", Vector3.new(1, 1, 1), at(innerR + 1.5, crateY, beltZ), hidden)
	part(model, "Center", Vector3.new(1, 1, 1), at(midX, crateY, beltZ), hidden)
	part(model, "End", Vector3.new(1, 1, 1), at(innerL - 1.5, crateY, beltZ), hidden)

	-- crate-in altında böyük yazı (ad / saga / qiymət)
	local labelPart = part(model, "CrateLabel", Vector3.new(1, 1, 1), at(midX, GROUND + 1.6, zFront - 2), hidden)
	local lb = billboard(labelPart, "LabelGui", UDim2.new(0, 360, 0, 120), Vector3.new(0, 0, 0))
	lb.Enabled = false
	textLabel(lb, "Name", "", Color3.new(1, 1, 1), 0.42, 1)
	textLabel(lb, "Saga", "", Color3.fromRGB(255, 110, 200), 0.3, 2)
	textLabel(lb, "Price", "", GREEN, 0.28, 3)

	-- crate-in qarşısında yer dairəsi (rəngi crate-in nadirliyinə görə dəyişir)
	neon(model, "CenterRing", Vector3.new(0.2, 6, 6), at(midX, GROUND + 0.1, zFront - 6) * CFrame.Angles(0, 0, math.rad(90)),
		CYAN, { Shape = Enum.PartType.Cylinder, Transparency = 0.25, CanQuery = false })

	---------------------------------------------------------------- ROLL lövhəsi
	local rollX, rollZ = innerL - 2, zFront - 7
	for _, dx in ipairs({ -2, 2 }) do
		part(model, "RollPost", Vector3.new(0.5, 2.6, 0.5), at(rollX + dx, GROUND + 1.3, rollZ + 0.4), { Color = TRIM })
	end
	local roll = part(model, "RollButton", Vector3.new(6, 2.8, 0.4), at(rollX, GROUND + 3.1, rollZ) * CFrame.Angles(math.rad(25), 0, 0), {
		Color = Color3.fromRGB(40, 180, 70),
	})
	local rg = Instance.new("SurfaceGui")
	rg.Face = Enum.NormalId.Front
	rg.LightInfluence = 0
	rg.PixelsPerStud = 40
	list(rg)
	textLabel(rg, "Title", "ROLL!", Color3.new(1, 1, 1), 1, 1)
	rg.Parent = roll
	neon(model, "RollGlow", Vector3.new(6.3, 3.1, 0.2), at(rollX, GROUND + 3.1, rollZ + 0.25) * CFrame.Angles(math.rad(25), 0, 0), GREEN)
	prompt(roll, "RollPrompt", "ROLL")

	---------------------------------------------------------------- Upgrade dairəsi
	local up = neon(model, "UpgradeButton", Vector3.new(0.3, 6, 6), at(innerR + 3, GROUND + 0.15, zFront - 7) * CFrame.Angles(0, 0, math.rad(90)),
		CYAN, { Shape = Enum.PartType.Cylinder, CanQuery = false })
	local ub = billboard(up, "InfoGui", UDim2.new(0, 230, 0, 100), Vector3.new(0, 4.5, 0))
	textLabel(ub, "Title", "⬆ Luck", GREEN, 0.36, 1)
	textLabel(ub, "Level", "Upgrade Conveyor", Color3.new(1, 1, 1), 0.32, 2)
	textLabel(ub, "Cost", "$100", GREEN, 0.32, 3)
	prompt(up, "UpgradePrompt", "Upgrade")

	model.Parent = plot
end

return function()
	local plots = workspace:FindFirstChild("Plots")
	if not plots then
		warn("[Conveyors] workspace.Plots not found")
		return
	end
	for _, plot in ipairs(plots:GetChildren()) do
		if plot:IsA("Model") then
			buildConveyor(plot)
		end
	end
end
