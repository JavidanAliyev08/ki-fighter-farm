-- Opening cutscene "The Prince's Sacrifice" (boss cutscene-ləri üslubunda: tək zaman xətti, hər kadr hesablanır).
-- OpeningCutscene.play({ gui = ScreenGui?, loading = bool?, startAt = san? })  -> bitənə qədər gözləyir.
--   Kinematik qat: işıq presetləri (CutsceneLighting), kamera plan cədvəli SHOTS (easing/FOV/hold/roll/letterbox/rumble),
--   pozalarda anticipation->overshoot->settle (aos), üz ifadələri + göz qırpma + axan göz yaşı, ürək döyüntüsü ritmi,
--   partlayışdan əvvəl sükut (0.35x) və partlayış slow-motion-u (0.25x): hekayə vaxtı rateAt ilə axır (startAt = hekayə vaxtı).
--   loading = true: giriş yükləmə ekranı (oyun tam yüklənənə qədər loqoda qalır). startAt = test üçün bu saniyədən başla.
-- Kaizar bütün cutscene boyu Super Saiyan 2-dir (qızılı saç, firuzəyi göz, zəif aura + mavi ildırım).
-- Səhnə, modellər (SacrificeModels: Majin Kaizar / Rion / Gorrum), işıq və FX yalnız bu client-də qurulur, sonda silinir.
--   0-4    sakit gərginlik: alaqaranlıq krater
--   4-11   Gorrum gülür, Kaizar onun qarşısında (alnında "M" qızarır)
--   11-14.5 qərar: Kaizar gözlərini yumur, M sönür
--   14.5-29 vida: Riona yaxınlaşır, diz çökür, alnına toxunur, Rion yuxuya gedib ki-kürəsində uçur
--   29-32.5 son baxış: göz yaşı
--   32.5-44.5 enerji toplanması: aura, ildırım, çatlar, daşlar; 38.2 qışqırıq = saç parlayır, zireh qırılır (döyüş izləri açılır)
--   39.4 "Şahzadənin qüruru" (INS_LEN san, hekayə vaxtı dayanır): yumruq close-up -> smirk -> poster kadr (speed lines + ad kartı)
--   sonra Gorrum qorxur, M ağarır   44.5-48.5 partlayış   48.5-52.5 sükut   52.5+ loqo  (vaxtlar hekayə vaxtıdır, real = +INS_LEN)
local Players = game:GetService("Players")
local StarterGui = game:GetService("StarterGui")
local ContentProvider = game:GetService("ContentProvider")
local ContextActionService = game:GetService("ContextActionService")
local UserInputService = game:GetService("UserInputService")
local TweenService = game:GetService("TweenService")
local RunService = game:GetService("RunService")
local Lighting = game:GetService("Lighting")
local Debris = game:GetService("Debris")

local Shared = script.Parent.Parent
local Config = require(Shared:WaitForChild("OpeningCutsceneConfig"))
local Rig = require(Shared:WaitForChild("FighterRig"))
local Calamity = require(Shared:WaitForChild("CalamityModels"))
local Models = require(script.Parent:WaitForChild("SacrificeModels"))
local CutsceneAudio = require(script.Parent:WaitForChild("CutsceneAudio"))
local CutsceneLighting = require(script.Parent:WaitForChild("CutsceneLighting")) -- qürub işığı + preset keçidləri

local OpeningCutscene = {}
OpeningCutscene.Playing = false

local V = Vector3.new
local RGB = Color3.fromRGB
local WHITE = Color3.new(1, 1, 1)
local BLACK = Color3.new()
local AXIS_Y = CFrame.Angles(0, 0, math.pi / 2)
local J = Rig.Joints
local GOLD, GOLD_D, KI_W = RGB(255, 210, 80), RGB(255, 150, 40), RGB(255, 248, 220)
local BLUE = RGB(120, 190, 255)
local MAJIN = RGB(255, 40, 70)
local RENDER = "KFF_OpeningCutscene"
local BLOCK_ACTION = "KFF_OpeningBlock"
local ORIGIN = CFrame.new(0, 2500, 0)
local END_T = 52.5 -- loqo burada başlayır (hekayə vaxtı)
local INS_AT, INS_LEN = 39.4, 5.0 -- "qürur" kadrı: real vaxtda INS_AT-da başlayır, hekayə bu müddət dayanır
local SSJ, SSJ_IRIS = RGB(255, 212, 64), RGB(40, 170, 140)

local function clamp01(x: number): number return math.clamp(x, 0, 1) end
local function smooth(x: number): number x = clamp01(x) return x * x * (3 - 2 * x) end
local function prog(t: number, a: number, b: number): number return smooth((t - a) / (b - a)) end
local function lerp(a, b, k: number) return a + (b - a) * k end
-- anticipation -> overshoot -> settle: əvvəl əks tərəfə kiçik hərəkət, hədəfi ~8% keçir, sönən yayla oturur
local function aos(x: number, amt: number?): number
	local a = amt or 1
	if x <= 0 then return 0 end
	if x >= 1 then return 1 end
	if x < 0.15 then return -0.06 * a * math.sin(math.pi * x / 0.15) end
	if x < 0.6 then return smooth((x - 0.15) / 0.45) * (1 + 0.08 * a) end
	local s = (x - 0.6) / 0.4
	return 1 + 0.08 * a * math.exp(-5 * s) * math.cos(3 * math.pi * s)
end
local function sp(t: number, a: number, b: number, amt: number?): number return aos((t - a) / (b - a), amt) end
-- son 10%-də yavaşlayan yaxınlaşma (toxunuş)
local function slowEnd(t: number, a: number, b: number): number return 1 - (1 - clamp01((t - a) / (b - a))) ^ 3 end
local EASE = {
	Linear = function(x) return x end,
	Sine = function(x) return 0.5 - 0.5 * math.cos(math.pi * x) end,
	Quart = function(x) return x < 0.5 and 8 * x ^ 4 or 1 - (-2 * x + 2) ^ 4 / 2 end,
	Expo = function(x)
		if x <= 0 then return 0 elseif x >= 1 then return 1 end
		return x < 0.5 and 2 ^ (20 * x - 10) / 2 or (2 - 2 ^ (-20 * x + 10)) / 2
	end,
	Back = function(x) local c1 = 1.02 return 1 + (c1 + 1) * (x - 1) ^ 3 + c1 * (x - 1) ^ 2 end, -- out-back
}
-- hekayə sürəti: partlayışdan əvvəl sükut (0.35x) və partlayışın slow-motion-u (0.25x)
local function rateAt(st: number): number
	if st >= 43.3 and st < 44.6 then return 0.35 end
	if st >= 44.6 and st < 45.6 then return 0.25 end
	if st >= 45.6 and st < 46.4 then return 0.25 + 0.75 * prog(st, 45.6, 46.4) end
	return 1
end

---------------------------------------------------------------- pozalar (FighterRig v2)
local function pose(t: { [string]: Vector3 })
	local p = Rig.RestPose()
	for k, v in t do p[k] = v end
	return p
end
local function lerpPose(a, b, k: number)
	local out = {}
	for _, f in Rig.Fields do out[f] = a[f]:Lerp(b[f], k) end
	return out
end
local function add(p, extra: { [string]: Vector3 })
	p = table.clone(p)
	for k, v in extra do p[k] = p[k] + v end
	return p
end

local P = {
	Proud = pose({ chest = V(0.06, 0, 0), head = V(0.08, 0, 0), uaR = V(0, 0, 0.24), laR = V(0.25, 0, 0), uaL = V(0, 0, -0.24), laL = V(0.25, 0, 0),
		fR = J.FootR + V(0.25, 0, 0), fL = J.FootL + V(-0.25, 0, 0) }),
	Regret = pose({ chest = V(-0.1, 0, 0), head = V(-0.38, 0.05, 0), uaR = V(0.05, 0, 0.14), laR = V(0.35, 0, 0), uaL = V(0.05, 0, -0.14), laL = V(0.35, 0, 0) }),
	Kneel = pose({ pel = V(0, -1.3, 0), chest = V(-0.12, 0, 0), head = V(0.1, 0, 0), uaR = V(0.35, 0, 0.18), laR = V(0.5, 0, 0), uaL = V(0.75, 0, -0.1), laL = V(0.8, 0, 0),
		fR = J.FootR + V(0, -0.25, 1.45), fL = J.FootL + V(0, 0, -0.95), frR = V(0.9, 0, 0) }),
	Touch = pose({ pel = V(0, -1.3, 0), chest = V(0.05, 0, 0), head = V(0.18, 0, 0), uaR = V(1.82, 0, 0.02), laR = V(0.08, 0, 0), uaL = V(0.75, 0, -0.1), laL = V(0.8, 0, 0),
		fR = J.FootR + V(0, -0.25, 1.45), fL = J.FootL + V(0, 0, -0.95), frR = V(0.9, 0, 0) }),
	Send = pose({ chest = V(0.15, 0, 0), head = V(0.5, 0, 0), uaR = V(2.5, 0, 0.15), laR = V(0.15, 0, 0), uaL = V(0, 0, -0.2), laL = V(0.3, 0, 0) }),
	LookUp = pose({ chest = V(0.14, 0, 0), head = V(0.6, 0, 0), uaR = V(0, 0, 0.18), laR = V(0.3, 0, 0), uaL = V(0, 0, -0.18), laL = V(0.3, 0, 0) }),
	Gather = pose({ pel = V(0, -0.55, 0), chest = V(-0.32, 0, 0), head = V(-0.12, 0, 0), uaR = V(-0.35, 0, 0.45), laR = V(1.9, 0, 0), uaL = V(-0.35, 0, -0.45), laL = V(1.9, 0, 0),
		fR = J.FootR + V(0.55, 0, 0.1), fL = J.FootL + V(-0.55, 0, -0.1) }),
	Scream = pose({ pel = V(0, -0.25, 0), chest = V(0.45, 0, 0), head = V(0.65, 0, 0), uaR = V(0.35, 0, 0.75), laR = V(0.9, 0, 0), uaL = V(0.35, 0, -0.75), laL = V(0.9, 0, 0),
		fR = J.FootR + V(0.4, 0, 0), fL = J.FootL + V(-0.4, 0, 0) }),
	Spread = pose({ chest = V(0.32, 0, 0), head = V(0.4, 0, 0), uaR = V(0.1, 0, 1.3), laR = V(0.15, 0, 0), uaL = V(0.1, 0, -1.3), laL = V(0.15, 0, 0),
		fR = J.FootR + V(0.35, 0.2, 0.1), fL = J.FootL + V(-0.35, 0.1, -0.1) }),
	-- qürur pozası: gövdə azca dönük, sağ yumruq bel önündə sıxılı, sol qol aşağı, baş aşağıdan baxır
	Defiant = pose({ pel = V(0, -0.14, 0), pelR = V(0, 0.12, 0), chest = V(0.12, 0.16, 0), head = V(-0.22, -0.22, -0.07),
		uaR = V(0.15, 0, 0.32), laR = V(1.05, 0, 0), uaL = V(-0.12, 0, -0.22), laL = V(0.45, 0, 0),
		fR = J.FootR + V(0.4, 0, -0.35), fL = J.FootL + V(-0.4, 0, 0.35), frR = V(0, -0.2, 0), frL = V(0, 0.25, 0) }),
	-- Rion
	Plead = pose({ chest = V(0.08, 0, 0), head = V(0.42, 0, 0), uaR = V(0.55, 0, 0.25), laR = V(1.7, 0, 0), uaL = V(0.55, 0, -0.25), laL = V(1.7, 0, 0),
		fR = J.FootR + V(0.15, 0, 0.3), fL = J.FootL + V(-0.15, 0, -0.35) }),
	Sleep = pose({ pel = V(0, -0.15, 0), chest = V(-0.25, 0, 0.05), head = V(-0.55, 0, 0.3), uaR = V(0.1, 0, 0.12), laR = V(0.2, 0, 0), uaL = V(0.1, 0, -0.08), laL = V(0.2, 0, 0) }),
	Float = pose({ chest = V(-0.15, 0, 0), head = V(-0.5, 0, 0.25), uaR = V(0.2, 0, 0.3), laR = V(0.3, 0, 0), uaL = V(0.2, 0, -0.3), laL = V(0.3, 0, 0),
		fR = J.FootR + V(0.05, 0.35, 0.25), fL = J.FootL + V(-0.05, 0.25, 0.1) }),
	-- Gorrum
	Laugh = pose({ chest = V(0.35, 0, 0), head = V(0.42, 0, 0), uaR = V(0.45, 0, 0.5), laR = V(1.3, 0, 0), uaL = V(0.45, 0, -0.5), laL = V(1.3, 0, 0),
		fR = J.FootR + V(0.3, 0, 0), fL = J.FootL + V(-0.3, 0, 0) }),
	Grin = pose({ chest = V(0.1, 0, 0), head = V(0.05, 0.1, 0), uaR = V(0.1, 0, 0.45), laR = V(0.5, 0, 0), uaL = V(0.1, 0, -0.45), laL = V(0.5, 0, 0),
		fR = J.FootR + V(0.35, 0, 0), fL = J.FootL + V(-0.35, 0, 0) }),
	Fear = pose({ pel = V(0, -0.3, 0.35), chest = V(-0.3, 0, 0), head = V(-0.2, 0, 0), uaR = V(1.9, 0, -0.35), laR = V(1.9, 0, 0), uaL = V(1.9, 0, 0.35), laL = V(1.9, 0, 0),
		fR = J.FootR + V(0.35, 0, 0.6), fL = J.FootL + V(-0.35, 0, -0.2) }),
}

