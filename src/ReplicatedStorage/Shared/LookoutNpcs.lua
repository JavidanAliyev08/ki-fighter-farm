-- ModuleScript: ReplicatedStorage/Shared/LookoutNpcs
-- Kami's Lookout NPC-lərinin modelləri (orijinal obrazlar): Orun = fusion ustası, Lumi = bulud gözətçisi.
-- Üslub fighterlərlə eynidir: FighterRig v2 sümükləri + FighterMeshes (baş, gövdə) + AsterMeshes ətrafları (teksturasız, öz rəngi).
-- Build(id) modeli sükunət pozasında, pivot (0,0,0)-da qaytarır; LookoutNpcs.client.lua yerinə qoyur və canlandırır.
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local V, RGB, A = Vector3.new, Color3.fromRGB, CFrame.Angles
local HC = V(0, 5.95, 0) -- baş mərkəzi

local M = {}

M.List = {
	Orun = { name = "Master Orun", title = "Fusion Master", color = RGB(255, 196, 92), scale = 1.18, float = 0.6, lotus = true },
	Lumi = { name = "Lumi", title = "Cloud Keeper", color = RGB(255, 170, 150), scale = 0.8 },
}

local function setup(p: BasePart, m: Model, bone: string, name: string, size: Vector3, cf: CFrame, color: Color3)
	p.Name, p.Size, p.CFrame, p.Color = name, size, cf, color
	p.Anchored, p.CanCollide, p.CanTouch, p.CanQuery = true, false, false, false
	p:SetAttribute("Bone", bone)
	p.Parent = m
end

local function part(m: Model, bone: string, name: string, size: Vector3, cf: CFrame, color: Color3, props: { [string]: any }?, class: string?): BasePart
	local p = Instance.new(class or "Part") :: any
	p.Material = Enum.Material.SmoothPlastic
	p.TopSurface, p.BottomSurface = Enum.SurfaceType.Smooth, Enum.SurfaceType.Smooth
	for k, v in pairs(props or {}) do p[k] = v end
	setup(p, m, bone, name, size, cf, color)
	return p
end

local BALL = { Shape = Enum.PartType.Ball }
local CYL = { Shape = Enum.PartType.Cylinder }
local NEON = { Material = Enum.Material.Neon }
local GOLD = { Material = Enum.Material.Metal }
local VERT = A(0, 0, math.pi / 2) -- silindr oxu X -> Y

-- uzanmış kürə
local function blob(m, bone, name, size, cf, color)
	local p = part(m, bone, name, size, cf, color)
	local s = Instance.new("SpecialMesh")
	s.MeshType = Enum.MeshType.Sphere
	s.Parent = p
	return p
end

-- kitabxanadan mesh; yoxdursa blok
local function mesh(m, folder: Instance?, code: string, bone: string, name: string, size: Vector3?, cf: CFrame?, color: Color3, fallback: Vector3, at: Vector3)
	local src = folder and folder:FindFirstChild(code)
	if src and src:IsA("MeshPart") then
		local p = src:Clone()
		p.TextureID = ""
		p.Material = Enum.Material.SmoothPlastic
		setup(p, m, bone, name, size or src.Size, cf or (src.CFrame + V(at.X, 0, 0)), color)
		return p
	end
	return part(m, bone, name, size or fallback, cf or CFrame.new(at), color)
end

local FM = ReplicatedStorage:FindFirstChild("FighterMeshes")
local AM = script.Parent:WaitForChild("FighterBuilder"):FindFirstChild("AsterMeshes")

-- geniş qol: qol meshinin böyüdülmüş surəti
local function sleeve(m, s: number, size: Vector3, y: number, color: Color3)
	mesh(m, AM, "K02A", "UArm" .. (s > 0 and "R" or "L"), "Sleeve", size, CFrame.new(1.35 * s, y, 0), color, size, V(1.35 * s, y, 0))
end

