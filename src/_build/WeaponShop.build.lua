-- Weapon Shop stendi: Kaz Varro-nun solunda (-X), AuraShop-un simmetriyi. workspace.WeaponShop.
-- Qırmızı/qızılı zolaqlı tent, piştaxta, silah rəfi (qılınc + çubuqlar), satıcı, "WEAPON SHOP / Restocks every 15 min!".
-- Prompt adı "OpenWeaponShop" -> WeaponUI.client.lua pəncərəni açır. İdempotent: köhnəsini silir.

local POS = Vector3.new(-36, 0, 138) -- Capsule Market (-X tərəf, ön); yeri dəyişmək üçün yalnız bunu dəyiş
local LOOK = Vector3.new(1, 0, 0) -- market-in orta yoluna baxır

local RED = Color3.fromRGB(220, 50, 50)
local GOLD = Color3.fromRGB(255, 200, 60)
local WHITE = Color3.fromRGB(245, 245, 250)
local STEEL = Color3.fromRGB(200, 210, 225)
local WOOD = Color3.fromRGB(150, 85, 45)
local WOOD_DARK = Color3.fromRGB(110, 60, 30)
local STONE = Color3.fromRGB(70, 72, 90)
local SKIN = Color3.fromRGB(240, 200, 160)
local DARK = Color3.fromRGB(28, 26, 40)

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
	s.Color = Color3.fromRGB(40, 10, 10)
	s.Parent = t
	t.Parent = parent
	return t
end

