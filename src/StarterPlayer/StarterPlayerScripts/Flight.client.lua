-- LocalScript: StarterPlayer/StarterPlayerScripts/Flight
-- Uçuş (Dragon Ball tərzi): F = uç / en, WASD = kameranın baxdığı tərəfə (yuxarı baxıb irəli = yuxarı uçur),
-- Space = yuxarı, Ctrl / C = aşağı, R = Ki Boost (sürətli, bir yumruq irəlidə), Q = havada 3D atılma.
-- Yerə yaxın aşağı enəndə avtomatik yerə düşür. Telefon: FLY, ▲, ▼, BOOST düymələri (DASH düyməsi havada da işləyir).
-- Sərhəd: FlightConfig zonaları (arena silindri / xəritə + tavan) — kənara çıxmaq olmur, server də yoxlayır (FlightServer).
-- Digər uçan oyunçular (Player atributu "Flying"): lokal aura + uçuş pozası.
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local UserInputService = game:GetService("UserInputService")
local ProximityPromptService = game:GetService("ProximityPromptService")
local TweenService = game:GetService("TweenService")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local JointPose = require(Shared:WaitForChild("JointPose")) -- AnimationConstraint / Motor6D pozaları
local F = require(Shared:WaitForChild("FlightConfig"))
local VisualSettings = require(Shared:WaitForChild("VisualSettings"))
local GameAudio = require(Shared:WaitForChild("GameAudio"))
local Vfx = require(Shared:WaitForChild("Vfx"))
local CameraShake = require(Shared:WaitForChild("CameraShake"))
local remote = ReplicatedStorage:WaitForChild("Remotes"):WaitForChild("Flight") :: RemoteEvent

local player = Players.LocalPlayer
local V = Vector3.new
local RAD = math.rad

local fly = nil -- uçuş vəziyyəti (aşağıda)
local touchUp, touchDown, touchBoost = false, false, false
local fPrompts: { [ProximityPrompt]: boolean } = {}

---------------------------------------------------------------- köməkçilər
local function character(): (Model?, Humanoid?, BasePart?)
	local char = player.Character
	local hum = char and char:FindFirstChildOfClass("Humanoid")
	local root = char and char:FindFirstChild("HumanoidRootPart") :: BasePart?
	if not char or not hum or not root or hum.Health <= 0 then return nil, nil, nil end
	return char, hum, root
end

local function keyDown(k: Enum.KeyCode): boolean
	return UserInputService:IsKeyDown(k)
end

local function anyDown(list): boolean
	for _, k in ipairs(list) do
		if keyDown(k) then return true end
	end
	return false
end

-- halqa partlayışı (qalxma / atılma / enmə); dir = halqanın baxdığı istiqamət (yoxdursa yerə paralel)
local function ring(pos: Vector3, color: Color3, size: number, dir: Vector3?)
	local cf = dir and CFrame.lookAt(pos, pos + dir) * CFrame.Angles(math.pi / 2, 0, 0) or CFrame.new(pos)
	Vfx.ring(cf, color, size / 2, 0.45)
end

local toastLbl: TextLabel? = nil
local function toast(text: string)
	if not toastLbl then
		local gui = Instance.new("ScreenGui")
		gui.Name = "FlightToast"
		gui.ResetOnSpawn = false
		gui.DisplayOrder = 30
		gui.Parent = player:WaitForChild("PlayerGui")
		local l = Instance.new("TextLabel")
		l.AnchorPoint = Vector2.new(0.5, 1)
		l.Position = UDim2.new(0.5, 0, 0.82, 0)
		l.Size = UDim2.fromOffset(420, 34)
		l.BackgroundTransparency = 1
		l.Font = Enum.Font.GothamBlack
		l.TextScaled = true
		l.TextColor3 = F.Colors.Aura
		l.TextTransparency = 1
		local s = Instance.new("UIStroke")
		s.Thickness = 2
		s.Parent = l
		l.Parent = gui
		toastLbl = l
	end
	local l = toastLbl :: TextLabel
	l.Text = text
	l.TextTransparency = 0
	TweenService:Create(l, TweenInfo.new(1.2, Enum.EasingStyle.Quad, Enum.EasingDirection.In, 0, false, 1.2), { TextTransparency = 1 }):Play()
