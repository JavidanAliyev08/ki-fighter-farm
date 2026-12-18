-- Hyperbolic Time Chamber (Room of Spirit and Time): workspace.TimeChamber, əsas xəritədən uzaqda (ORIGIN).
-- Sonsuz ağ döşəmə (görünməz sərhəd divarları), qaldırılmış ağ platforma + pilləkən, giriş binası (sütunlar, yataq otağı:
-- 2 çarpayı, masa, ərzaq anbarı, su çəni), iki nəhəng qum saatı, "TIME CHAMBER" yazısı.
-- Server: TimeChamber.server.lua -> "Arrival" (gəliş nöqtəsi), "ExitDoor" (prompt "LeaveTimeChamber"). İdempotent.
local ORIGIN = Vector3.new(2400, 400, 2400) -- döşəmənin üst səthi; arenalardan (±2400) uzaq boş kvadrant

local WHITE = Color3.fromRGB(248, 246, 240)
local MARBLE = Color3.fromRGB(236, 232, 222)
local CREAM = Color3.fromRGB(240, 230, 205)
local GOLD = Color3.fromRGB(230, 185, 80)
local WOOD = Color3.fromRGB(120, 80, 50)
local WOOD_D = Color3.fromRGB(80, 50, 30)
local SAND = Color3.fromRGB(235, 200, 120)
local GLASS = Color3.fromRGB(210, 235, 255)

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
	for k, v in pairs(props or {}) do p[k] = v end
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
local CYL_Y = CFrame.Angles(0, 0, math.rad(90)) -- silindrin oxu Y boyunca

-- Nəhəng qum saatı (Time Chamber girişinin rəmzi)
local function hourglass(parent, base: CFrame)
	local m = Instance.new("Model")
	m.Name = "Hourglass"
	m.Parent = parent
	local H = 26
	part(m, "Base", Vector3.new(2, 12, 12), base * CFrame.new(0, 1, 0) * CYL_Y, WOOD, { Shape = Enum.PartType.Cylinder, Material = Enum.Material.Wood })
	part(m, "Top", Vector3.new(2, 12, 12), base * CFrame.new(0, H - 1, 0) * CYL_Y, WOOD, { Shape = Enum.PartType.Cylinder, Material = Enum.Material.Wood })
	part(m, "TopCap", Vector3.new(1, 8, 8), base * CFrame.new(0, H + 0.5, 0) * CYL_Y, GOLD, { Shape = Enum.PartType.Cylinder, Material = Enum.Material.Metal })
	for i = 0, 2 do
		local a = math.rad(i * 120)
		part(m, "Post", Vector3.new(1, H - 2, 1), base * CFrame.new(math.cos(a) * 5, H / 2, math.sin(a) * 5), WOOD_D, { Material = Enum.Material.Wood })
	end
	local g = deco({ Shape = Enum.PartType.Ball, Material = Enum.Material.Glass, Transparency = 0.6 })
	part(m, "BulbTop", Vector3.new(9, 9, 9), base * CFrame.new(0, H * 0.7, 0), GLASS, g)
	part(m, "BulbBottom", Vector3.new(9, 9, 9), base * CFrame.new(0, H * 0.3, 0), GLASS, deco({ Shape = Enum.PartType.Ball, Material = Enum.Material.Glass, Transparency = 0.6 }))
	part(m, "Neck", Vector3.new(3, 1.6, 1.6), base * CFrame.new(0, H * 0.5, 0) * CYL_Y, GLASS, deco({ Shape = Enum.PartType.Cylinder, Material = Enum.Material.Glass, Transparency = 0.5 }))
	-- qum: yuxarıda az, aşağıda təpə, ortada axan nazik zolaq
	part(m, "SandTop", Vector3.new(5, 5, 5), base * CFrame.new(0, H * 0.7 - 0.6, 0), SAND, deco({ Shape = Enum.PartType.Ball, Material = Enum.Material.Sand }))
	part(m, "SandBottom", Vector3.new(7.4, 7.4, 7.4), base * CFrame.new(0, H * 0.3 - 1.2, 0), SAND, deco({ Shape = Enum.PartType.Ball, Material = Enum.Material.Sand }))
	part(m, "SandStream", Vector3.new(0.25, H * 0.3, 0.25), base * CFrame.new(0, H * 0.45, 0), SAND, deco({ Material = Enum.Material.Neon }))
	return m
end

