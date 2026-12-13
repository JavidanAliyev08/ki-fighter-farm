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
local Rig = require(Shared:WaitForChild("FighterRig"))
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
local shakes = {}
local function shake(amp: number, dur: number) table.insert(shakes, { os.clock(), amp, dur }) end
local function shakeNear(pos: Vector3, radius: number, amp: number, dur: number)
	local r = myRoot()
	if not r then return end
	local d = (r.Position - pos).Magnitude
	if d < radius then shake(amp * (1 - d / radius * 0.7), dur) end
end
RunService:BindToRenderStep("KFF_BlackGokuShake", Enum.RenderPriority.Camera.Value + 2, function()
	if #shakes == 0 then return end
	local t = os.clock()
	local amp = 0
	for i = #shakes, 1, -1 do
		local s = shakes[i]
		local k = (t - s[1]) / s[3]
		if k >= 1 then table.remove(shakes, i) else amp = math.max(amp, s[2] * (1 - k)) end
	end
	if amp > 0 then
		local cam = workspace.CurrentCamera
		cam.CFrame = cam.CFrame * CFrame.new(math.noise(t * 25, 1) * amp, math.noise(t * 25, 2) * amp, 0) * CFrame.Angles(0, 0, math.noise(t * 20, 3) * amp * 0.025)
	end
end)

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

local FR, FL = J.FootR, J.FootL
local P = {
	Idle = pose({ chest = V(0.04, 0.12, 0), head = V(-0.06, -0.12, 0), uaR = V(0.1, 0, 0.16), laR = V(0.45, 0, 0), uaL = V(-0.1, 0, -0.35), laL = V(1.5, 0, 0.3),
		fR = FR + V(0.05, 0, 0.25), fL = FL + V(-0.05, 0, -0.25) }),
	Dash = pose({ pel = V(0, 0.2, 0), chest = V(-0.55, 0, 0), head = V(0.35, 0, 0), uaR = V(-0.7, 0, 0.4), laR = V(0.35, 0, 0), uaL = V(-0.7, 0, -0.4), laL = V(0.35, 0, 0),
		fR = FR + V(0, 0.7, 1.3), fL = FL + V(0, 1.2, 0.8), frR = V(0.6, 0, 0), frL = V(0.9, 0, 0) }),
	SlashUp = pose({ chest = V(0.15, 0.6, 0), head = V(0, -0.45, 0), uaR = V(2.8, 0, 0.6), laR = V(0.35, 0, 0), uaL = V(0.5, 0, -0.45), laL = V(1.1, 0, 0),
		fR = FR + V(0.2, 0, 0.6), fL = FL + V(-0.1, 0, -0.6) }),
	SlashDown = pose({ pel = V(0, -0.5, 0), chest = V(-0.4, -0.6, 0), head = V(-0.1, 0.35, 0), uaR = V(0.5, 0, -0.9), laR = V(0.15, 0, 0), uaL = V(0.1, 0, -0.6), laL = V(0.4, 0, 0),
		fR = FR + V(0.3, 0, -0.9), fL = FL + V(-0.2, 0, 0.7) }),
	SweepBack = pose({ chest = V(0.05, 0.95, 0), head = V(0, -0.6, 0), uaR = V(1.25, 0, 1.45), laR = V(0.25, 0, 0), uaL = V(0.7, 0, -0.6), laL = V(0.9, 0, 0),
		fR = FR + V(0.3, 0, 0.5), fL = FL + V(-0.2, 0, -0.5) }),
	SweepFront = pose({ pel = V(0, -0.35, 0), chest = V(-0.15, -0.95, 0), head = V(0, 0.5, 0), uaR = V(1.5, 0, -1.1), laR = V(0.1, 0, 0), uaL = V(0.3, 0, -1.0), laL = V(0.3, 0, 0),
		fR = FR + V(0.3, 0, -0.7), fL = FL + V(-0.2, 0, 0.6) }),
	PunchR = pose({ pel = V(0, -0.4, 0), chest = V(-0.2, -0.5, 0), head = V(-0.05, 0.3, 0), uaR = V(1.6, 0, 0.05), laR = V(0.02, 0, 0), uaL = V(0.7, 0, -0.25), laL = V(2.0, 0, 0),
		fR = FR + V(0.2, 0, -0.9), fL = FL + V(-0.1, 0, 0.8) }),
	PunchL = pose({ pel = V(0, -0.4, 0), chest = V(-0.2, 0.5, 0), head = V(-0.05, -0.3, 0), uaL = V(1.6, 0, -0.05), laL = V(0.02, 0, 0), uaR = V(0.7, 0, 0.25), laR = V(2.0, 0, 0),
		fR = FR + V(0.1, 0, 0.8), fL = FL + V(-0.2, 0, -0.9) }),
	KameCharge = pose({ pel = V(0, -0.5, 0), chest = V(0.08, -0.75, 0), head = V(0, 0.6, 0), uaR = V(-0.3, 0, 0.35), laR = V(1.75, 0, -0.25), uaL = V(0.75, 0, -1.05), laL = V(1.5, 0, 0.55),
		fR = FR + V(0.4, 0, 0.9), fL = FL + V(-0.3, 0, -0.9) }),
	KameFire = pose({ pel = V(0, -0.45, 0), chest = V(-0.18, 0.05, 0), head = V(-0.05, 0, 0), uaR = V(1.55, 0, -0.16), laR = V(0.02, 0, 0), uaL = V(1.55, 0, 0.16), laL = V(0.02, 0, 0),
		fR = FR + V(0.4, 0, 0.9), fL = FL + V(-0.3, 0, -0.9) }),
	Crouch = pose({ pel = V(0, -0.85, 0), chest = V(-0.55, 0, 0), head = V(-0.3, 0, 0), uaR = V(1.25, 0, -0.7), laR = V(1.3, 0, 0), uaL = V(1.25, 0, 0.7), laL = V(1.3, 0, 0),
		fR = FR + V(0.45, 0, 0), fL = FL + V(-0.45, 0, 0) }),
	Spread = pose({ pel = V(0, 0.2, 0), chest = V(0.45, 0, 0), head = V(0.55, 0, 0), uaR = V(0.45, 0, 1.55), laR = V(0.15, 0, 0), uaL = V(0.45, 0, -1.55), laL = V(0.15, 0, 0),
		fR = FR + V(0.4, 0, 0), fL = FL + V(-0.4, 0, 0) }),
	Overhead = pose({ pel = V(0, 0.4, 0), chest = V(0.35, 0, 0), head = V(0.3, 0, 0), uaR = V(3.0, 0, -0.25), laR = V(0.25, 0, 0), uaL = V(3.0, 0, 0.25), laL = V(0.25, 0, 0),
		fR = FR + V(0, 0.4, 0.3), fL = FL + V(0, 0.4, -0.3) }),
	Chop = pose({ pel = V(0, -0.7, 0), chest = V(-0.6, 0, 0), head = V(-0.2, 0, 0), uaR = V(0.8, 0, -0.18), laR = V(0.05, 0, 0), uaL = V(0.8, 0, 0.18), laL = V(0.05, 0, 0),
		fR = FR + V(0.3, 0, -0.8), fL = FL + V(-0.3, 0, 0.8) }),
	ThrowUp = pose({ chest = V(0.3, 0, 0), head = V(0.6, 0, 0), uaR = V(2.9, 0, 0.4), laR = V(0.1, 0, 0), uaL = V(2.9, 0, -0.4), laL = V(0.1, 0, 0) }),
	Laugh = pose({ chest = V(0.4, 0, 0), head = V(0.6, 0, 0), uaR = V(0.35, 0, 1.0), laR = V(0.5, 0, 0), uaL = V(0.35, 0, -1.0), laL = V(0.5, 0, 0) }),
	-- server holdCF ilə uyğun: sağ əl (1.3, 6.15, -1.95) nöqtəsində
	Choke = pose({ head = V(0.25, 0.15, 0), uaR = V(2.2, 0, 0.05), laR = V(0, 0, 0), uaL = V(-0.15, 0, -0.3), laL = V(1.4, 0, 0.3),
		fR = FR + V(0.1, 0, 0.35), fL = FL + V(-0.1, 0, -0.35) }),
	Kneel = pose({ pel = V(0, -1.35, 0), chest = V(-0.75, 0, 0), head = V(-0.55, 0, 0), uaR = V(0.1, 0, 0.1), laR = V(0.2, 0, 0), uaL = V(0.7, 0, -0.1), laL = V(0.5, 0, 0),
		fR = FR + V(0, 0, 0.6), fL = FL + V(0, 0, -0.5) }),
}

