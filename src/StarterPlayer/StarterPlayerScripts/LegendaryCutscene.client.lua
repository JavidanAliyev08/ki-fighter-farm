-- LocalScript: StarterPlayer/StarterPlayerScripts/LegendaryCutscene
-- "The Legendary Super Saiyan" — 55 saniyəlik Berserker boss intro cutscene (client).
-- Server yalnız tetikleyir (Remotes.LegendaryIntro -> origin, entry). Kamera, UI, boss modeli, effektlər, səs — hamısı burada, lokal.
-- Bitəndə və ya SKIP basılanda: hər şey dərhal təmizlənir, Remotes.LegendaryIntroDone -> server boss fight vəziyyətinə keçir.
--
-- STORYBOARD (boss lokal oxları: boss -Z-ə baxır, oyunçu -Z tərəfdən gəlir)
--  #  | vaxt        | kadr                                   | kamera / FOV            | hadisə
--  1  | 0:00-0:07   | establishing: dağılmış ərazi, boss uzaqda yerdə | yüksəkdən enən geniş plan, 62->55 | oyunçu girir, kül, külək
--  2  | 0:07-0:11   | oyunçunun çiyni arxasından, alçaq bucaq  | over-the-shoulder, 48->44 | oyunçu yaxınlaşır
--  3  | 0:11-0:15   | bossun üzü, yuxarıdan                    | extreme close-up, 32->22 push-in | gözlər yavaş açılır (titrəyərək), ürək döyüntüsü
--  4  | 0:15-0:21   | yan tərəfdən alçaq izləmə                | low angle slow push, 52->46 | ağrılı dirsəyə dayanma -> diz üstə -> nəfəs
--  5  | 0:21-0:24   | bossun çiyni arxasından oyunçuya         | over-shoulder POV, 42     | ayağa qalxır, oyunçunu görür
--  6  | 0:24-0:26.8 | üz, öndən                                | close-up, 34->28          | gərginlik, yumruqlar sıxılır, gurultu
--  7  | 0:26.8-0:31 | sürətlə geri çəkilmə                     | pull-back + FOV punch 28->72->60 | NƏRƏ: bass hit, ekran titrəməsi, ki şok dalğası
--  8  | 0:31-0:43   | 360° orbit (yuxarı qalxaraq)             | orbit R 26->32, 55        | saç yaşıl, boy/əzələ böyüyür, şimşək, çatlar, daşlar havaya qalxır,
--     |             |                                        |                         | 0:36 sütunlar yıxılır, 0:37 zireh qopur, 0:41.2 transformasiya partlayışı
--  9  | 0:43-0:46.2 | gözlər                                  | extreme close-up, 20->15  | parlayan ağ gözlər, sükut
-- 10  | 0:46.2-0:50 | ayaqların yanından yuxarı                | hero shot low angle, 72->64 | epik baxış
-- 11  | 0:50-0:55   | oyunçunun arxasından geniş               | wide, 58                  | ad kartı: THE LEGENDARY SUPER SAIYAN -> boss fight
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local TweenService = game:GetService("TweenService")
local Lighting = game:GetService("Lighting")
local StarterGui = game:GetService("StarterGui")
local SoundService = game:GetService("SoundService")
local Debris = game:GetService("Debris")

local player = Players.LocalPlayer
local Remotes = ReplicatedStorage:WaitForChild("Remotes")
local IntroEvent = Remotes:WaitForChild("LegendaryIntro")
local DoneEvent = Remotes:WaitForChild("LegendaryIntroDone")
local Rig = require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("LegendaryBossRig"))
local GameAudio = require(ReplicatedStorage.Shared:WaitForChild("GameAudio"))

local DURATION = 55
local BIND = "LegendaryCutscene"
local V = Vector3.new
local RGB = Color3.fromRGB
local GREEN = RGB(80, 255, 110)
local ZERO = Vector3.zero
local AXIS_Y = CFrame.Angles(0, 0, math.pi / 2)
local TEX_SMOKE = "rbxasset://textures/particles/smoke_main.dds"
local TEX_SPARK = "rbxasset://textures/particles/sparkles_main.dds"

---------------------------------------------------------------- SƏS (cue sheet)
-- id: Creator Store / öz yüklədiyin audio id-si (rəqəm və ya "rbxassetid://..."). Boş = səslənmir.
-- Vaxtlar timeline-a bağlıdır; Orchestra.peak = treklə zirvənin (spike) saniyəsi -> 0:41.2-yə tam düşür.
local SOUNDS = {
	Ambient = { id = "9120698415", volume = 0.45, looped = true },   -- 0:00 külək / yanan ərazi; 0:24-də söner, 0:43-də qayıdır
	Heartbeat = { id = "9116329971", volume = 0.6, looped = true },  -- 0:11 yavaş ürək döyüntüsü (gözlər açılır) -> 0:24 dayanır
	Rubble = { id = "9114221862", volume = 0.7 },                    -- 0:16 / 0:18.6 / 0:23 bədən daşları əzir; sütunlar yerə düşəndə
	Rumble = { id = "9112863325", volume = 0.8, looped = true },     -- 0:25 yer gurultusu (fade in) -> 0:43
	BassHit = { id = "9125404320", volume = 1 },                     -- 0:26.8 nərənin sub-bass zərbəsi
	Scream = { id = "9113980507", volume = 1 },                      -- 0:26.8 nərə
	Orchestra = { id = "", volume = 0.9, peak = 10.2 },    -- 0:31 orkestr yüksəlişi, zirvə 0:41.2-də
	Lightning = { id = "9116282791", volume = 0.45 },                -- 0:31-0:42 şimşək çırtıltıları
	ArmorBreak = { id = "9116892160", volume = 0.9 },                -- 0:37 zireh qırılır
	Boom = { id = "9114224354", volume = 1 },                        -- 0:41.2 transformasiya partlayışı
	Whoosh = { id = "9120709477", volume = 0.7 },                    -- 0:46.2 hero shot
	Sting = { id = "9114630316", volume = 0.9 },                     -- 0:50 ad kartı
	BossMusic = { id = "", volume = 0.55, looped = true }, -- boş: döyüş musiqisini MusicDirector çalır
}

---------------------------------------------------------------- köməkçilər
local function clamp01(x: number): number
	return math.clamp(x, 0, 1)
end
local function smooth(a: number): number
	a = clamp01(a)
	return a * a * (3 - 2 * a)
end
local function seg(t: number, t0: number, t1: number): number
	return clamp01((t - t0) / (t1 - t0))