end

---------------------------------------------------------------- uçuş pozası (R15 / R6 oynaqları)
-- Transform bucaqları (dərəcə): hover = yerində süzülmə, fast = sürətli uçuş, boost = sağ yumruq irəlidə
local POSE = {
	hover = {
		RightHip = { 18, 0, 0 }, RightKnee = { -50, 0, 0 }, LeftHip = { -4, 0, 0 }, LeftKnee = { -14, 0, 0 },
		RightShoulder = { 4, 0, 12 }, LeftShoulder = { 4, 0, -12 }, RightElbow = { 12, 0, 0 }, LeftElbow = { 12, 0, 0 },
		Waist = { -4, 0, 0 }, Neck = { 0, 0, 0 },
	},
	fast = {
		RightHip = { -10, 0, 0 }, RightKnee = { -14, 0, 0 }, LeftHip = { -4, 0, 0 }, LeftKnee = { -26, 0, 0 },
		RightShoulder = { -28, 0, 10 }, LeftShoulder = { -28, 0, -10 }, RightElbow = { 6, 0, 0 }, LeftElbow = { 6, 0, 0 },
		Waist = { 4, 0, 0 }, Neck = { 38, 0, 0 },
	},
	boost = {
		RightHip = { -8, 0, 0 }, RightKnee = { -10, 0, 0 }, LeftHip = { -2, 0, 0 }, LeftKnee = { -30, 0, 0 },
		RightShoulder = { 168, 0, 0 }, LeftShoulder = { -30, 0, -8 }, RightElbow = { 0, 0, 0 }, LeftElbow = { 8, 0, 0 },
		Waist = { 6, 0, 0 }, Neck = { 44, 0, 0 },
	},
}
local R6 = { ["Right Hip"] = "RightHip", ["Left Hip"] = "LeftHip", ["Right Shoulder"] = "RightShoulder", ["Left Shoulder"] = "LeftShoulder" }

local _ = R6 -- R6 adları artıq JointPose-da uyğunlaşdırılır

local function lerp(a: number, b: number, k: number): number
	return a + (b - a) * k
end

-- k = 0 hover .. 1 fast; boost = sürətli pozanın yerinə boost. Hər ikisi yumşaq dəyişir (poza sıçramır).
local mix = setmetatable({}, { __mode = "k" }) -- [char] = { k, b0, b, t }
local function applyPose(char: Model, k: number, boost: boolean, t: number)
	local m = mix[char]
	if not m then
		m = { k = k, b0 = 0, b = 0, t = t }
		mix[char] = m
	end
	local dt = math.clamp(t - m.t, 0, 0.1)
	m.t = t
	m.k += (k - m.k) * (1 - math.exp(-7 * dt))
	-- iki pilləli: qol yumşaq başlayır, yumşaq dayanır
	local f = 1 - math.exp(-15 * dt)
	m.b0 += ((boost and 1 or 0) - m.b0) * f
	m.b += (m.b0 - m.b) * f
	k = m.k
	local hover = 1 - k
	local bob = math.sin(t * 2.2) * 4 * hover
	local drift = math.sin(t * 1.3) * 3 * hover
	local flutter = math.sin(t * 17) * 1.5 * k -- sürətli uçuşda külək titrəməsi
	for key, a in pairs(POSE.hover) do
		local f, b = POSE.fast[key], POSE.boost[key]
		local x = lerp(a[1], lerp(f[1], b[1], m.b), k)
		local y = lerp(a[2], lerp(f[2], b[2], m.b), k)
		local z = lerp(a[3], lerp(f[3], b[3], m.b), k)
		if key == "RightKnee" then
			x += bob + flutter
		elseif key == "LeftKnee" then
			x += bob * 0.6 - flutter
		elseif key == "RightShoulder" then
			z += drift
		elseif key == "LeftShoulder" then
			z -= drift
		end
		JointPose.set(char, "flight", key, CFrame.Angles(RAD(x), RAD(y), RAD(z)), true)
	end
