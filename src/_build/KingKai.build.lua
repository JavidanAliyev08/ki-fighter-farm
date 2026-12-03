-- King Kai (Kaio-sama) NPC: Capsule Market-in -X tərəfində (Weapon / Trait Shop-un yanında) kiçik planet.
-- workspace.KingKai: yaşıl planet günbəzi, dairəvi ev, qırmızı maşın, ağac, Bubbles, King Kai, "KING KAI" yazısı.
-- Prompt adı "OpenEvolution" -> EvolutionUI.client.lua pəncərəni açır. İdempotent: köhnəsini silir.

local POS = Vector3.new(-71, 0, 147) -- market plazasının -X kənarından kənarda; yeri dəyişmək üçün yalnız bunu dəyiş
local LOOK = Vector3.new(1, 0, 0) -- market-ə (shop-lara) baxır

local BLUE = Color3.fromRGB(70, 125, 225)
local SHIRT = Color3.fromRGB(28, 30, 48)
local TRIM = Color3.fromRGB(240, 240, 245)
local BLACK = Color3.fromRGB(15, 15, 20)
local GRASS = Color3.fromRGB(140, 215, 95)
local CREAM = Color3.fromRGB(245, 232, 200)
local ROOF = Color3.fromRGB(175, 55, 45)
local CAR = Color3.fromRGB(215, 40, 40)
local GOLD = Color3.fromRGB(255, 215, 80)

local function groundY(x: number, z: number, ignore: { Instance }): number
	local params = RaycastParams.new()
	params.FilterType = Enum.RaycastFilterType.Exclude
	local exclude = table.clone(ignore)
	for _ = 1, 20 do
		params.FilterDescendantsInstances = exclude
		local hit = workspace:Raycast(Vector3.new(x, 300, z), Vector3.new(0, -600, 0), params)
		if not hit then
			return 3
		end
		local inst = hit.Instance
		if inst:IsA("Terrain") or (inst.CanCollide and inst.Transparency < 0.9) then
			return hit.Position.Y
		end
		table.insert(exclude, inst)
	end
	return 3
end

local function part(parent, name, size, cf, color, props)
	local p = Instance.new("Part")
	p.Name = name
	p.Size = size
	p.CFrame = cf
	p.Color = color
	p.Anchored = true
	p.TopSurface = Enum.SurfaceType.Smooth
	p.BottomSurface = Enum.SurfaceType.Smooth
	p.Material = Enum.Material.SmoothPlastic
	for k, v in pairs(props or {}) do
		p[k] = v
	end
	p.Parent = parent
	return p
end

local function deco(props)
	props = props or {}
	props.CanCollide = false
	props.CanQuery = false
	props.CanTouch = false
	return props
end

local function textLabel(parent, text, color, height)
	local t = Instance.new("TextLabel")
	t.BackgroundTransparency = 1
	t.Size = UDim2.new(1, 0, height, 0)
	t.Font = Enum.Font.FredokaOne
	t.TextScaled = true
	t.Text = text
	t.TextColor3 = color
	local s = Instance.new("UIStroke")
	s.Thickness = 3
	s.Color = Color3.fromRGB(10, 20, 50)
	s.Parent = t
	t.Parent = parent
	return t
end

