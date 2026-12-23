-- LocalScript: StarterPlayer/StarterPlayerScripts/BrolyRageCutsceneClient
-- Broly rage cutscene (client). Broly = Shared/LegendaryBossRig (Legendary intro ilə eyni model), animasiya = poza keyframe-ləri
-- + prosedur qatlar (nəfəs, titrəmə), eyni üslub. Server Broly (Workspace.Bosses.Broly) cutscene müddətində lokal gizlənir.
-- Timeline server vaxtına bağlıdır (workspace:GetServerTimeNow), bütün oyunçular eyni anı görür.
--
--  #  | vaxt       | kadr                         | hadisə
--  1  | 0-3        | Cam1 aşağıdan dolly üzə       | çatın içində yaralı yatır, ağır nəfəs, toz
--  2  | 3-7        | Cam2 yuxarıdan orbit -> yan   | çat genişlənir, yaşıl enerji çatları, yumruq sıxılır
--  3  | 7-12       | Cam3 oyunçunun arxası         | oyunçu kənara yaxınlaşır, Broly başını qaldırmağa çalışır
--  4  | 12-19      | Cam4 gözlərə zoom             | baş qalxır, gözlər qırmızı, "THIS SHOULD NOT END HERE..."
--  5  | 19-24      | Cam5 geniş orbit              | yumruqlar, qayalar havaya qalxır
--  6  | 24-29      | Cam6 low angle                | dirsəyə dayanır -> diz üstə, ayaqlar titrəyir
--  7  | 29-33      | Cam7 saçdan gözlərə pan       | NƏRƏ, saç yaşıllaşır
--  8  | 33-38      | Cam8 sürətli dolly-out         | böyüyür, zireh qopur, aura partlayır
--  9  | 38-42      | Cam9 ultra-wide tilt          | səmaya qışqırır, səma qırılır
-- 10  | 42-46      | Cam10 aşağıdan siluet         | çatdan havaya qalxır
-- 11  | 46-48      | Cam11 üzə close-up            | oyunçuya baxır, "YOU ARE DEAD."
-- 12  | 48-50      | Cam12 -> oyunçu               | yerə enir, HUD qayıdır, Phase 2

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local TweenService = game:GetService("TweenService")
local RunService = game:GetService("RunService")
local Lighting = game:GetService("Lighting")
local StarterGui = game:GetService("StarterGui")
local SoundService = game:GetService("SoundService")
local ContextActionService = game:GetService("ContextActionService")
local ProximityPromptService = game:GetService("ProximityPromptService")
local Debris = game:GetService("Debris")

local Cutscene = require(ReplicatedStorage:WaitForChild("Modules"):WaitForChild("BrolyRageCutscene"))
local Rig = require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("LegendaryBossRig"))
local GameAudio = require(ReplicatedStorage.Shared:WaitForChild("GameAudio"))
local score: any = nil -- GameAudio.scene, cutscene boyu
local remote = ReplicatedStorage:WaitForChild("Remotes"):WaitForChild(Cutscene.RemoteName) :: RemoteEvent

local player = Players.LocalPlayer

local GUI_NAME = "BrolyRageCutsceneGui"
local RENDER_NAME = "BrolyRageCutscene"
local SINK_NAME = "BrolyRageCutsceneSink"
local SINK_KEYS = {
	Enum.KeyCode.Space, Enum.KeyCode.E, Enum.KeyCode.Q, Enum.KeyCode.R, Enum.KeyCode.F, Enum.KeyCode.G,
	Enum.KeyCode.T, Enum.KeyCode.Z, Enum.KeyCode.X, Enum.KeyCode.C, Enum.KeyCode.V, Enum.KeyCode.B,
	Enum.KeyCode.LeftShift, Enum.KeyCode.LeftControl, Enum.KeyCode.Tab,
	Enum.KeyCode.One, Enum.KeyCode.Two, Enum.KeyCode.Three, Enum.KeyCode.Four, Enum.KeyCode.Five,
	Enum.KeyCode.ButtonA, Enum.KeyCode.ButtonB, Enum.KeyCode.ButtonX, Enum.KeyCode.ButtonY,
	Enum.KeyCode.ButtonL1, Enum.KeyCode.ButtonR1, Enum.KeyCode.ButtonL2, Enum.KeyCode.ButtonR2,
}

local V = Vector3.new
local RGB = Color3.fromRGB
local ZERO = Vector3.zero
local AXIS_Y = CFrame.Angles(0, 0, math.pi / 2)
local GREEN = RGB(80, 255, 110)
local RED = RGB(255, 35, 35)
local EYE_COLOR = RGB(110, 255, 140) -- gözlər: yalnız yaşıl parıltı (qırmızı/qanlı görünüş yoxdur)
local WHITE = RGB(250, 250, 250)
local TEX_SMOKE = "rbxasset://textures/particles/smoke_main.dds"
local TEX_SPARK = "rbxasset://textures/particles/sparkles_main.dds"
local RIG = Cutscene.Rig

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
	heavy = function(a) return a < 0.5 and 16 * a ^ 5 or 1 - (-2 * a + 2) ^ 5 / 2 end,
	snap = function(a) return a >= 1 and 1 or 1 - 2 ^ (-10 * a) end,
}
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