end

local function clearPose(char: Model?)
	if not char then return end
	JointPose.clear(char, "flight")
end

---------------------------------------------------------------- aura (öz və digər oyunçular)
local function addAura(root: BasePart): Attachment
	local att = Instance.new("Attachment")
	att.Name = "FlightAuraFX"
	att.Position = V(0, -0.5, 0)
	local pe = Instance.new("ParticleEmitter")
	pe.Name = "Aura"
	pe.Color = ColorSequence.new(F.Colors.Aura, Color3.new(1, 1, 1))
	pe.LightEmission = 1
	pe.LightInfluence = 0
	pe.Size = NumberSequence.new({ NumberSequenceKeypoint.new(0, 1.6), NumberSequenceKeypoint.new(1, 0) })
	pe.Transparency = NumberSequence.new({ NumberSequenceKeypoint.new(0, 0.55), NumberSequenceKeypoint.new(1, 1) })
	pe.Lifetime = NumberRange.new(0.35, 0.6)
	pe.Speed = NumberRange.new(3, 7)
	pe.SpreadAngle = Vector2.new(25, 25)
	pe.EmissionDirection = Enum.NormalId.Top
	pe.Rate = 30
	pe.Parent = att
	local boost = Instance.new("ParticleEmitter")
	boost.Name = "Boost"
	boost.Color = ColorSequence.new(F.Colors.Boost, Color3.new(1, 1, 1))
	boost.LightEmission = 1
	boost.LightInfluence = 0
	boost.Size = NumberSequence.new({ NumberSequenceKeypoint.new(0, 2.2), NumberSequenceKeypoint.new(1, 0) })
	boost.Transparency = NumberSequence.new({ NumberSequenceKeypoint.new(0, 0.3), NumberSequenceKeypoint.new(1, 1) })
	boost.Lifetime = NumberRange.new(0.18, 0.3)
	boost.Speed = NumberRange.new(0, 1)
	boost.Rate = 0
	boost.Parent = att
	att.Parent = root
	-- əllərdən qalan nazik iz: yalnız sürətli uçuşda görünür
	for _, name in { "RightHand", "LeftHand" } do
		local hand = root.Parent and root.Parent:FindFirstChild(name)
		if hand and hand:IsA("BasePart") and not Vfx.low() then
			local t0, t1 = Instance.new("Attachment"), Instance.new("Attachment")
			t0.Name, t1.Name = "FlightTrailA", "FlightTrailB"
			t0.Position, t1.Position = V(0, 0.18, 0), V(0, -0.18, 0)
			local tr = Instance.new("Trail")
			tr.Name = "FlightTrail"
			tr.Attachment0, tr.Attachment1 = t0, t1
			tr.Color = ColorSequence.new(Color3.new(1, 1, 1), F.Colors.Aura)
			tr.Transparency = NumberSequence.new(0.45, 1)
			tr.WidthScale = NumberSequence.new(1, 0)
			tr.Lifetime = 0.35
			tr.LightEmission = 1
			tr.FaceCamera = true
			tr.Enabled = false
			t0.Parent, t1.Parent, tr.Parent = hand, hand, att
			att.Destroying:Once(function()
				t0:Destroy()
				t1:Destroy()
			end)
		end
	end
	return att
end

local function setTrails(att: Instance, on: boolean)
	for _, d in att:GetChildren() do
		if d:IsA("Trail") and d.Enabled ~= on then d.Enabled = on end
	end
end

---------------------------------------------------------------- uçuş
local function zoneOk(root: BasePart): boolean
	return F.ZoneAt(root.Position) ~= nil
end

local function blockedLocal(root: BasePart): string?
	if player:GetAttribute("CutsceneWalk") == 0 or player:GetAttribute("LegendaryState") == "Intro" then return "Not now" end
	if root.Anchored then return "Not now" end
	if not zoneOk(root) then return "You can't fly here" end
	return nil
end

