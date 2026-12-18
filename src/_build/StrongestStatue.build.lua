-- Serverin ən güclüsü heykəli: postament (workspace.StrongestStatue). CubeShrine-in arxasında, spawn-a üz-üzə,
-- iki alovlu sütunun arasında. Fighter modelini və lövhəni StrongestStatue.client.lua qurur,
-- qalibi StrongestStatue.server.lua seçir (model atributları Champ*).
-- Yer: workspace.StatueSpot Part-ı varsa onun yeri, yoxdursa POS. İdempotent: köhnəsini silir.

local POS = Vector3.new(-3, 0, -27) -- CubeShrine (-3, 3) mərkəzindən 30 stud şimalda, sütunlar x=-15.2 / 9.2
local LOOK = Vector3.new(0, 0, 1) -- spawn-a (0, 30) baxır

local MARBLE = Color3.fromRGB(236, 232, 222)
local MARBLE2 = Color3.fromRGB(214, 208, 196)
local GOLD = Color3.fromRGB(255, 196, 60)
local DARK = Color3.fromRGB(30, 28, 40)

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

return function()
	local old = workspace:FindFirstChild("StrongestStatue")
	if old then old:Destroy() end

	local ignore = {}
	for _, p in ipairs(game:GetService("Players"):GetPlayers()) do
		if p.Character then table.insert(ignore, p.Character) end
	end
	local spot = workspace:FindFirstChild("StatueSpot")
	local x, z = POS.X, POS.Z
	if spot and spot:IsA("BasePart") then
		spot.Transparency = 1
		spot.CanCollide = false
		spot.CanQuery = false
		spot.CanTouch = false
		spot.Anchored = true
		x, z = spot.Position.X, spot.Position.Z
		table.insert(ignore, spot)
	end
	local g = groundY(x, z, ignore)
	local base = CFrame.lookAt(Vector3.new(x, g, z), Vector3.new(x, g, z) + LOOK)
	local at = function(dx, dy, dz) return base * CFrame.new(dx, dy, dz) end

	local m = Instance.new("Model")
	m.Name = "StrongestStatue"

	-- 3 pilləli mərmər postament (14 / 11 / 8, cəmi 3.2 hündürlük) + qızılı haşiyələr
	part(m, "Step1", Vector3.new(14, 1, 14), at(0, 0.5, 0), MARBLE2, { Material = Enum.Material.Marble })
	part(m, "Trim1", Vector3.new(14.2, 0.25, 14.2), at(0, 0.2, 0), GOLD, { Material = Enum.Material.Metal })
	part(m, "Step2", Vector3.new(11, 1, 11), at(0, 1.5, 0), MARBLE, { Material = Enum.Material.Marble })
	local top = part(m, "Top", Vector3.new(8, 1.2, 8), at(0, 2.6, 0), MARBLE, { Material = Enum.Material.Marble })
	part(m, "Trim3", Vector3.new(8.2, 0.3, 8.2), at(0, 3.05, 0), GOLD, { Material = Enum.Material.Metal })
	m.PrimaryPart = top

	-- fighter-in ayaq nöqtəsi (client modeli buraya qoyur, irəli = spawn)
	part(m, "Stand", Vector3.new(1, 1, 1), at(0, 3.2, 0), GOLD, {
		Transparency = 1, CanCollide = false, CanQuery = false, CanTouch = false,
	})

	-- neon halqa (yerdə, keçilir) - sütunların arasına sığır
	part(m, "Ring", Vector3.new(0.2, 19, 19), at(0, 0.12, 0) * CFrame.Angles(0, 0, math.rad(90)), GOLD, {
		Shape = Enum.PartType.Cylinder, Material = Enum.Material.Neon, Transparency = 0.55,
		CanCollide = false, CanQuery = false, CanTouch = false,
	})
	part(m, "RingInner", Vector3.new(0.22, 17, 17), at(0, 0.13, 0) * CFrame.Angles(0, 0, math.rad(90)), Color3.fromRGB(70, 60, 40), {
		Shape = Enum.PartType.Cylinder, Transparency = 0.2, CanCollide = false, CanQuery = false, CanTouch = false,
	})

	-- ön lövhə (postamentin üz tərəfi): "STRONGEST ON THE SERVER"
	-- base-in irəlisi (LookVector = LOOK, spawn tərəf) lokal -Z-dir
	local plaque = part(m, "Plaque", Vector3.new(7, 0.8, 0.2), at(0, 1.5, -5.6), DARK, { Material = Enum.Material.Metal })
	local sg = Instance.new("SurfaceGui")
	sg.Name = "PlaqueGui"
	sg.Face = Enum.NormalId.Front
	sg.SizingMode = Enum.SurfaceGuiSizingMode.PixelsPerStud
	sg.PixelsPerStud = 50
	sg.LightInfluence = 0
	sg.Parent = plaque
	local t = Instance.new("TextLabel")
	t.Name = "Text"
	t.BackgroundTransparency = 1
	t.Size = UDim2.fromScale(1, 1)
	t.Font = Enum.Font.FredokaOne
	t.TextScaled = true
	t.Text = "👑 STRONGEST ON THE SERVER"
	t.TextColor3 = GOLD
	t.Parent = sg

	-- işıq + lövhə anker nöqtəsi (BillboardGui client-də buraya bağlanır)
	local lightPart = part(m, "Glow", Vector3.new(1, 1, 1), at(0, 10, 0), GOLD, {
		Transparency = 1, CanCollide = false, CanQuery = false, CanTouch = false,
	})
	local l = Instance.new("PointLight")
	l.Color = GOLD
	l.Range = 18
	l.Brightness = 1.4
	l.Shadows = false
	l.Parent = lightPart
	part(m, "BoardAnchor", Vector3.new(1, 1, 1), at(0, 3.2, 0), GOLD, {
		Transparency = 1, CanCollide = false, CanQuery = false, CanTouch = false,
	})

	m.Parent = workspace
	print(("[StrongestStatue] postament quruldu (%.1f, %.1f, %.1f)"):format(x, g, z))
end