-- skill animasiyası: u = başlanğıcdan saniyə -> (hədəf poza, qılınc görünür?) ; nil = bitdi
local ACTION = {}
ACTION.KiBladeSlash = function(u, w)
	if u < w then return lerpPose(P.Idle, P.SlashUp, ease(u / (w * 0.6))), true end
	if u < w + 0.55 then return P.SlashDown, true end
end
ACTION.BladeCrescent = function(u, w)
	if u < w then return lerpPose(P.Idle, P.SweepBack, ease(u / (w * 0.6))), true end
	if u < w + 0.6 then return P.SweepFront, true end
end
ACTION.GodlyCleave = function(u, w)
	if u < w then return P.Overhead, true end
	if u < w + 0.7 then return P.Chop, true end
end
local function barrage(sk)
	return function(u, w)
		local after = u - w
		if after < 0 then return lerpPose(P.Idle, P.Crouch, 0.5), false end
		if after < sk.count * sk.stagger + 0.2 then
			local i = math.floor(after / sk.stagger)
			return i % 2 == 0 and P.PunchR or P.PunchL, false
		end
	end
end
ACTION.TransmissionBarrage = barrage(C.Skills.TransmissionBarrage)
ACTION.ShadowDance = barrage(C.Skills.ShadowDance)
ACTION.KiBlastVolley = function(u, w)
	local sk = C.Skills.KiBlastVolley
	if u < w + sk.count * sk.stagger + 0.2 then
		return math.floor(u / 0.07) % 2 == 0 and P.PunchR or P.PunchL, false
	end