-- yeriş: ayaqlar növbə ilə irəli-yuxarı, çanaq yırğalanır
local function walk(base, ph: number)
	local s = math.sin(ph)
	return add(base, {
		pel = V(0, -0.08 + math.abs(math.cos(ph)) * 0.1, 0),
		fR = V(0, math.max(0, s) * 0.45, -s * 0.75), fL = V(0, math.max(0, -s) * 0.45, s * 0.75),
		uaR = V(s * 0.35, 0, 0), uaL = V(-s * 0.35, 0, 0), pelR = V(0, s * 0.08, 0),
	})
end

local function tremble(p, t: number, amp: number)
	return add(p, {
		chest = V(math.sin(t * 41) * 0.03 * amp, math.sin(t * 29) * 0.02 * amp, 0),
		head = V(math.sin(t * 37) * 0.04 * amp, 0, math.sin(t * 23) * 0.03 * amp),
		uaR = V(math.sin(t * 33) * 0.04 * amp, 0, 0), uaL = V(math.sin(t * 31) * 0.04 * amp, 0, 0),
	})
end

-- yumruq sıxılır: qol bir az qalxır, gövdə gərilir
P.Clench = add(P.Defiant, { uaR = V(0.08, 0, 0.03), laR = V(0.12, 0, 0), chest = V(0.05, 0, 0) })

-- "qürur" kadrının pozası (u = kadr daxili vaxt)
local function insertPose(u: number)
	local p
	if u < 0.35 then
		p = lerpPose(P.Scream, P.Defiant, prog(u, 0, 0.35))
	else
		p = lerpPose(P.Defiant, P.Clench, prog(u, 0.6, 1.0))
	end
	-- sıxılma anında titrəmə, sonra sakitləşir; 3.4+ = donmuş kadr (titrəmə yox)
	if u < 3.4 then
		local snap = u >= 1 and math.max(0, 1 - (u - 1) / 0.7) or 0
		p = tremble(p, u + 40, 0.35 + 1.3 * snap)
	end
	-- baş qalxır, yuxarıdan aşağı baxış -> düz baxış
	return add(p, { head = V(0.12 * prog(u, 1.6, 2.6), 0, 0) })
end

---------------------------------------------------------------- altyazılar
local LINES = {
	{ at = 4.5, to = 7.3, who = "MAJIN BUU", text = "Heh heh heh... more. Give me MORE!" },
	{ at = 8.0, to = 10.8, who = "VEGETA", text = "This ends here, monster." },
	{ at = 11.4, to = 14.3, who = "VEGETA", text = "I sold my pride for this power... and it cost me everything." },
	{ at = 16.3, to = 18.0, who = "TRUNKS", text = "Dad! Let's beat him together!" },
	{ at = 18.6, to = 22.3, who = "VEGETA", text = "Trunks... I was never good at saying it. Look after your mother." },
	{ at = 22.8, to = 25.9, who = "VEGETA", text = "Forgive me. This fight is mine alone." },
	{ at = 29.5, to = 32.4, who = "VEGETA", text = "You made a stubborn father proud." },
	{ at = 33.2, to = 36.0, who = "VEGETA", text = "Bulma. Trunks. And even you, Kakarot..." },
	{ at = 36.3, to = 38.0, who = "VEGETA", text = "...goodbye." },
	{ at = 38.2, to = INS_AT, who = "VEGETA", text = "HAAAAAAAAAAH!!", big = true },
	{ at = 40.0, to = 41.9, who = "MAJIN BUU", text = "W-wait! What are you doing?!" },
	{ at = 42.6, to = 44.4, who = "VEGETA", text = "Ending this.", big = true },
}
-- "qürur" kadrının altyazıları (kadr daxili vaxt u)
local INS_LINES = {
	{ at = 0.5, to = 2.4, who = "VEGETA", text = "You wanted more power, Buu?" },
	{ at = 2.6, to = 4.7, who = "VEGETA", text = "Then witness the pride of a PRINCE!", big = true },
}

---------------------------------------------------------------- köməkçilər
local function new(cls: string, props: { [string]: any }, parent: Instance?): any
	local o = Instance.new(cls)
	for k, v in props do (o :: any)[k] = v end
	o.Parent = parent
	return o
end

local function tw(obj: Instance, props: { [string]: any }, dur: number, style: Enum.EasingStyle?, dir: Enum.EasingDirection?)
	local t = TweenService:Create(obj, TweenInfo.new(dur, style or Enum.EasingStyle.Quad, dir or Enum.EasingDirection.Out), props)
	t:Play()
	return t
end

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
	p.TopSurface = Enum.SurfaceType.Smooth
	p.BottomSurface = Enum.SurfaceType.Smooth
	for k, v in props or {} do (p :: any)[k] = v end
	p.Parent = parent
	return p
end

-- mobil / zəif qrafika -> az partikl
local function qualityScale(): number
	local touch = false
	pcall(function() touch = tostring(UserInputService.PreferredInput):find("Touch") ~= nil end)
	if not touch then touch = UserInputService.TouchEnabled and not UserInputService.KeyboardEnabled end
	local lowGfx = false
	pcall(function()
		local lvl = UserSettings():GetService("UserGameSettings").SavedQualityLevel.Value
		lowGfx = lvl > 0 and lvl <= 3
	end)
	return (touch or lowGfx) and Config.LowQualityScale or 1
end

---------------------------------------------------------------- mühit (alaqaranlıq krater)
local function buildWorld(folder: Instance, o: Vector3)
	local rng = Random.new(11)
	local ROCK = { Material = Enum.Material.Rock, CastShadow = true }
	local GROUND = RGB(112, 90, 72)
	part(folder, GROUND, V(4, 460, 460), CFrame.new(o + V(0, -2, 0)) * AXIS_Y, { Shape = Enum.PartType.Cylinder, Material = Enum.Material.Ground, CastShadow = false })
	part(folder, GROUND:Lerp(BLACK, 0.12), V(0.5, 80, 80), CFrame.new(o + V(0, -0.2, -8)) * AXIS_Y, { Shape = Enum.PartType.Cylinder, Material = Enum.Material.Slate, CastShadow = false })
	-- krater divarı
	for i = 1, 26 do
		local a = i / 26 * math.pi * 2
		local r = 44 + rng:NextNumber(-3, 5)
		local h = rng:NextNumber(4, 11)
		part(folder, RGB(104, 84, 68):Lerp(RGB(80, 66, 58), rng:NextNumber()), V(rng:NextNumber(9, 15), h, rng:NextNumber(5, 9)),
			CFrame.new(o + V(math.cos(a) * r, h / 2 - 1.5, -8 + math.sin(a) * r)) * CFrame.Angles(rng:NextNumber(-0.35, 0.35), -a, rng:NextNumber(-0.3, 0.3)), ROCK)
	end
	-- dağılmış daşlar
	for _ = 1, 34 do
		local s = rng:NextNumber(0.8, 3.2)
		local p = V(rng:NextNumber(-36, 36), s * 0.35 - 0.3, rng:NextNumber(-42, 28))
		if p.Magnitude > 7 then
			part(folder, RGB(98, 84, 74):Lerp(RGB(70, 60, 56), rng:NextNumber()), V(s * 1.3, s, s * 1.1),
				CFrame.new(o + p) * CFrame.Angles(rng:NextNumber(0, 3), rng:NextNumber(0, 3), rng:NextNumber(0, 3)), { Material = Enum.Material.Slate, CastShadow = true })
		end
	end
	-- uzaq qayalıqlar: əyri, bir-birinə girən qaya parçalarından dağ silsiləsi (düz "bina" üzləri olmasın)
	for i = 1, 18 do
		local a = i / 18 * math.pi * 2 + rng:NextNumber(-0.12, 0.12)
		local r = rng:NextNumber(200, 250)
		local h = rng:NextNumber(35, 80)
		local c = o + V(math.cos(a) * r, 0, math.sin(a) * r)
		for k = 1, 4 do
			local s = 1 - (k - 1) * 0.2
			local w = rng:NextNumber(30, 55) * s
			local off = V(rng:NextNumber(-18, 18), 0, rng:NextNumber(-10, 10))
			part(folder, RGB(78, 62, 58):Lerp(RGB(54, 46, 50), rng:NextNumber()), V(w, h * s, w * 0.8),
				CFrame.new(c + off + V(0, h * s * 0.42 - 6, 0)) * CFrame.Angles(rng:NextNumber(-0.35, 0.35), rng:NextNumber(0, 6.28), rng:NextNumber(-0.4, 0.4)),
				{ Material = Enum.Material.Rock, CastShadow = false })
		end
	end
	-- qırıq sütunlar
	for i, v in { { -26, -38, 16 }, { 30, -44, 22 }, { -48, 4, 12 }, { 46, 18, 14 }, { -14, 40, 9 } } do
		part(folder, RGB(150, 140, 128), V(3.2, v[3], 3.2), CFrame.new(o + V(v[1], v[3] / 2 - 1, v[2])) * CFrame.Angles(0, i, math.rad(i * 4 - 8)), { Material = Enum.Material.Concrete, CastShadow = true })
		part(folder, RGB(150, 140, 128), V(4.2, 0.8, 4.2), CFrame.new(o + V(v[1], v[3] - 1, v[2])) * CFrame.Angles(0, i, math.rad(i * 4 - 8)), { Material = Enum.Material.Concrete, CastShadow = true })
	end
end

---------------------------------------------------------------- GUI
local function buildGui(gui: ScreenGui)
	local ui = {}
	local function frame(color: Color3, z: number): Frame
		return new("Frame", { BackgroundColor3 = color, BorderSizePixel = 0, Size = UDim2.fromScale(1, 1), ZIndex = z }, gui)
	end
	ui.topBar = frame(BLACK, 20)
	ui.topBar.Size = UDim2.fromScale(1, 0.1)
	ui.botBar = frame(BLACK, 20)
	ui.botBar.AnchorPoint = Vector2.new(0, 1)
	ui.botBar.Position = UDim2.fromScale(0, 1)
	ui.botBar.Size = UDim2.fromScale(1, 0.1)
	ui.flash = frame(WHITE, 15)
	ui.flash.BackgroundTransparency = 1
	ui.fade = frame(BLACK, 50)

	ui.who = new("TextLabel", {
		BackgroundTransparency = 1, AnchorPoint = Vector2.new(0.5, 0), Position = UDim2.fromScale(0.5, 0.735), Size = UDim2.fromScale(0.5, 0.032),
		Font = Enum.Font.Oswald, TextScaled = true, TextColor3 = WHITE, TextStrokeTransparency = 0.2, TextTransparency = 1, ZIndex = 22,
	}, gui)
	ui.line = new("TextLabel", {
		BackgroundTransparency = 1, AnchorPoint = Vector2.new(0.5, 0), Position = UDim2.fromScale(0.5, 0.775), Size = UDim2.fromScale(0.74, 0.08),
		Font = Enum.Font.Merriweather, TextScaled = true, TextWrapped = true, TextColor3 = RGB(246, 241, 232), TextStrokeColor3 = RGB(10, 6, 14),
		TextStrokeTransparency = 0.7, Text = "", TextTransparency = 1, ZIndex = 22,
	}, gui)
	ui.lineMax = new("UITextSizeConstraint", { MaxTextSize = 30 }, ui.line)

	-- yükləmə zolağı
	ui.load = new("Frame", { AnchorPoint = Vector2.new(0, 0.5), Position = UDim2.new(0, 28, 0.95, 0), Size = UDim2.new(0.3, 0, 0, 30), BackgroundTransparency = 1, ZIndex = 60 }, gui)
	ui.loadLbl = new("TextLabel", { Size = UDim2.new(1, 0, 0, 16), BackgroundTransparency = 1, Font = Enum.Font.GothamBold, Text = "LOADING  0%", TextColor3 = RGB(235, 235, 245), TextSize = 14, TextXAlignment = Enum.TextXAlignment.Left, ZIndex = 61 }, ui.load)
	local track = new("Frame", { Position = UDim2.new(0, 0, 0, 22), Size = UDim2.new(1, 0, 0, 5), BackgroundColor3 = WHITE, BackgroundTransparency = 0.82, BorderSizePixel = 0, ZIndex = 61 }, ui.load)
	new("UICorner", { CornerRadius = UDim.new(1, 0) }, track)
	ui.fill = new("Frame", { Size = UDim2.fromScale(0, 1), BackgroundColor3 = WHITE, BorderSizePixel = 0, ZIndex = 62 }, track)
	new("UICorner", { CornerRadius = UDim.new(1, 0) }, ui.fill)
	new("UIGradient", { Color = ColorSequence.new(GOLD, GOLD_D) }, ui.fill)

	ui.skip = new("TextButton", {
		AnchorPoint = Vector2.new(1, 0.5), Position = UDim2.new(1, -24, 0.95, 0), Size = UDim2.new(0, 120, 0, 36),
		BackgroundColor3 = RGB(25, 20, 30), BackgroundTransparency = 0.3, AutoButtonColor = false, Font = Enum.Font.GothamBold,
		Text = "SKIP  ▶", TextColor3 = WHITE, TextSize = 17, ZIndex = 61, Visible = false,
	}, gui)
	new("UICorner", { CornerRadius = UDim.new(0, 8) }, ui.skip)
	new("UIStroke", { Color = WHITE, Transparency = 0.6, Thickness = 1.2, ApplyStrokeMode = Enum.ApplyStrokeMode.Border }, ui.skip)

	-- loqo
	ui.title = new("Frame", { Size = UDim2.fromScale(1, 1), BackgroundColor3 = WHITE, BackgroundTransparency = 1, BorderSizePixel = 0, ZIndex = 44, Visible = false }, gui)
	new("UIGradient", { Color = ColorSequence.new({ ColorSequenceKeypoint.new(0, RGB(44, 26, 10)), ColorSequenceKeypoint.new(0.55, RGB(10, 8, 14)), ColorSequenceKeypoint.new(1, RGB(4, 4, 8)) }), Rotation = 90 }, ui.title)
	ui.tTxt = new("TextLabel", { AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromScale(0.5, 0.44), Size = UDim2.fromScale(0.78, 0.2), BackgroundTransparency = 1, Font = Enum.Font.FredokaOne, Text = Config.Title, TextScaled = true, TextColor3 = WHITE, TextTransparency = 1, ZIndex = 46 }, ui.title)
	ui.tGrad = new("UIGradient", { Color = ColorSequence.new({ ColorSequenceKeypoint.new(0, RGB(255, 240, 120)), ColorSequenceKeypoint.new(0.5, RGB(255, 170, 40)), ColorSequenceKeypoint.new(1, RGB(255, 90, 30)) }), Rotation = 90 }, ui.tTxt)
	ui.tStroke = new("UIStroke", { Thickness = 4, Color = RGB(60, 20, 0), Transparency = 1 }, ui.tTxt)
	ui.tScale = new("UIScale", { Scale = 1.25 }, ui.tTxt)
	ui.tSub = new("TextLabel", { AnchorPoint = Vector2.new(0.5, 0), Position = UDim2.fromScale(0.5, 0.58), Size = UDim2.fromScale(0.6, 0.05), BackgroundTransparency = 1, Font = Enum.Font.Merriweather, Text = Config.Subtitle, TextScaled = true, TextColor3 = RGB(220, 215, 230), TextTransparency = 1, ZIndex = 46 }, ui.title)
	return ui