return function()
	local old = workspace:FindFirstChild("WeaponShop")
	if old then
		old:Destroy()
	end
	local ignore = {}
	for _, p in ipairs(game:GetService("Players"):GetPlayers()) do
		if p.Character then
			table.insert(ignore, p.Character)
		end
	end

	local g = groundY(POS.X, POS.Z, ignore) + 0.02
	local origin = Vector3.new(POS.X, g, POS.Z)
	local F = CFrame.lookAt(origin, origin + LOOK)
	local function at(x, y, z)
		return F * CFrame.new(x, y, z)
	end

	local model = Instance.new("Model")
	model.Name = "WeaponShop"

	-- daş platforma + yerdə halqa
	part(model, "Floor", Vector3.new(16, 0.6, 12), at(0, 0.3, 0.5), STONE, { Material = Enum.Material.Slate })
	part(model, "Ring", Vector3.new(0.2, 16, 16), at(0, 0.08, -1) * CFrame.Angles(0, 0, math.rad(90)), RED, {
		Shape = Enum.PartType.Cylinder,
		Material = Enum.Material.Neon,
		Transparency = 0.55,
		CanCollide = false,
		CanQuery = false,
	})
	part(model, "RingInner", Vector3.new(0.25, 15, 15), at(0, 0.09, -1) * CFrame.Angles(0, 0, math.rad(90)), Color3.fromRGB(40, 140, 60), {
		Shape = Enum.PartType.Cylinder,
		Material = Enum.Material.Grass,
		CanCollide = false,
		CanQuery = false,
	})

	-- piştaxta
	local counter = part(model, "Counter", Vector3.new(13, 3.4, 2.2), at(0, 2.3, -3), WOOD, { Material = Enum.Material.WoodPlanks })
	part(model, "CounterTop", Vector3.new(13.6, 0.5, 2.8), at(0, 4.25, -3), WOOD_DARK, { Material = Enum.Material.Wood })
	for _, x in ipairs({ -6.2, 6.2 }) do
		part(model, "CounterSide", Vector3.new(1.2, 3.4, 6.5), at(x, 2.3, -0.4), WOOD, { Material = Enum.Material.WoodPlanks })
	end
	part(model, "BackWall", Vector3.new(13, 6.5, 1), at(0, 3.85, 2.5), WOOD_DARK, { Material = Enum.Material.WoodPlanks })

	-- dirəklər
	for _, x in ipairs({ -6.4, 6.4 }) do
		for _, z in ipairs({ -3.6, 2.8 }) do
			part(model, "Post", Vector3.new(1.2, 9, 1.2), at(x, 4.8, z), WOOD_DARK, { Material = Enum.Material.Wood })
		end
	end

	-- zolaqlı tent (qırmızı/qızılı)
	local STRIPES = 7
	local stripeW = 15 / STRIPES
	for i = 0, STRIPES - 1 do
		local x = -7.5 + stripeW * (i + 0.5)
		local color = (i % 2 == 0) and RED or GOLD
		part(model, "Awning", Vector3.new(stripeW, 0.6, 9), at(x, 9.7, -0.5) * CFrame.Angles(math.rad(-12), 0, 0), color)
		part(model, "AwningLip", Vector3.new(stripeW, 1.4, 0.5), at(x, 9.1, -5.2), color)
	end

	-- arxa divarda silah rəfi: çarpaz qılınclar + çubuqlar
	local rack = Instance.new("Model")
	rack.Name = "Rack"
	rack.Parent = model
	local function sword(x, angle, bladeColor)
		local base = at(x, 5.6, 1.85) * CFrame.Angles(0, 0, math.rad(angle))
		part(rack, "Blade", Vector3.new(0.35, 3.6, 0.12), base * CFrame.new(0, 0.9, 0), bladeColor, { Material = Enum.Material.Metal, CanCollide = false })
		part(rack, "Guard", Vector3.new(1.2, 0.25, 0.25), base * CFrame.new(0, -0.95, 0), GOLD, { Material = Enum.Material.Metal, CanCollide = false })
		part(rack, "Grip", Vector3.new(0.25, 1, 0.25), base * CFrame.new(0, -1.55, 0), DARK, { CanCollide = false })
	end
	sword(-4, 25, STEEL)
	sword(-4, -25, STEEL)
	sword(4, 25, Color3.fromRGB(180, 230, 255))
	sword(4, -25, Color3.fromRGB(180, 230, 255))
	-- Nyoibo (qırmızı çubuq, qızılı uclar)
	part(rack, "Pole", Vector3.new(0.3, 5.5, 0.3), at(0, 4.6, 1.85) * CFrame.Angles(0, 0, math.rad(90)), RED, { CanCollide = false })
	for _, sx in ipairs({ -1, 1 }) do
		part(rack, "PoleCap", Vector3.new(0.35, 0.5, 0.35), at(2.75 * sx, 4.6, 1.85) * CFrame.Angles(0, 0, math.rad(90)), GOLD, {
			Material = Enum.Material.Metal, CanCollide = false,
		})
	end

	-- satıcı (piştaxtanın arxasında)
	local npc = Instance.new("Model")
	npc.Name = "WeaponMaster"
	npc.Parent = model
	part(npc, "Torso", Vector3.new(2, 2, 1), at(0, 5, 0.8), Color3.fromRGB(70, 60, 120))
	part(npc, "Belt", Vector3.new(2.05, 0.35, 1.05), at(0, 4.3, 0.8), GOLD)
	part(npc, "LeftArm", Vector3.new(1, 2, 1), at(-1.5, 5, 0.8), SKIN)
	part(npc, "RightArm", Vector3.new(1, 2, 1), at(1.5, 5, 0.8), SKIN)
	part(npc, "Head", Vector3.new(1.3, 1.3, 1.2), at(0, 6.65, 0.8), SKIN)
	part(npc, "Hair", Vector3.new(1.45, 0.5, 1.35), at(0, 7.35, 0.85), Color3.fromRGB(150, 110, 255))
	for _, sx in ipairs({ -1, 1 }) do
		part(npc, "Eye", Vector3.new(0.22, 0.16, 0.05), at(0.28 * sx, 6.75, 0.18), DARK, { CanCollide = false })
	end

	-- piştaxtanın üstündə dayanan Trunks qılıncı (parıltı ilə)
	local showcase = part(model, "Showcase", Vector3.new(0.4, 3.4, 0.14), at(0, 6.2, -3) * CFrame.Angles(0, 0, math.rad(12)), STEEL, {
		Material = Enum.Material.Metal,
		CanCollide = false,
		CanQuery = false,
	})
	local light = Instance.new("PointLight")
	light.Color = GOLD
	light.Range = 12
	light.Brightness = 1.5
	light.Parent = showcase
	local sparkle = Instance.new("ParticleEmitter")
	sparkle.Color = ColorSequence.new(GOLD)
	sparkle.Texture = "rbxasset://textures/particles/sparkles_main.dds"
	sparkle.LightEmission = 1
	sparkle.Size = NumberSequence.new({ NumberSequenceKeypoint.new(0, 0.4), NumberSequenceKeypoint.new(1, 0) })
	sparkle.Lifetime = NumberRange.new(0.8, 1.4)
	sparkle.Rate = 10
	sparkle.Speed = NumberRange.new(0.5, 1.5)
	sparkle.SpreadAngle = Vector2.new(180, 180)
	sparkle.Parent = showcase

	-- böyük yazı
	local signAnchor = part(model, "SignAnchor", Vector3.new(1, 1, 1), at(0, 13.5, -1), WHITE, {
		Transparency = 1,
		CanCollide = false,
		CanQuery = false,
		CanTouch = false,
	})
	local bb = Instance.new("BillboardGui")
	bb.Name = "Title"
	bb.Size = UDim2.fromOffset(420, 130)
	bb.LightInfluence = 0
	bb.MaxDistance = 250
	bb.Parent = signAnchor
	local layout = Instance.new("UIListLayout")
	layout.HorizontalAlignment = Enum.HorizontalAlignment.Center
	layout.Parent = bb
	local title = textLabel(bb, "WEAPON SHOP", WHITE, 0.62)
	local grad = Instance.new("UIGradient")
	grad.Color = ColorSequence.new(RED, GOLD)
	grad.Parent = title
	local sub = textLabel(bb, "Restocks every 15 min!", WHITE, 0.38)
	sub.Name = "Restock" -- WeaponUI qalan vaxtı bura yazır

	-- prompt (WeaponUI "OpenWeaponShop" adına baxır)
	local prompt = Instance.new("ProximityPrompt")
	prompt.Name = "OpenWeaponShop"
	prompt.ActionText = "Buy Weapons"
	prompt.ObjectText = "Weapon Shop"
	prompt.HoldDuration = 0
	prompt.MaxActivationDistance = 14
	prompt.RequiresLineOfSight = false
	prompt.Parent = counter

	model.PrimaryPart = counter
	model.Parent = workspace
	print("[WeaponShop] quruldu: " .. tostring(origin))
end