end
ACTION.BlackKamehameha = function(u, w)
	if u < w then return P.KameCharge, false end
	if u < w + 1.1 then return P.KameFire, false end
end
ACTION.InstantKamehameha = function(u, w)
	local sk = C.Skills.InstantKamehameha
	local total = w + (sk.count - 1) * sk.stagger + 0.6
	if u >= total then return nil end
	-- hər şüadan əvvəl qısa yükləmə, sonra atəş
	local hitIdx = math.floor((u - w) / sk.stagger + 1)
	local nextHit = w + math.max(0, hitIdx) * sk.stagger
	if u < w or (nextHit - u) < sk.stagger * 0.55 then return P.KameCharge, false end
	return P.KameFire, false
end
ACTION.DivineBurst = function(u, w)
	if u < w then return P.Crouch, false end
	if u < w + 0.9 then return P.Spread, false end
end
ACTION.FuryBurst = ACTION.DivineBurst
ACTION.MeteorVolley = function(u, w)
	local sk = C.Skills.MeteorVolley
	if u < w then return P.ThrowUp, false end
	if u < w + sk.count * sk.stagger + 0.3 then
		return math.floor((u - w) / 0.14) % 2 == 0 and lerpPose(P.ThrowUp, P.PunchR, 0.5) or lerpPose(P.ThrowUp, P.PunchL, 0.5), false
	end
end

-- yeni AoE skill-lər
ACTION.JudgmentPulse = function(u, w)
	local sk = C.Skills.JudgmentPulse
	if u < w then return P.ThrowUp, false end
	if u < w + sk.ringDelay + 0.6 then return P.Spread, false end
end
ACTION.SorrowSweep = function(u, w)
	local sk = C.Skills.SorrowSweep
	if u < w then return P.SweepBack, true end
	if u < w + sk.beams * sk.sweep + 0.3 then
		return math.floor((u - w) / 0.12) % 2 == 0 and P.SweepFront or P.SweepBack, true
	end
end
ACTION.DivineLattice = function(u, w)
	local sk = C.Skills.DivineLattice
	if u < w then return P.Crouch, false end
	if u < w + sk.waveDelay + 0.6 then return P.Spread, false end
end
-- Divine Scythe ultisi: windup-da scythe başın arxasında, sonra önündən süpürür
ACTION.DivineScythe = function(u, w)
	if u < w then return P.SweepBack, false end
	if u < w + 1.0 then return P.SweepFront, false end
end
ACTION.HuntingKi = function(u, w)
	if u < w + 0.3 then
		return math.floor(u / 0.08) % 2 == 0 and P.PunchR or P.PunchL, false
	end
end

---------------------------------------------------------------- boss modeli
local boss = nil

local function destroyBoss()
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
	-- Ki Blade: sağ əlin uzantısı (LArmR sümüyü)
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
		b:SetAttribute("Bone", "LArmR")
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
	light.Brightness = 1.6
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

local function shockwave(pos: Vector3, r: number, color: Color3, dur: number?)
	local d0 = dur or 0.4
	local w = part(color, V(0.5, 1, 1), CFrame.new(pos.X, pos.Y - 0.4, pos.Z) * AXIS_Y, { Shape = CYL, Transparency = 0.2 })
	local w2 = part(WHITE, V(0.6, 1, 1), CFrame.new(pos.X, pos.Y - 0.38, pos.Z) * AXIS_Y, { Shape = CYL, Transparency = 0.5 })
	local t0 = os.clock()
	addLive(function()
		local k = (os.clock() - t0) / d0
		if k >= 1 then w:Destroy(); w2:Destroy(); return false end
		local d = r * 2 * (1 - (1 - k) ^ 2)
		w.Size = V(0.5 + 2.2 * (1 - k), d, d)
		w.Transparency = 0.2 + 0.8 * k
		w2.Size = V(0.6, d * 0.92, d * 0.92)
		w2.Transparency = 0.5 + 0.5 * k
		return true
	end)
end