end

-- "qürur" kadrının üst qatı: radial speed lines, böyük kanji, ad kartı (kadrın sonunda silinir)
local function buildInsertGui(gui: ScreenGui)
	local o = {}
	o.root = new("Frame", { Name = "PrideInsert", BackgroundTransparency = 1, Size = UDim2.fromScale(1, 1), ZIndex = 14 }, gui)
	o.lines = {}
	for i = 1, 46 do
		o.lines[i] = new("Frame", { AnchorPoint = Vector2.new(0.5, 0.5), BorderSizePixel = 0, BackgroundColor3 = i % 4 == 0 and GOLD or WHITE, ZIndex = 14, Visible = false }, o.root)
	end
	o.kanji = new("TextLabel", {
		AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromScale(0.8, 0.42), Size = UDim2.fromScale(0.3, 0.5), BackgroundTransparency = 1,
		Font = Enum.Font.GothamBlack, Text = "誇", TextScaled = true, TextColor3 = GOLD, TextTransparency = 1, ZIndex = 16,
	}, o.root)
	o.kanjiStroke = new("UIStroke", { Thickness = 3, Color = RGB(60, 20, 0), Transparency = 1 }, o.kanji)
	o.card = new("Frame", { Position = UDim2.fromScale(-0.55, 0.5), Size = UDim2.fromScale(0.46, 0.15), BackgroundTransparency = 1, ZIndex = 17 }, o.root)
	o.bar = new("Frame", { Size = UDim2.new(0, 6, 1, 0), BackgroundColor3 = GOLD, BorderSizePixel = 0, ZIndex = 17 }, o.card)
	o.name = new("TextLabel", {
		Position = UDim2.new(0, 18, 0, 0), Size = UDim2.new(1, -18, 0.66, 0), BackgroundTransparency = 1, Font = Enum.Font.FredokaOne,
		Text = "MAJIN VEGETA", TextScaled = true, TextXAlignment = Enum.TextXAlignment.Left, TextColor3 = WHITE, ZIndex = 18,
	}, o.card)
	new("UIGradient", { Color = ColorSequence.new({ ColorSequenceKeypoint.new(0, RGB(255, 244, 150)), ColorSequenceKeypoint.new(0.55, RGB(255, 186, 50)), ColorSequenceKeypoint.new(1, RGB(255, 110, 30)) }), Rotation = 90 }, o.name)
	new("UIStroke", { Thickness = 3, Color = RGB(50, 16, 0) }, o.name)
	o.sub = new("TextLabel", {
		Position = UDim2.new(0, 20, 0.68, 0), Size = UDim2.new(1, -20, 0.3, 0), BackgroundTransparency = 1, Font = Enum.Font.Oswald,
		Text = "THE PRINCE'S PRIDE", TextScaled = true, TextXAlignment = Enum.TextXAlignment.Left, TextColor3 = RGB(255, 236, 205),
		TextStrokeTransparency = 0.5, ZIndex = 18,
	}, o.card)
	-- xətlər hər ~0.07 san yenidən paylanır (anime "titrəyən" fon)
	function o.shuffle()
		local sz = gui.AbsoluteSize
		local w, h = sz.X, sz.Y
		local diag = math.sqrt(w * w + h * h)
		for i, f in o.lines do
			local a = (i / #o.lines) * math.pi * 2 + (math.random() - 0.5) * 0.12
			local len = diag * (0.16 + math.random() * 0.3)
			local rc = diag * (0.3 + math.random() * 0.1) + len / 2
			f.Position = UDim2.fromOffset(w / 2 + math.cos(a) * rc, h / 2 + math.sin(a) * rc)
			f.Size = UDim2.fromOffset(len, 2 + math.random() * 5)
			f.Rotation = math.deg(a)
			f.BackgroundTransparency = 0.2 + math.random() * 0.45
		end
	end
	function o.showLines(on: boolean)
		for _, f in o.lines do f.Visible = on end
	end
	return o
end

local function showLogo(ui)
	if ui.logoShown then return end
	ui.logoShown = true
	ui.title.Visible = true
	tw(ui.title, { BackgroundTransparency = 0 }, 0.9)
	tw(ui.tTxt, { TextTransparency = 0 }, 1.2)
	tw(ui.tStroke, { Transparency = 0 }, 1.2)
	tw(ui.tScale, { Scale = 1 }, 1.8, Enum.EasingStyle.Back)
	task.delay(0.9, function() tw(ui.tSub, { TextTransparency = 0 }, 0.9) end)
	task.spawn(function()
		local t = 0
		while ui.title.Parent do
			t += task.wait()
			ui.tGrad.Offset = Vector2.new(0, math.sin(t * 2) * 0.2)
		end
	end)
end

---------------------------------------------------------------- oyunçu HUD / idarəetmə
local function lockPlayer(gui: ScreenGui)
	local playerGui = Players.LocalPlayer:WaitForChild("PlayerGui")
	local hidden, conns = {}, {}
	local function hide(g: Instance)
		if not g:IsA("ScreenGui") or g == gui then return end
		if g.Enabled then
			g.Enabled = false
			hidden[g] = true
		end
		-- sonradan açılan GUI-lər də cutscene bitənə qədər bağlı qalır
		table.insert(conns, g:GetPropertyChangedSignal("Enabled"):Connect(function()
			if g.Enabled then
				g.Enabled = false
				hidden[g] = true
			end
		end))
	end
	for _, g in playerGui:GetChildren() do hide(g) end
	local conn = playerGui.ChildAdded:Connect(hide)
	pcall(StarterGui.SetCoreGuiEnabled, StarterGui, Enum.CoreGuiType.All, false)
	ContextActionService:BindActionAtPriority(BLOCK_ACTION, function()
		return Enum.ContextActionResult.Sink
	end, false, 3000, Enum.KeyCode.W, Enum.KeyCode.A, Enum.KeyCode.S, Enum.KeyCode.D, Enum.KeyCode.Space,
		Enum.KeyCode.Up, Enum.KeyCode.Down, Enum.KeyCode.Left, Enum.KeyCode.Right, Enum.KeyCode.Thumbstick1, Enum.KeyCode.ButtonA)
	return function()
		conn:Disconnect()
		for _, c in conns do c:Disconnect() end
		ContextActionService:UnbindAction(BLOCK_ACTION)
		for g in hidden do
			if g.Parent then g.Enabled = true end
		end
		pcall(StarterGui.SetCoreGuiEnabled, StarterGui, Enum.CoreGuiType.All, true)
	end
end

---------------------------------------------------------------- əsas
function OpeningCutscene.play(opts: { gui: ScreenGui?, loading: boolean?, startAt: number? }?)
	opts = opts or {}
	if OpeningCutscene.Playing then return end
	OpeningCutscene.Playing = true
	local player = Players.LocalPlayer
	local playerGui = player:WaitForChild("PlayerGui")
	local gui = opts.gui or new("ScreenGui", { Name = "KFF_OpeningReplay", IgnoreGuiInset = true, ResetOnSpawn = false, DisplayOrder = 1000, ZIndexBehavior = Enum.ZIndexBehavior.Sibling }, playerGui)
	local ui = buildGui(gui)
	local unlock = lockPlayer(gui)
	local q = qualityScale()

	local S = { skipped = false, ended = false, done = false }
	local folder, audio, restoreLight, cc, bloom, dof, rays, lightRig

	-- yükləmə faizi
	local progress, shownP = 0, 0
	task.spawn(function()
		while not S.ended and ui.load.Parent do
			local dt = task.wait()
			local target = progress
			if opts.loading and not game:IsLoaded() then target = math.min(target, 0.9) end
			shownP += (target - shownP) * math.min(dt * 4, 1)
			ui.fill.Size = UDim2.fromScale(shownP, 1)
			ui.loadLbl.Text = ("LOADING  %d%%"):format(math.floor(shownP * 100 + 0.5))
		end
	end)
	ui.skip.MouseButton1Click:Connect(function()
		if S.skipped then return end
		S.skipped = true
		ui.skip.Visible = false
		if audio then audio:stopAll(0.4) end
	end)
	task.delay(Config.SkipDelay, function()
		if not S.skipped and not S.ended then ui.skip.Visible = true end
	end)

	local function cleanupScene()
		pcall(RunService.UnbindFromRenderStep, RunService, RENDER)
		if folder then folder:Destroy() folder = nil end
		if restoreLight then restoreLight() restoreLight = nil end
		cc, bloom, dof, rays = nil, nil, nil, nil
		local c = workspace.CurrentCamera
		if c then
			c.CameraType = Enum.CameraType.Custom
			c.FieldOfView = 70
			local hum = player.Character and player.Character:FindFirstChildOfClass("Humanoid")
			if hum then c.CameraSubject = hum end
		end
	end
	local function cleanup()
		if S.ended then return end
		S.ended = true
		cleanupScene()
		if audio then audio:destroy() end
		unlock()
		gui:Destroy()
		OpeningCutscene.Playing = false
	end
	task.delay(Config.Failsafe, function()
		if not S.ended then
			warn("[OpeningCutscene] məcburi bağlanma")
			cleanup()
		end
	end)

	local ok, err = pcall(function()
		-- 1) preload
		local assets = CutsceneAudio.assetList(Config.Audio)
		for _, tex in { "fire_main", "smoke_main", "sparkles_main" } do
			table.insert(assets, "rbxasset://textures/particles/" .. tex .. ".dds")
		end
		local total, doneN = #assets, 0
		progress = 0.15
		pcall(ContentProvider.PreloadAsync, ContentProvider, assets, function()
			doneN += 1
			progress = 0.15 + 0.6 * (doneN / math.max(total, 1))
		end)
		progress = 0.8

		-- 2) səhnə + modellər
		local o = ORIGIN.Position
		folder = new("Folder", { Name = "KFF_OpeningScene" }, nil)
		buildWorld(folder, o)
		local RP = o + V(9, 0, 7)
		local KN = RP + (o - RP).Unit * 3.82
		local GP = o + V(0, 0, -22)
		local KS, RS, GS = 1, 0.68, 1.55
		local kStart = CFrame.lookAt(o, o + V(0, 0, -1))
		local kKneel = CFrame.lookAt(KN, RP) * CFrame.Angles(0, 0.32, 0)
		local rBase0 = CFrame.lookAt(RP, V(KN.X, RP.Y, KN.Z))
		local gBase = CFrame.lookAt(GP, o)
		local kaizar = Models.Kaizar(kStart, KS)
		local rion = Models.Rion(rBase0, RS)
		local gorrum = Models.Gorrum(gBase, GS)
		kaizar.Parent, rion.Parent, gorrum.Parent = folder, folder, folder
		local kP, rP, gP = Calamity.Poser(kaizar), Calamity.Poser(rion), Calamity.Poser(gorrum)

		local function named(m: Model, name: string)
			local list = {}
			for _, d in m:GetDescendants() do
				if d:IsA("BasePart") and d.Name == name then table.insert(list, d) end
			end
			return list
		end
		local kMark, kHair = named(kaizar, "MajinM"), {}
		for _, d in kaizar:GetDescendants() do
			if d:IsA("BasePart") and d.Name:sub(1, 4) == "Hair" then table.insert(kHair, d) end
		end
		local function setEyes(m: Model, open: boolean)
			for _, d in m:GetDescendants() do
				if d:IsA("BasePart") then
					if d.Name == "EyeWhite" or d.Name == "Iris" or d.Name == "EyeShine" then
						d.Transparency = open and 0 or 1
					elseif d.Name == "EyeClosed" then
						d.Transparency = open and 1 or 0
					end
				end
			end
		end
		local kTear = named(kaizar, "Tear")
		local kEyes = named(kaizar, "EyeWhite")
		-- "qürur" kadrı üçün hissələr
		local kHeadPart = named(kaizar, "Head")[1]
		local kFistR = kaizar.PrimaryPart
		for _, f in named(kaizar, "Fist") do
			if kStart:PointToObjectSpace(f.Position).X > 0 then kFistR = f end
		end
		local kPoint = named(kaizar, "PointFinger")
		local function setFist(on: boolean)
			for _, p in kPoint do p.Transparency = on and 1 or 0 end -- sıxılı yumruq: barmaqlar gizli
		end
		-- üz ifadələri: hər dəst bir neçə hissədir, yalnız seçilən görünür (dəyişəndə)
		local function faceSet(m: Model, sets: { [string]: { string } }, default: string)
			local parts = {}
			for key, names in sets do
				parts[key] = {}
				for _, n in names do
					for _, p in named(m, n) do table.insert(parts[key], p) end
				end
			end
			local cur = nil
			return function(key: string)
				if key == cur or not parts[key] then return end
				cur = key
				for k, list in parts do
					for _, p in list do p.Transparency = k == key and 0 or 1 end
				end
			end, default
		end
		local kMouthSet = faceSet(kaizar, { frown = { "Mouth", "MouthCorner" }, talk = { "MouthTalk" }, soft = { "MouthSoft" },
			scream = { "MouthScream", "ScreamTeeth" }, smirk = { "Smirk", "SmirkTeeth" } }, "frown")
		local kBrowSet = faceSet(kaizar, { angry = { "Brow" }, sad = { "BrowSad" } }, "angry")
		local rMouthSet = faceSet(rion, { neutral = { "Mouth" }, talk = { "MouthTalk" } }, "neutral")
		local gMouthSet = faceSet(gorrum, { grin = { "Mouth", "MouthIn" }, laugh = { "MouthLaugh", "MouthLaughIn" }, fear = { "MouthFear" } }, "grin")
		local kTearB, kTearC = named(kaizar, "TearB"), named(kaizar, "TearC")
		-- 38.2 qışqırıq: qızılı saç/qaş, firuzəyi göz, zireh qırılıb uçur, cırıq kostyum + döyüş izləri
		local function transformSSJ(center: Vector3)
			local skin = kHeadPart.Color
			for _, d in kaizar:GetDescendants() do
				if not d:IsA("BasePart") then continue end
				local n = d.Name
				if n == "Brow" then
					d.Color = SSJ:Lerp(GOLD_D, 0.3)
				elseif n == "Iris" then
					d.Color = SSJ_IRIS
				elseif n == "Blood" or n == "Bruise" or n == "Rip" or n == "ChestSkin" then
					d.Transparency = 0
				elseif n == "UpperArm" or n == "Bicep" or n == "Forearm" then
					d.Color = skin
					d.Material = Enum.Material.SmoothPlastic
				elseif n:sub(1, 5) == "Armor" and d.Transparency < 1 then
					local c = d:Clone()
					c:ClearAllChildren()
					c.Name = "ArmorShard"
					c.Parent = folder
					d.Transparency = 1
					local away = d.Position - center
					away = away.Magnitude > 0.01 and away.Unit or V(0, 1, 0)
					local dur = 0.9 + math.random() * 0.6
					tw(c, {
						CFrame = CFrame.new(c.Position + away * (5 + math.random() * 8) + V(0, 2 + math.random() * 5, 0)) * CFrame.Angles(math.random() * 6, math.random() * 6, math.random() * 6),
						Transparency = 1,
					}, dur, Enum.EasingStyle.Quad)
					Debris:AddItem(c, dur + 0.05)
				end
			end
		end
		-- arxadan yuxarı uçan qızılı alov zolaqları (yalnız "qürur" kadrında)
		local streakBox = part(folder, GOLD, V(7, 1, 1.2), CFrame.new(o), { Transparency = 1 })
		local streak = new("ParticleEmitter", {
			Texture = "rbxasset://textures/particles/sparkles_main.dds", Color = ColorSequence.new(KI_W, GOLD), LightEmission = 1, LightInfluence = 0,
			Size = NumberSequence.new({ NumberSequenceKeypoint.new(0, 0.9), NumberSequenceKeypoint.new(1, 0.25) }), Squash = NumberSequence.new(2.6),
			Transparency = NumberSequence.new(0.1, 1), Lifetime = NumberRange.new(0.3, 0.55), Speed = NumberRange.new(16, 30),
			EmissionDirection = Enum.NormalId.Top, SpreadAngle = Vector2.new(12, 12), Rate = 0,
		}, streakBox)

		-- aura + işıq + vurğu
		local kAuraAtt = new("Attachment", { Position = V(0, -1.2, 0) }, kaizar.PrimaryPart)
		local kAura = new("ParticleEmitter", {
			Texture = "rbxasset://textures/particles/fire_main.dds", Color = ColorSequence.new(KI_W, GOLD), LightEmission = 1, LightInfluence = 0,
			Size = NumberSequence.new({ NumberSequenceKeypoint.new(0, 2.4), NumberSequenceKeypoint.new(1, 0.2) }), Transparency = NumberSequence.new(0.35, 1),
			Lifetime = NumberRange.new(0.4, 0.8), Speed = NumberRange.new(5, 9), EmissionDirection = Enum.NormalId.Top, SpreadAngle = Vector2.new(30, 30),
			RotSpeed = NumberRange.new(-120, 120), Rate = 0, ZOffset = -0.6, -- mənfi: yaxın planda üzün qabağını örtməsin
		}, kAuraAtt)
		local kLight = new("PointLight", { Color = GOLD, Range = 0, Brightness = 0, Shadows = false }, kaizar.PrimaryPart)
		local kHl = new("Highlight", { FillColor = WHITE, FillTransparency = 1, OutlineColor = GOLD, OutlineTransparency = 1, DepthMode = Enum.HighlightDepthMode.Occluded }, kaizar)
		local markLight = new("PointLight", { Color = MAJIN, Range = 5, Brightness = 0, Shadows = false }, kMark[1])
		-- Gorrumun başından buxar
		local steamHolder = part(folder, WHITE, V(0.4, 0.4, 0.4), CFrame.new(), { Transparency = 1 })
		local steam = new("ParticleEmitter", {
			Texture = "rbxasset://textures/particles/smoke_main.dds", Color = ColorSequence.new(RGB(255, 235, 245)), Size = NumberSequence.new(0.8, 3.5),
			Transparency = NumberSequence.new(0.3, 1), Lifetime = NumberRange.new(0.6, 1.1), Speed = NumberRange.new(6, 10), SpreadAngle = Vector2.new(20, 20),
			EmissionDirection = Enum.NormalId.Top, Rate = 0,
		}, steamHolder)
		-- yer tozu (külək)
		local dustHolder = part(folder, WHITE, V(120, 1, 120), CFrame.new(o + V(0, 2, -8)), { Transparency = 1 })
		new("ParticleEmitter", {
			Texture = "rbxasset://textures/particles/smoke_main.dds", Rate = 10 * q, Lifetime = NumberRange.new(4, 7), Speed = NumberRange.new(4, 8),
			Acceleration = V(5, 0.3, 0), Size = NumberSequence.new(5, 13), Transparency = NumberSequence.new({ NumberSequenceKeypoint.new(0, 1), NumberSequenceKeypoint.new(0.3, 0.78), NumberSequenceKeypoint.new(1, 1) }),
			Color = ColorSequence.new(RGB(176, 140, 112)), RotSpeed = NumberRange.new(-15, 15), EmissionDirection = Enum.NormalId.Right,
		}, dustHolder)
		-- ki-kürəsi (Rion)
		local bubble = part(folder, BLUE, V(0.5, 0.5, 0.5), CFrame.new(RP), { Shape = Enum.PartType.Ball, Material = Enum.Material.ForceField, Transparency = 1 })
		local bubbleCore = part(folder, BLUE, V(0.5, 0.5, 0.5), CFrame.new(RP), { Shape = Enum.PartType.Ball, Transparency = 1 })
		new("PointLight", { Color = BLUE, Range = 14, Brightness = 2.5, Shadows = false }, bubbleCore)
		local ba0 = new("Attachment", { Position = V(0, 1.6, 0) }, bubble)
		local ba1 = new("Attachment", { Position = V(0, -1.6, 0) }, bubble)
		local bTrail = new("Trail", { Attachment0 = ba0, Attachment1 = ba1, Lifetime = 0.7, LightEmission = 1, Color = ColorSequence.new(RGB(170, 220, 255)), Transparency = NumberSequence.new(0.35, 1), WidthScale = NumberSequence.new(1, 0), Enabled = false }, bubble)
		-- son: yanmış krater (əvvəlcə gizli)
		local scorch = {}
		table.insert(scorch, part(folder, RGB(30, 26, 26), V(0.6, 58, 58), CFrame.new(o + V(0, -0.05, -6)) * AXIS_Y, { Shape = Enum.PartType.Cylinder, Material = Enum.Material.Basalt, Transparency = 1 }))
		for i = 1, 18 do
			local a = i / 18 * math.pi * 2
			local r = math.random(4, 24)
			table.insert(scorch, part(folder, RGB(255, 120, 40), V(0.3, 0.12, 0.3) * math.random(1, 3), CFrame.new(o + V(math.cos(a) * r, 0.25, -6 + math.sin(a) * r)), { Transparency = 1 }))
		end

		folder.Parent = workspace

		-- işıq / post effektlər
		lightRig = CutsceneLighting.new() -- "Dusk": qaranlıq qırmızı-bənövşəyi qürub, Atmosphere, CC/Bloom/SunRays/DOF
		lightRig:AttachFaceLights(kHeadPart, KS) -- Vegeta-nın üzünə SpotLight (key) + PointLight (fill) + SpotLight (rim)
		lightRig:AttachBuuLight(named(gorrum, "Head")[1], GS)
		cc, bloom, dof, rays = lightRig.cc, lightRig.bloom, lightRig.dof, lightRig.rays
		restoreLight = function() lightRig:Restore(0) end -- DOF sönür, oyun işığı qayıdır

		audio = CutsceneAudio.new(Config.Audio)
		progress = 1

		---------------------------------------------------------------- vəziyyət
		local cam = workspace.CurrentCamera
		S.st = opts.startAt or 0 -- hekayə vaxtı
		S.insOver = S.st > INS_AT
		S.bar = 0.1
		local fired = {}
		local function once(key: string, t: number, at: number, fn: () -> ())
			if t >= at and not fired[key] then
				fired[key] = true
				local okFn, e = pcall(fn)
				if not okFn then warn("[OpeningCutscene] " .. key .. ": " .. tostring(e)) end
			end
		end
		local function doFlash(color: Color3, from: number, dur: number)
			ui.flash.BackgroundColor3 = color
			ui.flash.BackgroundTransparency = from
			tw(ui.flash, { BackgroundTransparency = 1 }, dur)
		end
		local impulses, insImpulses = {}, {} -- hekayə vaxtı / "qürur" kadrı vaxtı (u)
		local function impulse(t0: number, amp: number, dur: number) table.insert(impulses, { t0, amp, dur }) end
		local function impulseAt(t: number, list: { any }?): number
			local sum = 0
			for _, im in list or impulses do
				local k = (t - im[1]) / im[3]
				if k >= 0 and k < 1 then sum += im[2] * (1 - k) ^ 2 end
			end
			return sum
		end
		local function shakeCF(a: number, t: number, freq: number?): CFrame
			if a <= 0.001 then return CFrame.identity end
			local nz, f = math.noise, freq or 18
			return CFrame.new(nz(t * f, 1.3) * a, nz(t * f, 2.7) * a, 0) * CFrame.Angles(0, 0, nz(t * f * 0.8, 3.1) * a * 0.02)
		end
		-- FOV zərbələri (mənfi = zoom-in), hekayə vaxtında
		local fovKicks = {}
		local function fovKick(t0: number, amt: number, dur: number) table.insert(fovKicks, { t0, amt, dur }) end
		local function fovKickAt(t: number): number
			local sum = 0
			for _, f in fovKicks do
				local k = (t - f[1]) / f[3]
				if k >= 0 and k < 1 then sum += f[2] * math.sin(math.pi * math.min(1, k * 3)) * (1 - k) end
			end
			return sum
		end
		local function speakerAt(list: { any }, tt: number): string?
			for _, l in list do
				if tt >= l.at and tt < l.to then return l.who end
			end
			return nil
		end
		-- ürək döyüntüsü kimi enerji impulsları: 1.2 san -> 0.4 san
		local beats = {}
		do
			local x = 33.6
			while x < 43.2 do
				table.insert(beats, x)
				x += lerp(1.2, 0.4, clamp01((x - 33.2) / 10))
			end
		end
		local function handheld(t: number, a: number): CFrame
			local nz = math.noise
			return CFrame.Angles(nz(t * 0.6, 4.2) * a, nz(t * 0.5, 8.4) * a, nz(t * 0.4, 1.9) * a * 0.5)
		end
		local function groundRing(pos: Vector3, r: number, color: Color3, dur: number, thick: number?)
			dur /= S.rate or 1
			local ring = part(folder, color, V(thick or 0.6, 4, 4), CFrame.new(pos) * AXIS_Y, { Shape = Enum.PartType.Cylinder, Transparency = 0.1 })
			tw(ring, { Size = V(0.2, r * 2, r * 2), Transparency = 1 }, dur, Enum.EasingStyle.Quart)
			Debris:AddItem(ring, dur + 0.05)
		end
		local function dome(pos: Vector3, r: number, color: Color3, dur: number, mat: Enum.Material?)
			dur /= S.rate or 1
			local d = part(folder, color, V(4, 4, 4), CFrame.new(pos), { Shape = Enum.PartType.Ball, Material = mat or Enum.Material.ForceField, Transparency = 0 })
			tw(d, { Size = V(r * 2, r * 2, r * 2), Transparency = 1 }, dur, Enum.EasingStyle.Quart)
			Debris:AddItem(d, dur + 0.05)
		end
		local function dustBurst(pos: Vector3, n: number, speed: number)
			local holder = part(folder, BLACK, V(6, 1, 6), CFrame.new(pos), { Transparency = 1 })
			local e = new("ParticleEmitter", {
				Texture = "rbxasset://textures/particles/smoke_main.dds", Color = ColorSequence.new(RGB(170, 140, 118), RGB(90, 76, 70)),
				Size = NumberSequence.new(3, 11), Transparency = NumberSequence.new(0.4, 1), Lifetime = NumberRange.new(1.2, 2.4),
				Speed = NumberRange.new(speed * 0.6, speed), Drag = 3, SpreadAngle = Vector2.new(180, 8), EmissionDirection = Enum.NormalId.Front,
				Rotation = NumberRange.new(0, 360), RotSpeed = NumberRange.new(-50, 50), Rate = 0,
			}, holder)
			e.TimeScale = S.rate or 1
			e:Emit(math.max(4, math.floor(n * q)))
			Debris:AddItem(holder, 2.6 / (S.rate or 1))
		end
		local function debris(pos: Vector3, n: number, dist: number, dur: number)
			dur /= S.rate or 1
			for _ = 1, math.max(3, math.floor(n * q)) do
				local a = math.random() * math.pi * 2
				local sz = 0.8 + math.random() * 2.4
				local rock = part(folder, RGB(96, 80, 70):Lerp(RGB(56, 48, 46), math.random()), V(sz, sz * 0.8, sz), CFrame.new(pos), { Material = Enum.Material.Slate })
				local d = dist * (0.5 + math.random() * 0.6)
				tw(rock, { CFrame = CFrame.new(pos + V(math.cos(a) * d, 6 + math.random() * 16, math.sin(a) * d)) * CFrame.Angles(math.random() * 6, math.random() * 6, 0), Transparency = 1 }, dur)
				Debris:AddItem(rock, dur + 0.05)
			end
		end
		local function lightning(p0: Vector3, size: number, color: Color3, life: number?, thick: number?, segs: number?)
			local dir = V(math.random() - 0.5, math.random() - 0.2, math.random() - 0.5).Unit
			for _ = 1, segs or 4 do
				dir = (dir + V(math.random() - 0.5, math.random() - 0.5, math.random() - 0.5)).Unit
				local p1 = p0 + dir * (size * (0.4 + math.random() * 0.6))
				local th = thick or 0.16
				local seg = part(folder, math.random() < 0.6 and color or WHITE, V(th, th, (p1 - p0).Magnitude), CFrame.lookAt((p0 + p1) / 2, p1))
				Debris:AddItem(seg, life or 0.07)
				p0 = p1
			end
		end
		local function converge(target: Vector3, radius: number, color: Color3, dur: number)
			local dir = V(math.random() - 0.5, math.random() - 0.3, math.random() - 0.5)
			if dir.Magnitude < 0.05 then dir = V(1, 0, 0) end
			local from = target + dir.Unit * radius * (0.6 + math.random() * 0.5)
			local sz = 0.2 + math.random() * 0.35
			local p = part(folder, math.random() < 0.3 and WHITE or color, V(sz, sz, sz * 6), CFrame.lookAt(from, target), { Transparency = 0.15 })
			tw(p, { CFrame = CFrame.lookAt(target, target + (target - from)), Size = V(0.1, 0.1, sz * 10), Transparency = 0.6 }, dur, Enum.EasingStyle.Quad, Enum.EasingDirection.In)
			Debris:AddItem(p, dur)
		end
		local function crossBlast(pos: Vector3, size: number, color: Color3, dur: number)
			dur /= S.rate or 1
			local face = CFrame.lookAt(pos, cam.CFrame.Position)
			for i = 1, 2 do
				local slab = part(folder, i == 1 and color or WHITE, V(1, 1, 0.3), face * CFrame.Angles(0, 0, i == 1 and 0 or math.pi / 2), { Transparency = 0.05 })
				tw(slab, { Size = V(size * 2.4, size * 0.12, 0.3), Transparency = 1 }, dur, Enum.EasingStyle.Quart)
				Debris:AddItem(slab, dur + 0.05)
			end
		end
		-- yerdə qızılı çatlar
		local cracks = {}
		local function makeCracks(center: Vector3)
			for c = 1, math.max(6, math.floor(14 * q)) do
				local a = c / 14 * math.pi * 2 + (math.random() - 0.5) * 0.35
				local px, pz = center.X + math.cos(a) * 2.5, center.Z + math.sin(a) * 2.5
				for k = 1, 5 do
					a += (math.random() - 0.5) * 0.8
					local len = 2.5 + math.random() * 3
					local nx, nz = px + math.cos(a) * len, pz + math.sin(a) * len
					local mid = V((px + nx) / 2, center.Y + 0.12, (pz + nz) / 2)
					local p = part(folder, GOLD, V(0.45 - k * 0.06, 0.1, len), CFrame.lookAt(mid, V(nx, mid.Y, nz)), { Transparency = 1 })
					table.insert(cracks, { p = p, at = 36.2 + k * 0.4 + c * 0.03, ph = math.random() * 6 })
					px, pz = nx, nz
				end
			end
		end
		-- havaya qalxan daşlar
		local rocks = {}
		local function makeRocks(center: Vector3)
			for i = 1, math.max(6, math.floor(18 * q)) do
				local a = i / 18 * math.pi * 2 + math.random() * 0.3
				local r = 4 + math.random() * 10
				local sz = 0.4 + math.random() * 1.4
				local p0 = center + V(math.cos(a) * r, sz * 0.3, math.sin(a) * r)
				if p0.Z < center.Z and math.abs(p0.X - center.X) < 6 then
					p0 = center + V(math.cos(a) * r, sz * 0.3, math.abs(math.sin(a) * r)) -- qabaq (kamera xətti) boş qalsın
				end
				local p = part(folder, RGB(104, 88, 76), V(sz, sz * 0.8, sz * 1.1), CFrame.new(p0), { Material = Enum.Material.Slate, CastShadow = true })
				table.insert(rocks, { p = p, p0 = p0, h = 3 + math.random() * 8, spin = V(math.random(), math.random(), math.random()) * 2, ph = math.random() * 6, delay = math.random() * 1.2 })
			end
		end
		local function setLine(t: number, list: { any }?)
			local found = nil
			for _, l in list or LINES do
				if t >= l.at and t < l.to then found = l break end
			end
			if found ~= S.curLine then
				S.curLine = found
				if found then
					ui.line.Text = found.text
					ui.line.Font = found.big and Enum.Font.Oswald or Enum.Font.Merriweather
					ui.lineMax.MaxTextSize = found.big and 46 or 30
					ui.who.Text = found.who
					ui.who.TextColor3 = Config.Speakers[found.who] or WHITE
				else
					ui.line.Text = ""
				end
			end
			if found then
				ui.line.MaxVisibleGraphemes = math.floor((t - found.at) * (found.big and 30 or 40))
				local a = math.max(1 - prog(t, found.at, found.at + 0.2), prog(t, found.to - 0.3, found.to))
				ui.line.TextTransparency, ui.who.TextTransparency = a, a
				ui.line.TextStrokeTransparency = 0.3 + 0.7 * a
				ui.who.TextStrokeTransparency = 0.2 + 0.8 * a
			else
				ui.line.TextTransparency, ui.who.TextTransparency = 1, 1
			end
		end
		local function sound(key: string, t: number, at: number, loop: boolean?)
			once("snd_" .. key .. at, t, at, function() audio:play(key, loop) end)
		end
		local function stopSound(key: string, t: number, at: number, fadeT: number?)
			once("stop_" .. key .. at, t, at, function() audio:stop(key, fadeT) end)
		end
		local function hideModel(m: Model)
			for _, d in m:GetDescendants() do
				if d:IsA("BasePart") then d.Transparency = 1 end
			end
		end

		-- giriş: qaradan açıl
		tw(ui.fade, { BackgroundTransparency = 1 }, 1.0)
		task.delay(1.3, function()
			if ui.load.Parent and (not opts.loading or game:IsLoaded()) then ui.load.Visible = false end
		end)

		---------------------------------------------------------------- kamera planları
		-- at/to = hekayə vaxtı, ease = EASE açarı, hold = sonda kamera dayanır (san), roll = Dutch bucağı,
		-- bar = letterbox (ekranın payı), hand = əl titrəməsi. frame(k, c, t) -> pos, look, fov, focus?
		local DZ_W = 2 * 9 * math.tan(math.rad(13)) -- dolly-zoom: subyektin kadrdakı eni sabit qalır
		local SHOTS = {
			{ at = 0, to = 4, ease = "Sine", hold = 0.3, frame = function(k)
				return (o + V(-28, 22, 22)):Lerp(o + V(-11, 11, 29), k), o + V(0, 4, -10), 50, 40
			end },
			{ at = 4, to = 7.5, ease = "Quart", hold = 0.4, roll = 0.03, frame = function(k, c)
				return (o + V(2.4, 1.2, -9.2)):Lerp(o + V(1.4, 1.9, -12.6), k), c.gHead - V(0, 0.8, 0), lerp(60, 54, k)
			end },
			{ at = 7.5, to = 11, ease = "Sine", hold = 0.4, frame = function(k, c)
				-- çiyin üstündən: kamera saçdan yana/aşağı, saç kadrın yalnız kənarında qalır
				return (kStart * CFrame.new(3.1, 5.6, 4.6)).Position:Lerp((kStart * CFrame.new(2.8, 5.6, 3.8)).Position, k), c.gHead, 46
			end },
			-- qərar: dolly-zoom (kamera yaxınlaşır, FOV açılır, fon "uzanır")
			{ at = 11, to = 14.5, ease = "Sine", hold = 0.5, bar = 0.14, hand = 0.006, frame = function(k, c)
				local look = c.kHead + V(0, 0.15, 0)
				local dir = ((kStart * CFrame.new(0.6, 6.0, -7.2)).Position - look).Unit
				local d = lerp(9, 3.6, k)
				return look + dir * d, look, 2 * math.deg(math.atan(DZ_W / (2 * d)))
			end },
			{ at = 14.5, to = 18, ease = "Sine", hold = 0.3, bar = 0.12, frame = function(k, c)
				return (o + V(17, 4.4, -5)):Lerp(o + V(15.5, 3.6, -1.6), k), c.kChest:Lerp(c.rHead, 0.45) - V(0, 0.6, 0), 42
			end },
			{ at = 18, to = 22.5, ease = "Sine", hold = 0.5, bar = 0.14, frame = function(k, c)
				-- yandan iki-plan: solda Vegeta profili, dərində Trunks (baş arxadan örtməsin)
				-- kamera Vegeta-nın yanında, bir az qabaqda: onun profili + Trunks-un üzü birlikdə
				return (kKneel * CFrame.new(-5.0, 4.1, -1.3)).Position:Lerp((kKneel * CFrame.new(-4.5, 4.0, -1.9)).Position, k), c.rHead:Lerp(c.kHead, 0.4), lerp(32, 27, k)
			end },
			{ at = 22.5, to = 26, ease = "Sine", hold = 0.4, bar = 0.14, hand = 0.007, frame = function(k, c)
				local d = c.rHead - c.kHead
				local perp = V(d.X, 0, d.Z).Unit:Cross(Vector3.yAxis)
				local mid = c.kHead:Lerp(c.rHead, 0.62)
				return mid + perp * lerp(4.6, 3.8, k) + V(0, 0.4, 0), mid - V(0, 0.3, 0), 30
			end },
			{ at = 26, to = 29, ease = "Linear", bar = 0.12, frame = function(_, c, t)
				local pos = KN + V(-9, 1.3, 9)
				return pos, c.rHead:Lerp(c.kHead, 0.35 * (1 - prog(t, 26, 28))), 55, (pos - c.kHead).Magnitude
			end },
			{ at = 29, to = 32.5, ease = "Sine", hold = 0.6, bar = 0.14, hand = 0.008, frame = function(k, c)
				return c.kHead + kKneel.RightVector * lerp(4.8, 4.0, k) + V(0, -0.35, 0) + kKneel.LookVector * 0.8, c.kHead + V(0, 0.25, 0), 36
			end },
			{ at = 32.5, to = 36, ease = "Quart", hold = 0.2, frame = function(k, c)
				local pos = (kStart * CFrame.new(0.5, 1.2, -8.8)).Position:Lerp((kStart * CFrame.new(0.2, 1.8, -5.6)).Position, k)
				return pos, c.kHead - V(0, 0.7, 0), lerp(58, 47, k), (pos - c.kHead).Magnitude
			end },
			{ at = 36, to = 39.5, ease = "Sine", frame = function(k, c)
				local ang, r = lerp(-0.55, 2.9, k), lerp(12, 9, k)
				return o + V(math.sin(ang) * r, lerp(3.2, 5.8, k), -math.cos(ang) * r), c.kChest + V(0, 0.9, 0), 50, r
			end },
			-- Buu-nun qorxusu: kəskin zoom, Back easing ilə overshoot
			{ at = 39.5, to = 42, ease = "Linear", roll = -0.04, frame = function(_, c, t)
				return (c.gB * CFrame.new(0.6, 8.6, -6.8)).Position, c.gHead, lerp(70, 50, EASE.Back(clamp01((t - 39.5) / 0.45)))
			end },
			-- son üz: çox yaxın, yavaş itələmə (sükut + slow-motion)
			{ at = 42, to = 44.5, ease = "Linear", bar = 0.14, hand = 0.004, frame = function(k, c)
				-- başın öz baxış istiqamətindən: geri əyilsə də üz kadrın mərkəzində qalır
				local hcf = kHeadPart.CFrame
				local head = hcf.Position
				return head + hcf.LookVector * lerp(5.2, 4.0, k) + hcf.UpVector * 0.2, head + hcf.UpVector * 0.05, lerp(28, 23, k)
			end },
			-- partlayış: geniş plan, FOV 68 -> 90 açılır, letterbox tam açıq
			{ at = 44.5, to = 48.5, ease = "Quart", bar = 0, frame = function(k)
				return (o + V(-105, 34, 135)):Lerp(o + V(-135, 50, 172), k), o + V(0, 22, -8), lerp(68, 90, k), 180
			end },
			{ at = 48.5, to = END_T, ease = "Sine", hold = 0.6, frame = function(k)
				return (o + V(-26, 34, 34)):Lerp(o + V(-24, 10, 32), k), o + V(0, 2, -8), 50, 40
			end },
		}

		---------------------------------------------------------------- hər kadr
		local finished = false
		local function step()
			if S.skipped then finished = true return end
			-- hekayə vaxtı rateAt sürəti ilə axır; "qürur" kadrı boyunca INS_AT-da dayanır (kadr öz u vaxtı ilə gedir)
			local now = os.clock()
			local dt = math.min(now - (S.lastNow or now), 0.1)
			S.lastNow = now
			if S.insU then
				S.insU += dt
				if S.insU >= INS_LEN then
					S.insU = nil
					S.insOver = true
				end
			else
				local prev = S.st
				S.st += dt * rateAt(S.st)
				if not S.insOver and prev < INS_AT and S.st >= INS_AT then
					S.st = INS_AT
					S.insU = 0
				end
			end
			local ins = S.insU ~= nil
			local u = S.insU or -1
			local t = S.st
			local frozen = ins and u >= 3.4 -- poster kadrı: hər şey donur
			S.rate = ins and 1 or rateAt(t)
			if t >= END_T then finished = true return end
			OpeningCutscene.T, OpeningCutscene.U = t, S.insU -- test / debug üçün cari vaxt
			-- slow-motion partikllərə də: TimeScale yalnız dəyişəndə yazılır
			if not ins then
				local r = math.floor(S.rate * 20 + 0.5) / 20
				if r ~= S.pScale then
					S.pScale = r
					for _, d in folder:GetDescendants() do
						if d:IsA("ParticleEmitter") then d.TimeScale = r end
					end
				end
			end

			-------------------------------- Kaizar: yer + poza
			local kBase, kPose = kStart, P.Proud
			if t < 11 then
				kPose = P.Proud
			elseif t < 14.5 then
				kPose = lerpPose(P.Proud, P.Regret, prog(t, 11.2, 12.4))
			elseif t < 16.2 then
				-- Riona tərəf yeriş
				local k = clamp01((t - 14.6) / 1.6)
				local pos = o:Lerp(KN, smooth(k))
				local face = CFrame.lookAt(pos, pos + (KN - o).Unit)
				local turnIn = prog(t, 14.5, 14.9)
				kBase = kStart:Lerp(face, turnIn)
				kBase = CFrame.new(pos) * kBase.Rotation
				kPose = walk(lerpPose(P.Regret, P.Proud, turnIn), (t - 14.6) * 9)
			elseif t < 28.6 then
				local turn = prog(t, 16.2, 16.6)
				local arrive = CFrame.lookAt(KN, KN + (KN - o).Unit)
				kBase = arrive:Lerp(kKneel, turn)
				if t < 22.6 then
					kPose = lerpPose(P.Proud, P.Kneel, sp(t, 16.4, 17.6))
				elseif t < 25.8 then
					kPose = lerpPose(P.Kneel, P.Touch, slowEnd(t, 22.9, 24.0))
				elseif t < 26.3 then
					kPose = lerpPose(P.Touch, P.Kneel, prog(t, 25.8, 26.3))
				else
					kPose = lerpPose(P.Kneel, P.Send, sp(t, 26.5, 27.9))
				end
			elseif t < 32.5 then
				kBase = kKneel
				kPose = lerpPose(P.Send, P.LookUp, prog(t, 28.6, 29.6))
			else
				-- 32.5: anında Gorrumun qarşısına qayıdır
				local lift = 1.2 * prog(t, 38, 42)
				kBase = kStart * CFrame.new(0, lift, 0)
				if t < 36 then
					kPose = lerpPose(P.LookUp, P.Gather, sp(t, 32.55, 33.6))
				elseif t < 38.2 then
					kPose = tremble(P.Gather, t, 0.6 + prog(t, 36, 38.2))
				elseif t < 43.8 then
					kPose = tremble(lerpPose(P.Gather, P.Scream, sp(t, 38.1, 38.9, 1.6)), t, 1.6)
				else
					kPose = tremble(lerpPose(P.Scream, P.Spread, sp(t, 43.7, 44.4)), t, t >= 43.3 and 0.4 or 1.0)
				end
			end
			if ins then kPose = insertPose(u) end
			-- nəfəs
			if not frozen then
				-- nəfəs: sakit 1.6 / kədər dərin-yavaş 1.2 / enerji tez 3.5
				local br, ba = 1.6, 0.015
				if t >= 11 and t < 32.5 then br, ba = 1.2, 0.022 elseif t >= 32.5 then br, ba = 3.5, 0.03 end
				kPose = add(kPose, { chest = V(math.sin(now * br) * ba, 0, 0) })
			end
			kP.Apply(kPose, kBase)
			kaizar.PrimaryPart.CFrame = kBase * CFrame.new(0, 2.8 * KS, 0)
			local kHead = (kBase * CFrame.new(0, 5.9 * KS, 0)).Position
			local kChest = (kBase * CFrame.new(0, 4.4 * KS, 0)).Position

			-------------------------------- Rion
			local rBase, rPose = rBase0, P.Plead
			local rHeadOff = 5.9 * RS
			if t < 24.0 then
				rPose = add(P.Plead, { head = V(math.sin(t * 2.2) * 0.03, 0, 0), chest = V(math.sin(now * 2.6) * 0.02, 0, 0) })
			elseif t < 26 then
				rPose = lerpPose(P.Plead, P.Sleep, prog(t, 24.0, 24.6))
			else
				-- ki-kürəsində yuxarı və uzağa uçur
				local k = clamp01((t - 26.4) / 5.5)
				local rise = 46 * (k ^ 1.6)
				local drift = (RP - o).Unit * 30 * (k ^ 2)
				rBase = CFrame.new(RP + drift + V(0, 1.2 * prog(t, 26, 26.4) + rise, 0)) * rBase0.Rotation
				rPose = lerpPose(P.Sleep, P.Float, prog(t, 26, 26.8))
			end
			if t < 32.5 then
				rP.Apply(rPose, rBase)
				rion.PrimaryPart.CFrame = rBase * CFrame.new(0, 2.8 * RS, 0)
			elseif not S.rionGone then
				S.rionGone = true
				rion.Parent = nil
			end
			local rHead = (rBase * CFrame.new(0, rHeadOff, 0)).Position

			-------------------------------- Gorrum
			local gPose
			if t < 7.5 then
				gPose = add(P.Laugh, { pel = V(0, math.abs(math.sin(t * 7)) * 0.18, 0), chest = V(math.sin(t * 14) * 0.05, 0, 0) })
			elseif t < 39.5 then
				gPose = add(lerpPose(P.Laugh, P.Grin, sp(t, 7.45, 8.4)), { chest = V(math.sin(t * 1.3) * 0.03, 0, 0) })
				if t >= 36 then gPose = lerpPose(gPose, P.Fear, prog(t, 37.5, 39) * 0.4) end
			else
				gPose = tremble(lerpPose(P.Grin, P.Fear, sp(t, 39.45, 40.1, 1.4)), t, 1.2)
			end
			local gB = gBase * CFrame.new(0, 0, prog(t, 36, 44) * 2)
			if t < 44.9 then
				gP.Apply(gPose, gB)
				gorrum.PrimaryPart.CFrame = gB * CFrame.new(0, 2.8 * GS, 0)
			end
			local gHead = (gB * CFrame.new(0, 5.9 * GS, 0)).Position
			steamHolder.CFrame = CFrame.new(gHead + V(0, 0.9 * GS, 0))
			steam.Rate = (t > 4.3 and t < 7.4) and 30 * q or ((t > 39.6 and t < 42) and 45 * q or 0)

			-------------------------------- Majin "M", gözlər, göz yaşı
			local glow = 0
			if t >= 7.6 and t < 11 then
				glow = 0.55 + 0.25 * math.sin(t * 5)
			elseif t >= 11 and t < 13 then
				glow = 0.55 * (1 - prog(t, 11, 13))
			elseif t >= 42 then
				glow = 0.6 + 0.4 * prog(t, 42, 43.5)
			end
			if ins then glow = frozen and 0.9 or 0.55 + 0.3 * math.sin(u * 9) end
			for _, mp in kMark do
				if glow > 0.05 then
					mp.Material = Enum.Material.Neon
					mp.Color = (t >= 42 and MAJIN:Lerp(WHITE, prog(t, 43, 44.3)) or MAJIN):Lerp(RGB(24, 10, 16), 1 - glow)
				else
					mp.Material = Enum.Material.SmoothPlastic
					mp.Color = RGB(24, 10, 16)
				end
			end
			markLight.Brightness = glow * 3
			-- göz qırpma (2-4 san), qərar anında gözlər yumulu
			if now >= (S.kBlinkNext or 0) then
				S.kBlinkUntil, S.kBlinkNext = now + 0.12, now + 2 + math.random() * 2
			end
			if now >= (S.rBlinkNext or 0) then
				S.rBlinkUntil, S.rBlinkNext = now + 0.11, now + 1.8 + math.random() * 2
			end
			local kOpen = not (t >= 12.4 and t < 14.4) and (frozen or now >= (S.kBlinkUntil or 0))
			if kOpen ~= S.kEyeOpen then
				S.kEyeOpen = kOpen
				setEyes(kaizar, kOpen)
			end
			local rOpen = t < 24.3 and now >= (S.rBlinkUntil or 0)
			if rOpen ~= S.rEyeOpen and t < 32.5 then
				S.rEyeOpen = rOpen
				setEyes(rion, rOpen)
			end
			-- göz yaşı yanaqdan aşağı axır: Tear -> TearB -> TearC, sonra solur
			local fade = 0.6 * prog(t, 31.9, 32.4)
			for i, list in { kTear, kTearB, kTearC } do
				local at = 30.8 + (i - 1) * 0.45
				for _, tp in list do
					tp.Transparency = (t >= at and t < 32.5) and (0.15 + (1 - prog(t, at, at + 0.25)) * 0.85 + fade) or 1
				end
			end
			-- ağız / qaş: emosiya + danışarkən ağız açılıb-yumulur
			local who = ins and speakerAt(INS_LINES, u) or speakerAt(LINES, t)
			local flap = math.sin(now * 23) > 0.05
			local kM, kB = "frown", "angry"
			if (t >= 11 and t < 14.5) or (t >= 18.6 and t < 32.5) then kB = "sad" end
			if t >= 29.4 and t < 32.5 then kM = "soft" end
			if t >= 38.1 and t < 42 then kM = "scream" end
			if ins then kM, kB = "smirk", "angry" end
			if who == "VEGETA" and kM ~= "scream" and not frozen and flap then kM = "talk" end
			kMouthSet(kM)
			kBrowSet(kB)
			if t < 32.5 then rMouthSet((who == "TRUNKS" and flap) and "talk" or "neutral") end
			local gM = "grin"
			if t < 7.5 then
				gM = math.sin(now * 14) > -0.2 and "laugh" or "grin"
			elseif t >= 39.5 then
				gM = (who == "MAJIN BUU" and flap) and "laugh" or "fear"
			end
			gMouthSet(gM)
			-- M ağaranda gözlər də parlayır
			if t >= 43 then
				for _, e in kEyes do
					e.Material = Enum.Material.Neon
				end
			end

			-------------------------------- aura / enerji
			if t < 33.2 then
				-- SSJ2 sükunəti: zəif qızılı aura + bədəndə tək-tük mavi ildırım (vida səhnəsində daha sakit)
				local calm = (t >= 16.2 and t < 32.5) and 0.45 or 1
				kAura.Rate = 10 * q * calm
				kAura.Size = NumberSequence.new({ NumberSequenceKeypoint.new(0, 1.5), NumberSequenceKeypoint.new(1, 0.15) })
				kLight.Range, kLight.Brightness = 10, 0.5 * calm
				if math.random() < 0.07 * q * calm then
					lightning(kChest + V(math.random() - 0.5, math.random() * 1.6 - 0.9, math.random() - 0.5) * 2.2, 0.7 + math.random() * 0.6, BLUE, 0.06, 0.07, 3)
				end
			else
				local lvl = prog(t, 33.2, 36) + prog(t, 36, 38.5) + prog(t, 41, 44)
				kAura.Rate = (25 + lvl * 45) * q
				kAura.Size = NumberSequence.new({ NumberSequenceKeypoint.new(0, 2.2 + lvl * 0.9), NumberSequenceKeypoint.new(1, 0.2) })
				if t >= 42 then kAura.Color = ColorSequence.new(WHITE, KI_W:Lerp(GOLD, 1 - prog(t, 42, 44))) end
				-- zəif saxla: güclü olanda Buu və ağ zireh ağarıb rəngini itirir
				kLight.Range = 12 + lvl * 6
				kLight.Brightness = 0.5 + lvl * 0.35 + 1.5 * math.max(0, 1 - (now - (S.beatAt or -9)) / 0.2)
				kHl.OutlineTransparency = 1 - 0.7 * prog(t, 33.2, 34)
				kHl.FillTransparency = 1 - 0.85 * prog(t, 44.1, 44.55) -- üz "Ending this" boyu oxunaqlı qalır
				-- 38.2 qışqırıqla qızılı saç (ağdan qızıla keçir), "qürur" kadrında parıldayır
				local hc
				if t < 38.2 then
					hc = SSJ:Lerp(KI_W, 0.35 * prog(t, 36, 38.2))
				elseif ins then
					hc = SSJ:Lerp(KI_W, frozen and 0.2 or 0.12 + 0.1 * math.sin(u * 22))
				else
					hc = SSJ:Lerp(KI_W, 0.6 * (1 - prog(t, 38.2, 38.9)))
				end
				for _, hp in kHair do hp.Color = hc end
			end
			if t >= 36 and t < 42 and not frozen and math.random() < (0.25 + prog(t, 36, 44) * 0.5) * q then
				lightning(kChest + V(math.random() - 0.5, math.random() - 0.3, math.random() - 0.5) * 2.4, 1.4 + math.random() * 1.2, BLUE)
			end
			if t >= 36 and t < 42 and not frozen and math.random() < 0.55 * q then
				converge(kChest, 6.5, GOLD, 0.4)
			end
			once("cracks", t, 36, function()
				makeCracks(o)
				makeRocks(o)
			end)
			for _, cr in cracks do
				if t >= cr.at and t < 44.6 then
					cr.p.Transparency = 0.1 + 0.3 * (0.5 + 0.5 * math.sin(t * 6 + cr.ph))
					cr.p.Color = GOLD:Lerp(WHITE, prog(t, 41, 44) * 0.8)
				elseif t >= 44.6 then
					cr.p.Transparency = 1
				end
			end
			for _, r in rocks do
				if t < 44.6 then
					local k = prog(t, 36.3 + r.delay, 40 + r.delay)
					local bob = math.sin(t * 2 + r.ph) * 0.3 * k
					r.p.CFrame = CFrame.new(r.p0 + V(0, r.h * k + bob, 0)) * CFrame.Angles(r.spin.X * t * k, r.spin.Y * t * k, r.spin.Z * t * k)
				elseif not r.gone then
					r.gone = true
					r.p.Transparency = 1
				end
			end

			-------------------------------- hadisələr
			sound("MusicTension", t, 0, true)
			sound("Wind", t, 0, true)
			sound("Laugh", t, 4.4)
			stopSound("MusicTension", t, 11, 1.2)
			sound("MusicPiano", t, 11, true)
			once("mark", t, 7.7, function() doFlash(MAJIN, 0.88, 0.4) end)
			-- işıq presetləri (hər plan üçün yumşaq keçid)
			once("lp_tension", t, 4, function() lightRig:ApplyPreset("Tension", 1.2) end)
			once("lp_close", t, 11, function() lightRig:ApplyPreset("Closeup", 1.0) end)
			once("lp_farewell", t, 14.5, function() lightRig:ApplyPreset("Farewell", 2.0) end)
			once("lp_silence", t, 29, function() lightRig:ApplyPreset("Silence", 1.2) end)
			once("lp_power", t, 33.2, function() lightRig:ApplyPreset("PowerUp", 1.5) end)
			once("lp_end", t, 42, function() lightRig:ApplyPreset("Pride", 0.8) end)
			-- diz yerə dəyir: toz + kiçik zərbə
			once("kneelDust", t, 17.2, function()
				dustBurst(KN + V(0, 0.6, 0), 8, 14)
				impulse(17.2, 0.25, 0.4)
			end)
			-- vida -> enerji: qısa qaraya düşmə
			once("dip", t, 32.36, function()
				tw(ui.fade, { BackgroundTransparency = 0 }, 0.1)
				task.delay(0.16, function() tw(ui.fade, { BackgroundTransparency = 1 }, 0.3) end)
			end)
			-- enerji 2-ci mərhələ
			once("stage2", t, 36, function()
				doFlash(GOLD, 0.75, 0.35)
				dome(kChest, 14, GOLD, 0.7)
				impulse(36, 0.5, 0.5)
				fovKick(36, -4, 0.6)
			end)
			-- ürək döyüntüsü: getdikcə sıxlaşan enerji dalğaları
			for i, bt in beats do
				once("beat" .. i, t, bt, function()
					audio:play("Heartbeat")
					dome(kChest, 4 + i * 0.3, GOLD, 0.35)
					groundRing(o + V(0, 0.3, 0), 7 + i * 0.6, GOLD, 0.5, 0.4)
					impulse(bt, 0.12 + i * 0.018, 0.25)
					S.beatAt = os.clock()
				end)
			end
			-- partlayışdan əvvəl sükut: səs kəsilir, hər şey yavaşlayır
			once("silence", t, 43.25, function()
				audio:stopAll(0.25)
				doFlash(WHITE, 0.92, 0.6)
			end)
			once("touch", t, 24.0, function()
				sound("Ting", t, 24.0)
				local g = part(folder, BLUE, V(0.3, 0.3, 0.3), CFrame.new(rHead + (kHead - rHead).Unit * 0.4), { Shape = Enum.PartType.Ball, Transparency = 0.1 })
				tw(g, { Size = V(2.2, 2.2, 2.2), Transparency = 1 }, 0.8)
				Debris:AddItem(g, 0.85)
				doFlash(BLUE, 0.85, 0.5)
			end)
			once("bubble", t, 26.0, function()
				sound("Whoosh", t, 26.0)
				bubble.Transparency, bubbleCore.Transparency = 0.1, 0.85
				tw(bubble, { Size = V(6.5, 6.5, 6.5) }, 0.5, Enum.EasingStyle.Back)
				tw(bubbleCore, { Size = V(5.2, 5.2, 5.2) }, 0.5, Enum.EasingStyle.Back)
				bTrail.Enabled = true
			end)
			if t >= 26 and t < 32.5 then
				local c = (rBase * CFrame.new(0, 2.4 * RS, 0)).Position
				bubble.CFrame, bubbleCore.CFrame = CFrame.new(c), CFrame.new(c)
			elseif t >= 32.5 and bubble.Parent then
				bubble:Destroy()
				bubbleCore:Destroy()
			end
			once("flashStep", t, 32.5, function()
				stopSound("MusicPiano", t, 32.5, 0.8)
				local g = part(folder, WHITE, V(2, 2, 2), CFrame.new(KN + V(0, 3, 0)), { Shape = Enum.PartType.Ball, Transparency = 0.2 })
				tw(g, { Size = V(7, 7, 7), Transparency = 1 }, 0.35)
				Debris:AddItem(g, 0.4)
			end)
			once("ignite", t, 33.2, function()
				sound("MusicEpic", t, 33.2, true)
				sound("ChargeHum", t, 33.2, true)
				doFlash(GOLD, 0.6, 0.45)
				dome(kChest, 9, GOLD, 0.6)
				groundRing(o + V(0, 0.3, 0), 14, GOLD, 0.7)
				dustBurst(o + V(0, 0.8, 0), 24, 40)
				impulse(33.2, 0.6, 0.6)
			end)
			once("scream", t, 38.2, function()
				sound("Thunder", t, 38.2)
				fovKick(38.2, -12, 0.9)
				transformSSJ(kChest)
				doFlash(KI_W, 0.3, 0.6)
				dome(kChest, 22, GOLD, 0.9)
				groundRing(o + V(0, 0.4, 0), 30, GOLD, 0.9, 1)
				dustBurst(o + V(0, 1, 0), 50, 70)
				debris(o, 14, 40, 1.3)
				impulse(38.2, 1.6, 1.4)
			end)
			once("gFear", t, 39.5, function()
				sound("Thunder", t, 39.5)
				impulse(39.5, 0.5, 0.5)
			end)
			once("ending", t, 42.6, function()
				stopSound("MusicEpic", t, 42.6, 0.6)
				stopSound("ChargeHum", t, 42.6, 1.2)
				impulse(42.6, 0.4, 1.8)
			end)
			-- partlayış
			once("boom", t, 44.6, function()
				sound("Boom", t, 44.6)
				stopSound("Wind", t, 44.6, 0.3)
				ui.flash.BackgroundColor3 = WHITE
				ui.flash.BackgroundTransparency = 0.05
				tw(ui.flash, { BackgroundTransparency = 0.82 }, 0.6 / S.rate)
				hideModel(kaizar)
				kAura.Enabled = false
				crossBlast(kChest, 70, GOLD, 1.4)
				local core = part(folder, KI_W, V(3, 3, 3), CFrame.new(kChest), { Shape = Enum.PartType.Ball })
				new("PointLight", { Color = KI_W, Range = 60, Brightness = 10, Shadows = false }, core)
				tw(core, { Size = V(190, 190, 190) }, 3.0 / S.rate, Enum.EasingStyle.Quart)
				local shell = part(folder, GOLD, V(5, 5, 5), CFrame.new(kChest), { Shape = Enum.PartType.Ball, Material = Enum.Material.ForceField })
				tw(shell, { Size = V(240, 240, 240) }, 3.0 / S.rate, Enum.EasingStyle.Quart)
				local pillar = part(folder, WHITE, V(2, 4, 4), CFrame.new(kChest) * AXIS_Y, { Shape = Enum.PartType.Cylinder, Transparency = 0.2 })
				tw(pillar, { Size = V(900, 60, 60), Transparency = 0.6 }, 1.6 / S.rate, Enum.EasingStyle.Quart)
				S.blast = { core, shell, pillar }
				groundRing(o + V(0, 0.5, 0), 260, GOLD, 2.2, 1.4)
				dustBurst(o + V(0, 1, 0), 70, 120)
				debris(o, 30, 90, 1.8)
				impulse(44.6, 3.2, 2.6)
				fovKick(44.6, 6, 1.2)
				lightRig:ApplyPreset("Blast", 0.4)
			end)
			once("boom2", t, 44.85, function() groundRing(o + V(0, 0.6, 0), 200, WHITE, 1.8) end)
			-- Gorrum işıqda parçalanır
			once("gDust", t, 44.9, function()
				for _, d in gorrum:GetDescendants() do
					if d:IsA("BasePart") and d.Transparency < 1 then
						local away = (d.Position - kChest)
						away = V(away.X, 0, away.Z).Unit
						tw(d, { CFrame = d.CFrame + away * (6 + math.random() * 10) + V(0, 3 + math.random() * 8, 0), Transparency = 1, Color = WHITE }, 0.9 + math.random() * 0.6)
					end
				end
			end)
			once("white", t, 47.6, function() tw(ui.flash, { BackgroundTransparency = 0 }, 0.8) end)
			-- sükut
			once("after", t, 48.5, function()
				for _, b in S.blast or {} do b:Destroy() end
				gorrum.Parent = nil
				for i, sp in scorch do sp.Transparency = i == 1 and 0 or 0.2 end
				ui.flash.BackgroundTransparency = 0
				tw(ui.flash, { BackgroundTransparency = 1 }, 2.0, Enum.EasingStyle.Sine)
				lightRig:ApplyPreset("Aftermath", 1.5)
				local smoke = part(folder, BLACK, V(30, 1, 30), CFrame.new(o + V(0, 1, -6)), { Transparency = 1 })
				new("ParticleEmitter", {
					Texture = "rbxasset://textures/particles/smoke_main.dds", Rate = 9 * q, Lifetime = NumberRange.new(5, 8), Speed = NumberRange.new(1, 3),
					Acceleration = V(1.5, 1.2, 0), Size = NumberSequence.new(5, 16), Transparency = NumberSequence.new({ NumberSequenceKeypoint.new(0, 1), NumberSequenceKeypoint.new(0.3, 0.6), NumberSequenceKeypoint.new(1, 1) }),
					Color = ColorSequence.new(RGB(92, 90, 96)), RotSpeed = NumberRange.new(-10, 10),
				}, smoke)
				local mote = part(folder, GOLD, V(0.5, 0.5, 0.5), CFrame.new(o + V(0, 2, 0)), { Shape = Enum.PartType.Ball })
				new("PointLight", { Color = GOLD, Range = 9, Brightness = 2.5, Shadows = false }, mote)
				tw(mote, { CFrame = CFrame.new(o + V(1.5, 26, -3)) }, 4.5, Enum.EasingStyle.Sine)
			end)
			sound("Wind", t, 48.6, true)
			once("logo", t, 51.6, function()
				sound("MusicSting", t, 51.6)
				showLogo(ui)
			end)

			-------------------------------- "Şahzadənin qüruru" kadrı
			local fistPos = kFistR.Position
			if ins then
				once("insIn", u, 0, function()
					S.insIn = true
					S.insGui = buildInsertGui(gui)
					audio:play("Thunder")
					audio:play("Crackle", true)
					doFlash(KI_W, 0.05, 0.55)
					setFist(true)
					lightRig:ApplyPreset("Pride", 0.5)
					table.insert(insImpulses, { 0, 0.9, 0.6 })
				end)
				once("insClench", u, 1.0, function()
					audio:play("Impact")
					crossBlast(fistPos, 6, GOLD, 0.45)
					local ring = part(folder, GOLD, V(0.3, 0.6, 0.6), CFrame.lookAt(fistPos, cam.CFrame.Position) * CFrame.Angles(0, math.pi / 2, 0), { Shape = Enum.PartType.Cylinder, Transparency = 0.1 })
					tw(ring, { Size = V(0.1, 7, 7), Transparency = 1 }, 0.45, Enum.EasingStyle.Quart)
					Debris:AddItem(ring, 0.5)
					groundRing(o + V(0, 0.4, 0), 18, GOLD, 0.8)
					dustBurst(o + V(0, 0.8, 0), 18, 45)
					doFlash(GOLD, 0.65, 0.3)
					table.insert(insImpulses, { 1.0, 1.1, 0.5 })
				end)
				once("insFreeze", u, 3.4, function()
					audio:play("Impact")
					-- impact frame: 1 kadr qara, sonra ağ
					ui.flash.BackgroundColor3 = BLACK
					ui.flash.BackgroundTransparency = 0
					task.delay(0.06, function()
						ui.flash.BackgroundColor3 = WHITE
						ui.flash.BackgroundTransparency = 0.15
						tw(ui.flash, { BackgroundTransparency = 1 }, 0.4)
					end)
					kAura.TimeScale, streak.TimeScale = 0.06, 0.06
					for _ = 1, math.max(5, math.floor(12 * q)) do
						local side = math.random() < 0.5 and -1 or 1
					lightning((kBase * CFrame.new(side * (1.6 + math.random() * 1.8), 0.8 + math.random() * 5.5, 0.6)).Position, 1.6 + math.random() * 1.4, BLUE, 1.7, 0.13, 4)
					end
					local g = S.insGui
					g.shuffle()
					g.showLines(true)
					tw(g.card, { Position = UDim2.fromScale(0.05, 0.5) }, 0.45, Enum.EasingStyle.Back)
					tw(g.kanji, { TextTransparency = 0.45 }, 0.3)
					tw(g.kanjiStroke, { Transparency = 0.4 }, 0.3)
					tw(cc, { TintColor = RGB(255, 236, 196), Contrast = 0.45, Saturation = 0.35, Brightness = 0.05 }, 0.15)
					tw(bloom, { Intensity = 1.3 }, 0.15)
					table.insert(insImpulses, { 3.4, 0.7, 0.35 })
				end)
				once("insOut", u, 4.55, function()
					local g = S.insGui
					tw(g.card, { Position = UDim2.fromScale(0.05, 0.47) }, 0.3)
					for _, l in { g.name, g.sub, g.kanji } do tw(l, { TextTransparency = 1 }, 0.3) end
					ui.flash.BackgroundColor3 = WHITE
					tw(ui.flash, { BackgroundTransparency = 0.05 }, 0.4, Enum.EasingStyle.Quad, Enum.EasingDirection.In)
				end)
				-- ildırım: əvvəl yumruq ətrafında, sonra bütün bədəndə; donmuş kadrda yenisi yoxdur
				if not frozen then
					local n = (math.random() < 0.7 and 1 or 0) + (math.random() < 0.35 * q and 1 or 0)
					for _ = 1, n do
						if u < 1.3 then
							lightning(fistPos + V(math.random() - 0.5, math.random() - 0.5, math.random() - 0.5) * 1.2, 0.9 + math.random() * 0.8, WHITE, 0.08, 0.1)
						else
							-- yanlarda (üzün qabağından keçməsin)
						local side = math.random() < 0.5 and -1 or 1
						lightning((kBase * CFrame.new(side * (1.5 + math.random() * 1.6), 1 + math.random() * 5, 0.4)).Position, 1.8 + math.random() * 2, BLUE, 0.08, 0.18, 5)
						end
					end
				else
					local g = S.insGui
					if g and now - (S.insShuffle or 0) > 0.07 then
						S.insShuffle = now
						g.shuffle()
					end
				end
				streakBox.CFrame = kBase * CFrame.new(0, 1.2, 1.6)
				streak.Rate = (u < 1.3 and 30 or 70) * q
			elseif S.insIn and not S.insDone then
				-- kadrdan çıxış: hər şeyi əvvəlki halına qaytar
				S.insDone = true
				audio:stop("Crackle", 0.4)
				if S.insGui then S.insGui.root:Destroy() end
				setFist(false)
				streak.Rate = 0
				kAura.TimeScale, streak.TimeScale = 1, 1
				lightRig:ApplyPreset("PowerUp", 0.3)
				tw(ui.flash, { BackgroundTransparency = 1 }, 0.35)
			end

			-------------------------------- kamera (SHOTS cədvəli)
			local c = { kBase = kBase, kHead = kHead, kChest = kChest, rHead = rHead, gHead = gHead, gB = gB }
			local shot = SHOTS[#SHOTS]
			for _, sh in SHOTS do
				if t < sh.to then shot = sh break end
			end
			local span = math.max(0.05, shot.to - shot.at - (shot.hold or 0))
			local k = EASE[shot.ease or "Sine"](clamp01((t - shot.at) / span))
			local pos, look, fov, focus = shot.frame(k, c, t)
			local camCF = CFrame.lookAt(pos, look) * CFrame.Angles(0, 0, shot.roll or 0)
			focus = focus or (pos - look).Magnitude
			fov += fovKickAt(t)
			local hand = shot.hand or 0.012
			-- 3 lay shake: handheld (sakit) + impuls (zərbə) + rumble (enerji, tezliyi artır)
			local rumble = (t >= 36 and t < 43.3) and 0.08 + 0.22 * prog(t, 36, 43.2) or 0
			local shake = impulseAt(t) + rumble
			local shakeFreq = 18 + 22 * prog(t, 36, 43.2)
			local barTarget = shot.bar or 0.1
			if ins then
				-- 0-1.3 yumruq close-up -> 1.3-3.4 aşağıdan üzə (smirk) -> 3.4-5 poster (şəkildəki poza)
				if u < 1.3 then
					local k = prog(u, 0, 1.3)
					local pos = fistPos + kBase.LookVector * lerp(3.6, 2.9, k) + kBase.RightVector * 0.7 + V(0, lerp(0.2, 0.45, k), 0)
					camCF, fov = CFrame.lookAt(pos, fistPos + V(0, 0.15, 0)) * CFrame.Angles(0, 0, -0.06), 40
					focus = (pos - fistPos).Magnitude
				elseif u < 3.4 then
					local k = prog(u, 1.3, 3.4)
					local head = kHeadPart.Position
					local pos = (kBase * CFrame.new(0.7, 2.7, -5.8)).Position:Lerp((kBase * CFrame.new(0.5, 3.6, -4.5)).Position, k)
					camCF, fov = CFrame.lookAt(pos, head - V(0, 0.2, 0)) * CFrame.Angles(0, 0, -0.08), lerp(36, 32, k)
					focus = (pos - head).Magnitude
				else
					local k = prog(u, 3.4, 5)
					local pos = (kBase * CFrame.new(1.6, 2.1, -10.2)).Position:Lerp((kBase * CFrame.new(1.4, 2.3, -9.3)).Position, k)
					local look = (kBase * CFrame.new(0.1, 4.7, 0)).Position
					camCF, fov = CFrame.lookAt(pos, look) * CFrame.Angles(0, 0, -0.09), 44
					focus = (pos - look).Magnitude
				end
				-- sıxılma anında zoom zərbəsi
				fov -= 4 * math.max(0, 1 - math.abs(u - 1.05) / 0.25)
				barTarget = 0.13
				hand = frozen and 0.002 or 0.006
				shake = impulseAt(u, insImpulses) + (frozen and 0 or 0.05)
			end
			cam.CameraType = Enum.CameraType.Scriptable
			cam.CFrame = camCF * handheld(now, hand) * shakeCF(shake, now, ins and 18 or shakeFreq)
			-- letterbox: plana görə yumşaq daralır / açılır
			S.bar += (barTarget - S.bar) * math.min(1, dt * 3)
			ui.topBar.Size, ui.botBar.Size = UDim2.fromScale(1, S.bar), UDim2.fromScale(1, S.bar)
			cam.FieldOfView = fov
			dof.FocusDistance = focus
			dof.InFocusRadius = math.max(2.5, focus * 0.22) -- dar fokus
			if ins then setLine(u, INS_LINES) else setLine(t) end
		end

		cam.CameraType = Enum.CameraType.Scriptable
		RunService:BindToRenderStep(RENDER, Enum.RenderPriority.Camera.Value + 1, function()
			local okS, e = pcall(step)
			if not okS and not S.stepErr then
				S.stepErr = true
				warn("[OpeningCutscene] " .. tostring(e))
				finished = true
			end
		end)
		while not finished do task.wait() end
	end)
	if not ok then warn("[OpeningCutscene] " .. tostring(err)) end

	-- final: loqo (skip-də də), oyun yüklənənə qədər gözlə
	ui.skip.Visible = false
	ui.line.TextTransparency, ui.who.TextTransparency = 1, 1
	showLogo(ui)
	local t0 = os.clock()
	if opts.loading then
		ui.load.Visible = true
		while not game:IsLoaded() and os.clock() - t0 < 60 do task.wait(0.1) end
		task.wait(0.4)
		ui.load.Visible = false
	end
	while os.clock() - t0 < Config.TitleHold do task.wait(0.05) end
	if audio then audio:stopAll(0.8) end
	ui.fade.ZIndex = 70
	tw(ui.fade, { BackgroundTransparency = 0 }, 0.6).Completed:Wait()
	cleanupScene()
	ui.title.Visible = false
	ui.topBar.Visible, ui.botBar.Visible = false, false
	tw(ui.fade, { BackgroundTransparency = 1 }, 0.7).Completed:Wait()
	cleanup()
end

return OpeningCutscene
