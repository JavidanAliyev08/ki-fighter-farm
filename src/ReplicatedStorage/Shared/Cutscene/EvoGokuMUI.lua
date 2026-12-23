-- ModuleScript: ReplicatedStorage/Shared/Cutscene/EvoGokuMUI (yalnız client)
-- Ultra Instinct Goku Evolution Cutscene: Goku vs Kefla (DBS Ep. 115 / video 1:32-3:17, tribuna reaksiyaları olmadan).
-- Base Goku (UnitSeventeen — qara saç) -> Mastered Ultra Instinct Goku (OzarPrime — gümüş saç/göz) + Kefla (JornTitan).
-- Lokal Tournament of Power (Null Realm) arenasında 31.0 saniyəlik kinematik döyüş + UI Goku tema musiqisi (hook = 22.0s).
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local TweenService = game:GetService("TweenService")
local Lighting = game:GetService("Lighting")
local StarterGui = game:GetService("StarterGui")
local CollectionService = game:GetService("CollectionService")
local ContentProvider = game:GetService("ContentProvider")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Config = require(Shared:WaitForChild("GameConfig"))
local EvolutionConfig = require(Shared:WaitForChild("EvolutionConfig"))
local FighterBuilder = require(Shared:WaitForChild("FighterBuilder"))
local Rig = require(Shared:WaitForChild("FighterRig"))
local GameAudio = require(Shared:WaitForChild("GameAudio"))

local M = {}
M.Duration = 31.0

local V = Vector3.new
local RGB = Color3.fromRGB
local WHITE = Color3.new(1, 1, 1)
local BLACK = Color3.new(0, 0, 0)
local GOLD = RGB(255, 215, 90)
local FONT = Enum.Font.FredokaOne

-- Rəng palitrası
local TEAL = RGB(75, 255, 205)
local KEFLA_GREEN = RGB(140, 255, 160)
local FIRE_ORANGE = RGB(255, 135, 35)
local FIRE_CORE = RGB(255, 238, 160)
local UI_SILVER = RGB(225, 238, 255)
local UI_BLUE = RGB(110, 175, 255)
local VOID_STONE = RGB(135, 130, 155)
local VOID_STONE_D = RGB(82, 78, 104)

-- Zaman nöqtələri
local T_AWAKEN = 22.0
local T_CARD = 27.6
local T_END = M.Duration

-- Lokal səhnə koordinatı (yüksəklikdə, xəritə ilə toqquşmur)
local ORIGIN = CFrame.new(0, 3200, 0)
local GOKU_POS = V(0, 0, 12) -- +Z tərəfdə, -Z-ə (Kefla-ya) baxır
local KEFLA_POS = V(0, 0, -28) -- -Z tərəfdə, +Z-ə (Goku-ya) baxır

-- Riyazi köməkçilər -----------------------------------------------------------
local function clamp01(x: number): number
	return math.clamp(x, 0, 1)
end
local function seg(t: number, a: number, b: number): number
	return clamp01((t - a) / (b - a))
end
local function smooth(x: number): number
	x = clamp01(x)
	return x * x * (3 - 2 * x)
end
local function outCubic(x: number): number
	x = clamp01(x)
	return 1 - (1 - x) ^ 3
end
local function rnd(a: number, b: number): number
	return a + math.random() * (b - a)
end
local function tween(o: Instance, dur: number, goal, style, dir)
	local tw = TweenService:Create(o, TweenInfo.new(dur, style or Enum.EasingStyle.Quad, dir or Enum.EasingDirection.Out), goal)
	tw:Play()
	return tw
end

-- FighterRig pozaları ---------------------------------------------------------
local J = Rig.Joints
local function makePose(t: { [string]: Vector3 })
	local p = Rig.RestPose()
	for k, v in pairs(t) do p[k] = v end
	return p
end
local function lerpPose(a, b, k: number)
	local out = {}
	for _, f in ipairs(Rig.Fields) do
		out[f] = a[f]:Lerp(b[f], k)
	end
	return out
end

local POSE = {
	-- Goku: təbii döyüş hazırlığı, baş azca aşağı, çiyinlər sərbəst amma hazır (qətiyyən T-pose deyil)
	CalmBowed = makePose({
		pel = V(0, -0.18, 0), pelR = V(0, -0.14, 0),
		chest = V(-0.1, 0.1, 0), head = V(-0.28, 0.04, 0),
		uaR = V(0.18, 0, 0.3), laR = V(0.55, 0, -0.12),
		uaL = V(0.24, 0, -0.28), laL = V(0.48, 0, 0.12),
		fR = J.FootR + V(0.28, 0, 0.25), fL = J.FootL + V(-0.26, 0, -0.22),
		frR = V(0, -0.28, 0), frL = V(0, 0.18, 0),
	}),
	-- Goku: tam Ultra Instinct duruşu, baş dik, sakit fokus
	UICalm = makePose({
		pel = V(0, -0.14, 0), pelR = V(0, -0.12, 0),
		chest = V(0.06, 0.08, 0), head = V(0.03, 0.04, 0),
		uaR = V(0.14, 0, 0.32), laR = V(0.42, 0, -0.1),
		uaL = V(0.18, 0, -0.3), laL = V(0.38, 0, 0.1),
		fR = J.FootR + V(0.3, 0, 0.22), fL = J.FootL + V(-0.28, 0, -0.2),
		frR = V(0, -0.26, 0), frL = V(0, 0.2, 0),
	}),
	-- Goku: oyanış anı (çiyinlər açılır, baş dikəlir)
	UIAwaken = makePose({
		pel = V(0, -0.16, 0), pelR = V(0, 0, 0),
		chest = V(0.18, 0, 0), head = V(0.1, 0, 0),
		uaR = V(-0.08, 0, 0.55), laR = V(0.32, 0, -0.12),
		uaL = V(-0.08, 0, -0.55), laL = V(0.32, 0, 0.12),
		fR = J.FootR + V(0.34, 0, 0.12), fL = J.FootL + V(-0.34, 0, 0.12),
		frR = V(0, -0.28, 0), frL = V(0, 0.28, 0),
	}),
	-- UI yayınma: sola əyilmə
	DodgeL = makePose({
		pel = V(-0.6, -0.25, 0.1), pelR = V(0, 0.24, -0.26),
		chest = V(-0.08, 0.3, -0.34), head = V(-0.16, -0.22, -0.15),
		uaR = V(0.22, 0, 0.48), laR = V(0.58, 0, -0.12),
		uaL = V(-0.15, 0, -0.38), laL = V(0.38, 0, 0.12),
		fR = J.FootR + V(0.38, 0, 0.25), fL = J.FootL + V(-0.48, 0, -0.22),
		frR = V(0, -0.25, 0), frL = V(0, 0.3, 0),
	}),
	-- UI yayınma: sağa çevrilmə
	DodgeR = makePose({
		pel = V(0.6, -0.25, -0.1), pelR = V(0, -0.3, 0.26),
		chest = V(-0.06, -0.34, 0.32), head = V(-0.14, 0.26, 0.14),
		uaR = V(-0.15, 0, 0.38), laR = V(0.38, 0, -0.12),
		uaL = V(0.22, 0, -0.48), laL = V(0.58, 0, 0.12),
		fR = J.FootR + V(0.48, 0, -0.22), fL = J.FootL + V(-0.38, 0, 0.25),
		frR = V(0, -0.3, 0), frL = V(0, 0.25, 0),
	}),
	-- UI yayınma: arxaya süzülmə (kürə üzünün önündən keçir)
	DodgeBack = makePose({
		pel = V(0, -0.48, 0.48), pelR = V(0.3, 0.16, 0),
		chest = V(0.44, -0.12, 0.06), head = V(0.18, 0.08, 0),
		uaR = V(0.32, 0, 0.68), laR = V(0.42, 0, -0.15),
		uaL = V(0.32, 0, -0.68), laL = V(0.42, 0, 0.15),
		fR = J.FootR + V(0.32, 0, -0.55), fL = J.FootL + V(-0.32, 0, 0.35),
		frR = V(0, -0.2, 0), frL = V(0, 0.2, 0),
	}),
	-- Kefla: geniş döyüş duruşu
	KeflaWide = makePose({
		pel = V(0, -0.38, 0), pelR = V(0, -0.15, 0),
		chest = V(-0.14, 0.15, 0), head = V(0.12, 0, 0),
		uaR = V(0.45, 0, 0.45), laR = V(1.35, 0, -0.25),
		uaL = V(0.55, 0, -0.45), laL = V(1.25, 0, 0.25),
		fR = J.FootR + V(0.55, 0, 0.35), fL = J.FootL + V(-0.55, 0, -0.35),
		frR = V(0, -0.35, 0), frL = V(0, 0.35, 0),
	}),
	-- Kefla: hər iki qol yuxarı/kənara açıq, ovuc içləri yuxarı (6 Ki kürəsi çağırır)
	KeflaSummon = makePose({
		pel = V(0, -0.42, 0), pelR = V(0, 0, 0),
		chest = V(0.12, 0, 0), head = V(0.1, 0, 0),
		uaR = V(0.75, 0, 0.95), laR = V(0.85, 0, -0.2),
		uaL = V(0.75, 0, -0.95), laL = V(0.85, 0, 0.2),
		fR = J.FootR + V(0.6, 0, 0.2), fL = J.FootL + V(-0.6, 0, -0.2),
		frR = V(0, -0.35, 0), frL = V(0, 0.35, 0),
	}),
	-- Kefla: irəli atəş (qollar önə uzanır)
	KeflaFire = makePose({
		pel = V(0, -0.35, -0.3), pelR = V(0, 0, 0),
		chest = V(-0.22, 0, 0), head = V(0.18, 0, 0),
		uaR = V(1.48, 0, 0.25), laR = V(0.25, 0, -0.1),
		uaL = V(1.48, 0, -0.25), laL = V(0.25, 0, 0.1),
		fR = J.FootR + V(0.5, 0, 0.55), fL = J.FootL + V(-0.5, 0, -0.45),
		frR = V(0, -0.3, 0), frL = V(0, 0.3, 0),
	}),
	-- Kefla: şok / geri çəkilmə
	KeflaShock = makePose({
		pel = V(0, -0.22, 0.25), pelR = V(0.08, 0, 0),
		chest = V(0.18, 0, 0), head = V(0.1, 0, 0),
		uaR = V(0.65, 0, 0.45), laR = V(1.25, 0, -0.3),
		uaL = V(0.65, 0, -0.45), laL = V(1.25, 0, 0.3),
		fR = J.FootR + V(0.4, 0, -0.2), fL = J.FootL + V(-0.4, 0, 0.25),
		frR = V(0, -0.25, 0), frL = V(0, 0.25, 0),
	}),
}

