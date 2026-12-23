-- ModuleScript: ReplicatedStorage/Shared/Cutscene/EvoGokuSSJ (yalnız client)
-- Namek İlk Super Saiyan Goku Oyanışı (19.0s):
--   0.0 -  3.4s  Namek tufanı, qara saçlı Goku başı aşağı titrəyir ("I won't forgive you...")
--   3.4 -  7.2s  Göydən ildırımlar vurur, qayalar qalxır, saç qara <-> qızılı sayrışır!
--   7.2 - 10.8s  Geniş duruşda yer sarsıdan qəzəb qışqırığı ("AAAAAAHHHHHH!!")
--  10.8 - 14.2s  PARTLAYIŞ! Super Saiyan Goku (UnleashedKael) qızılı alovlar içində + SSJ Goku tema musiqisi!
--  14.2 - 19.0s  Qəhrəman dövrəsi + Evolution Complete kartı
local Kit = require(script.Parent:WaitForChild("EvoCinematicKit"))

local M = {}
M.Duration = 19.0

local V = Vector3.new
local RGB = Color3.fromRGB
local WHITE = Color3.new(1, 1, 1)
local GOLD = RGB(255, 220, 65)
local GOLD_W = RGB(255, 245, 165)
local TEAL_EYE = RGB(60, 230, 185)
local J = Kit.Joints

local POSE = {
	Tremble = Kit.MakePose({
		pel = V(0, -0.22, 0), pelR = V(0, 0, 0),
		chest = V(-0.22, 0, 0), head = V(-0.42, 0, 0),
		uaR = V(0.32, 0, 0.32), laR = V(0.85, 0, -0.18),
		uaL = V(0.32, 0, -0.32), laL = V(0.85, 0, 0.18),
		fR = J.FootR + V(0.32, 0, 0.15), fL = J.FootL + V(-0.32, 0, -0.15),
		frR = V(0, -0.22, 0), frL = V(0, 0.22, 0),
	}),
	Roar = Kit.MakePose({
		pel = V(0, -0.58, 0), pelR = V(0, 0, 0),
		chest = V(0.34, 0, 0), head = V(0.5, 0, 0),
		uaR = V(-0.1, 0, 0.95), laR = V(0.45, 0, -0.18),
		uaL = V(-0.1, 0, -0.95), laL = V(0.45, 0, 0.18),
		fR = J.FootR + V(0.62, 0, 0.12), fL = J.FootL + V(-0.62, 0, 0.12),
		frR = V(0, -0.35, 0), frL = V(0, 0.35, 0),
	}),
	SSJStance = Kit.MakePose({
		pel = V(0, -0.16, 0), pelR = V(0, -0.18, 0),
		chest = V(0.06, 0.14, 0), head = V(-0.04, 0.06, 0),
		uaR = V(0.18, 0, 0.38), laR = V(0.55, 0, -0.15),
		uaL = V(0.22, 0, -0.36), laL = V(0.52, 0, 0.15),
		fR = J.FootR + V(0.36, 0, 0.22), fL = J.FootL + V(-0.34, 0, -0.2),
		frR = V(0, -0.3, 0), frL = V(0, 0.2, 0),
	}),
}