local function body(m: Model, c)
	local kit = "K02"
	mesh(m, FM, "FHead", "Head", "Head", c.headSize, CFrame.new(HC), c.skin, V(1.4, 1.5, 1.4), HC)
	part(m, "Chest", "Neck", V(0.5, 0.6, 0.6), CFrame.new(0, 5.2, 0) * VERT, c.skin, CYL)
	mesh(m, FM, "FChest", "Chest", "UpperTorso", V(2.05, 1.5, 1.15), CFrame.new(0, 4.45, 0), c.top, V(2, 1.5, 1.1), V(0, 4.45, 0))
	part(m, "Chest", "Belly", V(1.45, 0.8, 0.98), CFrame.new(0, 3.5, 0), c.top)
	mesh(m, AM, "K01P", "Pelvis", "LowerTorso", nil, nil, c.legs, V(1.8, 0.7, 1.1), V(0, 2.86, 0))
	for _, s in ipairs({ -1, 1 }) do
		local n = s > 0 and "R" or "L"
		mesh(m, AM, kit .. "U", "ULeg" .. n, "Thigh", nil, nil, c.legs, V(0.95, 1.3, 1), V(0.525 * s, 2.23, 0))
		mesh(m, AM, kit .. "S", "LLeg" .. n, "Shin", nil, nil, c.shin or c.legs, V(0.9, 1.4, 1), V(0.525 * s, 1.19, 0))
		mesh(m, AM, kit .. "F", "Foot" .. n, "Boot", nil, nil, c.boots, V(0.9, 0.8, 1.4), V(0.525 * s, 0.39, 0))
		mesh(m, AM, kit .. "A", "UArm" .. n, "UpperArm", nil, nil, c.skin, V(0.8, 1.5, 0.9), V(1.33 * s, 4.19, 0))
		mesh(m, AM, kit .. n, "LArm" .. n, "Forearm", nil, nil, c.skin, V(0.8, 1.75, 0.9), V(1.33 * s, 2.85, 0))
	end
end

-- göz: ağ, bəbək, parıltı; closed = yumulu (meditasiya)
local function eyes(m: Model, iris: Color3, closed: boolean?)
	for _, s in ipairs({ -1, 1 }) do
		local cf = CFrame.new(HC + V(0.29 * s, 0, closed and -0.63 or -0.71)) * A(0, -0.22 * s, 0)
		if closed then
			part(m, "Head", "EyeLid", V(0.3, 0.055, 0.06), cf * A(0, 0, 0.14 * s), RGB(40, 26, 24))
		else
			blob(m, "Head", "Eye", V(0.32, 0.4, 0.1), cf, RGB(250, 250, 252))
			blob(m, "Head", "Iris", V(0.21, 0.31, 0.08), cf * CFrame.new(-0.01 * s, -0.01, -0.03), iris)
			blob(m, "Head", "Pupil", V(0.11, 0.19, 0.06), cf * CFrame.new(-0.01 * s, -0.01, -0.06), RGB(22, 20, 34))
			blob(m, "Head", "Glint", V(0.07, 0.08, 0.04), cf * CFrame.new(0.04, 0.08, -0.085), RGB(255, 255, 255))
		end
	end
end