local function stopFly(reason: string?, fromServer: boolean?)
	local s = fly
	if not s then return end
	fly = nil
	player:SetAttribute("FlyLocal", nil)
	for _, inst in ipairs(s.parts) do inst:Destroy() end
	if s.hum.Parent then
		s.hum.PlatformStand = false
		s.hum.AutoRotate = true
		if s.hum.Health > 0 and not s.root.Anchored then s.hum:ChangeState(Enum.HumanoidStateType.Freefall) end
	end
	clearPose(s.char)
	if not fromServer then remote:FireServer("Stop") end
	if reason then toast(reason) end
end

local function startFly()
	if fly then return end
	local char, hum, root = character()
	if not char or not hum or not root then return end
	local why = blockedLocal(root)
	if why then toast(why) return end

	local att = Instance.new("Attachment")
	att.Name = "FlightAtt"
	att.Parent = root
	local lv = Instance.new("LinearVelocity")
	lv.Name = "FlightVelocity"
	lv.Attachment0 = att
	lv.RelativeTo = Enum.ActuatorRelativeTo.World
	lv.VelocityConstraintMode = Enum.VelocityConstraintMode.Vector
	lv.ForceLimitsEnabled = true
	lv.MaxForce = 2e5
	lv.VectorVelocity = Vector3.zero
	lv.Parent = root
	local ao = Instance.new("AlignOrientation")
	ao.Name = "FlightOrientation"
	ao.Mode = Enum.OrientationAlignmentMode.OneAttachment
	ao.Attachment0 = att
	ao.MaxTorque = 1e6
	ao.Responsiveness = 30
	ao.CFrame = CFrame.lookAt(Vector3.zero, V(root.CFrame.LookVector.X, 0, root.CFrame.LookVector.Z))
	ao.Parent = root
	local aura = addAura(root)

	local onGround = hum.FloorMaterial ~= Enum.Material.Air
	local v0 = root.AssemblyLinearVelocity
	fly = {
		char = char, hum = hum, root = root, lv = lv, ao = ao, aura = aura,
		parts = { att, lv, ao, aura },
		vel = onGround and V(v0.X, F.TakeoffImpulse, v0.Z) or v0,
		t0 = os.clock(), dashUntil = 0, dashDir = Vector3.zero, lastDash = 0,
		zone = nil, zoneAt = 0, ground = nil, groundAt = 0, yaw = ao.CFrame.LookVector,
		wantDir = Vector3.zero, boosting = false, frac = 0, roll = 0,
	}
	hum.PlatformStand = true
	hum.AutoRotate = false
	player:SetAttribute("FlyLocal", true)
	remote:FireServer("Start")
	local feet = root.Position - V(0, 2.8, 0)
	ring(feet, F.Colors.Aura, 12)
	if onGround then
		Vfx.burst("dust", feet, Color3.fromRGB(205, 190, 170), 14, 1.1)
		CameraShake.add(0.35, 0.25)
	end
end

local function toggle()
	if fly then stopFly() else startFly() end
end

-- havada 3D atılma (Q / DASH): hərəkət istiqamətinə, yoxdursa kameranın baxdığı tərəfə
local function flyDash()
	local s = fly
	if not s or os.clock() - s.lastDash < F.DashCooldown then return end
	local cam = workspace.CurrentCamera
	local dir = s.wantDir.Magnitude > 0.1 and s.wantDir or cam.CFrame.LookVector
	if dir.Magnitude < 0.01 then return end
	s.lastDash = os.clock()
	s.dashDir = dir.Unit
	s.dashUntil = os.clock() + F.DashTime
	ring(s.root.Position, Color3.new(1, 1, 1), 9, s.dashDir)
	GameAudio.sfx("dash", { world = true })
	Vfx.burst("streak", s.root.Position - s.dashDir, F.Colors.Aura, 10)
	local boost = s.aura:FindFirstChild("Boost") :: ParticleEmitter?
	if boost then boost:Emit(18) end
end

remote.OnClientEvent:Connect(function(kind, reason)
	if kind == "Deny" then stopFly(reason, true) end
end)

---------------------------------------------------------------- hər kadr: hərəkət
local landParams = RaycastParams.new()
landParams.FilterType = Enum.RaycastFilterType.Exclude

