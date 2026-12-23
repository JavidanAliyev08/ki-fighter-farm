-- LocalScript: StarterPlayer/StarterPlayerScripts/BlackGokuRoseCutscene (yalnız client)
-- Goku Black Phase 2 keçidi (server fx "Transform" { t0, cf, duration, size, riftCF }, C.Phase2.cutsceneTime = 48 san):
--   1) 1.2-4.6   biz (döyüşçülərin lokal klonları) Black-in üstünə qaçırıq — kamera klonumuzun arxasından izləyir, sonra sıçrayış
--   2) 4.6-7.6   zərbə anında SLOW MOTION (rəng solur, DOF), Black-in gözləri bizə dönür
--   3) 7.6-9.6   spiritual pressure: ki günbəzi + yer dalğaları, klonlar uçur (kamera Black-in çiyni arxasından, yaxın)
--   4) 10.6-17.6 "ENOUGH!" / "You mortals are stronger..." / "As a reward..."
--   5) 17.6-28   Rose transformasiyası: enerji toplanır, çəhrayı çatlar, işıq partlayışları, qışqırıq, havaya qalxır, saç
--                çəhrayılaşır, işıq kürəsinə sıxılır -> 28.0 nəhəng partlayış (xaç + halqalar + sütun)
--   6) 29.6-34.4 Rose işığın içindən YAVAŞ-YAVAŞ yerə enir, ekranda sakura ləçəkləri sağdan sola axır
--   7) 34.8-38.6 "I've reached... Super Saiyan Rose."
--   8) 38.6-42   əlində çəhrayı enerji toplanır, Divine Scythe hissə-hissə formalaşır, tam görünür
--   9) 42-43.6   "DIVINE SCYTHE!!" qışqırır -> slash; biz hücumun sağına Instant Transmission edirik, kamera bizə zoom,
--                sonra uzaqlaşır — göydə nəhəng çəhrayı yarıq (Phase 2 boyu qalır: BlackGokuBoss.client.lua, anchor "RiftCF")
-- Əsl personajlar gizlədilir; boss modeli bu müddətdə BlackGokuBoss.client.lua tərəfindən çəkilmir (Phase = "Transform").
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local TweenService = game:GetService("TweenService")
local StarterGui = game:GetService("StarterGui")
local Debris = game:GetService("Debris")
local Lighting = game:GetService("Lighting")

local player = Players.LocalPlayer
local Shared = ReplicatedStorage:WaitForChild("Shared")
local C = require(Shared:WaitForChild("BlackGokuBossConfig"))
local Models = require(Shared:WaitForChild("CalamityModels"))
local Rig = require(Shared:WaitForChild("FighterRig"))
local GameAudio = require(Shared:WaitForChild("GameAudio"))
local FX = ReplicatedStorage:WaitForChild("Remotes"):WaitForChild("BlackGokuFX") :: RemoteEvent

local V = Vector3.new
local RGB = Color3.fromRGB
local AXIS_Y = CFrame.Angles(0, 0, math.pi / 2)
local KI, KI_DARK = C.Colors.Ki, C.Colors.KiDark
local ROSE, ROSE_CORE = C.Colors.Rose, C.Colors.RoseCore
local WHITE = Color3.new(1, 1, 1)
local RENDER = "KFF_RoseCutscene"
local J = Rig.Joints