-- Hissə və model köməkçiləri --------------------------------------------------
local function newPart(parent: Instance, props): BasePart
	local p = Instance.new(props.ClassName or "Part") :: BasePart
	props.ClassName = nil
	p.Anchored = true
	p.CanCollide = false
	p.CanQuery = false
	p.CanTouch = false
	p.CastShadow = false
	p.TopSurface = Enum.SurfaceType.Smooth
	p.BottomSurface = Enum.SurfaceType.Smooth
	p.Material = Enum.Material.Neon
	for k, v in pairs(props) do (p :: any)[k] = v end
	p.Parent = parent
	return p
end

-- Cutscene üçün təmiz fighter modeli: ForceField aura kürələri, RarityRing diskləri və default effektlər silinir
local STRIP_NAMES = {
	RarityRing = true, RarityGlow = true, Aura = true, AuraBall = true, AuraSphere = true,
	GodRing = true, GodRingOrb = true,
}
local function buildFighter(parent: Instance, id: string, d, cf: CFrame)
	local ok, m = pcall(FighterBuilder.Build, id, tonumber(d.level) or 60, cf, d.variant or "Normal", d.rank, d.zk, d.weapon, nil, d.trait)
	if not ok or not m then return nil end
	CollectionService:RemoveTag(m, "KFF_Fighter")
	for _, x in ipairs(m:GetDescendants()) do
		if x:IsA("BillboardGui") or x:IsA("Script") or x:IsA("LocalScript")
			or x:IsA("ParticleEmitter") or x:IsA("PointLight") or x:IsA("Highlight") then
			x:Destroy()
		elseif x:IsA("BasePart") then
			if x.Material == Enum.Material.ForceField or STRIP_NAMES[x.Name] or x.Name:sub(1, 7) == "GodRing" then
				x:Destroy()
			end
		end
	end
	m.Parent = parent
	local rig = { model = m, cap = Rig.Capture(m), extras = {}, looks = {}, head = nil :: BasePart?, irises = {} }
	local base = m:GetPivot()
	local known = rig.cap and rig.cap.known or {}
	for _, p in ipairs(m:GetDescendants()) do
		if p:IsA("BasePart") then
			if not known[p] then
				table.insert(rig.extras, { part = p, rel = base:ToObjectSpace(p.CFrame) })
			end
			if p.Transparency < 1 then
				table.insert(rig.looks, { part = p, color = p.Color, mat = p.Material, tr = p.Transparency })
			end
			if p.Name == "Head" then rig.head = p end
			if p.Name == "Iris" then table.insert(rig.irises, p) end
		end
	end
	return rig
end