end
local EASE = {
	linear = function(a) return a end,
	smooth = function(a) return 0.5 - 0.5 * math.cos(math.pi * a) end,
	slow = function(a) return a < 0.5 and 4 * a ^ 3 or 1 - (-2 * a + 2) ^ 3 / 2 end,
	heavy = function(a) return a < 0.5 and 16 * a ^ 5 or 1 - (-2 * a + 2) ^ 5 / 2 end, -- ağır, ləng başlanğıc və son
	snap = function(a) return a >= 1 and 1 or 1 - 2 ^ (-10 * a) end,                   -- partlayıcı (nərə)
}
-- {{t, v}, ...} əyrisi (yumşaq keçid)
local function curve(tbl, t: number): number
	if t <= tbl[1][1] then return tbl[1][2] end
	for i = 1, #tbl - 1 do
		local a, b = tbl[i], tbl[i + 1]
		if t < b[1] then
			return a[2] + (b[2] - a[2]) * smooth((t - a[1]) / (b[1] - a[1]))
		end
	end
	return tbl[#tbl][2]
end
local function noise(t: number, seed: number): number
	return math.noise(t, seed, 0.37) * 2
end

---------------------------------------------------------------- ANİMASİYA KEYFRAME-LƏRİ
-- pose: root = { pos (s=1 üçün), rot (deg) }, sümüklər = Vector3 (deg). Bax LegendaryBossRig bucaq işarələri.
local BONE_NAMES = {}
for _, b in ipairs(Rig.Bones) do table.insert(BONE_NAMES, b.name) end

local function pose(root: { pos: Vector3, rot: Vector3? }, bones: { [string]: Vector3 })
	local p = { root = { pos = root.pos, rot = root.rot or ZERO } }
	for k, v in pairs(bones) do p[k] = v end
	return p
end
local function with(base, root, bones)
	local p = { root = root or base.root }
	for _, n in ipairs(BONE_NAMES) do p[n] = base[n] end
	for k, v in pairs(bones or {}) do p[k] = v end
	return p
end

local LYING = pose({ pos = V(0, 0.95, 0.6), rot = V(88, 0, 0) }, {
	Chest = V(3, 0, 0), Head = V(-6, 25, 0),
	ShoulderL = V(5, 0, -35), ElbowL = V(25, 0, 0), ShoulderR = V(-5, 0, 30), ElbowR = V(10, 0, 0),
	HipL = V(5, 0, -6), KneeL = V(-5, 0, 0), HipR = V(25, 0, 5), KneeR = V(-40, 0, 0),
})
local KNEEL = pose({ pos = V(0, 3.3, 0.4), rot = V(12, 0, 0) }, {
	Chest = V(-30, 0, 0), Head = V(-12, 0, 0),
	HipL = V(88, 0, 0), KneeL = V(-88, 0, 0), HipR = V(-8, 0, 0), KneeR = V(-96, 0, 0),
	ShoulderR = V(42, 0, 10), ElbowR = V(32, 0, 0), ShoulderL = V(18, 0, -14), ElbowL = V(22, 0, 0),
})
local TENSION = pose({ pos = V(0, 4.9, 0) }, {
	Chest = V(-30, 0, 0), Head = V(-25, 0, 0),
	ShoulderL = V(25, 0, -25), ElbowL = V(95, 0, 0), ShoulderR = V(25, 0, 25), ElbowR = V(95, 0, 0),
	HipL = V(25, 0, -8), KneeL = V(-35, 0, 0), HipR = V(25, 0, 8), KneeR = V(-35, 0, 0),
})
local SCREAM = pose({ pos = V(0, 5.2, 0) }, {
	Chest = V(18, 0, 0), Head = V(35, 0, 0),
	ShoulderL = V(-10, 0, -55), ElbowL = V(25, 0, 0), ShoulderR = V(-10, 0, 55), ElbowR = V(25, 0, 0),
	HipL = V(5, 0, -14), KneeL = V(-8, 0, 0), HipR = V(5, 0, 14), KneeR = V(-8, 0, 0),
})
local POWER = pose({ pos = V(0, 4.95, 0) }, {
	Chest = V(-8, 0, 0), Head = V(-5, 0, 0),
	ShoulderL = V(15, 0, -32), ElbowL = V(70, 0, 0), ShoulderR = V(15, 0, 32), ElbowR = V(70, 0, 0),
	HipL = V(18, 0, -15), KneeL = V(-25, 0, 0), HipR = V(18, 0, 15), KneeR = V(-25, 0, 0),
})
local STARE = Rig.Poses.Berserk

-- { vaxt, easing (bu açara çatarkən), poza }
local KEYS = {
	{ 0, "linear", LYING },
	{ 9.5, "linear", LYING },
	{ 12.0, "heavy", with(LYING, nil, { Head = V(-28, 0, 0) }) },                                   -- başını qaldırır
	{ 13.6, "heavy", with(LYING, nil, { Head = V(-22, 0, 0), ShoulderR = V(35, 0, 28), ElbowR = V(55, 0, 0) }) },
	{ 16.2, "heavy", pose({ pos = V(0.5, 1.5, 0.5), rot = V(68, 0, -22) }, {                        -- dirsəyə dayanır
		Chest = V(-12, 0, -6), Head = V(-22, 0, 6),
		ShoulderR = V(62, 0, 38), ElbowR = V(85, 0, 0), ShoulderL = V(25, 0, -22), ElbowL = V(40, 0, 0),
		HipL = V(30, 0, 0), KneeL = V(-60, 0, 0), HipR = V(42, 0, 0), KneeR = V(-95, 0, 0),
	}) },
	{ 18.6, "heavy", KNEEL },                                                                         -- diz üstə
	{ 20.6, "smooth", with(KNEEL, nil, { Chest = V(-40, 0, 0), Head = V(-28, 0, 0) }) },              -- yorğun nəfəs
	{ 23.0, "heavy", pose({ pos = V(0, 4.85, 0.2), rot = V(6, 0, 0) }, {                            -- qalxır
		Chest = V(-26, 0, 0), Head = V(8, 0, 0),
		HipL = V(32, 0, 0), KneeL = V(-48, 0, 0), HipR = V(16, 0, 0), KneeR = V(-32, 0, 0),
		ShoulderL = V(12, 0, -12), ElbowL = V(18, 0, 0), ShoulderR = V(12, 0, 12), ElbowR = V(18, 0, 0),
	}) },
	{ 24.2, "heavy", pose({ pos = V(0, 5.3, 0) }, {                                                 -- ayaqda, oyunçunu görür
		Chest = V(-12, 0, 0), Head = V(2, 0, 0),
		HipL = V(8, 0, -3), KneeL = V(-10, 0, 0), HipR = V(8, 0, 3), KneeR = V(-10, 0, 0),
		ShoulderL = V(4, 0, -12), ElbowL = V(12, 0, 0), ShoulderR = V(4, 0, 12), ElbowR = V(12, 0, 0),
	}) },
	{ 25.4, "slow", TENSION },
	{ 26.6, "smooth", with(TENSION, nil, { Chest = V(-34, 0, 0), Head = V(-28, 0, 0) }) },
	{ 26.95, "snap", SCREAM },                                                                        -- NƏRƏ
	{ 30.4, "smooth", with(SCREAM, nil, { Chest = V(22, 0, 0), Head = V(40, 0, 0) }) },
	{ 31.9, "heavy", POWER },                                                                         -- güc toplayır
	{ 36.7, "slow", with(POWER, nil, { Chest = V(-14, 0, 0), Head = V(-10, 0, 0), ShoulderL = V(20, 0, -28), ElbowL = V(85, 0, 0), ShoulderR = V(20, 0, 28), ElbowR = V(85, 0, 0) }) },
	{ 37.15, "snap", with(POWER, { pos = V(0, 5.1, 0), rot = ZERO }, {                              -- zireh qopur
		Chest = V(12, 0, 0), Head = V(18, 0, 0),
		ShoulderL = V(-5, 0, -48), ElbowL = V(40, 0, 0), ShoulderR = V(-5, 0, 48), ElbowR = V(40, 0, 0),
	}) },
	{ 40.6, "heavy", with(POWER, nil, { Chest = V(-14, 0, 0), Head = V(-10, 0, 0), ShoulderL = V(20, 0, -28), ElbowL = V(88, 0, 0), ShoulderR = V(20, 0, 28), ElbowR = V(88, 0, 0) }) },
	{ 41.35, "snap", SCREAM },                                                                        -- son partlayış
	{ 42.6, "smooth", SCREAM },
	{ 43.6, "heavy", STARE },                                                                         -- epik baxış
	{ 55, "smooth", STARE },
}

-- üz / transformasiya əyriləri
local EYE_OPEN = { { 0, 0 }, { 11, 0 }, { 12.2, 0.35 }, { 12.6, 0.08 }, { 13.8, 0.75 }, { 22, 1 } }
local EYE_GLOW = { { 0, 0 }, { 31, 0 }, { 39, 1 } }
local MOUTH = { { 0, 0 }, { 25.2, 0 }, { 25.6, 0.12 }, { 26.55, 0.12 }, { 26.85, 1 }, { 30.2, 1 }, { 31.2, 0.25 }, { 40.9, 0.25 }, { 41.3, 1 }, { 42.4, 1 }, { 43.2, 0.08 } }
local AURA = { { 0, 0 }, { 26.7, 0 }, { 26.9, 0.6 }, { 28.5, 0.25 }, { 31, 0.3 }, { 39.5, 1 }, { 41.2, 1 }, { 41.4, 1.6 }, { 42.5, 1 } }
local BREATH = { { 0, 1.5 }, { 14, 1.5 }, { 15, 3.5 }, { 24.5, 3.5 }, { 25, 0 }, { 43.5, 0 }, { 44.5, 1.6 } }
local TREMBLE = { { 0, 0 }, { 13.4, 0 }, { 13.8, 1.2 }, { 24, 1.2 }, { 24.4, 0.3 }, { 25.2, 2.5 }, { 26.8, 2.5 }, { 27, 1.2 }, { 31, 1.5 }, { 40.5, 3 }, { 42.6, 2 }, { 43.5, 0 } }
local TREMBLE_BONES = { "Chest", "Head", "ShoulderL", "ShoulderR", "ElbowL", "ElbowR" }
-- ekran / işıq əyriləri
local RUMBLE = { { 0, 0 }, { 24.8, 0 }, { 25.4, 0.12 }, { 26.7, 0.25 }, { 31, 0.18 }, { 40, 0.45 }, { 41.2, 0.5 }, { 42.6, 0.1 }, { 43.2, 0 } }
local DUST = { { 0, 0 }, { 25, 0 }, { 26.8, 60 }, { 31, 25 }, { 40, 70 }, { 43, 20 }, { 55, 10 } }
local BLOOM = { { 0, 0.4 }, { 26.8, 0.4 }, { 27, 1.2 }, { 29, 0.6 }, { 31, 0.7 }, { 40, 1.3 }, { 41.3, 2.5 }, { 42.5, 1.2 }, { 55, 1 } }
local BLOOM_THRESHOLD = { { 0, 1.4 }, { 31, 1.4 }, { 40, 0.95 } }
local TINT = { { 0, 0 }, { 31, 0 }, { 40, 0.6 }, { 43, 0.4 } }
local SATURATION = { { 0, -0.3 }, { 31, -0.3 }, { 40, -0.1 } }
local BARS = { { 0, 0 }, { 0.8, 1 }, { 54.3, 1 }, { 55, 0 } }
local BLACK = { { 0, 0 }, { 1.5, 1 }, { 54.2, 1 }, { 55, 0 } } -- qara ekranın şəffaflığı
local TITLE = { { 0, 0 }, { 50.4, 0 }, { 51.2, 1 }, { 53.6, 1 }, { 54.3, 0 } }

local function poseAt(t: number)
	local i = 1
	while i < #KEYS and t >= KEYS[i + 1][1] do i += 1 end
	local a = KEYS[i]
	local b = KEYS[math.min(i + 1, #KEYS)]
	-- həmişə yeni cədvəl (prosedur qatlar paylaşılan pozaları dəyişməsin)
	local k = a == b and 0 or EASE[b[2]](clamp01((t - a[1]) / (b[1] - a[1])))
	local pa, pb = a[3], b[3]
	local out = { root = {
		pos = pa.root.pos:Lerp(pb.root.pos, k),
		rot = (pa.root.rot or ZERO):Lerp(pb.root.rot or ZERO, k),
	} }
	for _, n in ipairs(BONE_NAMES) do
		out[n] = (pa[n] or ZERO):Lerp(pb[n] or ZERO, k)
	end
	return out
end

---------------------------------------------------------------- UI
local function buildUI()
	local gui = Instance.new("ScreenGui")
	gui.Name = "LegendaryCutsceneUI"
	gui.IgnoreGuiInset = true
	gui.ResetOnSpawn = false
	gui.DisplayOrder = 1000
	gui.ZIndexBehavior = Enum.ZIndexBehavior.Sibling
	local function frame(name, color, z)
		local f = Instance.new("Frame")
		f.Name = name
		f.BorderSizePixel = 0
		f.BackgroundColor3 = color
		f.ZIndex = z
		f.Parent = gui
		return f
	end
	local top = frame("BarTop", Color3.new(0, 0, 0), 5)
	top.Size = UDim2.fromScale(1, 0)
	local bottom = frame("BarBottom", Color3.new(0, 0, 0), 5)
	bottom.AnchorPoint = Vector2.new(0, 1)
	bottom.Position = UDim2.fromScale(0, 1)
	bottom.Size = UDim2.fromScale(1, 0)
	local flash = frame("Flash", Color3.new(1, 1, 1), 6)
	flash.Size = UDim2.fromScale(1, 1)
	flash.BackgroundTransparency = 1
	local black = frame("Black", Color3.new(0, 0, 0), 7)
	black.Size = UDim2.fromScale(1, 1)

	local title = Instance.new("TextLabel")
	title.Name = "Title"
	title.AnchorPoint = Vector2.new(0.5, 0.5)
	title.Position = UDim2.fromScale(0.5, 0.42)
	title.Size = UDim2.fromScale(0.86, 0.14)
	title.BackgroundTransparency = 1
	title.Font = Enum.Font.GothamBlack
	title.TextScaled = true
	title.Text = "THE LEGENDARY SUPER SAIYAN"
	title.TextColor3 = Color3.new(1, 1, 1)
	title.TextTransparency = 1
	title.ZIndex = 6
	title.Parent = gui
	local tg = Instance.new("UIGradient")
	tg.Color = ColorSequence.new({ ColorSequenceKeypoint.new(0, RGB(210, 255, 190)), ColorSequenceKeypoint.new(0.5, GREEN), ColorSequenceKeypoint.new(1, RGB(30, 150, 60)) })
	tg.Rotation = 90
	tg.Parent = title
	local ts = Instance.new("UIStroke")
	ts.Thickness = 4
	ts.Color = RGB(5, 25, 10)
	ts.Transparency = 1
	ts.Parent = title
	local tScale = Instance.new("UIScale")
	tScale.Parent = title
	local sub = Instance.new("TextLabel")
	sub.Name = "Subtitle"
	sub.AnchorPoint = Vector2.new(0.5, 0)
	sub.Position = UDim2.fromScale(0.5, 0.5)
	sub.Size = UDim2.fromScale(0.6, 0.05)
	sub.BackgroundTransparency = 1
	sub.Font = Enum.Font.GothamBold
	sub.TextScaled = true
	sub.Text = "—  BERSERKER  •  BOSS FIGHT  —"
	sub.TextColor3 = RGB(220, 255, 220)
	sub.TextTransparency = 1
	sub.ZIndex = 6
	sub.Parent = gui

	-- SKIP: həmişə sağ aşağı küncdə
	local skip = Instance.new("TextButton")
	skip.Name = "Skip"
	skip.AnchorPoint = Vector2.new(1, 1)
	skip.Position = UDim2.new(1, -24, 1, -24)
	skip.Size = UDim2.fromOffset(150, 48)
	skip.BackgroundColor3 = RGB(20, 22, 26)
	skip.BackgroundTransparency = 0.25
	skip.Font = Enum.Font.GothamBlack
	skip.TextSize = 22
	skip.Text = "SKIP  ▶▶"
	skip.TextColor3 = Color3.new(1, 1, 1)
	skip.AutoButtonColor = true
	skip.ZIndex = 20
	skip.Parent = gui
	local sc = Instance.new("UICorner")
	sc.CornerRadius = UDim.new(0, 10)
	sc.Parent = skip
	local ss = Instance.new("UIStroke")
	ss.Color = GREEN
	ss.Thickness = 2
	ss.ApplyStrokeMode = Enum.ApplyStrokeMode.Border
	ss.Parent = skip

	gui.Parent = player:WaitForChild("PlayerGui")
	return { gui = gui, top = top, bottom = bottom, flash = flash, black = black, title = title, titleStroke = ts, titleScale = tScale, sub = sub, skip = skip }
end

-- bitəndən sonra qaradan yumşaq çıxış
local function postFade(dur: number)
	local g = Instance.new("ScreenGui")
	g.Name = "LegendaryPostFade"
	g.IgnoreGuiInset = true
	g.DisplayOrder = 1000
	g.ResetOnSpawn = false
	local f = Instance.new("Frame")
	f.Size = UDim2.fromScale(1, 1)
	f.BackgroundColor3 = Color3.new(0, 0, 0)
	f.BorderSizePixel = 0
	f.Parent = g
	g.Parent = player:WaitForChild("PlayerGui")
	TweenService:Create(f, TweenInfo.new(dur), { BackgroundTransparency = 1 }):Play()
	Debris:AddItem(g, dur + 0.1)
end

---------------------------------------------------------------- boss fight musiqisi (cutscene-dən sonra)
local fightMusic: Sound? = nil
local function soundId(id): string
	if tonumber(id) then return "rbxassetid://" .. id end
	return tostring(id)
end
local function startFightMusic()
	local cfg = SOUNDS.BossMusic
	if cfg.id == "" or fightMusic then return end
	local s = Instance.new("Sound")
	s.Name = "LegendaryBossMusic"
	s.SoundId = soundId(cfg.id)
	s.Volume = cfg.volume
	s.Looped = true
	s.Parent = SoundService
	s:Play()
	fightMusic = s
end
player:GetAttributeChangedSignal("LegendaryState"):Connect(function()
	if player:GetAttribute("LegendaryState") ~= "Fight" and fightMusic then
		fightMusic:Destroy()
		fightMusic = nil
	end
end)

---------------------------------------------------------------- CUTSCENE
local playing = false
local frameStarted = false

-- qəza halında (qurulmada xəta / ilişmə) qara ekranda qalmamaq üçün hər şeyi sil və kameranı qaytar
local function emergencyCleanup(reason: string)
	warn("[LegendaryCutscene] aborted: " .. reason)
	pcall(function() RunService:UnbindFromRenderStep(BIND) end)
	local pg = player:FindFirstChild("PlayerGui")
	local g = pg and pg:FindFirstChild("LegendaryCutsceneUI")
	if g then g:Destroy() end
	local f = workspace:FindFirstChild("LegendaryCutscene")
	if f then f:Destroy() end
	for _, n in ipairs({ "LegendaryCC", "LegendaryBloom", "LegendaryDOF", "LegendaryAtmosphere" }) do
		local e = Lighting:FindFirstChild(n)
		if e then e:Destroy() end
	end
	if pg then
		for _, sg in ipairs(pg:GetChildren()) do
			if sg:IsA("ScreenGui") and sg.Name ~= "LegendaryPostFade" then sg.Enabled = true end
		end
	end
	pcall(function()
		require(player:WaitForChild("PlayerScripts"):WaitForChild("PlayerModule", 2)):GetControls():Enable()
	end)
	local cam = workspace.CurrentCamera
	cam.CameraType = Enum.CameraType.Custom
	local hum = player.Character and player.Character:FindFirstChildOfClass("Humanoid")
	if hum then cam.CameraSubject = hum end
	cam.FieldOfView = 70
	playing = false
	DoneEvent:FireServer(true)
end

-- Broly serverdə yaranıb (Fight.Start anchor-una Scale atributu yazır)
local function bossReady(): boolean
	local a = workspace:FindFirstChild("LegendaryArena")
	local m = a and a:FindFirstChild("LegendaryBoss", true)
	local anchor = m and m:FindFirstChild("Anchor")
	return anchor ~= nil and anchor:GetAttribute("Scale") ~= nil
end

local function play(origin: CFrame, entry: CFrame)
	if playing then return end
	local char = player.Character
	local hum = char and char:FindFirstChildOfClass("Humanoid")
	local hrp = char and char:FindFirstChild("HumanoidRootPart") :: BasePart?
	if not hum or not hrp then
		DoneEvent:FireServer(true)
		return
	end
	playing = true
	workspace:WaitForChild("LegendaryArena", 5)

	local camera = workspace.CurrentCamera
	local savedFov = camera.FieldOfView
	local conns = {}
	local finished = false
	local finish -- irəli elan

	local folder = Instance.new("Folder")
	folder.Name = "LegendaryCutscene"
	folder.Parent = workspace
	local function W(x: number, y: number, z: number): Vector3
		return (origin * CFrame.new(x, y, z)).Position
	end
	local function toWorld(v: Vector3): Vector3
		return origin:VectorToWorldSpace(v)
	end

	------------------------------------------------ boss (lokal model)
	local rig = Rig.new(folder, origin, { name = "LegendaryBossCutscene" })
	rig:SetPose(LYING)
	rig:SetState({ s = 1, b = 1, hair = 0, eyeOpen = 0, eyeGlow = 0, mouth = 0, aura = 0 })
	rig:Update()

	-- serverdəki fight boss varsa cutscene müddətində lokal gizlənir
	local hidden = {}
	local arena = workspace:FindFirstChild("LegendaryArena")
	local serverBoss = arena and arena:FindFirstChild("LegendaryBoss")
	if serverBoss then
		for _, d in ipairs(serverBoss:GetDescendants()) do
			if d:IsA("BasePart") then
				hidden[d] = d.LocalTransparencyModifier
				d.LocalTransparencyModifier = 1
			elseif d:IsA("ParticleEmitter") or d:IsA("Light") then
				hidden[d] = d.Enabled
				d.Enabled = false
			end
		end
	end

	------------------------------------------------ işıqlandırma (lokal, sonda bərpa)
	-- Goku Black kraterindən birbaşa gələndə kosmos işığı hələ sönməyib: əsl dəyərlər KFF_Base* atributlarındadır
	local saved = {}
	for _, k in ipairs({ "ClockTime", "Brightness", "ExposureCompensation" }) do
		saved[k] = Lighting:GetAttribute("KFF_Base" .. k) or (Lighting :: any)[k]
	end
	Lighting.ClockTime = 17.6
	Lighting.Brightness = 2
	Lighting.ExposureCompensation = -0.1
	local atmo = Lighting:FindFirstChildOfClass("Atmosphere")
	local atmoSaved = nil
	local ATMO = { Density = 0.42, Offset = 0.12, Color = RGB(199, 170, 140), Decay = RGB(106, 92, 80), Glare = 0.2, Haze = 2.2 }
	if atmo then
		atmoSaved = {}
		for k in pairs(ATMO) do atmoSaved[k] = (atmo :: any)[k] end
		atmoSaved.Density = atmo:GetAttribute("KFF_BaseDensity") or atmoSaved.Density
	else
		atmo = Instance.new("Atmosphere")
		atmo.Name = "LegendaryAtmosphere"
		atmo.Parent = Lighting
	end
	for k, v in pairs(ATMO) do (atmo :: any)[k] = v end
	local cc = Instance.new("ColorCorrectionEffect")
	cc.Name = "LegendaryCC"
	cc.Contrast = 0.15
	cc.Parent = Lighting
	local bloom = Instance.new("BloomEffect")
	bloom.Name = "LegendaryBloom"
	bloom.Size = 32
	bloom.Parent = Lighting
	local dof = Instance.new("DepthOfFieldEffect")
	dof.Name = "LegendaryDOF"
	dof.FarIntensity = 0.35
	dof.NearIntensity = 0.3
	dof.Parent = Lighting
	local WARM, GREEN_TINT = RGB(255, 236, 214), RGB(205, 255, 215)

	------------------------------------------------ UI, kontrollar, digər GUI-lər
	local ui = buildUI()
	local hiddenGuis = {}
	for _, g in ipairs(player.PlayerGui:GetChildren()) do
		if g:IsA("ScreenGui") and g ~= ui.gui and g.Enabled then
			hiddenGuis[g] = true
			g.Enabled = false
		end
	end
	local coreTypes = { Enum.CoreGuiType.PlayerList, Enum.CoreGuiType.Backpack, Enum.CoreGuiType.Health, Enum.CoreGuiType.EmotesMenu }
	local coreSaved = {}
	for _, ct in ipairs(coreTypes) do
		local ok, on = pcall(StarterGui.GetCoreGuiEnabled, StarterGui, ct)
		coreSaved[ct] = ok and on
		pcall(StarterGui.SetCoreGuiEnabled, StarterGui, ct, false)
	end
	local controls = nil
	pcall(function()
		controls = require(player:WaitForChild("PlayerScripts", 2):WaitForChild("PlayerModule", 2)):GetControls()
		controls:Disable()
	end)
	pcall(function() hum:UnequipTools() end)
	hum.WalkSpeed = 6
	camera.CameraType = Enum.CameraType.Scriptable

	------------------------------------------------ səs
	local sounds: { [string]: Sound } = {}
	local score = GameAudio.scene("LegendaryIntro")
	score:bind(folder)
	local function sfx(name: string, timePosition: number?)
		local cfg = SOUNDS[name]
		if not cfg or cfg.id == "" then return end
		local s = Instance.new("Sound")
		s.Name = "Cutscene_" .. name
		s.SoundId = soundId(cfg.id)
		s.Volume = cfg.volume
		s.Looped = cfg.looped == true
		GameAudio.adopt(s, "SFX")
		s.Parent = folder
		if timePosition and timePosition > 0 then s.TimePosition = timePosition end
		s:Play()
		if s.Looped then
			sounds[name] = s
		else
			Debris:AddItem(s, 30)
		end
	end
	local function fadeSound(name: string, volume: number, dur: number)
		local s = sounds[name]
		if not s then return end
		TweenService:Create(s, TweenInfo.new(dur), { Volume = volume }):Play()
	end
	local function fadeInLoop(name: string, dur: number)
		sfx(name)
		local s = sounds[name]
		if s then
			local target = s.Volume
			s.Volume = 0
			TweenService:Create(s, TweenInfo.new(dur), { Volume = target }):Play()
		end
	end

	------------------------------------------------ effektlər
	local shakes = {} -- { t0, amp, dur }
	local flashes = {} -- { t0, amp, dur }
	local function shake(t0: number, amp: number, dur: number) table.insert(shakes, { t0, amp, dur }) end
	local function flash(t0: number, amp: number, dur: number) table.insert(flashes, { t0, amp, dur }) end

	local function anchoredPart(name: string, size: Vector3, cf: CFrame, color: Color3, material: Enum.Material?, props)
		local p = Instance.new("Part")
		p.Name = name
		p.Size = size
		p.CFrame = cf
		p.Color = color
		p.Material = material or Enum.Material.SmoothPlastic
		p.Anchored = true
		p.CanCollide = false
		p.CanTouch = false
		p.CanQuery = false
		p.CastShadow = false
		for k, v in pairs(props or {}) do (p :: any)[k] = v end
		p.Parent = folder
		return p
	end
	local function dustEmitter(parent: Instance, color: Color3?): ParticleEmitter
		local e = Instance.new("ParticleEmitter")
		e.Texture = TEX_SMOKE
		e.Color = ColorSequence.new(color or RGB(150, 128, 108), RGB(105, 92, 80))
		e.Size = NumberSequence.new({ NumberSequenceKeypoint.new(0, 2), NumberSequenceKeypoint.new(1, 7) })
		e.Transparency = NumberSequence.new({ NumberSequenceKeypoint.new(0, 0.5), NumberSequenceKeypoint.new(1, 1) })
		e.Lifetime = NumberRange.new(1.8, 3)
		e.Speed = NumberRange.new(20, 34)
		e.Drag = 3.5
		e.Acceleration = V(0, 1.5, 0)
		e.SpreadAngle = Vector2.new(8, 20)
		e.Rotation = NumberRange.new(0, 360)
		e.RotSpeed = NumberRange.new(-40, 40)
		e.Rate = 0
		e.Parent = parent
		return e
	end

	-- bossun ətrafında yerdən çıxan toz halqası (16 istiqamət)
	local ringBase = anchoredPart("DustRing", V(1, 1, 1), origin * CFrame.new(0, 0.6, 0), Color3.new(), nil, { Transparency = 1 })
	local ringEmitters = {}
	for i = 0, 15 do
		local a = i / 16 * math.pi * 2
		local att = Instance.new("Attachment")
		local p = V(math.cos(a) * 3, 0, math.sin(a) * 3)
		att.CFrame = CFrame.lookAt(p, p * 2)
		att.Parent = ringBase
		local e = dustEmitter(att)
		e.EmissionDirection = Enum.NormalId.Front
		table.insert(ringEmitters, e)
	end
	local function setDust(rate: number)
		for _, e in ipairs(ringEmitters) do e.Rate = rate / 16 end
	end
	local function burstDust(n: number)
		for _, e in ipairs(ringEmitters) do e:Emit(n) end
	end

	-- bədəndən qalxan toz (yerə dayananda / qalxanda)
	local bodyDustPart = anchoredPart("BodyDust", V(4, 1, 4), origin, Color3.new(), nil, { Transparency = 1 })
	local bodyDust = dustEmitter(bodyDustPart)
	bodyDust.Speed = NumberRange.new(3, 8)
	bodyDust.SpreadAngle = Vector2.new(70, 70)
	bodyDust.EmissionDirection = Enum.NormalId.Top
	bodyDust.Lifetime = NumberRange.new(1.5, 2.6)
	local function dustAt(pos: Vector3, n: number)
		local p = anchoredPart("DustPuff", V(3, 1, 3), CFrame.new(pos), Color3.new(), nil, { Transparency = 1 })
		local e = dustEmitter(p)
		e.Speed = NumberRange.new(6, 14)
		e.SpreadAngle = Vector2.new(80, 80)
		e.EmissionDirection = Enum.NormalId.Top
		e:Emit(n)
		Debris:AddItem(p, 4)
	end

	-- lokal kül (arenanınkı ilə birgə daha sıx)
	local ashPart = anchoredPart("Ash", V(160, 1, 160), origin * CFrame.new(0, 40, 0), Color3.new(), nil, { Transparency = 1 })
	do
		local e = Instance.new("ParticleEmitter")
		e.EmissionDirection = Enum.NormalId.Bottom
		e.Rate = 60
		e.Lifetime = NumberRange.new(10, 14)
		e.Speed = NumberRange.new(1, 3)
		e.Acceleration = V(0.5, -0.9, 0.3)
		e.Size = NumberSequence.new(0.16, 0.08)
		e.Color = ColorSequence.new(RGB(180, 175, 170), RGB(90, 86, 82))
		e.Transparency = NumberSequence.new({ NumberSequenceKeypoint.new(0, 1), NumberSequenceKeypoint.new(0.1, 0.2), NumberSequenceKeypoint.new(1, 1) })
		e.RotSpeed = NumberRange.new(-90, 90)
		e.Parent = ashPart
	end

	-- fizika ilə uçan çınqıllar
	local function pebbles(n: number, speed: number)
		for _ = 1, n do
			local a = math.random() * math.pi * 2
			local s = 0.4 + math.random() * 1.1
			local p = Instance.new("Part")
			p.Name = "Pebble"
			p.Size = V(s, s * 0.8, s)
			p.Material = Enum.Material.Basalt
			p.Color = RGB(70, 60, 52):Lerp(RGB(40, 34, 30), math.random())
			p.CFrame = origin * CFrame.new(math.cos(a) * 3, 0.8, math.sin(a) * 3)
			p.CanCollide = true
			p.CanQuery = false
			p.Parent = folder
			p.AssemblyLinearVelocity = toWorld(V(math.cos(a), 0, math.sin(a))) * speed * (0.6 + math.random() * 0.6) + V(0, 18 + math.random() * 18, 0)
			p.AssemblyAngularVelocity = V(math.random(), math.random(), math.random()) * 20
			Debris:AddItem(p, 5)
		end
	end

	-- ki şok dalğası: neon halqa + ForceField günbəz
	local waves = {}
	local function shockwave(t0: number, maxD: number, dur: number)
		local ring = anchoredPart("ShockRing", V(0.5, 6, 6), origin * CFrame.new(0, 0.4, 0) * AXIS_Y, GREEN, Enum.Material.Neon, { Shape = Enum.PartType.Cylinder })
		local dome = anchoredPart("ShockDome", V(4, 4, 4), origin * CFrame.new(0, 2, 0), GREEN, Enum.Material.ForceField, { Shape = Enum.PartType.Ball })
		table.insert(waves, { t0 = t0, maxD = maxD, dur = dur, ring = ring, dome = dome })
	end

	-- yerdə yaşıl neon çatlar
	local cracks = {}
	local function makeCracks()
		for c = 1, 12 do
			local a = c / 12 * math.pi * 2 + (math.random() - 0.5) * 0.4
			local px, pz = math.cos(a) * 3, math.sin(a) * 3
			for k = 1, 5 do
				a += (math.random() - 0.5) * 0.9
				local len = 2.5 + math.random() * 2
				local nx, nz = px + math.cos(a) * len, pz + math.sin(a) * len
				local mid = V((px + nx) / 2, 0.24, (pz + nz) / 2)
				local w = 0.4 - k * 0.05
				local p = anchoredPart("Crack", V(w, 0.08, len), origin * CFrame.lookAt(mid, V(nx, 0.24, nz)), GREEN, Enum.Material.Neon, { Transparency = 1 })
				table.insert(cracks, { part = p, appear = 33.4 + k * 0.7 + c * 0.05, phase = math.random() * 6 })
				px, pz = nx, nz
			end
		end
	end

	-- havaya qalxan daşlar (sonda partlayışla uçur)
	local rocks = {}
	local function makeRocks()
		for i = 1, 22 do
			local a = math.random() * math.pi * 2
			local r = 7 + math.random() * 16
			local s = 0.8 + math.random() * 2.4
			local p = anchoredPart("FloatRock", V(s, s * 0.75, s * 1.1), origin * CFrame.new(math.cos(a) * r, s * 0.3, math.sin(a) * r),
				RGB(80, 68, 58):Lerp(RGB(42, 36, 32), math.random()), Enum.Material.Rock, { CastShadow = true })
			table.insert(rocks, {
				part = p, x = math.cos(a) * r, z = math.sin(a) * r, y0 = s * 0.3,
				start = 33.8 + i * 0.12, rise = 3 + math.random() * 8,
				spin = V(math.random() - 0.5, math.random() - 0.5, math.random() - 0.5) * 1.2, phase = math.random() * 6,
			})
		end
	end
	local rocksBlasted = false
	local function blastRocks()
		rocksBlasted = true
		for _, r in ipairs(rocks) do
			local p = r.part
			p.Anchored = false
			p.CanCollide = true
			local d = V(r.x, 0, r.z)
			d = d.Magnitude > 0.1 and d.Unit or V(1, 0, 0)
			p.AssemblyLinearVelocity = toWorld(d) * (55 + math.random() * 35) + V(0, 14 + math.random() * 16, 0)
			p.AssemblyAngularVelocity = V(math.random(), math.random(), math.random()) * 15
			Debris:AddItem(p, 6)
		end
	end

	-- yıxılan sütunlar (ərazi dağılır)
	local pillars = {}
	for i, spec in ipairs({ { -28, 30, 36.0 }, { 36, 22, 36.4 }, { 10, 42, 36.9 } }) do -- orbit radiusundan kənarda
		local x, z, start = spec[1], spec[2], spec[3]
		local h = 17 + i * 1.5
		local p = anchoredPart("FallPillar", V(3.6, h, 3.6), origin * CFrame.new(x, h / 2, z), RGB(125, 116, 106), Enum.Material.Concrete, { CastShadow = true })
		local d = V(x, 0, z).Unit
		table.insert(pillars, { part = p, x = x, z = z, h = h, start = start, dur = 1.5, axis = V(d.Z, 0, -d.X), dir = d, landed = false })
	end

	-- şimşək zolaqları (qısa ömürlü neon seqmentlər)
	local lastBoltSound = 0
	local function bolt(t: number)
		local s = rig.s
		local p0 = rig:ChestPoint() + V((math.random() - 0.5) * 3, (math.random() - 0.3) * 5, (math.random() - 0.5) * 3) * s
		local dir = (V(math.random() - 0.5, math.random() * 0.8, math.random() - 0.5)).Unit
		local color = GREEN:Lerp(Color3.new(1, 1, 1), 0.45)
		for _ = 1, 5 do
			dir = (dir + V(math.random() - 0.5, math.random() - 0.5, math.random() - 0.5) * 1.1).Unit
			local len = (1.2 + math.random() * 1.4) * s
			local p1 = p0 + dir * len
			local piece = anchoredPart("Bolt", V(0.14, 0.14, len), CFrame.lookAt((p0 + p1) / 2, p1), color, Enum.Material.Neon)
			Debris:AddItem(piece, 0.07 + math.random() * 0.06)
			p0 = p1
		end
		if t - lastBoltSound > 0.4 then
			lastBoltSound = t
			sfx("Lightning")
		end
	end

	------------------------------------------------ oyunçu
	hrp.AssemblyLinearVelocity = ZERO
	hum:MoveTo(W(0, 0, -36))

	------------------------------------------------ CUE-lar (bir dəfəlik hadisələr)
	local CUES = {
		{ 0.0, function()
			fadeInLoop("Ambient", 2)
			score:music("tension", { fade = 4, mult = 0.7 })
		end },
		{ 8.5, function() hum:MoveTo(W(0, 0, -17)) end },
		{ 11.0, function() fadeInLoop("Heartbeat", 1.5) end },
		{ 15.0, function()
			local p = hrp.Position
			hrp.CFrame = CFrame.lookAt(p, V(origin.X, p.Y, origin.Z))
		end },
		{ 16.2, function() bodyDust:Emit(25); shake(16.2, 0.18, 0.5); sfx("Rubble") end },
		{ 18.6, function() bodyDust:Emit(35); shake(18.6, 0.3, 0.6); sfx("Rubble") end },
		{ 23.0, function() bodyDust:Emit(30); shake(23.0, 0.2, 0.5); sfx("Rubble") end },
		{ 24.0, function()
			fadeSound("Ambient", 0, 1.2)
			fadeSound("Heartbeat", 0, 0.8)
			score:quiet(1.2)
		end },
		{ 25.0, function() fadeInLoop("Rumble", 1.8) end },
		{ 26.8, function() -- NƏRƏ: bass zərbəsi, titrəmə, şok dalğası
			sfx("BassHit"); sfx("Scream")
			shake(26.8, 1.2, 1.8)
			flash(26.8, 0.35, 0.5)
			shockwave(26.8, 150, 1.4)
			burstDust(30)
			pebbles(14, 40)
		end },
		{ 31.0, function()
			local o = SOUNDS.Orchestra
			sfx("Orchestra", (o.peak or 0) - (41.2 - 31.0))
			if o.id == "" then score:music("broly", { sync = os.clock() + 10.2, fade = 4 }) end -- trekin zirvəsi 0:41.2 partlayışına düşür
		end },
		{ 33.0, makeCracks },
		{ 33.6, makeRocks },
		{ 37.0, function() -- zireh qopur
			for _, p in ipairs(rig:BreakArmor()) do Debris:AddItem(p, 6) end
			sfx("ArmorBreak")
			shake(37.0, 0.9, 0.9)
			flash(37.0, 0.25, 0.35)
			burstDust(12)
		end },
		{ 41.2, function() -- transformasiya partlayışı
			sfx("Boom")
			shake(41.2, 1.4, 2.0)
			flash(41.2, 0.95, 0.9)
			shockwave(41.2, 220, 1.6)
			burstDust(40)
			rig.sparks:Emit(150)
			blastRocks()
		end },
		{ 43.0, function()
			fadeSound("Rumble", 0, 1.0)
			fadeInLoop("Ambient", 2.5)
		end },
		{ 46.2, function() sfx("Whoosh") end },
		{ 50.0, function() sfx("Sting") end },
	}
	local cueIndex = 1

	------------------------------------------------ KAMERA PLANI
	-- hər kadr: { başlanğıc, son, fn(alpha, t) -> (kamera CFrame, FOV, fokus nöqtəsi) }
	local function headCenter(): Vector3 return rig:HeadCenter() end
	local function playerPoint(): Vector3 return hrp.Position + V(0, 1.2, 0) end
	local SHOTS = {
		{ 0, 7, function(a) -- 1. establishing
			local p = W(-38, 26, -95):Lerp(W(-22, 12, -60), EASE.smooth(a))
			local look = W(0, 2, 0)
			return CFrame.lookAt(p, look), 62 - 7 * a, look
		end },
		{ 7, 11, function(a) -- 2. over-the-shoulder, alçaq
			local p = (hrp.CFrame * CFrame.new(2.3, 0.4, 7.5 - 1.5 * a)).Position - V(0, 1.0, 0)
			local look = W(0, 1.2, 0)
			return CFrame.lookAt(p, look), 48 - 4 * a, look
		end },
		{ 11, 15, function(a) -- 3. üz, extreme close-up (yuxarıdan)
			local hc = headCenter()
			local headUp = rig:BoneCFrame("Head").UpVector
			local p = hc + V(0, 3.2 - 0.6 * a, 0) - headUp * 0.6
			return CFrame.lookAt(p, hc, headUp), 32 - 10 * EASE.smooth(a), hc
		end },
		{ 15, 21, function(a) -- 4. yan, alçaq izləmə
			local p = W(13, 1.4, -3):Lerp(W(10, 1.7, -1.5), EASE.smooth(a))
			local look = rig:ChestPoint()
			return CFrame.lookAt(p, look), 52 - 6 * a, look
		end },
		{ 21, 24, function(a) -- 5. bossun çiyni arxasından oyunçuya
			local p = headCenter() + toWorld(V(2.2, 0.9, 5.2))
			local look = playerPoint()
			return CFrame.lookAt(p, look), 42, look
		end },
		{ 24, 26.75, function(a) -- 6. üz, gərginlik
			local hc = headCenter()
			local p = hc + toWorld(V(0.4, -0.4, -6.0 + 0.8 * a))
			return CFrame.lookAt(p, hc), 34 - 6 * a, hc
		end },
		{ 26.75, 31, function(a, t) -- 7. nərə: sürətli geri çəkilmə + FOV zərbəsi
			local k = EASE.snap(seg(t, 26.75, 27.45))
			local hc = headCenter()
			local p = (hc + toWorld(V(0.4, -0.4, -5.2))):Lerp(W(0, 3.2, -27), k)
			local look = hc:Lerp(W(0, 6, 0), k)
			local fov = 28 + 44 * k - 12 * seg(t, 27.5, 31)
			return CFrame.lookAt(p, look), fov, hc
		end },
		{ 31, 43, function(a) -- 8. 360° orbit
			local e = EASE.smooth(a)
			local ang = math.rad(-90 + 360 * e)
			local R = 26 + 6 * a
			local p = W(math.cos(ang) * R, 2.5 + 7 * a, math.sin(ang) * R)
			local look = W(0, (4.5 + 1.5 * a) * rig.s, 0)
			return CFrame.lookAt(p, look), 55, look
		end },
		{ 43, 46.2, function(a) -- 9. gözlər
			local eye = rig:EyePoint()
			local fwd = rig:BoneCFrame("Head").LookVector
			local p = eye + fwd * (3.2 - 1.0 * EASE.smooth(a)) * rig.s + V(0, 0.1, 0)
			return CFrame.lookAt(p, eye), 20 - 5 * a, eye
		end },
		{ 46.2, 50, function(a) -- 10. hero shot, aşağıdan
			local p = W(3.2, 0.7, -12):Lerp(W(2.4, 0.9, -9.5), EASE.smooth(a))
			local look = W(0, 7.8 * rig.s, 0)
			return CFrame.lookAt(p, look), 72 - 8 * a, rig:ChestPoint()
		end },
		{ 50, DURATION + 1, function(a) -- 11. geniş plan, ad kartı
			local p = (hrp.CFrame * CFrame.new(3.5 + a, 3.2, 11 - a)).Position
			local look = W(0, 7.5, 0)
			return CFrame.lookAt(p, look), 58, look
		end },
	}

	------------------------------------------------ YENİLƏMƏ (hər kadr)
	local t0 = os.clock()
	local firstFrame = true
	local skipping = false -- skip: boss yüklənənə qədər qaralıq saxlanılır
	local function update(dt: number)
		if skipping then return end
		local t = os.clock() - t0
		if firstFrame then
			firstFrame = false
			frameStarted = true
			print("[LegendaryCutscene] playing")
		end
		if t >= DURATION then
			finish(false)
			return
		end
		if not hrp.Parent or hum.Health <= 0 then
			finish(true)
			return
		end

		-- cue-lar
		while cueIndex <= #CUES and t >= CUES[cueIndex][1] do
			local fn = CUES[cueIndex][2]
			cueIndex += 1
			fn()
		end

		-- boss pozası + prosedur qatlar (nəfəs, titrəmə)
		local p = poseAt(t)
		local br = curve(BREATH, t)
		if br > 0 then
			local rate = t < 25 and 3.0 or 1.7
			local w = math.sin(t * rate)
			p.Chest = p.Chest + V(br * w, 0, 0)
			p.ShoulderL = p.ShoulderL + V(0, 0, -br * 0.4 * w)
			p.ShoulderR = p.ShoulderR + V(0, 0, br * 0.4 * w)
		end
		local j = curve(TREMBLE, t)
		if j > 0 then
			for i, n in ipairs(TREMBLE_BONES) do
				p[n] = p[n] + V(noise(t * 14, i) * j, noise(t * 13, i + 7) * j * 0.6, noise(t * 15, i + 3) * j * 0.6)
			end
		end
		rig:SetPose(p)
		local hair = smooth(seg(t, 32.5, 40))
		if t > 32.5 and t < 36 and hair < 0.5 and math.noise(t * 7, 3.1) > 0.25 then
			hair = math.min(1, hair + 0.6) -- yaşıl parıltı çaxmaları
		end
		rig:SetState({
			s = 1 + 0.35 * smooth(seg(t, 33.5, 41.5)),
			b = 1 + 0.3 * smooth(seg(t, 33.5, 41)),
			hair = hair,
			eyeOpen = curve(EYE_OPEN, t),
			eyeGlow = curve(EYE_GLOW, t),
			mouth = curve(MOUTH, t),
			aura = curve(AURA, t),
		})
		rig:Update()
		bodyDustPart.CFrame = CFrame.new(rig:BoneCFrame("Pelvis").Position - V(0, 0.5, 0))

		-- toz, şimşək, çatlar, daşlar, sütunlar, dalğalar
		setDust(curve(DUST, t))
		if t > 31.2 and t < 42.6 and math.random() < dt * 16 then
			bolt(t)
		end
		for _, c in ipairs(cracks) do
			c.part.Transparency = t >= c.appear and (0.05 + 0.3 * (0.5 + 0.5 * math.sin(t * 9 + c.phase))) or 1
		end
		if not rocksBlasted then
			for _, r in ipairs(rocks) do
				local k = EASE.smooth(seg(t, r.start, r.start + 3.2))
				local y = r.y0 + r.rise * k + math.sin(t * 1.7 + r.phase) * 0.35 * k
				local rot = r.spin * t * k
				r.part.CFrame = origin * CFrame.new(r.x, y, r.z) * CFrame.Angles(rot.X, rot.Y, rot.Z)
			end
		end
		for _, pl in ipairs(pillars) do
			local k = seg(t, pl.start, pl.start + pl.dur)
			k = k * k -- cazibə: yavaş başlayır, sürətlənir
			local cf = origin * CFrame.new(pl.x, 0, pl.z) * CFrame.fromAxisAngle(pl.axis, math.rad(84) * k) * CFrame.new(0, pl.h / 2, 0)
			pl.part.CFrame = cf
			if k >= 1 and not pl.landed then
				pl.landed = true
				shake(t, 0.45, 0.6)
				dustAt((cf * CFrame.new(0, pl.h / 2, 0)).Position, 40)
				dustAt(cf.Position, 25)
				sfx("Rubble")
			end
		end
		for i = #waves, 1, -1 do
			local w = waves[i]
			local k = seg(t, w.t0, w.t0 + w.dur)
			local e = 1 - (1 - k) ^ 3
			local d = 6 + (w.maxD - 6) * e
			w.ring.Size = V(0.5, d, d)
			w.ring.Transparency = 0.1 + 0.9 * k
			local dd = 4 + w.maxD * 0.5 * e
			w.dome.Size = V(dd, dd, dd)
			w.dome.Transparency = 0.35 + 0.65 * k
			if k >= 1 then
				w.ring:Destroy()
				w.dome:Destroy()
				table.remove(waves, i)
			end
		end

		-- kamera
		local camCF, fov, focus = nil, 60, origin.Position
		for _, shot in ipairs(SHOTS) do
			if t >= shot[1] and t < shot[2] then
				camCF, fov, focus = shot[3](seg(t, shot[1], math.min(shot[2], DURATION)), t)
				break
			end
		end
		-- titrəmə
		local amp = curve(RUMBLE, t)
		for i = #shakes, 1, -1 do
			local s = shakes[i]
			local k = (t - s[1]) / s[3]
			if k >= 1 then
				table.remove(shakes, i)
			elseif k >= 0 then
				amp += s[2] * (1 - k) ^ 2
			end
		end
		if camCF then
			if amp > 0 then
				camCF = camCF * CFrame.new(noise(t * 18, 1) * amp * 0.35, noise(t * 18, 2) * amp * 0.35, 0)
					* CFrame.Angles(noise(t * 20, 3) * amp * 0.03, noise(t * 20, 4) * amp * 0.03, noise(t * 16, 5) * amp * 0.02)
			end
			camera.CameraType = Enum.CameraType.Scriptable
			camera.CFrame = camCF
			camera.FieldOfView = fov
			local dist = (camCF.Position - focus).Magnitude
			dof.FocusDistance = dist
			dof.InFocusRadius = 4 + dist * 0.18
		end

		-- işıq / rəng
		local fl = 0
		for i = #flashes, 1, -1 do
			local f = flashes[i]
			local k = (t - f[1]) / f[3]
			if k >= 1 then
				table.remove(flashes, i)
			elseif k >= 0 then
				fl += f[2] * (1 - k) ^ 2
			end
		end
		ui.flash.BackgroundTransparency = 1 - math.min(fl, 0.95)
		cc.Brightness = fl * 0.5
		cc.Saturation = curve(SATURATION, t)
		cc.TintColor = WARM:Lerp(GREEN_TINT, curve(TINT, t))
		bloom.Intensity = curve(BLOOM, t)
		bloom.Threshold = curve(BLOOM_THRESHOLD, t)

		-- letterbox, qara keçid, ad kartı
		local bars = curve(BARS, t)
		ui.top.Size = UDim2.fromScale(1, 0.11 * bars)
		ui.bottom.Size = UDim2.fromScale(1, 0.11 * bars)
		ui.black.BackgroundTransparency = curve(BLACK, t)
		local ta = curve(TITLE, t)
		ui.title.TextTransparency = 1 - ta
		ui.titleStroke.Transparency = 1 - ta
		ui.sub.TextTransparency = 1 - ta * seg(t, 51, 51.8)
		ui.titleScale.Scale = 1.15 - 0.15 * EASE.smooth(seg(t, 50.4, 51.4))
	end

	------------------------------------------------ BİTİRMƏ / SKIP (təmiz ləğv)
	finish = function(skipped: boolean)
		if finished then return end
		finished = true
		RunService:UnbindFromRenderStep(BIND)
		for _, c in ipairs(conns) do c:Disconnect() end
		for _, s in pairs(sounds) do s:Stop() end
		pcall(function() rig:Destroy() end)
		folder:Destroy() -- effektlər, daşlar, zireh qırıntıları, səslər
		for inst, v in pairs(hidden) do
			if inst.Parent then
				if inst:IsA("BasePart") then inst.LocalTransparencyModifier = v else (inst :: any).Enabled = v end
			end
		end
		-- işıqlandırma
		Lighting.ClockTime = saved.ClockTime
		Lighting.Brightness = saved.Brightness
		Lighting.ExposureCompensation = saved.ExposureCompensation
		if atmoSaved then
			for k, v in pairs(atmoSaved) do (atmo :: any)[k] = v end
		elseif atmo then
			atmo:Destroy()
		end
		cc:Destroy()
		bloom:Destroy()
		dof:Destroy()
		-- kamera, idarəetmə, GUI
		camera.CameraType = Enum.CameraType.Custom
		camera.CameraSubject = hum
		camera.FieldOfView = savedFov
		if controls then pcall(function() controls:Enable() end) end
		for g in pairs(hiddenGuis) do
			if g.Parent then g.Enabled = true end
		end
		for ct, on in pairs(coreSaved) do
			pcall(StarterGui.SetCoreGuiEnabled, StarterGui, ct, on)
		end
		ui.gui:Destroy()
		postFade(skipped and 0.35 or 0.7)
		playing = false
		-- boss fight vəziyyətinə keçid (server boss-u çıxarır, LegendaryState = "Fight")
		DoneEvent:FireServer(skipped)
		startFightMusic()
	end

	local function skipBossWait()
		if skipping or finished then return end
		skipping = true
		ui.black.BackgroundTransparency = 0
		task.spawn(function()
			local deadline = os.clock() + 6
			repeat task.wait(0.1) until finished or bossReady() or os.clock() > deadline
			task.wait(0.5)
			if not finished then finish(true) end
		end)
	end
	table.insert(conns, ui.skip.Activated:Connect(function()
		skipBossWait()
	end))
	table.insert(conns, hum.Died:Connect(function()
		finish(true)
	end))
	RunService:BindToRenderStep(BIND, Enum.RenderPriority.Camera.Value + 1, function(dt)
		local ok, err = pcall(update, dt)
		if not ok then
			warn("[LegendaryCutscene] " .. tostring(err))
			finish(true)
		end
	end)
end

IntroEvent.OnClientEvent:Connect(function(origin: CFrame, entry: CFrame)
	if typeof(origin) ~= "CFrame" or playing then return end
	print("[LegendaryCutscene] intro received")
	frameStarted = false
	-- ilişmə nəzarəti: 4 saniyə ərzində ilk kadr gəlməsə ləğv et
	task.delay(4, function()
		if playing and not frameStarted then
			emergencyCleanup("first frame never ran (setup yielded)")
		end
	end)
	local ok, err = xpcall(play, debug.traceback, origin, entry)
	if not ok then
		emergencyCleanup(tostring(err))
	end
end)
