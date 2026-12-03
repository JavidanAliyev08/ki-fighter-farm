-- Sell NPC (CubeShrine, "KI FIGHTER FARM" yazısının yanında) və teleport nöqtələri.
-- workspace.SellShop, workspace.TeleportPoints yaradır.

local SHRINE_CENTER = Vector3.new(-3, 0, 3)
local SELL_POS = Vector3.new(14, 0, 22)
local PLAZA_POS = Vector3.new(0, 0, 116) -- Capsule Market girişinin qarşısı
local PLAZA_LOOK = Vector3.new(0, 0, 1)

local WOOD = Color3.fromRGB(110, 70, 45)
local DARK = Color3.fromRGB(28, 30, 42)
local GREEN = Color3.fromRGB(60, 220, 90)
local WHITE = Color3.fromRGB(245, 245, 245)
local SKIN = Color3.fromRGB(240, 200, 160)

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

local function part(parent, name, size, cf, props)
	local p = Instance.new("Part")
	p.Name = name
	p.Size = size
	p.CFrame = cf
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

local function label(parent, text, color, height)
	local t = Instance.new("TextLabel")
	t.BackgroundTransparency = 1
	t.Size = UDim2.new(1, 0, height, 0)
	t.Font = Enum.Font.FredokaOne
	t.TextScaled = true
	t.Text = text
	t.TextColor3 = color
	local s = Instance.new("UIStroke")
	s.Thickness = 2
	s.Parent = t
	t.Parent = parent
	return t
end

local function buildSellShop(ignore)
	local g = groundY(SELL_POS.X, SELL_POS.Z, ignore) + 0.02
	local origin = Vector3.new(SELL_POS.X, g, SELL_POS.Z)
	local look = (Vector3.new(SHRINE_CENTER.X, g, SHRINE_CENTER.Z) - origin).Unit
	local F = CFrame.lookAt(origin, origin + look)
	local function at(x, y, z)
		return F * CFrame.new(x, y, z)
	end

	local model = Instance.new("Model")
	model.Name = "SellShop"

	part(model, "Floor", Vector3.new(13, 0.4, 9), at(0, 0.2, 0.5), { Color = DARK, Material = Enum.Material.WoodPlanks })

	local counter = part(model, "Counter", Vector3.new(10, 3.2, 1.6), at(0, 2, -2), { Color = WOOD, Material = Enum.Material.Wood })
	part(model, "CounterTop", Vector3.new(10.4, 0.3, 2), at(0, 3.75, -2), { Color = GREEN, Material = Enum.Material.Neon })

	-- Posts + awning
	for _, x in ipairs({ -5.8, 5.8 }) do
		for _, z in ipairs({ -3.2, 4 }) do
			part(model, "Post", Vector3.new(0.6, 8, 0.6), at(x, 4.4, z), { Color = WOOD, Material = Enum.Material.Wood })
		end
	end
	for i = 0, 5 do
		part(model, "Awning", Vector3.new(2.1, 0.4, 8.6), at(-5.25 + i * 2.1, 8.6, 0.4), {
			Color = (i % 2 == 0) and GREEN or WHITE,
		})
	end

	local sign = part(model, "Sign", Vector3.new(10, 2.6, 0.4), at(0, 10.3, -3.4), { Color = DARK })
	local sg = Instance.new("SurfaceGui")
	sg.Face = Enum.NormalId.Front
	sg.LightInfluence = 0
	sg.PixelsPerStud = 40
	sg.Parent = sign
	label(sg, "SELL", GREEN, 1)

	-- NPC
	local npc = Instance.new("Model")
	npc.Name = "Trader"
	npc.Parent = model
	part(npc, "LeftLeg", Vector3.new(1, 2, 1), at(-0.5, 1.4, 1), { Color = DARK })
	part(npc, "RightLeg", Vector3.new(1, 2, 1), at(0.5, 1.4, 1), { Color = DARK })
	part(npc, "Torso", Vector3.new(2, 2, 1), at(0, 3.4, 1), { Color = GREEN })
	part(npc, "LeftArm", Vector3.new(1, 2, 1), at(-1.5, 3.4, 1), { Color = SKIN })
	part(npc, "RightArm", Vector3.new(1, 2, 1), at(1.5, 3.4, 1), { Color = SKIN })
	local head = part(npc, "Head", Vector3.new(1.2, 1.2, 1.2), at(0, 5, 1), { Color = SKIN })
	part(npc, "Hat", Vector3.new(1.6, 0.4, 1.6), at(0, 5.75, 1), { Color = WOOD })
	part(npc, "HatTop", Vector3.new(1.1, 0.6, 1.1), at(0, 6.2, 1), { Color = WOOD })
	local face = Instance.new("Decal")
	face.Texture = "rbxasset://textures/face.png"
	face.Face = Enum.NormalId.Front
	face.Parent = head

	local bb = Instance.new("BillboardGui")
	bb.Size = UDim2.new(0, 200, 0, 60)
	bb.StudsOffset = Vector3.new(0, 3.2, 0)
	bb.LightInfluence = 0
	bb.MaxDistance = 80
	local layout = Instance.new("UIListLayout")
	layout.HorizontalAlignment = Enum.HorizontalAlignment.Center
	layout.Parent = bb
	label(bb, "Trader", GREEN, 0.55)
	label(bb, "Sell Crates & Fighters", WHITE, 0.45)
	bb.Parent = head

	local prompt = Instance.new("ProximityPrompt")
	prompt.Name = "SellPrompt"
	prompt.ActionText = "Sell All Crates"
	prompt.ObjectText = "Trader"
	prompt.HoldDuration = 0
	prompt.MaxActivationDistance = 12
	prompt.RequiresLineOfSight = false
	prompt.Parent = counter

	part(model, "TeleportPoint", Vector3.new(1, 1, 1), at(0, 3, -9) * CFrame.Angles(0, math.pi, 0), {
		Transparency = 1,
		CanCollide = false,
		CanQuery = false,
		CanTouch = false,
	})

	model.Parent = workspace
	return model
end

local function buildTeleportPoints(ignore)
	local folder = Instance.new("Folder")
	folder.Name = "TeleportPoints"
	local g = groundY(PLAZA_POS.X, PLAZA_POS.Z, ignore)
	local pos = Vector3.new(PLAZA_POS.X, g + 3, PLAZA_POS.Z)
	part(folder, "Plaza", Vector3.new(1, 1, 1), CFrame.lookAt(pos, pos + PLAZA_LOOK), {
		Transparency = 1,
		CanCollide = false,
		CanQuery = false,
		CanTouch = false,
	})
	folder.Parent = workspace
end

return function()
	for _, name in ipairs({ "SellShop", "TeleportPoints" }) do
		local old = workspace:FindFirstChild(name)
		if old then
			old:Destroy()
		end
	end
	local players = game:GetService("Players")
	local ignore = {}
	for _, p in ipairs(players:GetPlayers()) do
		if p.Character then
			table.insert(ignore, p.Character)
		end
	end
	buildSellShop(ignore)
	buildTeleportPoints(ignore)
end
