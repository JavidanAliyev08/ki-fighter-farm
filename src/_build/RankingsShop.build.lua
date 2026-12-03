-- Rankings stendi: Capsule Market girişinin qarşısında (QuestGiver-in simmetriyi), workspace.RankingsShop.
-- Bənövşəyi/ağ zolaqlı tent, piştaxta, satıcı, "RANKINGS / Rank Your Units!" yazısı, yerdə halqa.
-- Prompt adı "OpenRankings" -> ClientUI Rankings pəncərəsini açır. İdempotent: köhnəsini silir.

local POS = Vector3.new(36, 0, 138) -- Capsule Market (+X tərəf, ön); Aura Shop arxasında
local LOOK = Vector3.new(-1, 0, 0) -- market-in orta yoluna baxır

local PURPLE = Color3.fromRGB(190, 90, 255)
local WHITE = Color3.fromRGB(245, 245, 250)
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

local function textLabel(parent, text, color, height, font)
	local t = Instance.new("TextLabel")
	t.BackgroundTransparency = 1
	t.Size = UDim2.new(1, 0, height, 0)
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

return function()
	local old = workspace:FindFirstChild("RankingsShop")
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
	model.Name = "RankingsShop"

	-- daş platforma + yerdə halqa
	part(model, "Floor", Vector3.new(16, 0.6, 12), at(0, 0.3, 0.5), STONE, { Material = Enum.Material.Slate })
	part(model, "Ring", Vector3.new(0.2, 16, 16), at(0, 0.08, -1) * CFrame.Angles(0, 0, math.rad(90)), WHITE, {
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

	-- piştaxta (ön tərəf -Z)
	local counter = part(model, "Counter", Vector3.new(13, 3.4, 2.2), at(0, 2.3, -3), WOOD, { Material = Enum.Material.WoodPlanks })
	part(model, "CounterTop", Vector3.new(13.6, 0.5, 2.8), at(0, 4.25, -3), WOOD_DARK, { Material = Enum.Material.Wood })
	for _, x in ipairs({ -6.2, 6.2 }) do
		part(model, "CounterSide", Vector3.new(1.2, 3.4, 6.5), at(x, 2.3, -0.4), WOOD, { Material = Enum.Material.WoodPlanks })
	end
	part(model, "BackWall", Vector3.new(13, 3.4, 1), at(0, 2.3, 2.5), WOOD_DARK, { Material = Enum.Material.WoodPlanks })

	-- dirəklər
	for _, x in ipairs({ -6.4, 6.4 }) do
		for _, z in ipairs({ -3.6, 2.8 }) do
			part(model, "Post", Vector3.new(1.2, 9, 1.2), at(x, 4.8, z), WOOD_DARK, { Material = Enum.Material.Wood })
		end
	end

	-- zolaqlı tent (bənövşəyi/ağ), qabağa doğru bir az əyilmiş
	local STRIPES = 7
	local stripeW = 15 / STRIPES
	for i = 0, STRIPES - 1 do
		local x = -7.5 + stripeW * (i + 0.5)
		local color = (i % 2 == 0) and PURPLE or WHITE
		part(model, "Awning", Vector3.new(stripeW, 0.6, 9), at(x, 9.7, -0.5) * CFrame.Angles(math.rad(-12), 0, 0), color)
		part(model, "AwningLip", Vector3.new(stripeW, 1.4, 0.5), at(x, 9.1, -5.2), color)
	end

	-- satıcı (piştaxtanın arxasında)
	local npc = Instance.new("Model")
	npc.Name = "RankMaster"
	npc.Parent = model
	part(npc, "Torso", Vector3.new(2, 2, 1), at(0, 5, 0.8), Color3.fromRGB(250, 250, 255))
	part(npc, "LeftArm", Vector3.new(1, 2, 1), at(-1.5, 5, 0.8), SKIN)
	part(npc, "RightArm", Vector3.new(1, 2, 1), at(1.5, 5, 0.8), SKIN)
	local head = part(npc, "Head", Vector3.new(1.3, 1.3, 1.2), at(0, 6.65, 0.8), SKIN)
	part(npc, "Hair", Vector3.new(1.45, 0.5, 1.35), at(0, 7.35, 0.85), DARK)
	for _, sx in ipairs({ -1, 1 }) do
		part(npc, "Eye", Vector3.new(0.22, 0.16, 0.05), at(0.28 * sx, 6.75, 0.18), DARK, { CanCollide = false })
	end

	-- böyük yazı
	local signAnchor = part(model, "SignAnchor", Vector3.new(1, 1, 1), at(0, 13.5, -1), WHITE, {
		Transparency = 1,
		CanCollide = false,
		CanQuery = false,
		CanTouch = false,
	})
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
	textLabel(bb, "RANKINGS", PURPLE, 0.62)
	textLabel(bb, "Rank Your Units!", WHITE, 0.38)

	-- parıltı
	local sparkle = Instance.new("ParticleEmitter")
	sparkle.Color = ColorSequence.new(PURPLE)
	sparkle.LightEmission = 1
	sparkle.Size = NumberSequence.new({ NumberSequenceKeypoint.new(0, 0.35), NumberSequenceKeypoint.new(1, 0) })
	sparkle.Lifetime = NumberRange.new(1.2, 2)
	sparkle.Rate = 6
	sparkle.Speed = NumberRange.new(0.5, 1.5)
	sparkle.SpreadAngle = Vector2.new(180, 180)
	sparkle.Parent = counter

	-- prompt (ClientUI "OpenRankings" adına baxır)
	local prompt = Instance.new("ProximityPrompt")
	prompt.Name = "OpenRankings"
	prompt.ActionText = "Rank Your Units"
	prompt.ObjectText = "Rankings"
	prompt.HoldDuration = 0
	prompt.MaxActivationDistance = 14
	prompt.RequiresLineOfSight = false
	prompt.Parent = counter

	model.PrimaryPart = counter
	model.Parent = workspace
	print("[RankingsShop] quruldu: " .. tostring(origin))
end
