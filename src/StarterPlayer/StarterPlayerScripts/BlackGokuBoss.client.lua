-- LocalScript: StarterPlayer/StarterPlayerScripts/BlackGokuBoss (yalnız client)
-- Goku Black boss döyüşünün görüntüsü (HUD: LegendaryHUD.client.lua "Black" profili ilə):
--   * model: Shared/CalamityModels GokuBlack (FighterRig v2), pozalar arasında rəvan keçid, havada süzülmə
--   * Instant Transmission: hər teleport ildırım sürətli dash (iz siluetləri, işıq zolağı, yerdə iz, şok dalğası)
--   * skill animasiyaları: Ki Blade (əldən çıxan qılınc + yarımay dalğaları), Black Kamehameha (əllər arasında yüklənən
--     kürə -> qara-bənövşəyi şüa), Ki partlayışları, meteorlar, Divine Burst günbəzi, Godly Cleave ulduzu
--   * yerdə döyünən xəbərdarlıq zonaları, qaya qırıqlı partlayışlar, ekran titrəməsi, geri itələmə, Divine Wrath şimşəkləri
-- Zərəri yalnız server hesablayır (Modules/BlackGokuFight). Tənzimlər: Shared/BlackGokuBossConfig.
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local TweenService = game:GetService("TweenService")
local Debris = game:GetService("Debris")

local player = Players.LocalPlayer
local Shared = ReplicatedStorage:WaitForChild("Shared")
local C = require(Shared:WaitForChild("BlackGokuBossConfig"))
local Models = require(Shared:WaitForChild("CalamityModels"))
local CombatFx = require(Shared:WaitForChild("CombatFx"))
local CameraShake = require(Shared:WaitForChild("CameraShake"))
local Vfx = require(Shared:WaitForChild("Vfx"))
local BossFx = require(Shared:WaitForChild("BossImpactFx"))
local Ease = BossFx.Ease
local evalKeys = BossFx.evalKeys
local Rig = require(Shared:WaitForChild("FighterRig"))
local ClashGrip = require(Shared:WaitForChild("ClashGrip"))
local FX = ReplicatedStorage:WaitForChild("Remotes"):WaitForChild("BlackGokuFX") :: RemoteEvent

local V = Vector3.new
local RGB = Color3.fromRGB
local ZERO = Vector3.zero
local KI, KI_CORE, KI_DARK, BLADE = C.Colors.Ki, C.Colors.KiCore, C.Colors.KiDark, C.Colors.Blade
local TELE, ROSE = C.Colors.Telegraph, C.Colors.Rage
local WHITE = RGB(255, 236, 255)
local SCALE = C.ModelScale
local ROOT_Y = 2.8
local AXIS_Y = CFrame.Angles(0, 0, math.pi / 2)
local J = Rig.Joints

local function now(): number return workspace:GetServerTimeNow() end
local function clamp01(x: number): number return math.clamp(x, 0, 1) end
local function ease(x: number): number x = clamp01(x) return x * x * (3 - 2 * x) end

local function findAnchor(): BasePart?
	local a = workspace:FindFirstChild("BlackGokuArena")
	local b = a and a:FindFirstChild("BlackGokuBoss")
	local p = b and b:FindFirstChild("Anchor")
	return p and p:IsA("BasePart") and p or nil
end

local function myRoot(): BasePart?
	local c = player.Character
	return c and c:FindFirstChild("HumanoidRootPart") :: BasePart?
end

local folder = Instance.new("Folder")
folder.Name = "_BlackGokuFX"
folder.Parent = workspace

local function part(color: Color3, size: Vector3, cf: CFrame, props: { [string]: any }?): BasePart
	local p = Instance.new((props and props.Class) or "Part") :: BasePart
	p.Anchored = true
	p.CanCollide = false
	p.CanQuery = false
	p.CanTouch = false
	p.CastShadow = false
	p.Material = Enum.Material.Neon
	p.Color = color
	p.Size = size
	p.CFrame = cf
	for k, v in pairs(props or {}) do
		if k ~= "Class" then (p :: any)[k] = v end
	end
	p.Parent = folder
	return p
end
local BALL = Enum.PartType.Ball
local CYL = Enum.PartType.Cylinder

---------------------------------------------------------------- aktiv effektlər (hər kadr)
local live = {} -- fn(nowServer) -> davam edirmi
local function addLive(fn) table.insert(live, fn) end

---------------------------------------------------------------- ekran titrəməsi
local shake, shakeNear = CameraShake.add, CameraShake.near -- ortaq titrəmə (Shared/CameraShake)

---------------------------------------------------------------- skill adı xəbərdarlığı (Broly ilə eyni üslub)
local warnGui = Instance.new("ScreenGui")
warnGui.Name = "BlackGokuSkillWarn"
warnGui.ResetOnSpawn = false
warnGui.DisplayOrder = 31
warnGui.Parent = player:WaitForChild("PlayerGui")
local warnLbl = Instance.new("TextLabel")
warnLbl.AnchorPoint = Vector2.new(0.5, 0)
warnLbl.Position = UDim2.new(0.5, 0, 0, 340)
warnLbl.Size = UDim2.new(0.5, 0, 0, 30)
warnLbl.BackgroundTransparency = 1
warnLbl.Font = Enum.Font.GothamBlack
warnLbl.TextScaled = true
warnLbl.TextColor3 = TELE
warnLbl.TextTransparency = 1
warnLbl.Parent = warnGui
local warnStroke = Instance.new("UIStroke"); warnStroke.Thickness = 2.5; warnStroke.Transparency = 1; warnStroke.Parent = warnLbl
local warnTok = 0
local function showWarn(text: string, rage: boolean)
	warnTok += 1
	local my = warnTok
	warnLbl.Text = "⚠  " .. string.upper(text) .. "  ⚠"
	warnLbl.TextColor3 = rage and ROSE or RGB(210, 130, 255)
	warnLbl.TextTransparency = 0
	warnStroke.Transparency = 0
	task.delay(1.2, function()
		if warnTok ~= my then return end
		TweenService:Create(warnLbl, TweenInfo.new(0.35), { TextTransparency = 1 }):Play()
		TweenService:Create(warnStroke, TweenInfo.new(0.35), { Transparency = 1 }):Play()
	end)
end

local function inFight(anchor: BasePart?): boolean
	if player:GetAttribute("BlackGokuState") == "Fight" then return true end
	local r = myRoot()
	return anchor ~= nil and r ~= nil and (r.Position - anchor.Position).Magnitude < C.FightRange
end

---------------------------------------------------------------- pozalar (FighterRig v2: X+ = qol irəli/yuxarı, sinə X+ = geri əyilmə)
-- root / rootR = bütün bədənin yerdəyişməsi (model ölçüsü) və fırlanması (bel ətrafında): qol və ayaqlar bütöv mesh-dir
-- (dirsək, diz yoxdur), ona görə zərbənin gücü bədəndən gəlir: çəkilmə -> təkan -> dayanma.
local FIELDS = table.clone(Rig.Fields)
table.insert(FIELDS, "root")
table.insert(FIELDS, "rootR")
local function pose(t: { [string]: Vector3 })
	local p = Rig.RestPose()
	p.root, p.rootR = ZERO, ZERO
	for k, v in pairs(t) do p[k] = v end
	return p
end
local function lerpPose(a, b, k: number)
	local out = {}
	for _, f in ipairs(FIELDS) do out[f] = a[f]:Lerp(b[f], k) end
	return out
end

local FR, FL = J.FootR, J.FootL
local P = {
	Idle = pose({ chest = V(0.04, 0.12, 0), head = V(-0.06, -0.12, 0), uaR = V(0.1, 0, 0.16), laR = V(0.45, 0, 0), uaL = V(-0.1, 0, -0.35), laL = V(1.5, 0, 0.3),
		fR = FR + V(0.05, 0, 0.25), fL = FL + V(-0.05, 0, -0.25) }),
	Dash = pose({ pel = V(0, 0.2, 0), chest = V(-0.55, 0, 0), head = V(0.35, 0, 0), uaR = V(-0.7, 0, 0.4), laR = V(0.35, 0, 0), uaL = V(-0.7, 0, -0.4), laL = V(0.35, 0, 0),
		fR = FR + V(0, 0.7, 1.3), fL = FL + V(0, 1.2, 0.8), frR = V(0.6, 0, 0), frL = V(0.9, 0, 0) }),
	Laugh = pose({ chest = V(0.4, 0, 0), head = V(0.6, 0, 0), uaR = V(0.35, 0, 1.0), laR = V(0.5, 0, 0), uaL = V(0.35, 0, -1.0), laL = V(0.5, 0, 0) }),
	-- server holdCF ilə uyğun: sağ əl (1.3, 6.15, -1.95) nöqtəsində
	Choke = pose({ chest = V(0, 0.18, 0), head = V(0.06, -0.62, 0), uaR = V(2.2, 0, 0.05), laR = V(0, 0, 0), uaL = V(-0.15, 0, -0.3), laL = V(1.4, 0, 0.3),
		fR = FR + V(0.1, 0, 0.35), fL = FL + V(-0.1, 0, -0.35) }),
	Kneel = pose({ pel = V(0, -1.35, 0), chest = V(-0.75, 0, 0), head = V(-0.55, 0, 0), uaR = V(0.1, 0, 0.1), laR = V(0.2, 0, 0), uaL = V(0.7, 0, -0.1), laL = V(0.5, 0, 0),
		fR = FR + V(0, 0, 0.6), fL = FL + V(0, 0, -0.5) }),
}

-- Skill pozaları. Dönmə qaydası: chest / rootR Y+ = sola dönmək (sağ çiyin önə gedir, sağ əl zərbəsi), Y- = sağa.
-- Qol: uaR X = irəli qalxma (1.57 düz irəli, 3.14 yuxarı), Z+ = sağa açılma (uaL-də Z- = sola). Baş həmişə hədəfə baxır.
local LUNGE_L = { fR = FR + V(0.15, 0, 0.95), fL = FL + V(-0.1, 0, -1.0) } -- sol ayaq öndə
local LUNGE_R = { fR = FR + V(0.1, 0, -1.0), fL = FL + V(-0.15, 0, 0.95) }
local WIDE = { fR = FR + V(0.6, 0, 0.15), fL = FL + V(-0.6, 0, -0.15) }
local AIR = { fR = FR + V(0.05, 0.3, 0.75), fL = FL + V(-0.05, 0.12, 0.1), frR = V(-0.45, 0, 0), frL = V(-0.3, 0, 0) }
local function on(feet, t) -- ayaq duruşu + poza
	local p = pose(feet)
	for k, v in pairs(t) do p[k] = v end
	return p
end
local function mirror(p) -- sağ <-> sol
	local function rot(v) return V(v.X, -v.Y, -v.Z) end
	local function pos(v) return V(-v.X, v.Y, v.Z) end
	return {
		pel = pos(p.pel), pelR = rot(p.pelR), chest = rot(p.chest), head = rot(p.head), root = pos(p.root), rootR = rot(p.rootR),
		uaR = rot(p.uaL), laR = rot(p.laL), uaL = rot(p.uaR), laL = rot(p.laR),
		fR = pos(p.fL), fL = pos(p.fR), frR = rot(p.frL), frL = rot(p.frR),
	}