-------------------------------------------------------------------- Orun: qoç buynuzlu dağ müdriki
local function orun(m: Model)
	local SKIN, ROBE, LINING = RGB(176, 106, 78), RGB(28, 86, 96), RGB(226, 158, 58)
	local HORN, FUR, DARK = RGB(240, 222, 186), RGB(92, 68, 60), RGB(44, 36, 42)
	body(m, { skin = SKIN, top = ROBE, legs = DARK, boots = LINING, headSize = V(1.4, 1.5, 1.4) })
	eyes(m, RGB(90, 220, 210), true)
	for _, s in ipairs({ -1, 1 }) do
		part(m, "Head", "Brow", V(0.44, 0.15, 0.14), CFrame.new(HC + V(0.3 * s, 0.22, -0.66)) * A(0, -0.22 * s, -0.22 * s), FUR)
		blob(m, "Head", "Ear", V(0.16, 0.4, 0.3), CFrame.new(HC + V(0.7 * s, -0.12, 0.05)) * A(0, 0, -0.35 * s), SKIN)
		-- burulan buynuz: alından arxaya, aşağı, yanağın önünə
		local N = 11
		for i = 0, N do
			local a = math.rad(60 + i * 27)
			local r = 0.56 - i * 0.02
			local d = 0.46 - i * 0.03
			local p = HC + V((0.62 + i * 0.045) * s, 0.08 + math.sin(a) * r, 0.2 - math.cos(a) * r)
			part(m, "Head", "Horn", V(d * 0.92, 0.4 - i * 0.012, d), CFrame.new(p) * A(a, 0, 0), i % 2 == 0 and HORN or HORN:Lerp(FUR, 0.22), nil)
		end
		-- bığ + uzun hörük saqqal
		part(m, "Head", "Moustache", V(0.42, 0.13, 0.14), CFrame.new(HC + V(0.2 * s, -0.33, -0.68)) * A(0, -0.2 * s, -0.3 * s), FUR)
	end
	for i, b in ipairs({ { 0.62, 0.34, -0.66, -0.5 }, { 0.5, 0.36, -0.92, -0.6 }, { 0.4, 0.34, -1.2, -0.66 }, { 0.3, 0.3, -1.46, -0.7 } }) do
		part(m, "Head", "Beard", V(b[1], b[2], 0.34 - i * 0.03), CFrame.new(HC + V(0, b[3], b[4])) * A(0.12, 0, 0), i % 2 == 0 and FUR:Lerp(HORN, 0.12) or FUR)
	end
	part(m, "Head", "BeardRing", V(0.1, 0.36, 0.36), CFrame.new(HC + V(0, -1.66, -0.72)) * VERT, LINING, { Shape = Enum.PartType.Cylinder, Material = Enum.Material.Metal })
	blob(m, "Head", "HairKnot", V(0.62, 0.5, 0.6), CFrame.new(HC + V(0, 0.78, 0.22)), FUR)
	blob(m, "Head", "HairCap", V(1.26, 0.62, 1.3), CFrame.new(HC + V(0, 0.5, 0.12)), FUR)
	-- çarpaz xalat yaxası, xəz çiyinlik
	for _, s in ipairs({ -1, 1 }) do
		part(m, "Chest", "Lapel", V(0.3, 1.75, 0.1), CFrame.new(0.3 * s, 4.45, s > 0 and -0.64 or -0.62) * A(0, 0, -0.42 * s), LINING)
		sleeve(m, s, V(1.16, 1.35, 1.22), 4.4, ROBE)
		part(m, "UArm" .. (s > 0 and "R" or "L"), "SleeveTrim", V(0.18, 1.12, 1.12), CFrame.new(1.35 * s, 3.76, 0) * VERT, LINING, CYL)
		part(m, "LArm" .. (s > 0 and "R" or "L"), "Bracer", V(0.8, 0.5, 0.84), CFrame.new(1.35 * s, 2.82, 0), DARK)
		part(m, "LArm" .. (s > 0 and "R" or "L"), "BracerGem", V(0.22, 0.22, 0.1), CFrame.new(1.35 * s, 2.82, -0.44) * A(0, 0, math.pi / 4), RGB(90, 235, 215), NEON)
		for i = 0, 2 do
			blob(m, "Chest", "Fur", V(0.9, 0.7, 1.15 - i * 0.08), CFrame.new((0.55 + i * 0.4) * s, 5.3 - i * 0.1, 0.1 + (i % 2) * 0.1) * A(0, 0.4 * i, -0.3 * s), i % 2 == 0 and FUR or FUR:Lerp(HORN, 0.14))
		end
	end
	blob(m, "Chest", "Fur", V(1.8, 0.8, 0.8), CFrame.new(0, 5.25, 0.55), FUR)
	-- təsbeh
	for i = 0, 8 do
		local a = math.pi * (0.08 + 0.84 * i / 8)
		part(m, "Chest", "Bead", V(0.26, 0.26, 0.26), CFrame.new(math.cos(a) * 0.72, 4.95 - math.sin(a) * 0.82, -0.74), i == 4 and RGB(90, 235, 215) or RGB(120, 52, 40), i == 4 and { Shape = Enum.PartType.Ball, Material = Enum.Material.Neon } or BALL)
	end
	-- kəmər + oturanda dizdən sallanan ətək
	part(m, "Pelvis", "Sash", V(1.72, 0.42, 1.22), CFrame.new(0, 3.12, 0), LINING)
	part(m, "Pelvis", "SashKnot", V(0.42, 0.42, 0.2), CFrame.new(0, 3.12, -0.68) * A(0, 0, math.pi / 4), RGB(250, 206, 110), GOLD)
	part(m, "Pelvis", "Lap", V(1.0, 0.14, 1.5), CFrame.new(0, 2.72, -0.95) * A(-0.16, 0, 0), ROBE)
	part(m, "Pelvis", "LapDrop", V(1.0, 1.15, 0.12), CFrame.new(0, 2.02, -1.72) * A(0.08, 0, 0), ROBE)
	part(m, "Pelvis", "LapTrim", V(1.06, 0.18, 0.16), CFrame.new(0, 1.5, -1.76) * A(0.08, 0, 0), LINING)
	part(m, "Pelvis", "BackTail", V(1.7, 1.7, 0.12), CFrame.new(0, 2.15, 0.72) * A(-0.14, 0, 0), ROBE)
	part(m, "Pelvis", "BackTrim", V(1.76, 0.18, 0.16), CFrame.new(0, 1.36, 0.84) * A(-0.14, 0, 0), LINING)
	-- ətrafında dövr edən rune daşları ("Orbit": client fırladır)
	for i = 1, 6 do
		local st = part(m, "Orbit", "RuneStone", V(0.42, 0.72, 0.2), CFrame.new(0, 3.4, 0) * A(0, i / 6 * math.pi * 2, 0) * CFrame.new(0, 0, -3), RGB(70, 72, 84), { Material = Enum.Material.Slate })
		part(m, "Orbit", "Rune", V(0.14, 0.4, 0.06), st.CFrame * CFrame.new(0, 0, -0.1), i % 2 == 0 and LINING or RGB(90, 235, 215), NEON)
	end