RunService.Heartbeat:Connect(function(dt)
	local s = fly
	if not s then return end
	local hum, root = s.hum, s.root
	if not root.Parent or not hum.Parent or hum.Health <= 0 then stopFly() return end
	if root.Anchored then stopFly() return end
	if player:GetAttribute("CutsceneWalk") == 0 or player:GetAttribute("LegendaryState") == "Intro" then stopFly() return end
	local t = os.clock()
	local pos = root.Position

	-- zona / yer (keş)
	if t - s.zoneAt > 0.3 then
		s.zoneAt = t
		s.zone = F.ZoneAt(pos)
		if not s.zone then stopFly("You can't fly here") return end
	end
	if t - s.groundAt > 0.2 then
		s.groundAt = t
		s.ground = F.GroundY(pos, { s.char })
	end

	-- istiqamət: kameranın baxdığı bucaqla (yuxarı/aşağı da)
	local cam = workspace.CurrentCamera
	local look = cam.CFrame.LookVector
	local move = hum.MoveDirection
	local flatLook = V(look.X, 0, look.Z)
	local dir = Vector3.zero
	if move.Magnitude > 0.05 and flatLook.Magnitude > 1e-3 then
		local forward = move:Dot(flatLook.Unit)
		local side = move - flatLook.Unit * forward
		dir = look * forward + side
	elseif move.Magnitude > 0.05 then
		dir = move
	end
	local typing = UserInputService:GetFocusedTextBox() ~= nil
	local up = not typing and (keyDown(F.UpKey) or touchUp)
	local down = not typing and (anyDown(F.DownKeys) or touchDown)
	local boosting = not typing and (keyDown(F.BoostKey) or touchBoost) and dir.Magnitude > 0.05
	s.wantDir = dir
	-- Ki Boost başlayanda: səs səddi halqası + yüngül titrəmə
	if boosting and not s.boosting and t - (s.boomAt or 0) > 0.6 then
		s.boomAt = t
		GameAudio.sfx("sonicBoom", { vol = 0.7, world = true })
		ring(pos, F.Colors.Boost, 14, dir)
		Vfx.burst("streak", pos, F.Colors.Boost, 12)
		CameraShake.add(0.45, 0.3)
	end
	s.boosting = boosting

	local speed = math.min(F.MaxSpeed, math.max(F.Speed, hum.WalkSpeed * F.WalkMult) * (boosting and F.BoostMult or 1))
	local want = dir.Magnitude > 0.05 and dir.Unit * speed or Vector3.zero
	if up then want += V(0, F.Vertical, 0) end
	if down then want -= V(0, F.Vertical, 0) end

	-- sərhəd: kənara çıxmaq olmur (xaricə doğru sürət kəsilir, içəri itələnir), tavandan yuxarı qalxmaq olmur
	local inside, top = F.Clamp(pos, s.zone, s.ground)
	local out = V(pos.X - inside.X, 0, pos.Z - inside.Z)
	if out.Magnitude > 0.05 then
		local n = out.Unit
		local along = want:Dot(n)
		if along > 0 then want -= n * along end
		want -= n * math.min(40, out.Magnitude * 6)
	end
	if pos.Y > top then
		want = V(want.X, math.min(want.Y, -math.min(40, (pos.Y - top) * 4)), want.Z)
	elseif pos.Y > top - 3 and want.Y > 0 then
		want = V(want.X, want.Y * math.max(0, (top - pos.Y) / 3), want.Z)
	end

	-- atılma
	if t < s.dashUntil then
		want = s.dashDir * F.DashSpeed
		if out.Magnitude > 0.05 and want:Dot(out.Unit) > 0 then want -= out.Unit * want:Dot(out.Unit) end
	end

	-- takeoff impulsu yumşaq sönür, sonra hədəfə yaxınlaşma
	local k = 1 - math.exp(-F.Accel * dt)
	if t - s.t0 < 0.25 and not down then
		s.vel = s.vel:Lerp(V(want.X, math.max(want.Y, s.vel.Y), want.Z), k)
	else
		s.vel = s.vel:Lerp(want, t < s.dashUntil and 1 or k)
	end
	s.lv.VectorVelocity = s.vel

	-- bədən: hərəkət istiqamətinə dönür, sürətlə irəli əyilir
	local hv = V(s.vel.X, 0, s.vel.Z)
	local frac = math.clamp(hv.Magnitude / math.max(1, speed / (boosting and F.BoostMult or 1)), 0, 1)
	local rollT = 0
	if hv.Magnitude > 4 then
		-- dönəndə bədən dönmə tərəfinə yatır (bank)
		local turn = s.yaw.Magnitude > 1e-3 and math.atan2(s.yaw.Z * hv.X - s.yaw.X * hv.Z, s.yaw.X * hv.X + s.yaw.Z * hv.Z) or 0
		rollT = math.clamp(turn / math.max(dt, 1 / 240) * 0.16, -0.6, 0.6) * frac
		s.yaw = hv.Unit
	elseif flatLook.Magnitude > 1e-3 then
		s.yaw = s.yaw:Lerp(flatLook.Unit, math.min(1, dt * 4))
	end
	local tilt = RAD(boosting and F.BoostTilt or F.Tilt) * frac
	if s.vel.Y < -10 and frac < 0.3 then tilt -= RAD(10) end
	s.roll += (rollT - s.roll) * (1 - math.exp(-5 * dt))
	s.ao.CFrame = CFrame.lookAt(Vector3.zero, s.yaw.Magnitude > 1e-3 and s.yaw or V(0, 0, -1)) * CFrame.Angles(-tilt, 0, 0) * CFrame.Angles(0, s.roll * 0.3, s.roll)
	s.frac = frac

	-- aura
	local aura = s.aura:FindFirstChild("Aura") :: ParticleEmitter?
	local bst = s.aura:FindFirstChild("Boost") :: ParticleEmitter?
	if aura then aura.Rate = boosting and 60 or 30 end
	if bst then bst.Rate = (boosting or t < s.dashUntil) and 80 or 0 end
	setTrails(s.aura, boosting or t < s.dashUntil or frac > 0.75)

	-- avtomatik enmə: aşağı düyməsi ilə və ya əsasən şaquli enərkən yerə yaxın (yerə yaxın irəli süzülmə enmir)
	local descending = down or (s.vel.Y < -8 and hv.Magnitude < math.abs(s.vel.Y))
	if t - s.t0 > 0.5 and s.vel.Y < -2 and descending and not up then
		landParams.FilterDescendantsInstances = { s.char }
		local hit = workspace:Raycast(pos, V(0, -(3 + F.LandDistance), 0), landParams)
		if hit and hit.Instance.CanCollide then
			ring(hit.Position + V(0, 0.2, 0), Color3.fromRGB(230, 220, 200), 10)
			Vfx.burst("dust", hit.Position + V(0, 0.2, 0), hit.Instance:IsA("BasePart") and hit.Instance.Color or Color3.fromRGB(205, 190, 170), 12, 1)
			stopFly()
		end
	end
end)

