-- Kami's Lookout: workspace.KamiLookout (köhnəsini silir, silinəndə yenidən qurulur). Göy adalarından (ən hündürü Celestial Isle ~481) yuxarıda, Y 620.
-- Ağ dairəvi meydança + qızılı kənar, altında tərs günbəz və uzun antena-sütun, mərkəzdə günbəzli saray + 4 qüllə,
-- ot sahələri, saksılarda palmalar, Hyperbolic Time Chamber qapısı (dekor). NPC-ləri (Piccolo, Dende) server yaradır (KamiLookout.server.lua).
-- Markerlər: Arrival, ReturnPad, PiccoloSpot, DendeSpot; Celestial Isle-ın üstündə LookoutPad (giriş).
local O = Vector3.new(0, 620, 0)
local R = 75 -- meydança radiusu
local TOP = O.Y + 3

local WHITE = Color3.fromRGB(244, 240, 228)
local TILE = Color3.fromRGB(230, 224, 208)
local GOLD = Color3.fromRGB(230, 185, 70)
local UNDER = Color3.fromRGB(196, 200, 214)
local GRASS = Color3.fromRGB(96, 170, 80)
local TRUNK = Color3.fromRGB(150, 110, 70)
local LEAF = Color3.fromRGB(60, 150, 60)
local POT = Color3.fromRGB(200, 120, 70)

local model: Model

local function part(name: string, size: Vector3, cf: CFrame, color: Color3, props: { [string]: any }?): Part
	local p = Instance.new("Part")
	p.Name = name
	p.Size = size
	p.CFrame = cf
	p.Color = color
	p.Anchored = true
	p.Material = Enum.Material.SmoothPlastic
	p.TopSurface = Enum.SurfaceType.Smooth
	p.BottomSurface = Enum.SurfaceType.Smooth
	for k, v in pairs(props or {}) do (p :: any)[k] = v end
	p.Parent = model
	return p
end

-- üfüqi disk (Cylinder X oxu boyunca -> Z ətrafında 90°)
local function disc(name: string, dia: number, h: number, y: number, color: Color3, props: { [string]: any }?, at: Vector3?)
	local c = at or Vector3.new(O.X, 0, O.Z)
	return part(name, Vector3.new(h, dia, dia), CFrame.new(c.X, y, c.Z) * CFrame.Angles(0, 0, math.pi / 2), color,
		(function() local t = { Shape = Enum.PartType.Cylinder } for k, v in pairs(props or {}) do t[k] = v end return t end)())
end

local function marker(name: string, cf: CFrame)
	part(name, Vector3.new(1, 1, 1), cf, WHITE, { Transparency = 1, CanCollide = false, CanQuery = false, CanTouch = false })
end

local function label(parent: Instance, text: string, color: Color3, size: UDim2, offset: Vector3, dist: number)
	local bb = Instance.new("BillboardGui")
	bb.Size = size
	bb.StudsOffset = offset
	bb.LightInfluence = 0
	bb.MaxDistance = dist
	local t = Instance.new("TextLabel")
	t.Size = UDim2.fromScale(1, 1)
	t.BackgroundTransparency = 1
	t.Font = Enum.Font.FredokaOne
	t.TextScaled = true
	t.Text = text
	t.TextColor3 = color
	t.TextStrokeTransparency = 0
	t.Parent = bb
	bb.Parent = parent
end

local function palm(pos: Vector3, rot: number)
	part("Planter", Vector3.new(5, 3, 5), CFrame.new(pos + Vector3.new(0, 1.5, 0)), POT, { Material = Enum.Material.Brick })
	local h = 0
	for i = 1, 5 do
		local seg = 3.2
		local lean = math.rad(6 * i)
		part("Trunk", Vector3.new(1.4, seg, 1.4), CFrame.new(pos + Vector3.new(math.sin(rot) * h * 0.25, 3 + h + seg / 2, math.cos(rot) * h * 0.25)) * CFrame.Angles(lean * math.cos(rot), 0, -lean * math.sin(rot)), TRUNK, { Material = Enum.Material.Wood })
		h += seg * 0.95
	end
	local top = pos + Vector3.new(math.sin(rot) * h * 0.25, 3 + h, math.cos(rot) * h * 0.25)
	for k = 0, 5 do
		local a = k / 6 * math.pi * 2
		part("Leaf", Vector3.new(1.2, 0.3, 7), CFrame.new(top) * CFrame.Angles(0, a, 0) * CFrame.new(0, -0.6, -3.2) * CFrame.Angles(math.rad(-18), 0, 0), LEAF, { Material = Enum.Material.Grass, CanCollide = false })
	end
end