local function poseRig(rig, pose, rootCF: CFrame)
	if not rig then return end
	local parts, cfs = {}, {}
	if rig.cap then
		rig.cap.base = rootCF
		local frames = Rig.Frames(rig.cap, Rig.Solve(pose))
		for i, p in ipairs(rig.cap.parts) do
			parts[#parts + 1] = p
			cfs[#cfs + 1] = frames[i]
		end
	end
	for _, e in ipairs(rig.extras) do
		parts[#parts + 1] = e.part
		cfs[#cfs + 1] = rootCF * e.rel
	end
	if #parts > 0 then
		workspace:BulkMoveTo(parts, cfs, Enum.BulkMoveMode.FireCFrameChanged)
	end
end

local function setRigVisible(rig, vis: boolean)
	if not rig then return end
	for _, l in ipairs(rig.looks) do
		l.part.Transparency = vis and l.tr or 1
	end
end

-- Gümüş Ultra Instinct afterimage (yayınma zamanı qısa siluet)
local function spawnAfterimage(parent: Instance, rig, dur: number)
	if not rig then return end
	local ghosts = {}
	for _, l in ipairs(rig.looks) do
		local src = l.part
		if src.Transparency < 0.9 and src.Size.Magnitude > 0.4 then
			local g = newPart(parent, {
				Size = src.Size * 0.98,
				CFrame = src.CFrame,
				Color = UI_SILVER,
				Transparency = 0.58,
			})
			table.insert(ghosts, g)
		end
	end
	for _, g in ipairs(ghosts) do
		tween(g, dur, { Transparency = 1, Color = UI_BLUE })
		task.delay(dur + 0.05, function() if g.Parent then g:Destroy() end end)
	end
end

-- Ziqzaq enerji şimşəyi
local function bolt(parent: Instance, a: Vector3, b: Vector3, color: Color3, w: number, life: number?)
	local pts = { a }
	local n = 5
	for i = 1, n - 1 do
		table.insert(pts, a:Lerp(b, i / n) + V(rnd(-1, 1), rnd(-1, 1), rnd(-1, 1)) * 0.75)
	end
	table.insert(pts, b)
	local d = life or rnd(0.06, 0.13)
	for i = 1, #pts - 1 do
		local p0, p1 = pts[i], pts[i + 1]
		local s = newPart(parent, {
			Size = V(w, w, math.max((p1 - p0).Magnitude, 0.1)),
			CFrame = CFrame.lookAt((p0 + p1) / 2, p1),
			Color = color,
		})
		task.delay(d, function() if s.Parent then s:Destroy() end end)
	end
end

-- Narıncı-ağ nəhəng partlayış alovu (1:45 qoşa partlayış və 2:15 əhatə partlayışı)
local function spawnFireball(parent: Instance, worldPos: Vector3, scale: number)
	local core = newPart(parent, {
		Shape = Enum.PartType.Ball,
		Size = V(3, 3, 3) * scale,
		Position = worldPos + V(0, 2 * scale, 0),
		Color = FIRE_CORE,
		Transparency = 0.05,
	})
	local outer = newPart(parent, {
		Shape = Enum.PartType.Ball,
		Size = V(5, 5, 5) * scale,
		Position = worldPos + V(0, 3 * scale, 0),
		Color = FIRE_ORANGE,
		Transparency = 0.2,
	})
	local plume = newPart(parent, {
		Shape = Enum.PartType.Cylinder,
		Size = V(6 * scale, 5 * scale, 5 * scale),
		CFrame = CFrame.new(worldPos + V(0, 4 * scale, 0)) * CFrame.Angles(0, 0, math.pi / 2),
		Color = FIRE_ORANGE,
		Transparency = 0.35,
	})
	local ring = newPart(parent, {
		Shape = Enum.PartType.Cylinder,
		Size = V(0.5, 4 * scale, 4 * scale),
		CFrame = CFrame.new(worldPos + V(0, 0.3, 0)) * CFrame.Angles(0, 0, math.pi / 2),
		Color = FIRE_CORE,
		Transparency = 0.1,
	})
	local smokeHost = newPart(parent, { Size = V(6, 6, 6) * scale, Position = worldPos + V(0, 5 * scale, 0), Transparency = 1 })
	local sm = Instance.new("ParticleEmitter")
	sm.Texture = "rbxasset://textures/particles/smoke_main.dds"
	sm.Color = ColorSequence.new({
		ColorSequenceKeypoint.new(0, FIRE_CORE),
		ColorSequenceKeypoint.new(0.35, FIRE_ORANGE),
		ColorSequenceKeypoint.new(1, RGB(42, 34, 42)),
	})
	sm.LightEmission = 0.55
	sm.Size = NumberSequence.new({ NumberSequenceKeypoint.new(0, 3.5 * scale), NumberSequenceKeypoint.new(1, 9 * scale) })
	sm.Transparency = NumberSequence.new({ NumberSequenceKeypoint.new(0, 0.15), NumberSequenceKeypoint.new(1, 1) })
	sm.Lifetime = NumberRange.new(1.2, 2.2)
	sm.Speed = NumberRange.new(8 * scale, 18 * scale)
	sm.SpreadAngle = Vector2.new(45, 45)
	sm.Acceleration = V(0, 10, 0)
	sm.Rate = 0
	sm.Parent = smokeHost
	sm:Emit(30)

	local fl = Instance.new("PointLight")
	fl.Color = FIRE_ORANGE
	fl.Range = 45 * scale
	fl.Brightness = 4.5
	fl.Shadows = false
	fl.Parent = outer

	tween(core, 0.45, { Size = V(16, 20, 16) * scale, Position = worldPos + V(0, 10 * scale, 0), Transparency = 0.4 })
	tween(outer, 0.7, { Size = V(22, 28, 22) * scale, Position = worldPos + V(0, 13 * scale, 0), Transparency = 0.65 })
	tween(plume, 0.9, { Size = V(38 * scale, 16 * scale, 16 * scale), CFrame = CFrame.new(worldPos + V(0, 19 * scale, 0)) * CFrame.Angles(0, 0, math.pi / 2), Transparency = 1 })
	tween(ring, 0.8, { Size = V(0.3, 38 * scale, 38 * scale), Transparency = 1 })
	tween(fl, 1.4, { Brightness = 0 })

	task.delay(0.55, function()
		if core.Parent then tween(core, 0.9, { Size = V(20, 26, 20) * scale, Transparency = 1 }) end
		if outer.Parent then tween(outer, 1.1, { Size = V(26, 34, 26) * scale, Transparency = 1 }) end
	end)
	task.delay(2.4, function()
		for _, p in ipairs({ core, outer, plume, ring, smokeHost }) do
			if p.Parent then p:Destroy() end
		end
	end)
end

-- Lokal Tournament of Power (Null Realm) arenası ------------------------------
local function buildStage(parent: Instance)
	local st = Instance.new("Folder")
	st.Name = "ToPStage"
	st.Parent = parent

	-- Əsas dairəvi daş arena döşəməsi
	newPart(st, {
		Shape = Enum.PartType.Cylinder,
		Size = V(6, 155, 155),
		CFrame = ORIGIN * CFrame.new(0, -3.0, 0) * CFrame.Angles(0, 0, math.pi / 2),
		Color = VOID_STONE,
		Material = Enum.Material.Marble,
	})
	-- Mərkəzi krater və yanmış döyüş izləri
	newPart(st, {
		Shape = Enum.PartType.Cylinder,
		Size = V(0.16, 58, 58),
		CFrame = ORIGIN * CFrame.new(0, 0.04, -4) * CFrame.Angles(0, 0, math.pi / 2),
		Color = VOID_STONE_D,
		Material = Enum.Material.Slate,
		Transparency = 0.25,
	})
	-- Uzaq Null Realm bənövşəyi halqa (üfüq dərinliyi)
	newPart(st, {
		Shape = Enum.PartType.Cylinder,
		Size = V(0.3, 158, 158),
		CFrame = ORIGIN * CFrame.new(0, -2.4, 0) * CFrame.Angles(0, 0, math.pi / 2),
		Color = RGB(130, 85, 225),
		Transparency = 0.55,
	})

	-- Pilləli qaya sütunu (düz qutu əvəzinə təbii qırıq qaya forması)
	local function jaggedSpire(pos: Vector3, baseW: number, height: number, tilt: Vector3, col: Color3?)
		local c = col or VOID_STONE_D
		newPart(st, {
			Size = V(baseW, height * 0.55, baseW * 0.92),
			CFrame = ORIGIN * CFrame.new(pos + V(0, height * 0.25, 0)) * CFrame.Angles(tilt.X, tilt.Y, tilt.Z),
			Color = c,
			Material = Enum.Material.Slate,
		})
		newPart(st, {
			Size = V(baseW * 0.72, height * 0.5, baseW * 0.68),
			CFrame = ORIGIN * CFrame.new(pos + V(tilt.Z * 2, height * 0.65, -tilt.X * 2)) * CFrame.Angles(tilt.X * 1.3, tilt.Y + 0.4, tilt.Z * 1.2),
			Color = c:Lerp(VOID_STONE, 0.2),
			Material = Enum.Material.Slate,
		})
		newPart(st, {
			ClassName = "WedgePart",
			Size = V(baseW * 0.55, height * 0.35, baseW * 0.55),
			CFrame = ORIGIN * CFrame.new(pos + V(tilt.Z * 3, height * 0.98, -tilt.X * 3)) * CFrame.Angles(tilt.X, tilt.Y + 0.8, tilt.Z),
			Color = c:Lerp(VOID_STONE, 0.35),
			Material = Enum.Material.Slate,
		})
	end

	-- Goku-nun arxa-yan tərəflərindəki iki ikonik qaya sütunu (geniş aralıq: kameranı bağlamır!)
	jaggedSpire(V(-17.5, 0, 22), 6.2, 23, V(0.1, 0.3, -0.14))
	jaggedSpire(V(17.5, 0, 22), 6.5, 25, V(-0.08, -0.35, 0.15))

	-- Ətraf qırıq sütunlar və qayalar
	local rng = Random.new(115)
	for i = 1, 16 do
		local a = (i / 16) * math.pi * 2 + rng:NextNumber(-0.12, 0.12)
		local r = rng:NextNumber(32, 62)
		local h = rng:NextNumber(7, 22)
		local w = rng:NextNumber(4.0, 7.2)
		jaggedSpire(V(math.cos(a) * r, 0, math.sin(a) * r), w, h,
			V(rng:NextNumber(-0.2, 0.2), a, rng:NextNumber(-0.2, 0.2)),
			i % 2 == 0 and VOID_STONE_D or RGB(105, 100, 128))
	end
	-- Yerdəki dağıntı daşları
	for i = 1, 22 do
		local x = rng:NextNumber(-38, 38)
		local z = rng:NextNumber(-42, 34)
		if math.abs(x) > 7 or (z < -34 or z > 24) then
			local s = rng:NextNumber(1.1, 2.6)
			newPart(st, {
				Size = V(s * 1.2, s * 0.65, s),
				CFrame = ORIGIN * CFrame.new(x, s * 0.3, z) * CFrame.Angles(rng:NextNumber(-0.35, 0.35), rng:NextNumber(0, 3), 0),
				Color = VOID_STONE_D,
				Material = Enum.Material.Slate,
			})
		end
	end
	-- Null Realm göy boşluğunda üzən uzaq qaya parçaları
	for i = 1, 24 do
		local a = rng:NextNumber(0, math.pi * 2)
		local r = rng:NextNumber(95, 195)
		local s = rng:NextNumber(6, 18)
		newPart(st, {
			Size = V(s, s * 0.65, s),
			CFrame = ORIGIN * CFrame.new(math.cos(a) * r, rng:NextNumber(-18, 72), math.sin(a) * r)
				* CFrame.Angles(rng:NextNumber(0, 3), rng:NextNumber(0, 3), 0),
			Color = RGB(48, 42, 72),
			Material = Enum.Material.Slate,
		})
	end
	return st
end

-- İşıq, atmosfer və Null Realm səması (sonda tam bərpa olunur) ----------------
local LIGHT_KEYS = {
	"ClockTime", "Brightness", "ExposureCompensation", "OutdoorAmbient", "Ambient",
	"ColorShift_Top", "ColorShift_Bottom", "EnvironmentDiffuseScale", "EnvironmentSpecularScale",
	"FogColor", "FogStart", "FogEnd",
}
local ATM_KEYS = { "Density", "Offset", "Color", "Decay", "Glare", "Haze" }

local function setupLighting()
	local saved = { light = {}, disabled = {}, oldSkies = {}, atmSaved = nil, ownAtm = false }
	for _, k in ipairs(LIGHT_KEYS) do
		local ok, v = pcall(function() return (Lighting :: any)[k] end)
		if ok then saved.light[k] = v end
	end
	for _, e in ipairs(Lighting:GetChildren()) do
		if (e:IsA("ColorCorrectionEffect") or e:IsA("BloomEffect") or e:IsA("SunRaysEffect") or e:IsA("DepthOfFieldEffect")) and e.Enabled then
			e.Enabled = false
			table.insert(saved.disabled, e)
		elseif e:IsA("Sky") then
			e.Parent = nil -- müvəqqəti gizlət (parlaq göy səma görünməsin)
			table.insert(saved.oldSkies, e)
		end
	end

	-- Qaranlıq kosmik Null Realm səması (ulduzlu bənövşəyi-qara boşluq)
	local voidSky = Instance.new("Sky")
	voidSky.Name = "KFF_NullRealmSky"
	voidSky.CelestialBodiesShown = false
	voidSky.StarCount = 3500
	voidSky.SkyboxBk = "rbxassetid://159454299"
	voidSky.SkyboxDn = "rbxassetid://159454296"
	voidSky.SkyboxFt = "rbxassetid://159454293"
	voidSky.SkyboxLf = "rbxassetid://159454286"
	voidSky.SkyboxRt = "rbxassetid://159454300"
	voidSky.SkyboxUp = "rbxassetid://159454288"
	voidSky.Parent = Lighting
	saved.voidSky = voidSky

	local atm = Lighting:FindFirstChildOfClass("Atmosphere")
	if atm then
		saved.atmSaved = {}
		for _, k in ipairs(ATM_KEYS) do saved.atmSaved[k] = (atm :: any)[k] end
	else
		atm = Instance.new("Atmosphere")
		atm.Name = "KFF_UICutsceneAtm"
		atm.Parent = Lighting
		saved.ownAtm = true
	end
	saved.atm = atm

	Lighting.ClockTime = 0
	Lighting.Brightness = 1.45
	Lighting.ExposureCompensation = 0.05
	Lighting.OutdoorAmbient = RGB(52, 44, 78)
	Lighting.Ambient = RGB(28, 24, 46)
	Lighting.ColorShift_Top = RGB(115, 90, 185)
	Lighting.ColorShift_Bottom = RGB(45, 32, 74)
	Lighting.EnvironmentDiffuseScale = 0.45
	Lighting.EnvironmentSpecularScale = 0.6
	Lighting.FogColor = RGB(24, 18, 44)
	Lighting.FogStart = 45
	Lighting.FogEnd = 340

	atm.Density = 0.36
	atm.Offset = 0.12
	atm.Color = RGB(68, 48, 118)
	atm.Decay = RGB(22, 16, 44)
	atm.Glare = 0.15
	atm.Haze = 2.4

	local cc = Instance.new("ColorCorrectionEffect")
	cc.Name = "KFF_UICutsceneCC"
	cc.Brightness = -0.02
	cc.Contrast = 0.16
	cc.Saturation = 0.04
	cc.TintColor = RGB(236, 234, 255)
	cc.Parent = Lighting

	-- Yüksək threshold (1.78): MUI Goku-nun üzü və saçı ağarıb yanmasın!
	local bloom = Instance.new("BloomEffect")
	bloom.Name = "KFF_UICutsceneBloom"
	bloom.Intensity = 0.55
	bloom.Size = 24
	bloom.Threshold = 1.78
	bloom.Parent = Lighting

	local dof = Instance.new("DepthOfFieldEffect")
	dof.Name = "KFF_UICutsceneDOF"
	dof.FarIntensity = 0.28
	dof.NearIntensity = 0.04
	dof.FocusDistance = 18
	dof.InFocusRadius = 15
	dof.Parent = Lighting

	saved.cc, saved.bloom, saved.dof = cc, bloom, dof
	return saved
end

local function restoreLighting(saved)
	if not saved then return end
	if saved.voidSky then saved.voidSky:Destroy() end
	for _, s in ipairs(saved.oldSkies or {}) do
		s.Parent = Lighting
	end
	if saved.cc then saved.cc:Destroy() end
	if saved.bloom then saved.bloom:Destroy() end
	if saved.dof then saved.dof:Destroy() end
	if saved.ownAtm and saved.atm then
		saved.atm:Destroy()
	elseif saved.atm and saved.atmSaved then
		for k, v in pairs(saved.atmSaved) do pcall(function() (saved.atm :: any)[k] = v end) end
	end
	for k, v in pairs(saved.light) do
		pcall(function() (Lighting :: any)[k] = v end)
	end
	for _, e in ipairs(saved.disabled) do
		if e.Parent then e.Enabled = true end
	end
end

-- UI qurulması ----------------------------------------------------------------
local function makeLabel(parent, text: string, size: UDim2, pos: UDim2, color: Color3?, z: number?)
	local l = Instance.new("TextLabel")
	l.BackgroundTransparency = 1
	l.Font = FONT
	l.TextScaled = true
	l.Text = text
	l.Size = size
	l.Position = pos
	l.TextColor3 = color or WHITE
	l.ZIndex = z or 5
	l.Parent = parent
	local st = Instance.new("UIStroke")
	st.Thickness = 2.4
	st.Color = BLACK
	st.Parent = l
	return l
end

local function buildGui(player: Player)
	local g = Instance.new("ScreenGui")
	g.Name = "EvolutionCutsceneUI"
	g.IgnoreGuiInset = true
	g.ResetOnSpawn = false
	g.DisplayOrder = 200
	g.ZIndexBehavior = Enum.ZIndexBehavior.Sibling
	g.Parent = player:WaitForChild("PlayerGui")

	local ui = { gui = g }
	local function bar(top: boolean)
		local f = Instance.new("Frame")
		f.BackgroundColor3 = BLACK
		f.BorderSizePixel = 0
		f.AnchorPoint = Vector2.new(0, top and 0 or 1)
		f.Position = UDim2.fromScale(0, top and 0 or 1)
		f.Size = UDim2.fromScale(1, 0)
		f.ZIndex = 4
		f.Parent = g
		return f
	end
	ui.barTop, ui.barBot = bar(true), bar(false)

	ui.tint = Instance.new("Frame")
	ui.tint.Size = UDim2.fromScale(1, 1)
	ui.tint.BorderSizePixel = 0
	ui.tint.BackgroundTransparency = 1
	ui.tint.ZIndex = 2
	ui.tint.Parent = g

	ui.flash = Instance.new("Frame")
	ui.flash.Size = UDim2.fromScale(1, 1)
	ui.flash.BorderSizePixel = 0
	ui.flash.BackgroundColor3 = WHITE
	ui.flash.BackgroundTransparency = 1
	ui.flash.ZIndex = 12
	ui.flash.Parent = g

	-- Anime speed-lines overlay (sürətli yayınma anlarında)
	local speedFrame = Instance.new("Frame")
	speedFrame.Size = UDim2.fromScale(1, 1)
	speedFrame.BackgroundTransparency = 1
	speedFrame.Visible = false
	speedFrame.ZIndex = 3
	speedFrame.Parent = g
	ui.speedFrame = speedFrame
	ui.speedLines = {}
	for i = 1, 16 do
		local ln = Instance.new("Frame")
		ln.BorderSizePixel = 0
		ln.BackgroundColor3 = i % 3 == 0 and UI_BLUE or WHITE
		ln.BackgroundTransparency = 0.62
		ln.Size = UDim2.new(rnd(0.18, 0.42), 0, 0, rnd(2, 3))
		ln.Position = UDim2.new(rnd(0, 0.8), 0, rnd(0.14, 0.86), 0)
		ln.Parent = speedFrame
		table.insert(ui.speedLines, { frame = ln, spd = rnd(2.4, 4.6) })
	end

	ui.title = makeLabel(g, "", UDim2.new(0.65, 0, 0.055, 0), UDim2.new(0.175, 0, 0.025, 0), UI_SILVER, 6)
	ui.title.TextTransparency = 1
	ui.title.UIStroke.Transparency = 1

	-- Altyazı (aşağı letterbox üzərində, yüksək kontrastlı ağ yazı)
	ui.subSpeaker = makeLabel(g, "", UDim2.new(0.5, 0, 0.032, 0), UDim2.new(0.25, 0, 0.892, 0), KEFLA_GREEN, 9)
	ui.subText = makeLabel(g, "", UDim2.new(0.84, 0, 0.048, 0), UDim2.new(0.08, 0, 0.928, 0), WHITE, 9)
	ui.subSpeaker.TextTransparency, ui.subSpeaker.UIStroke.Transparency = 1, 1
	ui.subText.TextTransparency, ui.subText.UIStroke.Transparency = 1, 1

	-- Evolution Complete ad kartı
	local card = Instance.new("Frame")
	card.BackgroundTransparency = 1
	card.AnchorPoint = Vector2.new(0.5, 1)
	card.Position = UDim2.fromScale(0.5, 0.86)
	card.Size = UDim2.fromScale(0.74, 0.27)
	card.ZIndex = 8
	card.Visible = false
	card.Parent = g
	ui.card = card
	ui.cardScale = Instance.new("UIScale")
	ui.cardScale.Parent = card
	ui.cardTop = makeLabel(card, "✦ EVOLUTION COMPLETE ✦", UDim2.fromScale(1, 0.16), UDim2.fromScale(0, 0), UI_SILVER, 8)
	ui.cardFrom = makeLabel(card, "", UDim2.fromScale(1, 0.14), UDim2.fromScale(0, 0.18), RGB(195, 205, 230), 8)
	ui.cardName = makeLabel(card, "", UDim2.fromScale(1, 0.36), UDim2.fromScale(0, 0.33), WHITE, 8)
	ui.cardGrad = Instance.new("UIGradient")
	ui.cardGrad.Parent = ui.cardName
	ui.cardInfo = makeLabel(card, "", UDim2.fromScale(1, 0.15), UDim2.fromScale(0, 0.72), WHITE, 8)
	ui.cardNew = makeLabel(card, "★ NEW IN INDEX ★", UDim2.fromScale(0.4, 0.12), UDim2.fromScale(0.3, 0.89), RGB(120, 255, 160), 8)
	ui.cardNew.Visible = false

	-- SKIP düyməsi
	ui.skip = Instance.new("TextButton")
	ui.skip.AnchorPoint = Vector2.new(1, 1)
	ui.skip.Position = UDim2.new(1, -24, 1, -24)
	ui.skip.Size = UDim2.fromOffset(120, 40)
	ui.skip.BackgroundColor3 = RGB(24, 28, 48)
	ui.skip.BackgroundTransparency = 0.25
	ui.skip.Font = FONT
	ui.skip.TextScaled = true
	ui.skip.Text = "SKIP ⏭"
	ui.skip.TextColor3 = WHITE
	ui.skip.ZIndex = 20
	ui.skip.Visible = false
	ui.skip.Parent = g
	local c = Instance.new("UICorner"); c.CornerRadius = UDim.new(0, 10); c.Parent = ui.skip
	local s = Instance.new("UIStroke"); s.Color = UI_SILVER; s.Thickness = 2; s.ApplyStrokeMode = Enum.ApplyStrokeMode.Border; s.Parent = ui.skip
	local pad = Instance.new("UIPadding"); pad.PaddingTop = UDim.new(0, 6); pad.PaddingBottom = UDim.new(0, 6); pad.Parent = ui.skip

	return ui
end

local function setSubtitle(ui, speaker: string, text: string, color: Color3?)
	if text == "" then
		tween(ui.subSpeaker, 0.18, { TextTransparency = 1 })
		tween(ui.subSpeaker.UIStroke, 0.18, { Transparency = 1 })
		tween(ui.subText, 0.18, { TextTransparency = 1 })
		tween(ui.subText.UIStroke, 0.18, { Transparency = 1 })
		return
	end
	ui.subSpeaker.Text = speaker
	ui.subSpeaker.TextColor3 = color or KEFLA_GREEN
	ui.subText.Text = text
	ui.subText.TextColor3 = WHITE
	ui.subSpeaker.TextTransparency, ui.subSpeaker.UIStroke.Transparency = 0, 0
	ui.subText.TextTransparency, ui.subText.UIStroke.Transparency = 0, 0
end

local function showTitle(ui, text: string, color: Color3?)
	ui.title.Text = text
	if color then ui.title.TextColor3 = color end
	if text == "" then
		tween(ui.title, 0.3, { TextTransparency = 1 })
		tween(ui.title.UIStroke, 0.3, { Transparency = 1 })
		return
	end
	ui.title.TextTransparency, ui.title.UIStroke.Transparency = 1, 1
	tween(ui.title, 0.35, { TextTransparency = 0 })
	tween(ui.title.UIStroke, 0.35, { Transparency = 0 })
end

local function fighterName(id: string, variant: string?): string
	local ok, name = pcall(Config.DisplayName, id, variant)
	local f = Config.FighterById[id]
	return (ok and name) or (f and f.name) or tostring(id)
end

-- Əsas kinematika -------------------------------------------------------------
function M.Play(d)
	local player = Players.LocalPlayer
	local fromDef = Config.FighterById[d.from]
	local toDef = Config.FighterById[d.to]
	if not fromDef or not toDef then return end

	local char = player.Character
	local hum = char and char:FindFirstChildOfClass("Humanoid")
	local hrp = char and char:FindFirstChild("HumanoidRootPart") :: BasePart?
	local cam = workspace.CurrentCamera

	-- UI Goku-nun məşhur Ultra Instinct temasını (ui2) əvvəlcədən yüklə ki, 2.5s (video 1:39) anında gecikməsiz başlasın
	task.spawn(function()
		local uiDef = GameAudio.Lib.Music.ui2
		local id = (GameAudio.Lib.UltraInstinct.id > 0) and GameAudio.Lib.UltraInstinct.id or (uiDef and uiDef.id)
		if id then
			local pre = Instance.new("AudioPlayer")
			pre.Asset = "rbxassetid://" .. id
			pcall(ContentProvider.PreloadAsync, ContentProvider, { pre })
			pre:Destroy()
		end
	end)

	local fx = Instance.new("Folder")
	fx.Name = "EvoCutsceneFX"
	fx.Parent = workspace

	local ui = buildGui(player)
	local lightSaved = setupLighting()

	-- Digər UI-ləri gizlət
	local hiddenGuis = {}
	local function hideGuis()
		for _, g in ipairs(player.PlayerGui:GetChildren()) do
			if g:IsA("ScreenGui") and g ~= ui.gui and g.Enabled then
				g.Enabled = false
				if not table.find(hiddenGuis, g) then table.insert(hiddenGuis, g) end
			end
		end
	end
	hideGuis()
	local coreTypes = { Enum.CoreGuiType.PlayerList, Enum.CoreGuiType.Backpack, Enum.CoreGuiType.Health, Enum.CoreGuiType.EmotesMenu }
	local coreWas = {}
	for _, ct in ipairs(coreTypes) do
		local ok, en = pcall(StarterGui.GetCoreGuiEnabled, StarterGui, ct)
		coreWas[ct] = ok and en
		pcall(StarterGui.SetCoreGuiEnabled, StarterGui, ct, false)
	end
	local oldFov = cam.FieldOfView
	local hrpWasAnchored = hrp and hrp.Anchored
	if hrp then hrp.Anchored = true end
	cam.CameraType = Enum.CameraType.Scriptable

	local function hideBodies(mod: number)
		for _, root in ipairs({ char or false, workspace:FindFirstChild("FollowSquad_Local") or false }) do
			for _, p in ipairs(root and root:GetDescendants() or {}) do
				if p:IsA("BasePart") or p:IsA("Decal") then p.LocalTransparencyModifier = mod end
			end
		end
	end

	-- Səhnə və xarakter modelləri
	-- Başlanğıcda Goku BASIC (qara saçlı UnitSeventeen) formasındadır, 22.0s-də Mastered UI (OzarPrime) formasına keçir!
	buildStage(fx)
	local gokuBaseCF = ORIGIN * CFrame.new(GOKU_POS) -- -Z-ə (Kefla-ya) baxır
	local keflaBaseCF = ORIGIN * CFrame.new(KEFLA_POS) * CFrame.Angles(0, math.pi, 0) -- +Z-ə (Goku-ya) baxır

	local fromRig = buildFighter(fx, "UnitSeventeen", { level = d.level or 60, variant = "Normal" }, gokuBaseCF)
	local toRig = buildFighter(fx, d.to, d, gokuBaseCF)
	local keflaRig = buildFighter(fx, "JornTitan", { level = 60, variant = "Normal" }, keflaBaseCF)
	local sc = fromRig and fromRig.model:GetScale() or 1
	if toRig then
		setRigVisible(toRig, false)
		for _, ir in ipairs(toRig.irises) do
			ir.Color = UI_SILVER
			ir.Material = Enum.Material.Neon
		end
	end

	-- Goku-ya incə gümüş UI kontur Highlight-ı
	local gokuHL = Instance.new("Highlight")
	gokuHL.FillTransparency = 1
	gokuHL.OutlineColor = UI_SILVER
	gokuHL.OutlineTransparency = 0.25
	gokuHL.DepthMode = Enum.HighlightDepthMode.Occluded
	if fromRig then gokuHL.Parent = fromRig.model end

	-- Kefla-nın yaşıl SSJ2 kontur Highlight-ı
	local keflaHL = Instance.new("Highlight")
	keflaHL.FillTransparency = 1
	keflaHL.OutlineColor = KEFLA_GREEN
	keflaHL.OutlineTransparency = 0.22
	keflaHL.DepthMode = Enum.HighlightDepthMode.Occluded
	if keflaRig then keflaHL.Parent = keflaRig.model end

	-- Aura və işıq daşıyıcıları
	local gokuEmit = newPart(fx, { Size = V(3.0, 0.3, 3.0) * sc, CFrame = gokuBaseCF * CFrame.new(0, 0.3, 0), Transparency = 1 })
	local uiFlames = Instance.new("ParticleEmitter")
	uiFlames.Texture = "rbxasset://textures/particles/fire_main.dds"
	uiFlames.Color = ColorSequence.new({
		ColorSequenceKeypoint.new(0, UI_BLUE),
		ColorSequenceKeypoint.new(0.55, UI_SILVER),
		ColorSequenceKeypoint.new(1, WHITE),
	})
	uiFlames.LightEmission = 1
	uiFlames.Squash = NumberSequence.new(1.5)
	uiFlames.Size = NumberSequence.new({ NumberSequenceKeypoint.new(0, 1.5 * sc), NumberSequenceKeypoint.new(0.6, 1.15 * sc), NumberSequenceKeypoint.new(1, 0.2) })
	uiFlames.Transparency = NumberSequence.new({ NumberSequenceKeypoint.new(0, 0.38), NumberSequenceKeypoint.new(0.7, 0.7), NumberSequenceKeypoint.new(1, 1) })
	uiFlames.Lifetime = NumberRange.new(0.55, 1.0)
	uiFlames.Speed = NumberRange.new(9, 16)
	uiFlames.SpreadAngle = Vector2.new(12, 12)
	uiFlames.Acceleration = V(0, 8, 0)
	uiFlames.Rate = 0
	uiFlames.EmissionDirection = Enum.NormalId.Top
	uiFlames.Parent = gokuEmit

	-- Yuxarı qalxan ağ "heat" zərrəcikləri
	local uiHeat = Instance.new("ParticleEmitter")
	uiHeat.Texture = "rbxasset://textures/particles/sparkles_main.dds"
	uiHeat.Color = ColorSequence.new(WHITE, UI_SILVER)
	uiHeat.LightEmission = 1
	uiHeat.Size = NumberSequence.new({ NumberSequenceKeypoint.new(0, 0.36 * sc), NumberSequenceKeypoint.new(1, 0) })
	uiHeat.Transparency = NumberSequence.new({ NumberSequenceKeypoint.new(0, 0.12), NumberSequenceKeypoint.new(1, 1) })
	uiHeat.Lifetime = NumberRange.new(1.0, 1.8)
	uiHeat.Speed = NumberRange.new(3.5, 8.5)
	uiHeat.SpreadAngle = Vector2.new(22, 22)
	uiHeat.Acceleration = V(0, 3, 0)
	uiHeat.Rate = 8
	uiHeat.EmissionDirection = Enum.NormalId.Top
	uiHeat.Parent = gokuEmit

	-- Gümüş buxar / istilik dalğası
	local uiSteam = Instance.new("ParticleEmitter")
	uiSteam.Texture = "rbxasset://textures/particles/smoke_main.dds"
	uiSteam.Color = ColorSequence.new(UI_SILVER, UI_BLUE)
	uiSteam.LightEmission = 0.65
	uiSteam.Size = NumberSequence.new(1.0 * sc, 2.6 * sc)
	uiSteam.Transparency = NumberSequence.new({ NumberSequenceKeypoint.new(0, 1), NumberSequenceKeypoint.new(0.3, 0.75), NumberSequenceKeypoint.new(1, 1) })
	uiSteam.Lifetime = NumberRange.new(1.1, 1.8)
	uiSteam.Speed = NumberRange.new(2.5, 5.5)
	uiSteam.SpreadAngle = Vector2.new(18, 18)
	uiSteam.Rate = 0
	uiSteam.EmissionDirection = Enum.NormalId.Top
	uiSteam.Parent = gokuEmit

	local gokuLight = Instance.new("PointLight")
	gokuLight.Color = UI_SILVER
	gokuLight.Range = 20
	gokuLight.Brightness = 0.7
	gokuLight.Shadows = false
	gokuLight.Parent = gokuEmit

	-- 2:17 profil kadrı üçün soldan gələn isti narıncı partlayış işığı
	local glarePart = newPart(fx, { Size = V(1, 1, 1), CFrame = gokuBaseCF * CFrame.new(-7, 4.5 * sc, -2), Transparency = 1 })
	local glareLight = Instance.new("PointLight")
	glareLight.Color = FIRE_ORANGE
	glareLight.Range = 28
	glareLight.Brightness = 0
	glareLight.Shadows = false
	glareLight.Parent = glarePart

	-- Kefla aurası
	local keflaEmit = newPart(fx, { Size = V(3, 0.3, 3) * sc, CFrame = keflaBaseCF * CFrame.new(0, 0.3, 0), Transparency = 1 })
	local keflaFlames = Instance.new("ParticleEmitter")
	keflaFlames.Texture = "rbxasset://textures/particles/fire_main.dds"
	keflaFlames.Color = ColorSequence.new(KEFLA_GREEN, GOLD)
	keflaFlames.LightEmission = 1
	keflaFlames.Squash = NumberSequence.new(1.2)
	keflaFlames.Size = NumberSequence.new({ NumberSequenceKeypoint.new(0, 1.35 * sc), NumberSequenceKeypoint.new(1, 0.2) })
	keflaFlames.Transparency = NumberSequence.new({ NumberSequenceKeypoint.new(0, 0.32), NumberSequenceKeypoint.new(1, 1) })
	keflaFlames.Lifetime = NumberRange.new(0.45, 0.85)
	keflaFlames.Speed = NumberRange.new(8, 15)
	keflaFlames.SpreadAngle = Vector2.new(16, 16)
	keflaFlames.Rate = 45
	keflaFlames.EmissionDirection = Enum.NormalId.Top
	keflaFlames.Parent = keflaEmit

	local keflaLight = Instance.new("PointLight")
	keflaLight.Color = KEFLA_GREEN
	keflaLight.Range = 20
	keflaLight.Brightness = 1.1
	keflaLight.Shadows = false
	keflaLight.Parent = keflaEmit

	-- 6 firuzəyi-yaşıl Ki kürəsi (hər iki yaylım üçün)
	local orbs = {}
	for i = 1, 6 do
		local outer = newPart(fx, { Shape = Enum.PartType.Ball, Size = V(2.4, 2.4, 2.4), Color = TEAL, Transparency = 1 })
		local core = newPart(fx, { Shape = Enum.PartType.Ball, Size = V(1.3, 1.3, 1.3), Color = WHITE, Transparency = 1 })
		local a0 = Instance.new("Attachment"); a0.Position = V(0, 0.7, 0); a0.Parent = outer
		local a1 = Instance.new("Attachment"); a1.Position = V(0, -0.7, 0); a1.Parent = outer
		local tr = Instance.new("Trail")
		tr.Attachment0, tr.Attachment1 = a0, a1
		tr.Color = ColorSequence.new(WHITE, TEAL)
		tr.LightEmission = 1
		tr.Lifetime = 0.28
		tr.Transparency = NumberSequence.new({ NumberSequenceKeypoint.new(0, 0.15), NumberSequenceKeypoint.new(1, 1) })
		tr.Enabled = false
		tr.Parent = outer
		local pl = Instance.new("PointLight")
		pl.Color = TEAL
		pl.Range = 14
		pl.Brightness = 0
		pl.Shadows = false
		pl.Parent = outer
		orbs[i] = { outer = outer, core = core, trail = tr, light = pl }
	end

	-- UI oyanışında havaya qalxan xırda daşlar
	local pebbles = {}
	for i = 1, 14 do
		local s = rnd(0.35, 0.85)
		local p = newPart(fx, {
			Size = V(s, s * 0.7, s),
			Color = VOID_STONE_D,
			Material = Enum.Material.Slate,
			CFrame = gokuBaseCF * CFrame.new(0, -4, 0),
		})
		table.insert(pebbles, {
			part = p, a = rnd(0, math.pi * 2), r = rnd(4, 11) * sc,
			h = rnd(1.5, 8.5) * sc, spd = rnd(0.35, 0.9) * (i % 2 == 0 and 1 or -1),
		})
	end

	-- Audio: 0-2.5s (1:32-1:38) gərgin səssizlik + külək; 2.5s-də (1:39) Ultra Instinct teması (ui2) başlayır!
	local score = GameAudio.scene("Evolution")
	score.keep = 15 -- cutscene bitəndən sonra 15 saniyə də UI tema davam edir
	score:bind(fx)
	score:loop("wind", { vol = 0.45, fade = 0.6, key = "arenaWind" })

	local skip = false
	ui.skip.Activated:Connect(function() skip = true end)

	local fired = {}
	local function once(name: string, cond: boolean): boolean
		if cond and not fired[name] then
			fired[name] = true
			return true
		end
		return false
	end

	local awakened = false
	local shakeAmp = 0

	-- 6 kürənin Kefla ətrafındakı başlanğıc yerləri (3 sol, 3 sağ, ovuclarına yaxın)
	local SUMMON_OFF = {
		V(-3.4, 2.8, -0.8), V(-4.8, 4.6, -0.5), V(-3.2, 6.2, -0.6),
		V(3.4, 2.8, -0.8),  V(4.8, 4.6, -0.5),  V(3.2, 6.2, -0.6),
	}

	-- Hər kadr yeniləmə ---------------------------------------------------------
	local function update(t: number, dt: number)
		-- One-shot hadisələr & video-əsaslı SFX zamanlaması
		if once("intro", true) then
			tween(ui.barTop, 0.55, { Size = UDim2.fromScale(1, 0.115) })
			tween(ui.barBot, 0.55, { Size = UDim2.fromScale(1, 0.115) })
			setSubtitle(ui, "KEFLA", "\"Bring it on! Have a taste of my power!\"", KEFLA_GREEN)
			score:sfx("powerUp", { vol = 0.85 })
		end
		if once("skipBtn", t >= 1.0) then ui.skip.Visible = true end
		-- 6 kürənin ardıcıl enerji yığım səsləri
		if once("v1_orb1", t >= 0.65) then score:sfx("kiShot", { pitch = 0.95 }) score:sfx("zap", { vol = 0.8 }) end
		if once("v1_orb2", t >= 0.95) then score:sfx("kiShot", { pitch = 1.08 }) end
		if once("v1_orb3", t >= 1.25) then score:sfx("kiShot", { pitch = 1.2 }) score:sfx("crackle", { vol = 0.7 }) end
		-- İlk yaylım atəşi + 2.5s (video 1:39) Ultra Instinct tema musiqisi (ui2) başlayır!
		if once("v1_fire", t >= 2.2) then
			setSubtitle(ui, "", "")
			score:sfx("kiBlast", { vol = 0.95 })
			score:sfx("sonicBoom", { vol = 0.8 })
			score:sfx("fireWhoosh", { vol = 0.75 })
		end
		if once("ui_theme_start", t >= 2.5) then
			local uiKey = (GameAudio.Lib.UltraInstinct.id > 0) and "ui" or "ui2"
			local uiDef = GameAudio.Lib.Music[uiKey]
			local startAt = (GameAudio.Lib.UltraInstinct.id > 0) and GameAudio.Lib.UltraInstinct.hook or (uiDef and uiDef.hook or 61)
			score:music(uiKey, { start = startAt, fade = 0.25, mult = 1.0 })
		end
		-- UI yayınma səsləri (kəskin whoosh + UI shimmer)
		if once("v1_d1", t >= 2.85) then
			score:sfx("whoosh", { pitch = 1.15 })
			score:sfx("teleport", { vol = 0.55, pitch = 1.35 })
			spawnAfterimage(fx, fromRig, 0.35)
		end
		if once("v1_d2", t >= 3.65) then
			score:sfx("dash", { pitch = 1.1 })
			score:sfx("teleport", { vol = 0.55, pitch = 1.4 })
			spawnAfterimage(fx, fromRig, 0.35)
		end
		if once("v1_d3", t >= 4.45) then
			score:sfx("whoosh", { pitch = 1.2 })
			score:sfx("teleport", { vol = 0.6, pitch = 1.45 })
			spawnAfterimage(fx, fromRig, 0.35)
		end
		-- 1:45 Qoşa partlayış: Goku-nun sol və sağında simmetrik nəhəng alovlar
		if once("twin_boom", t >= 5.45) then
			spawnFireball(fx, (ORIGIN * CFrame.new(-16, 0, 18)).Position, 1.15)
			spawnFireball(fx, (ORIGIN * CFrame.new(16, 0, 18)).Position, 1.15)
			score:sfx("cosmicBoom", { vol = 1.0 })
			score:sfx("explosion", { vol = 0.95, pitch = 0.9 })
			score:sfx("bass", { vol = 0.85 })
			score:sfx("debris", { vol = 0.85 })
			ui.tint.BackgroundColor3 = FIRE_ORANGE
			ui.tint.BackgroundTransparency = 0.64
			tween(ui.tint, 0.7, { BackgroundTransparency = 1 })
			shakeAmp = 1.3
		end
		if once("twin_boom2", t >= 5.7) then
			score:sfx("explosion", { vol = 0.8, pitch = 1.05 })
			score:sfx("groundCrack", { vol = 0.75 })
		end
		-- 1:52 Standoff
		if once("fluke", t >= 8.2) then
			setSubtitle(ui, "KEFLA", "\"It's a fluke... It has to be a fluke!\"", KEFLA_GREEN)
		end
		-- 1:57 Kefla-nın qəzəbi + 2-ci yaylım
		if once("v2_rage", t >= 10.4) then
			setSubtitle(ui, "KEFLA", "\"A fluke won't happen twice! I'll blow you away for sure!\"", KEFLA_GREEN)
			score:sfx("scream", { vol = 0.85 })
			score:sfx("powerUp", { vol = 0.95 })
			score:sfx("lightning", { vol = 0.75 })
			keflaFlames.Rate = 85
		end
		if once("v2_orb1", t >= 11.25) then score:sfx("zap", { vol = 0.9 }) score:sfx("kiShot", { pitch = 1.0 }) end
		if once("v2_orb2", t >= 11.65) then score:sfx("kiShot", { pitch = 1.15 }) score:sfx("lightning", { vol = 0.65 }) end
		if once("v2_fire", t >= 12.9) then
			setSubtitle(ui, "", "")
			score:sfx("kiBlast", { vol = 1.0 })
			score:sfx("sonicBoom", { vol = 0.9 })
			score:sfx("fireWhoosh", { vol = 0.8 })
		end
		if once("v2_d1", t >= 13.5) then
			score:sfx("whoosh", { pitch = 1.18 })
			score:sfx("teleport", { vol = 0.6, pitch = 1.38 })
			spawnAfterimage(fx, fromRig, 0.32)
		end
		if once("v2_d2", t >= 14.2) then
			score:sfx("dash", { pitch = 1.15 })
			score:sfx("teleport", { vol = 0.6, pitch = 1.45 })
			spawnAfterimage(fx, fromRig, 0.32)
		end
		-- 2:12 6 kürə Goku-nu əhatə edəndə enerji vızıltısı
		if once("v2_surround", t >= 15.0) then
			score:loop("throb", { vol = 0.85, fade = 0.3, pitch = 1.1, key = "orbHum" })
		end
		-- 2:15 Əhatə partlayışı
		if once("v2_boom", t >= 16.45) then
			score:fade("orbHum", 0, 0.15)
			for k = 1, 6 do
				local a = -math.pi * 0.85 + (k - 1) / 5 * (math.pi * 1.7)
				local p = (ORIGIN * CFrame.new(GOKU_POS + V(math.sin(a) * 14, 0, math.cos(a) * 12 + 4))).Position
				spawnFireball(fx, p, 0.9)
			end
			score:sfx("cosmicBoom", { vol = 1.0 })
			score:sfx("explosion", { vol = 1.0, pitch = 0.88 })
			score:sfx("bass", { vol = 0.95 })
			score:sfx("groundCrack", { vol = 0.9 })
			score:sfx("rockCrack", { vol = 0.8 })
			ui.tint.BackgroundColor3 = FIRE_ORANGE
			ui.tint.BackgroundTransparency = 0.54
			tween(ui.tint, 0.9, { BackgroundTransparency = 1 })
			shakeAmp = 1.55
		end
		if once("v2_boom2", t >= 16.75) then
			score:sfx("debris", { vol = 0.9 })
			score:sfx("fireWhoosh", { vol = 0.85 })
		end
		-- 2:17 Profil narıncı parıltı
		if once("glare_profile", t >= 17.7) then
			tween(glareLight, 0.35, { Brightness = 3.8 })
			tween(lightSaved.cc, 0.4, { TintColor = RGB(255, 224, 198), Contrast = 0.22 })
		end
		-- 2:20 Kefla şok
		if once("kefla_shock", t >= 19.2) then
			tween(glareLight, 0.25, { Brightness = 0 })
			tween(lightSaved.cc, 0.3, { TintColor = RGB(228, 234, 255), Contrast = 0.18 })
			setSubtitle(ui, "KEFLA", "\"What?! That's impossible!!\"", KEFLA_GREEN)
			score:sfx("gong", { vol = 0.55, pitch = 1.3 })
			keflaFlames.Rate = 25
		end
		-- 2:22 Qısa gərginlik və ürək döyüntüsü (UI teması azca enib 22.0s-də yenidən pikə qalxır)
		if once("pre_awaken", t >= 20.5) then
			setSubtitle(ui, "", "")
			score:fade("arenaWind", 0, 0.4)
			GameAudio.setMusicVolume(0.42, 0.35)
			tween(lightSaved.cc, 0.9, { Saturation = -0.5, Contrast = 0.22, TintColor = UI_SILVER })
			uiSteam.Rate = 22
			uiHeat.Rate = 32
			score:sfx("heartbeat", { vol = 1.0 })
			score:sfx("riser", { vol = 0.75, at = 1.6 }) -- 1.5s sonra 22.0s-də pikə çatır!
		end
		if once("heartbeat2", t >= 21.3) then
			score:sfx("heartbeat", { vol = 1.0, pitch = 1.12 })
		end
		-- 22.0s ULTRA INSTINCT OYANISHI! Gümüş gözlər açılır + OzarPrime + UI Tema musiqisi TAM SƏSDƏ!
		if once("awaken", t >= T_AWAKEN) then
			awakened = true
			GameAudio.setMusicVolume(1.25, 0.08) -- UI tema musiqisi düz pik anında tam güclə vurur!
			score:sfx("transform", { vol = 1.0 })
			score:sfx("bass", { vol = 1.0 })
			score:sfx("sonicBoom", { vol = 0.95 })
			score:sfx("powerUp", { vol = 0.9 })
			score:loop("rumble", { vol = 0.32, fade = 0.4, pitch = 0.75, key = "uiAuraHum" })

			ui.flash.BackgroundColor3 = UI_SILVER
			ui.flash.BackgroundTransparency = 0.12
			tween(ui.flash, 1.0, { BackgroundTransparency = 1 })
			tween(lightSaved.cc, 1.1, { Saturation = 0.06, Contrast = 0.18, Brightness = 0.0, TintColor = RGB(232, 240, 255) })
			tween(lightSaved.bloom, 0.8, { Intensity = 0.65, Threshold = 1.75 })

			if fromRig then setRigVisible(fromRig, false) end
			if toRig then
				setRigVisible(toRig, true)
				gokuHL.Parent = toRig.model
				gokuHL.OutlineTransparency = 0.15
				gokuHL.FillTransparency = 1
			end

			uiFlames.Rate = 75
			uiHeat.Rate = 65
			uiSteam.Rate = 18
			uiFlames:Emit(48)
			uiHeat:Emit(65)
			tween(gokuLight, 0.5, { Brightness = 1.6, Range = 28, Color = UI_BLUE })

			-- Gümüş-mavi şok dalğaları
			local w1 = newPart(fx, {
				Shape = Enum.PartType.Cylinder,
				Size = V(0.35, 3, 3),
				CFrame = gokuBaseCF * CFrame.new(0, 0.2, 0) * CFrame.Angles(0, 0, math.pi / 2),
				Color = WHITE,
				Transparency = 0.08,
			})
			tween(w1, 0.95, { Size = V(0.35, 68 * sc, 68 * sc), Transparency = 1 })
			local w2 = newPart(fx, {
				Shape = Enum.PartType.Cylinder,
				Size = V(0.45, 3, 3),
				CFrame = gokuBaseCF * CFrame.new(0, 3.2 * sc, 0) * CFrame.Angles(0.3, 0, math.pi / 2),
				Color = UI_BLUE,
				Transparency = 0.12,
			})
			tween(w2, 1.15, { Size = V(0.45, 52 * sc, 52 * sc), Transparency = 1 })
			local dome = newPart(fx, {
				Shape = Enum.PartType.Ball,
				Size = V(4, 4, 4) * sc,
				CFrame = gokuBaseCF * CFrame.new(0, 3.2 * sc, 0),
				Color = UI_SILVER,
				Transparency = 0.2,
			})
			tween(dome, 0.75, { Size = V(28, 28, 28) * sc, Transparency = 1 })
			task.delay(1.3, function()
				for _, p in ipairs({ w1, w2, dome }) do if p.Parent then p:Destroy() end end
			end)

			showTitle(ui, "ULTRA INSTINCT", UI_SILVER)
			shakeAmp = 0.85
		end
		-- 27.6s Evolution Complete Ad Kartı
		if once("card", t >= T_CARD) then
			local toRarity = (Config.RarityById[toDef.rarity] and Config.RarityById[toDef.rarity].color) or UI_SILVER
			ui.cardFrom.Text = fighterName(d.from, d.variant) .. "  ➜"
			ui.cardName.Text = fighterName(d.to, d.variant):upper()
			ui.cardGrad.Color = ColorSequence.new({
				ColorSequenceKeypoint.new(0, UI_BLUE),
				ColorSequenceKeypoint.new(0.5, WHITE),
				ColorSequenceKeypoint.new(1, UI_SILVER),
			})
			ui.cardInfo.Text = "⬥ " .. tostring(toDef.rarity):upper() .. " ⬥   ⚔️ POWER x" .. tostring(EvolutionConfig.PowerBonus)
				.. "   💰 Ki x" .. tostring(EvolutionConfig.KiGrowth)
			ui.cardInfo.TextColor3 = toRarity
			ui.cardNew.Visible = d.isNew == true
			ui.card.Visible = true
			ui.cardScale.Scale = 0.55
			tween(ui.cardScale, 0.5, { Scale = 1 }, Enum.EasingStyle.Back)
			score:sfx("sparkle")
			showTitle(ui, "")
		end
		-- 30.2s Outro
		if once("outro", t >= T_END - 0.8) then
			score:fade("uiAuraHum", 0, 0.6)
			tween(ui.barTop, 0.7, { Size = UDim2.fromScale(1, 0) })
			tween(ui.barBot, 0.7, { Size = UDim2.fromScale(1, 0) })
			for _, l in ipairs({ ui.cardTop, ui.cardFrom, ui.cardName, ui.cardInfo, ui.cardNew }) do
				tween(l, 0.6, { TextTransparency = 1 })
				tween(l.UIStroke, 0.6, { Transparency = 1 })
			end
		end

		-- Speed lines (yayınma anlarında aktiv)
		local speedOn = (t >= 2.5 and t <= 5.2) or (t >= 13.0 and t <= 14.8)
		ui.speedFrame.Visible = speedOn
		if speedOn then
			for _, ln in ipairs(ui.speedLines) do
				local x = (ln.frame.Position.X.Scale - ln.spd * dt) % 1.25
				ln.frame.Position = UDim2.new(x - 0.25, 0, ln.frame.Position.Y.Scale, 0)
			end
		end

		-- Kefla pozası
		local kPose = POSE.KeflaWide
		if t < 2.15 then
			kPose = lerpPose(POSE.KeflaWide, POSE.KeflaSummon, smooth(seg(t, 0.4, 1.35)))
		elseif t < 3.4 then
			kPose = lerpPose(POSE.KeflaSummon, POSE.KeflaFire, smooth(seg(t, 2.15, 2.55)))
		elseif t < 10.4 then
			kPose = lerpPose(POSE.KeflaFire, POSE.KeflaWide, smooth(seg(t, 3.4, 4.4)))
		elseif t < 12.8 then
			kPose = lerpPose(POSE.KeflaWide, POSE.KeflaSummon, smooth(seg(t, 10.6, 11.7)))
		elseif t < 14.2 then
			kPose = lerpPose(POSE.KeflaSummon, POSE.KeflaFire, smooth(seg(t, 12.8, 13.2)))
		elseif t < 19.0 then
			kPose = lerpPose(POSE.KeflaFire, POSE.KeflaWide, smooth(seg(t, 14.2, 15.2)))
		else
			kPose = lerpPose(POSE.KeflaWide, POSE.KeflaShock, smooth(seg(t, 19.2, 19.7)))
		end
		local kBreath = math.sin(t * 3.8) * 0.04
		kPose = table.clone(kPose)
		kPose.pel += V(0, kBreath, 0)
		poseRig(keflaRig, kPose, keflaBaseCF)

		-- Goku pozası & hərəkəti
		local gPose = POSE.CalmBowed
		local gOff = V(0, 0, 0)
		if t >= 2.65 and t < 3.45 then
			local k = math.sin(seg(t, 2.65, 3.45) * math.pi)
			gPose = lerpPose(POSE.CalmBowed, POSE.DodgeL, k)
			gOff = V(-1.4 * k, 0, 0)
		elseif t >= 3.45 and t < 4.25 then
			local k = math.sin(seg(t, 3.45, 4.25) * math.pi)
			gPose = lerpPose(POSE.CalmBowed, POSE.DodgeBack, k)
			gOff = V(0, 0, 0.9 * k)
		elseif t >= 4.25 and t < 5.15 then
			local k = math.sin(seg(t, 4.25, 5.15) * math.pi)
			gPose = lerpPose(POSE.CalmBowed, POSE.DodgeR, k)
			gOff = V(1.4 * k, 0, 0)
		elseif t >= 13.2 and t < 14.0 then
			local k = math.sin(seg(t, 13.2, 14.0) * math.pi)
			gPose = lerpPose(POSE.CalmBowed, POSE.DodgeR, k)
			gOff = V(1.6 * k, 0, 0)
		elseif t >= 14.0 and t < 14.75 then
			local k = math.sin(seg(t, 14.0, 14.75) * math.pi)
			gPose = lerpPose(POSE.CalmBowed, POSE.DodgeL, k)
			gOff = V(-1.6 * k, 0, 0)
		elseif t >= T_AWAKEN then
			local rise = smooth(seg(t, T_AWAKEN, T_AWAKEN + 0.55))
			local settle = smooth(seg(t, T_AWAKEN + 1.0, T_AWAKEN + 2.2))
			gPose = lerpPose(lerpPose(POSE.CalmBowed, POSE.UIAwaken, rise), POSE.UICalm, settle)
		end
		gPose = table.clone(gPose)
		gPose.pel += V(0, math.sin(t * 2.1) * 0.035, 0)
		local gCF = gokuBaseCF * CFrame.new(gOff * sc)
		poseRig(awakened and toRig or fromRig, gPose, gCF)
		gokuEmit.CFrame = gCF * CFrame.new(0, 0.3, 0)

		-- 6 Firuzəyi-yaşıl Ki kürəsinin animasiyası (Yaylım 1: 0.6-5.45s, Yaylım 2: 11.2-16.45s)
		local v1Active = t >= 0.6 and t < 5.48
		local v2Active = t >= 11.2 and t < 16.48
		for i, orb in ipairs(orbs) do
			if v1Active then
				local grow = smooth(seg(t, 0.6 + (i - 1) * 0.12, 1.3 + (i - 1) * 0.12))
				local fly = seg(t, 2.2 + (i - 1) * 0.18, 5.45)
				local startW = (keflaBaseCF * CFrame.new(SUMMON_OFF[i] * sc)).Position
				local side = i <= 3 and -1 or 1
				local targetW = (ORIGIN * CFrame.new(side * 16, 3.2 + (i % 3) * 1.4, 18)).Position
				local pos
				if fly <= 0 then
					pos = startW + V(0, math.sin(t * 5 + i) * 0.25, 0)
				else
					local arcX = side * math.sin(fly * math.pi) * (4.5 + (i % 3) * 2.0)
					local arcY = math.sin(fly * math.pi) * (2.0 + (i % 2) * 1.6)
					pos = startW:Lerp(targetW, fly) + V(arcX, arcY, 0)
				end
				local pulse = 1 + math.sin(t * 16 + i) * 0.08
				orb.outer.Size = V(2.4, 2.4, 2.4) * grow * pulse
				orb.core.Size = V(1.3, 1.3, 1.3) * grow * pulse
				orb.outer.Position, orb.core.Position = pos, pos
				orb.outer.Transparency = 1 - 0.85 * grow
				orb.core.Transparency = 1 - 0.95 * grow
				orb.trail.Enabled = fly > 0.02
				orb.light.Brightness = 2.0 * grow
			elseif v2Active then
				local grow = smooth(seg(t, 11.2 + (i - 1) * 0.1, 11.9 + (i - 1) * 0.1))
				local fly = seg(t, 12.9 + (i - 1) * 0.12, 15.15)
				local startW = (keflaBaseCF * CFrame.new(SUMMON_OFF[i] * sc)).Position
				local ang = -math.pi * 0.85 + (i - 1) / 5 * (math.pi * 1.7)
				local ringPos = (ORIGIN * CFrame.new(GOKU_POS + V(math.sin(ang) * 11.5, 3.5 + (i % 2) * 1.6, math.cos(ang) * 9.5 + 1.5))).Position
				local pos
				if fly <= 0 then
					pos = startW + V(0, math.sin(t * 7 + i) * 0.28, 0)
				elseif fly < 1 then
					local sway = (i <= 3 and -1 or 1) * math.sin(fly * math.pi) * 8.5
					pos = startW:Lerp(ringPos, outCubic(fly)) + V(sway, math.sin(fly * math.pi) * 3.5, 0)
				else
					local tighten = seg(t, 15.15, 16.45)
					pos = ringPos:Lerp((ORIGIN * CFrame.new(GOKU_POS + V(0, 3.5, 0))).Position, tighten * 0.18)
						+ V(math.sin(t * 18 + i) * 0.18, math.cos(t * 14 + i) * 0.22, 0)
				end
				local pulse = 1 + math.sin(t * 20 + i) * 0.1
				orb.outer.Size = V(2.6, 2.6, 2.6) * grow * pulse
				orb.core.Size = V(1.4, 1.4, 1.4) * grow * pulse
				orb.outer.Position, orb.core.Position = pos, pos
				orb.outer.Transparency = 1 - 0.88 * grow
				orb.core.Transparency = 1 - 0.96 * grow
				orb.trail.Enabled = fly > 0.02 and fly < 0.98
				orb.light.Brightness = 2.4 * grow
			else
				orb.outer.Transparency = 1
				orb.core.Transparency = 1
				orb.trail.Enabled = false
				orb.light.Brightness = 0
			end
		end

		-- Şimşəklər: Kefla enerji yığanda yaşıl, UI oyanışında gümüş-mavi
		if ((t > 0.8 and t < 2.2) or (t > 10.6 and t < 12.9)) and math.random() < 12 * dt then
			local c = (keflaBaseCF * CFrame.new(0, 3.2 * sc, 0)).Position
			bolt(fx, c + V(rnd(-1, 1), rnd(-1, 1), rnd(-1, 1)) * 1.5, c + V(rnd(-1, 1), rnd(-1, 1), rnd(-1, 1)) * 5, KEFLA_GREEN, 0.12)
		end
		if awakened and math.random() < 9 * dt then
			local c = (gCF * CFrame.new(0, 3.5 * sc, 0)).Position
			bolt(fx, c + V(rnd(-1, 1), rnd(-1.2, 1.4), rnd(-1, 1)) * 1.5, c + V(rnd(-1, 1), rnd(-1, 1.8), rnd(-1, 1)) * 4.5,
				math.random() < 0.5 and WHITE or UI_BLUE, 0.09)
		end

		-- UI oyanışında havaya qalxan xırda daşlar
		if t >= 20.8 then
			local up = smooth(seg(t, 20.8, 24.0))
			for _, pk in ipairs(pebbles) do
				pk.a += pk.spd * dt * (awakened and 0.9 or 0.35)
				local h = -1.5 + (pk.h + 1.5) * up + math.sin(t * 2.4 + pk.a) * 0.3
				local pW = (gokuBaseCF * CFrame.new(math.cos(pk.a) * pk.r, h, math.sin(pk.a) * pk.r)).Position
				pk.part.CFrame = CFrame.new(pW) * CFrame.Angles(t * 0.8, pk.a, t * 0.5)
			end
		end

		-- Sönən kamera titrəməsi
		shakeAmp = math.max(0, shakeAmp - dt * 1.6)

		-- Kamera koreoqrafiyası (11 plan: 1:32 -> 3:17, tribuna reaksiyası yoxdur!)
		local camPos, camLook, fov, roll = V(0, 5, 0), V(0, 4, 0), 54, 0
		if t < 0.9 then
			-- Shot 1a (1:32): Kefla üz yaxın planı
			local k = smooth(seg(t, 0, 0.9))
			camPos = KEFLA_POS + V(0.8, 4.9, 5.2):Lerp(V(0.4, 5.0, 4.2), k) * sc
			camLook = KEFLA_POS + V(0, 5.1, 0) * sc
			fov = 44
		elseif t < 2.2 then
			-- Shot 1b (1:34): Kefla 6 kürə çağırışı, orta ön plan
			local k = smooth(seg(t, 0.9, 2.2))
			camPos = KEFLA_POS + V(0, 4.4, 7.5):Lerp(V(-1.5, 4.2, 13.5), k) * sc
			camLook = KEFLA_POS + V(0, 4.2, 0) * sc
			fov = 56
		elseif t < 2.95 then
			-- Shot 2a (1:37): Kürələrin Goku-ya uçuşu
			local k = seg(t, 2.2, 2.95)
			camPos = V(-5.5, 4.0, -14):Lerp(V(-3.8, 3.6, 1.5), k)
			camLook = GOKU_POS + V(0, 3.8 * sc, 0)
			fov = 66
		elseif t < 4.2 then
			-- Shot 2b (1:40): Goku-nun UI yayınma profil yaxın planı
			local k = seg(t, 2.95, 4.2)
			camPos = GOKU_POS + V(5.2, 4.4, -3.2):Lerp(V(4.6, 4.2, 2.2), k) * sc
			camLook = GOKU_POS + V(gOff.X * 0.5, 4.3, 0) * sc
			fov = 46
			roll = 0.06
		elseif t < 5.4 then
			-- Shot 2c (1:42): Goku-nun arxa çiyin planı
			local k = smooth(seg(t, 4.2, 5.4))
			camPos = GOKU_POS + V(-2.2, 4.5, 5.0):Lerp(V(-1.6, 4.3, 6.2), k) * sc
			camLook = GOKU_POS + V(0, 4.1, -18) * sc
			fov = 52
		elseif t < 8.0 then
			-- Shot 3 (1:45-1:47): İkonik geniş aşağı üfüq planı — Goku mərkəzdə, sol və sağda qoşa nəhəng partlayış!
			local k = smooth(seg(t, 5.4, 8.0))
			camPos = V(0, 2.4, -13):Lerp(V(0, 3.0, -16.5), k)
			camLook = GOKU_POS + V(0, 6.5, 8)
			fov = 68 - 6 * k
		elseif t < 10.4 then
			-- Shot 4 (1:52-1:55): Goku-nun sol çiynindən uzaqdakı Kefla-ya geniş duruş
			local k = smooth(seg(t, 8.0, 10.4))
			camPos = GOKU_POS + V(-3.8, 4.2, 6.8):Lerp(V(-3.2, 4.0, 6.0), k) * sc
			camLook = KEFLA_POS + V(4.5, 3.4, 0)
			fov = 50
		elseif t < 11.4 then
			-- Shot 5a (1:57): Kefla-nın qəzəbli üz yaxın planı
			local k = smooth(seg(t, 10.4, 11.4))
			camPos = KEFLA_POS + V(-0.6, 5.1, 4.5):Lerp(V(-0.3, 5.2, 3.8), k) * sc
			camLook = KEFLA_POS + V(0, 5.2, 0) * sc
			fov = 40
			roll = -0.05
		elseif t < 13.0 then
			-- Shot 5b (2:00): Kefla-nın 2-ci 6-lıq kürə çağırışı
			local k = smooth(seg(t, 11.4, 13.0))
			camPos = KEFLA_POS + V(1.8, 4.2, 11.5):Lerp(V(0, 4.6, 14.5), k) * sc
			camLook = KEFLA_POS + V(0, 4.3, 0) * sc
			fov = 58
		elseif t < 14.8 then
			-- Shot 6a (2:02-2:10): Sürətli void yayınma (3/4 və profil kadrı)
			local k = seg(t, 13.0, 14.8)
			camPos = GOKU_POS + V(-6.5, 4.0, -4.5):Lerp(V(6.0, 4.2, -3.5), k) * sc
			camLook = GOKU_POS + V(0, 4.1, 0) * sc
			fov = 54
			roll = -0.07
		elseif t < 16.4 then
			-- Shot 6b (2:12): 6 kürə Goku-nu yarımçevrəyə alır (sütunların içindən təmiz arxa plan)
			local k = smooth(seg(t, 14.8, 16.4))
			camPos = GOKU_POS + V(0, 5.2, 9.2):Lerp(V(0, 6.2, 11.2), k) * sc
			camLook = GOKU_POS + V(0, 3.6, -6)
			fov = 64
		elseif t < 17.7 then
			-- Shot 7a (2:15): Əhatə partlayışı! Goku ön planda sağ aşağıda, arxada alov buludları
			local k = smooth(seg(t, 16.4, 17.7))
			camPos = GOKU_POS + V(-6.0, 2.8, -11.5):Lerp(V(-7.5, 3.4, -14.0), k) * sc
			camLook = GOKU_POS + V(1.5, 5.2, 5)
			fov = 66
		elseif t < 19.2 then
			-- Shot 7b (2:17): Goku profil yaxın plan — soldan narıncı partlayış parıltısı + gümüş UI kontur
			local k = smooth(seg(t, 17.7, 19.2))
			camPos = GOKU_POS + V(4.6, 5.1, -1.6):Lerp(V(3.8, 5.15, -1.2), k) * sc
			camLook = GOKU_POS + V(0, 5.15, 0) * sc
			fov = 38
		elseif t < 20.6 then
			-- Shot 8 (2:20): Kefla şok üz yaxın planı
			local k = smooth(seg(t, 19.2, 20.6))
			camPos = KEFLA_POS + V(0.5, 5.2, 4.2):Lerp(V(0.2, 5.2, 3.5), k) * sc
			camLook = KEFLA_POS + V(0, 5.25, 0) * sc
			fov = 38
			roll = 0.08
		elseif t < T_AWAKEN then
			-- Shot 9a (2:22-2:26): Goku ön yaxın plan, baş aşağı, sükut, ağ heat zərrəcikləri
			local k = smooth(seg(t, 20.6, T_AWAKEN))
			camPos = GOKU_POS + V(0.4, 5.1, -6.2):Lerp(V(0.1, 5.2, -4.4), k) * sc
			camLook = GOKU_POS + V(0, 5.1, 0) * sc
			fov = 44 - 6 * k
		elseif t < 23.8 then
			-- Shot 9b (2:27-2:32): GÜMÜŞ GÖZLƏR AÇILIR! Parlaq ön yaxın plan -> göz makro zoom!
			local k = smooth(seg(t, T_AWAKEN, 23.8))
			camPos = GOKU_POS + V(0, 5.2, -5.8):Lerp(V(0.2, 5.45, -3.5), k) * sc
			camLook = GOKU_POS + V(0, 5.38, 0) * sc
			fov = 52 - 14 * k
		elseif t < 26.2 then
			-- Shot 10 (3:09-3:12): Alçaq rakurs: Goku-nun çəkmə/gi ön planda, uzaqda Kefla
			local k = smooth(seg(t, 23.8, 26.2))
			camPos = GOKU_POS + V(-3.6, 1.3, 4.8):Lerp(V(-2.4, 1.5, 4.2), k) * sc
			camLook = KEFLA_POS + V(3.0, 2.8, 6.0)
			fov = 48
		elseif t < 28.0 then
			-- Shot 11a (3:14-3:15): İki qaya sütunu arasında tam UI aurası alovlanması (orta-geniş ön plan)
			local k = smooth(seg(t, 26.2, 28.0))
			camPos = GOKU_POS + V(0, 3.6, -15.5):Lerp(V(1.6, 3.9, -12.5), k) * sc
			camLook = GOKU_POS + V(0, 4.1, 0) * sc
			fov = 54
		else
			-- Shot 11b (3:17): Sabit qəhrəman ön planı + Evolution Complete Ad Kartı
			local k = smooth(seg(t, 28.0, T_END))
			local ang = 0.14 - 0.34 * k
			local r = 10.5 - 2.0 * k
			camPos = GOKU_POS + V(math.sin(ang) * r, 3.8 + 0.6 * k, -math.cos(ang) * r) * sc
			camLook = GOKU_POS + V(0, 4.3, 0) * sc
			fov = 50 - 4 * k
		end

		local wPos = (ORIGIN * CFrame.new(camPos)).Position
		local wLook = (ORIGIN * CFrame.new(camLook)).Position
		local camCF = CFrame.lookAt(wPos, wLook) * CFrame.Angles(0, 0, roll)
		if shakeAmp > 0.01 then
			camCF *= CFrame.Angles(rnd(-1, 1) * shakeAmp * 0.025, rnd(-1, 1) * shakeAmp * 0.025, rnd(-1, 1) * shakeAmp * 0.018)
		end
		cam.CFrame = camCF
		cam.FieldOfView = fov
		lightSaved.dof.FocusDistance = (wLook - wPos).Magnitude

		hideBodies(1)
	end

	-- Əsas dövrə
	local ok, err = pcall(function()
		local t0 = os.clock()
		while not skip do
			local dt = RunService.RenderStepped:Wait()
			local t = os.clock() - t0
			if t >= T_END then break end
			update(t, dt)
			hideGuis()
			if cam.CameraType ~= Enum.CameraType.Scriptable then cam.CameraType = Enum.CameraType.Scriptable end
		end
	end)
	if not ok then warn("[EvoGokuMUI] " .. tostring(err)) end

	-- Tam bərpa (SKIP və ya normal bitiş)
	if not awakened then GameAudio.setMusicVolume(1, 0.8) end
	restoreLighting(lightSaved)
	if fx then fx:Destroy() end
	ui.gui:Destroy()
	for _, g in ipairs(hiddenGuis) do
		if g.Parent then g.Enabled = true end
	end
	for _, ct in ipairs(coreTypes) do
		if coreWas[ct] then pcall(StarterGui.SetCoreGuiEnabled, StarterGui, ct, true) end
	end
	hideBodies(0)
	if hrp and hrp.Parent then hrp.Anchored = hrpWasAnchored == true end
	cam.FieldOfView = oldFov
	cam.CameraType = Enum.CameraType.Custom
	if hum and hum.Parent then cam.CameraSubject = hum end
end

return M