end

-- Ki Blade: sol omba yanından çəkilən qılınc (iai), aşağı soldan yuxarı sağa (swingArc ilə eyni yol)
P.DrawCoil = on(LUNGE_R, { root = V(0, 0, 0.45), rootR = V(-0.06, 0.4, 0), pel = V(0, -0.32, 0), pelR = V(0, 0.2, 0), chest = V(-0.22, 0.55, 0), head = V(0.12, -0.95, 0),
	uaR = V(0.6, 0, -0.95), uaL = V(-0.55, 0, -0.35) })
P.DrawCut = on(LUNGE_R, { root = V(0, 0, -1.3), rootR = V(-0.1, -0.2, -0.04), pel = V(0, -0.38, -0.1), pelR = V(0, -0.1, 0), chest = V(0, -0.5, 0), head = V(0.05, 0.7, 0),
	uaR = V(1.75, 0, 0.85), uaL = V(-0.55, 0, -0.55) })
P.DrawEnd = on(LUNGE_R, { root = V(0, 0, -1.45), rootR = V(-0.06, -0.35, -0.06), pel = V(0, -0.38, -0.1), pelR = V(0, -0.15, 0), chest = V(0.08, -0.65, 0), head = V(0, 0.95, 0),
	uaR = V(2.05, 0, 1.15), uaL = V(-0.65, 0, -0.45) })
-- Blade Crescent: bütün bədənlə üfüqi yarımdairə, soldan sağa
P.FanCoil = on(LUNGE_R, { root = V(0, 0, 0.35), rootR = V(-0.05, 0.75, 0), pel = V(0, -0.35, 0), chest = V(-0.18, 0.75, 0), head = V(0.1, -1.15, 0),
	uaR = V(1.2, 0, -0.75), uaL = V(-0.4, 0, -0.6) })
P.FanCut = on(LUNGE_R, { root = V(0, 0, -0.7), rootR = V(-0.12, -0.5, 0), pel = V(0, -0.4, 0), chest = V(-0.05, -0.55, 0), head = V(0.05, 0.95, 0),
	uaR = V(1.5, 0, 0.95), uaL = V(-0.6, 0, -0.75) })
P.FanEnd = on(LUNGE_R, { root = V(0, 0, -0.8), rootR = V(-0.08, -0.75, 0), pel = V(0, -0.4, 0), chest = V(0, -0.7, 0), head = V(0, 1.15, 0),
	uaR = V(1.45, 0, 1.2), uaL = V(-0.7, 0, -0.6) })
-- Godly Cleave: havaya qalxır, iki əllə başın üstündən yerə
P.CleaveDip = on(WIDE, { root = V(0, -0.1, 0.2), rootR = V(-0.18, 0, 0), pel = V(0, -0.3, 0), chest = V(-0.3, 0, 0), head = V(0.35, 0, 0), uaR = V(0.5, 0, -0.35), uaL = V(0.5, 0, 0.35) })
P.CleaveUp = on(AIR, { root = V(0, 1.7, 0.3), rootR = V(0.16, 0, 0), chest = V(0.22, 0, 0), head = V(-0.35, 0, 0), uaR = V(3.0, 0, -0.3), uaL = V(3.0, 0, 0.3) })
P.CleaveDown = on(LUNGE_L, { root = V(0, 0, -1.2), rootR = V(-0.24, 0, 0), pel = V(0, -0.35, -0.1), chest = V(-0.42, 0, 0), head = V(0.5, 0, 0), uaR = V(1.2, 0, -0.42), uaL = V(1.2, 0, 0.42) })
-- Instant Transmission seriyası: hər teleportda bir tam zərbə
P.HitR = on(LUNGE_L, { root = V(0, 0, -0.7), rootR = V(-0.14, 0.25, 0), pel = V(0, -0.3, -0.1), pelR = V(0, 0.2, 0), chest = V(-0.15, 0.5, 0), head = V(0.15, -0.8, 0),
	uaR = V(1.6, 0, 0.85), uaL = V(-0.75, 0, -0.35) })
P.HitL = mirror(P.HitR)
P.KickR = pose({ root = V(0, 0.35, -0.5), rootR = V(0.28, 0.35, 0), pelR = V(0, 0.2, 0), chest = V(-0.1, -0.35, 0), head = V(-0.2, -0.2, 0),
	uaR = V(-0.5, 0, 0.75), uaL = V(0.7, 0, -0.75), fR = V(0.15, 3.1, -1.95), frR = V(0.9, 0, 0), fL = FL + V(0, 0.05, 0.25) })
P.DropL = on(AIR, { root = V(0, 0.9, -0.6), rootR = V(-0.45, -0.2, 0), chest = V(-0.3, -0.45, 0), head = V(0.6, 0.5, 0), uaL = V(1.45, 0, -0.55), uaR = V(-0.8, 0, 0.6) })
-- Ki atəşi: qollar hədəfdə düz qalır, atan çiyin önə gedir, o biri qol geri təpmədən qalxır
P.VolleyR = on(LUNGE_L, { root = V(0, 0, -0.35), rootR = V(-0.12, 0, 0), pel = V(0, -0.32, 0), chest = V(-0.14, 0.38, 0.03), head = V(0.18, -0.36, 0), uaR = V(1.55, 0, 0.32), uaL = V(2.0, 0, 0.15) })
P.VolleyL = on(LUNGE_L, { root = V(0, 0, -0.35), rootR = V(-0.12, 0, 0), pel = V(0, -0.32, 0), chest = V(-0.14, -0.38, -0.03), head = V(0.18, 0.36, 0), uaL = V(1.55, 0, -0.32), uaR = V(2.0, 0, -0.15) })
P.CastR = on(LUNGE_L, { root = V(0, 0, -0.2), rootR = V(-0.04, 0.2, 0), pel = V(0, -0.28, 0), chest = V(-0.02, 0.45, 0), head = V(0.06, -0.62, 0), uaR = V(1.6, 0, 0.62), uaL = V(-0.4, 0, -0.35) })
P.CastL = mirror(P.CastR)
-- Kamehameha: əllər qabaqda birləşir -> sağ ombaya çəkilir -> bütün bədən önə
P.KameJoin = on(LUNGE_L, { rootR = V(0.02, -0.1, 0), pel = V(0, -0.25, 0), chest = V(0.05, -0.15, 0), head = V(0, 0.22, 0), uaR = V(1.35, 0, -0.42), uaL = V(1.35, 0, 0.42) })
P.KameCoil = on(LUNGE_L, { root = V(0, 0, 0.45), rootR = V(0.02, -0.5, 0), pel = V(0, -0.38, 0.05), pelR = V(0, -0.15, 0), chest = V(-0.15, -0.5, 0), head = V(0.12, 1.05, 0),
	uaR = V(-0.3, 0, 0), uaL = V(0.5, 0, 0.95) })
P.KameFire = on(LUNGE_L, { root = V(0, 0, -1.05), rootR = V(-0.12, 0, 0), pel = V(0, -0.42, -0.1), chest = V(-0.22, 0, 0), head = V(0.26, 0, 0), uaR = V(1.72, 0, -0.42), uaL = V(1.72, 0, 0.42) })
P.KameHold = on(LUNGE_L, { root = V(0, 0, -0.7), rootR = V(-0.05, 0, 0), pel = V(0, -0.4, 0), chest = V(-0.12, 0, 0), head = V(0.14, 0, 0), uaR = V(1.7, 0, -0.42), uaL = V(1.7, 0, 0.42) })
-- partlayış: bağlanır -> açılıb havaya qalxır
P.Curl = on(WIDE, { root = V(0, -0.05, 0), rootR = V(-0.16, 0, 0), pel = V(0, -0.35, 0), chest = V(-0.42, 0, 0), head = V(-0.05, 0, 0), uaR = V(0.95, 0, -0.85), uaL = V(0.95, 0, 0.85) })
P.Burst = on(AIR, { root = V(0, 1.4, 0), rootR = V(0.1, 0, 0), chest = V(0.28, 0, 0), head = V(0.12, 0, 0), uaR = V(-0.45, 0, 0.95), uaL = V(-0.45, 0, -0.95) })
-- hökm: bir əl göyə, o biri əl arxada
P.SkyR = on(AIR, { root = V(0, 0.9, 0), rootR = V(0.03, -0.12, 0), chest = V(0.1, -0.15, 0.05), head = V(0.12, 0.2, 0), uaR = V(3.0, 0, 0.12), uaL = V(-0.4, 0, -0.35) })
P.SkyDip = on(AIR, { root = V(0, 0.75, -0.1), rootR = V(-0.04, 0.05, 0), chest = V(-0.04, 0.12, 0), head = V(0.1, -0.1, 0), uaR = V(2.35, 0, 0.18), uaL = V(-0.5, 0, -0.4) })
P.PalmDown = on(LUNGE_L, { root = V(0, 0, -0.5), rootR = V(-0.3, 0.12, 0), pel = V(0, -0.38, 0), chest = V(-0.4, 0.3, 0), head = V(0.55, -0.35, 0), uaR = V(1.3, 0, 0.3), uaL = V(-0.8, 0, -0.45) })
-- Divine Lattice: 1-ci dalğa sağ əl, 2-ci dalğa sol əl
P.FlingR = on(WIDE, { root = V(0, 0.5, 0), rootR = V(0.02, -0.25, 0), chest = V(0.06, -0.4, 0), head = V(0.05, 0.6, 0), uaR = V(1.2, 0, 1.0), uaL = V(0.95, 0, 0.8) })
P.FlingL = on(WIDE, { root = V(0, 0.9, 0), rootR = V(0.04, 0.25, 0), chest = V(0.12, 0.4, 0), head = V(0.05, -0.6, 0), uaL = V(1.2, 0, -1.0), uaR = V(-0.35, 0, 0.8) })
-- Sorrow Sweep: qılınc düz irəlidə, bədən kəsiklərlə birgə fırlanır
P.SpinCoil = on(LUNGE_R, { root = V(0, 0, 0.1), rootR = V(-0.05, 0, 0), pel = V(0, -0.35, 0), chest = V(-0.2, 0, 0), head = V(0.1, 0, 0), uaR = V(0.9, 0, 0.5), uaL = V(-0.5, 0, -0.5) })
P.Spin = pose({ root = V(0, 0.35, 0), rootR = V(-0.1, 0, 0), chest = V(-0.05, 0.2, 0), head = V(0.1, -0.1, 0), uaR = V(1.5, 0, 0.2), uaL = V(-0.2, 0, -1.05),
	fR = FR + V(0.05, 0, -0.35), fL = FL + V(-0.1, 0.7, 0.95), frL = V(-0.6, 0, 0) })
-- Divine Scythe: iki əl sapda, bədən soldan sağa tam dönür (oraq da bu yolla gedir)
P.ScytheUp = on(AIR, { root = V(0, 1.5, 0.35), rootR = V(0.08, 0.75, 0), chest = V(0.08, 0.7, 0), head = V(-0.1, -1.15, 0), uaR = V(1.75, 0, -0.1), uaL = V(1.5, 0, 0.5) })
P.ScytheCut = on(AIR, { root = V(0, 1.1, -0.5), rootR = V(-0.12, -0.75, 0), chest = V(-0.1, -0.7, 0), head = V(0.1, 1.15, 0), uaR = V(1.5, 0, -0.05), uaL = V(1.3, 0, 0.55) })