function M.Play(d)
	Kit.PreloadMusic("goku")
	Kit.Run(d, {
		duration = M.Duration,
		accent = GOLD,
		keepMusic = 10,
		origin = CFrame.new(0, 3550, 0),
		lighting = {
			stars = 1200,
			light = {
				ClockTime = 0, Brightness = 1.4, ExposureCompensation = 0.05,
				OutdoorAmbient = RGB(36, 68, 56), Ambient = RGB(20, 36, 30),
				ColorShift_Top = RGB(90, 175, 130), ColorShift_Bottom = RGB(120, 50, 25),
				FogColor = RGB(22, 46, 38), FogStart = 35, FogEnd = 300,
			},
			atm = { Density = 0.42, Offset = 0.1, Color = RGB(60, 125, 95), Decay = RGB(24, 48, 38), Glare = 0.15, Haze = 2.8 },
			cc = { b = -0.04, c = 0.22, s = 0.05, tint = RGB(225, 250, 232) },
			bloom = { i = 0.6, th = 1.76 },
		},
	}, function(env)
		local fx, ui, score, origin = env.fx, env.ui, env.score, env.origin
		local T_BURST = 10.8

		-- Namek adası + vulkanik lava çatları
		Kit.NewPart(fx, {
			Shape = Enum.PartType.Cylinder, Size = V(6, 135, 135),
			CFrame = origin * CFrame.new(0, -3, 0) * CFrame.Angles(0, 0, math.pi / 2),
			Color = RGB(64, 96, 74), Material = Enum.Material.Slate,
		})
		-- Ətrafda yaşıl Namek dənizi / vulkan parıltısı
		Kit.NewPart(fx, {
			Shape = Enum.PartType.Cylinder, Size = V(1, 260, 260),
			CFrame = origin * CFrame.new(0, -4.5, 0) * CFrame.Angles(0, 0, math.pi / 2),
			Color = RGB(28, 86, 72), Material = Enum.Material.SmoothPlastic,
		})
		local rng = Random.new(1991)
		for i = 1, 14 do
			local a = (i / 14) * math.pi * 2
			local r = rng:NextNumber(22, 52)
			local h = rng:NextNumber(6, 19)
			Kit.NewPart(fx, {
				Size = V(rng:NextNumber(4, 7), h, rng:NextNumber(4, 7)),
				CFrame = origin * CFrame.new(math.cos(a) * r, h * 0.42, math.sin(a) * r) * CFrame.Angles(rng:NextNumber(-0.2, 0.2), a, 0),
				Color = RGB(52, 76, 62), Material = Enum.Material.Slate,
			})
		end
		-- Yerdə havaya qalxacaq daşlar
		local rocks = {}
		for i = 1, 16 do
			local s = Kit.Rnd(0.5, 1.3)
			local p = Kit.NewPart(fx, {
				Size = V(s, s * 0.7, s), Color = RGB(62, 82, 68), Material = Enum.Material.Slate,
				CFrame = origin * CFrame.new(0, -4, 0),
			})
			table.insert(rocks, { part = p, a = Kit.Rnd(0, math.pi * 2), r = Kit.Rnd(4.5, 11), h = Kit.Rnd(1.5, 7), spd = Kit.Rnd(0.4, 1.0) })
		end

		local fromRig = Kit.BuildFighter(fx, d.from, d, origin)
		local toRig = Kit.BuildFighter(fx, d.to, d, origin)
		local sc = fromRig and fromRig.model:GetScale() or 1
		if toRig then
			Kit.SetVisible(toRig, false)
			for _, ir in ipairs(toRig.irises) do
				ir.Color = TEAL_EYE
				ir.Material = Enum.Material.Neon
			end
		end

		local hl = Instance.new("Highlight")
		hl.FillTransparency = 1
		hl.OutlineColor = GOLD
		hl.OutlineTransparency = 1
		hl.DepthMode = Enum.HighlightDepthMode.Occluded
		if fromRig then hl.Parent = fromRig.model end

		local emit = Kit.NewPart(fx, { Size = V(3.2, 0.3, 3.2) * sc, CFrame = origin * CFrame.new(0, 0.3, 0), Transparency = 1 })
		local flames = Instance.new("ParticleEmitter")
		flames.Texture = "rbxasset://textures/particles/fire_main.dds"
		flames.Color = ColorSequence.new(GOLD, WHITE)
		flames.LightEmission = 1
		flames.Squash = NumberSequence.new(1.55)
		flames.Size = NumberSequence.new({ NumberSequenceKeypoint.new(0, 1.6 * sc), NumberSequenceKeypoint.new(1, 0.2) })
		flames.Transparency = NumberSequence.new({ NumberSequenceKeypoint.new(0, 0.3), NumberSequenceKeypoint.new(1, 1) })
		flames.Lifetime = NumberRange.new(0.45, 0.85)
		flames.Speed = NumberRange.new(10, 18)
		flames.SpreadAngle = Vector2.new(14, 14)
		flames.Acceleration = V(0, 10, 0)
		flames.Rate = 0
		flames.EmissionDirection = Enum.NormalId.Top
		flames.Parent = emit

		local light = Instance.new("PointLight")
		light.Color = GOLD
		light.Range = 28
		light.Brightness = 0.5
		light.Shadows = false
		light.Parent = emit

		local function skyStrike()
			local a, r = Kit.Rnd(0, math.pi * 2), Kit.Rnd(6, 20) * sc
			local foot = (origin * CFrame.new(math.cos(a) * r, 0, math.sin(a) * r)).Position
			local sky = foot + V(Kit.Rnd(-8, 8), 52, Kit.Rnd(-8, 8))
			local mid = sky:Lerp(foot, 0.5) + V(Kit.Rnd(-4, 4), 0, Kit.Rnd(-4, 4))
			Kit.Bolt(fx, sky, mid, GOLD, 0.35, 0.14)
			Kit.Bolt(fx, mid, foot, WHITE, 0.28, 0.14)
			score:sfx("thunder", { vol = 0.7 })
		end

		score:music("goku", { sync = os.clock() + T_BURST, fade = 1.4, mult = 0.45 })
		score:loop("wind", { vol = 0.5, fade = 0.6, key = "nWind" })

		local swapped = false
		local shake = 0

		return function(t: number, dt: number)
			if env.once("intro", true) then
				Kit.SetSubtitle(ui, "GOKU", "\"I won't... forgive you for this...\"", GOLD_W)
				score:sfx("thunder", { vol = 0.7 })
			end
			if env.once("storm", t >= 3.4) then
				Kit.SetSubtitle(ui, "", "")
				Kit.ShowTitle(ui, "THE LEGEND AWAKENS", GOLD)
				flames.Rate = 45
				score:loop("rumble", { vol = 0.55, fade = 0.6, pitch = 0.65, key = "nRumble" })
				score:sfx("powerUp", { vol = 0.9 })
				skyStrike()
			end
			if env.once("roar", t >= 7.2) then
				Kit.SetSubtitle(ui, "GOKU", "\"AAAAAAHHHHHH!!\"", GOLD)
				flames.Rate = 95
				Kit.Tween(light, 2.0, { Brightness = 2.4 })
				Kit.Tween(env.light.cc, 1.5, { TintColor = RGB(255, 240, 190), Contrast = 0.26 })
				score:sfx("scream", { vol = 0.95 })
				score:sfx("groundCrack", { vol = 0.9 })
				score:sfx("riser", { vol = 0.85 })
				skyStrike()
				shake = 0.9
			end
			if env.once("burst", t >= T_BURST) then
				swapped = true
				score:fade("nRumble", 0, 0.3)
				local GameAudio = require(game:GetService("ReplicatedStorage").Shared.GameAudio)
				GameAudio.setMusicVolume(1.2, 0.1)
				score:sfx("transform", { vol = 1.0 })
				score:sfx("cosmicBoom", { vol = 1.0 })
				score:sfx("bass", { vol = 1.0 })
				for _ = 1, 4 do skyStrike() end

				ui.flash.BackgroundColor3 = GOLD_W
				ui.flash.BackgroundTransparency = 0.06
				Kit.Tween(ui.flash, 1.0, { BackgroundTransparency = 1 })
				Kit.Tween(light, 0.6, { Brightness = 1.65 })
				Kit.Tween(env.light.cc, 1.0, { TintColor = RGB(255, 248, 224), Contrast = 0.2 })

				if fromRig then Kit.SetVisible(fromRig, false) end
				if toRig then
					Kit.SetVisible(toRig, true)
					hl.Parent = toRig.model
					hl.OutlineTransparency = 0.15
				end
				flames:Emit(65)
				flames.Rate = 65
				Kit.Shockwave(fx, origin * CFrame.new(0, 0.25, 0), WHITE, 72 * sc, 0.95, 0.4)
				Kit.Shockwave(fx, origin * CFrame.new(0, 3.2 * sc, 0) * CFrame.Angles(0.3, 0, 0), GOLD, 54 * sc, 1.15, 0.45)
				Kit.SetSubtitle(ui, "GOKU", "\"I am the Super Saiyan... Son Goku!\"", GOLD_W)
				shake = 1.35
			end
			if env.once("card", t >= 14.4) then
				Kit.SetSubtitle(ui, "", "")
				Kit.ShowCard(ui, d, GOLD, score)
			end
			if env.once("outro", t >= M.Duration - 0.8) then
				score:fade("nWind", 0, 0.6)
				Kit.FadeOutro(ui)
			end

			-- Saç sayrışması (qara <-> qızılı 4.2-10.8s)
			local flick = (not swapped) and t > 4.2 and ((t - 4.2) ^ 2 * 2.4) % 1 > 0.62
			local p
			if not swapped then
				p = Kit.LerpPose(POSE.Tremble, POSE.Roar, Kit.Smooth(Kit.Seg(t, 6.8, 7.6)))
				local tr = t > 3.4 and 0.08 * sc or 0.02 * sc
				local cf = origin * CFrame.new(Kit.Rnd(-tr, tr), 0, Kit.Rnd(-tr, tr))
				Kit.SetVisible(fromRig, not flick)
				Kit.SetVisible(toRig, flick)
				hl.Parent = (flick and toRig or fromRig).model
				hl.OutlineTransparency = flick and 0.15 or (t > 3.4 and 0.45 or 1)
				Kit.PoseRig(fromRig, p, cf)
				Kit.PoseRig(toRig, p, cf)
			else
				p = Kit.LerpPose(POSE.Roar, POSE.SSJStance, Kit.Smooth(Kit.Seg(t, T_BURST + 0.3, T_BURST + 1.6)))
				p = table.clone(p)
				p.pel += V(0, math.sin(t * 2.5) * 0.035, 0)
				Kit.PoseRig(toRig, p, origin)
			end

			-- Namek ildırımları və qalxan daşlar
			if t > 3.4 and t < T_BURST and math.random() < 2.2 * dt then skyStrike() end
			for _, rk in ipairs(rocks) do
				if t >= 3.4 then
					local up = Kit.Smooth(Kit.Seg(t, 3.4, 7.5))
					rk.a += rk.spd * dt * (swapped and 1.2 or 0.6)
					local h = -1.5 + (rk.h + 1.5) * up + math.sin(t * 3 + rk.a) * 0.25
					rk.part.CFrame = origin * CFrame.new(math.cos(rk.a) * rk.r * sc, h * sc, math.sin(rk.a) * rk.r * sc)
						* CFrame.Angles(t * 0.9, rk.a, t * 0.6)
				end
			end

			shake = math.max(0, shake - dt * 1.4)

			-- Kamera
			local camPos, camLook, fov = V(0, 4, -10), V(0, 4, 0), 50
			if t < 3.4 then
				local k = Kit.Smooth(Kit.Seg(t, 0, 3.4))
				camPos = V(2.2, 4.4, -7.5):Lerp(V(0.6, 4.6, -4.6), k) * sc
				camLook = V(0, 4.5, 0) * sc
				fov = 44
			elseif t < 7.2 then
				local k = Kit.Smooth(Kit.Seg(t, 3.4, 7.2))
				camPos = V(-5.5, 2.2, -10.5):Lerp(V(-3.2, 3.2, -7.8), k) * sc
				camLook = V(0, 4.2, 0) * sc
				fov = 52
			elseif t < T_BURST then
				local k = Kit.Smooth(Kit.Seg(t, 7.2, T_BURST))
				camPos = V(0, 3.0, -9.5):Lerp(V(0, 3.8, -13.5), k) * sc
				camLook = V(0, 4.4, 0) * sc
				fov = 56 + 10 * k
			elseif t < 14.4 then
				local k = Kit.Smooth(Kit.Seg(t, T_BURST, 14.4))
				camPos = V(3.8, 2.2, -11.5):Lerp(V(1.4, 4.2, -7.2), k) * sc
				camLook = V(0, 4.4, 0) * sc
				fov = 58 - 12 * k
			else
				local k = Kit.Smooth(Kit.Seg(t, 14.4, M.Duration))
				local a = 0.2 - 0.42 * k
				camPos = V(math.sin(a) * 10.5, 3.8, -math.cos(a) * 10.5) * sc
				camLook = V(0, 4.1, 0) * sc
				fov = 48
			end

			local wPos, wLook = (origin * CFrame.new(camPos)).Position, (origin * CFrame.new(camLook)).Position
			local camCF = CFrame.lookAt(wPos, wLook)
			if shake > 0.01 then
				camCF *= CFrame.Angles(Kit.Rnd(-1, 1) * shake * 0.025, Kit.Rnd(-1, 1) * shake * 0.025, 0)
			end
			env.cam.CFrame = camCF
			env.cam.FieldOfView = fov
			env.light.dof.FocusDistance = (wLook - wPos).Magnitude
		end
	end)
end

return M