-- Black-in Ki partlayışı: qara qabıq + bənövşəyi kürə + ağ-çəhrayı nüvə + halqa + qırıqlar
local function explosion(pos: Vector3, r: number, color: Color3, noLight: boolean?, noDebris: boolean?)
	local shell = part(KI_DARK, V(1, 1, 1), CFrame.new(pos), { Shape = BALL, Material = Enum.Material.Glass, Transparency = 0.3 })
	local ball = part(color, V(1, 1, 1), CFrame.new(pos), { Shape = BALL, Transparency = 0.1 })
	local core = part(WHITE, V(1, 1, 1), CFrame.new(pos), { Shape = BALL, Transparency = 0.05 })
	local ring = part(color, V(0.4, 1, 1), CFrame.new(pos + V(0, 0.3, 0)) * AXIS_Y, { Shape = CYL, Transparency = 0.2 })
	if not noDebris then debris(pos, r, color) end
	if r >= 10 then shockwave(pos, r * 1.7, color) end
	local light = Instance.new("PointLight")
	light.Color = color
	light.Range = math.min(60, r * 2.2)
	light.Brightness = noLight and 0 or 6
	light.Enabled = not noLight
	light.Parent = core
	local t0 = os.clock()
	addLive(function()
		local k = (os.clock() - t0) / 0.6
		if k >= 1 then
			shell:Destroy(); ball:Destroy(); core:Destroy(); ring:Destroy()
			return false
		end
		local e = 1 - (1 - k) ^ 3
		local d = r * 2 * (0.3 + 0.85 * e)
		shell.Size = V(d * 1.12, d * 1.12, d * 1.12)
		shell.Transparency = 0.3 + 0.7 * k
		ball.Size = V(d, d, d)
		ball.Transparency = 0.1 + 0.9 * k
		local cd = d * 0.55 * (1 - k)
		core.Size = V(cd, cd, cd)
		core.Transparency = 0.05 + 0.95 * k
		local rd = r * 2.7 * e
		ring.Size = V(0.4, rd, rd)
		ring.Transparency = 0.2 + 0.8 * k
		light.Brightness = noLight and 0 or 6 * (1 - k)
		return true
	end)
	shakeNear(pos, r * 4, math.min(2.5, r / 9), 0.45)
end

-- yerdə zona: döyünən kontur + dolan hissə
local function circleTelegraph(c: Vector3, r: number, t0: number, t1: number, color: Color3)
	local edge = part(color, V(0.2, r * 2, r * 2), CFrame.new(c + V(0, 0.22, 0)) * AXIS_Y, { Shape = CYL, Transparency = 0.65 })
	local fill = part(color, V(0.25, 0.1, 0.1), CFrame.new(c + V(0, 0.25, 0)) * AXIS_Y, { Shape = CYL, Transparency = 0.35 })
	addLive(function(n)
		local k = (n - t0) / math.max(0.05, t1 - t0)
		if k >= 1 then edge:Destroy(); fill:Destroy(); return false end
		local d = math.max(0.1, r * 2 * clamp01(k))
		fill.Size = V(0.25, d, d)
		edge.Transparency = 0.45 + 0.25 * math.sin(os.clock() * 16)
		return true
	end)
end

local function ringTelegraph(c: Vector3, r0: number, r1: number, t0: number, t1: number, color: Color3)
	local outer = part(color, V(0.2, r1 * 2, r1 * 2), CFrame.new(c + V(0, 0.22, 0)) * AXIS_Y, { Shape = CYL, Transparency = 0.7 })
	local inner = part(RGB(30, 20, 36), V(0.24, r0 * 2, r0 * 2), CFrame.new(c + V(0, 0.24, 0)) * AXIS_Y, { Shape = CYL, Transparency = 0.4, Material = Enum.Material.SmoothPlastic })
	local wave = part(color, V(0.3, r0 * 2, r0 * 2), CFrame.new(c + V(0, 0.2, 0)) * AXIS_Y, { Shape = CYL, Transparency = 0.4 })
	addLive(function(n)
		local k = (n - t0) / math.max(0.05, t1 - t0)
		if k >= 1 then outer:Destroy(); inner:Destroy(); wave:Destroy(); return false end
		local d = (r0 + (r1 - r0) * clamp01(k)) * 2
		wave.Size = V(0.3, d, d)
		outer.Transparency = 0.5 + 0.25 * math.sin(os.clock() * 16)
		return true
	end)
end

local function lineTelegraph(o: Vector3, d: Vector3, len: number, w: number, t0: number, t1: number, color: Color3)
	local base = CFrame.lookAt(o + V(0, 0.25, 0), o + V(0, 0.25, 0) + d)
	local edge = part(color, V(w, 0.2, len), base * CFrame.new(0, 0, -len / 2), { Transparency = 0.65 })
	local fill = part(color, V(w * 0.9, 0.25, 0.1), base, { Transparency = 0.35 })
	addLive(function(n)
		local k = (n - t0) / math.max(0.05, t1 - t0)
		if k >= 1 then edge:Destroy(); fill:Destroy(); return false end
		local l = math.max(0.1, len * clamp01(k))
		fill.Size = V(w * 0.9, 0.25, l)
		fill.CFrame = base * CFrame.new(0, 0, -l / 2)
		edge.Transparency = 0.45 + 0.25 * math.sin(os.clock() * 16)
		return true
	end)
end