---------------------------------------------------------------- pozalar + digər oyunçuların aurası
local others: { [Player]: { char: Model, att: Attachment? } } = {}

RunService.Stepped:Connect(function()
	local t = os.clock()
	if fly and fly.char.Parent then
		applyPose(fly.char, fly.frac or 0, fly.boosting == true, t)
	end
	for _, p in ipairs(Players:GetPlayers()) do
		if p ~= player then
			local char = p.Character
			local root = char and char:FindFirstChild("HumanoidRootPart") :: BasePart?
			local on = p:GetAttribute("Flying") == true and root ~= nil
			local o = others[p]
			if on then
				if not o or o.char ~= char then
					if o and o.att then o.att:Destroy() end
					o = { char = char :: Model, att = nil }
					others[p] = o
				end
				local showAura = VisualSettings.Get("PlayerAuras")
				if showAura and not o.att then
					o.att = addAura(root :: BasePart)
				elseif not showAura and o.att then
					o.att:Destroy()
					o.att = nil
				end
				local hv = (root :: BasePart).AssemblyLinearVelocity
				local hs = V(hv.X, 0, hv.Z).Magnitude
				applyPose(char :: Model, math.clamp(hs / F.Speed, 0, 1), hs > F.Speed * 1.4, t)
				if o.att then setTrails(o.att, hs > F.Speed * 0.75) end
			elseif o then
				if o.att then o.att:Destroy() end
				clearPose(o.char)
				others[p] = nil
			end
		end
	end
end)