end

-------------------------------------------------------------------- Lumi: bulud saçlı fənərçi uşaq
local function lumi(m: Model)
	local SKIN, CLOUD, CORAL = RGB(150, 196, 236), RGB(250, 250, 255), RGB(240, 112, 98)
	local CREAM, NAVY, BRASS = RGB(246, 232, 204), RGB(52, 62, 112), RGB(232, 180, 80)
	body(m, { skin = SKIN, top = CREAM, legs = NAVY, shin = CREAM, boots = CORAL, headSize = V(1.6, 1.6, 1.55) })
	eyes(m, RGB(238, 132, 60))
	for _, s in ipairs({ -1, 1 }) do
		part(m, "Head", "Smile", V(0.16, 0.055, 0.06), CFrame.new(HC + V(0.065 * s, -0.38, -0.74)) * A(0, 0, 0.42 * s), RGB(60, 70, 120))
		blob(m, "Head", "Cheek", V(0.24, 0.13, 0.06), CFrame.new(HC + V(0.46 * s, -0.22, -0.63)) * A(0, -0.4 * s, 0), RGB(255, 160, 160))
		part(m, "Head", "Brow", V(0.26, 0.07, 0.08), CFrame.new(HC + V(0.3 * s, 0.31, -0.7)) * A(0, -0.2 * s, 0.12 * s), CLOUD)
	end
	-- bulud saç
	for _, h in ipairs({
		{ 0, 0.72, 0.05, 1.2 }, { 0.55, 0.55, 0.05, 0.95 }, { -0.55, 0.55, 0.05, 0.95 }, { 0.28, 0.62, -0.42, 0.72 }, { -0.3, 0.6, -0.42, 0.78 },
		{ 0.72, 0.12, 0.25, 0.72 }, { -0.72, 0.12, 0.25, 0.72 }, { 0.35, 0.3, 0.6, 0.95 }, { -0.35, 0.3, 0.6, 0.95 }, { 0, -0.2, 0.62, 0.9 }, { 0.14, 1.28, 0.1, 0.66 }, { 0.36, 1.66, 0.12, 0.38 },
	}) do
		part(m, "Head", "Cloud", V(h[4], h[4], h[4]), CFrame.new(HC + V(h[1], h[2], h[3])), h[2] < 0.35 and CLOUD:Lerp(RGB(170, 190, 235), 0.35) or CLOUD, BALL)
	end
	-- mərcan ponço (pilləli), boyunda düymə
	mesh(m, FM, "FChest", "Chest", "Poncho", V(2.5, 1.75, 1.55), CFrame.new(0, 4.42, 0), CORAL, V(2.4, 1.6, 1.5), V(0, 4.42, 0))
	for _, s in ipairs({ -1, 1 }) do
		sleeve(m, s, V(1.2, 1.3, 1.25), 4.42, CORAL)
		part(m, "UArm" .. (s > 0 and "R" or "L"), "SleeveHem", V(0.2, 1.1, 1.1), CFrame.new(1.35 * s, 3.8, 0) * VERT, CREAM, CYL)
	end
	for i = 1, 9 do -- bulud yaxalıq
		local a = i / 9 * math.pi * 2
		blob(m, "Chest", "Collar", V(0.62, 0.5, 0.62), CFrame.new(math.cos(a) * 0.62, 5.2, math.sin(a) * 0.52), CLOUD)
	end
	part(m, "Chest", "Clasp", V(0.14, 0.5, 0.5), CFrame.new(0, 4.78, -0.8) * A(0, math.pi / 2, 0), BRASS, { Shape = Enum.PartType.Cylinder, Material = Enum.Material.Metal })
	part(m, "Pelvis", "Belt", V(1.66, 0.3, 1.16), CFrame.new(0, 3.1, 0), NAVY)
	part(m, "Pelvis", "Pouch", V(0.55, 0.6, 0.35), CFrame.new(-0.62, 2.85, -0.7), RGB(150, 96, 62))
	part(m, "Pelvis", "PouchLid", V(0.6, 0.24, 0.4), CFrame.new(-0.62, 3.06, -0.71), RGB(120, 72, 48))
	-- sağ əldə fənər (qabağa qaldırılır)
	local g = CFrame.new(1.38, 2.15, -0.1) * A(-1.45, 0, 0) -- əl irəli uzananda fənər şaquli qalsın
	part(m, "LArmR", "LanternRing", V(0.1, 0.62, 0.1), g * CFrame.new(0, -0.3, 0), BRASS, GOLD)
	part(m, "LArmR", "LanternCap", V(0.2, 0.72, 0.72), g * CFrame.new(0, -0.68, 0) * VERT, BRASS, { Shape = Enum.PartType.Cylinder, Material = Enum.Material.Metal })
	local glow = part(m, "LArmR", "LanternGlow", V(0.62, 0.62, 0.62), g * CFrame.new(0, -1.02, 0), RGB(255, 222, 130), { Shape = Enum.PartType.Ball, Material = Enum.Material.Neon })
	part(m, "LArmR", "LanternBase", V(0.16, 0.66, 0.66), g * CFrame.new(0, -1.38, 0) * VERT, BRASS, { Shape = Enum.PartType.Cylinder, Material = Enum.Material.Metal })
	for i = 0, 3 do
		part(m, "LArmR", "LanternBar", V(0.06, 0.62, 0.06), g * A(0, i * math.pi / 2, 0) * CFrame.new(0.3, -1.03, 0), BRASS, GOLD)
	end
	local l = Instance.new("PointLight")
	l.Color, l.Range, l.Brightness = RGB(255, 215, 130), 10, 1.4
	l.Parent = glow
end

function M.Build(id: string): Model
	local m = Instance.new("Model")
	m.Name = id
	m:SetAttribute("Rig", 2)
	local root = part(m, "", "Root", V(1, 1, 1), CFrame.identity, RGB(255, 255, 255), { Transparency = 1 })
	root:SetAttribute("Bone", nil)
	m.PrimaryPart = root
	if id == "Orun" then orun(m) else lumi(m) end
	return m
end

return M