---------------------------------------------------------------- ANİMASİYA (LegendaryBossRig pozaları)
-- Bucaqlar: Shoulder/Hip/Elbow X+ = irəli, Knee X- = bük, ShoulderL Z- / ShoulderR Z+ = yana, Chest X- = irəli əyil, Head X+ = yuxarı bax.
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
local LYING_FIST = with(LYING, nil, { ShoulderR = V(-5, 0, 36), ElbowR = V(58, 0, 0) })
local LYING_LIFT = with(LYING_FIST, nil, { Head = V(-38, 4, 0), Chest = V(-8, 0, 0) })
local LYING_RAGE = with(LYING, nil, {
	Head = V(-42, 0, 0), Chest = V(-16, 0, 0),
	ShoulderL = V(14, 0, -40), ElbowL = V(78, 0, 0), ShoulderR = V(14, 0, 40), ElbowR = V(78, 0, 0),
	HipR = V(30, 0, 5), KneeR = V(-55, 0, 0),
})
local ELBOW = pose({ pos = V(0.5, 1.5, 0.5), rot = V(68, 0, -22) }, {
	Chest = V(-12, 0, -6), Head = V(-22, 0, 6),
	ShoulderR = V(62, 0, 38), ElbowR = V(85, 0, 0), ShoulderL = V(25, 0, -22), ElbowL = V(40, 0, 0),
	HipL = V(30, 0, 0), KneeL = V(-60, 0, 0), HipR = V(42, 0, 0), KneeR = V(-95, 0, 0),
})
local KNEEL = pose({ pos = V(0, 3.3, 0.4), rot = V(12, 0, 0) }, {
	Chest = V(-30, 0, 0), Head = V(-12, 0, 0),
	HipL = V(88, 0, 0), KneeL = V(-88, 0, 0), HipR = V(-8, 0, 0), KneeR = V(-96, 0, 0),
	ShoulderR = V(42, 0, 10), ElbowR = V(32, 0, 0), ShoulderL = V(18, 0, -14), ElbowL = V(22, 0, 0),
})
local KNEEL_STRAIN = with(KNEEL, nil, {
	Chest = V(-42, 0, 0), Head = V(-20, 0, 0),
	ShoulderL = V(30, 0, -20), ElbowL = V(92, 0, 0), ShoulderR = V(30, 0, 20), ElbowR = V(92, 0, 0),
})
local KNEEL_ROAR = with(KNEEL, { pos = V(0, 3.5, 0.4), rot = V(4, 0, 0) }, {
	Chest = V(16, 0, 0), Head = V(38, 0, 0),
	ShoulderL = V(-10, 0, -55), ElbowL = V(30, 0, 0), ShoulderR = V(-10, 0, 55), ElbowR = V(30, 0, 0),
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
-- yaşıl sütunun içində qolları açıq qalxır (33-38)
local RISE_SPREAD = pose({ pos = V(0, Rig.ROOT_Y + 1.5, 0) }, {
	Chest = V(8, 0, 0), Head = V(12, 0, 0),
	ShoulderL = V(0, 0, -78), ElbowL = V(15, 0, 0), ShoulderR = V(0, 0, 78), ElbowR = V(15, 0, 0),
	HipL = V(8, 0, -6), KneeL = V(-20, 0, 0), HipR = V(4, 0, 6), KneeR = V(-12, 0, 0),
})
local SPREAD_GATHER = with(RISE_SPREAD, { pos = V(0, Rig.ROOT_Y + 3.5, 0), rot = ZERO }, {
	Chest = V(-12, 0, 0), Head = V(-10, 0, 0), ShoulderL = V(20, 0, -55), ElbowL = V(70, 0, 0), ShoulderR = V(20, 0, 55), ElbowR = V(70, 0, 0),
})
local SPREAD_SCREAM = with(RISE_SPREAD, { pos = V(0, Rig.ROOT_Y + 4, 0), rot = ZERO }, {
	Chest = V(20, 0, 0), Head = V(40, 0, 0), ShoulderL = V(-15, 0, -85), ElbowL = V(5, 0, 0), ShoulderR = V(-15, 0, 85), ElbowR = V(5, 0, 0),
})
local SKY_SCREAM = with(SCREAM, { pos = V(0, Rig.ROOT_Y + 5, 0), rot = ZERO }, {
	Chest = V(26, 0, 0), Head = V(50, 0, 0), ShoulderL = V(-20, 0, -66), ShoulderR = V(-20, 0, 66), ElbowL = V(15, 0, 0), ElbowR = V(15, 0, 0),
	HipL = V(10, 0, -8), KneeL = V(-25, 0, 0), HipR = V(6, 0, 8), KneeR = V(-15, 0, 0),
})
local LEV_Y = Rig.ROOT_Y + RIG.LevitateHeight
local LEVITATE = pose({ pos = V(0, LEV_Y, 0) }, {
	Chest = V(6, 0, 0), Head = V(-4, 0, 0),
	ShoulderL = V(5, 0, -28), ElbowL = V(30, 0, 0), ShoulderR = V(5, 0, 28), ElbowR = V(30, 0, 0),
	HipL = V(12, 0, -6), KneeL = V(-32, 0, 0), HipR = V(6, 0, 6), KneeR = V(-18, 0, 0),
})
local STARE = Rig.Poses.Berserk
local STARE_AIR = with(STARE, { pos = V(0, LEV_Y, 0), rot = ZERO })

-- { vaxt, easing (bu açara çatarkən), poza }
local KEYS = {
	{ 0, "linear", LYING },
	{ 3.6, "linear", LYING },
	{ 5.0, "heavy", LYING_FIST },                                         -- yumruğu sıxır
	{ 7.6, "smooth", LYING_FIST },
	{ 8.6, "heavy", with(LYING_FIST, nil, { Head = V(-20, 0, 0) }) },    -- başını qaldırmağa cəhd
	{ 9.6, "heavy", with(LYING_FIST, nil, { Head = V(-6, 10, 0) }) },
	{ 10.9, "heavy", with(LYING_FIST, nil, { Head = V(-26, 0, 0) }) },
	{ 11.8, "heavy", with(LYING_FIST, nil, { Head = V(-12, 0, 0) }) },
	{ 13.4, "heavy", LYING_LIFT },                                        -- baş tam qalxır
	{ 19.0, "smooth", with(LYING_LIFT, nil, { Head = V(-42, 0, 0) }) },
	{ 20.4, "heavy", LYING_RAGE },                                        -- yumruqlar, qəzəb
	{ 24.0, "smooth", with(LYING_RAGE, nil, { Head = V(-46, 0, 0), Chest = V(-20, 0, 0) }) },
	{ 25.4, "heavy", ELBOW },                                             -- dirsəyə dayanır
	{ 27.0, "heavy", KNEEL_STRAIN },                                      -- diz üstə, ayaqlar titrəyir
	{ 28.2, "heavy", with(KNEEL_STRAIN, { pos = V(0, 3.05, 0.5), rot = V(16, 0, 0) }, { Chest = V(-50, 0, 0) }) },
	{ 29.0, "heavy", KNEEL },
	{ 29.3, "snap", KNEEL_ROAR },                                         -- NƏRƏ
	{ 31.6, "smooth", with(KNEEL_ROAR, nil, { Chest = V(20, 0, 0), Head = V(42, 0, 0) }) },
	{ 33.0, "heavy", TENSION },                                           -- ayağa qalxır, yaşıl sütun
	{ 34.4, "heavy", RISE_SPREAD },                                       -- qollar açılır, havaya qalxır
	{ 35.3, "slow", SPREAD_GATHER },
	{ 35.5, "snap", SPREAD_SCREAM },                                      -- transformasiya partlayışı
	{ 37.8, "smooth", with(SPREAD_SCREAM, { pos = V(0, Rig.ROOT_Y + 5, 0), rot = ZERO }) },
	{ 38.2, "slow", SKY_SCREAM },                                         -- xaç partlayışı, səmaya qışqırır
	{ 41.6, "smooth", SKY_SCREAM },
	{ 42.4, "heavy", with(LEVITATE, { pos = V(0, Rig.ROOT_Y + 5, 0), rot = ZERO }) },
	{ 46.0, "slow", LEVITATE },                                           -- havaya qalxır
	{ 46.8, "heavy", STARE_AIR },                                         -- oyunçuya baxır
	{ 48.0, "smooth", STARE_AIR },
	{ 49.8, "heavy", STARE },                                             -- yerə enir
	{ 51, "smooth", STARE },
}

-- üz / transformasiya / ekran əyriləri
local EYE_OPEN = { { 0, 0.3 }, { 6, 0.3 }, { 7, 0.15 }, { 8.6, 0.45 }, { 9.6, 0.2 }, { 10.9, 0.55 }, { 12, 0.4 }, { 12.5, 1 } }
local EYE_RED = { { 0, 0 }, { 12.1, 0 }, { 12.9, 1 } }
local EYE_GLOW = { { 0, 0 }, { 29.3, 0 }, { 31, 0.5 }, { 35.5, 1 } }
local MOUTH = { { 0, 0.05 }, { 29.2, 0.05 }, { 29.35, 1 }, { 31.4, 1 }, { 32, 0.2 }, { 35.3, 0.2 }, { 35.55, 1 }, { 41.6, 1 }, { 42.4, 0.08 } }
local AURA = { { 0, 0 }, { 24, 0 }, { 24.5, 0.12 }, { 29.2, 0.12 }, { 29.4, 0.35 }, { 31.5, 0.12 }, { 33, 0.3 }, { 35.3, 0.5 }, { 35.5, 0.9 }, { 37, 0.35 }, { 42, 0.3 }, { 46, 0.25 }, { 48, 0.25 }, { 49.8, 0 } }
local BREATH = { { 0, 3.5 }, { 12, 3.5 }, { 13, 2.2 }, { 24, 2.2 }, { 24.4, 0 }, { 42.5, 0 }, { 43.5, 1.4 }, { 46, 1.4 }, { 46.3, 0 } }
local TREMBLE = { { 0, 0.6 }, { 3, 0.9 }, { 12, 0.7 }, { 19, 1.4 }, { 24, 2.4 }, { 29, 2 }, { 33, 2.6 }, { 38, 3 }, { 42, 1 }, { 42.6, 0 } }
local LEG_SHAKE = { { 0, 0.2 }, { 24, 0.2 }, { 24.4, 1.8 }, { 29, 1.8 }, { 29.4, 0.3 } }
local TREMBLE_BONES = { "Chest", "Head", "ShoulderL", "ShoulderR", "ElbowL", "ElbowR" }
local LEG_BONES = { "HipL", "HipR", "KneeL", "KneeR" }
local RUMBLE = { { 0, 0.05 }, { 3, 0.14 }, { 7, 0.06 }, { 19, 0.12 }, { 24, 0.18 }, { 29.3, 0.3 }, { 33, 0.35 }, { 38, 0.4 }, { 42, 0.08 }, { 46, 0 } }
local DUST = { { 0, 8 }, { 3, 18 }, { 7, 12 }, { 19, 25 }, { 24, 30 }, { 29.3, 60 }, { 31, 25 }, { 33, 40 }, { 35.5, 80 }, { 38, 50 }, { 42, 20 }, { 48, 0 } }
local BLOOM = { { 0, 0.4 }, { 29.2, 0.4 }, { 29.4, 0.7 }, { 31, 0.3 }, { 35.3, 0.4 }, { 35.5, 1.2 }, { 37, 0.4 }, { 38.4, 0.8 }, { 40, 0.35 }, { 50, 0.3 } }
local BLOOM_THRESHOLD = { { 0, 1.4 }, { 29, 1.8 }, { 35, 2 } } -- aşağı hədd Broly-ni tam ağ ləkəyə çevirirdi
local SATURATION = { { 0, -0.3 }, { 24, -0.2 }, { 33, 0 }, { 35.5, 0.15 }, { 42, -0.1 }, { 48, 0 } }
local CONTRAST = { { 0, 0.12 }, { 38, 0.2 }, { 42, 0.35 }, { 48, 0.1 } }
local DARKEN = { { 0, 0 }, { 42, -0.06 }, { 46, -0.06 }, { 48, 0 } }
local TINT = { { 0, 0 }, { 3, 0.1 }, { 29, 0.2 }, { 29.5, 0.45 }, { 33, 0.5 }, { 36, 0.6 }, { 36.4, 1 }, { 37.9, 1 }, { 38.4, 0.5 }, { 42, 0.4 }, { 48, 0 } }
local BARS = { { 0, 0 }, { 1, 1 }, { 48, 1 }, { 49.4, 0 } }
local BLACK = { { 0, 0 }, { 0.9, 1 } } -- qara ekranın şəffaflığı (qaradan açılış)
local WARM, GREEN_TINT = RGB(255, 236, 214), RGB(205, 255, 215)

local function poseAt(t: number)
	local i = 1
	while i < #KEYS and t >= KEYS[i + 1][1] do i += 1 end
	local a = KEYS[i]
	local b = KEYS[math.min(i + 1, #KEYS)]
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

---------------------------------------------------------------- vəziyyət
local active = false
local jan = Cutscene.Janitor.new()
local themeJan = Cutscene.Janitor.new()
local startAt = 0
local controls: any = nil

local function warnf(msg: string)
	warn("[BrolyRageCutsceneClient] " .. msg)
end

local function safe(label: string, fn: (...any) -> (), ...)
	local ok, err = pcall(fn, ...)
	if not ok then
		warnf(label .. ": " .. tostring(err))
	end
	return ok
end

local function tween(inst: Instance, time: number, props: { [string]: any }, style: Enum.EasingStyle?, dir: Enum.EasingDirection?, j: any?): Tween
	local tw = TweenService:Create(inst, TweenInfo.new(time, style or Enum.EasingStyle.Sine, dir or Enum.EasingDirection.Out), props)
	;(j or jan):Add(tw)
	tw:Play()
	return tw
end

local function getHumanoid(): Humanoid?
	local c = player.Character
	return c and c:FindFirstChildOfClass("Humanoid")
end

local function getRoot(): BasePart?
	local c = player.Character
	local r = c and c:FindFirstChild("HumanoidRootPart")
	return r and r:IsA("BasePart") and r or nil
end

local function getControls()
	if controls then
		return controls
	end
	-- heç vaxt gözləmir: PlayerModule yoxdursa (bu oyunda belədir) idarə humanoid ilə kilidlənir
	local ok, res = pcall(function()
		local ps = player:FindFirstChildOfClass("PlayerScripts")
		local pmod = ps and ps:FindFirstChild("PlayerModule")
		if not pmod then
			return nil
		end
		return (require(pmod :: ModuleScript) :: any):GetControls()
	end)
	if ok and res then
		controls = res
	end
	return controls
end

local function at(t: number, label: string, fn: () -> ())
	jan:Add(task.spawn(function()
		local delay = startAt + t - Cutscene.ServerNow()
		if delay > 0 then
			task.wait(delay)
		end
		if active then
			safe(label, fn)
		end
	end))
end

---------------------------------------------------------------- səs
local soundFolder: Instance? = nil
local loops: { [string]: Sound } = {}

local function sourceSound(name: string): Sound?
	local folder = ReplicatedStorage:FindFirstChild(Cutscene.Paths.Sounds)
	local s = folder and folder:FindFirstChild(name)
	if s and s:IsA("Sound") and s.SoundId ~= "" then
		return s
	end
	-- ReplicatedStorage.Sounds-da id yoxdursa: Shared/AudioLibrary
	local id = GameAudio.Lib.BrolyRage[name]
	if not id then
		return nil
	end
	local n = Instance.new("Sound")
	n.Name = name
	n.SoundId = GameAudio.Lib.Asset(id)
	return n
end

local function playSound(name: string, props: { [string]: any }?, key: string?, j: any?, parent: Instance?): Sound?
	local src = sourceSound(name)
	if not src then
		return nil
	end
	local s = src:Clone()
	for k, v in pairs(props or {}) do
		(s :: any)[k] = v
	end
	GameAudio.adopt(s, "SFX")
	s.Parent = parent or soundFolder or SoundService
	;(j or jan):Add(s)
	s:Play()
	if key then
		loops[key] = s
	end
	return s
end

local function stopLoop(key: string, fade: number?)
	local s = loops[key]
	loops[key] = nil
	if s and s.Parent then
		local tw = tween(s, fade or 0.4, { Volume = 0 })
		tw.Completed:Once(function()
			s:Stop()
		end)
	end
end

local function fadeWorldSounds()
	local saved: { [Sound]: number } = {}
	jan:Add(function()
		for s, v in pairs(saved) do
			if s.Parent then
				s.Volume = v
			end
		end
	end)
	for _, root in ipairs({ workspace, SoundService }) do
		for _, d in ipairs(root:GetDescendants()) do
			if d:IsA("Sound") and d.IsPlaying and d.Volume > 0 and not (soundFolder and d:IsDescendantOf(soundFolder)) then
				saved[d] = d.Volume
				tween(d, 2, { Volume = 0 })
			end
		end
	end
end

---------------------------------------------------------------- HUD + input
local function hideHud()
	local pg = player:FindFirstChildOfClass("PlayerGui")
	local hidden: { ScreenGui } = {}
	local core: { [Enum.CoreGuiType]: boolean } = {}
	for _, ct in ipairs(Enum.CoreGuiType:GetEnumItems()) do
		if ct ~= Enum.CoreGuiType.All then
			core[ct] = StarterGui:GetCoreGuiEnabled(ct)
		end
	end
	jan:Add(function()
		for _, g in ipairs(hidden) do
			if g.Parent then
				g.Enabled = true
			end
		end
		for ct, en in pairs(core) do
			pcall(function()
				StarterGui:SetCoreGuiEnabled(ct, en)
			end)
		end
	end)
	local function hide(g: Instance)
		if active and g:IsA("ScreenGui") and g.Name ~= GUI_NAME and g.Enabled then
			g.Enabled = false
			table.insert(hidden, g)
		end
	end
	pcall(function()
		StarterGui:SetCoreGuiEnabled(Enum.CoreGuiType.All, false)
	end)
	if pg then
		for _, g in ipairs(pg:GetChildren()) do
			hide(g)
		end
		jan:Add(pg.ChildAdded:Connect(function(g)
			task.defer(hide, g)
		end))
	end
end

local function lockInput()
	local c = getControls()
	local promptsEnabled = true
	pcall(function()
		promptsEnabled = ProximityPromptService.Enabled
	end)
	jan:Add(function()
		ContextActionService:UnbindAction(SINK_NAME)
		if c then
			pcall(function()
				c:Enable()
			end)
		end
		pcall(function()
			ProximityPromptService.Enabled = promptsEnabled
		end)
		pcall(function()
			StarterGui:SetCore("ResetButtonCallback", true)
		end)
		local hum, hrp = getHumanoid(), getRoot()
		if hum and hrp then
			hum:MoveTo(hrp.Position)
		end
	end)
	if c then
		pcall(function()
			c:Disable()
		end)
	else
		-- PlayerModule yoxdur: personaj lokal olaraq yerində saxlanılır (client fizikası, server-ə təsir etmir)
		local hrp = getRoot()
		if hrp and not hrp.Anchored then
			hrp.AssemblyLinearVelocity = Vector3.zero
			hrp.Anchored = true
			jan:Add(function()
				if hrp.Parent then
					hrp.Anchored = false
				end
			end)
		end
	end
	local hum = getHumanoid()
	if hum then
		hum:UnequipTools()
	end
	ContextActionService:BindActionAtPriority(SINK_NAME, function()
		return Enum.ContextActionResult.Sink
	end, false, Enum.ContextActionPriority.High.Value + 1000, table.unpack(SINK_KEYS))
	pcall(function()
		ProximityPromptService.Enabled = false
	end)
	pcall(function()
		StarterGui:SetCore("ResetButtonCallback", false)
	end)
end

local function approachEdge()
	local hum, hrp = getHumanoid(), getRoot()
	local injured = Cutscene.GetWaypoint(Cutscene.Paths.InjuredPosition)
	if not hum or not hrp or not injured or hrp.Anchored then
		return -- personaj kilidlidirsə (PlayerModule yoxdur) yerimir
	end
	local c = injured.Position
	local p = hrp.Position
	local flat = V(p.X - c.X, 0, p.Z - c.Z)
	local dist = flat.Magnitude
	if dist > Cutscene.Player.ApproachRadius or dist < 0.1 then
		return
	end
	local hx = tonumber(injured:GetAttribute("EdgeHalfX")) or 35
	local hz = tonumber(injured:GetAttribute("EdgeHalfZ")) or 10
	local scale = math.min(hx / math.max(math.abs(flat.X), 0.001), hz / math.max(math.abs(flat.Z), 0.001))
	if scale >= 1 then
		return
	end
	hum:MoveTo(V(c.X, p.Y, c.Z) + flat * scale)
	jan:Add(task.delay(Cutscene.Player.ApproachTime, function()
		if active and hrp.Parent then
			hum:MoveTo(hrp.Position)
		end
	end))
end

---------------------------------------------------------------- UI
type Gui = { screen: ScreenGui, top: Frame, bottom: Frame, black: Frame, subtitle: TextLabel, flash: Frame, skip: TextButton }

local function buildGui(onSkip: () -> ()): Gui
	local pg = player:WaitForChild("PlayerGui")
	local old = pg:FindFirstChild(GUI_NAME)
	if old then
		old:Destroy()
	end
	local screen = Instance.new("ScreenGui")
	screen.Name = GUI_NAME
	screen.IgnoreGuiInset = true
	screen.ResetOnSpawn = false
	screen.DisplayOrder = 1000
	screen.ZIndexBehavior = Enum.ZIndexBehavior.Sibling

	local blocker = Instance.new("TextButton")
	blocker.Name = "InputBlocker"
	blocker.Size = UDim2.fromScale(1, 1)
	blocker.BackgroundTransparency = 1
	blocker.Text = ""
	blocker.AutoButtonColor = false
	blocker.Modal = true
	blocker.ZIndex = 1
	blocker.Parent = screen

	local function frame(name: string, color: Color3, z: number): Frame
		local f = Instance.new("Frame")
		f.Name = name
		f.BorderSizePixel = 0
		f.BackgroundColor3 = color
		f.ZIndex = z
		f.Parent = screen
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

	local subtitle = Instance.new("TextLabel")
	subtitle.Name = "Subtitle"
	subtitle.AnchorPoint = Vector2.new(0.5, 1)
	subtitle.Position = UDim2.new(0.5, 0, 0.86, 0)
	subtitle.Size = UDim2.new(0.86, 0, 0.08, 0)
	subtitle.BackgroundTransparency = 1
	subtitle.Font = Enum.Font.GothamBlack
	subtitle.TextColor3 = RGB(235, 255, 235)
	subtitle.TextScaled = true
	subtitle.TextWrapped = true
	subtitle.Text = ""
	subtitle.TextTransparency = 1
	subtitle.ZIndex = 8
	subtitle.Parent = screen
	local limit = Instance.new("UITextSizeConstraint")
	limit.MaxTextSize = 34
	limit.MinTextSize = 14
	limit.Parent = subtitle
	local stroke = Instance.new("UIStroke")
	stroke.Color = RGB(5, 40, 15)
	stroke.Thickness = 3
	stroke.Parent = subtitle
	local grad = Instance.new("UIGradient")
	grad.Color = ColorSequence.new({ ColorSequenceKeypoint.new(0, RGB(230, 255, 220)), ColorSequenceKeypoint.new(1, RGB(120, 255, 140)) })
	grad.Rotation = 90
	grad.Parent = subtitle

	local skip = Instance.new("TextButton")
	skip.Name = "Skip"
	skip.AnchorPoint = Vector2.new(1, 1)
	skip.Position = UDim2.new(1, -24, 1, -24)
	skip.Size = UDim2.fromOffset(190, 48)
	skip.BackgroundColor3 = RGB(20, 22, 26)
	skip.BackgroundTransparency = 1
	skip.Font = Enum.Font.GothamBlack
	skip.TextSize = 20
	skip.Text = "TAP TO SKIP  ▶▶"
	skip.TextColor3 = Color3.new(1, 1, 1)
	skip.TextTransparency = 1
	skip.AutoButtonColor = true
	skip.Visible = false
	skip.ZIndex = 20
	skip.Parent = screen
	local corner = Instance.new("UICorner")
	corner.CornerRadius = UDim.new(0, 10)
	corner.Parent = skip
	local skipStroke = Instance.new("UIStroke")
	skipStroke.Color = GREEN
	skipStroke.Thickness = 2
	skipStroke.Transparency = 1
	skipStroke.ApplyStrokeMode = Enum.ApplyStrokeMode.Border
	skipStroke.Parent = skip
	jan:Add(skip.Activated:Connect(onSkip))

	screen.Parent = pg
	jan:Add(screen)

	jan:Add(task.delay(Cutscene.SkipButtonDelay, function()
		if active and skip.Parent then
			skip.Visible = true
			tween(skip, 0.35, { BackgroundTransparency = 0.25, TextTransparency = 0 })
			tween(skipStroke, 0.35, { Transparency = 0 })
		end
	end))

	return { screen = screen, top = top, bottom = bottom, black = black, subtitle = subtitle, flash = flash, skip = skip }
end

local function showLine(gui: Gui, text: string, dur: number)
	local label = gui.subtitle
	label.Text = text
	label.MaxVisibleGraphemes = 0
	label.TextTransparency = 0
	local count = utf8.len(text) or #text
	tween(label, math.min(count * 0.045, dur * 0.6), { MaxVisibleGraphemes = count }, Enum.EasingStyle.Linear)
	jan:Add(task.delay(dur, function()
		if active and label.Parent and label.Text == text then
			tween(label, 0.3, { TextTransparency = 1 })
		end
	end))
end

---------------------------------------------------------------- bitirmə
local lastSkipped = false
local function endCutscene(skipped: boolean)
	if not active then
		return
	end
	active = false
	lastSkipped = skipped
	if score then score:finish() end
	table.clear(loops)
	jan:Cleanup()
end

local function restoreCamera(fov: number)
	local cam = workspace.CurrentCamera
	if not cam then
		return
	end
	cam.CameraType = Enum.CameraType.Custom
	local hum = getHumanoid()
	if hum then
		cam.CameraSubject = hum
	end
	cam.FieldOfView = fov
end

local function postFade(dur: number)
	local g = Instance.new("ScreenGui")
	g.Name = "BrolyRagePostFade"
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

---------------------------------------------------------------- CUTSCENE
local function startCutscene(data: { startAt: number, duration: number?, boss: Model? })
	if active then
		endCutscene(true)
	end
	if typeof(data) ~= "table" or type(data.startAt) ~= "number" then
		return
	end
	if Cutscene.ServerNow() - data.startAt > Cutscene.LateJoinLimit then
		return -- gec qoşuldu: yalnız Phase 2-ni gözləyir
	end
	local injured = Cutscene.GetWaypoint(Cutscene.Paths.InjuredPosition)
	if not injured then
		warnf("Workspace.Cutscenes.BrolyRage.BrolyInjuredPosition is missing")
		return
	end

	active = true
	startAt = data.startAt
	themeJan:Cleanup()
	local duration = data.duration or Cutscene.Duration
	local camera = workspace.CurrentCamera
	local savedFov = camera.FieldOfView

	-- bərpa funksiyaları birinci (janitor tərsinə təmizləyir -> bunlar ən sonda işləyir)
	jan:Add(function()
		restoreCamera(savedFov)
		if lastSkipped then
			postFade(0.4)
		end
		Cutscene.Playing = false
		-- kosmik səma Phase 2 döyüşü öz səmasını açana qədər bir az saxlanılır
		task.delay(3, function()
			if not active then
				Cutscene.SetCosmic("cutscene", false)
			end
		end)
	end)
	Cutscene.Playing = true
	hideHud()
	lockInput()

	local folder = Instance.new("Folder")
	folder.Name = "BrolyRageCutscene"
	folder.Parent = workspace
	jan:Add(folder)
	soundFolder = folder

	local gui = buildGui(function()
		remote:FireServer("Skip") -- server: yalnız bu oyunçu Phase 2-yə keçir
		endCutscene(true)
	end)

	------------------------------------------------ yer / oxlar
	local floorY = tonumber(injured:GetAttribute("FloorY")) or (injured.Position.Y - 1)
	local groundY = tonumber(injured:GetAttribute("GroundY")) or injured.Position.Y
	local crackOrigin = CFrame.new(injured.Position.X, floorY, injured.Position.Z) * injured.CFrame.Rotation
	local function W(x: number, y: number, z: number): Vector3
		return (crackOrigin * CFrame.new(x, y, z)).Position
	end
	local p2 = Cutscene.GetWaypoint(Cutscene.Paths.Phase2Position)
	local p2Pos = p2 and V(p2.Position.X, tonumber(p2:GetAttribute("GroundY")) or (p2.Position.Y - 0.5), p2.Position.Z) or crackOrigin.Position
	local stareRot: CFrame? = nil

	------------------------------------------------ Broly rig (Legendary intro ilə eyni model)
	local rig = Rig.new(folder, crackOrigin, { name = "BrolyRageRig" })
	rig:SetPose(LYING)
	rig:SetState({ s = 1, b = 1, hair = 0, eyeOpen = 0.3, eyeGlow = 0, mouth = 0, aura = 0 })
	rig:Update()
	jan:Add(function()
		pcall(function()
			rig:Destroy()
		end)
	end)
	local skull = rig.model:FindFirstChild("Skull")
	local eyeLight: PointLight? = nil
	if skull then
		eyeLight = Instance.new("PointLight")
		eyeLight.Color = EYE_COLOR
		eyeLight.Range = 9
		eyeLight.Brightness = 0
		eyeLight.Shadows = false
		eyeLight.Parent = skull
	end

	-- server Broly cutscene müddətində lokal gizlənir
	local hidden = {}
	local serverBoss = (typeof(data.boss) == "Instance" and data.boss:IsA("Model")) and data.boss or Cutscene.GetBroly()
	if serverBoss then
		for _, d in ipairs(serverBoss:GetDescendants()) do
			if d:IsA("BasePart") then
				hidden[d] = d.LocalTransparencyModifier
				d.LocalTransparencyModifier = 1
			elseif d:IsA("ParticleEmitter") or d:IsA("Light") or d:IsA("Beam") then
				hidden[d] = d.Enabled
				d.Enabled = false
			elseif d:IsA("BillboardGui") then
				hidden[d] = d.Enabled
				d.Enabled = false
			end
		end
	end
	jan:Add(function()
		for inst, v in pairs(hidden) do
			if inst.Parent then
				if inst:IsA("BasePart") then
					inst.LocalTransparencyModifier = v
				else
					(inst :: any).Enabled = v
				end
			end
		end
	end)

	------------------------------------------------ işıq effektləri (lokal)
	local cc = Instance.new("ColorCorrectionEffect")
	cc.Name = "BrolyRageCC"
	cc.Parent = Lighting
	jan:Add(cc)
	local bloom = Instance.new("BloomEffect")
	bloom.Name = "BrolyRageBloom"
	bloom.Size = 32
	bloom.Parent = Lighting
	jan:Add(bloom)
	local dof = Instance.new("DepthOfFieldEffect")
	dof.Name = "BrolyRageDOF"
	dof.FarIntensity = 0.35
	dof.NearIntensity = 0.3
	dof.Parent = Lighting
	jan:Add(dof)

	------------------------------------------------ effekt köməkçiləri
	local shakes = {} -- { t0, amp, dur }
	local flashes = {} -- { t0, amp, dur, color }
	local function shake(t0: number, amp: number, dur: number) table.insert(shakes, { t0, amp, dur }) end
	local function flash(t0: number, amp: number, dur: number, color: Color3?) table.insert(flashes, { t0, amp, dur, color or Color3.new(1, 1, 1) }) end

	local function anchoredPart(name: string, size: Vector3, cf: CFrame, color: Color3, material: Enum.Material?, props): Part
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

	-- çatın ətrafında yerdən çıxan toz halqası
	local ringBase = anchoredPart("DustRing", V(1, 1, 1), CFrame.new(injured.Position.X, groundY + 0.6, injured.Position.Z), Color3.new(), nil, { Transparency = 1 })
	local ringEmitters = {}
	for i = 0, 15 do
		local a = i / 16 * math.pi * 2
		local att = Instance.new("Attachment")
		local p = V(math.cos(a) * 4, 0, math.sin(a) * 4)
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

	-- bədəndən qalxan toz
	local bodyDustPart = anchoredPart("BodyDust", V(4, 1, 4), crackOrigin, Color3.new(), nil, { Transparency = 1 })
	local bodyDust = dustEmitter(bodyDustPart)
	bodyDust.Speed = NumberRange.new(3, 8)
	bodyDust.SpreadAngle = Vector2.new(70, 70)
	bodyDust.EmissionDirection = Enum.NormalId.Top
	bodyDust.Lifetime = NumberRange.new(1.5, 2.6)
	bodyDust.Rate = 3
	local function dustAt(pos: Vector3, n: number)
		local p = anchoredPart("DustPuff", V(3, 1, 3), CFrame.new(pos), Color3.new(), nil, { Transparency = 1 })
		local e = dustEmitter(p)
		e.Speed = NumberRange.new(6, 14)
		e.SpreadAngle = Vector2.new(80, 80)
		e.EmissionDirection = Enum.NormalId.Top
		e:Emit(n)
		Debris:AddItem(p, 4)
	end

	-- havada üzən toz zərrələri (7+)
	local motesPart = anchoredPart("Motes", V(70, 16, 50), CFrame.new(injured.Position.X, groundY + 7, injured.Position.Z), Color3.new(), nil, { Transparency = 1 })
	local motes = Instance.new("ParticleEmitter")
	motes.Texture = TEX_SPARK
	motes.Shape = Enum.ParticleEmitterShape.Box
	motes.ShapeStyle = Enum.ParticleEmitterShapeStyle.Volume
	motes.Color = ColorSequence.new(RGB(215, 195, 165))
	motes.Size = NumberSequence.new(0.14, 0.05)
	motes.Transparency = NumberSequence.new({ NumberSequenceKeypoint.new(0, 1), NumberSequenceKeypoint.new(0.2, 0.3), NumberSequenceKeypoint.new(1, 1) })
	motes.Lifetime = NumberRange.new(4, 7)
	motes.Speed = NumberRange.new(0.1, 0.5)
	motes.SpreadAngle = Vector2.new(180, 180)
	motes.Rate = 0
	motes.Parent = motesPart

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
			p.CFrame = CFrame.new(injured.Position.X + math.cos(a) * 4, groundY + 0.8, injured.Position.Z + math.sin(a) * 4)
			p.CanCollide = true
			p.CanQuery = false
			p.Parent = folder
			p.AssemblyLinearVelocity = V(math.cos(a), 0, math.sin(a)) * speed * (0.6 + math.random() * 0.6) + V(0, 18 + math.random() * 18, 0)
			p.AssemblyAngularVelocity = V(math.random(), math.random(), math.random()) * 20
			Debris:AddItem(p, 5)
		end
	end

	-- ki şok dalğası: neon halqa + ForceField günbəz
	local waves = {}
	local function shockwave(t0: number, maxD: number, dur: number)
		local base = CFrame.new(injured.Position.X, groundY + 0.4, injured.Position.Z)
		local ring = anchoredPart("ShockRing", V(0.5, 6, 6), base * AXIS_Y, GREEN, Enum.Material.Neon, { Shape = Enum.PartType.Cylinder })
		local dome = anchoredPart("ShockDome", V(4, 4, 4), base * CFrame.new(0, 2, 0), GREEN, Enum.Material.ForceField, { Shape = Enum.PartType.Ball })
		table.insert(waves, { t0 = t0, maxD = maxD, dur = dur, ring = ring, dome = dome })
	end

	-- yaşıl enerji çatları (çatın döşəməsində + yerdə)
	local cracks = {}
	local function makeCracks()
		for c = 1, 16 do
			local onFloor = c <= 6
			local a = c / 16 * math.pi * 2 + (math.random() - 0.5) * 0.4
			local r0 = onFloor and 1.5 or 9
			local y = onFloor and (floorY + 0.12) or (groundY + 0.24)
			local px, pz = injured.Position.X + math.cos(a) * r0, injured.Position.Z + math.sin(a) * r0 * (onFloor and 0.5 or 1)
			for k = 1, 5 do
				a += (math.random() - 0.5) * 0.9
				local len = 2.5 + math.random() * 2.5
				local nx, nz = px + math.cos(a) * len, pz + math.sin(a) * len
				local mid = V((px + nx) / 2, y, (pz + nz) / 2)
				local w = 0.42 - k * 0.05
				local p = anchoredPart("Crack", V(w, 0.08, len), CFrame.lookAt(mid, V(nx, y, nz)), GREEN, Enum.Material.Neon, { Transparency = 1 })
				table.insert(cracks, { part = p, appear = 3.2 + k * 0.6 + c * 0.04, phase = math.random() * 6 })
				px, pz = nx, nz
			end
		end
	end

	-- havaya qalxan qayalar (19+), transformasiyada daha yuxarı, səma qırılanda uçur
	local rocks = {}
	local function makeRocks()
		for i = 1, 24 do
			local a = math.random() * math.pi * 2
			local r = 6 + math.random() * 18
			local s = 0.8 + math.random() * 2.4
			local x, z = injured.Position.X + math.cos(a) * r, injured.Position.Z + math.sin(a) * r
			local p = anchoredPart("FloatRock", V(s, s * 0.75, s * 1.1), CFrame.new(x, groundY + s * 0.3, z),
				RGB(80, 68, 58):Lerp(RGB(42, 36, 32), math.random()), Enum.Material.Rock, { CastShadow = true })
			table.insert(rocks, {
				part = p, x = x, z = z, y0 = groundY + s * 0.3, dx = math.cos(a), dz = math.sin(a),
				start = 19.2 + i * 0.1, rise = 2 + math.random() * 5, rise2 = 6 + math.random() * 12,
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
			p.AssemblyLinearVelocity = V(r.dx, 0, r.dz) * (45 + math.random() * 35) + V(0, 20 + math.random() * 20, 0)
			p.AssemblyAngularVelocity = V(math.random(), math.random(), math.random()) * 15
			Debris:AddItem(p, 6)
		end
	end

	-- şimşək zolaqları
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
		if t - lastBoltSound > 0.5 then
			lastBoltSound = t
			playSound(Cutscene.Sounds.PowerUp, { Volume = 0.15, PlaybackSpeed = 2.2 })
		end
	end

	-- səmada çatlar (38+)
	local skyCracks = {}
	local function makeSkyCracks()
		local center = V(injured.Position.X, groundY + Cutscene.Cosmic.RiftHeight - 25, injured.Position.Z)
		for i = 1, 16 do
			local a = (i / 16) * math.pi * 2 + (math.random() - 0.5) * 0.3
			local len = 60 + math.random() * 90
			local dir = V(math.cos(a), (math.random() - 0.5) * 0.3, math.sin(a)).Unit
			local p = anchoredPart("SkyCrack", V(1.4, 1.4, 0.1), CFrame.lookAt(center, center + dir), RGB(225, 255, 232), Enum.Material.Neon)
			table.insert(skyCracks, { part = p, center = center, dir = dir, len = len, delay = math.random() * 0.25 })
		end
	end

	------------------------------------------------ 29-39: ki günbəzi, mavi şüa, göz zolağı, yaşıl sütun, xaç partlayışı
	local CYAN = RGB(110, 230, 255)
	local center = V(injured.Position.X, groundY, injured.Position.Z)
	local DOME_R = 15

	-- ki günbəzi (yarısı yerin altında qalır -> yarımkürə)
	local domeShell = anchoredPart("KiDome", V(1, 1, 1), CFrame.new(center), GREEN, Enum.Material.ForceField, { Shape = Enum.PartType.Ball, Transparency = 1 })
	local domeGlow = anchoredPart("KiDomeGlow", V(1, 1, 1), CFrame.new(center), RGB(60, 255, 120), Enum.Material.Neon, { Shape = Enum.PartType.Ball, Transparency = 1 })
	local domeLight = Instance.new("PointLight")
	domeLight.Color = GREEN
	domeLight.Range = 60
	domeLight.Brightness = 0
	domeLight.Shadows = false
	domeLight.Parent = domeGlow
	local function domeRadius(t: number): number
		return DOME_R * EASE.snap(seg(t, 29.3, 29.8)) * (1 - smooth(seg(t, 32.7, 33.3)))
	end

	-- oyunçunun mavi ki şüası günbəzə dəyir (30.0-31.3)
	local beamOuter = anchoredPart("KiBeam", V(1, 1, 1), CFrame.new(center), CYAN, Enum.Material.Neon, { Shape = Enum.PartType.Cylinder, Transparency = 1 })
	local beamCore = anchoredPart("KiBeamCore", V(1, 1, 1), CFrame.new(center), RGB(235, 255, 255), Enum.Material.Neon, { Shape = Enum.PartType.Cylinder, Transparency = 1 })
	local impactPart = anchoredPart("KiImpact", V(1, 1, 1), CFrame.new(center), CYAN, nil, { Transparency = 1 })
	local impactLight = Instance.new("PointLight")
	impactLight.Color = CYAN
	impactLight.Range = 30
	impactLight.Brightness = 0
	impactLight.Shadows = false
	impactLight.Parent = impactPart
	local impactSparks = Instance.new("ParticleEmitter")
	impactSparks.Texture = TEX_SPARK
	impactSparks.Color = ColorSequence.new(RGB(230, 255, 255), CYAN)
	impactSparks.LightEmission = 1
	impactSparks.Size = NumberSequence.new(0.8, 0)
	impactSparks.Lifetime = NumberRange.new(0.2, 0.45)
	impactSparks.Speed = NumberRange.new(20, 40)
	impactSparks.SpreadAngle = Vector2.new(70, 70)
	impactSparks.Rate = 0
	impactSparks.Parent = impactPart
	local function arc(p0: Vector3, dir: Vector3, color: Color3, scale: number)
		for _ = 1, 6 do
			dir = (dir + V(math.random() - 0.5, math.random() - 0.5, math.random() - 0.5) * 1.2).Unit
			local len = (1.5 + math.random() * 2) * scale
			local p1 = p0 + dir * len
			local piece = anchoredPart("Arc", V(0.18, 0.18, len), CFrame.lookAt((p0 + p1) / 2, p1), color, Enum.Material.Neon)
			Debris:AddItem(piece, 0.06 + math.random() * 0.06)
			p0 = p1
		end
	end

	-- aura içində qırmızı göz zolağı (31.2-33.2)
	local streak = anchoredPart("EyeStreak", V(1, 0.1, 0.05), CFrame.new(center), RGB(200, 255, 210), Enum.Material.Neon, { Transparency = 1 })
	local streakSoft = anchoredPart("EyeStreakSoft", V(1, 0.3, 0.05), CFrame.new(center), EYE_COLOR, Enum.Material.Neon, { Transparency = 1 })

	-- yaşıl ki sütunu (33-38)
	local PILLAR_H = 520
	local pillar = anchoredPart("KiPillar", V(PILLAR_H, 1, 1), CFrame.new(center + V(0, PILLAR_H / 2, 0)) * AXIS_Y, RGB(70, 255, 120), Enum.Material.Neon, { Shape = Enum.PartType.Cylinder, Transparency = 1 })
	local pillarCore = anchoredPart("KiPillarCore", V(PILLAR_H, 1, 1), CFrame.new(center + V(0, PILLAR_H / 2, 0)) * AXIS_Y, RGB(210, 255, 220), Enum.Material.Neon, { Shape = Enum.PartType.Cylinder, Transparency = 1 })
	local pillarBase = anchoredPart("KiPillarBase", V(16, 1, 16), CFrame.new(center + V(0, 0.5, 0)), GREEN, nil, { Transparency = 1 })
	local pillarLight = Instance.new("PointLight")
	pillarLight.Color = GREEN
	pillarLight.Range = 60
	pillarLight.Brightness = 0
	pillarLight.Shadows = false
	pillarLight.Parent = pillarBase
	local specks = Instance.new("ParticleEmitter")
	specks.Texture = TEX_SPARK
	specks.Color = ColorSequence.new(RGB(170, 255, 170), GREEN)
	specks.LightEmission = 1
	specks.Size = NumberSequence.new(0.6, 0.2)
	specks.Lifetime = NumberRange.new(2, 3.5)
	specks.Speed = NumberRange.new(14, 30)
	specks.EmissionDirection = Enum.NormalId.Top
	specks.Shape = Enum.ParticleEmitterShape.Box
	specks.ShapeStyle = Enum.ParticleEmitterShapeStyle.Volume
	specks.SpreadAngle = Vector2.new(10, 10)
	specks.Rate = 0
	specks.Parent = pillarBase
	local haze = Instance.new("ParticleEmitter")
	haze.Texture = TEX_SMOKE
	haze.Color = ColorSequence.new(RGB(90, 255, 140), RGB(40, 200, 110))
	haze.LightEmission = 0.6
	haze.Size = NumberSequence.new(14, 26)
	haze.Transparency = NumberSequence.new({ NumberSequenceKeypoint.new(0, 1), NumberSequenceKeypoint.new(0.4, 0.75), NumberSequenceKeypoint.new(1, 1) })
	haze.Lifetime = NumberRange.new(1.5, 2.5)
	haze.Speed = NumberRange.new(6, 12)
	haze.EmissionDirection = Enum.NormalId.Top
	haze.Shape = Enum.ParticleEmitterShape.Box
	haze.ShapeStyle = Enum.ParticleEmitterShapeStyle.Volume
	haze.Rate = 0
	haze.Parent = pillarBase
	local function pillarWidth(t: number): number
		return 24 * EASE.snap(seg(t, 33.0, 33.5)) * (1 + 0.04 * math.sin(t * 13)) * (1 - smooth(seg(t, 37.9, 38.3)))
	end

	-- xaç partlayışı + halqalar (38.0-39.4), kameraya baxır
	local crossH = anchoredPart("CrossH", V(1, 1, 1), CFrame.new(center), RGB(120, 255, 60), Enum.Material.Neon, { Transparency = 1 })
	local crossV = anchoredPart("CrossV", V(1, 1, 1), CFrame.new(center), RGB(120, 255, 60), Enum.Material.Neon, { Transparency = 1 })
	local crossCore = anchoredPart("CrossCore", V(1, 1, 1), CFrame.new(center), RGB(220, 255, 200), Enum.Material.Neon, { Shape = Enum.PartType.Ball, Transparency = 1 })
	local RING_SEGS = 40
	local rings = {}
	for r = 1, 2 do
		local segs = {}
		for i = 1, RING_SEGS do
			segs[i] = anchoredPart("CrossRing", V(1, 1, 1), CFrame.new(center), RGB(60, 255, 70), Enum.Material.Neon, { Transparency = 1 })
		end
		rings[r] = { segs = segs, r0 = r == 1 and 8 or 26, r1 = r == 1 and 55 or 150, w = r == 1 and 2.2 or 3.2 }
	end
	local crossPlane: CFrame? = nil

	------------------------------------------------ CUE-lar (bir dəfəlik hadisələr, server vaxtına bağlı)
	fadeWorldSounds()
	score = GameAudio.scene("BrolyRage")
	at(4, "score tension", function() score:music("tension", { fade = 3, mult = 0.8 }) end)
	at(27.5, "score out", function() score:quiet(1.5) end)
	at(30.5, "score rage", function() score:music("broly2", { sync = os.clock() + 5, fade = 3 }) end) -- zirvə 35.5 partlayışında
	playSound(Cutscene.Sounds.BrolyLowBreathing, { Looped = true, Volume = 0.8 }, "breath")
	playSound(Cutscene.Sounds.GroundCrack, { Volume = 0.25, PlaybackSpeed = 0.5 })
	makeCracks()

	at(3, "crack widen", function()
		playSound(Cutscene.Sounds.GroundCrack, { Volume = 0.9 })
		playSound(Cutscene.OptionalSounds.DarkAmbient, { Looped = true, Volume = 0.4 }, "ambient")
		shake(3, 0.35, 1.2)
		for i = 1, 8 do
			local x = (i - 4.5) * 7
			dustAt(W(x * 0.25, 0, x), 10)
		end
	end)
	at(7, "approach", function()
		approachEdge()
		playSound(Cutscene.OptionalSounds.Heartbeat, { Looped = true, Volume = 0.7 }, "heart")
		motes.Rate = 35
	end)
	at(12.4, "growl", function()
		stopLoop("heart", 1.2)
		playSound(Cutscene.Sounds.RageGrowl, { Volume = 0.5, PlaybackSpeed = 0.85 })
	end)
	at(13, "low powerup", function()
		playSound(Cutscene.Sounds.PowerUp, { Volume = 0.35, PlaybackSpeed = 0.6 })
	end)
	at(19, "rocks", function()
		makeRocks()
		playSound(Cutscene.Sounds.GroundCrack, { Volume = 0.7, PlaybackSpeed = 1.2 })
		shake(19, 0.35, 0.8)
	end)
	for _, pt in ipairs({ 19.5, 21.5, 23.2 }) do
		at(pt, "pulse", function()
			playSound(Cutscene.Sounds.PowerUp, { Volume = 0.35, PlaybackSpeed = 0.9 })
			shake(pt, 0.25, 0.5)
			flash(pt, 0.1, 0.4, GREEN)
			burstDust(4)
		end)
	end
	at(24, "static", function()
		playSound(Cutscene.Sounds.PowerUp, { Volume = 0.22, PlaybackSpeed = 1.5, Looped = true }, "static")
	end)
	at(25.4, "elbow", function() bodyDust:Emit(25); shake(25.4, 0.3, 0.5) end)
	at(27.0, "kneel", function() bodyDust:Emit(35); shake(27.0, 0.35, 0.6) end)
	at(28.2, "slip", function() bodyDust:Emit(20); shake(28.2, 0.25, 0.4) end)
	at(29.3, "roar", function() -- NƏRƏ
		stopLoop("breath", 0.3)
		stopLoop("static", 0.2)
		playSound(Cutscene.Sounds.RageGrowl, { Volume = 1, PlaybackSpeed = 0.95 })
		shake(29.3, 1.0, 1.6)
		flash(29.3, 0.3, 0.5, GREEN)
		shockwave(29.3, 90, 1.2)
		burstDust(25)
		pebbles(12, 30)
		-- günbəzin zərbəsi oyunçunu geri itələyir (teleport yox, lokal fizika)
		local hrp = getRoot()
		if hrp then
			local d = hrp.Position - center
			d = V(d.X, 0, d.Z)
			if d.Magnitude < DOME_R + 25 then
				d = d.Magnitude > 0.1 and d.Unit or -crackOrigin.LookVector
				hrp.AssemblyLinearVelocity = d * 75 + V(0, 24, 0)
			end
		end
	end)
	at(29.7, "bass", function()
		playSound(Cutscene.Sounds.FinalBassHit, { Volume = 0.6 })
	end)
	at(30.0, "ki beam", function()
		playSound(Cutscene.Sounds.PowerUp, { Volume = 0.6, PlaybackSpeed = 1.7 })
		playSound(Cutscene.Sounds.GroundCrack, { Volume = 0.45, PlaybackSpeed = 2.2 })
		shake(30.0, 0.3, 1.3)
	end)
	at(33, "pillar", function()
		playSound(Cutscene.Sounds.PowerUp, { Volume = 0.8, PlaybackSpeed = 0.9 })
		playSound(Cutscene.Sounds.GroundCrack, { Volume = 0.9, PlaybackSpeed = 0.7 })
		shake(33, 0.7, 1.4)
		flash(33, 0.35, 0.6, GREEN)
		specks.Rate = 60
		burstDust(30)
	end)
	at(36, "haze", function()
		haze.Rate = 25
	end)
	at(37.9, "pillar off", function()
		specks.Rate = 0
		haze.Rate = 0
	end)
	at(35.5, "explosion", function() -- transformasiya partlayışı + zireh qopur
		playSound(Cutscene.Sounds.TransformScream, { Volume = 1 })
		playSound(Cutscene.Sounds.GroundCrack, { Volume = 1, PlaybackSpeed = 0.8 })
		playSound(Cutscene.Sounds.FinalBassHit, { Volume = 0.8, PlaybackSpeed = 0.9 })
		for _, p in ipairs(rig:BreakArmor()) do Debris:AddItem(p, 6) end
		shake(35.5, 1.1, 1.8)
		flash(35.5, 0.85, 0.9)
		shockwave(35.5, 220, 1.6)
		burstDust(40)
		rig.sparks:Emit(150)
		pebbles(20, 45)
	end)
	at(38, "sky break", function()
		makeSkyCracks()
		flash(38.0, 0.6, 0.35)
		playSound(Cutscene.Sounds.CosmicBreak, { Volume = 1 })
		if not playSound(Cutscene.OptionalSounds.GlassBreak, { Volume = 0.8 }) then
			playSound(Cutscene.Sounds.GroundCrack, { Volume = 0.6, PlaybackSpeed = 1.8 })
		end
		shake(38, 0.9, 1.6)
	end)
	at(38.2, "blast", function()
		blastRocks()
		shockwave(38.2, 260, 1.8)
		pebbles(14, 40)
	end)
	at(38.45, "sky flash", function()
		flash(38.45, 0.9, 1.4)
	end)
	at(Cutscene.Cosmic.ApplyAt, "cosmic sky", function()
		Cutscene.SetCosmic("cutscene", true, Cutscene.CosmicCenter())
	end)
	at(38.8, "cosmic ambience", function()
		playSound(Cutscene.OptionalSounds.CosmicAmbience, { Looped = true, Volume = 0.5 }, "cosmic")
		stopLoop("ambient", 1)
	end)
	at(42.4, "levitate", function()
		playSound(Cutscene.Sounds.PowerUp, { Volume = 0.4, PlaybackSpeed = 0.4, Looped = true }, "drone")
		playSound(Cutscene.Sounds.BrolyLowBreathing, { Volume = 0.6, PlaybackSpeed = 0.8, Looped = true }, "breath")
		burstDust(20)
		dustAt(W(0, 1, 0), 30)
	end)
	at(46, "music cut", function()
		score:quiet(0.25)
		for _, key in ipairs({ "drone", "breath", "cosmic", "ambient", "heart", "static" }) do
			stopLoop(key, 0.25)
		end
		local hrp = getRoot()
		local dir = hrp and (hrp.Position - crackOrigin.Position) or crackOrigin.LookVector
		dir = V(dir.X, 0, dir.Z)
		stareRot = dir.Magnitude > 0.1 and CFrame.lookAt(ZERO, dir.Unit) or crackOrigin.Rotation
	end)
	at(46.35, "final bass", function()
		playSound(Cutscene.Sounds.FinalBassHit, { Volume = 1 })
		shake(46.35, 0.6, 0.8)
	end)
	at(48.2, "land", function()
		motes.Rate = 0
	end)
	at(49.75, "landing", function()
		dustAt(p2Pos + V(0, 0.5, 0), 30)
		shake(49.75, 0.4, 0.5)
	end)
	for _, line in ipairs(Cutscene.Dialogue) do
		at(line.t, "line", function()
			showLine(gui, line.text, line.dur)
		end)
	end
	at(duration - 0.15, "end", function()
		endCutscene(false)
	end)

	------------------------------------------------ KAMERA (Cam1..Cam12, TweenService alpha)
	local camCF = camera.CFrame
	local camFov = camera.FieldOfView
	local current: { shot: any, driver: NumberValue, fromCF: CFrame }? = nil

	local function trackPoint(kind: string?): Vector3?
		if kind == "Head" then return rig:HeadCenter() end
		if kind == "Eyes" then return rig:EyePoint() end
		if kind == "Chest" then return rig:ChestPoint() end
		return nil
	end
	-- kamera heç vaxt yarığın döşəməsindən aşağı düşmür (Broly uzananda Track nöqtəsi kameranı yerin altına çəkirdi)
	local MIN_CAM_Y = floorY + 0.9
	local function aboveFloor(pos: Vector3): Vector3
		return pos.Y < MIN_CAM_Y and V(pos.X, MIN_CAM_Y, pos.Z) or pos
	end
	-- Cam part -> canlı son CFrame + fokus nöqtəsi. shot.face = üzün önündə, rig vahidi ilə məsafə (Broly böyüdükcə uzaqlaşır)
	local function shotEnd(part: BasePart, shot: any?): (CFrame, Vector3)
		local kind = part:GetAttribute("Track")
		local fd = tonumber(part:GetAttribute("FocusDistance")) or 20
		if shot and shot.face then
			kind, fd = "Face", shot.face * rig.s
		end
		if kind == "Face" then
			local eye = rig:EyePoint()
			local head = rig:BoneCFrame("Head")
			local pos = eye + head.LookVector * fd + V(0, 0.3 * rig.s, 0)
			return CFrame.lookAt(pos, eye), eye
		end
		local live = trackPoint(kind)
		local from = part:GetAttribute("TrackFrom")
		if live and typeof(from) == "Vector3" then
			return CFrame.lookAt(aboveFloor(part.Position + (live - from)), live), live
		end
		return part.CFrame, part.Position + part.CFrame.LookVector * fd
	end
	local function playerView(): CFrame?
		local hrp = getRoot()
		if not hrp then return nil end
		local head = hrp.Position + V(0, 1.5, 0)
		local look = hrp.CFrame.LookVector
		return CFrame.lookAt(head - look * 12 + V(0, 3.5, 0), head + look * 2)
	end
	local function shotCF(shot, part: BasePart, alpha: number, fromCF: CFrame): (CFrame, number, Vector3)
		local e = Cutscene.Ease(alpha, shot.ease, shot.dir)
		local endCF, focus = shotEnd(part, shot)
		local cf: CFrame
		local style = shot.style
		if style == "Dolly" then
			cf = (endCF * CFrame.new(0, shot.rise or 0, shot.back or 0)):Lerp(endCF, e)
		elseif style == "Pan" then
			cf = (endCF * CFrame.Angles(math.rad(shot.pitch or 0), 0, 0)):Lerp(endCF, e)
		elseif style == "Orbit" then
			local k = 1 - e
			local r = CFrame.Angles(0, math.rad(shot.deg or 0) * k, 0) * (endCF.Position - focus)
			local flat = V(r.X, 0, r.Z)
			local out = flat.Magnitude > 0.01 and flat.Unit or ZERO
			cf = CFrame.lookAt(focus + r + out * (shot.pull or 0) * k + V(0, (shot.rise or 0) * k, 0), focus)
		elseif style == "BehindPlayer" then
			local hrp = getRoot()
			local target = shot.lookY and (center + V(0, shot.lookY, 0)) or rig:ChestPoint()
			focus = target
			if hrp and (hrp.Position - crackOrigin.Position).Magnitude <= Cutscene.Player.ApproachRadius then
				local d = V(target.X - hrp.Position.X, 0, target.Z - hrp.Position.Z)
				local dir = d.Magnitude > 0.1 and d.Unit or V(1, 0, 0)
				cf = CFrame.lookAt(hrp.Position - dir * ((shot.back or 6) + 4) + V(0, 4.5 + (shot.rise or 0), 0), target)
			else
				local fb = shot.fallback and Cutscene.GetWaypoint(shot.fallback) or part
				local fbCF
				fbCF, focus = shotEnd(fb)
				cf = (fbCF * CFrame.new(0, 0, 6)):Lerp(fbCF, e)
			end
		elseif style == "TopDown" then
			-- Broly-nin başı üstündən aşağı baxış (qolları açıq, kameraya doğru qalxır)
			local head = rig:HeadCenter()
			local h = (shot.height or 28) + ((shot.toHeight or 15) - (shot.height or 28)) * e
			local fwd = rig:BoneCFrame("Pelvis").LookVector
			cf = CFrame.lookAt(head + V(0, h, 0) - fwd * 0.5, head, fwd)
			focus = head
		elseif style == "Front" then
			-- öndən geniş plan (xaç partlayışı)
			local chest = rig:ChestPoint()
			local fwd = rig:BoneCFrame("Pelvis").LookVector
			fwd = V(fwd.X, 0, fwd.Z).Unit
			local d = (shot.dist or 70) * (1 + 0.15 * e)
			cf = CFrame.lookAt(chest + fwd * d + V(0, 4, 0), chest)
			focus = chest
		else -- ReturnToPlayer
			local target = playerView() or endCF
			if e < 0.45 then
				cf = fromCF:Lerp(endCF, Cutscene.Ease(e / 0.45, "Sine", "InOut"))
			else
				cf = endCF:Lerp(target, Cutscene.Ease((e - 0.45) / 0.55, "Sine", "InOut"))
				focus = target.Position + target.LookVector * 14
			end
		end
		if shot.blend and shot.blend > 0 then
			cf = fromCF:Lerp(cf, Cutscene.Ease(clamp01(alpha * shot.dur / shot.blend), "Sine", "InOut"))
		end
		local fov0 = shot.fov and shot.fov[1] or 60
		local fov1 = shot.fov and shot.fov[2] or fov0
		return cf, fov0 + (fov1 - fov0) * e, focus
	end
	for _, shot in ipairs(Cutscene.Shots) do
		at(shot.t, "shot " .. shot.cam, function()
			local driver = Instance.new("NumberValue")
			jan:Add(driver)
			current = { shot = shot, driver = driver, fromCF = camCF }
			tween(driver, shot.dur, { Value = 1 }, Enum.EasingStyle.Linear, Enum.EasingDirection.InOut)
		end)
	end

	------------------------------------------------ kamera toqquşması: Broly-nin bədəninə / divara / yerə girməsin
	local rigOverlap = OverlapParams.new()
	rigOverlap.FilterType = Enum.RaycastFilterType.Include
	local envRay = RaycastParams.new()
	envRay.FilterType = Enum.RaycastFilterType.Exclude
	envRay.IgnoreWater = true
	local CAM_RADIUS = 0.5
	local MIN_KEEP = 0.6 -- maneə kameranı fokusa bundan (məsafənin payı) yaxın çəkirsə, kadr olduğu kimi qalır (Broly-nin içinə girməsin)
	local camPush = ZERO -- toqquşma düzəlişi: kadr daxilində yumşaq dəyişir (sıçrayış olmasın), kəsikdə dərhal
	local pushShot: any = nil
	local function insideRig(pos: Vector3): boolean
		rigOverlap.FilterDescendantsInstances = { rig.model }
		for _, p in ipairs(workspace:GetPartBoundsInRadius(pos, CAM_RADIUS, rigOverlap)) do
			if p.Transparency < 0.5 and p.Material ~= Enum.Material.ForceField then
				return true
			end
		end
		return false
	end
	local function solveCamera(cf: CFrame, focus: Vector3): CFrame
		local pos = cf.Position
		-- 1) Broly-nin içindədirsə fokusdan geri çəkilir
		if rig.model and insideRig(pos) then
			local away = pos - focus
			local dir = away.Magnitude > 0.05 and away.Unit or -cf.LookVector
			for _ = 1, 40 do
				pos += dir * 0.6 * math.max(rig.s, 1)
				if not insideRig(pos) then break end
			end
		end
		-- 2) mühit: fokusdan kameraya ray; bərk obyektə dəyirsə kamera onun önündə qalır
		local excl = { folder }
		for _, pl in ipairs(Players:GetPlayers()) do
			if pl.Character then table.insert(excl, pl.Character) end
		end
		for _, n in ipairs({ "BrolyCosmicSpace", "BrolyCosmicRift", "Bosses" }) do
			local m = workspace:FindFirstChild(n)
			if m then table.insert(excl, m) end
		end
		local to = pos - focus
		if to.Magnitude > 0.1 then
			for _ = 1, 6 do
				envRay.FilterDescendantsInstances = excl
				local hit = workspace:Raycast(focus, to, envRay)
				if not hit then break end
				local inst = hit.Instance
				if inst:IsA("BasePart") and (inst.Transparency >= 0.6 or not inst.CanCollide) and inst ~= workspace.Terrain then
					table.insert(excl, inst) -- şəffaf / keçilən hissələr nəzərə alınmır
				else
					local near = hit.Position - to.Unit * 1.2 + hit.Normal * 0.4
					if (near - focus).Magnitude >= to.Magnitude * MIN_KEEP then pos = near end
					break
				end
			end
		end
		if pos == cf.Position then
			return cf
		end
		return CFrame.new(pos) * cf.Rotation
	end

	------------------------------------------------ hər kadr
	camera.CameraType = Enum.CameraType.Scriptable
	local function update(dt: number)
		local t = Cutscene.ServerNow() - startAt
		local hum = getHumanoid()
		if not hum or hum.Health <= 0 then
			endCutscene(true)
			return
		end

		-- rig mövqeyi (46+: oyunçuya dönür, 48+: Phase 2 yerinə enir)
		local origin = crackOrigin
		if stareRot then
			origin = CFrame.new(crackOrigin.Position) * crackOrigin.Rotation:Lerp(stareRot, EASE.smooth(seg(t, 46, 46.8)))
		end
		if t > 48 then
			origin = CFrame.new(crackOrigin.Position:Lerp(p2Pos, EASE.heavy(seg(t, 48, 49.8)))) * origin.Rotation
		end
		rig.origin = origin

		-- poza + prosedur qatlar
		local p = poseAt(math.max(t, 0))
		local br = curve(BREATH, t)
		if br > 0 then
			local rate = t < 24 and 3.2 or 1.7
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
		local lj = curve(LEG_SHAKE, t)
		if lj > 0 then
			for i, n in ipairs(LEG_BONES) do
				p[n] = p[n] + V(noise(t * 17, i + 20) * lj * 2, 0, noise(t * 16, i + 30) * lj)
			end
		end
		rig:SetPose(p)

		local hair = smooth(seg(t, 29.4, 33.2))
		if t > 29.3 and t < 32 and hair < 0.5 and math.noise(t * 7, 3.1) > 0.2 then
			hair = math.min(1, hair + 0.6) -- yaşıl parıltı çaxmaları
		end
		local mouth = curve(MOUTH, t)
		for _, line in ipairs(Cutscene.Dialogue) do
			if t >= line.t and t < line.t + line.dur - 0.4 and mouth < 0.5 then
				mouth = math.max(mouth, 0.1 + 0.32 * (0.5 + 0.5 * math.noise(t * 9, 1.3)))
			end
		end
		rig:SetState({
			s = 1 + (RIG.TransformScale - 1) * smooth(seg(t, 33.4, 36.8)),
			b = 1 + (RIG.Muscle - 1) * smooth(seg(t, 33.4, 36)),
			hair = hair,
			eyeOpen = curve(EYE_OPEN, t),
			eyeGlow = curve(EYE_GLOW, t),
			mouth = mouth,
			aura = curve(AURA, t),
		})
		rig:Update()
		-- yaşıl parlayan gözlər (bəbəklər itir, bütün göz yaşıl neon olur)
		local red = curve(EYE_RED, t)
		if red > 0 then
			for _, it in ipairs(rig.byFlag.eyeWhite or {}) do
				it.part.Color = WHITE:Lerp(EYE_COLOR, red)
				it.part.Material = red > 0.4 and Enum.Material.Neon or Enum.Material.SmoothPlastic
			end
			for _, it in ipairs(rig.byFlag.pupil or {}) do
				it.part.Transparency = math.max(it.part.Transparency, red)
			end
		end
		if eyeLight then
			eyeLight.Brightness = red * (t >= 46 and 1.5 or 0.8) * (1 - seg(t, 48.5, 49.6))
		end
		bodyDustPart.CFrame = CFrame.new(rig:BoneCFrame("Pelvis").Position - V(0, 0.5, 0))

		-- toz, şimşək, çatlar, qayalar, dalğalar, səma
		setDust(curve(DUST, t))
		if t > 24.2 and t < 42.4 and math.random() < dt * (t < 33 and 6 or 16) then
			bolt(t)
		end
		for _, c in ipairs(cracks) do
			local on = t >= c.appear
			c.part.Transparency = on and (0.1 + 0.3 * (0.5 + 0.5 * math.sin(t * 9 + c.phase)) + 0.5 * seg(t, 48, 49.6)) or 1
		end
		if not rocksBlasted then
			for _, r in ipairs(rocks) do
				local k = EASE.smooth(seg(t, r.start, r.start + 3.2))
				local k2 = EASE.smooth(seg(t, 33.4 + r.phase * 0.1, 36.4))
				local y = r.y0 + r.rise * k + r.rise2 * k2 + math.sin(t * 1.7 + r.phase) * 0.35 * k
				local rot = r.spin * t * k
				r.part.CFrame = CFrame.new(r.x, y, r.z) * CFrame.Angles(rot.X, rot.Y, rot.Z)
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
		for _, sc in ipairs(skyCracks) do
			local k = 1 - (1 - seg(t, 38 + sc.delay, 38.6 + sc.delay)) ^ 4
			local len = math.max(0.1, sc.len * k)
			sc.part.Size = V(1.4, 1.4, len)
			sc.part.CFrame = CFrame.lookAt(sc.center + sc.dir * len / 2, sc.center + sc.dir * len)
			sc.part.Transparency = seg(t, 40.2, 41.8)
		end

		-- ki günbəzi
		local R = domeRadius(t)
		if R > 0.2 then
			local pulse = 1 + 0.025 * math.sin(t * 11)
			domeShell.Size = V(2, 2, 2) * R * pulse
			domeGlow.Size = V(2, 2, 2) * R * 0.97 * pulse
			domeShell.Transparency = 0.15
			domeGlow.Transparency = 0.72 + 0.05 * math.sin(t * 7)
			domeLight.Brightness = 1.5
		else
			domeShell.Transparency = 1
			domeGlow.Transparency = 1
			domeLight.Brightness = 0
		end

		-- mavi şüa (oyunçudan günbəzə)
		local hrp = getRoot()
		local beamK = (t >= 30.0 and t < 31.3) and R > 1 and hrp
		if beamK then
			local start = hrp.Position + V(0, 1.2, 0)
			local toStart = start - center
			local outDir = V(toStart.X, math.max(toStart.Y, 0) + R * 0.45, toStart.Z).Unit
			local impact = center + outDir * R
			start += (impact - start).Unit * 2
			local len = (impact - start).Magnitude * EASE.snap(seg(t, 30.0, 30.25))
			local fade = seg(t, 31.1, 31.3)
			local dir = (impact - start).Unit
			local mid = start + dir * len / 2
			local cf = CFrame.lookAt(mid, mid + dir) * CFrame.Angles(0, math.pi / 2, 0)
			local w = 2.4 * (1 + 0.08 * math.sin(t * 40))
			beamOuter.Size = V(math.max(len, 0.1), w, w)
			beamOuter.CFrame = cf
			beamOuter.Transparency = 0.25 + 0.75 * fade
			beamCore.Size = V(math.max(len, 0.1), w * 0.45, w * 0.45)
			beamCore.CFrame = cf
			beamCore.Transparency = fade
			impactPart.CFrame = CFrame.lookAt(impact, impact + outDir)
			if len > (impact - start).Magnitude * 0.95 then
				impactSparks.Rate = 160
				impactLight.Brightness = 2.5
				if math.random() < dt * 30 then
					local tangent = outDir:Cross(V(math.random() - 0.5, math.random() - 0.5, math.random() - 0.5)).Unit
					arc(impact, tangent, RGB(200, 245, 255), 1.6)
				end
			end
		else
			beamOuter.Transparency = 1
			beamCore.Transparency = 1
			impactSparks.Rate = 0
			impactLight.Brightness = 0
		end

		-- qırmızı göz zolağı
		local sk = seg(t, 31.2, 31.5) * (1 - seg(t, 32.9, 33.2))
		if sk > 0 then
			local eye = rig:EyePoint()
			local headCF = rig:BoneCFrame("Head")
			local s = rig.s
			local cf = CFrame.new(eye + headCF.LookVector * 0.25 * s) * headCF.Rotation
			local flick = 0.85 + 0.15 * math.sin(t * 30)
			streak.CFrame = cf
			streak.Size = V(6 * s * sk * flick, 0.09 * s, 0.05)
			streak.Transparency = 0.05
			streakSoft.CFrame = cf * CFrame.new(0, 0, -0.02)
			streakSoft.Size = V(9 * s * sk, 0.32 * s, 0.05)
			streakSoft.Transparency = 0.65
		else
			streak.Transparency = 1
			streakSoft.Transparency = 1
		end

		-- yaşıl sütun
		local pw = pillarWidth(t)
		if pw > 0.3 then
			pillar.Size = V(PILLAR_H, pw, pw)
			pillar.Transparency = 0.4 + 0.06 * math.sin(t * 9)
			pillarCore.Size = V(PILLAR_H, pw * 0.45, pw * 0.45)
			pillarCore.Transparency = 0.55
			pillarLight.Brightness = 1.5
		else
			pillar.Transparency = 1
			pillarCore.Transparency = 1
			pillarLight.Brightness = 0
		end

		-- xaç partlayışı + halqalar (kameraya baxır)
		local ck = seg(t, 38.0, 38.18)
		local cfade = seg(t, 38.9, 39.4)
		if t >= 38.0 and t < 39.4 then
			local chest = rig:ChestPoint()
			local plane = CFrame.lookAt(chest, camCF.Position)
			local thick = 26 - 16 * seg(t, 38.0, 39.2)
			crossH.CFrame = plane
			crossH.Size = V(700 * EASE.snap(ck), thick, 1)
			crossV.CFrame = plane
			crossV.Size = V(thick * 1.2, 700 * EASE.snap(ck), 1)
			crossH.Transparency = cfade
			crossV.Transparency = cfade
			crossCore.CFrame = plane
			crossCore.Size = V(1, 1, 1) * (10 + 30 * EASE.snap(ck))
			crossCore.Transparency = 0.1 + 0.9 * cfade
			for _, ring in ipairs(rings) do
				local rr = ring.r0 + (ring.r1 - ring.r0) * (1 - (1 - seg(t, 38.0, 39.3)) ^ 3)
				local segLen = 2 * math.pi * rr / RING_SEGS * 1.08
				for i, p in ipairs(ring.segs) do
					local a = (i / RING_SEGS) * math.pi * 2
					p.CFrame = plane * CFrame.new(math.cos(a) * rr, math.sin(a) * rr, 0) * CFrame.Angles(0, 0, a + math.pi / 2)
					p.Size = V(segLen, ring.w, 0.6)
					p.Transparency = 0.05 + 0.95 * cfade
				end
			end
		elseif crossH.Transparency < 1 then
			crossH.Transparency = 1
			crossV.Transparency = 1
			crossCore.Transparency = 1
			for _, ring in ipairs(rings) do
				for _, p in ipairs(ring.segs) do p.Transparency = 1 end
			end
		end

		-- kamera
		local focus = rig:ChestPoint()
		if current then
			local part = Cutscene.GetWaypoint(current.shot.cam)
			if part then
				camCF, camFov, focus = shotCF(current.shot, part, current.driver.Value, current.fromCF)
			end
		end
		local okCam, solved = pcall(solveCamera, camCF, focus)
		if okCam then
			local want = aboveFloor(solved.Position) - camCF.Position
			local shot = current and current.shot
			if pushShot ~= shot then
				pushShot, camPush = shot, want
			else
				camPush = camPush:Lerp(want, 1 - math.exp(-8 * dt))
			end
			camCF = camCF + camPush
		end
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
		amp = math.min(amp, 1.2)
		local shown = camCF
		if amp > 0 then
			shown = camCF * CFrame.new(noise(t * 18, 1) * amp * 0.3, noise(t * 18, 2) * amp * 0.3, 0)
				* CFrame.Angles(noise(t * 20, 3) * amp * 0.025, noise(t * 20, 4) * amp * 0.025, noise(t * 16, 5) * amp * 0.018)
		end
		local cam = workspace.CurrentCamera
		cam.CameraType = Enum.CameraType.Scriptable
		cam.CFrame = shown
		cam.FieldOfView = camFov
		local dist = (shown.Position - focus).Magnitude
		dof.FocusDistance = dist
		dof.InFocusRadius = 4 + dist * 0.18

		-- işıq / rəng
		local fl, flColor = 0, Color3.new(1, 1, 1)
		for i = #flashes, 1, -1 do
			local f = flashes[i]
			local k = (t - f[1]) / f[3]
			if k >= 1 then
				table.remove(flashes, i)
			elseif k >= 0 then
				local v = f[2] * (1 - k) ^ 2
				if v > fl then flColor = f[4] end
				fl += v
			end
		end
		gui.flash.BackgroundColor3 = flColor
		gui.flash.BackgroundTransparency = 1 - math.min(fl, 0.95)
		cc.Brightness = fl * 0.4 + curve(DARKEN, t)
		cc.Contrast = curve(CONTRAST, t)
		cc.Saturation = curve(SATURATION, t)
		cc.TintColor = WARM:Lerp(GREEN_TINT, curve(TINT, t))
		bloom.Intensity = curve(BLOOM, t)
		bloom.Threshold = curve(BLOOM_THRESHOLD, t)

		-- letterbox, qara açılış
		local bars = curve(BARS, t)
		gui.top.Size = UDim2.fromScale(1, 0.11 * bars)
		gui.bottom.Size = UDim2.fromScale(1, 0.11 * bars)
		gui.black.BackgroundTransparency = curve(BLACK, t)
		if t > 48 then
			gui.skip.Visible = false
		end
	end

	RunService:BindToRenderStep(RENDER_NAME, Enum.RenderPriority.Camera.Value + 1, function(dt)
		if not active then return end
		local ok, err = pcall(update, dt)
		if not ok then
			warnf("update: " .. tostring(err))
			endCutscene(true)
		end
	end)
	jan:Add(function()
		RunService:UnbindFromRenderStep(RENDER_NAME)
	end)

	-- təhlükəsizlik çıxışları
	jan:Add(player.CharacterAdded:Connect(function()
		endCutscene(true)
	end))
	jan:Add(task.delay(math.max(1, startAt + duration + 6 - Cutscene.ServerNow()), function()
		endCutscene(true)
	end))
end

local function startPhase2Theme()
	themeJan:Cleanup()
	local s = playSound(Cutscene.Sounds.Phase2BossTheme, { Looped = true, Volume = 0 }, nil, themeJan, SoundService)
	if s then
		local target = sourceSound(Cutscene.Sounds.Phase2BossTheme)
		tween(s, 1.5, { Volume = target and target.Volume or 0.6 }, nil, nil, themeJan)
	end
end

remote.OnClientEvent:Connect(function(action: string, data: any)
	if action == "Start" then
		local ok, err = xpcall(startCutscene, debug.traceback, data)
		if not ok then
			warnf("start failed: " .. tostring(err))
			endCutscene(true)
		end
	elseif action == "Phase2" then
		endCutscene(false)
		safe("phase2 theme", startPhase2Theme)
	elseif action == "Phase2Direct" then
		-- cutscene-i artıq görüb (ölüb qayıdıb): cutscene-siz Phase 2 səması + musiqisi
		safe("phase2 direct sky", function()
			Cutscene.SetCosmic("cutscene", true, Cutscene.CosmicCenter())
		end)
		safe("phase2 theme", startPhase2Theme)
	elseif action == "Abort" or action == "Reset" then
		endCutscene(true)
		themeJan:Cleanup()
		Cutscene.SetCosmic("cutscene", false)
	end
end)

player.CharacterRemoving:Connect(function()
	if active then
		endCutscene(true)
	end
end)