local function tremorPose(p, t: number, amp: number)
	if amp <= 0 then return p end
	local out = table.clone(p)
	out.chest = out.chest + V(math.sin(t * 62) * amp, math.cos(t * 51) * amp * 0.6, 0)
	out.head = out.head + V(math.cos(t * 68) * amp * 0.7, math.sin(t * 54) * amp * 0.4, 0)
	return out
end

-- skill animasiyası: u = başlanğıcdan saniyə -> (hədəf poza, qılınc görünür?, snapSpeed?) ; nil = bitdi
local ACTION = {}
-- Zərbənin quruluşu: çəkil (coil) -> bir az da dərinə çök (gərginlik) -> təmas düz w anında -> ardını ver -> qayıt.
local HOLD = 0.1 -- təkanın müddəti
local function deeper(coil, hit, k: number) return lerpPose(coil, hit, -k) end -- hədəfin əks tərəfinə
local function strike(u: number, w: number, total: number, coil, hit, follow, holdT: number, from: any?)
	return evalKeys({
		{ time = 0, pose = from or P.Idle },
		{ time = w * 0.5, pose = coil, ease = "outCubic" },
		{ time = w - HOLD, pose = deeper(coil, hit, 0.12), ease = "smooth" },
		{ time = w - 0.01, pose = hit, ease = "inQuad" },
		{ time = w + 0.2, pose = follow, ease = "outCubic" },
		{ time = w + holdT, pose = follow, ease = "linear" },
		{ time = total, pose = P.Idle, ease = "smooth" },
	}, u, lerpPose)
end
local function snapSpeed(u: number, w: number): number
	return (u >= w - HOLD - 0.02 and u <= w + 0.15) and 46 or 20
end

ACTION.KiBladeSlash = function(u, w)
	local total = w + 0.62
	if u >= total then return nil end
	return strike(u, w, total, P.DrawCoil, P.DrawCut, P.DrawEnd, 0.32), u < total - 0.12, snapSpeed(u, w)
end

ACTION.BladeCrescent = function(u, w)
	local total = w + 0.68
	if u >= total then return nil end
	return strike(u, w, total, P.FanCoil, P.FanCut, P.FanEnd, 0.36), u < total - 0.14, snapSpeed(u, w)
end

ACTION.GodlyCleave = function(u, w)
	local total = w + 0.82
	if u >= total then return nil end
	local p = evalKeys({
		{ time = 0, pose = P.Idle },
		{ time = w * 0.25, pose = P.CleaveDip, ease = "outCubic" },
		{ time = w * 0.65, pose = P.CleaveUp, ease = "outCubic" },
		{ time = w - HOLD, pose = deeper(P.CleaveUp, P.CleaveDown, 0.08), ease = "smooth" },
		{ time = w - 0.01, pose = P.CleaveDown, ease = "inQuad" },
		{ time = w + 0.46, pose = deeper(P.CleaveDown, P.CleaveUp, 0.04), ease = "outCubic" },
		{ time = total, pose = P.Idle, ease = "smooth" },
	}, u, lerpPose)
	return p, u < total - 0.15, snapSpeed(u, w)
end