return function()
	local old = workspace:FindFirstChild("KingKai")
	if old then
		old:Destroy()
	end
	local ignore = {}
	for _, p in ipairs(game:GetService("Players"):GetPlayers()) do
		if p.Character then
			table.insert(ignore, p.Character)
		end
	end

	local g = groundY(POS.X, POS.Z, ignore)
	local origin = Vector3.new(POS.X, g, POS.Z)
	local F = CFrame.lookAt(origin, origin + LOOK)
	local function at(x, y, z)
		return F * CFrame.new(x, y, z)
	end

	local model = Instance.new("Model")
	model.Name = "KingKai"

	-- Planet: böyük kürə yerə batırılıb, üstü yumşaq günbəz (üstündə gəzmək olur)
	local R, TOP = 17, 4.2
	part(model, "Planet", Vector3.new(R * 2, R * 2, R * 2), at(0, TOP - R, 0), GRASS, {
		Shape = Enum.PartType.Ball, Material = Enum.Material.Grass,
	})
	local function surfaceY(x, z)
		local d2 = x * x + z * z
		return (TOP - R) + math.sqrt(math.max(0, R * R - d2))
	end
	-- planetin ətrafında sarı yol halqası
	part(model, "Road", Vector3.new(0.3, 26, 26), at(0, 0.06, 0) * CFrame.Angles(0, 0, math.rad(90)), Color3.fromRGB(230, 200, 120), deco({
		Shape = Enum.PartType.Cylinder, Material = Enum.Material.Sand,
	}))

	-- Ev (arxada): krem silindr + qırmızı günbəz
	local hx, hz = 0, 5.5
	local hy = surfaceY(hx, hz)
	part(model, "House", Vector3.new(5, 7.5, 7.5), at(hx, hy + 2, hz) * CFrame.Angles(0, 0, math.rad(90)), CREAM, {
		Shape = Enum.PartType.Cylinder, Material = Enum.Material.Plaster,
	})
	part(model, "Roof", Vector3.new(7.9, 7.9, 7.9), at(hx, hy + 4.4, hz), ROOF, { Shape = Enum.PartType.Ball })
	part(model, "RoofTip", Vector3.new(0.6, 1.4, 0.6), at(hx, hy + 8.9, hz), GOLD, deco({ Material = Enum.Material.Neon }))
	part(model, "Door", Vector3.new(1.8, 3, 0.3), at(hx, hy + 1.6, hz - 3.72), Color3.fromRGB(110, 70, 40), deco())
	for _, sx in ipairs({ -1, 1 }) do
		local a = math.rad(40)
		local pos = at(hx + 3.72 * math.sin(a) * sx, hy + 2.6, hz - 3.72 * math.cos(a)).Position
		local center = at(hx, hy + 2.6, hz).Position
		part(model, "Window", Vector3.new(0.25, 1.3, 1.3), CFrame.lookAt(pos, pos + (pos - center)) * CFrame.Angles(0, math.rad(90), 0),
			Color3.fromRGB(150, 210, 255), deco({ Shape = Enum.PartType.Cylinder, Material = Enum.Material.Glass, Transparency = 0.2 }))
	end

	-- Qırmızı köhnə maşın (sağda)
	do
		local cx, cz = 6.2, 1.5
		local cy = surfaceY(cx, cz)
		local car = Instance.new("Model")
		car.Name = "Car"
		car.Parent = model
		local base = at(cx, cy, cz) * CFrame.Angles(0, math.rad(20), 0)
		part(car, "Body", Vector3.new(3, 1.1, 5), base * CFrame.new(0, 1.1, 0), CAR)
		part(car, "Cabin", Vector3.new(2.6, 1.1, 2.2), base * CFrame.new(0, 2.2, 0.6), CAR)
		part(car, "Glass", Vector3.new(2.4, 0.8, 0.15), base * CFrame.new(0, 2.25, -0.55), Color3.fromRGB(170, 220, 255), deco({ Material = Enum.Material.Glass, Transparency = 0.3 }))
		for _, sx in ipairs({ -1, 1 }) do
			for _, sz in ipairs({ -1.6, 1.6 }) do
				part(car, "Wheel", Vector3.new(0.5, 1.2, 1.2), base * CFrame.new(1.55 * sx, 0.6, sz), BLACK, { Shape = Enum.PartType.Cylinder })
			end
			part(car, "Lamp", Vector3.new(0.5, 0.5, 0.2), base * CFrame.new(1 * sx, 1.2, -2.55), Color3.fromRGB(255, 240, 180), deco({ Material = Enum.Material.Neon }))
		end
	end

	-- Ağac (solda)
	do
		local tx, tz = -6.5, 2.5
		local ty = surfaceY(tx, tz)
		part(model, "Trunk", Vector3.new(0.9, 5, 0.9), at(tx, ty + 2.3, tz), Color3.fromRGB(120, 80, 45), { Material = Enum.Material.Wood })
		part(model, "Leaves", Vector3.new(4.6, 4.6, 4.6), at(tx, ty + 5.6, tz), Color3.fromRGB(70, 160, 70), deco({ Shape = Enum.PartType.Ball, Material = Enum.Material.Grass }))
		part(model, "Leaves2", Vector3.new(3.2, 3.2, 3.2), at(tx + 1.3, ty + 4.8, tz - 0.8), Color3.fromRGB(85, 175, 75), deco({ Shape = Enum.PartType.Ball, Material = Enum.Material.Grass }))
	end

	-- King Kai (ön tərəfdə, market-ə baxır)
	local npc = Instance.new("Model")
	npc.Name = "KingKaiNPC"
	npc.Parent = model
	local ky = surfaceY(0, -1)
	local function k(x, y, z)
		return at(x, ky + y, -1 + z)
	end
	for _, sx in ipairs({ -1, 1 }) do
		part(npc, "Leg", Vector3.new(0.95, 1.5, 0.95), k(0.55 * sx, 0.75, 0), BLACK)
		part(npc, "Shoe", Vector3.new(1.05, 0.4, 1.3), k(0.55 * sx, 0.2, -0.15), TRIM)
	end
	local torso = part(npc, "Torso", Vector3.new(2.6, 2.2, 1.9), k(0, 2.6, 0), SHIRT)
	part(npc, "Belly", Vector3.new(2.5, 2.5, 2.5), k(0, 2.4, -0.25), SHIRT, deco({ Shape = Enum.PartType.Ball }))
	part(npc, "Belt", Vector3.new(2.7, 0.3, 2), k(0, 1.6, 0), TRIM, deco())
	-- qarında "界王" (Kai-ō)
	do
		local emblem = part(npc, "Emblem", Vector3.new(1.5, 1.1, 0.05), k(0, 2.75, -1.42) * CFrame.Angles(math.rad(-8), 0, 0), TRIM, deco({ Transparency = 1 }))
		local sg = Instance.new("SurfaceGui")
		sg.Face = Enum.NormalId.Front
		sg.CanvasSize = Vector2.new(200, 150)
		sg.LightInfluence = 0
		sg.Parent = emblem
		local t = Instance.new("TextLabel")
		t.BackgroundTransparency = 1
		t.Size = UDim2.fromScale(1, 0.8)
		t.Position = UDim2.fromScale(0, 0.1)
		t.Font = Enum.Font.GothamBlack
		t.TextScaled = true
		t.Text = "界王"
		t.TextColor3 = TRIM
		t.Parent = sg
	end
	for _, sx in ipairs({ -1, 1 }) do
		part(npc, "Sleeve", Vector3.new(0.9, 1, 1), k(1.65 * sx, 3.1, 0), SHIRT)
		part(npc, "Arm", Vector3.new(0.75, 1.3, 0.75), k(1.7 * sx, 2.1, -0.05), BLUE)
		part(npc, "Cuff", Vector3.new(0.85, 0.25, 0.85), k(1.7 * sx, 2.55, -0.05), TRIM, deco())
	end
	local head = part(npc, "Head", Vector3.new(2.1, 2.1, 2.1), k(0, 4.65, 0), BLUE, { Shape = Enum.PartType.Ball })
	-- dəyirmi qara gözlüklər
	for _, sx in ipairs({ -1, 1 }) do
		part(npc, "Glass", Vector3.new(0.2, 0.7, 0.7), k(0.42 * sx, 4.85, -0.97) * CFrame.Angles(0, math.rad(90), 0), BLACK,
			deco({ Shape = Enum.PartType.Cylinder, Reflectance = 0.15 }))
		-- bığ (whiskers)
		for i, a in ipairs({ -12, 12 }) do
			part(npc, "Whisker", Vector3.new(0.9, 0.06, 0.06), k(0.85 * sx, 4.35 + (i - 1.5) * 0.18, -0.85) * CFrame.Angles(0, 0, math.rad(a * sx)), BLACK, deco())
		end
		-- antenalar
		part(npc, "Antenna", Vector3.new(0.12, 1.4, 0.12), k(0.45 * sx, 6.15, 0) * CFrame.Angles(0, 0, math.rad(-18 * sx)), BLACK, deco())
		part(npc, "AntennaTip", Vector3.new(0.3, 0.3, 0.3), k(0.67 * sx, 6.85, 0), BLACK, deco({ Shape = Enum.PartType.Ball }))
	end
	part(npc, "Bridge", Vector3.new(0.3, 0.08, 0.08), k(0, 4.88, -1.02), BLACK, deco())
	part(npc, "Mouth", Vector3.new(0.6, 0.1, 0.1), k(0, 4.15, -0.98), Color3.fromRGB(40, 40, 70), deco())

	-- Bubbles (meymun) King Kai-ın yanında
	do
		local b = Instance.new("Model")
		b.Name = "Bubbles"
		b.Parent = model
		local bx, bz = 2.8, -0.6
		local by = surfaceY(bx, bz)
		local FUR, FACE = Color3.fromRGB(90, 60, 40), Color3.fromRGB(230, 190, 150)
		part(b, "Body", Vector3.new(1.3, 1.3, 1.3), at(bx, by + 0.9, bz), FUR, deco({ Shape = Enum.PartType.Ball }))
		part(b, "Head", Vector3.new(1, 1, 1), at(bx, by + 1.95, bz), FUR, deco({ Shape = Enum.PartType.Ball }))
		part(b, "Face", Vector3.new(0.7, 0.6, 0.3), at(bx, by + 1.9, bz - 0.4), FACE, deco())
		for _, sx in ipairs({ -1, 1 }) do
			part(b, "Ear", Vector3.new(0.35, 0.35, 0.15), at(bx + 0.55 * sx, by + 2.05, bz), FACE, deco({ Shape = Enum.PartType.Ball }))
		end
		part(b, "Tail", Vector3.new(0.15, 0.15, 1.2), at(bx, by + 0.9, bz + 0.9) * CFrame.Angles(math.rad(30), 0, 0), FUR, deco())
	end

	-- Halo kimi parıltı (Evolution enerjisi)
	local glow = part(model, "Glow", Vector3.new(5, 6, 3), k(0, 3.5, 1.8), GOLD, deco({ Transparency = 1 }))
	local light = Instance.new("PointLight")
	light.Color = Color3.fromRGB(150, 200, 255)
	light.Range = 16
	light.Brightness = 1.5
	light.Parent = glow
	local sparkle = Instance.new("ParticleEmitter")
	sparkle.Color = ColorSequence.new(GOLD, Color3.fromRGB(150, 200, 255))
	sparkle.Texture = "rbxasset://textures/particles/sparkles_main.dds"
	sparkle.LightEmission = 1
	sparkle.Size = NumberSequence.new({ NumberSequenceKeypoint.new(0, 0.5), NumberSequenceKeypoint.new(1, 0) })
	sparkle.Lifetime = NumberRange.new(1, 1.8)
	sparkle.Rate = 8
	sparkle.Speed = NumberRange.new(0.5, 1.5)
	sparkle.SpreadAngle = Vector2.new(180, 180)
	sparkle.Shape = Enum.ParticleEmitterShape.Sphere
	sparkle.ShapeStyle = Enum.ParticleEmitterShapeStyle.Volume
	sparkle.Parent = glow

	-- böyük yazı
	local signAnchor = part(model, "SignAnchor", Vector3.new(1, 1, 1), k(0, 9.5, 0), TRIM, deco({ Transparency = 1 }))
	local bb = Instance.new("BillboardGui")
	bb.Name = "Title"
	bb.Size = UDim2.fromOffset(260, 80)
	bb:SetAttribute("ShopSign", true) -- ShopSigns.client.lua: yaxınlaşanda animasiya ilə görünür
	bb.LightInfluence = 0
	bb.MaxDistance = 250
	bb.Parent = signAnchor
	local layout = Instance.new("UIListLayout")
	layout.HorizontalAlignment = Enum.HorizontalAlignment.Center
	layout.Parent = bb
	local title = textLabel(bb, "KING KAI", TRIM, 0.62)
	local grad = Instance.new("UIGradient")
	grad.Color = ColorSequence.new(GOLD, Color3.fromRGB(120, 190, 255))
	grad.Parent = title
	textLabel(bb, "Evolve your fighters!", TRIM, 0.38)

	-- prompt (EvolutionUI "OpenEvolution" adına baxır)
	local prompt = Instance.new("ProximityPrompt")
	prompt.Name = "OpenEvolution"
	prompt.ActionText = "Talk"
	prompt.ObjectText = "King Kai"
	prompt.HoldDuration = 0
	prompt.MaxActivationDistance = 14
	prompt.RequiresLineOfSight = false
	prompt.Parent = head

	model.PrimaryPart = torso
	model.Parent = workspace
	print("[KingKai] quruldu: " .. tostring(origin))
end