local function build()
	model = Instance.new("Model")
	model.Name = "KamiLookout"

	-- meydança
	disc("Deck", R * 2, 6, O.Y, TILE, { Material = Enum.Material.SmoothPlastic })
	disc("Rim", R * 2 + 2, 4, O.Y - 1, GOLD, { Material = Enum.Material.Metal }) -- yalnız kənarda görünür (üstü döşəmədən aşağıda)
	disc("InnerRing", 70, 0.3, TOP + 0.05, WHITE, { Material = Enum.Material.SmoothPlastic })
	-- kənar sütunlu korkuluk (kiçik)
	for i = 0, 47 do
		local a = i / 48 * math.pi * 2
		part("Post", Vector3.new(1, 2.4, 1), CFrame.new(O.X + math.cos(a) * (R - 1), TOP + 1.2, O.Z + math.sin(a) * (R - 1)), WHITE, { Material = Enum.Material.SmoothPlastic })
	end
	-- tərs günbəz (alt) + antena
	local y = O.Y - 3
	for i = 1, 9 do
		local dia = R * 2 * (1 - (i - 1) / 9) ^ 0.75
		disc("Under" .. i, dia, 4, y - 2, i % 3 == 0 and GOLD or UNDER, { Material = i % 3 == 0 and Enum.Material.Metal or Enum.Material.SmoothPlastic })
		y -= 4
	end
	part("Stalk", Vector3.new(4, 150, 4), CFrame.new(O.X, y - 75, O.Z), UNDER, { Material = Enum.Material.Metal })
	part("StalkTip", Vector3.new(1.5, 40, 1.5), CFrame.new(O.X, y - 170, O.Z), GOLD, { Material = Enum.Material.Metal })
	for i = 1, 4 do
		disc("StalkRing" .. i, 9, 1.5, y - i * 32, GOLD, { Material = Enum.Material.Metal })
	end

	-- ot sahələri və palmalar
	for i = 0, 5 do
		local a = i / 6 * math.pi * 2 + math.pi / 6
		local c = Vector3.new(O.X + math.cos(a) * 48, 0, O.Z + math.sin(a) * 48)
		disc("Grass", 24, 0.6, TOP + 0.3, GRASS, { Material = Enum.Material.Grass }, c)
		palm(Vector3.new(c.X, TOP, c.Z), a)
	end

	-- saray (mərkəzdən bir az arxada, +Z giriş önə baxır: -Z)
	local P = Vector3.new(O.X, TOP, O.Z + 8)
	disc("PalaceBase", 46, 3, TOP + 1.5, WHITE, { Material = Enum.Material.SmoothPlastic }, P)
	disc("PalaceBody", 36, 18, TOP + 12, WHITE, { Material = Enum.Material.SmoothPlastic }, P)
	disc("PalaceBand", 37, 1.5, TOP + 20.5, GOLD, { Material = Enum.Material.Metal }, P)
	part("Dome", Vector3.new(32, 22, 32), CFrame.new(P.X, TOP + 25, P.Z), WHITE, { Shape = Enum.PartType.Ball, Material = Enum.Material.SmoothPlastic })
	part("DomeTip", Vector3.new(2, 8, 2), CFrame.new(P.X, TOP + 38, P.Z), GOLD, { Material = Enum.Material.Metal })
	part("DomeOrb", Vector3.new(3, 3, 3), CFrame.new(P.X, TOP + 43, P.Z), GOLD, { Shape = Enum.PartType.Ball, Material = Enum.Material.Neon })
	for k = 0, 3 do
		local a = k / 4 * math.pi * 2 + math.pi / 4
		local tp = Vector3.new(P.X + math.cos(a) * 22, TOP, P.Z + math.sin(a) * 22)
		disc("Tower", 6, 26, TOP + 13, WHITE, { Material = Enum.Material.SmoothPlastic }, tp)
		part("TowerDome", Vector3.new(7, 8, 7), CFrame.new(tp.X, TOP + 29, tp.Z), WHITE, { Shape = Enum.PartType.Ball, Material = Enum.Material.SmoothPlastic })
		part("TowerTip", Vector3.new(0.8, 4, 0.8), CFrame.new(tp.X, TOP + 34, tp.Z), GOLD, { Material = Enum.Material.Metal })
	end
	-- giriş: qapı + pilləkən (öndə, -Z)
	local front = P.Z - 18
	part("Door", Vector3.new(8, 11, 1), CFrame.new(P.X, TOP + 8.5, front), Color3.fromRGB(70, 50, 40), { Material = Enum.Material.Wood })
	part("DoorArch", Vector3.new(10, 1.5, 1.4), CFrame.new(P.X, TOP + 14.6, front - 0.2), GOLD, { Material = Enum.Material.Metal })
	for s = 0, 2 do
		part("Step", Vector3.new(14 - s * 2, 1, 2), CFrame.new(P.X, TOP + 0.5 + s, front - 6 + s * 2), WHITE, { Material = Enum.Material.SmoothPlastic })
	end
	label(model:FindFirstChild("DomeOrb") :: Instance, "KAMI'S LOOKOUT", GOLD, UDim2.fromScale(40, 8), Vector3.new(0, 8, 0), 900)

	-- Hyperbolic Time Chamber binası (sol tərəf, dekor)
	local H = Vector3.new(O.X - 52, TOP, O.Z + 14)
	part("HTCBody", Vector3.new(14, 12, 12), CFrame.new(H.X, TOP + 6, H.Z), WHITE, { Material = Enum.Material.SmoothPlastic })
	part("HTCRoof", Vector3.new(16, 1.5, 14), CFrame.new(H.X, TOP + 12.7, H.Z), GOLD, { Material = Enum.Material.Metal })
	local door = part("HTCDoor", Vector3.new(0.6, 8, 5), CFrame.new(H.X + 7.1, TOP + 4, H.Z), Color3.fromRGB(120, 90, 60), { Material = Enum.Material.Wood })
	label(door, "Room of Spirit and Time", Color3.fromRGB(255, 255, 255), UDim2.fromScale(14, 2), Vector3.new(0, 6, 0), 120)

	-- Piccolo-nun meditasiya yeri: kənarda, aşağıya (dünyaya) baxır
	local pa = math.rad(-35)
	local pp = Vector3.new(O.X + math.cos(pa) * (R - 8), TOP + 3, O.Z + math.sin(pa) * (R - 8))
	disc("PiccoloRug", 10, 0.3, TOP + 0.2, Color3.fromRGB(120, 60, 160), { Material = Enum.Material.Fabric }, pp)
	marker("PiccoloSpot", CFrame.lookAt(pp, pp + Vector3.new(math.cos(pa), 0, math.sin(pa))))
	marker("DendeSpot", CFrame.lookAt(Vector3.new(P.X + 5, TOP + 3, front - 9), Vector3.new(P.X, TOP + 3, front - 30)))

	-- giriş / çıxış
	local arr = Vector3.new(O.X, TOP + 3, O.Z - R + 12)
	marker("Arrival", CFrame.lookAt(arr, Vector3.new(P.X, arr.Y, P.Z)))
	local ret = part("ReturnPad", Vector3.new(0.6, 9, 9), CFrame.new(arr.X + 10, TOP + 0.3, arr.Z) * CFrame.Angles(0, 0, math.pi / 2), Color3.fromRGB(120, 200, 255),
		{ Shape = Enum.PartType.Cylinder, Material = Enum.Material.Neon, Transparency = 0.25 })
	label(ret, "⬇ Back to Celestial Isle", Color3.fromRGB(180, 230, 255), UDim2.fromScale(12, 2), Vector3.new(0, 4, 0), 120)

	-- Celestial Isle-ın üstündə giriş pad-ı (ada yerinə toxunmuruq, öz modelimizdədir)
	local params = RaycastParams.new()
	params.FilterType = Enum.RaycastFilterType.Exclude
	params.FilterDescendantsInstances = { model }
	local isle = Vector3.new(299, 0, -26)
	local isles = workspace:FindFirstChild("SkyIslands")
	local ci = isles and isles:FindFirstChild("CelestialIsle")
	if ci and ci:IsA("Model") then
		local cf = ci:GetBoundingBox()
		isle = Vector3.new(cf.X, 0, cf.Z + 11) -- mərkəzdə obelisk var: sütun dairəsinin içində, ondan 11 stud kənarda
	end
	-- adanın yeri: toxunulmaz / şəffaf dekoru (HaloRing və s.) ötür, ilk bərk səthi tap (sütun dairəsinin mərkəzi)
	local ex = { model }
	local py = 422
	for _ = 1, 12 do
		params.FilterDescendantsInstances = ex
		local hit = workspace:Raycast(Vector3.new(isle.X, 700, isle.Z), Vector3.new(0, -400, 0), params)
		if not hit then break end
		if hit.Instance:IsA("Terrain") or (hit.Instance.CanCollide and hit.Instance.Transparency < 0.9) then
			py = hit.Position.Y
			break
		end
		table.insert(ex, hit.Instance)
	end
	local pad = part("LookoutPad", Vector3.new(0.6, 10, 10), CFrame.new(isle.X, py + 0.3, isle.Z) * CFrame.Angles(0, 0, math.pi / 2), GOLD,
		{ Shape = Enum.PartType.Cylinder, Material = Enum.Material.Neon, Transparency = 0.2 })
	label(pad, "⬆ Kami's Lookout", GOLD, UDim2.fromScale(12, 2.2), Vector3.new(0, 5, 0), 200)
	marker("IsleArrival", CFrame.new(isle.X, py + 4, isle.Z + 8))

	model.Parent = workspace
end

return function()
	local old = workspace:FindFirstChild("KamiLookout")
	if old then old:Destroy() end
	build()
end
