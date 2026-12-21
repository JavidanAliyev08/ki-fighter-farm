-- LocalScript: StarterPlayer/StarterPlayerScripts/CharacterAnimFX (yalnız client görüntüsü)
-- Oyunçu personajlarına anime hərəkət qatı (JointPose "style" qatı, Roblox animasiyalarının üstünə vurulur):
--   * qaçış: bədən HƏRƏKƏT istiqamətinə əyilir (Shift Lock-da yana / geri də), ombalar ora dönür, irəli qaçanda qollar arxada
--   * başlanğıcda irəli atılır, dayananda arxaya əyilib əyləc verir (toz), dönəndə yatır — hamısı yay (spring) ilə
--   * tullanma: qalxma (diz yuxarı) -> zirvə (yığılma) -> düşmə (qollar açıq, sürətli düşəndə çırpınır)
--   * yerə düşəndə çökür və yaylanıb düzəlir; toz yerin rəngindədir, güclü düşmədə halqa + kamera titrəməsi
--   * dayananda nəfəs, çəki dəyişmə və hərdən fərqli kiçik hərəkət (ətrafa baxma, çiyin, gərinmə)
--   * qaçanda ayaq yerə dəyəndə kiçik toz
-- Başqa oyunçuların dash-ı və double jump-ı sürətdən tanınır (MotionFx.detect), effektləri burada çəkilir.
-- Öz kamerası: qaçanda FOV açılır, dash-da FOV zərbəsi, yerə düşəndə enmə (Humanoid.CameraOffset) + CameraShake.
-- Uzaqdakılar (RANGE) və ekrandan kənardakılar keçilir. Uçuşda / oturanda / üzəndə / ölü personajda işləmir.
-- Settings: VisualSettings "CharacterFX".
local Players = game:GetService("Players")
local RunService = game:GetService("RunService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local JointPose = require(Shared:WaitForChild("JointPose"))
local VisualSettings = require(Shared:WaitForChild("VisualSettings"))
local MotionFx = require(Shared:WaitForChild("MotionFx"))
local CameraShake = require(Shared:WaitForChild("CameraShake"))

local player = Players.LocalPlayer
local RANGE = 140
local STEP_RANGE = 80 -- addım tozu
local LAYER = "style"
local A = CFrame.Angles
local V = Vector3.new
local clamp, sin, abs = math.clamp, math.sin, math.abs

local states = setmetatable({}, { __mode = "k" }) -- [char] = state

local function exp(rate: number, dt: number): number return 1 - math.exp(-rate * dt) end
local function ease(x: number): number x = clamp(x, 0, 1) return x * x * (3 - 2 * x) end

-- yay: hədəfi bir az keçib oturur (çəki hissi). w = sürət, z = sönmə (1 = keçmədən)
local function spring(o, target: number, w: number, z: number, dt: number): number
	local n = math.ceil(dt * 60)
	local h = dt / n
	for _ = 1, n do
		o.v += ((target - o.x) * w * w - 2 * z * w * o.v) * h
		o.x += o.v * h
	end
	return o.x
end
local function newSpring() return { x = 0, v = 0 } end

local function stateOf(char: Model, root: BasePart)
	local s = states[char]
	if s then return s end
	local ray = RaycastParams.new()
	ray.FilterType = Enum.RaycastFilterType.Exclude
	ray.FilterDescendantsInstances = { char }
	ray.RespectCanCollide = true
	s = { run = 0, fwd = 0, side = 0, smF = 0, smS = 0, pitch = newSpring(), roll = newSpring(), hip = 0, bank = 0, land = newSpring(),
		rise = 0, apex = 0, fall = 0, yaw = nil, air = false, airVy = 0, t = math.random() * 40, ray = ray, det = {}, feet = {},
		fidgetAt = os.clock() + 5 + math.random() * 8, skidAt = 0, lastFidget = 0 }
	states[char] = s
	return s
end

-- dayananda hərdən: k = 0..1 zərfi, u = saniyə, d = tərəf (-1 / 1). Qaytarır: boyun, bel, çiyin (sağ, sol) əlavələri
local FIDGETS = {
	-- ətrafa baxır: əvvəl bir tərəf, sonra o biri
	{ dur = 3, fn = function(u, k, d)
		local w = sin(u / 3 * math.pi * 2) * d
		return A(0, w * 0.55 * k, 0), A(0, w * 0.16 * k, 0), nil, nil
	end },
	-- çiyinlərini fırladır
	{ dur = 2, fn = function(u, k, d)
		local c, w = math.cos(u * 6), sin(u * 6)
		return A(0.06 * k, 0, 0.12 * d * k), A(0.04 * w * k, 0, 0), A(0.2 * w * k, 0, 0.14 * (1 - c) * k), A(0.2 * w * k, 0, -0.14 * (1 - c) * k)
	end },
	-- gərinir: sinə irəli, qollar yana-arxaya
	{ dur = 2.4, fn = function(_, k, d)
		return A(0.18 * k, 0, 0.1 * d * k), A(0.14 * k, 0, 0), A(-0.45 * k, 0, 0.5 * k), A(-0.45 * k, 0, -0.5 * k)
	end },
	-- boynunu çatladır
	{ dur = 1.8, fn = function(u, k, d)
		return A(0, 0, (u < 0.9 and 0.32 or -0.32) * d * k * abs(sin(u / 0.9 * math.pi))), A(0, 0, 0), nil, nil
	end },
}

local function blocked(p: Player, hum: Humanoid): boolean
	if hum.Health <= 0 then return true end
	if p:GetAttribute("Flying") or p:GetAttribute("FlyLocal") then return true end
	local st = hum:GetState()
	return st == Enum.HumanoidStateType.Seated or st == Enum.HumanoidStateType.Swimming
		or st == Enum.HumanoidStateType.Climbing or st == Enum.HumanoidStateType.Dead
		or st == Enum.HumanoidStateType.Ragdoll or hum.Sit
end

local function floorUnder(s, root: BasePart, len: number): RaycastResult?
	return workspace:Raycast(root.Position, V(0, -len, 0), s.ray)
end

local function reset(s)
	s.run, s.hip, s.bank, s.rise, s.apex, s.fall, s.smF, s.smS = 0, 0, 0, 0, 0, 0, 0, 0
	s.pitch.x, s.pitch.v, s.roll.x, s.roll.v, s.land.x, s.land.v = 0, 0, 0, 0, 0, 0
	s.air, s.yaw, s.fidget, s.vel = false, nil, nil, nil
	if s.dashFx then
		s.dashFx()
		s.dashFx = nil
	end
end

-- ayaq yerə dəyən an: hündürlük enib yenidən qalxmağa başlayanda
local function footsteps(s, char: Model, groundY: number, k: number, floorColor: Color3?, now: number)
	for _, name in { "LeftFoot", "RightFoot" } do
		local f = s.feet[name]
		if not f or not f.part.Parent then
			local part = char:FindFirstChild(name)
			if not part then continue end
			f = { part = part, h = 9, down = false, at = 0 }
			s.feet[name] = f
		end
		local h = f.part.Position.Y - groundY
		if h > f.h + 0.01 then
			if f.down and f.h < 0.75 and now - f.at > 0.18 then
				f.at = now
				MotionFx.step(V(f.part.Position.X, groundY + 0.1, f.part.Position.Z), floorColor, k)
			end
			f.down = false
		elseif h < f.h - 0.01 then
			f.down = true
		end
		f.h = h
	end
end

local function stepChar(p: Player, char: Model, hum: Humanoid, root: BasePart, dt: number, now: number, dist: number)
	local s = stateOf(char, root)
	if blocked(p, hum) or not VisualSettings.Get("CharacterFX") then
		JointPose.clear(char, LAYER)
		reset(s)
		return
	end
	local mine = p == player
	local vel = root.AssemblyLinearVelocity
	local hspd = V(vel.X, 0, vel.Z).Magnitude
	local ws = math.max(hum.WalkSpeed, 8)
	local legs = hum.HipHeight + root.Size.Y / 2
	-- FloorMaterial başqa client-in personajında etibarlı deyil: onlar üçün yerə şüa atılır
	local floor: RaycastResult? = nil
	local airborne
	if mine then
		airborne = hum.FloorMaterial == Enum.Material.Air
	else
		floor = floorUnder(s, root, legs + 0.9)
		airborne = floor == nil
	end

	-- başqa oyunçunun dash / double jump-ı
	if not mine then
		local started, ended, jumped = MotionFx.detect(s.det, hspd, vel.Y, airborne, ws, now)
		if started then
			if s.dashFx then s.dashFx() end
			s.dashDir = V(vel.X, 0, vel.Z).Unit
			s.dashFx = MotionFx.dash(char, root, s.dashDir)
		elseif ended and s.dashFx then
			s.dashFx()
			s.dashFx = nil
		end
		if jumped then MotionFx.airJump(root.Position - V(0, legs, 0)) end
	end

	-- qalxma / düşmə anı
	if airborne then
		if not s.air and vel.Y > 25 then s.land.v = -4.5 end -- tullanma: bədən yuxarı dartılır
		s.airVy = vel.Y
	elseif s.air then
		local fall = math.max(0, -s.airVy)
		if fall > 22 then
			local k = clamp((fall - 22) / 70, 0.15, 1)
			s.land.v += 4 + 9 * k
			local hit = floor or floorUnder(s, root, legs + 2)
			MotionFx.land(hit and hit.Position + V(0, 0.15, 0) or root.Position - V(0, legs, 0), k, hit and hit.Instance:IsA("BasePart") and hit.Instance.Color or nil)
			if mine then
				s.camLand = math.max(s.camLand or 0, k)
				if k > 0.35 then CameraShake.add(0.7 * k, 0.3) end
			end
		end
	end
	s.air = airborne

	-- sürət personajın öz oxlarında: fwd (irəli +), side (sağ +). Xam sürət kadrdan kadra səs-küylüdür
	-- (başqa oyunçularda şəbəkə addımları), ona görə əvvəl yumşaldılır: əks halda gövdə titrəyir
	s.vel = s.vel and s.vel:Lerp(V(vel.X, 0, vel.Z), exp(14, dt)) or V(vel.X, 0, vel.Z)
	local lv = root.CFrame:VectorToObjectSpace(s.vel) / ws
	local fwd, side = clamp(-lv.Z, -1.3, 1.3), clamp(lv.X, -1.3, 1.3)
	s.run += ((airborne and 0.35 * s.run or clamp((hspd - 6) / (ws * 0.75), 0, 1)) - s.run) * exp(8, dt)
	s.smF += (fwd - s.smF) * exp(5, dt)
	s.smS += (side - s.smS) * exp(5, dt)
	local function dead(x: number): number return abs(x) < 0.08 and 0 or x - 0.08 * math.sign(x) end
	local accF, accS = clamp(dead(fwd - s.smF), -1, 1), clamp(dead(side - s.smS), -1, 1) -- sürətlənmə (+) / əyləc (-)
	local run = s.run

	-- kəskin əyləc: toz
	if not airborne and accF < -0.5 and abs(fwd) < 0.4 and now - s.skidAt > 0.7 then
		s.skidAt = now
		if dist < STEP_RANGE then MotionFx.skid(root.Position - V(0, legs - 0.2, 0), nil) end
	end

	-- dönmə sürəti -> yatma (fizikanın öz bucaq sürəti: kadr fərqi Shift Lock-da siçanla titrəyirdi)
	local dyaw = root.AssemblyAngularVelocity.Y
	s.bank += (clamp(dyaw * 0.05, -0.28, 0.28) * run - s.bank) * exp(4, dt)

	-- bədən əyilməsi (mənfi pitch = irəli, müsbət roll = sola)
	local ground = airborne and 0.5 or 1
	local pitchT = -(0.2 * math.max(fwd, 0) + 0.1 * math.min(fwd, 0)) * run - 0.3 * accF * ground
	local rollT = s.bank - (0.13 * side * run + 0.22 * accS) * ground
	local pitch = spring(s.pitch, clamp(pitchT, -0.5, 0.34), 9, 0.85, dt)
	local roll = spring(s.roll, clamp(rollT, -0.4, 0.4), 9, 0.85, dt)
	-- yana qaçanda ombalar hərəkət tərəfə dönür, gövdə irəli baxır (ayaqlar yana sürüşmür).
	-- İrəli/geri keçidi yumşaq: əvvəl fwd = -0.1-də işarə birdən dəyişib ombaları o tərəf-bu tərəf atırdı
	local hipT = 0
	if run > 0.1 and not airborne then
		local sgn = -clamp((fwd + 0.1) * 5, -1, 1)
		hipT = clamp(math.atan2(side, abs(fwd) + 0.15), -0.95, 0.95) * sgn * run
	end
	s.hip += (hipT - s.hip) * exp(6, dt)
	local hip = s.hip

	-- hava mərhələləri
	local riseT = airborne and clamp(vel.Y / 45, 0, 1) or 0
	local fallT = airborne and clamp((-vel.Y - 10) / 60, 0, 1) or 0
	s.rise += (riseT - s.rise) * exp(14, dt)
	s.fall += (fallT - s.fall) * exp(airborne and 7 or 16, dt)
	s.apex += ((airborne and (1 - riseT) * (1 - fallT) or 0) - s.apex) * exp(10, dt)
	local rise, fall, apex = s.rise, s.fall, s.apex
	local flail = clamp((-vel.Y - 75) / 60, 0, 1) * fall

	-- yerə düşmə yayı: x > 0 çökmə, x < 0 dartılma
	local landX = spring(s.land, 0, 11, 0.6, dt)
	local land, over = clamp(landX, 0, 1.1), clamp(landX, -0.6, 0)

	-- dayanma: nəfəs + çəki dəyişmə + hərdən kiçik hərəkət
	s.t += dt
	local still = (1 - run) * (airborne and 0 or 1) * (1 - math.min(land * 3, 1))
	local breath = still * sin(s.t * 1.9) * 0.032
	local sway = still * sin(s.t * 0.75) * 0.03
	local neckX, waistX, armR, armL
	if still < 0.9 then
		s.fidget = nil
		s.fidgetAt = math.max(s.fidgetAt, now + 4)
	elseif not s.fidget and now >= s.fidgetAt then
		local i = math.random(1, #FIDGETS)
		if i == s.lastFidget then i = i % #FIDGETS + 1 end -- eynisi dalbadal təkrarlanmasın
		s.lastFidget = i
		s.fidget = { def = FIDGETS[i], t0 = now, d = math.random() < 0.5 and -1 or 1 }
	end
	if s.fidget then
		local f = s.fidget
		local u = now - f.t0
		if u >= f.def.dur then
			s.fidget = nil
			s.fidgetAt = now + 7 + math.random() * 9
		else
			neckX, waistX, armR, armL = f.def.fn(u, ease(u / 0.4) * ease((f.def.dur - u) / 0.45) * still, f.d)
		end
	end
	-- əlində Tool varsa sağ qol animasiyada qalır (tutduğu əşya yerindən oynamasın)
	local hold = char:FindFirstChildOfClass("Tool") and 0.1 or 1

	JointPose.set(char, LAYER, "Root", CFrame.new(0, -0.55 * land - 0.35 * over, 0) * A(pitch - 0.12 * land - 0.1 * fall + 0.05 * rise, 0, roll + sway) * A(0, hip, 0))
	JointPose.set(char, LAYER, "Waist", A(0, -hip * 0.8, 0) * A(pitch * 0.45 + breath - 0.1 * land + 0.08 * rise - 0.08 * fall, 0, -roll * 0.4 - sway * 0.6) * (waistX or CFrame.identity))
	JointPose.set(char, LAYER, "Neck", A(0, -hip * 0.2, 0) * A(-pitch * 1.05 + 0.1 * land - breath * 0.5 - 0.16 * fall + 0.1 * rise, 0, -roll * 0.35) * (neckX or CFrame.identity))
	-- qollar: irəli qaçanda arxada (ninja), havada qalxanda aşağı, düşəndə yanlara açıq
	local ninja = 0.95 * run * clamp(fwd, 0, 1) * (1 - math.max(rise, fall))
	local wave = flail * sin(s.t * 13) * 0.3
	local out = 0.12 * run + 0.16 * rise + 0.3 * apex + 0.62 * fall + 0.22 * land
	JointPose.set(char, LAYER, "RightShoulder", A((-ninja - 0.3 * rise + 0.2 * land + wave) * hold, 0, out * hold) * (armR or CFrame.identity))
	JointPose.set(char, LAYER, "LeftShoulder", A(-ninja - 0.3 * rise + 0.2 * land - wave, 0, -out) * (armL or CFrame.identity))
	local elbow = 0.25 * run + 0.3 * apex + 0.35 * fall + 0.4 * land
	JointPose.set(char, LAYER, "RightElbow", A(elbow * hold, 0, 0))
	JointPose.set(char, LAYER, "LeftElbow", A(elbow, 0, 0))
	-- ayaqlar: çökmədə ombalar irəli dizlər bükülü; qalxanda bir diz yuxarı, zirvədə yığılır, düşəndə yerə uzanır
	local squat = 0.75 * land
	JointPose.set(char, LAYER, "RightHip", A(squat + 0.42 * rise + 0.3 * apex + 0.12 * fall, 0, 0.05 * fall))
	JointPose.set(char, LAYER, "LeftHip", A(squat - 0.08 * rise + 0.16 * apex - 0.1 * fall, 0, -0.05 * fall))
	JointPose.set(char, LAYER, "RightKnee", A(-1.2 * land - 0.65 * rise - 0.5 * apex - 0.2 * fall, 0, 0))
	JointPose.set(char, LAYER, "LeftKnee", A(-1.2 * land - 0.2 * rise - 0.35 * apex - 0.35 * fall, 0, 0))

	-- addım tozu (yerin rəngi 0.5 saniyədən bir yenilənir)
	if run > 0.6 and not airborne and dist < STEP_RANGE then
		if now - (s.floorAt or 0) > 0.5 then
			s.floorAt = now
			local hit = floor or floorUnder(s, root, legs + 1.5)
			s.floorColor = hit and hit.Instance:IsA("BasePart") and hit.Instance.Color or nil
		end
		footsteps(s, char, root.Position.Y - legs, run, s.floorColor, now)
	end
end

---------------------------------------------------------------- kamera hissi (yalnız öz kameramız)
local cam = { fov = 0, offset = Vector3.zero, kick = 0, wasDash = false }
local function stepCamera(dt: number)
	local c = workspace.CurrentCamera
	local char = player.Character
	local hum = char and char:FindFirstChildOfClass("Humanoid")
	local s = char and states[char]
	local on = c and hum and s and c.CameraType == Enum.CameraType.Custom and VisualSettings.Get("CharacterFX")
	-- dash başlayanda FOV zərbəsi
	local dashing = char ~= nil and JointPose.has(char, "dash")
	if dashing and not cam.wasDash then cam.kick = 1 end
	cam.wasDash = dashing
	cam.kick = math.max(0, cam.kick - dt / 0.35)
	local land = s and (s.camLand or 0) or 0
	if s then s.camLand = math.max(0, land - dt * 3) end
	local fovT, offT = 0, Vector3.zero
	if on then
		fovT = 7 * s.run + 9 * cam.kick ^ 2 - 4 * land
		offT = V(0, -0.45 * ease(land), 0)
	end
	if c and c.CameraType == Enum.CameraType.Custom then
		local newFov = cam.fov + (fovT - cam.fov) * exp(10, dt)
		-- aditiv: başqa skriptin qoyduğu FOV-a yalnız öz fərqimizi əlavə edirik
		c.FieldOfView = math.clamp(c.FieldOfView - cam.fov + newFov, 1, 120)
		cam.fov = newFov
	else
		cam.fov = 0 -- cutscene / Scriptable kamera: FOV-a toxunmuruq
	end
	if hum then
		hum.CameraOffset = hum.CameraOffset - cam.offset + offT
		cam.offset = offT
	end
end
player.CharacterAdded:Connect(function()
	cam.offset = Vector3.zero
end)

-- gedən personajların vəziyyətini sil (s.ray personajı saxlayır, özü təmizlənmir)
Players.PlayerRemoving:Connect(function(p)
	if p.Character then states[p.Character] = nil end
end)
local cleanAt = 0

local last = os.clock()
RunService.RenderStepped:Connect(function()
	local now = os.clock()
	local dt = math.min(now - last, 0.1)
	last = now
	local c = workspace.CurrentCamera
	local camPos = c and c.CFrame.Position or Vector3.zero
	for _, p in Players:GetPlayers() do
		local char = p.Character
		local hum = char and char:FindFirstChildOfClass("Humanoid")
		local root = char and char:FindFirstChild("HumanoidRootPart") :: BasePart?
		if hum and root then
			local dist = (root.Position - camPos).Magnitude
			-- ekranda görünməyən başqa oyunçuya poza hesablanmır
			local seen = p == player or dist < 14 or (c ~= nil and select(2, c:WorldToViewportPoint(root.Position)))
			if dist <= RANGE and seen then
				stepChar(p, char, hum, root, dt, now, dist)
			else
				JointPose.clear(char, LAYER)
				local s = states[char]
				if s then reset(s) end
			end
		end
	end
	if now - cleanAt > 5 then
		cleanAt = now
		for char in states do
			if not char.Parent then states[char] = nil end
		end
	end
	stepCamera(dt)
end)