return function()
	local old = workspace:FindFirstChild("TimeChamber")
	if old then old:Destroy() end

	local model = Instance.new("Model")
	model.Name = "TimeChamber"
	local O = CFrame.new(ORIGIN) -- irəli = -Z (platformanın ön tərəfi, gəlişdə oyunçu bura baxır)
	local function at(x, y, z) return O * CFrame.new(x, y, z) end

	-- sonsuz ağ döşəmə + görünməz sərhəd (±600)
	part(model, "Floor", Vector3.new(2048, 4, 2048), at(0, -2, 0), WHITE)
	local B = 600
	for _, w in ipairs({
		{ Vector3.new(2 * B, 400, 4), at(0, 200, -B) }, { Vector3.new(2 * B, 400, 4), at(0, 200, B) },
		{ Vector3.new(4, 400, 2 * B), at(-B, 200, 0) }, { Vector3.new(4, 400, 2 * B), at(B, 200, 0) },
	}) do
		part(model, "Boundary", w[1], w[2], WHITE, { Transparency = 1, CanQuery = false })
	end

	-- platforma (üst səth y=4) + ön pilləkən
	part(model, "Platform", Vector3.new(70, 4, 56), at(0, 2, 6), MARBLE, { Material = Enum.Material.Marble })
	part(model, "PlatformTrim", Vector3.new(71, 0.5, 57), at(0, 3.6, 6), GOLD, deco({ Material = Enum.Material.Metal }))
	for i = 1, 4 do
		part(model, "Stair", Vector3.new(24, 1, 2.4), at(0, 4 - i, -22 - i * 2.4), MARBLE, { Material = Enum.Material.Marble })
	end

	-- giriş binası (arxa tərəf, açıq ön divar = qapı boşluğu)
	local bz = 18
	local W, D, H = 40, 22, 16
	part(model, "BackWall", Vector3.new(W, H, 1.5), at(0, 4 + H / 2, bz + D / 2), CREAM, { Material = Enum.Material.Plaster })
	for _, sx in ipairs({ -1, 1 }) do
		part(model, "SideWall", Vector3.new(1.5, H, D), at(sx * W / 2, 4 + H / 2, bz), CREAM, { Material = Enum.Material.Plaster })
		part(model, "FrontWall", Vector3.new(W / 2 - 7, H, 1.5), at(sx * (W / 4 + 3.5), 4 + H / 2, bz - D / 2), CREAM, { Material = Enum.Material.Plaster })
		part(model, "Column", Vector3.new(H + 2, 3, 3), at(sx * (W / 2 + 1), 4 + H / 2, bz - D / 2 - 1.5) * CYL_Y, WHITE, { Shape = Enum.PartType.Cylinder, Material = Enum.Material.Marble })
	end
	part(model, "Lintel", Vector3.new(14, H - 11, 1.5), at(0, 4 + 11 + (H - 11) / 2, bz - D / 2), CREAM, { Material = Enum.Material.Plaster })
	part(model, "Roof", Vector3.new(W + 6, 2, D + 6), at(0, 4 + H + 1, bz), WHITE, { Material = Enum.Material.Marble })
	part(model, "RoofTrim", Vector3.new(W + 6.4, 0.6, D + 6.4), at(0, 4 + H + 0.1, bz), GOLD, deco({ Material = Enum.Material.Metal }))
	part(model, "Dome", Vector3.new(18, 18, 18), at(0, 4 + H + 2, bz), WHITE, { Shape = Enum.PartType.Ball, Material = Enum.Material.Marble })
	part(model, "Floor2", Vector3.new(W - 1, 0.4, D - 1), at(0, 4.2, bz), Color3.fromRGB(205, 185, 150), deco({ Material = Enum.Material.WoodPlanks }))
	local lamp = part(model, "Lamp", Vector3.new(2, 2, 2), at(0, 4 + H - 2, bz), Color3.fromRGB(255, 240, 200), deco({ Shape = Enum.PartType.Ball, Material = Enum.Material.Neon }))
	local pl = Instance.new("PointLight"); pl.Range = 30; pl.Brightness = 1.2; pl.Color = Color3.fromRGB(255, 235, 200); pl.Parent = lamp

	-- içəri: 2 çarpayı (sol), masa + 2 kətil (orta), ərzaq anbarı + su çəni (sağ)
	for i, z in ipairs({ bz - 3, bz + 5 }) do
		part(model, "Bed", Vector3.new(7, 1.6, 4), at(-14, 5.2, z), WOOD, { Material = Enum.Material.Wood })
		part(model, "Mattress", Vector3.new(6.6, 0.8, 3.6), at(-14, 6.3, z), WHITE, deco({ Material = Enum.Material.Fabric }))
		part(model, "Pillow", Vector3.new(1.4, 0.6, 2.6), at(-16.6, 6.9, z), Color3.fromRGB(250, 250, 255), deco({ Material = Enum.Material.Fabric }))
		part(model, "Blanket", Vector3.new(4, 0.3, 3.7), at(-12.6, 6.8, z), i == 1 and Color3.fromRGB(240, 120, 40) or Color3.fromRGB(60, 80, 160), deco({ Material = Enum.Material.Fabric }))
	end
	part(model, "Table", Vector3.new(0.6, 6, 6), at(0, 6.6, bz + 3) * CYL_Y, WOOD, { Shape = Enum.PartType.Cylinder, Material = Enum.Material.Wood })
	part(model, "TableLeg", Vector3.new(0.8, 2.2, 0.8), at(0, 5.3, bz + 3), WOOD_D)
	for _, sx in ipairs({ -1, 1 }) do
		part(model, "Stool", Vector3.new(1.6, 1.8, 1.8), at(sx * 4, 5.3, bz + 3) * CYL_Y, WOOD_D, { Shape = Enum.PartType.Cylinder })
	end
	for i = 0, 3 do
		part(model, "FoodBarrel", Vector3.new(3, 2.4, 2.4), at(13 + (i % 2) * 3, 5.9, bz + 4 + math.floor(i / 2) * 3) * CYL_Y, Color3.fromRGB(150, 100, 60), { Shape = Enum.PartType.Cylinder, Material = Enum.Material.Wood })
	end
	for i = 0, 2 do
		part(model, "RiceSack", Vector3.new(2.4, 1.6, 1.8), at(12 + i * 2.6, 5.2, bz - 4), Color3.fromRGB(225, 210, 175), { Material = Enum.Material.Fabric })
	end
	part(model, "WaterTank", Vector3.new(5, 4, 4), at(17, 6.7, bz - 1) * CYL_Y, Color3.fromRGB(120, 180, 230), { Shape = Enum.PartType.Cylinder, Material = Enum.Material.Metal })

	-- çıxış qapısı (arxa divarda, Kami's Lookout-a aparır)
	local door = part(model, "ExitDoor", Vector3.new(8, 10.6, 0.4), at(0, 4.44 + 5.3, bz + D / 2 - 1.12), WOOD_D, { Material = Enum.Material.Wood })
	part(model, "DoorFrame", Vector3.new(9.6, 11.6, 0.3), at(0, 4.44 + 5.8, bz + D / 2 - 0.92), GOLD, deco({ Material = Enum.Material.Metal }))
	do
		local sg = Instance.new("SurfaceGui")
		sg.Face = Enum.NormalId.Front
		sg.CanvasSize = Vector2.new(200, 280)
		sg.LightInfluence = 0
		sg.Parent = door
		local t = Instance.new("TextLabel")
		t.BackgroundTransparency = 1
		t.Size = UDim2.fromScale(1, 0.3)
		t.Position = UDim2.fromScale(0, 0.1)
		t.Font = Enum.Font.FredokaOne
		t.TextScaled = true
		t.TextColor3 = Color3.fromRGB(255, 225, 140)
		t.Text = "EXIT\nKami's Lookout"
		t.Parent = sg
	end
	local prompt = Instance.new("ProximityPrompt")
	prompt.Name = "LeaveTimeChamber"
	prompt.ActionText = "Leave"
	prompt.ObjectText = "Time Chamber Door"
	prompt.HoldDuration = 0.5
	prompt.MaxActivationDistance = 12
	prompt.RequiresLineOfSight = false
	prompt.Parent = door

	-- qum saatları (platformanın ön künclərində)
	hourglass(model, at(-27, 4, -14))
	hourglass(model, at(27, 4, -14))

	-- gəliş nöqtəsi (platformanın önü, havadakı spar meydanına baxır: TimeChamberSpar.client.lua, ORIGIN + (0,24,-62))
	part(model, "Arrival", Vector3.new(6, 1, 6), CFrame.lookAt(at(0, 4.6, -12).Position, at(0, 4.6, -40).Position), WHITE, deco({ Transparency = 1 }))

	-- yazı
	local sign = part(model, "SignAnchor", Vector3.new(1, 1, 1), at(0, 4 + H + 14, bz - 6), WHITE, deco({ Transparency = 1 }))
	local bb = Instance.new("BillboardGui")
	bb.Size = UDim2.fromOffset(320, 90)
	bb.LightInfluence = 0
	bb.MaxDistance = 400
	bb.Parent = sign
	local list = Instance.new("UIListLayout"); list.HorizontalAlignment = Enum.HorizontalAlignment.Center; list.Parent = bb
	for i, txt in ipairs({ "TIME CHAMBER", "1 day outside = 1 year inside" }) do
		local t = Instance.new("TextLabel")
		t.BackgroundTransparency = 1
		t.Size = UDim2.new(1, 0, i == 1 and 0.62 or 0.38, 0)
		t.Font = Enum.Font.FredokaOne
		t.TextScaled = true
		t.TextColor3 = i == 1 and GOLD or Color3.fromRGB(120, 110, 95)
		t.Text = txt
		local s = Instance.new("UIStroke"); s.Thickness = 2; s.Color = Color3.fromRGB(255, 255, 255); s.Parent = t
		t.Parent = bb
	end

	model.PrimaryPart = model:FindFirstChild("Platform")
	model.Parent = workspace
	print("[TimeChamber] quruldu: " .. tostring(ORIGIN))
end