-- uçan Ki kürəsi: grow-a qədər əldə böyüyür, sonra hədəfə uçur (arxasında iz)
local function projectile(fromFn: () -> Vector3, to: Vector3, t1: number, size: number, color: Color3, grow: number)
	local ball = part(color, V(size, size, size), CFrame.new(fromFn()), { Shape = BALL, Transparency = 0.05 })
	local shell = part(KI_DARK, V(size * 1.3, size * 1.3, size * 1.3), ball.CFrame, { Shape = BALL, Material = Enum.Material.Glass, Transparency = 0.4 })
	local core = part(WHITE, V(size * 0.45, size * 0.45, size * 0.45), ball.CFrame, { Shape = BALL })
	local glow = Instance.new("PointLight")
	glow.Color = color
	glow.Range = math.min(40, size * 5)
	glow.Brightness = 3
	glow.Parent = ball
	local lastTrail = 0
	addLive(function(n)
		if n >= t1 then
			ball:Destroy(); shell:Destroy(); core:Destroy()
			return false
		end
		local pos
		if n < grow then
			local k = clamp01((n - (grow - 0.35)) / 0.35)
			local d = size * (0.2 + 0.8 * k)
			ball.Size = V(d, d, d)
			shell.Size = ball.Size * 1.3
			core.Size = ball.Size * 0.45
			pos = fromFn()
		else
			local k = clamp01((n - grow) / math.max(0.05, t1 - grow))
			ball.Size = V(size, size, size)
			shell.Size = ball.Size * 1.3
			core.Size = ball.Size * 0.45
			pos = fromFn():Lerp(to, k * k)
			if os.clock() - lastTrail > 0.03 then
				lastTrail = os.clock()
				local tr = part(color, V(size * 0.7, size * 0.7, size * 0.7), CFrame.new(pos), { Shape = BALL, Transparency = 0.4 })
				TweenService:Create(tr, TweenInfo.new(0.25), { Size = V(0.2, 0.2, 0.2), Transparency = 1 }):Play()
				Debris:AddItem(tr, 0.3)
			end
		end
		ball.CFrame = CFrame.new(pos)
		shell.CFrame = ball.CFrame
		core.CFrame = ball.CFrame
		return true
	end)
end

-- windup: yüklənən Ki kürəsi + içəri çəkilən işıq zərrələri + çatırdayan qığılcımlar
local function charge(fromFn: () -> Vector3, t0: number, t1: number, size: number, color: Color3)
	local shell = part(KI_DARK, V(0.3, 0.3, 0.3), CFrame.new(fromFn()), { Shape = BALL, Material = Enum.Material.Glass, Transparency = 0.35 })
	local ball = part(color, V(0.3, 0.3, 0.3), CFrame.new(fromFn()), { Shape = BALL, Transparency = 0.12 })
	local core = part(WHITE, V(0.2, 0.2, 0.2), CFrame.new(fromFn()), { Shape = BALL, Transparency = 0.05 })
	local light = Instance.new("PointLight")
	light.Color = color
	light.Range = math.min(50, size * 4)
	light.Brightness = 4
	light.Parent = core
	local motes = {}
	for i = 1, 14 do
		local m = part(i % 3 == 0 and WHITE or color, V(0.3, 0.3, 1.6), CFrame.new(fromFn()))
		table.insert(motes, { p = m, dir = V(math.random() - 0.5, math.random() - 0.5, math.random() - 0.5).Unit, ph = math.random() })
	end
	addLive(function(n)
		if n >= t1 or not boss then
			shell:Destroy(); ball:Destroy(); core:Destroy()
			for _, m in ipairs(motes) do m.p:Destroy() end
			return false
		end
		local k = clamp01((n - t0) / math.max(0.05, t1 - t0))
		local c = fromFn()
		local d = size * (0.15 + 0.85 * ease(k)) * (1 + math.sin(os.clock() * 45) * 0.07)
		ball.Size = V(d, d, d)
		ball.CFrame = CFrame.new(c)
		shell.Size = V(d * 1.25, d * 1.25, d * 1.25)
		shell.CFrame = ball.CFrame
		core.Size = V(d * 0.55, d * 0.55, d * 0.55)
		core.CFrame = ball.CFrame
		light.Brightness = 2 + 7 * k
		for _, m in ipairs(motes) do
			local f = (os.clock() * 2.6 + m.ph) % 1
			local p = c + m.dir * (size * 2.8 * (1 - f) + d * 0.4)
			m.p.CFrame = CFrame.lookAt(p, c)
			m.p.Transparency = 0.2 + 0.8 * f
		end
		-- çatırdayan qığılcımlar
		if math.random() < 0.35 then
			local p0 = c
			local dir = V(math.random() - 0.5, math.random() - 0.5, math.random() - 0.5).Unit
			for _ = 1, 3 do
				local p1 = p0 + dir * (d * 0.4 + math.random() * d * 0.5)
				local seg = part(math.random() < 0.5 and WHITE or ROSE, V(0.12, 0.12, (p1 - p0).Magnitude), CFrame.lookAt((p0 + p1) / 2, p1))
				Debris:AddItem(seg, 0.06)
				p0 = p1
				dir = (dir + V(math.random() - 0.5, math.random() - 0.5, math.random() - 0.5)).Unit
			end
		end
		return true
	end)
end