Players.PlayerRemoving:Connect(function(p)
	others[p] = nil
end)

---------------------------------------------------------------- giriş
ProximityPromptService.PromptShown:Connect(function(prompt)
	if prompt.KeyboardKeyCode == F.ToggleKey then fPrompts[prompt] = true end
end)
ProximityPromptService.PromptHidden:Connect(function(prompt)
	fPrompts[prompt] = nil
end)

UserInputService.InputBegan:Connect(function(input, processed)
	if processed then return end
	if input.KeyCode == F.ToggleKey then
		if next(fPrompts) ~= nil then return end -- F ilə açılan prompt görünür
		toggle()
	elseif input.KeyCode == F.DashKey and fly then
		flyDash()
	end
end)

player.CharacterAdded:Connect(function()
	if fly then stopFly() end
end)

---------------------------------------------------------------- telefon düymələri
if UserInputService.TouchEnabled then
	task.spawn(function()
		local gui = Instance.new("ScreenGui")
		gui.Name = "FlightTouch"
		gui.ResetOnSpawn = false
		gui.IgnoreGuiInset = true
		gui.DisplayOrder = 15
		gui.Parent = player:WaitForChild("PlayerGui")

		local function btn(text: string, pos: UDim2, size: number): TextButton
			local b = Instance.new("TextButton")
			b.AnchorPoint = Vector2.new(1, 1)
			b.Position = pos
			b.Size = UDim2.fromOffset(size, size)
			b.BackgroundColor3 = Color3.fromRGB(30, 40, 60)
			b.BackgroundTransparency = 0.2
			b.AutoButtonColor = false
			b.Font = Enum.Font.GothamBold
			b.TextScaled = true
			b.TextColor3 = F.Colors.Aura
			b.Text = text
			b.Parent = gui
			Instance.new("UICorner", b).CornerRadius = UDim.new(0.5, 0)
			local st = Instance.new("UIStroke")
			st.Color = F.Colors.Aura
			st.Thickness = 2
			st.Parent = b
			return b
		end
		local function hold(b: TextButton, set: (boolean) -> ())
			b.InputBegan:Connect(function(i)
				if i.UserInputType == Enum.UserInputType.Touch then set(true) end
			end)
			b.InputEnded:Connect(function(i)
				if i.UserInputType == Enum.UserInputType.Touch then set(false) end
			end)
		end

		-- jump (sağ alt, ən böyük ekranda y -140..-20) və DASH (x -234..-150, y -112..-28) düymələrinin üstündə bir sıra
		local flyBtn = btn("FLY", UDim2.new(1, -130, 1, -150), 64)
		local boostBtn = btn("BOOST", UDim2.new(1, -200, 1, -150), 64)
		local downBtn = btn("▼", UDim2.new(1, -60, 1, -150), 60)
		local upBtn = btn("▲", UDim2.new(1, -60, 1, -216), 60)
		hold(upBtn, function(v) touchUp = v end)
		hold(downBtn, function(v) touchDown = v end)
		hold(boostBtn, function(v) touchBoost = v end)
		flyBtn.Activated:Connect(toggle)

		-- Dash.client-in DASH düyməsi uçarkən havada atılma edir
		task.spawn(function()
			local dg = player.PlayerGui:WaitForChild("DashTouch", 30)
			local db = dg and dg:WaitForChild("DashButton", 10)
			if db then
				(db :: TextButton).Activated:Connect(function()
					if fly then flyDash() end
				end)
			end
		end)

		RunService.RenderStepped:Connect(function()
			local on = fly ~= nil
			flyBtn.Text = on and "LAND" or "FLY"
			upBtn.Visible, downBtn.Visible, boostBtn.Visible = on, on, on
			if not on then touchUp, touchDown, touchBoost = false, false, false end
		end)
	end)
end
