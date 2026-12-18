-- Tournament of Power səhnəsi: workspace.TournamentOfPower (köhnəsini silir). Göydə, Null Realm kimi boşluq üzərində
-- dağılmış dairəvi səhnə + ətrafda uçan qaya parçaları + Zen-Oh tribunası. Markerlər: Center, Spawn1..12, Lobby.
local ORIGIN = Vector3.new(-2600, 900, -2600) -- ToPConfig.Origin ilə eyni
local R = 64

local STONE = Color3.fromRGB(205, 200, 215)
local STONE2 = Color3.fromRGB(170, 165, 185)
local DARK = Color3.fromRGB(60, 55, 80)
local GLOW = Color3.fromRGB(150, 110, 255)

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
	for k, v in pairs(props or {}) do (p :: any)[k] = v end
	p.Parent = parent
	return p
end

local function marker(parent: Instance, name: string, cf: CFrame)
	part(parent, name, Vector3.new(1, 1, 1), cf, DARK, { Transparency = 1, CanCollide = false, CanQuery = false, CanTouch = false })
end

local function build()
	local model = Instance.new("Model")
	model.Name = "TournamentOfPower"
	local rng = Random.new(77)

	-- səhnə: dairəvi döşəmə (mərkəz silindr + kənar sektorlar; fərqli Y qatları Z-fighting olmasın deyə)
	part(model, "CenterFloor", Vector3.new(4, 30, 30), CFrame.new(ORIGIN + Vector3.new(0, -1.96, 0)) * CFrame.Angles(0, 0, math.pi / 2),
		STONE, { Shape = Enum.PartType.Cylinder, Material = Enum.Material.Marble })
	local N = 28
	local innerR = 12
	for i = 0, N - 1 do
		local a = (i + 0.5) / N * math.pi * 2
		local broken = rng:NextNumber() < 0.2
		local outerR = broken and R * rng:NextNumber(0.72, 0.9) or R
		local segLen = outerR - innerR
		local w = 2 * outerR * math.sin(math.pi / N) * 1.08
		local midR = innerR + segLen / 2
		local mid = ORIGIN + Vector3.new(math.cos(a) * midR, 0, math.sin(a) * midR)
		local yOff = (i % 2 == 0) and -2.0 or -2.08
		part(model, "Floor", Vector3.new(w, 4, segLen), CFrame.lookAt(mid, mid + Vector3.new(math.cos(a), 0, math.sin(a))) * CFrame.new(0, yOff, 0),
			i % 2 == 0 and STONE or STONE2, { Material = Enum.Material.Marble })
	end
	part(model, "CenterDisc", Vector3.new(1, 26, 26), CFrame.new(ORIGIN + Vector3.new(0, 0.14, 0)) * CFrame.Angles(0, 0, math.pi / 2), GLOW,
		{ Shape = Enum.PartType.Cylinder, Material = Enum.Material.Neon, Transparency = 0.6, CanCollide = false })
	part(model, "EdgeGlow", Vector3.new(1, R * 2 + 2, R * 2 + 2), CFrame.new(ORIGIN + Vector3.new(0, -3.6, 0)) * CFrame.Angles(0, 0, math.pi / 2), GLOW,
		{ Shape = Enum.PartType.Cylinder, Material = Enum.Material.Neon, Transparency = 0.5, CanCollide = false })
	-- qırıq sütunlar və daşlar (səhnənin üstündə maneə)
	for i = 1, 10 do
		local a = rng:NextNumber(0, math.pi * 2)
		local d = rng:NextNumber(14, R - 10)
		local h = rng:NextNumber(4, 14)
		part(model, "Pillar", Vector3.new(4, h, 4), CFrame.new(ORIGIN + Vector3.new(math.cos(a) * d, h / 2, math.sin(a) * d)) * CFrame.Angles(0, a, rng:NextNumber(-0.25, 0.25)), STONE2)
	end
	-- ətrafda uçan qaya parçaları (görüntü)
	for i = 1, 26 do
		local a = rng:NextNumber(0, math.pi * 2)
		local d = rng:NextNumber(R + 25, R + 140)
		local s = rng:NextNumber(4, 16)
		part(model, "Debris", Vector3.new(s, s * 0.6, s), CFrame.new(ORIGIN + Vector3.new(math.cos(a) * d, rng:NextNumber(-60, 50), math.sin(a) * d))
			* CFrame.Angles(rng:NextNumber(0, 3), rng:NextNumber(0, 3), 0), DARK, { CanCollide = false })
	end
	-- Zen-Oh tribunası (uzaqda, görüntü)
	local stand = ORIGIN + Vector3.new(0, 30, -R - 70)
	part(model, "ZenoStand", Vector3.new(40, 4, 16), CFrame.new(stand), Color3.fromRGB(240, 240, 255), { Material = Enum.Material.Marble, CanCollide = false })
	part(model, "ZenoThrone", Vector3.new(10, 10, 4), CFrame.new(stand + Vector3.new(0, 7, -4)), Color3.fromRGB(120, 90, 220), { Material = Enum.Material.Neon, CanCollide = false })
	local bb = Instance.new("BillboardGui")
	bb.Size = UDim2.fromScale(40, 8)
	bb.StudsOffset = Vector3.new(0, 14, 0)
	bb.LightInfluence = 0
	bb.MaxDistance = 1500
	local t = Instance.new("TextLabel")
	t.Size = UDim2.fromScale(1, 1)
	t.BackgroundTransparency = 1
	t.Font = Enum.Font.FredokaOne
	t.TextScaled = true
	t.Text = "TOURNAMENT OF POWER"
	t.TextColor3 = Color3.fromRGB(200, 170, 255)
	t.TextStrokeTransparency = 0
	t.Parent = bb
	bb.Parent = model:FindFirstChild("ZenoThrone")

	-- markerlər
	marker(model, "Center", CFrame.new(ORIGIN + Vector3.new(0, 3, 0)))
	for i = 1, 12 do
		local a = (i - 1) / 12 * math.pi * 2
		local p = ORIGIN + Vector3.new(math.cos(a) * R * 0.55, 4, math.sin(a) * R * 0.55)
		marker(model, "Spawn" .. i, CFrame.lookAt(p, ORIGIN + Vector3.new(0, 4, 0)))
	end
	model.Parent = workspace
end

return function()
	local old = workspace:FindFirstChild("TournamentOfPower")
	if old then old:Destroy() end
	build()
end