local function clamp01(x: number): number return math.clamp(x, 0, 1) end
local function smooth(x: number): number x = clamp01(x) return x * x * (3 - 2 * x) end
local function prog(t: number, a: number, b: number): number return smooth((t - a) / (b - a)) end
-- { {t, v}, ... } -> yumşaq interpolyasiya
local function curve(tbl, t: number): number
	if t <= tbl[1][1] then return tbl[1][2] end
	for i = 1, #tbl - 1 do
		local a, b = tbl[i], tbl[i + 1]
		if t < b[1] then return a[2] + (b[2] - a[2]) * smooth((t - a[1]) / (b[1] - a[1])) end
	end
	return tbl[#tbl][2]
end

---------------------------------------------------------------- pozalar
local function pose(t: { [string]: Vector3 })
	local p = Rig.RestPose()
	for k, v in pairs(t) do p[k] = v end
	return p
end
local function lerpPose(a, b, k: number)
	local out = {}
	for _, f in ipairs(Rig.Fields) do out[f] = a[f]:Lerp(b[f], k) end
	return out
end
local P = {
	Stand = pose({ chest = V(0.04, 0.1, 0), head = V(-0.05, -0.1, 0), uaR = V(0.1, 0, 0.16), laR = V(0.45, 0, 0), uaL = V(-0.1, 0, -0.35), laL = V(1.5, 0, 0.3) }),
	Pressure = pose({ pel = V(0, -0.3, 0), chest = V(0.2, 0, 0), head = V(0.1, 0, 0), uaR = V(0.5, 0, 1.4), laR = V(0.1, 0, 0), uaL = V(0.5, 0, -1.4), laL = V(0.1, 0, 0),
		fR = J.FootR + V(0.4, 0, 0), fL = J.FootL + V(-0.4, 0, 0) }),
	Point = pose({ chest = V(0, -0.2, 0), head = V(-0.05, 0.1, 0), uaR = V(1.45, 0, 0.1), laR = V(0.05, 0, 0), uaL = V(-0.1, 0, -0.35), laL = V(1.5, 0, 0.3) }),
	Scream = pose({ pel = V(0, -0.2, 0), chest = V(0.45, 0, 0), head = V(0.7, 0, 0), uaR = V(0.35, 0, 0.75), laR = V(0.9, 0, 0), uaL = V(0.35, 0, -0.75), laL = V(0.9, 0, 0),
		fR = J.FootR + V(0.35, 0, 0), fL = J.FootL + V(-0.35, 0, 0) }),
	Land = pose({ pel = V(0, -1.1, 0), chest = V(-0.55, 0, 0), head = V(0.1, 0, 0), uaR = V(0.4, 0, 0.6), laR = V(0.6, 0, 0), uaL = V(0.4, 0, -0.6), laL = V(0.6, 0, 0),
		fR = J.FootR + V(0.6, 0, -0.5), fL = J.FootL + V(-0.6, 0, 0.5) }),
	RoseReveal = pose({ chest = V(0.06, 0.15, 0), head = V(0.05, -0.15, 0), uaR = V(1.0, 0, -0.35), laR = V(1.7, 0, 0), uaL = V(-0.1, 0, -0.35), laL = V(1.5, 0, 0.3) }),
	-- slow-motion: başını azca bizə çevirir
	Glance = pose({ chest = V(0.04, 0.18, 0), head = V(-0.12, 0.35, 0), uaR = V(0.1, 0, 0.16), laR = V(0.45, 0, 0), uaL = V(-0.1, 0, -0.35), laL = V(1.5, 0, 0.3) }),
	-- enerji toplayır: çömbəlir, yumruqlar bel yanında
	Gather = pose({ pel = V(0, -0.55, 0), chest = V(-0.35, 0, 0), head = V(-0.25, 0, 0), uaR = V(-0.35, 0, 0.45), laR = V(1.9, 0, 0), uaL = V(-0.35, 0, -0.45), laL = V(1.9, 0, 0),
		fR = J.FootR + V(0.55, 0, 0.1), fL = J.FootL + V(-0.55, 0, -0.1) }),
	-- işıq kürəsində: qollar yana açılıb, baş yuxarı
	Spread = pose({ chest = V(0.3, 0, 0), head = V(0.45, 0, 0), uaR = V(0.1, 0, 1.25), laR = V(0.2, 0, 0), uaL = V(0.1, 0, -1.25), laL = V(0.2, 0, 0),
		fR = J.FootR + V(0.15, 0.35, 0.2), fL = J.FootL + V(-0.15, 0.2, -0.1) }),
	-- yavaş eniş: qollar azca açıq, ayaqlar sərbəst sallanır, aşağı baxır
	Descend = pose({ chest = V(0.08, 0, 0), head = V(-0.3, 0, 0), uaR = V(0.05, 0, 0.42), laR = V(0.35, 0, 0), uaL = V(0.05, 0, -0.42), laL = V(0.35, 0, 0),
		fR = J.FootR + V(0.05, 0.45, 0.3), fL = J.FootL + V(-0.05, 0.25, -0.15) }),
	-- əlini irəli açır (enerji toplanır)
	Summon = pose({ chest = V(0.05, 0.25, 0), head = V(-0.1, -0.2, 0), uaR = V(1.35, 0, 0.25), laR = V(0.25, 0, 0), uaL = V(-0.1, 0, -0.35), laL = V(1.5, 0, 0.3) }),
	-- scythe-ı yanında dik tutur
	Hold = pose({ chest = V(0.05, 0.2, 0), head = V(0.05, -0.2, 0), uaR = V(0.55, 0, 0.35), laR = V(0.95, 0, 0), uaL = V(-0.1, 0, -0.35), laL = V(1.5, 0, 0.3),
		fR = J.FootR + V(0.2, 0, 0.25), fL = J.FootL + V(-0.15, 0, -0.25) }),
	-- scythe: yuxarı qaldırır, sonra çəpinə aşağı kəsir
	ScytheUp = pose({ chest = V(0.15, 0.7, 0), head = V(0, -0.4, 0), uaR = V(2.8, 0, 0.7), laR = V(0.3, 0, 0), uaL = V(0.4, 0, -0.5), laL = V(1.1, 0, 0),
		fR = J.FootR + V(0.25, 0, 0.7), fL = J.FootL + V(-0.15, 0, -0.7) }),
	ScytheDown = pose({ pel = V(0, -0.6, 0), chest = V(-0.45, -0.75, 0), head = V(-0.1, 0.4, 0), uaR = V(0.6, 0, -1.0), laR = V(0.1, 0, 0), uaL = V(0.1, 0, -0.6), laL = V(0.4, 0, 0),
		fR = J.FootR + V(0.35, 0, -1.0), fL = J.FootL + V(-0.25, 0, 0.8) }),
}

local LINES = {
	{ at = 10.6, to = 12.1, text = "ENOUGH!", big = true },
	{ at = 12.4, to = 14.9, text = "You mortals are stronger than I expected." },
	{ at = 15.1, to = 17.6, text = "As a reward... I'll show you how far I've come." },
	{ at = 18.2, to = 20.3, text = "Hhhhh..." },
	{ at = 20.6, to = 27.6, text = "HAAAAAAAAAAAAAAAAAAAAAAAH!!", big = true },
	{ at = 34.9, to = 38.4, text = "I've reached... Super Saiyan Rosé.", rose = true },
	{ at = 38.7, to = 41.8, text = "Let me show you... the blade of a god.", rose = true },
	{ at = 42.0, to = 43.9, text = "DIVINE SCYTHE!!", big = true, rose = true },
}

---------------------------------------------------------------- sakura ləçəkləri (ekran üzərində, sağdan sola axır)
local sakuraGui = Instance.new("ScreenGui")
sakuraGui.Name = "RoseSakura"
sakuraGui.IgnoreGuiInset = true
sakuraGui.ResetOnSpawn = false
sakuraGui.DisplayOrder = 75
sakuraGui.Enabled = false
sakuraGui.Parent = player:WaitForChild("PlayerGui")
local petals = {}
local PETAL_COLORS = { RGB(255, 183, 213), RGB(255, 150, 200), RGB(255, 212, 230), RGB(255, 120, 180) }
for i = 1, 70 do
	local f = Instance.new("Frame")
	f.AnchorPoint = Vector2.new(0.5, 0.5)
	f.BorderSizePixel = 0
	f.BackgroundColor3 = PETAL_COLORS[(i - 1) % #PETAL_COLORS + 1]
	local w = i % 9 == 0 and math.random(30, 40) or math.random(10, 24) -- bəziləri kameraya yaxın (iri)
	f.Size = UDim2.fromOffset(w, math.floor(w * 0.62))
	local cr = Instance.new("UICorner")
	cr.CornerRadius = UDim.new(0.5, 0)
	cr.Parent = f
	local g = Instance.new("UIGradient")
	g.Color = ColorSequence.new(WHITE, f.BackgroundColor3)
	g.Rotation = math.random(0, 360)
	g.Parent = f
	f.Parent = sakuraGui
	local near = w >= 30
	petals[i] = { f = f, x = 1 + math.random(), y = math.random(), speed = (near and 0.42 or 0.16) + math.random() * 0.16, fall = 0.015 + math.random() * 0.05,
		sway = 0.012 + math.random() * 0.03, freq = 0.8 + math.random() * 1.6, rot = math.random(-200, 200), ph = math.random() * 6.28, spin = math.random(0, 360),
		flip = 0.7 + math.random() * 1.8, w = w }
end
local sakuraUntil, sakuraStart = 0, 0

RunService.RenderStepped:Connect(function(dt)
	if not sakuraGui.Enabled then return end
	local t = os.clock()
	local alpha = clamp01((t - sakuraStart) / 1.0) * clamp01((sakuraUntil - t) / 1.2)
	if t > sakuraUntil then
		sakuraGui.Enabled = false
		return
	end
	for _, p in ipairs(petals) do
		-- sağdan sola küləklə axır, azca aşağı düşür
		p.x -= p.speed * dt * (1 + 0.25 * math.sin(t * 0.9 + p.ph))
		p.y += p.fall * dt
		if (p.x < -0.1 or p.y > 1.1) and t < sakuraUntil - 1.5 then
			p.x = 1.05 + math.random() * 0.25
			p.y = -0.05 + math.random() * 0.95
		end
		p.spin += p.rot * dt
		local y = p.y + math.sin(t * p.freq + p.ph) * p.sway
		p.f.Position = UDim2.fromScale(p.x, y)
		p.f.Rotation = p.spin
		-- ləçək fırlanır (3D çevrilmə hissi)
		p.f.Size = UDim2.fromOffset(p.w, math.max(2, math.floor(p.w * 0.62 * math.abs(math.cos(t * p.flip + p.ph)))))
		p.f.BackgroundTransparency = 1 - alpha * 0.9
	end
end)

local function startSakura(duration: number)
	sakuraStart = os.clock()
	sakuraUntil = sakuraStart + duration
	for _, p in ipairs(petals) do
		p.x = 1.02 + math.random() * 1.1 -- ekranın sağından daxil olur
		p.y = -0.05 + math.random() * 0.95
	end
	sakuraGui.Enabled = true
end

---------------------------------------------------------------- cutscene
local active = nil

local function part(parent: Instance, color: Color3, size: Vector3, cf: CFrame, props: { [string]: any }?): BasePart
	local p = Instance.new("Part")
	p.Anchored = true
	p.CanCollide = false
	p.CanQuery = false
	p.CanTouch = false
	p.CastShadow = false
	p.Material = Enum.Material.Neon
	p.Color = color
	p.Size = size
	p.CFrame = cf
	for k, v in pairs(props or {}) do (p :: any)[k] = v end
	p.Parent = parent
	return p
end

local function loadAnim(animator: Animator, src: Model, kind: string, child: string): AnimationTrack?
	local animate = src:FindFirstChild("Animate")
	local holder = animate and animate:FindFirstChild(kind)
	local an = holder and (holder:FindFirstChild(child) or holder:FindFirstChildOfClass("Animation"))
	if an and an:IsA("Animation") then
		local ok, tr = pcall(animator.LoadAnimation, animator, an)
		if ok then return tr end
	end
	return nil
end

-- Goku Black Phase 2-yə keçib (anchor "Stage" = 2)
local function roseReady(): boolean
	local a = workspace:FindFirstChild("BlackGokuArena")
	local m = a and a:FindFirstChild("BlackGokuBoss", true)
	local anchor = m and m:FindFirstChild("Anchor")
	return anchor ~= nil and (tonumber(anchor:GetAttribute("Stage")) or 0) >= 2
end

local function play(data)
	if active or type(data) ~= "table" or typeof(data.cf) ~= "CFrame" then return end
	if player:GetAttribute("BlackGokuState") ~= "Fight" then return end
	local elapsed0 = math.max(0, workspace:GetServerTimeNow() - (tonumber(data.t0) or workspace:GetServerTimeNow()))
	local DUR = (tonumber(data.duration) or C.Phase2.cutsceneTime) - 0.4
	if elapsed0 > DUR - 2 then return end
	local S = { done = false }
	active = S
	local start = os.clock() - elapsed0
	local feet = CFrame.new(data.cf.Position) * data.cf.Rotation
	local center = feet.Position
	local s = C.ModelScale * (tonumber(data.size) or 1)
	local head = (feet * CFrame.new(0, 5.9 * s, 0)).Position
	-- scythe slash istiqaməti və yarığın yeri (server: krater mərkəzinin üstündə, Phase 2 boyu qalır)
	local riftCF: CFrame = typeof(data.riftCF) == "CFrame" and data.riftCF or CFrame.lookAt(center + V(0, 60, 0), center + V(0, 60, 0) + feet.LookVector)
	local slashDir = Vector3.new(riftCF.LookVector.X, 0, riftCF.LookVector.Z).Unit
	local slashRight = slashDir:Cross(Vector3.yAxis).Unit -- hücumun sağı (biz ora teleport edirik)

	local folder = Instance.new("Folder")
	folder.Name = "KFF_RoseCutscene"
	folder:SetAttribute("Center", center) -- BlackGokuCosmos üzən qayaları səhnədən kənara çəkir
	local score = GameAudio.scene("Rose")
	score:bind(folder)
	local blk = Models.GokuBlack(feet, s)
	blk.Parent = folder
	local rose = Models.GokuBlackRose(feet, s)
	rose.Parent = folder
	-- Divine Scythe: sağ əldə (LArmR sümüyü), uzun çəhrayı sap + ucunda nəhəng ay şəkilli bıçaq.
	-- 39.6-40.8 arası əldən başlayaraq hissə-hissə formalaşır (ord 0..1).
	local scythe = {}
	local scytheTip = nil
	do
		local armBone = rose:FindFirstChild("right_arm_geom", true) and "UArmR" or "LArmR"
		local function sp(name: string, size: Vector3, lcf: CFrame, color: Color3, tr: number, ord: number)
			local p = part(rose, color, size * s, feet * CFrame.new(lcf.Position * s) * lcf.Rotation, { Name = name, Transparency = 1 })
			p:SetAttribute("Bone", armBone)
			table.insert(scythe, { p = p, tr = tr, ord = ord })
			return p
		end
		local hand = V(1.33, 2.3, 0)
		local top = hand + V(0, 6.2, 0)
		local bottom = hand + V(0, -3.0, 0)
		local len0 = (top - bottom).Magnitude
		sp("ScytheShaft", V(0.24, len0, 0.24), CFrame.new((top + bottom) / 2), RGB(255, 205, 238), 0, 0)
		sp("ScytheShaftGlow", V(0.6, len0 + 0.3, 0.6), CFrame.new((top + bottom) / 2), ROSE, 0.55, 0.05)
		sp("ScytheGrip", V(0.42, 0.42, 0.42), CFrame.new(hand), RGB(255, 140, 205), 0.1, 0)
		sp("ScytheCap", V(0.7, 0.7, 0.7), CFrame.new(bottom), ROSE, 0.2, 0.1)
		sp("ScytheNeck", V(0.9, 0.9, 0.9), CFrame.new(top), WHITE, 0.15, 0.2)
		local R = 3.8
		local cc = top + V(0, 0, -R)
		local prev = top
		local n = 13
		for i = 1, n do
			local th = i / n * math.rad(165)
			local p = cc + V(0, math.sin(th) * R, math.cos(th) * R)
			local mid = (prev + p) / 2
			local len = (p - prev).Magnitude
			local th0 = 1.25 * (1 - i / (n + 1)) + 0.12
			local lc = CFrame.lookAt(mid, p)
			local ord = 0.25 + 0.75 * i / n
			sp("ScytheBlade", V(0.16, th0, len + 0.12), lc, RGB(255, 238, 250), 0, ord)
			sp("ScytheBladeGlow", V(0.5, th0 + 0.7, len + 0.25), lc, ROSE, 0.4, ord)
			local last = sp("ScytheBladeAura", V(0.9, th0 + 1.4, len + 0.4), lc, ROSE_CORE, 0.78, ord)
			if i == n then scytheTip = last end
			prev = p
		end
	end
	local bPose, rPose = Models.Poser(blk), Models.Poser(rose)
	local roseT = {}
	for _, d in ipairs(rose:GetDescendants()) do
		if d:IsA("BasePart") then
			roseT[d] = d.Transparency
			d.Transparency = 1
		end
	end
	-- Black-in saçı / qaşları (transformasiyada çəhrayılaşır; MeshPart modeldə Highlight ilə Rosé parıltısı)
	local hairParts = {}
	for _, d in ipairs(blk:GetDescendants()) do
		if d:IsA("BasePart") and (d.Name:match("^Spike") or d.Name:match("^Hair") or d.Name == "Brow") then
			hairParts[d] = d.Color
		end
	end
	local blkRoseGlow: Highlight? = nil
	if next(hairParts) == nil then
		local hl = Instance.new("Highlight")
		hl.FillColor = ROSE
		hl.OutlineColor = ROSE_CORE
		hl.FillTransparency = 1
		hl.OutlineTransparency = 1
		hl.DepthMode = Enum.HighlightDepthMode.Occluded
		hl.Parent = blk
		blkRoseGlow = hl
	end
	-- aura (Black: qara-bənövşəyi, Rose: çəhrayı)
	local function aura(m: Model, c0: Color3, c1: Color3): ParticleEmitter
		local att = Instance.new("Attachment")
		att.Position = V(0, -1.5 * s * 0.4, 0)
		att.Parent = m.PrimaryPart
		local pe = Instance.new("ParticleEmitter")
		pe.Color = ColorSequence.new(c0, c1)
		pe.LightEmission = 1
		pe.Size = NumberSequence.new({ NumberSequenceKeypoint.new(0, 2.2 * s), NumberSequenceKeypoint.new(1, 0) })
		pe.Transparency = NumberSequence.new(0.35, 1)
		pe.Lifetime = NumberRange.new(0.45, 0.9)
		pe.Speed = NumberRange.new(4 * s, 8 * s)
		pe.EmissionDirection = Enum.NormalId.Top
		pe.SpreadAngle = Vector2.new(35, 35)
		pe.RotSpeed = NumberRange.new(-120, 120)
		pe.Rate = 18
		pe.Parent = att
		return pe
	end
	local blkAura = aura(blk, KI, KI_DARK)
	local roseAura = aura(rose, ROSE, ROSE_CORE)
	roseAura.Rate = 0
	local light = Instance.new("PointLight")
	light.Color = KI
	light.Range = 40
	light.Brightness = 0.5 -- mesh model açıq rənglidir: güclü işıq üzü tam ağardırdı
	light.Shadows = false
	light.Parent = blk.PrimaryPart
	local roseLight = Instance.new("PointLight")
	roseLight.Color = ROSE
	roseLight.Range = 45
	roseLight.Brightness = 0
	roseLight.Shadows = false
	roseLight.Parent = rose.PrimaryPart
	-- scythe parıltısı (formalaşanda yanır)
	local scytheLight = Instance.new("PointLight")
	scytheLight.Color = ROSE
	scytheLight.Range = 30
	scytheLight.Brightness = 0
	scytheLight.Shadows = false
	scytheLight.Parent = scythe[1].p
	local scytheSparks = Instance.new("ParticleEmitter")
	scytheSparks.Texture = "rbxasset://textures/particles/sparkles_main.dds"
	scytheSparks.Color = ColorSequence.new(WHITE, ROSE)
	scytheSparks.LightEmission = 1
	scytheSparks.Size = NumberSequence.new(0.5 * s, 0)
	scytheSparks.Lifetime = NumberRange.new(0.4, 0.9)
	scytheSparks.Speed = NumberRange.new(1, 4)
	scytheSparks.SpreadAngle = Vector2.new(180, 180)
	scytheSparks.Rate = 0
	scytheSparks.Parent = scytheTip or scythe[1].p

	-- ekran effektləri (yalnız bu cutscene-in öz instansları; Lighting xassələrinə toxunulmur)
	local cc = Instance.new("ColorCorrectionEffect")
	cc.Name = "KFF_RoseCC"
	local bloom = Instance.new("BloomEffect")
	bloom.Name = "KFF_RoseBloom"
	bloom.Size = 32
	bloom.Threshold = 1.9
	bloom.Intensity = 0.4
	local dof = Instance.new("DepthOfFieldEffect")
	dof.Name = "KFF_RoseDOF"
	dof.FarIntensity = 0
	dof.NearIntensity = 0
	dof.InFocusRadius = 12
	local SAT = { { 0, 0 }, { 4.5, 0 }, { 4.75, -0.7 }, { 7.5, -0.7 }, { 7.7, 0.1 }, { 9, 0 }, { 20.4, 0 }, { 20.7, 0.25 }, { 28, 0.3 }, { 29.6, 0.1 }, { 44, 0.1 } }
	local CON = { { 0, 0.05 }, { 4.5, 0.05 }, { 4.75, 0.3 }, { 7.5, 0.3 }, { 8, 0.1 }, { 18, 0.15 }, { 27.9, 0.35 }, { 29.6, 0.12 } }
	local BRI = { { 0, 0 }, { 4.5, 0 }, { 4.75, -0.06 }, { 7.5, -0.06 }, { 7.65, 0.15 }, { 8.3, 0 }, { 17.6, 0 }, { 20.3, -0.08 }, { 20.6, 0.05 }, { 27.6, 0.1 }, { 28.05, 0.45 }, { 29.4, 0 } }
	local BLOOM = { { 0, 0.4 }, { 7.5, 0.4 }, { 7.65, 1.4 }, { 8.4, 0.5 }, { 20.4, 0.5 }, { 20.7, 1.2 }, { 26, 1.1 }, { 27.9, 2.2 }, { 28.1, 3 }, { 29.8, 0.45 }, { 39.6, 0.45 }, { 41, 0.7 }, { 43.7, 1 }, { 44.5, 0.45 } }
	local DOFI = { { 0, 0 }, { 4.5, 0 }, { 4.75, 0.75 }, { 7.5, 0.75 }, { 7.7, 0 }, { 34.8, 0 }, { 35.2, 0.4 }, { 38.4, 0.4 }, { 38.6, 0 } }
	local TINT_SLOW, TINT_ROSE = RGB(205, 220, 255), RGB(255, 222, 240)

	---------------------------------------------------------------- klonlar (döyüşçülər)
	local clones = {}
	local list = { player }
	for _, pl in ipairs(Players:GetPlayers()) do
		if pl ~= player and pl:GetAttribute("BlackGokuState") == "Fight" then table.insert(list, pl) end
	end
	local look = feet.LookVector
	local baseAng = math.atan2(look.Z, look.X)
	for i, pl in ipairs(list) do
		if i > 6 then break end
		local ch = pl.Character
		local hum = ch and ch:FindFirstChildOfClass("Humanoid")
		local hrp = ch and ch:FindFirstChild("HumanoidRootPart") :: BasePart?
		if ch and hum and hrp then
			local arch = ch.Archivable
			ch.Archivable = true
			local ok, cl = pcall(function() return ch:Clone() end)
			ch.Archivable = arch
			local cHum = ok and cl and cl:FindFirstChildOfClass("Humanoid")
			local cRoot = ok and cl and cl:FindFirstChild("HumanoidRootPart") :: BasePart?
			if cl and cHum and cRoot then
				for _, d in ipairs(cl:GetDescendants()) do
					if d:IsA("BaseScript") or d:IsA("Tool") or d:IsA("BillboardGui") or d:IsA("ForceField") then
						d:Destroy()
					elseif d:IsA("BasePart") then
						d.CanCollide = false
						d.CanTouch = false
						d.CanQuery = false
						d.Anchored = false
						d.LocalTransparencyModifier = 0
					elseif d:IsA("Decal") then
						d.LocalTransparencyModifier = 0
					end
				end
				cRoot.Anchored = true
				cHum.DisplayDistanceType = Enum.HumanoidDisplayDistanceType.None
				cHum.HealthDisplayType = Enum.HumanoidHealthDisplayType.AlwaysOff
				pcall(function() cHum.EvaluateStateMachine = false end)
				cl.Parent = folder
				local animator = cHum:FindFirstChildOfClass("Animator") or Instance.new("Animator", cHum)
				-- Black-in qarşısındakı yarımdairədən hücum edirlər (kamera tərəfdən)
				local a = baseAng + (i - (math.min(#list, 6) + 1) / 2) * 0.42
				table.insert(clones, {
					model = cl, ang = a, spin = V(math.random() - 0.5, math.random() - 0.5, math.random() - 0.5) * 9,
					yoff = hum.RigType == Enum.HumanoidRigType.R6 and 3 or (hum.HipHeight + hrp.Size.Y / 2),
					run = loadAnim(animator :: Animator, ch, "run", "RunAnim") or loadAnim(animator :: Animator, ch, "walk", "WalkAnim"),
					delay = (i - 1) * 0.12, running = false,
				})
			end
		end
	end
	local function cloneCF(c, r: number, up: number): CFrame
		local p = center + V(math.cos(c.ang) * r, c.yoff + up, math.sin(c.ang) * r)
		return CFrame.lookAt(p, V(center.X, p.Y, center.Z))
	end

	---------------------------------------------------------------- UI
	local gui = Instance.new("ScreenGui")
	gui.Name = "RoseCutscene"
	gui.IgnoreGuiInset = true
	gui.ResetOnSpawn = false
	gui.DisplayOrder = 74
	gui.Parent = player:WaitForChild("PlayerGui")
	local function frame(color: Color3, z: number): Frame
		local f = Instance.new("Frame")
		f.BackgroundColor3 = color
		f.BorderSizePixel = 0
		f.Size = UDim2.fromScale(1, 1)
		f.ZIndex = z
		f.Parent = gui
		return f
	end
	local topBar = frame(Color3.new(0, 0, 0), 5)
	topBar.Size = UDim2.fromScale(1, 0)
	local botBar = frame(Color3.new(0, 0, 0), 5)
	botBar.AnchorPoint = Vector2.new(0, 1)
	botBar.Position = UDim2.fromScale(0, 1)
	botBar.Size = UDim2.fromScale(1, 0)
	local flash = frame(WHITE, 19)
	flash.BackgroundTransparency = 1
	local fade = frame(Color3.new(0, 0, 0), 20)
	fade.BackgroundTransparency = 1
	local who = Instance.new("TextLabel")
	who.BackgroundTransparency = 1
	who.AnchorPoint = Vector2.new(0.5, 0)
	who.Position = UDim2.fromScale(0.5, 0.76)
	who.Size = UDim2.fromScale(0.5, 0.03)
	who.Font = Enum.Font.Oswald
	who.TextScaled = true
	who.TextColor3 = RGB(210, 140, 255)
	who.TextStrokeTransparency = 0.7
	who.Text = "GOKU BLACK"
	who.TextTransparency = 1
	who.ZIndex = 8
	who.Parent = gui
	local line = Instance.new("TextLabel")
	line.BackgroundTransparency = 1
	line.AnchorPoint = Vector2.new(0.5, 0)
	line.Position = UDim2.fromScale(0.5, 0.8)
	line.Size = UDim2.fromScale(0.72, 0.075)
	line.Font = Enum.Font.Merriweather
	line.TextScaled = true
	line.TextWrapped = true
	line.TextColor3 = RGB(246, 241, 232)
	line.TextStrokeColor3 = RGB(10, 6, 14)
	line.TextStrokeTransparency = 0.7
	line.Text = ""
	line.ZIndex = 8
	line.Parent = gui
	local lineMax = Instance.new("UITextSizeConstraint")
	lineMax.MaxTextSize = 30
	lineMax.Parent = line
	local skip = Instance.new("TextButton")
	skip.Name = "Skip"
	skip.AnchorPoint = Vector2.new(1, 1)
	skip.Position = UDim2.new(1, -20, 1, -20)
	skip.Size = UDim2.fromOffset(110, 38)
	skip.BackgroundColor3 = RGB(25, 20, 30)
	skip.BackgroundTransparency = 0.3
	skip.Font = Enum.Font.GothamBold
	skip.TextSize = 18
	skip.TextColor3 = Color3.new(1, 1, 1)
	skip.Text = "SKIP ▶"
	skip.ZIndex = 9
	skip.Visible = false
	skip.Parent = gui
	Instance.new("UICorner", skip).CornerRadius = UDim.new(0, 8)

	---------------------------------------------------------------- vəziyyət
	local cam = workspace.CurrentCamera
	local fov0 = cam.FieldOfView
	local disabledGuis, coreOff = {}, {}
	local shown = false
	local fired = {}
	local fxParts = {} -- { part, fn }
	local rings, pillar = {}, nil
	local curLine = nil

	local function setChars(hidden: boolean)
		for _, pl in ipairs(Players:GetPlayers()) do
			local ch = pl.Character
			if ch then
				for _, d in ipairs(ch:GetDescendants()) do
					if d:IsA("BasePart") or d:IsA("Decal") then d.LocalTransparencyModifier = hidden and 1 or 0 end
				end
			end
		end
	end

	local function finish()
		if S.done then return end
		S.done = true
		RunService:UnbindFromRenderStep(RENDER)
		setChars(false)
		for _, g in ipairs(disabledGuis) do
			if g.Parent then g.Enabled = true end
		end
		for _, ct in ipairs(coreOff) do pcall(StarterGui.SetCoreGuiEnabled, StarterGui, ct, true) end
		folder:Destroy()
		cc:Destroy()
		bloom:Destroy()
		dof:Destroy()
		cam.CameraType = Enum.CameraType.Custom
		local h = player.Character and player.Character:FindFirstChildOfClass("Humanoid")
		if h then cam.CameraSubject = h end
		cam.FieldOfView = fov0
		topBar.Visible, botBar.Visible, who.Visible, line.Visible, flash.Visible, skip.Visible = false, false, false, false, false, false
		local tw = TweenService:Create(fade, TweenInfo.new(0.8), { BackgroundTransparency = 1 })
		tw.Completed:Connect(function() gui:Destroy() end)
		tw:Play()
		active = nil
	end
	S.finish = finish
	skip.Activated:Connect(function()
		-- yalnız bu oyunçunun görüntüsü: qaralır, cutscene bitir (server fazanı öz vaxtında keçirir)
		if S.skipping or S.done then return end
		S.skipping = true
		fade.BackgroundTransparency = 0
		-- fərdi skip: server bu oyunçunu Phase 2 döyüşünə qoşur (boss Rose olur); qaralıq boss hazır olana qədər qalır
		local r = ReplicatedStorage:FindFirstChild("Remotes") and ReplicatedStorage.Remotes:FindFirstChild("BlackGokuRoseSkip")
		if r and r:IsA("RemoteEvent") then r:FireServer() end
		task.spawn(function()
			local deadline = os.clock() + 6
			repeat task.wait(0.1) until S.done or roseReady() or os.clock() > deadline
			task.wait(0.5)
			if not S.done then finish() end
		end)
	end)

	local function once(key: string, t: number, at: number, fn: () -> ())
		if t >= at and not fired[key] then
			fired[key] = true
			fn()
		end
	end
	local function doFlash(color: Color3, from: number, dur: number)
		flash.BackgroundColor3 = color
		flash.BackgroundTransparency = from
		TweenService:Create(flash, TweenInfo.new(dur, Enum.EasingStyle.Quad, Enum.EasingDirection.Out), { BackgroundTransparency = 1 }):Play()
	end
	local function burst(pos: Vector3, r: number, color: Color3, dur: number)
		local ball = part(folder, color, V(2, 2, 2), CFrame.new(pos), { Shape = Enum.PartType.Ball, Transparency = 0.15 })
		TweenService:Create(ball, TweenInfo.new(dur, Enum.EasingStyle.Quad, Enum.EasingDirection.Out), { Size = V(r * 2, r * 2, r * 2), Transparency = 1 }):Play()
		Debris:AddItem(ball, dur + 0.05)
		local ring = part(folder, color, V(0.6, 4, 4), CFrame.new(center + V(0, 0.4, 0)) * AXIS_Y, { Shape = Enum.PartType.Cylinder, Transparency = 0.15 })
		TweenService:Create(ring, TweenInfo.new(dur, Enum.EasingStyle.Quad, Enum.EasingDirection.Out), { Size = V(0.3, r * 2.6, r * 2.6), Transparency = 1 }):Play()
		Debris:AddItem(ring, dur + 0.05)
	end
	local function lightning(p0: Vector3, size: number, color: Color3)
		local dir = V(math.random() - 0.5, math.random() - 0.2, math.random() - 0.5).Unit
		for _ = 1, 4 do
			dir = (dir + V(math.random() - 0.5, math.random() - 0.5, math.random() - 0.5)).Unit
			local p1 = p0 + dir * (size * (0.4 + math.random() * 0.6))
			local seg = part(folder, math.random() < 0.6 and color or WHITE, V(0.25, 0.25, (p1 - p0).Magnitude), CFrame.lookAt((p0 + p1) / 2, p1))
			Debris:AddItem(seg, 0.07)
			p0 = p1
		end
	end
	local function shakeCF(intensity: number, t: number): CFrame
		if intensity <= 0 then return CFrame.identity end
		local nz = math.noise
		return CFrame.new(nz(t * 18, 1.3) * intensity, nz(t * 18, 2.7) * intensity, 0) * CFrame.Angles(0, 0, nz(t * 14, 3.1) * intensity * 0.02)
	end
	-- zərbə titrəmələri (sönən impulslar)
	local impulses = {}
	local function impulse(t0: number, amp: number, dur: number) table.insert(impulses, { t0, amp, dur }) end
	local function impulseAt(t: number): number
		local sum = 0
		for _, im in ipairs(impulses) do
			local k = (t - im[1]) / im[3]
			if k >= 0 and k < 1 then sum += im[2] * (1 - k) ^ 2 end
		end
		return sum
	end
	-- yer səviyyəsində genişlənən halqa
	local function groundRing(pos: Vector3, r: number, color: Color3, dur: number, thick: number?)
		local ring = part(folder, color, V(thick or 0.6, 4, 4), CFrame.new(pos) * AXIS_Y, { Shape = Enum.PartType.Cylinder, Transparency = 0.1 })
		TweenService:Create(ring, TweenInfo.new(dur, Enum.EasingStyle.Quart, Enum.EasingDirection.Out), { Size = V(0.2, r * 2, r * 2), Transparency = 1 }):Play()
		Debris:AddItem(ring, dur + 0.05)
	end
	-- ForceField günbəz (spiritual pressure / partlayış dalğası)
	local function dome(pos: Vector3, r: number, color: Color3, dur: number)
		local d = part(folder, color, V(4, 4, 4), CFrame.new(pos), { Shape = Enum.PartType.Ball, Material = Enum.Material.ForceField, Transparency = 0 })
		TweenService:Create(d, TweenInfo.new(dur, Enum.EasingStyle.Quart, Enum.EasingDirection.Out), { Size = V(r * 2, r * 2, r * 2), Transparency = 1 }):Play()
		Debris:AddItem(d, dur + 0.05)
	end
	-- havada uçan toz buludu
	local function dustBurst(pos: Vector3, n: number, speed: number, color: Color3?)
		local holder = part(folder, Color3.new(), V(6, 1, 6), CFrame.new(pos), { Transparency = 1 })
		local e = Instance.new("ParticleEmitter")
		e.Texture = "rbxasset://textures/particles/smoke_main.dds"
		e.Color = ColorSequence.new(color or RGB(120, 100, 115), RGB(70, 60, 70))
		e.Size = NumberSequence.new({ NumberSequenceKeypoint.new(0, 3), NumberSequenceKeypoint.new(1, 10) })
		e.Transparency = NumberSequence.new({ NumberSequenceKeypoint.new(0, 0.45), NumberSequenceKeypoint.new(1, 1) })
		e.Lifetime = NumberRange.new(1.2, 2.2)
		e.Speed = NumberRange.new(speed * 0.6, speed)
		e.Drag = 3
		e.SpreadAngle = Vector2.new(180, 8)
		e.EmissionDirection = Enum.NormalId.Front
		e.Rotation = NumberRange.new(0, 360)
		e.RotSpeed = NumberRange.new(-50, 50)
		e.Rate = 0
		e.Parent = holder
		e:Emit(n)
		Debris:AddItem(holder, 2.5)
	end
	-- qopub uçan qaya parçaları
	local function debris(pos: Vector3, n: number, dist: number, dur: number)
		for _ = 1, n do
			local a = math.random() * math.pi * 2
			local sz = 0.8 + math.random() * 2.4
			local rock = part(folder, RGB(70, 58, 64):Lerp(RGB(40, 34, 40), math.random()), V(sz, sz * 0.8, sz), CFrame.new(pos), { Material = Enum.Material.Slate })
			local d = dist * (0.5 + math.random() * 0.6)
			TweenService:Create(rock, TweenInfo.new(dur, Enum.EasingStyle.Quad, Enum.EasingDirection.Out), {
				CFrame = CFrame.new(pos + V(math.cos(a) * d, 6 + math.random() * 14, math.sin(a) * d)) * CFrame.Angles(math.random() * 6, math.random() * 6, 0), Transparency = 1,
			}):Play()
			Debris:AddItem(rock, dur + 0.05)
		end
	end
	-- enerji zərrələri hədəfə doğru çəkilir
	local function converge(target: Vector3, radius: number, color: Color3, dur: number)
		local dir = V(math.random() - 0.5, math.random() - 0.3, math.random() - 0.5)
		if dir.Magnitude < 0.05 then dir = V(1, 0, 0) end
		local from = target + dir.Unit * radius * (0.6 + math.random() * 0.5)
		local sz = 0.25 + math.random() * 0.45
		local p = part(folder, math.random() < 0.3 and WHITE or color, V(sz, sz, sz * 6), CFrame.lookAt(from, target), { Transparency = 0.15 })
		TweenService:Create(p, TweenInfo.new(dur, Enum.EasingStyle.Quad, Enum.EasingDirection.In), { CFrame = CFrame.lookAt(target, target + (target - from)), Size = V(0.1, 0.1, sz * 10), Transparency = 0.6 }):Play()
		Debris:AddItem(p, dur)
	end
	-- kameraya baxan xaç partlayışı
	local function crossBlast(pos: Vector3, size: number, color: Color3, dur: number)
		local face = CFrame.lookAt(pos, cam.CFrame.Position)
		for i = 1, 2 do
			local slab = part(folder, i == 1 and color or WHITE, V(1, 1, 0.3), face * CFrame.Angles(0, 0, i == 1 and 0 or math.pi / 2), { Transparency = 0.05 })
			TweenService:Create(slab, TweenInfo.new(dur, Enum.EasingStyle.Quart, Enum.EasingDirection.Out), { Size = V(size * 2.4, size * 0.12, 0.3), Transparency = 1 }):Play()
			Debris:AddItem(slab, dur + 0.05)
		end
		local core = part(folder, WHITE, V(2, 2, 2), CFrame.new(pos), { Shape = Enum.PartType.Ball, Transparency = 0 })
		TweenService:Create(core, TweenInfo.new(dur * 0.7, Enum.EasingStyle.Quart, Enum.EasingDirection.Out), { Size = V(size, size, size) * 0.6, Transparency = 1 }):Play()
		Debris:AddItem(core, dur)
	end
	-- yerdə çəhrayı enerji çatları
	local cracks = {}
	local function makeCracks()
		for c = 1, 14 do
			local a = c / 14 * math.pi * 2 + (math.random() - 0.5) * 0.35
			local px, pz = center.X + math.cos(a) * 3, center.Z + math.sin(a) * 3
			for k = 1, 5 do
				a += (math.random() - 0.5) * 0.8
				local len = 3 + math.random() * 3
				local nx, nz = px + math.cos(a) * len, pz + math.sin(a) * len
				local mid = V((px + nx) / 2, center.Y + 0.15, (pz + nz) / 2)
				local p = part(folder, ROSE, V(0.5 - k * 0.07, 0.1, len), CFrame.lookAt(mid, V(nx, mid.Y, nz)), { Transparency = 1 })
				table.insert(cracks, { p = p, at = 18.2 + k * 0.35 + c * 0.03, ph = math.random() * 6 })
				px, pz = nx, nz
			end
		end
	end
	-- işıq kürəsi (transformasiyanın sonunda Black-i bürüyür)
	local orb, orbCore = nil, nil

	local function show()
		shown = true
		folder.Parent = workspace
		cc.Parent = Lighting
		bloom.Parent = Lighting
		dof.Parent = Lighting
		for _, g in ipairs(player.PlayerGui:GetChildren()) do
			if g:IsA("ScreenGui") and g ~= gui and g ~= sakuraGui and g.Enabled then
				g.Enabled = false
				table.insert(disabledGuis, g)
			end
		end
		for _, ct in ipairs({ Enum.CoreGuiType.PlayerList, Enum.CoreGuiType.Backpack, Enum.CoreGuiType.Health }) do
			local ok, en = pcall(StarterGui.GetCoreGuiEnabled, StarterGui, ct)
			if ok and en then
				pcall(StarterGui.SetCoreGuiEnabled, StarterGui, ct, false)
				table.insert(coreOff, ct)
			end
		end
		cam.CameraType = Enum.CameraType.Scriptable
		TweenService:Create(topBar, TweenInfo.new(0.5), { Size = UDim2.fromScale(1, 0.1) }):Play()
		TweenService:Create(botBar, TweenInfo.new(0.5), { Size = UDim2.fromScale(1, 0.1) }):Play()
	end

	local function setLine(t: number)
		local found = nil
		for _, l in ipairs(LINES) do
			if t >= l.at and t < l.to then found = l break end
		end
		if found ~= curLine then
			curLine = found
			if found then
				line.Text = found.text
				line.Font = found.big and Enum.Font.Oswald or Enum.Font.Merriweather
				lineMax.MaxTextSize = found.big and 46 or 30
				line.TextColor3 = found.rose and RGB(255, 190, 225) or (found.big and RGB(255, 225, 245) or RGB(246, 241, 232))
				who.Text = found.rose and "GOKU BLACK  ·  SUPER SAIYAN ROSÉ" or "GOKU BLACK"
				who.TextColor3 = found.rose and ROSE or RGB(210, 140, 255)
			else
				line.Text = ""
			end
		end
		if found then
			line.MaxVisibleGraphemes = math.floor((t - found.at) * (found.big and 30 or 40))
			local a = math.max(1 - prog(t, found.at, found.at + 0.2), prog(t, found.to - 0.3, found.to))
			line.TextTransparency, who.TextTransparency = a, a
			line.TextStrokeTransparency = 0.7 + 0.3 * a
		else
			line.TextTransparency, who.TextTransparency = 1, 1
		end
	end

	---------------------------------------------------------------- hər kadr
	local function step()
		if S.done then return end
		if S.skipping then fade.BackgroundTransparency = 0; return end
		local t = os.clock() - start
		if t < 0.6 then
			fade.BackgroundTransparency = 1 - prog(t, 0, 0.6)
			return
		end
		if not shown then show() end
		if t < 1.2 then
			fade.BackgroundTransparency = prog(t, 0.7, 1.2)
		elseif t >= DUR - 0.6 then
			fade.BackgroundTransparency = 1 - prog(t, DUR - 0.6, DUR)
		else
			fade.BackgroundTransparency = 1
		end
		if t >= DUR then
			finish()
			return
		end
		skip.Visible = t > 1.2 and t < DUR - 0.6
		setChars(true)

		---------------------------------------------------------------- klonlar
		-- 1.2-4.2 qaçış, 4.2-4.6 sıçrayış, 4.6-7.6 slow motion (yumruq üzdən bir neçə stud aralı), 7.6-9.5 pressure ilə uçurlar,
		-- 41.8+ geri qayıdırıq, 43.9 slash-dan sağa Instant Transmission
		local nC = #clones
		local myPos = nil
		for ci, c in ipairs(clones) do
			if t >= 41.8 then
				if not c.back then
					c.back = true
					if c.running and c.run then c.run:Stop(0.1) c.running = false end
					c.model.Parent = folder
				end
				local lat = (ci - (nC + 1) / 2) * 5
				local p = center + slashDir * 48 + slashRight * lat
				if t >= 43.9 then
					if not c.dodged then
						c.dodged = true
						local from = p + V(0, c.yoff, 0)
						local fl = part(folder, WHITE, V(3, 3, 3), CFrame.new(from), { Shape = Enum.PartType.Ball, Transparency = 0.1 })
						TweenService:Create(fl, TweenInfo.new(0.3), { Size = V(12, 12, 12), Transparency = 1 }):Play()
						Debris:AddItem(fl, 0.35)
						local to = p + slashRight * 34 + V(0, c.yoff, 0)
						local fl2 = part(folder, RGB(150, 220, 255), V(3, 3, 3), CFrame.new(to), { Shape = Enum.PartType.Ball, Transparency = 0.1 })
						TweenService:Create(fl2, TweenInfo.new(0.35), { Size = V(10, 10, 10), Transparency = 1 }):Play()
						Debris:AddItem(fl2, 0.4)
					end
					p += slashRight * 34
				end
				local pos = p + V(0, c.yoff, 0)
				c.model:PivotTo(CFrame.lookAt(pos, V(center.X, pos.Y, center.Z)))
			elseif c.model.Parent then
				local lag = c.delay * 14
				local rLunge = 12 + c.delay * 4
				local face = 5.6 * s - c.yoff -- boss böyükdür: üzünün hündürlüyünə tullanırıq (əvvəl dizinə qədər idi)
				if t < 4.2 then
					local k = clamp01((t - 1.2) / 3.0)
					c.model:PivotTo(cloneCF(c, 60 - 44 * (k ^ 1.2) + lag, 0))
					if t >= 1.2 and not c.running and c.run then
						c.running = true
						c.run:Play(0.15)
						c.run:AdjustSpeed(1.5)
					end
				elseif t < 7.6 then
					local r, up
					if t < 4.6 then
						local k = (t - 4.2) / 0.4
						r = (16 + lag) + (rLunge - (16 + lag)) * k
						up = face * math.sin(k * math.pi * 0.5)
					else
						local k = (t - 4.6) / 3.0
						r = rLunge - 1.3 * k
						up = face + 0.4 * k
						if t >= 6.1 then r += 16 end -- göz close-up: kameranın arxasında qalırıq
						if not c.slow and c.run then
							c.slow = true
							c.run:AdjustSpeed(0.05)
						end
					end
					c.model:PivotTo(cloneCF(c, r, up) * CFrame.Angles(-0.35, 0, 0))
				else
					if c.running and c.run then c.run:Stop(0.1) c.running = false end
					local k = clamp01((t - 7.6) / 1.9)
					-- ilk anlar hələ yavaş (slow-motion çıxışı), sonra sürətlə uçurlar
					local e = k < 0.08 and k * 0.25 or (0.02 + 0.98 * (1 - (1 - (k - 0.08) / 0.92) ^ 2.2))
					local cf = cloneCF(c, rLunge - 1.3 + 150 * e, face + 0.4 + 40 * math.sin(k * math.pi * 0.55))
					c.model:PivotTo(cf * CFrame.Angles(0.5 + c.spin.X * e, c.spin.Y * e, c.spin.Z * e))
					if k >= 1 then c.model.Parent = nil end
				end
			end
			if ci == 1 then myPos = c.model:GetPivot().Position end
		end

		---------------------------------------------------------------- Black / Rose: poza + yüksəlmə + eniş
		local lift = 0
		if t >= 21.0 and t < 25.5 then
			lift = 22 * smooth((t - 21.0) / 4.5)
		elseif t >= 25.5 and t < 29.6 then
			lift = 22 + math.sin((t - 25.5) * 2.2) * 0.6
		elseif t >= 29.6 and t < 34.4 then
			lift = (22 + math.sin((t - 25.5) * 2.2) * 0.6 * (1 - prog(t, 29.6, 31))) * (1 - smooth((t - 29.6) / 4.8))
		end
		local function tremble(p, amp: number)
			p = table.clone(p)
			p.chest = p.chest + V(math.sin(t * 41) * 0.03 * amp, math.sin(t * 29) * 0.02 * amp, 0)
			p.head = p.head + V(math.sin(t * 37) * 0.05 * amp, 0, math.sin(t * 23) * 0.03 * amp)
			p.uaR = p.uaR + V(math.sin(t * 33) * 0.04 * amp, 0, 0)
			p.uaL = p.uaL + V(math.sin(t * 31) * 0.04 * amp, 0, 0)
			return p
		end
		local base = feet * CFrame.new(0, lift, 0)
		local lookR = CFrame.lookAt(center, center + slashDir)
		if t < 28.0 then
			local bp
			if t < 4.6 then
				bp = P.Stand
			elseif t < 7.3 then
				bp = lerpPose(P.Stand, P.Glance, prog(t, 5.6, 6.6))
			elseif t < 9.8 then
				bp = lerpPose(P.Glance, P.Pressure, prog(t, 7.3, 7.6))
			elseif t < 15.1 then
				bp = lerpPose(P.Pressure, P.Stand, prog(t, 9.8, 10.5))
			elseif t < 17.6 then
				bp = lerpPose(P.Stand, P.Point, prog(t, 15.1, 15.6))
			elseif t < 20.5 then
				bp = tremble(lerpPose(P.Point, P.Gather, prog(t, 17.6, 18.3)), 0.6 + prog(t, 18, 20.5))
			elseif t < 26.0 then
				bp = tremble(lerpPose(P.Gather, P.Scream, prog(t, 20.5, 20.8)), 1.6)
			else
				bp = tremble(lerpPose(P.Scream, P.Spread, prog(t, 26.0, 26.8)), 1.0)
			end
			bPose.Apply(bp, base)
			blk.PrimaryPart.CFrame = base * CFrame.new(0, 2.8 * s, 0)
			-- saç çəhrayılaşır (və ya MeshPart modeldə Rosé Highlight parlayır)
			if t >= 22 then
				local k = prog(t, 22, 25.5)
				for p, col in pairs(hairParts) do
					p.Color = col:Lerp(ROSE, k)
					if k > 0.6 and p.Material ~= Enum.Material.Neon then p.Material = Enum.Material.Neon end
				end
				if blkRoseGlow then
					blkRoseGlow.FillTransparency = 1 - 0.72 * k
					blkRoseGlow.OutlineTransparency = 1 - 0.9 * k
				end
			end
			if t < 4.6 then
				blkAura.Rate = 18
			elseif t < 7.6 then
				blkAura.Rate = 6
			elseif t < 9.8 then
				blkAura.Rate = 120 - 90 * prog(t, 7.6, 9.8)
			elseif t < 17.6 then
				blkAura.Rate = 18
			elseif t < 20.5 then
				blkAura.Rate = 40
			else
				blkAura.Rate = 95
			end
			if t >= 20.5 then
				local ck = prog(t, 20.5, 25)
				blkAura.Color = ColorSequence.new(KI:Lerp(ROSE, ck), KI_DARK:Lerp(ROSE_CORE, ck))
				light.Color = KI:Lerp(ROSE, ck)
				light.Brightness = 0.5 + 3 * prog(t, 20.5, 27.9)
				light.Range = 40 + 30 * ck
			end
		else
			local rp
			if t < 34.4 then
				rp = lerpPose(P.Descend, P.Stand, prog(t, 33.6, 34.4))
				rp = table.clone(rp)
				rp.uaR = rp.uaR + V(0, 0, math.sin(t * 1.3) * 0.06)
				rp.uaL = rp.uaL - V(0, 0, math.sin(t * 1.3) * 0.06)
			elseif t < 38.6 then
				rp = lerpPose(P.Stand, P.RoseReveal, prog(t, 35.0, 35.8))
			elseif t < 39.6 then
				rp = lerpPose(P.RoseReveal, P.Summon, prog(t, 38.6, 39.1))
			elseif t < 42.0 then
				rp = lerpPose(P.Summon, P.Hold, prog(t, 40.4, 40.9))
			elseif t < 43.6 then
				rp = tremble(lerpPose(P.Hold, P.ScytheUp, prog(t, 42.0, 42.5)), 1.2)
			else
				rp = lerpPose(P.ScytheUp, P.ScytheDown, prog(t, 43.6, 43.75))
			end
			-- Rose slash istiqamətinə dönür
			if t >= 38.4 then
				base = base:Lerp(CFrame.lookAt(base.Position, base.Position + slashDir), prog(t, 38.4, 38.9))
			end
			rPose.Apply(rp, base)
			rose.PrimaryPart.CFrame = base * CFrame.new(0, 2.8 * s, 0)
			roseLight.Brightness = (t >= 42 and t < 44) and 0.6 or (0.05 + 1.2 * (1 - prog(t, 28, 31)))
		end
		local bChest = (base * CFrame.new(0, 4.6 * s, 0)).Position
		local bHead = (base * CFrame.new(0, 5.9 * s, 0)).Position

		---------------------------------------------------------------- hadisələr
		-- 1) rush / slow motion / spiritual pressure
		once("slow", t, 4.6, function()
			score:sfx("bass", { pitch = 0.7 }) score:loop("throb", { vol = 0.9 })
			doFlash(WHITE, 0.75, 0.3)
			impulse(4.6, 0.35, 0.3)
			TweenService:Create(topBar, TweenInfo.new(0.3), { Size = UDim2.fromScale(1, 0.14) }):Play()
			TweenService:Create(botBar, TweenInfo.new(0.3), { Size = UDim2.fromScale(1, 0.14) }):Play()
		end)
		once("eyes", t, 6.7, function()
			score:sfx("zap", { vol = 0.8 }) score:fade("throb", 0, 0.5)
			doFlash(KI, 0.85, 0.35)
			local g = part(folder, KI, V(1, 1, 1), CFrame.new(bHead), { Shape = Enum.PartType.Ball, Transparency = 0.2 })
			TweenService:Create(g, TweenInfo.new(0.5), { Size = V(6, 6, 6) * s, Transparency = 1 }):Play()
			Debris:AddItem(g, 0.55)
		end)
		once("pressure", t, 7.6, function()
			score:sfx("explosion") score:sfx("debris") score:loop("rumble", { vol = 0.8 })
			TweenService:Create(topBar, TweenInfo.new(0.25), { Size = UDim2.fromScale(1, 0.1) }):Play()
			TweenService:Create(botBar, TweenInfo.new(0.25), { Size = UDim2.fromScale(1, 0.1) }):Play()
			doFlash(RGB(230, 200, 255), 0.2, 0.6)
			dome(bHead - V(0, 2 * s, 0), 95, KI, 1.1)
			dome(center, 55, KI_DARK, 0.7)
			groundRing(center + V(0, 0.4, 0), 85, KI, 0.9, 1)
			dustBurst(center + V(0, 1, 0), 60, 75)
			debris(center, 16, 60, 1.2)
			impulse(7.6, 2.2, 1.4)
		end)
		once("pressure2", t, 7.75, function() groundRing(center + V(0, 0.5, 0), 70, WHITE, 0.8) end)
		once("pressure3", t, 7.9, function() groundRing(center + V(0, 0.6, 0), 55, KI_DARK, 0.8, 1.4) end)
		once("enough", t, 10.6, function()
			score:sfx("kiBlast") score:sfx("deepHit") score:fade("rumble", 0.35, 1)
			doFlash(RGB(200, 120, 255), 0.6, 0.4)
			dome(center + V(0, 4, 0), 30, KI, 0.5)
			impulse(10.6, 0.9, 0.6)
		end)

		-- 2) Rose transformasiyası
		once("gather", t, 17.6, function()
			score:sfx("groundCrack") score:sfx("powerUp") score:fade("rumble", 1, 1.5) score:music("rose", { sync = os.clock() + 10.4, fade = 4 }) -- the song peaks on the 28.0 explosion
			makeCracks()
			impulse(17.6, 0.4, 1)
		end)
		for _, cr in ipairs(cracks) do
			if t >= cr.at then
				local fadeOut = prog(t, 29.6, 31)
				cr.p.Transparency = 0.1 + 0.3 * (0.5 + 0.5 * math.sin(t * 6 + cr.ph)) + 0.6 * fadeOut
				cr.p.Color = (t < 20.5 and KI or ROSE):Lerp(WHITE, 0.15 * math.sin(t * 9 + cr.ph))
			end
		end
		-- enerji zərrələri bədənə çəkilir
		if (t >= 18 and t < 20.5) or (t >= 25.8 and t < 27.9) then
			for _ = 1, 2 do
				if math.random() < 0.7 then converge(bChest, 34, t < 20.5 and KI or ROSE, 0.55 + math.random() * 0.3) end
			end
		end
		once("ignite", t, 20.5, function()
			score:sfx("fireWhoosh") score:sfx("explosion", { vol = 0.8 }) score:loop("crackle")
			doFlash(ROSE, 0.3, 0.5)
			dome(center, 50, ROSE, 0.8)
			groundRing(center + V(0, 0.4, 0), 60, ROSE, 1.0, 1)
			dustBurst(center + V(0, 1, 0), 50, 60, RGB(150, 110, 140))
			debris(center, 12, 40, 1.4)
			impulse(20.5, 1.6, 1.0)
			pillar = part(folder, ROSE, V(1, 6 * s, 6 * s), CFrame.new(center) * AXIS_Y, { Shape = Enum.PartType.Cylinder, Transparency = 0.45 })
			for i = 1, 3 do
				rings[i] = part(folder, i == 2 and WHITE or ROSE, V(0.5, (4 + i * 1.6) * s, (4 + i * 1.6) * s), CFrame.new(center), { Shape = Enum.PartType.Cylinder, Transparency = 0.3 })
			end
		end)
		-- işıq partlayışları (21-27.6, hər 0.55 san)
		if t >= 21 and t < 27.6 then
			local idx = math.floor((t - 21) / 0.55)
			if S.boom ~= idx then
				S.boom = idx
				local off = V(math.random() - 0.5, math.random() - 0.3, math.random() - 0.5)
				local pos = bChest + (off.Magnitude > 0.05 and off.Unit or V(0, 1, 0)) * (4 + math.random() * 8) * s * 0.5
				local col = idx % 3 == 0 and WHITE or (idx % 3 == 1 and ROSE or ROSE_CORE)
				local r = 8 + math.random() * 10
				local ball = part(folder, col, V(1, 1, 1), CFrame.new(pos), { Shape = Enum.PartType.Ball, Transparency = 0.05 })
				TweenService:Create(ball, TweenInfo.new(0.45, Enum.EasingStyle.Quart, Enum.EasingDirection.Out), { Size = V(r, r, r), Transparency = 1 }):Play()
				Debris:AddItem(ball, 0.5)
				crossBlast(pos, r * 1.6, ROSE, 0.4)
				doFlash(col, 0.8, 0.25)
				impulse(t, 0.6, 0.35)
				if idx % 2 == 0 then groundRing(center + V(0, 0.4, 0), 30 + math.random() * 30, ROSE, 0.7) end
			end
		end
		if pillar and t < 28 then
			local k = prog(t, 20.5, 21.6)
			local h = 300 * k
			local w = (4 + 0.6 * math.sin(t * 30)) * s * (0.6 + 0.4 * k) * (1 - 0.7 * prog(t, 26, 27.8))
			pillar.Size = V(h, w, w)
			pillar.CFrame = CFrame.new(center + V(0, h / 2, 0)) * AXIS_Y
			pillar.Color = KI:Lerp(ROSE, prog(t, 20.5, 24))
			local shrink = 1 - 0.6 * prog(t, 26, 27.8)
			for i, r in ipairs(rings) do
				local d = (4 + i * 1.6) * s * shrink
				r.Size = V(0.5, d, d)
				r.CFrame = CFrame.new(bChest + V(0, (i - 2) * 2 * s * shrink, 0)) * CFrame.Angles(t * (2 + i), t * (3 - i), 0) * AXIS_Y
			end
			if math.random() < 0.7 then lightning(bChest + V(math.random() - 0.5, math.random() - 0.5, math.random() - 0.5) * 3 * s, 3 * s, ROSE) end
			-- yerdən qalxan qayalar
			if math.random() < 0.4 then
				local a, r = math.random() * math.pi * 2, 20 + math.random() * 34 -- bossun içindən keçməsin
				local sz = 1 + math.random() * 3
				local rock = part(folder, RGB(64, 52, 60), V(sz, sz, sz), CFrame.new(center + V(math.cos(a) * r, 0, math.sin(a) * r)), { Material = Enum.Material.Slate })
				TweenService:Create(rock, TweenInfo.new(2.2, Enum.EasingStyle.Sine), { CFrame = rock.CFrame * CFrame.new(0, 30 + math.random() * 30, 0) * CFrame.Angles(math.random() * 3, math.random() * 3, 0), Transparency = 1 }):Play()
				Debris:AddItem(rock, 2.3)
			end
		end
		-- işıq kürəsi Black-i bürüyür (26-28)
		once("orb", t, 26, function()
			score:sfx("powerUp", { pitch = 1.1 })
			orb = part(folder, ROSE, V(1, 1, 1), CFrame.new(bChest), { Shape = Enum.PartType.Ball, Transparency = 0.35 })
			orbCore = part(folder, WHITE, V(1, 1, 1), CFrame.new(bChest), { Shape = Enum.PartType.Ball, Transparency = 0.2 })
		end)
		if orb and t < 28 then
			local k = prog(t, 26, 27.9)
			local d = (2 + 7 * k) * s * (1 + 0.05 * math.sin(t * 40))
			orb.Size = V(d, d, d)
			orb.CFrame = CFrame.new(bChest)
			orbCore.Size = V(d, d, d) * (0.55 + 0.3 * k)
			orbCore.CFrame = CFrame.new(bChest)
		end
		once("explode", t, 28.0, function()
			score:sfx("cosmicBoom") score:sfx("bass") score:fade("rumble", 0, 1.5) score:fade("crackle", 0.4, 1)
			doFlash(WHITE, 0, 1.6)
			crossBlast(bChest, 170, ROSE, 1.4)
			dome(bChest, 170, ROSE, 1.6)
			dome(center, 90, WHITE, 0.9)
			groundRing(center + V(0, 0.4, 0), 150, ROSE, 1.4, 1.2)
			groundRing(center + V(0, 0.6, 0), 230, WHITE, 1.8)
			debris(center, 24, 90, 1.6)
			dustBurst(center + V(0, 1, 0), 90, 110, RGB(200, 140, 180))
			impulse(28.0, 3, 2)
			if pillar then pillar:Destroy() pillar = nil end
			for _, r in ipairs(rings) do r:Destroy() end
			rings = {}
			-- göyə nəhəng işıq sütunu, yavaş sönür
			local beam = part(folder, ROSE, V(420, 40, 40), CFrame.new(center + V(0, 210, 0)) * AXIS_Y, { Shape = Enum.PartType.Cylinder, Transparency = 0.15 })
			TweenService:Create(beam, TweenInfo.new(2.6, Enum.EasingStyle.Quad, Enum.EasingDirection.In), { Size = V(420, 3, 3), Transparency = 1 }):Play()
			Debris:AddItem(beam, 2.7)
			if orb then
				TweenService:Create(orb, TweenInfo.new(1.8, Enum.EasingStyle.Quad, Enum.EasingDirection.In), { Size = orb.Size * 1.4, Transparency = 1 }):Play()
				TweenService:Create(orbCore, TweenInfo.new(1.6, Enum.EasingStyle.Quad, Enum.EasingDirection.In), { Size = orbCore.Size * 0.6, Transparency = 1 }):Play()
				Debris:AddItem(orb, 1.9)
				Debris:AddItem(orbCore, 1.7)
			end
			blk:Destroy()
			for p, t0 in pairs(roseT) do
				if not p.Name:match("^Scythe") then p.Transparency = t0 end
			end
			roseAura.Rate = 40
			-- Rose-un ətrafında süzülən sakura ləçəkləri
			local pe = Instance.new("ParticleEmitter")
			pe.Color = ColorSequence.new(RGB(255, 190, 220), RGB(255, 140, 195))
			pe.LightEmission = 0.3
			pe.Size = NumberSequence.new(0.35 * s, 0.25 * s)
			pe.Transparency = NumberSequence.new({ NumberSequenceKeypoint.new(0, 1), NumberSequenceKeypoint.new(0.15, 0.1), NumberSequenceKeypoint.new(1, 1) })
			pe.Lifetime = NumberRange.new(2.5, 4)
			pe.Speed = NumberRange.new(2, 6)
			pe.SpreadAngle = Vector2.new(180, 180)
			pe.Acceleration = V(0, -1.5, 0)
			pe.Rotation = NumberRange.new(0, 360)
			pe.RotSpeed = NumberRange.new(-180, 180)
			pe.Rate = 22
			pe.Parent = rose.PrimaryPart
			S.petals = pe
			-- Rose-un ətrafında spiral şəklində fırlanan ləçək burulğanı (3D hissələr)
			S.swirl = {}
			local PC = { RGB(255, 183, 213), RGB(255, 150, 200), RGB(255, 215, 232), RGB(255, 120, 180) }
			for i = 1, 70 do
				local w = (0.35 + math.random() * 0.3) * s * 0.5
				local p = part(folder, PC[(i - 1) % #PC + 1], V(w, 0.05, w * 0.62), CFrame.new(center), {
					Material = Enum.Material.SmoothPlastic, Transparency = 1,
				})
				table.insert(S.swirl, {
					p = p, ph = math.random() * math.pi * 2, w = 1.1 + math.random() * 1.4,
					r = (2.2 + math.random() * 3.2) * s, h0 = math.random(), climb = 0.12 + math.random() * 0.2,
					spin = V(math.random() - 0.5, math.random() - 0.5, math.random() - 0.5) * 8, wob = math.random() * 6,
				})
			end
		end)
		-- ləçək burulğanı: 28.3-dən görünür, enişdə Rose-u sarır, yerə enəndə açılır, 38.6-dan sonra yavaş söner
		if S.swirl then
			local vis = prog(t, 28.3, 29.6) * (1 - 0.65 * prog(t, 38.6, 40.5))
			local open = 1 + 0.6 * prog(t, 34.4, 35.2) -- yerə enəndə burulğan genişlənir
			local root = base.Position
			for _, q in ipairs(S.swirl) do
				local a = q.ph + t * q.w
				local hk = (q.h0 + t * q.climb) % 1 -- aşağıdan yuxarı spiral qalxır, təkrarlanır
				local r = q.r * open * (0.75 + 0.35 * math.sin(hk * math.pi))
				local pos = root + V(math.cos(a) * r, (0.3 + hk * 7.2) * s, math.sin(a) * r)
				q.p.CFrame = CFrame.new(pos) * CFrame.Angles(q.spin.X * t, q.spin.Y * t + a, q.spin.Z * t)
				-- ucda (yuxarıda/aşağıda) solur ki, təkrarlanma görünməsin
				local edge = math.min(hk / 0.12, (1 - hk) / 0.12, 1)
				q.p.Transparency = 1 - vis * edge * 0.95
			end
		end

		-- 3) Rose yavaş-yavaş enir
		once("sakura", t, 29.0, function() startSakura(DUR - 29.0 + 3) end)
		once("land", t, 34.4, function()
			score:sfx("deepHit") score:sfx("debris", { vol = 0.7 })
			doFlash(ROSE, 0.6, 0.6)
			groundRing(center + V(0, 0.3, 0), 40, ROSE, 1.0, 0.8)
			groundRing(center + V(0, 0.4, 0), 25, WHITE, 0.7)
			dustBurst(center + V(0, 1, 0), 30, 40, RGB(255, 190, 220))
			impulse(34.4, 0.6, 0.5)
			if S.petals then S.petals:Emit(60) S.petals.Rate = 10 end
		end)

		-- 4) Divine Scythe: enerji əldə toplanır, hissə-hissə formalaşır
		local grip = scythe[3].p.Position
		if t >= 38.8 and t < 39.8 and math.random() < 0.85 then
			converge(grip, 9 * s * 0.5, ROSE, 0.4 + math.random() * 0.2)
		end
		once("summon", t, 38.8, function()
			score:sfx("magic") score:sfx("zap")
			local g = part(folder, ROSE, V(1, 1, 1), CFrame.new(grip), { Shape = Enum.PartType.Ball, Transparency = 0.1 })
			TweenService:Create(g, TweenInfo.new(1.0), { Size = V(2.2, 2.2, 2.2) * s * 0.5 }):Play()
			Debris:AddItem(g, 1.0)
		end)
		if t >= 39.6 then
			local k = (t - 39.6) / 1.2
			for _, e in ipairs(scythe) do
				if not e.shown and k >= e.ord then
					e.shown = true
					TweenService:Create(e.p, TweenInfo.new(0.15, Enum.EasingStyle.Quad, Enum.EasingDirection.Out), { Transparency = e.tr }):Play()
					if e.p.Name == "ScytheBlade" or e.p.Name == "ScytheNeck" then
						local sp = part(folder, WHITE, V(0.5, 0.5, 0.5), CFrame.new(e.p.Position), { Shape = Enum.PartType.Ball, Transparency = 0.1 })
						TweenService:Create(sp, TweenInfo.new(0.3), { Size = V(3, 3, 3), Transparency = 1 }):Play()
						Debris:AddItem(sp, 0.32)
					end
				end
			end
			scytheLight.Brightness = (t >= 42 and t < 44) and 2 or 0.9 * prog(t, 39.6, 40.8)
		end
		once("formed", t, 40.8, function()
			score:sfx("sparkle", { pitch = 0.8 }) score:sfx("ding", { pitch = 0.7 })
			doFlash(ROSE, 0.7, 0.4)
			scytheSparks.Rate = 30
			impulse(40.8, 0.4, 0.4)
			if scytheTip then
				local g = part(folder, WHITE, V(1, 1, 1), CFrame.new(scytheTip.Position), { Shape = Enum.PartType.Ball, Transparency = 0.05 })
				TweenService:Create(g, TweenInfo.new(0.45), { Size = V(8, 8, 8), Transparency = 1 }):Play()
				Debris:AddItem(g, 0.5)
			end
		end)
		-- 5) "DIVINE SCYTHE!!" -> slash
		once("divine", t, 42.0, function()
			score:sfx("gong", { pitch = 0.9 })
			doFlash(ROSE, 0.5, 0.5)
			dome(center, 40, ROSE, 0.7)
			groundRing(center + V(0, 0.4, 0), 50, ROSE, 0.9, 1)
			dustBurst(center + V(0, 1, 0), 40, 55, RGB(200, 140, 180))
			impulse(42.0, 1.3, 1.6)
			roseAura.Rate = 90
			scytheSparks.Rate = 80
		end)
		if t >= 42 and t < 43.6 and math.random() < 0.5 then
			lightning(bChest + V(math.random() - 0.5, math.random() - 0.5, math.random() - 0.5) * 3 * s, 3 * s, ROSE)
		end
		-- slash: nəhəng çəhrayı yarımay dalğası bizə doğru uçur və göyə qalxıb yarığa çevrilir
		once("slash", t, 43.65, function()
			score:sfx("slash", { vol = 1.4, pitch = 0.85 }) score:sfx("bass")
			roseAura.Rate = 40
			impulse(43.65, 1.6, 0.6)
			local from = (feet * CFrame.new(0, 4.5 * s, 0)).Position
			local to = riftCF.Position + slashDir * 230
			local up = Vector3.yAxis
			local segs = {}
			local n = 15
			for i = 1, n do
				segs[i] = part(folder, (i == 8 or i == 7 or i == 9) and WHITE or ROSE, V(3, 6, 4), CFrame.new(from), { Transparency = 0.05 })
			end
			local t0 = os.clock()
			local conn
			conn = RunService.RenderStepped:Connect(function()
				local k = clamp01((os.clock() - t0) / 0.55)
				local c = from:Lerp(to, k)
				local W = 30 + 34 * k
				for i, sg in ipairs(segs) do
					if sg.Parent then
						local a = (i - (n + 1) / 2) / ((n - 1) / 2)
						local p = c + slashRight * a * W - slashDir * (a * a) * W * 0.45 + up * (1 - a * a) * 4
						sg.CFrame = CFrame.lookAt(p, p + slashRight)
						sg.Size = V(1.5 + (1 - math.abs(a)) * 3, 4 + (1 - math.abs(a)) * 10, W / n * 2.2)
						sg.Transparency = 0.05 + 0.9 * math.max(0, k - 0.7) / 0.3
					end
				end
				if k >= 1 then
					conn:Disconnect()
					for _, sg in ipairs(segs) do sg:Destroy() end
				end
			end)
			doFlash(ROSE, 0.5, 0.4)
		end)
		once("rift", t, 44.1, function()
			score:sfx("glass", { vol = 1.2, pitch = 0.7 }) score:sfx("cosmicBoom", { vol = 0.8 }) score:loop("wind")
			doFlash(WHITE, 0.3, 0.6)
			local rift = Models.RoseRift(riftCF)
			rift.Parent = folder
		end)

		---------------------------------------------------------------- ekran effektləri
		cc.Saturation = curve(SAT, t)
		cc.Contrast = curve(CON, t)
		cc.Brightness = curve(BRI, t)
		local slowK = curve({ { 4.5, 0 }, { 4.75, 1 }, { 7.5, 1 }, { 7.7, 0 } }, t)
		local roseK = curve({ { 20.3, 0 }, { 21, 1 }, { 34, 1 }, { 36, 0.4 } }, t)
		cc.TintColor = WHITE:Lerp(TINT_ROSE, roseK):Lerp(TINT_SLOW, slowK)
		bloom.Intensity = curve(BLOOM, t)
		dof.FarIntensity = curve(DOFI, t)

		---------------------------------------------------------------- kamera
		local side = look:Cross(Vector3.yAxis).Unit
		local me = myPos or (center + look * 16 + V(0, 3, 0))
		local toB = V(center.X - me.X, 0, center.Z - me.Z)
		toB = toB.Magnitude > 0.1 and toB.Unit or -look
		local pos, focus, fov, sh
		if t < 4.2 then
			-- klonumuzun çiyni arxasından, yaxından izləyirik
			local k = prog(t, 1.2, 4.2)
			pos = me - toB * (9 - 2 * k) + side * 2.6 + V(0, 2.4, 0)
			focus = bHead - V(0, 1.2 * s, 0)
			fov, sh = 60 - 4 * k, 0.12 + 0.12 * k
		elseif t < 4.6 then
			-- sıçrayış
			pos = me - toB * 6 + side * 2.2 + V(0, 1.6, 0)
			focus = bHead
			fov, sh = 52, 0.25
		elseif t < 6.1 then
			-- SLOW MOTION: yumruqla Black-in üzü arasından yavaş orbit
			local k = prog(t, 4.6, 6.1)
			local mid = me:Lerp(bHead, 0.55)
			local a = 0.9 - 0.7 * k
			pos = mid + (side * math.cos(a) + look * math.sin(a)) * 16 + V(0, 2, 0)
			focus = mid
			fov, sh = 48 - 4 * k, 0
		elseif t < 7.6 then
			-- göz close-up: Black başını bizə çevirir
			local k = prog(t, 6.1, 7.6)
			pos = (feet * CFrame.new(0.9 * s, 5.95 * s, -(3.2 - 0.9 * k) * s)).Position
			focus = bHead + V(0, 0.15 * s, 0)
			fov, sh = 38 - 4 * k, 0.03
		elseif t < 9.8 then
			-- spiritual pressure: Black-in çiyni arxasından (yaxın), klonlar kameradan uzağa uçur
			local k = prog(t, 7.6, 9.8)
			pos = (feet * CFrame.new(2.2 * s, 6.2 * s, (3.2 + 1.2 * k) * s)).Position
			focus = center + look * (24 + 30 * k) + V(0, 20 + 8 * k, 0)
			fov, sh = 64, 0
		elseif t < 15.1 then
			local k = prog(t, 9.8, 15.1)
			pos = (feet * CFrame.new(1.4 * s, (5.4 - 0.2 * k) * s, -(4.8 - 1.0 * k) * s)).Position
			focus = bHead
			fov, sh = 46 - 4 * k, 0
		elseif t < 17.6 then
			local k = prog(t, 15.1, 17.6)
			pos = (feet * CFrame.new(-2.2 * s, 4.6 * s, -(6.5 - 1.2 * k) * s)).Position
			focus = bHead - V(0, 0.4 * s, 0)
			fov, sh = 44, 0
		elseif t < 20.5 then
			-- enerji toplanır: aşağıdan yavaş dolly-in
			local k = prog(t, 17.6, 20.5)
			pos = center + look * (34 - 10 * k) + side * 6 + V(0, 2, 0)
			focus = bChest
			fov, sh = 56, 0.1 + 0.4 * k
		elseif t < 24 then
			-- qışqırıq: aşağıdan dövrə
			local k = prog(t, 20.5, 24)
			local a = baseAng + 0.6 + k * 1.4
			pos = center + V(math.cos(a) * (36 + 6 * k), 3 + lift * 0.3, math.sin(a) * (36 + 6 * k))
			focus = bChest
			fov, sh = 62, 0.5 + 0.6 * k
		elseif t < 26 then
			-- yerdən siluet: havada qışqırır, sütun göyə qalxır
			local k = prog(t, 24, 26)
			pos = center + look * (20 - 3 * k) - side * 9 + V(0, 1.5, 0)
			focus = bChest + V(0, 4 * k, 0)
			fov, sh = 72, 0.9
		elseif t < 28 then
			-- işıq kürəsi: yaxın
			local k = prog(t, 26, 28)
			pos = bChest + look * (26 - 6 * k) + side * 4 + V(0, -2, 0)
			focus = bChest
			fov, sh = 52 - 6 * k, 0.6 + 1.0 * k
		elseif t < 29.6 then
			-- partlayış: orta plan
			local k = prog(t, 28, 29.6)
			pos = center + look * (62 + 8 * k) + side * 10 + V(0, 8, 0)
			focus = center + V(0, 22 + 6 * k, 0)
			fov, sh = 66, 0
		elseif t < 34.6 then
			-- Rose yavaş-yavaş enir: aşağıdan, önündən
			local k = prog(t, 29.6, 34.6)
			pos = center + look * (24 - 6 * k) + side * (7 - 3 * k) + V(0, 1.6 + 2 * k, 0)
			focus = bChest
			fov, sh = 54 - 8 * k, 0
		elseif t < 38.6 then
			-- Rose close-up
			local k = prog(t, 34.6, 38.6)
			pos = (feet * CFrame.new(-1.2 * s, (3.6 + 0.6 * k) * s, -(5.4 - 1.2 * k) * s)).Position
			focus = bHead
			fov, sh = 44 - 4 * k, 0
		elseif t < 40.9 then
			-- enerji əldə toplanır, scythe formalaşır
			local k = prog(t, 38.6, 40.9)
			pos = (lookR * CFrame.new(-3.4 * s, (4.6 + 0.8 * k) * s, -(5.2 + 1.5 * k) * s)).Position
			focus = grip + V(0, (1.2 + 1.6 * k) * s, 0)
			fov, sh = 50 + 6 * k, 0
		elseif t < 42 then
			-- tam plan: Rose əlində Divine Scythe
			local k = prog(t, 40.9, 42)
			pos = (lookR * CFrame.new(-3.0 * s, 4.4 * s, -(12 - 1.5 * k) * s)).Position
			focus = (lookR * CFrame.new(0.6 * s, 5.4 * s, 0)).Position
			fov, sh = 54, 0
		elseif t < 43.6 then
			-- "DIVINE SCYTHE!!": aşağıdan dolly-in
			local k = prog(t, 42, 43.6)
			pos = (lookR * CFrame.new(-1.8 * s, 1.4 * s, -(9 - 2.5 * k) * s)).Position
			focus = (lookR * CFrame.new(0.8 * s, 7.5 * s, 0)).Position
			fov, sh = 60 - 8 * k, 0.4
		elseif t < 44.1 then
			-- slash: yandan
			local mid = center + slashDir * 26
			pos = mid - slashRight * 70 + V(0, 14, 0)
			focus = mid + V(0, 6, 0)
			fov, sh = 62, 0
		elseif t < 45.4 then
			-- biz: sağa teleport etmişik, kamera bizə zoom
			local me2 = center + slashDir * 48 + slashRight * 34
			local k = prog(t, 44.1, 45.4)
			pos = me2 - slashDir * (12 - 4 * k) + slashRight * 3 + V(0, 4.5, 0)
			focus = me2 + V(0, 3.5, 0)
			fov, sh = 46 - 16 * k, 0
		else
			-- kamera geri çəkilir, göydə nəhəng yarıq
			local me2 = center + slashDir * 48 + slashRight * 34
			local k = prog(t, 45.4, DUR - 0.6)
			pos = me2 + slashRight * (4 + 70 * k) - slashDir * (10 + 50 * k) + V(0, 4 + 30 * k, 0)
			focus = (me2 + V(0, 4, 0)):Lerp(riftCF.Position, prog(t, 45.4, 46.4))
			fov, sh = 30 + 48 * k, 0
		end
		cam.CFrame = CFrame.lookAt(pos, focus) * shakeCF(sh + impulseAt(t), t)
		cam.FieldOfView = fov
		dof.FocusDistance = (pos - focus).Magnitude
		setLine(t)
	end

	RunService:BindToRenderStep(RENDER, Enum.RenderPriority.Camera.Value + 1, function()
		local ok, err = pcall(step)
		if not ok then
			warn("[RoseCutscene] " .. tostring(err))
			finish()
		end
	end)
end

FX.OnClientEvent:Connect(function(kind: string, data)
	if kind == "Transform" then
		local ok, err = pcall(play, data)
		if not ok then
			warn("[RoseCutscene] start: " .. tostring(err))
			if active and active.finish then active.finish() end
			active = nil
		end
	elseif kind == "Phase2" then
		local S = active
		if S and S.finish and not S.skipping then task.delay(0.1, function() if not S.done then S.finish() end end) end
	end
end)