-- Black Kamehameha şüası: qara qabıq + bənövşəyi + ağ nüvə, boyunca fırlanan halqalar, başlanğıcda parlaq kürə
local function kameBeam(fromFn: () -> Vector3, to: Vector3, w: number, dur: number)
	local function cfs()
		local from = fromFn()
		local len = (to - from).Magnitude
		local look = CFrame.lookAt(from, to)
		return from, len, look, look * CFrame.new(0, 0, -len / 2) * CFrame.Angles(0, math.pi / 2, 0)
	end
	local _, len0, look0, cf0 = cfs()
	local outer = part(KI_DARK, V(len0, w * 1.2, w * 1.2), cf0, { Shape = CYL, Material = Enum.Material.Glass, Transparency = 0.25 })
	local b = part(KI, V(len0, w, w), cf0, { Shape = CYL, Transparency = 0.1 })
	local core = part(WHITE, V(len0, w * 0.38, w * 0.38), cf0, { Shape = CYL, Transparency = 0.02 })
	local muzzle = part(KI_CORE, V(w * 1.5, w * 1.5, w * 1.5), CFrame.new(look0.Position), { Shape = BALL, Transparency = 0.1 })
	local rings = {}
	for i = 1, 7 do
		rings[i] = part(i % 2 == 0 and KI_CORE or KI, V(0.6, w * 1.7, w * 1.7), look0, { Shape = CYL, Transparency = 0.4 })
	end
	local light = Instance.new("PointLight")
	light.Color = KI_CORE
	light.Range = 60
	light.Brightness = 7
	light.Parent = muzzle
	local t0 = os.clock()
	addLive(function()
		local u = os.clock() - t0
		local k = u / dur
		if k >= 1 then
			outer:Destroy(); b:Destroy(); core:Destroy(); muzzle:Destroy()
			for _, r in ipairs(rings) do r:Destroy() end
			return false
		end
		local from, len, look, cf = cfs()
		local pulse = 1 + math.sin(u * 55) * 0.09
		local ww = w * pulse * (1 - k * k * 0.7)
		outer.Size = V(len, ww * 1.2, ww * 1.2)
		b.Size = V(len, ww, ww)
		core.Size = V(len, ww * 0.38, ww * 0.38)
		outer.CFrame, b.CFrame, core.CFrame = cf, cf, cf
		outer.Transparency = 0.25 + 0.75 * k
		b.Transparency = 0.1 + 0.9 * k
		core.Transparency = 0.02 + 0.98 * k
		local md = w * 1.5 * pulse * (1 - k * 0.5)
		muzzle.Size = V(md, md, md)
		muzzle.CFrame = CFrame.new(from)
		muzzle.Transparency = 0.1 + 0.9 * k
		light.Brightness = 7 * (1 - k)
		for i, r in ipairs(rings) do
			local f = (u * 3 + i / #rings) % 1
			r.CFrame = look * CFrame.new(0, 0, -len * f) * CFrame.Angles(0, math.pi / 2, 0) * CFrame.Angles(u * 12, 0, 0)
			r.Transparency = 0.35 + 0.65 * math.max(k, 1 - math.sin(f * math.pi))
		end
		return true
	end)
end

-- Ki Blade yarımay dalğası: əyri parlaq kəsik hədəf boyunca uçur, yerdə yanıq iz qalır
local function crescentWave(o: Vector3, d: Vector3, len: number, w: number, dur: number)
	local n = 9
	local segs = {}
	for i = 1, n do
		segs[i] = part(i == 5 and WHITE or BLADE, V(0.5, 0.9, w / n * 1.5), CFrame.new(o), { Transparency = 0.1 })
	end
	local right = d:Cross(V(0, 1, 0)).Unit
	local start = V(o.X, o.Y + 2.4, o.Z)
	local scar = part(KI_DARK, V(w * 0.25, 0.15, len), CFrame.lookAt(V(o.X, o.Y + 0.2, o.Z) + d * len / 2, V(o.X, o.Y + 0.2, o.Z) + d * len), { Material = Enum.Material.Slate, Transparency = 0.15 })
	local scarGlow = part(BLADE, V(w * 0.12, 0.18, len), scar.CFrame, { Transparency = 0.3 })
	local t0 = os.clock()
	addLive(function()
		local u = os.clock() - t0
		local k = u / dur
		if k >= 1 then
			for _, s in ipairs(segs) do s:Destroy() end
			if k >= 3 then scar:Destroy(); scarGlow:Destroy(); return false end
			scar.Transparency = 0.15 + 0.85 * ((k - 1) / 2)
			scarGlow.Transparency = 0.3 + 0.7 * ((k - 1) / 2)
			return true
		end
		local center = start + d * len * ease(k)
		for i, s in ipairs(segs) do
			local a = (i - (n + 1) / 2) / ((n - 1) / 2) -- -1..1
			local p = center + right * a * w / 2 - d * (a * a) * w * 0.35 + V(0, (1 - a * a) * 1.2, 0)
			s.CFrame = CFrame.lookAt(p, p + right) * CFrame.Angles(0, 0, 0)
			s.Size = V(0.5 + (1 - math.abs(a)) * 0.9, 1.4 + (1 - math.abs(a)) * 2.2, w / n * 1.6)
			s.Transparency = 0.1 + 0.8 * k
		end
		return true
	end)
	shakeNear(o, len, 0.9, 0.3)
end

-- qılınc yelləməsi: bossun önündə yarımdairə şəklində parlaq qövs
local function swingArc(cf: CFrame, radius: number, fromA: number, toA: number, tilt: number)
	local n = 14
	local segs = {}
	for i = 1, n do
		local a = fromA + (toA - fromA) * (i - 1) / (n - 1)
		local base = cf * CFrame.Angles(0, 0, tilt) * CFrame.Angles(0, a, 0) * CFrame.new(0, 0, -radius)
		segs[i] = part(i % 4 == 0 and WHITE or BLADE, V(0.6, 0.35, radius * math.abs(toA - fromA) / n * 1.3), base * CFrame.Angles(0, math.pi / 2, 0), { Transparency = 1 })
	end
	local t0 = os.clock()
	addLive(function()
		local u = os.clock() - t0
		if u > 0.45 then
			for _, s in ipairs(segs) do s:Destroy() end
			return false
		end
		for i, s in ipairs(segs) do
			local appear = (i - 1) / n * 0.12
			s.Transparency = u < appear and 1 or (0.05 + 0.95 * clamp01((u - appear) / 0.3))
		end
		return true
	end)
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
	local target, bladeOn = nil, false
	if boss.phase == "Defeated" then
		target = P.Kneel
	elseif anchor:GetAttribute("ClashTarget") then
		-- boğma: sağ əl düz irəli-yuxarı (oyunçunu boğazından qaldırır), sol yumruq belində
		local c = P.Choke
		target = table.clone(c)
		target.head = c.head + V(math.sin(t * 3) * 0.05, math.sin(t * 1.7) * 0.08, 0)
	elseif boss.dash then
		target = P.Dash
	elseif boss.action then
		local a = boss.action
		local fn = ACTION[a.name]
		if fn then target, bladeOn = fn(n - a.start, a.windup) end
		if not target then boss.action = nil end
	end
	if not target then
		target = boss.raging and lerpPose(P.Idle, P.Laugh, 0.3) or P.Idle
	end
	-- rəvan keçid (zərbələrdə çox sürətli)
	local k = 1 - math.exp(-(boss.dash and 30 or 20) * dt)
	local cur = boss.cur
	for _, f in ipairs(Rig.Fields) do
		cur[f] = cur[f]:Lerp(target[f], k)
	end
	local p = table.clone(cur)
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
	local base = boss.cf * CFrame.new(0, hover, 0)
	local m = boss.model
	if math.abs(m:GetScale() - SCALE * boss.grow) > 0.01 then
		-- ölçü dəyişəndə Poser-i yenidən tut (rest pozada, pivot ayaq altında)
		boss.poser.Apply(Rig.RestPose(), boss.cf)
		boss.root.CFrame = boss.cf * CFrame.new(0, ROOT_Y * m:GetScale(), 0)
		m:ScaleTo(SCALE * boss.grow)
		boss.poser = Models.Poser(m)
	end
	boss.poser.Apply(p, base)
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
	boss.light.Brightness = defeated and 0.5 or (boss.raging and 2.6 or 1.6)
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
		sectors[i + 1] = part(ROSE, V(w, 0.2, r), CFrame.lookAt(mid, mid + dir), { Transparency = 0.75 })
	end
	local right = V(-d.Z, 0, d.X)
	local lp = c + V(0, 0.32, 0)
	local edge = part(WHITE, V(1.4, 0.3, r * 2), CFrame.lookAt(lp, lp + right), { Transparency = 0.15 })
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
			p.Transparency = filled and (0.3 + 0.2 * pulse) or (0.7 + 0.15 * pulse)
		end
		edge.Transparency = 0.1 + 0.4 * pulse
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

	-- zərbə: yarımdairə süpürgə dalğası (2 qövs), ekran çaxması, güclü silkələnmə — yerdə iz qalmır
	task.delay(math.max(0, t1 - now()), function()
		if show then shake(3, 1.3) end
		for ring = 1, 2 do
			local rad = r * (ring == 1 and 0.45 or 0.85)
			local n = 26
			local arcs = {}
			for i = 1, n do
				local a = base + math.pi / 2 - (i - 0.5) / n * math.pi
				local dir = V(math.cos(a), 0, math.sin(a))
				local pos = c + dir * rad + V(0, 6 + ring * 3, 0)
				local len = math.pi * rad / n * 1.25
				local seg = part(i % 6 == 0 and WHITE or ROSE, V(1.2, 7 + ring * 3, len), CFrame.lookAt(pos, pos + dir:Cross(Vector3.yAxis)), { Transparency = 1 })
				arcs[i] = seg
			end
			local st = os.clock()
			addLive(function()
				local u = os.clock() - st
				if u > sweepDur + 0.7 then
					for _, p in ipairs(arcs) do p:Destroy() end
					return false
				end
				for i, p in ipairs(arcs) do
					local appear = (i - 1) / n * sweepDur
					p.Transparency = u < appear and 1 or (0.1 + 0.9 * clamp01((u - appear) / 0.6))
				end
				return true
			end)
		end
		-- ön yarıda qısa çəhrayı işıq dalğası (zəmini dəyişmir)
		local glow = part(ROSE, V(0.3, r * 2, r * 2), CFrame.new(c + V(0, 0.5, 0)) * AXIS_Y, { Shape = CYL, Transparency = 0.6 })
		TweenService:Create(glow, TweenInfo.new(0.6), { Transparency = 1 }):Play()
		Debris:AddItem(glow, 0.65)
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
	boss.action = { name = name, start = data.start, windup = data.windup }
	local anchor = findAnchor()
	local show = inFight(anchor)
	if show and not data.sub then showWarn(data.label or name, data.rage) end
	local isKame = name == "BlackKamehameha" or name == "InstantKamehameha"
	local many = #(data.shapes or {}) > 30 -- Divine Lattice: yüngül partlayışlar

	for _, s in ipairs(data.shapes or {}) do
		if s.kind == "circle" then
			circleTelegraph(s.c, s.r, data.start, s.t, color)
		elseif s.kind == "ring" then
			ringTelegraph(s.c, s.r0, s.r1, data.start, s.t, color)
		else
			lineTelegraph(s.o, s.d, s.len, s.w, data.start, s.t, color)
		end
		local shape = s
		task.delay(math.max(0, s.t - now()), function()
			if shape.kind == "circle" then
				explosion(shape.c + V(0, 1, 0), shape.r, impact, many and math.random() < 0.8, (many and math.random() < 0.7) or (shape.r < 13 and math.random() < 0.5))
				if sk.knockback then knock(shape.c, shape.r, sk.knockback) end
			elseif shape.kind == "ring" then
				local rr = (shape.r0 + shape.r1) / 2
				local cnt = math.clamp(math.floor(2 * math.pi * rr / 16), 6, 16)
				for i = 0, cnt - 1 do
					local a = i / cnt * math.pi * 2
					explosion(shape.c + V(math.cos(a) * rr, 1, math.sin(a) * rr), (shape.r1 - shape.r0) / 2, impact, i % 3 ~= 0, i % 2 == 1)
				end
				shockwave(shape.c + V(0, 1, 0), shape.r1, impact, 0.35)
				shakeNear(shape.c, shape.r1 * 2, 2, 0.5)
				if sk.knockback then knock(shape.c, shape.r1, sk.knockback) end
			elseif isKame then
				local finish = shape.o + shape.d * shape.len
				local fromFn = name == "BlackKamehameha" and handsPoint or function() return shape.o + V(0, 4.5 * SCALE, 0) end
				kameBeam(fromFn, finish + V(0, 3, 0), shape.w, name == "BlackKamehameha" and 1.1 or 0.7)
				for i = 1, 4 do
					explosion(shape.o + shape.d * (shape.len * i / 5) + V(0, 1, 0), shape.w * 0.45, impact, true, i % 2 == 0)
				end
				explosion(finish + V(0, 1, 0), shape.w, impact)
				shakeNear(finish, 120, 2.2, 0.8)
				shake(1.2, 0.5)
			else
				-- qılınc: yarımay dalğası + boyunca kiçik partlayışlar
				crescentWave(shape.o, shape.d, shape.len, shape.w, name == "KiBladeSlash" and 0.18 or 0.28)
				for i = 1, 3 do
					explosion(shape.o + shape.d * (shape.len * i / 4) + V(0, 1, 0), shape.w * 0.35, BLADE, true, true)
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
	if kind == "Skill" and type(data) == "table" then
		local ok, err = pcall(onSkill, data)
		if not ok then warn("[BlackGokuBoss] " .. tostring(err)) end
	elseif kind == "Rage" then
		shake(2.2, 1)
		if boss then
			local c = chestPoint()
			explosion(c, 18, ROSE)
			shockwave(boss.cf.Position + V(0, 1, 0), 90, ROSE, 0.6)
			for _ = 1, 10 do lightning(c, 6 * SCALE) end
		end
	elseif kind == "Defeat" then
		shake(1.5, 1)
		if boss then
			local m = boss.model
			task.delay(2.5, function()
				if not m.Parent then return end
				for _, d in ipairs(m:GetDescendants()) do
					if d:IsA("BasePart") and d.Transparency < 1 then
						TweenService:Create(d, TweenInfo.new(1.6), { Transparency = 1 }):Play()
					end
				end
				if boss and boss.model == m then explosion(chestPoint(), 14, KI) end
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
local function updateRift(anchor: BasePart?)
	local cf = anchor and anchor:GetAttribute("RiftCF")
	local want = anchor ~= nil and anchor:GetAttribute("Stage") == 2 and anchor:GetAttribute("Phase") ~= "Transform" and typeof(cf) == "CFrame"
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
	elseif anchor:GetAttribute("Phase") == "Transform" then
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