-- hər zərbə (server vaxtı ilə): qısa təkan, sonra poza saxlanır; növbəti teleportda başqa zərbə
local HITS = { P.HitR, P.HitL, P.KickR, P.DropL }
local function barrage(sk)
	return function(u, w)
		local fireEnd = w + sk.count * sk.stagger
		local total = fireEnd + 0.32
		if u >= total then return nil end
		if u >= fireEnd then
			return lerpPose(HITS[(sk.count - 1) % #HITS + 1], P.Idle, Ease.smooth((u - fireEnd) / 0.32)), false, 18
		end
		local lead = math.min(0.06, sk.stagger * 0.5)
		if u < w - lead then
			return lerpPose(P.Idle, deeper(P.HitL, P.HitR, 0.1), Ease.outCubic(u / math.max(0.05, w - lead)) * 0.8), false, 22
		end
		local i = math.clamp(math.floor((u - w + lead) / sk.stagger), 0, sk.count - 1)
		return HITS[i % #HITS + 1], false, 40
	end
end
ACTION.TransmissionBarrage = barrage(C.Skills.TransmissionBarrage)
ACTION.ShadowDance = barrage(C.Skills.ShadowDance)

ACTION.KiBlastVolley = function(u, w)
	local sk = C.Skills.KiBlastVolley
	local fireEnd = w + sk.count * sk.stagger
	local total = fireEnd + 0.3
	if u >= total then return nil end
	if u < w then
		return evalKeys({
			{ time = 0, pose = P.Idle },
			{ time = w * 0.6, pose = P.KameCoil, ease = "outCubic" },
			{ time = w, pose = P.VolleyR, ease = "inQuad" },
		}, u, lerpPose), false, 26
	elseif u < fireEnd then
		-- saniyədə ~3 təpmə: hər çiyin bir az dayanır, sonra dəyişir
		local s = math.clamp(math.cos((u - w) * math.pi / 0.17) * 1.7, -1, 1)
		return lerpPose(P.VolleyL, P.VolleyR, 0.5 + 0.5 * s), false, 30
	end
	return lerpPose(P.VolleyR, P.Idle, Ease.smooth((u - fireEnd) / 0.3)), false, 18
end

ACTION.BlackKamehameha = function(u, w)
	local total = w + 1.25
	if u >= total then return nil end
	local p = evalKeys({
		{ time = 0, pose = P.Idle },
		{ time = w * 0.25, pose = P.KameJoin, ease = "outCubic" },
		{ time = w * 0.55, pose = P.KameCoil, ease = "smooth" },
		{ time = w - HOLD, pose = deeper(P.KameCoil, P.KameFire, 0.1), ease = "smooth" },
		{ time = w - 0.01, pose = P.KameFire, ease = "inQuad" },
		{ time = w + 0.95, pose = P.KameHold, ease = "outQuad" }, -- şüa onu yavaş-yavaş geri itələyir
		{ time = total, pose = P.Idle, ease = "smooth" },
	}, u, lerpPose)
	if u > w * 0.6 and u < w + 0.95 then p = tremorPose(p, u, u < w and 0.012 or 0.018) end
	return p, false, snapSpeed(u, w)
end

ACTION.InstantKamehameha = function(u, w)
	local sk = C.Skills.InstantKamehameha
	local lastFire = w + (sk.count - 1) * sk.stagger
	local total = lastFire + 0.72
	if u >= total then return nil end
	if u < w - HOLD then
		return evalKeys({
			{ time = 0, pose = P.Idle },
			{ time = w * 0.55, pose = P.KameCoil, ease = "outCubic" },
			{ time = w - HOLD, pose = deeper(P.KameCoil, P.KameFire, 0.1), ease = "smooth" },
		}, u, lerpPose), false, 24
	elseif u >= lastFire then
		return evalKeys({
			{ time = lastFire, pose = P.KameFire },
			{ time = lastFire + 0.4, pose = P.KameHold, ease = "outQuad" },
			{ time = total, pose = P.Idle, ease = "smooth" },
		}, u, lerpPose), false, 24
	end
	local c = (u - w) % sk.stagger -- 0 = atəş
	return evalKeys({
		{ time = 0, pose = P.KameFire },
		{ time = sk.stagger * 0.4, pose = P.KameHold, ease = "outQuad" },
		{ time = sk.stagger - HOLD, pose = P.KameCoil, ease = "smooth" },
		{ time = sk.stagger, pose = P.KameFire, ease = "inQuad" },
	}, c, lerpPose), false, (c > sk.stagger - HOLD or c < 0.1) and 46 or 26
end

local function burst(holdT: number, tail: number)
	return function(u, w)
		local total = w + holdT + tail
		if u >= total then return nil end
		local p = evalKeys({
			{ time = 0, pose = P.Idle },
			{ time = w * 0.5, pose = P.Curl, ease = "outCubic" },
			{ time = w - HOLD, pose = deeper(P.Curl, P.Burst, 0.08), ease = "smooth" },
			{ time = w, pose = P.Burst, ease = "inQuad" },
			{ time = w + holdT, pose = deeper(P.Burst, P.Curl, 0.08), ease = "outCubic" },
			{ time = total, pose = P.Idle, ease = "smooth" },
		}, u, lerpPose)
		if u > w * 0.45 and u < w + holdT then p = tremorPose(p, u, u < w and 0.015 or 0.02) end
		return p, false, snapSpeed(u, w)
	end
end
ACTION.DivineBurst = burst(0.72, 0.33)
ACTION.FuryBurst = ACTION.DivineBurst

-- bir əl göyə: hər meteor dəstəsində əl önə enib qalxır (dirijor kimi)
ACTION.MeteorVolley = function(u, w)
	local sk = C.Skills.MeteorVolley
	local fireEnd = w + sk.count * sk.stagger
	local total = fireEnd + 0.4
	if u >= total then return nil end
	if u < w then
		return evalKeys({
			{ time = 0, pose = P.Idle },
			{ time = w * 0.35, pose = P.CleaveDip, ease = "outCubic" },
			{ time = w * 0.85, pose = P.SkyR, ease = "outCubic" },
			{ time = w, pose = P.SkyDip, ease = "inQuad" },
		}, u, lerpPose), false, 22
	elseif u < fireEnd then
		local beat = 0.6
		return evalKeys({
			{ time = 0, pose = P.SkyDip },
			{ time = beat * 0.55, pose = P.SkyR, ease = "smooth" },
			{ time = beat * 0.75, pose = deeper(P.SkyR, P.SkyDip, 0.08), ease = "smooth" },
			{ time = beat, pose = P.SkyDip, ease = "inQuad" },
		}, (u - w) % beat, lerpPose), false, 24
	end
	return lerpPose(P.SkyR, P.Idle, Ease.smooth((u - fireEnd) / 0.4)), false, 18
end

ACTION.JudgmentPulse = function(u, w)
	local sk = C.Skills.JudgmentPulse
	local w2 = w + sk.ringDelay
	local total = w2 + 0.75
	if u >= total then return nil end
	local p = evalKeys({
		{ time = 0, pose = P.Idle },
		{ time = w * 0.55, pose = P.SkyR, ease = "outCubic" },
		{ time = w - HOLD, pose = deeper(P.SkyR, P.PalmDown, 0.08), ease = "smooth" },
		{ time = w - 0.01, pose = P.PalmDown, ease = "inQuad" },
		{ time = w + 0.25, pose = deeper(P.PalmDown, P.SkyR, 0.05), ease = "outCubic" },
		{ time = w2 - HOLD, pose = P.Curl, ease = "smooth" },
		{ time = w2, pose = P.Burst, ease = "inQuad" },
		{ time = w2 + 0.42, pose = P.Burst, ease = "linear" },
		{ time = total, pose = P.Idle, ease = "smooth" },
	}, u, lerpPose)
	return p, false, math.max(snapSpeed(u, w), snapSpeed(u, w2))
end

-- a.turn = kəsiklərin fırlanma tərəfi (+1 = sola): qılınc hər kəsiyin üstünə baxır
ACTION.SorrowSweep = function(u, w, a)
	local sk = C.Skills.SorrowSweep
	local sweepEnd = w + sk.beams * sk.sweep
	local total = sweepEnd + 0.4
	if u >= total then return nil end
	local turn = (a and a.turn) or 1
	local function yaw(p, y: number)
		local out = table.clone(p)
		out.rootR = p.rootR + V(0, y * turn, 0)
		return out
	end
	if u < w then
		return evalKeys({
			{ time = 0, pose = P.Idle },
			{ time = w * 0.55, pose = yaw(P.SpinCoil, -0.7), ease = "outCubic" },
			{ time = w - HOLD, pose = yaw(P.SpinCoil, -0.8), ease = "smooth" },
			{ time = w, pose = P.Spin, ease = "inQuad" },
		}, u, lerpPose), true, snapSpeed(u, w)
	elseif u < sweepEnd then
		return yaw(P.Spin, (u - w) / (sk.beams * sk.sweep) * math.pi * 2), true, 46
	end
	return evalKeys({
		{ time = sweepEnd, pose = yaw(P.Spin, math.pi * 2) },
		{ time = sweepEnd + 0.16, pose = yaw(P.SpinCoil, math.pi * 2 + 0.25), ease = "outCubic" },
		{ time = total, pose = yaw(P.Idle, math.pi * 2), ease = "smooth" },
	}, u, lerpPose), false, 24
end

ACTION.DivineLattice = function(u, w)
	local sk = C.Skills.DivineLattice
	local w2 = w + sk.waveDelay
	local total = w2 + 0.7
	if u >= total then return nil end
	local p = evalKeys({
		{ time = 0, pose = P.Idle },
		{ time = w * 0.5, pose = P.Curl, ease = "outCubic" },
		{ time = w - HOLD, pose = deeper(P.Curl, P.FlingR, 0.1), ease = "smooth" },
		{ time = w, pose = P.FlingR, ease = "inQuad" },
		{ time = w2 - HOLD, pose = deeper(P.FlingR, P.FlingL, 0.1), ease = "outCubic" },
		{ time = w2, pose = P.FlingL, ease = "inQuad" },
		{ time = w2 + 0.36, pose = deeper(P.FlingL, P.FlingR, 0.06), ease = "outCubic" },
		{ time = total, pose = P.Idle, ease = "smooth" },
	}, u, lerpPose)
	return p, false, math.max(snapSpeed(u, w), snapSpeed(u, w2))
end

-- ulti: uzun gərginlik, sonra oraqla birgə soldan sağa tam dönüş
ACTION.DivineScythe = function(u, w)
	local total = w + 1.25
	if u >= total then return nil end
	local p = evalKeys({
		{ time = 0, pose = P.Idle },
		{ time = w * 0.2, pose = P.Curl, ease = "outCubic" },
		{ time = w * 0.55, pose = P.ScytheUp, ease = "smooth" },
		{ time = w, pose = deeper(P.ScytheUp, P.ScytheCut, 0.06), ease = "smooth" },
		{ time = w + 0.35, pose = P.ScytheCut, ease = "outQuad" },
		{ time = w + 0.8, pose = deeper(P.ScytheCut, P.ScytheUp, 0.04), ease = "outCubic" },
		{ time = total, pose = P.Idle, ease = "smooth" },
	}, u, lerpPose)
	if u > w * 0.55 and u < w then p = tremorPose(p, u, 0.022 * clamp01((u - w * 0.55) / (w * 0.45))) end
	return p, false, (u >= w and u <= w + 0.35) and 46 or 20
end

-- a.n = neçənci atış (hər 0.2 s yeni hadisə gəlir): 2 atış bir əl, sonra o biri əl; hər atışda kiçik geri təpmə
ACTION.HuntingKi = function(u, w, a)
	local total = w + 0.42
	if u >= total then return nil end
	local n = (a and a.n) or 1
	local cast = math.floor((n - 1) / 2) % 2 == 0 and P.CastR or P.CastL
	if u > w then return lerpPose(cast, P.Idle, Ease.smooth((u - w) / 0.42)), false, 18 end
	local kick = math.max(0, 1 - u / 0.16)
	local p = table.clone(cast)
	p.root = p.root + V(0, 0, 0.22 * kick)
	p.chest = p.chest + V(0.12 * kick, 0, 0)
	return p, false, 22
end

---------------------------------------------------------------- boss modeli
local boss = nil

local function destroyBoss()
	ClashGrip.stop()
	if boss then boss.model:Destroy() end
	boss = nil
end

local function emitter(parent: Instance, props: { [string]: any }): ParticleEmitter
	local pe = Instance.new("ParticleEmitter")
	pe.LightEmission = 1
	for k, v in pairs(props) do (pe :: any)[k] = v end
	pe.Parent = parent
	return pe
end

local ROSE_AURA = C.Colors.Rose or ROSE
local function buildBoss(cf: CFrame, blink: number, stage: number)
	-- Stage 2 = Super Saiyan Rose (çəhrayı saç, çəhrayı aura)
	local m = stage == 2 and Models.GokuBlackRose(cf, 1) or Models.GokuBlack(cf, 1)
	-- Ki Blade: sağ əlin uzantısı (6-hissəli MeshPart modeldə UArmR, klassik rigdə LArmR)
	local bladeBone = m:FindFirstChild("right_arm_geom", true) and "UArmR" or "LArmR"
	local blades = {}
	for i, spec in ipairs({ { BLADE, V(0.16, 5.2, 0.62), 0.1 }, { WHITE, V(0.07, 4.9, 0.2), 0 }, { KI, V(0.3, 5.5, 0.95), 0.6 } }) do
		local b = Instance.new("Part")
		b.Name = "KiBlade" .. i
		b.Anchored = true
		b.CanCollide = false
		b.CanQuery = false
		b.CanTouch = false
		b.CastShadow = false
		b.Material = Enum.Material.Neon
		b.Color = spec[1]
		b.Size = spec[2]
		b.CFrame = cf * CFrame.new(1.33, 2.0 - spec[2].Y / 2, -0.05)
		b.Transparency = 1
		b:SetAttribute("Bone", bladeBone)
		b:SetAttribute("On", spec[3])
		b.Parent = m
		table.insert(blades, b)
	end
	m:ScaleTo(SCALE)
	m.Parent = workspace
	local poser = Models.Poser(m)
	local palms = {}
	for _, d in ipairs(m:GetDescendants()) do
		if d:IsA("BasePart") and d.Name == "Palm" then table.insert(palms, d) end
	end
	local root = m.PrimaryPart :: BasePart
	local att = Instance.new("Attachment")
	att.Position = V(0, -2, 0)
	att.Parent = root
	local aura = emitter(att, {
		Color = stage == 2 and ColorSequence.new(ROSE_AURA, RGB(255, 220, 240)) or ColorSequence.new(KI, KI_DARK), Size = NumberSequence.new({ NumberSequenceKeypoint.new(0, 5), NumberSequenceKeypoint.new(1, 0) }),
		Transparency = NumberSequence.new(0.5, 1), Lifetime = NumberRange.new(0.45, 0.8), Speed = NumberRange.new(5, 11),
		EmissionDirection = Enum.NormalId.Top, SpreadAngle = Vector2.new(30, 30), Rate = 16, RotSpeed = NumberRange.new(-90, 90),
	})
	local auraRage = emitter(att, {
		Color = ColorSequence.new(ROSE, RGB(50, 8, 44)), Size = NumberSequence.new({ NumberSequenceKeypoint.new(0, 7.5), NumberSequenceKeypoint.new(1, 0) }),
		Transparency = NumberSequence.new(0.2, 1), Lifetime = NumberRange.new(0.45, 0.9), Speed = NumberRange.new(10, 20),
		EmissionDirection = Enum.NormalId.Top, SpreadAngle = Vector2.new(40, 40), Rate = 0, RotSpeed = NumberRange.new(-180, 180),
	})
	local light = Instance.new("PointLight")
	light.Color = KI
	light.Range = 30
	light.Brightness = 0.5
	light.Shadows = false
	light.Parent = root
	CombatFx.setBossModel(m)
	boss = {
		model = m, poser = poser, root = root, blades = blades, palms = palms, cf = cf, blink = blink,
		aura = aura, auraRage = auraRage, light = light, cur = table.clone(P.Idle), action = nil,
		dash = nil, dashEnd = 0, raging = false, grow = 1, phase = "Fight", phaseT = os.clock(), stage = stage,
	}
end

local function palm(i: number): Vector3
	if boss and boss.palms[i] then return boss.palms[i].Position end
	return boss and (boss.cf * CFrame.new(0, 4 * SCALE, -2)).Position or ZERO
end
local function handsPoint(): Vector3
	if boss and #boss.palms >= 2 then return (palm(1) + palm(2)) / 2 end
	return palm(1)
end
local function chestPoint(): Vector3
	return boss and (boss.cf * CFrame.new(0, 4.6 * SCALE * boss.grow, -0.5)).Position or ZERO
end
local function aboveHead(): Vector3
	return boss and (boss.cf * CFrame.new(0, 9.5 * SCALE * boss.grow, 0)).Position or ZERO
end

---------------------------------------------------------------- VFX əsasları
local function debris(pos: Vector3, r: number, color: Color3)
	local crack = part(KI_DARK, V(0.12, r * 2.1, r * 2.1), CFrame.new(pos.X, pos.Y - 0.75, pos.Z) * AXIS_Y, { Shape = CYL, Material = Enum.Material.Slate, Transparency = 0.2 })
	local glowRing = part(color, V(0.14, r * 2.2, r * 2.2), CFrame.new(pos.X, pos.Y - 0.72, pos.Z) * AXIS_Y, { Shape = CYL, Transparency = 0.45 })
	local column = part(color, V(r * 0.5, r * 0.5, r * 0.5), CFrame.new(pos), { Shape = CYL, Transparency = 0.25 })
	local shards = {}
	for _ = 1, math.clamp(math.floor(r / 1.6), 3, 12) do
		local a = math.random() * math.pi * 2
		local sz = 0.5 + math.random() * r * 0.08
		local rock = part(math.random() < 0.6 and RGB(64, 52, 60) or color, V(sz, sz, sz), CFrame.new(pos), { Material = math.random() < 0.6 and Enum.Material.Slate or Enum.Material.Neon })
		table.insert(shards, { p = rock, v = V(math.cos(a) * (12 + math.random() * r), 25 + math.random() * 32, math.sin(a) * (12 + math.random() * r)), spin = V(math.random(), math.random(), math.random()) * 12 })
	end
	local t0, last = os.clock(), os.clock()
	addLive(function()
		local t = os.clock()
		local dt = t - last
		last = t
		local u = t - t0
		if u >= 1.6 then
			crack:Destroy(); glowRing:Destroy(); column:Destroy()
			for _, s in ipairs(shards) do s.p:Destroy() end
			return false
		end
		crack.Transparency = 0.2 + 0.8 * clamp01((u - 0.8) / 0.8)
		glowRing.Transparency = 0.45 + 0.55 * clamp01(u / 0.6)
		local ck = clamp01(u / 0.4)
		local h = r * 3.8 * ease(ck)
		column.Size = V(h, r * 0.6 * (1 - ck) + 0.1, r * 0.6 * (1 - ck) + 0.1)
		column.CFrame = CFrame.new(pos + V(0, h / 2, 0)) * AXIS_Y
		column.Transparency = 0.25 + 0.75 * ck
		for _, s in ipairs(shards) do
			s.v += V(0, -110 * dt, 0)
			s.p.CFrame = (s.p.CFrame + s.v * dt) * CFrame.Angles(s.spin.X * dt, s.spin.Y * dt, s.spin.Z * dt)
			s.p.Transparency = clamp01((u - 1.1) / 0.5)
		end
		return true
	end)
end

local function shockwave(pos: Vector3, r: number, color: Color3, dur: number?, heavy: boolean?)
	BossFx.shockwaveStack(pos, r, color, WHITE, dur, heavy)
end

-- Black-in Ki partlayışı: çoxqatlı anime partlayış + şimşəklər + şok dalğası + optional impact frame
local function explosion(pos: Vector3, r: number, color: Color3, noLight: boolean?, noDebris: boolean?, impact: string?)
	BossFx.enhancedExplosion(pos, r, color, WHITE, KI_DARK, { noLight = noLight, noDebris = noDebris, impact = impact }, live)
end

-- zona = qırmızı kontur xətti + çox şəffaf qırmızı disk (bütün bosslar eyni)
local TELE_RED = RGB(255, 35, 35)
local function rimLine(p: BasePart, r: number)
	local a = Instance.new("CylinderHandleAdornment")
	a.Adornee = p
	a.Radius = r
	a.InnerRadius = math.max(0, r - math.clamp(r * 0.04, 0.25, 0.7))
	a.Height = 0.14
	a.CFrame = CFrame.Angles(0, math.pi / 2, 0)
	a.Color3 = TELE_RED
	a.Transparency = 0.1
	a.Parent = p
end

local function boxLines(base: CFrame, w: number, len: number): { BasePart }
	local t = math.clamp(w * 0.06, 0.25, 0.6)
	return {
		part(TELE_RED, V(t, 0.27, len), base * CFrame.new(-w / 2, 0, -len / 2), { Transparency = 0.1 }),
		part(TELE_RED, V(t, 0.27, len), base * CFrame.new(w / 2, 0, -len / 2), { Transparency = 0.1 }),
		part(TELE_RED, V(w, 0.27, t), base * CFrame.new(0, 0, -len), { Transparency = 0.1 }),
		part(TELE_RED, V(w, 0.27, t), base, { Transparency = 0.1 }),
	}
end

-- yerdə zona: qırmızı kontur + dolan şəffaf hissə
local function circleTelegraph(c: Vector3, r: number, t0: number, t1: number, _color: Color3)
	local edge = part(TELE_RED, V(0.2, r * 2, r * 2), CFrame.new(c + V(0, 0.22, 0)) * AXIS_Y, { Shape = Enum.PartType.Cylinder, Transparency = 0.88 })
	local fill = part(TELE_RED, V(0.25, 0.1, 0.1), CFrame.new(c + V(0, 0.25, 0)) * AXIS_Y, { Shape = Enum.PartType.Cylinder, Transparency = 0.8 })
	rimLine(edge, r)
	addLive(function(n)
		local k = (n - t0) / math.max(0.05, t1 - t0)
		if k >= 1 then edge:Destroy(); fill:Destroy(); return false end
		local d = math.max(0.1, r * 2 * clamp01(k))
		fill.Size = V(0.25, d, d)
		edge.Transparency = 0.86 + 0.06 * math.sin(os.clock() * 16)
		return true
	end)
end

local function ringTelegraph(c: Vector3, r0: number, r1: number, t0: number, t1: number, _color: Color3)
	local outer = part(TELE_RED, V(0.2, r1 * 2, r1 * 2), CFrame.new(c + V(0, 0.22, 0)) * AXIS_Y, { Shape = Enum.PartType.Cylinder, Transparency = 0.88 })
	local inner = part(RGB(30, 20, 30), V(0.24, r0 * 2, r0 * 2), CFrame.new(c + V(0, 0.24, 0)) * AXIS_Y, { Shape = Enum.PartType.Cylinder, Transparency = 0.75, Material = Enum.Material.SmoothPlastic })
	local wave = part(TELE_RED, V(0.3, r0 * 2, r0 * 2), CFrame.new(c + V(0, 0.2, 0)) * AXIS_Y, { Shape = Enum.PartType.Cylinder, Transparency = 0.8 })
	rimLine(outer, r1)
	rimLine(inner, r0)
	addLive(function(n)
		local k = (n - t0) / math.max(0.05, t1 - t0)
		if k >= 1 then outer:Destroy(); inner:Destroy(); wave:Destroy(); return false end
		local d = (r0 + (r1 - r0) * clamp01(k)) * 2
		wave.Size = V(0.3, d, d)
		outer.Transparency = 0.86 + 0.06 * math.sin(os.clock() * 16)
		return true
	end)
end

local function lineTelegraph(o: Vector3, d: Vector3, len: number, w: number, t0: number, t1: number, _color: Color3)
	local base = CFrame.lookAt(o + V(0, 0.25, 0), o + V(0, 0.25, 0) + d)
	local edge = part(TELE_RED, V(w, 0.2, len), base * CFrame.new(0, 0, -len / 2), { Transparency = 0.88 })
	local fill = part(TELE_RED, V(w * 0.9, 0.25, 0.1), base, { Transparency = 0.8 })
	local lines = boxLines(base, w, len)
	addLive(function(n)
		local k = (n - t0) / math.max(0.05, t1 - t0)
		if k >= 1 then
			edge:Destroy(); fill:Destroy()
			for _, p in ipairs(lines) do p:Destroy() end
			return false
		end
		local l = math.max(0.1, len * clamp01(k))
		fill.Size = V(w * 0.9, 0.25, l)
		fill.CFrame = base * CFrame.new(0, 0, -l / 2)
		edge.Transparency = 0.86 + 0.06 * math.sin(os.clock() * 16)
		return true
	end)
end

-- uçan Ki kürəsi: grow-a qədər əldə böyüyür, sonra hədəfə uçur (Trail + orbiting halo)
local function projectile(fromFn: () -> Vector3, to: Vector3, t1: number, size: number, color: Color3, grow: number)
	BossFx.enhancedProjectile(fromFn, to, grow - 0.35, t1, size, color, WHITE, KI_DARK, grow, live)
end

-- windup: spiral enerji axınları + implosion halqalar + çatırdayan şimşəklər
local function charge(fromFn: () -> Vector3, t0: number, t1: number, size: number, color: Color3)
	BossFx.enhancedCharge(fromFn, t0, t1, size, color, WHITE, KI_DARK, live, function() return boss ~= nil end)
end

-- Black Kamehameha şüası: qara qabıq + bənövşəyi + ağ nüvə + spiral helix + şimşəklər + çıxış halqaları
local function kameBeam(fromFn: () -> Vector3, to: Vector3, w: number, dur: number)
	local col = (boss and boss.stage == 2) and ROSE or KI
	BossFx.enhancedBeam(fromFn, to, w, col, WHITE, KI_DARK, dur, live)
end

-- Ki Blade yarımay dalğası: ikiqat parlaq kəsik + qığılcımlar + yerdə yanıq iz
local function crescentWave(o: Vector3, d: Vector3, len: number, w: number, dur: number)
	BossFx.slashWave(o, d, len, w, BLADE, WHITE, KI_DARK, dur, live)
end

-- qılınc yelləməsi: ikiqat hamar parlayan qövs
local function swingArc(cf: CFrame, radius: number, fromA: number, toA: number, tilt: number)
	BossFx.swingSlash(cf, radius, fromA, toA, tilt, BLADE, WHITE, 0.44, live)
end

-- Divine Burst / Wrath günbəzi (çəhrayı ForceField kürəsi)
local function domeBurst(c: Vector3, t0: number, t1: number, rMax: number)
	local shell = part(ROSE, V(1, 1, 1), CFrame.new(c), { Shape = BALL, Material = Enum.Material.ForceField, Transparency = 0.05 })
	local glow = part(KI, V(1, 1, 1), CFrame.new(c), { Shape = BALL, Transparency = 0.78 })
	addLive(function(n)
		if n >= t1 + 0.4 then shell:Destroy(); glow:Destroy(); return false end
		local d = n < t0 and 8 or 8 + (rMax * 2 - 8) * (1 - (1 - clamp01((n - t0) / math.max(0.05, t1 - t0))) ^ 2)
		local fade = clamp01((n - t1) / 0.4)
		shell.Size = V(d, d, d)
		shell.Transparency = 0.05 + 0.95 * fade
		glow.Size = V(d, d, d) * 0.97
		glow.Transparency = 0.78 + 0.22 * fade
		return true
	end)
end

-- şimşək (Divine Wrath): sinə ətrafında qırıq-qırıq çəhrayı/qara xətlər
local function lightning(p0: Vector3, size: number)
	local dir = V(math.random() - 0.5, math.random(), math.random() - 0.5).Unit
	for _ = 1, 4 do
		dir = (dir + V(math.random() - 0.5, math.random() - 0.5, math.random() - 0.5)).Unit
		local p1 = p0 + dir * (size * (0.4 + math.random() * 0.6))
		local seg = part(math.random() < 0.55 and ROSE or WHITE, V(0.18, 0.18, (p1 - p0).Magnitude), CFrame.lookAt((p0 + p1) / 2, p1))
		Debris:AddItem(seg, 0.08)
		p0 = p1
	end
end

---------------------------------------------------------------- Instant Transmission: siluet + dash
-- yüngül siluet (7 hissə) — tez-tez yaranır
local function ghostAt(cf: CFrame, s: number, dur: number, color: Color3?)
	local col = color or KI
	local lean = cf * CFrame.Angles(math.rad(-28), 0, 0)
	local g = {
		part(col, V(2.3, 2.6, 1.2) * s, lean * CFrame.new(0, 4.5 * s, 0), { Transparency = 0.45 }),
		part(col, V(1.5, 1.5, 1.5) * s, lean * CFrame.new(0, 6.1 * s, 0), { Shape = BALL, Transparency = 0.45 }),
		part(KI_DARK, V(1.8, 1.3, 1.6) * s, lean * CFrame.new(0, 6.7 * s, 0.25 * s), { Transparency = 0.45 }), -- saç
		part(col, V(0.75, 2.4, 0.75) * s, lean * CFrame.new(-1.4 * s, 4.1 * s, 0.7 * s) * CFrame.Angles(math.rad(-50), 0, 0), { Transparency = 0.55 }),
		part(col, V(0.75, 2.4, 0.75) * s, lean * CFrame.new(1.4 * s, 4.1 * s, 0.7 * s) * CFrame.Angles(math.rad(-50), 0, 0), { Transparency = 0.55 }),
		part(col, V(0.9, 2.6, 0.9) * s, cf * CFrame.new(-0.55 * s, 1.6 * s, 0.9 * s) * CFrame.Angles(math.rad(30), 0, 0), { Transparency = 0.55 }),
		part(col, V(0.9, 2.6, 0.9) * s, cf * CFrame.new(0.55 * s, 1.9 * s, 0.5 * s) * CFrame.Angles(math.rad(15), 0, 0), { Transparency = 0.55 }),
	}
	local t0 = os.clock()
	addLive(function()
		local k = (os.clock() - t0) / dur
		if k >= 1 then
			for _, p in ipairs(g) do p:Destroy() end
			return false
		end
		for _, p in ipairs(g) do p.Transparency = 0.45 + 0.55 * k end
		return true
	end)
end

local function onBlink(fromCF: CFrame, toCF: CFrame)
	local p0, p1 = fromCF.Position, toCF.Position
	local dist = (p1 - p0).Magnitude
	if dist < 2 then return end
	local s = SCALE * (boss and boss.grow or 1)
	ghostAt(fromCF, s, 0.5)
	local h = V(0, 4.5 * s, 0)
	local streak = part(KI, V(2.6, 2.6, dist), CFrame.lookAt((p0 + p1) / 2 + h, p1 + h), { Transparency = 0.25 })
	local white = part(WHITE, V(0.9, 0.9, dist), streak.CFrame, { Transparency = 0.05 })
	local ground = part(KI, V(3.4, 0.2, dist), CFrame.lookAt((p0 + p1) / 2 + V(0, 0.25, 0), p1 + V(0, 0.25, 0)), { Transparency = 0.35 })
	local flash = part(WHITE, V(1, 1, 1), CFrame.new(p0 + h), { Shape = BALL, Transparency = 0.1 })
	shockwave(p0 + V(0, 0.6, 0), 10, KI, 0.3)
	local dur = math.clamp(dist / 520, 0.05, 0.14)
	task.delay(dur, function()
		shockwave(p1 + V(0, 0.6, 0), 14, ROSE, 0.35)
		if dist > 25 then debris(p1 + V(0, 1, 0), 5, KI) end
		shakeNear(p1, 55, 1.1, 0.3)
	end)
	local t0 = os.clock()
	addLive(function()
		local k = (os.clock() - t0) / 0.5
		if k >= 1 then
			streak:Destroy(); white:Destroy(); flash:Destroy(); ground:Destroy()
			return false
		end
		local th = 2.6 * (1 - k)
		streak.Size = V(th + 0.1, th + 0.1, dist)
		streak.Transparency = 0.25 + 0.75 * k
		white.Transparency = 0.05 + 0.95 * k
		ground.Transparency = 0.35 + 0.65 * k
		local d = 3 + 16 * k
		flash.Size = V(d, d, d)
		flash.Transparency = 0.1 + 0.9 * k
		return true
	end)
end

---------------------------------------------------------------- boss addımı
local function stepBoss(anchor: BasePart, dt: number)
	local t = os.clock()
	local groundCF = anchor.CFrame * CFrame.new(0, -7, 0)
	local blink = anchor:GetAttribute("Blink") or 0
	if not boss then
		buildBoss(groundCF, blink, anchor:GetAttribute("Stage") or 1)
	end
	-- teleport -> ildırım sürətli dash
	if blink ~= boss.blink then
		boss.blink = blink
		local from = boss.dash and boss.dash.to or boss.cf
		local dist = (groundCF.Position - from.Position).Magnitude
		pcall(onBlink, from, groundCF)
		local dir = groundCF.Position - from.Position
		local look = dir.Magnitude > 0.5 and CFrame.lookAt(from.Position, from.Position + V(dir.X, 0, dir.Z)) or from
		boss.dash = { from = look, to = groundCF, t0 = t, dur = math.clamp(dist / 520, 0.05, 0.14), lastGhost = 0 }
	end
	if boss.dash then
		local d = boss.dash
		local k = clamp01((t - d.t0) / d.dur)
		local pos = d.from.Position:Lerp(d.to.Position, 1 - (1 - k) ^ 3)
		boss.cf = CFrame.new(pos) * d.from.Rotation
		if t - d.lastGhost > 0.025 then
			d.lastGhost = t
			ghostAt(boss.cf, SCALE * boss.grow, 0.3)
		end
		if k >= 1 then
			boss.cf = CFrame.new(d.to.Position) * d.to.Rotation
			boss.dash = nil
			boss.dashEnd = t
		end
	else
		boss.cf = boss.cf:Lerp(groundCF, 1 - math.exp(-16 * dt))
	end

	local n = now()
	boss.raging = n < (anchor:GetAttribute("RageUntil") or 0)
	local phase = anchor:GetAttribute("Phase") or "Fight"
	if phase ~= boss.phase then
		boss.phase = phase
		boss.phaseT = t
	end

	-- hədəf poza
	local target, bladeOn, blendSpd = nil, false, 20
	if boss.phase == "Defeated" then
		target = P.Kneel
	elseif anchor:GetAttribute("ClashTarget") then
		-- boğma: sağ əl düz irəli-yuxarı (oyunçunu boğazından qaldırır), sol yumruq belində
		local c = P.Choke
		target = table.clone(c)
		target.head = c.head + V(math.sin(t * 3) * 0.05, math.sin(t * 1.7) * 0.08, 0)
	elseif boss.dash then
		target = P.Dash
		blendSpd = 34
	elseif boss.action then
		local a = boss.action
		local fn = ACTION[a.name]
		if fn then
			local sp
			target, bladeOn, sp = fn(n - a.start, a.windup, a)
			blendSpd = sp or 24
		end
		if not target then boss.action = nil end
	end
	if not target then
		target = boss.raging and lerpPose(P.Idle, P.Laugh, 0.3) or P.Idle
	end
	-- rəvan keçid (hit-stop zamanı poza anlıq donur = anime zərbə ağırlığı)
	if not (boss.hitStopUntil and t < boss.hitStopUntil) then
		local k = 1 - math.exp(-blendSpd * dt)
		local cur = boss.cur
		-- tam dövrədən sonra geri fırlanmasın: bucaq hədəfə ən yaxın dövrəyə keçirilir
		local turns = math.round((target.rootR.Y - cur.rootR.Y) / (math.pi * 2))
		if turns ~= 0 then cur.rootR += V(0, turns * math.pi * 2, 0) end
		for _, f in ipairs(FIELDS) do
			cur[f] = cur[f]:Lerp(target[f], k)
		end
	end
	local p = table.clone(boss.cur)
	p.chest = p.chest + V(math.sin(t * 1.8) * 0.025, 0, 0)
	if boss.raging then
		p.chest = p.chest + V(math.noise(t * 14, 1) * 0.06, math.noise(t * 13, 2) * 0.04, 0)
		p.head = p.head + V(math.noise(t * 14, 3) * 0.06, 0, 0)
	end

	-- ölçü: öldürmələrlə böyümə (server "Size") × Divine Wrath (tutanda yalnız Size — server əlin yerini belə hesablayır)
	local clashing = anchor:GetAttribute("ClashTarget") ~= nil
	local rageMult = (boss.raging and boss.phase == "Fight" and not clashing) and (C.Rage.sizeMult or 1.15) or 1
	local wantGrow = (anchor:GetAttribute("Size") or 1) * rageMult
	boss.grow += (wantGrow - boss.grow) * (1 - math.exp(-(clashing and 20 or 4) * dt))
	local hover = boss.phase == "Defeated" and 0 or 0.35 * SCALE * boss.grow * (clashing and 1 or (1 + math.sin(t * 2.3) * 0.12))
	local gs = SCALE * boss.grow
	local base = boss.cf * CFrame.new(p.root * gs + V(0, hover + 3 * gs, 0)) * CFrame.Angles(p.rootR.X, 0, p.rootR.Z) * CFrame.Angles(0, p.rootR.Y, 0) * CFrame.new(0, -3 * gs, 0)
	local m = boss.model
	if math.abs(m:GetScale() - SCALE * boss.grow) > 0.01 then
		-- ölçü dəyişəndə Poser-i yenidən tut (rest pozada, pivot ayaq altında)
		boss.poser.Apply(Rig.RestPose(), boss.cf)
		boss.root.CFrame = boss.cf * CFrame.new(0, ROOT_Y * m:GetScale(), 0)
		m:ScaleTo(SCALE * boss.grow)
		boss.poser = Models.Poser(m)
	end
	boss.poser.Apply(p, base)
	ClashGrip.update(m, SCALE * boss.grow, anchor, dt) -- boğma: əl boyunda, oyunçu çırpınır
	boss.root.CFrame = base * CFrame.new(0, ROOT_Y * SCALE * boss.grow, 0)

	-- qılınc
	for _, b in ipairs(boss.blades) do
		local want = bladeOn and (b:GetAttribute("On") or 0) or 1
		if math.abs(b.Transparency - want) > 0.01 then
			b.Transparency = b.Transparency + (want - b.Transparency) * math.min(1, dt * 25)
		end
	end
	-- aura / işıq
	local defeated = boss.phase == "Defeated"
	boss.aura.Rate = defeated and 0 or (boss.raging and 34 or 16)
	boss.auraRage.Rate = (boss.raging and not defeated) and 55 or 0
	boss.light.Color = (boss.raging or boss.stage == 2) and ROSE or KI
	boss.light.Brightness = defeated and 0.3 or (boss.raging and 1.1 or 0.5) -- açıq rəngli mesh model güclü işıqda ağarırdı
	if boss.raging and not defeated and math.random() < dt * 16 then
		lightning(chestPoint() + V(math.random() - 0.5, math.random() - 0.3, math.random() - 0.5) * 6 * SCALE * 0.5, 2.5 * SCALE)
	end
end

---------------------------------------------------------------- skill hadisəsi
local function knock(c: Vector3, r: number, force: number)
	if player:GetAttribute("GodMode") == true then return end
	local rr = myRoot()
	if not rr then return end
	local out = V(rr.Position.X - c.X, 0, rr.Position.Z - c.Z)
	if out.Magnitude > r then return end
	out = out.Magnitude > 0.1 and out.Unit or V(0, 0, 1)
	-- kraterin kənarındadırsa çölə deyil, içəriyə itələ (xəritədən atılmasın)
	local fz = workspace:FindFirstChild("BlackGokuArena")
	fz = fz and fz:FindFirstChild("FightZone")
	local org = fz and fz:FindFirstChild("FightOrigin") :: BasePart?
	local up = player:GetAttribute("Flying") and 0 or 40
	if org then
		local rel = V(rr.Position.X - org.Position.X, 0, rr.Position.Z - org.Position.Z)
		if rel.Magnitude > (C.KnockEdge or 170) and out:Dot(rel.Unit) > 0 then
			out = (out - rel.Unit * 2 * out:Dot(rel.Unit)).Unit
			force *= 0.6
		end
	end
	rr.AssemblyLinearVelocity = out * force + V(0, up, 0)
end

---------------------------------------------------------------- ULTİ: Divine Scythe (Rose)
-- yarım-arena xəbərdarlığı (sektorlar bir tərəfdən o biri tərəfə dolur) + "təhlükəsiz" ağ xətt (bossun arxası),
-- əlində nəhəng Ki scythe, windup boyu güclənən silkələnmə, sonra yarımdairə süpürgə kəsiyi. Yerdə iz / qırıq yoxdur.
local function divineScythe(data, sk)
	local s = data.shapes and data.shapes[1]
	if not s or s.kind ~= "half" then return end
	local c, d, r, t0, t1 = s.c, s.d, s.r, data.start, s.t
	local anchor = findAnchor()
	local show = inFight(anchor)
	if show then
		-- böyük ulti banneri
		warnTok += 1
		local my = warnTok
		warnLbl.Size = UDim2.new(0.6, 0, 0, 64)
		warnLbl.Text = "☠  ULTIMATE — DIVINE SCYTHE  ☠\nGET BEHIND HIM!"
		warnLbl.TextColor3 = ROSE
		warnLbl.TextTransparency = 0
		warnStroke.Transparency = 0
		task.delay(math.max(0.5, t1 - now()), function()
			if warnTok ~= my then return end
			TweenService:Create(warnLbl, TweenInfo.new(0.4), { TextTransparency = 1 }):Play()
			TweenService:Create(warnStroke, TweenInfo.new(0.4), { Transparency = 1 }):Play()
			task.delay(0.45, function()
				if warnTok == my then warnLbl.Size = UDim2.new(0.5, 0, 0, 30) end
			end)
		end)
	end

	-- yarım-arena telegraph: N sektor + bossun arxası ilə sərhəd xətti
	local base = math.atan2(d.Z, d.X)
	local N = 36
	local w = 2 * r * math.sin(math.pi / N / 2) * 1.1
	local sectors = {}
	for i = 0, N - 1 do
		local a = base - math.pi / 2 + (i + 0.5) * math.pi / N
		local dir = V(math.cos(a), 0, math.sin(a))
		local mid = c + dir * (r / 2) + V(0, 0.24, 0)
		sectors[i + 1] = part(TELE_RED, V(w, 0.2, r), CFrame.lookAt(mid, mid + dir), { Transparency = 0.88 })
	end
	local right = V(-d.Z, 0, d.X)
	local lp = c + V(0, 0.32, 0)
	local edge = part(TELE_RED, V(1.4, 0.3, r * 2), CFrame.lookAt(lp, lp + right), { Transparency = 0.1 })
	addLive(function(n)
		local k = (n - t0) / math.max(0.05, t1 - t0)
		if k >= 1 then
			for _, p in ipairs(sectors) do p:Destroy() end
			edge:Destroy()
			return false
		end
		local pulse = 0.5 + 0.5 * math.sin(os.clock() * (8 + 18 * k))
		for i, p in ipairs(sectors) do
			local filled = (i - 1) / N < k
			p.Transparency = filled and (0.72 + 0.1 * pulse) or (0.88 + 0.06 * pulse)
		end
		edge.Transparency = 0.1 + 0.25 * pulse
		return true
	end)

	-- nəhəng Ki scythe (sağ əldə): sap + qarmaqlı bıçaq, windup-da başın arxasında, zərbədə önündən süpürür
	local S = SCALE * (boss and boss.grow or 1)
	local scy = {}
	local function sp(size: Vector3, color: Color3, tr: number)
		local p = part(color, size * S * 0.55, CFrame.new(c), { Transparency = 1 })
		table.insert(scy, { p = p, tr = tr })
		return p
	end
	local shaftLen = 11
	local shaft = sp(V(0.3, shaftLen, 0.3), RGB(255, 210, 240), 0)
	local shaftGlow = sp(V(0.8, shaftLen + 0.4, 0.8), ROSE, 0.5)
	local blades = {}
	for i = 1, 9 do
		local th = 0.9 * (1 - i / 10) + 0.15
		table.insert(blades, { core = sp(V(0.18, th, 1.0), RGB(255, 235, 248), 0), glow = sp(V(0.5, th + 0.6, 1.1), ROSE, 0.4) })
	end
	for _, e in ipairs(scy) do
		TweenService:Create(e.p, TweenInfo.new(0.4), { Transparency = e.tr }):Play()
	end
	-- scythe-ın CFrame-i: sap +Y boyunca, bıçaq yuxarı ucda irəli qarmaqlanır
	local function placeScythe(cf: CFrame)
		local L = shaftLen * S * 0.55
		shaft.CFrame = cf * CFrame.new(0, L / 2, 0)
		shaftGlow.CFrame = shaft.CFrame
		local R = 3.4 * S * 0.55
		local top = cf * CFrame.new(0, L, 0)
		local center = top * CFrame.new(0, 0, -R)
		local prev = top.Position
		for i, b in ipairs(blades) do
			local th = i / #blades * math.rad(160)
			local p = (center * CFrame.new(0, math.sin(th) * R, math.cos(th) * R)).Position
			local seg = CFrame.lookAt((prev + p) / 2, p, top.UpVector)
			local len = (p - prev).Magnitude + 0.1
			b.core.Size = V(b.core.Size.X, b.core.Size.Y, len)
			b.glow.Size = V(b.glow.Size.X, b.glow.Size.Y, len + 0.2)
			b.core.CFrame, b.glow.CFrame = seg, seg
			prev = p
		end
	end
	local sweepDur = 0.35
	addLive(function(n)
		if n >= t1 + sweepDur + 0.5 or not boss then
			for _, e in ipairs(scy) do e.p:Destroy() end
			return false
		end
		local bcf = boss.cf
		if n < t1 then
			-- windup: başın arxasında, çəpinə qaldırılmış
			local hand = palm(1)
			placeScythe(CFrame.new(hand) * bcf.Rotation * CFrame.Angles(math.rad(-35), 0, math.rad(-20)) * CFrame.new(0, -2 * S * 0.55, 0))
		else
			-- süpürgə: sağdan sola, önündəki yarımdairə boyu üfüqi
			local k = clamp01((n - t1) / sweepDur)
			local a = math.rad(90 - 180 * (1 - (1 - k) ^ 2))
			local chest = (bcf * CFrame.new(0, 4.4 * S, 0)).Position
			placeScythe(CFrame.new(chest) * bcf.Rotation * CFrame.Angles(0, a, 0) * CFrame.Angles(math.rad(-90), 0, 0))
			if n > t1 + sweepDur then
				for _, e in ipairs(scy) do e.p.Transparency = math.min(1, e.p.Transparency + 0.08) end
			end
		end
		return true
	end)

	-- windup: arena silkələnir (getdikcə güclü), scythe-da çəhrayı yüklənmə
	charge(function() return palm(1) end, t0, t1, 7, ROSE)
	addLive(function(n)
		if n >= t1 then return false end
		local k = clamp01((n - t0) / math.max(0.05, t1 - t0))
		if show and math.random() < 0.5 then shake(0.25 + 1.1 * k, 0.15) end
		return true
	end)

	-- zərbə: yarımdairə süpürgə dalğası (2 qövs), ultimate impact frame, güclü silkələnmə, ölçülərarası şimşək — yerdə iz qalmır
	task.delay(math.max(0, t1 - now()), function()
		if boss then boss.hitStopUntil = os.clock() + 0.095 end
		if show then
			shake(3, 1.4)
			BossFx.impactFrame("ultimate", ROSE)
		end
		shockwave(c + V(0, 1.2, 0), r * 0.85, ROSE, 0.65, true)
		BossFx.burstLightning(c + V(0, 8, 0), r * 0.35, 8, ROSE, WHITE, 0.16)
		for ring = 1, 2 do
			local rad = r * (ring == 1 and 0.45 or 0.85)
			local n = 26
			local arcs = {}
			for i = 1, n do
				local a = base + math.pi / 2 - (i - 0.5) / n * math.pi
				local dir = V(math.cos(a), 0, math.sin(a))
				local pos = c + dir * rad + V(0, 6 + ring * 3, 0)
				local len = math.pi * rad / n * 1.25
				local seg = part(i % 4 == 0 and WHITE or ROSE, V(1.5, 8 + ring * 3.5, len), CFrame.lookAt(pos, pos + dir:Cross(Vector3.yAxis)), { Transparency = 1 })
				arcs[i] = seg
			end
			local st = os.clock()
			addLive(function()
				local u = os.clock() - st
				if u > sweepDur + 0.75 then
					for _, p in ipairs(arcs) do p:Destroy() end
					return false
				end
				for i, p in ipairs(arcs) do
					local appear = (i - 1) / n * sweepDur
					p.Transparency = u < appear and 1 or (0.06 + 0.94 * clamp01((u - appear) / 0.65))
				end
				return true
			end)
		end
		-- ön yarıda qısa çəhrayı işıq dalğası (zəmini dəyişmir)
		for i = 0, N - 1 do
			local a = base - math.pi / 2 + (i + 0.5) * math.pi / N
			local dir = V(math.cos(a), 0, math.sin(a))
			local mid = c + dir * (r / 2) + V(0, 0.5, 0)
			local glow = part(ROSE, V(w, 0.3, r), CFrame.lookAt(mid, mid + dir), { Transparency = 0.55 })
			TweenService:Create(glow, TweenInfo.new(0.65), { Transparency = 1 }):Play()
			Debris:AddItem(glow, 0.7)
		end
	end)
end

local function onSkill(data)
	local sk = C.Skills[data.name]
	if not sk or not boss then return end
	local name = data.name
	if name == "DivineScythe" then
		boss.action = { name = name, start = data.start, windup = data.windup }
		divineScythe(data, sk)
		return
	end
	local color = data.rage and ROSE or TELE
	local impact = (data.rage or boss.stage == 2) and ROSE or KI
	local prev = boss.action
	boss.action = { name = name, start = data.start, windup = data.windup, n = (data.sub and prev and prev.name == name) and (prev.n or 1) + 1 or 1 }
	if name == "SorrowSweep" and data.shapes and #data.shapes > 1 then
		-- yalnız bədənin fırlanma tərəfi (kəsiklər hansı tərəfə gedir)
		boss.action.turn = data.shapes[1].d:Cross(data.shapes[2].d).Y >= 0 and 1 or -1
	end
	local anchor = findAnchor()
	local show = inFight(anchor)
	if show and not data.sub then showWarn(data.label or name, data.rage) end
	local isKame = name == "BlackKamehameha" or name == "InstantKamehameha"
	local many = #(data.shapes or {}) > 30 -- Divine Lattice: yüngül partlayışlar

	local HEAVY_HIT = { GodlyCleave = true, DivineBurst = true, JudgmentPulse = true, InstantKamehameha = true, DivineLattice = true }
	local ULT_HIT = { BlackKamehameha = true, FuryBurst = true }
	local LIGHT_HIT = { KiBladeSlash = true, BladeCrescent = true, SorrowSweep = true }
	local hitFired = false

	for idx, s in ipairs(data.shapes or {}) do
		if s.kind == "circle" then
			circleTelegraph(s.c, s.r, data.start, s.t, color)
		elseif s.kind == "ring" then
			ringTelegraph(s.c, s.r0, s.r1, data.start, s.t, color)
		else
			lineTelegraph(s.o, s.d, s.len, s.w, data.start, s.t, color)
		end
		local shape = s
		local isFirst = idx == 1
		task.delay(math.max(0, s.t - now()), function()
			if not hitFired and boss then
				hitFired = true
				if ULT_HIT[name] then
					boss.hitStopUntil = os.clock() + 0.08
				elseif HEAVY_HIT[name] then
					boss.hitStopUntil = os.clock() + 0.055
				elseif LIGHT_HIT[name] then
					boss.hitStopUntil = os.clock() + 0.035
				end
			end
			if shape.kind == "circle" then
				local imp = (isFirst and ULT_HIT[name]) and "ultimate"
					or (isFirst and HEAVY_HIT[name]) and "heavy"
					or nil
				explosion(shape.c + V(0, 1, 0), shape.r, impact, many and math.random() < 0.8, (many and math.random() < 0.7) or (shape.r < 13 and math.random() < 0.5), imp)
				if sk.knockback then knock(shape.c, shape.r, sk.knockback) end
			elseif shape.kind == "ring" then
				local rr = (shape.r0 + shape.r1) / 2
				local cnt = math.clamp(math.floor(2 * math.pi * rr / 16), 6, 16)
				for i = 0, cnt - 1 do
					local a = i / cnt * math.pi * 2
					explosion(shape.c + V(math.cos(a) * rr, 1, math.sin(a) * rr), (shape.r1 - shape.r0) / 2, impact, i % 3 ~= 0, i % 2 == 1)
				end
				shockwave(shape.c + V(0, 1, 0), shape.r1, impact, 0.42, true)
				if isFirst and ULT_HIT[name] then
					BossFx.impactNear(shape.c, shape.r1 * 2.6, "ultimate", impact)
				elseif isFirst and HEAVY_HIT[name] then
					BossFx.impactNear(shape.c, shape.r1 * 2.6, "heavy", impact)
				end
				shakeNear(shape.c, shape.r1 * 2, 2.1, 0.55)
				if sk.knockback then knock(shape.c, shape.r1, sk.knockback) end
			elseif isKame then
				local finish = shape.o + shape.d * shape.len
				local fromFn = name == "BlackKamehameha" and handsPoint or function() return shape.o + V(0, 4.5 * SCALE, 0) end
				kameBeam(fromFn, finish + V(0, 3, 0), shape.w, name == "BlackKamehameha" and 1.15 or 0.75)
				for i = 1, 4 do
					explosion(shape.o + shape.d * (shape.len * i / 5) + V(0, 1, 0), shape.w * 0.45, impact, true, i % 2 == 0)
				end
				local imp = isFirst and (name == "BlackKamehameha" and "ultimate" or "heavy") or nil
				explosion(finish + V(0, 1, 0), shape.w, impact, false, false, imp)
				if show and isFirst then
					BossFx.impactFrame(name == "BlackKamehameha" and "ultimate" or "heavy", impact)
				end
				shakeNear(finish, 140, 2.4, 0.85)
				shake(1.3, 0.55)
			else
				-- qılınc: yarımay dalğası + boyunca kiçik partlayışlar + impact frame
				crescentWave(shape.o, shape.d, shape.len, shape.w, name == "KiBladeSlash" and 0.22 or 0.3)
				for i = 1, 3 do
					explosion(shape.o + shape.d * (shape.len * i / 4) + V(0, 1, 0), shape.w * 0.35, BLADE, true, true)
				end
				if isFirst and HEAVY_HIT[name] then
					BossFx.impactNear(shape.o, 160, "heavy", BLADE)
				elseif isFirst and LIGHT_HIT[name] then
					BossFx.impactNear(shape.o, 130, "light", BLADE)
				end
			end
		end)
	end

	-- skill-ə xas görüntülər
	local w = data.windup
	if name == "KiBladeSlash" then
		charge(function() return palm(1) end, data.start, data.start + w, 2.2, BLADE)
		task.delay(math.max(0, data.start + w - now()), function()
			if boss then swingArc(boss.cf * CFrame.new(0, 4.5 * SCALE, 0), 3.2 * SCALE, 1.3, -1.3, 0.5) end
		end)
	elseif name == "BladeCrescent" then
		charge(function() return palm(1) end, data.start, data.start + w, 2.6, BLADE)
		task.delay(math.max(0, data.start + w - now()), function()
			if boss then swingArc(boss.cf * CFrame.new(0, 4 * SCALE, 0), 3.6 * SCALE, 1.6, -1.6, 0) end
		end)
	elseif name == "GodlyCleave" then
		charge(aboveHead, data.start, data.start + w, 5, BLADE)
		task.delay(math.max(0, data.start + w - now()), function()
			if boss then swingArc(boss.cf * CFrame.new(0, 5 * SCALE, 0) * CFrame.Angles(0, 0, math.pi / 2), 3.6 * SCALE, 1.4, -1.4, 0) end
			shake(1.6, 0.5)
		end)
	elseif name == "TransmissionBarrage" or name == "ShadowDance" then
		charge(function() return palm(1) end, data.start, data.start + w, 2.4, impact)
		charge(function() return palm(2) end, data.start, data.start + w, 2.4, impact)
	elseif name == "KiBlastVolley" then
		for i, s in ipairs(data.shapes) do
			local idx = i % 2 == 0 and 2 or 1
			projectile(function() return palm(idx) end, s.c + V(0, 1, 0), s.t, 2.4, impact, s.t - 0.22)
		end
	elseif name == "BlackKamehameha" then
		charge(handsPoint, data.start, data.start + w, 8, KI)
		shakeNear(data.from, 150, 1, w)
	elseif name == "InstantKamehameha" then
		for _, s in ipairs(data.shapes) do
			local shape = s
			local cs = math.max(now(), shape.t - sk.stagger * 0.55)
			task.delay(math.max(0, cs - now()), function()
				charge(handsPoint, now(), shape.t, 5, ROSE)
			end)
		end
	elseif name == "DivineBurst" or name == "FuryBurst" then
		charge(chestPoint, data.start, data.start + w, name == "FuryBurst" and 16 or 12, ROSE)
		local last = 0
		for _, s in ipairs(data.shapes) do last = math.max(last, s.t) end
		domeBurst(data.from + V(0, 4, 0), data.start + w, last, (sk.rings and sk.rings[#sk.rings][2]) or sk.radius)
		shakeNear(data.from, 160, 1.4, w + 0.4)
	elseif name == "JudgmentPulse" then
		charge(aboveHead, data.start, data.start + w, 12, ROSE)
		shakeNear(data.from, 180, 1.2, w + 0.6)
	elseif name == "SorrowSweep" then
		charge(function() return palm(1) end, data.start, data.start + w, 3, BLADE)
	elseif name == "DivineLattice" then
		charge(chestPoint, data.start, data.start + w, 10, KI)
		shakeNear(data.from, 200, 1, w + 0.8)
	elseif name == "HuntingKi" and data.sub then
		for i, s in ipairs(data.shapes) do
			local idx = i % 2 == 0 and 2 or 1
			projectile(function() return palm(idx) end, s.c + V(0, 1, 0), s.t, 2.8, impact, s.t - 0.25)
		end
	elseif name == "MeteorVolley" then
		charge(aboveHead, data.start, data.start + w, 10, KI)
		for _, s in ipairs(data.shapes) do
			local sky = s.c + V(math.random(-30, 30), 150, math.random(-30, 30))
			projectile(function() return sky end, s.c + V(0, 2, 0), s.t, 5, impact, s.t - 0.6)
		end
	end
end

FX.OnClientEvent:Connect(function(kind: string, data)
	if player:GetAttribute("CutsceneWalk") == 0 then return end -- Rose cutscene-inə baxır
	if kind == "Skill" and type(data) == "table" then
		local ok, err = pcall(onSkill, data)
		if not ok then warn("[BlackGokuBoss] " .. tostring(err)) end
	elseif kind == "Rage" then
		shake(2.5, 1.1)
		if boss then
			local c = chestPoint()
			explosion(c, 20, ROSE, false, false, "ultimate")
			shockwave(boss.cf.Position + V(0, 1, 0), 95, ROSE, 0.65, true)
			BossFx.energyPillar(boss.cf.Position, 14, 150, ROSE, WHITE, 1.0, live)
			BossFx.burstLightning(c, 8 * SCALE, 10, ROSE, WHITE, 0.14)
		end
	elseif kind == "Defeat" then
		shake(2.0, 1.2)
		if boss then
			BossFx.impactNear(boss.cf.Position, 260, "ultimate", ROSE)
			local m = boss.model
			task.delay(2.5, function()
				if not m.Parent then return end
				for _, d in ipairs(m:GetDescendants()) do
					if d:IsA("BasePart") and d.Transparency < 1 then
						TweenService:Create(d, TweenInfo.new(1.6), { Transparency = 1 }):Play()
					end
				end
				if boss and boss.model == m then explosion(chestPoint(), 16, KI, false, false, "heavy") end
			end)
		end
	elseif kind == "Escape" then
		if boss then
			ghostAt(boss.cf, SCALE, 1.2, ROSE)
			explosion(chestPoint(), 10, ROSE, false, true)
		end
	end
end)

---------------------------------------------------------------- Rose yarığı (Phase 2 boyu göydə qalır)
-- server anchor "RiftCF" (krater mərkəzinin 60 stud üstü); toqquşmasız, yalnız görüntü. Cutscene zamanı cutscene özü çəkir.
local rift: Model? = nil
local riftCF: CFrame? = nil
-- bu oyunçu hələ Rose cutscene-inə baxır (başqası skip edib, boss artıq döyüşür): döyüş görüntüsü cutscene-ə qarışmasın
local function watchingCutscene(): boolean
	return player:GetAttribute("CutsceneWalk") == 0
end
local function updateRift(anchor: BasePart?)
	local cf = anchor and anchor:GetAttribute("RiftCF")
	local want = anchor ~= nil and anchor:GetAttribute("Stage") == 2 and anchor:GetAttribute("Phase") ~= "Transform" and not watchingCutscene() and typeof(cf) == "CFrame"
	if want and (not rift or riftCF ~= cf) then
		if rift then rift:Destroy() end
		riftCF = cf
		rift = Models.RoseRift(cf)
		rift.Parent = folder
	elseif not want and rift then
		rift:Destroy()
		rift = nil
		riftCF = nil
	end
end

---------------------------------------------------------------- dövr
RunService.RenderStepped:Connect(function(dt)
	local anchor = findAnchor()
	local r = myRoot()
	pcall(updateRift, anchor)
	if not anchor or not r or (r.Position - anchor.Position).Magnitude > 900 then
		destroyBoss()
	elseif anchor:GetAttribute("Phase") == "Transform" or watchingCutscene() then
		-- Rose transformasiya cutscene-i gedir (BlackGokuRoseCutscene.client.lua öz modelini çəkir)
		destroyBoss()
	else
		-- Stage dəyişibsə (Phase 1 <-> Rose) modeli yenidən qur
		if boss and boss.stage ~= (anchor:GetAttribute("Stage") or 1) then destroyBoss() end
		local ok, err = pcall(stepBoss, anchor, dt)
		if not ok then
			warn("[BlackGokuBoss] " .. tostring(err))
			destroyBoss()
		end
	end
	local n = now()
	for i = #live, 1, -1 do
		local ok, keep = pcall(live[i], n)
		if not ok or not keep then table.remove(live, i) end
	end
end)
