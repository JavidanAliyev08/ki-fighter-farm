-- ModuleScript: ReplicatedStorage/Shared/Cutscene/EvoUltraEgo (yalnız client)
-- God of Destruction Ultra Ego Vegeta Oyanışı (18.5s):
--   0.0 -  3.5s  Kosmik gecə döyüş meydanı, Vegeta gülümsəyərək ayağa qalxır ("Forget instinct...")
--   3.5 -  7.2s  Bənövşəyi Hakai alov burulğanı qalxır, ətraf qayalar Hakai tozuna çevrilib dağılır!
--   7.2 - 10.2s  Qolları çarpaz -> geniş açaraq Hakai nərəsi!
--  10.2 - 13.8s  PARTLAYIŞ! Ultra Ego Vegeta (BeastKael) bənövşəyi Dağıntı alovları içində ("Call this... Ultra Ego!")
--  13.8 - 18.5s  Qəhrəman dövrəsi + Evolution Complete kartı
local Kit = require(script.Parent:WaitForChild("EvoCinematicKit"))

local M = {}
M.Duration = 18.5

local V = Vector3.new
local RGB = Color3.fromRGB
local WHITE = Color3.new(1, 1, 1)
local HAKAI = RGB(175, 55, 255)
local HAKAI_L = RGB(225, 130, 255)
local J = Kit.Joints

local POSE = {
	Ready = Kit.MakePose({
		pel = V(0, -0.18, 0), pelR = V(0, -0.12, 0),
		chest = V(-0.1, 0.08, 0), head = V(-0.22, 0.04, 0),
		uaR = V(0.22, 0, 0.3), laR = V(0.6, 0, -0.15),
		uaL = V(0.22, 0, -0.3), laL = V(0.6, 0, 0.15),
		fR = J.FootR + V(0.32, 0, 0.2), fL = J.FootL + V(-0.3, 0, -0.2),
		frR = V(0, -0.25, 0), frL = V(0, 0.2, 0),
	}),
	Cross = Kit.MakePose({
		pel = V(0, -0.45, 0), pelR = V(0, 0, 0),
		chest = V(-0.22, 0, 0), head = V(-0.12, 0, 0),
		uaR = V(1.25, 0, -0.32), laR = V(1.35, 0, -0.75),
		uaL = V(1.15, 0, 0.32), laL = V(1.35, 0, 0.75),
		fR = J.FootR + V(0.45, 0, 0.15), fL = J.FootL + V(-0.45, 0, 0.15),
		frR = V(0, -0.3, 0), frL = V(0, 0.3, 0),
	}),
	Unleash = Kit.MakePose({
		pel = V(0, -0.35, 0), pelR = V(0, 0, 0),
		chest = V(0.36, 0, 0), head = V(0.45, 0, 0),
		uaR = V(-0.08, 0, 1.15), laR = V(0.35, 0, -0.1),
		uaL = V(-0.08, 0, -1.15), laL = V(0.35, 0, 0.1),
		fR = J.FootR + V(0.55, 0, 0.15), fL = J.FootL + V(-0.55, 0, 0.15),
		frR = V(0, -0.32, 0), frL = V(0, 0.32, 0),
	}),
	EgoStance = Kit.MakePose({
		pel = V(0, -0.14, 0), pelR = V(0, -0.18, 0),
		chest = V(0.08, 0.14, 0), head = V(-0.04, 0.06, 0),
		uaR = V(0.55, 0, 0.35), laR = V(1.55, 0, -0.2),
		uaL = V(0.15, 0, -0.4), laL = V(0.55, 0, 0.15),
		fR = J.FootR + V(0.36, 0, 0.22), fL = J.FootL + V(-0.34, 0, -0.2),
		frR = V(0, -0.3, 0), frL = V(0, 0.22, 0),
	}),
}

function M.Play(d)
	Kit.PreloadMusic("beerus")
	Kit.Run(d, {
		duration = M.Duration,
		accent = HAKAI,
		keepMusic = 10,
		origin = CFrame.new(0, 4000, 0),
		lighting = {
			stars = 3200,
			light = {
				ClockTime = 0, Brightness = 1.4, ExposureCompensation = 0.05,
				OutdoorAmbient = RGB(56, 32, 84), Ambient = RGB(30, 16, 46),
				ColorShift_Top = RGB(155, 70, 235), ColorShift_Bottom = RGB(65, 22, 110),
				FogColor = RGB(28, 14, 48), FogStart = 38, FogEnd = 320,
			},
			atm = { Density = 0.38, Offset = 0.12, Color = RGB(105, 45, 165), Decay = RGB(28, 12, 52), Glare = 0.18, Haze = 2.4 },
			cc = { b = -0.03, c = 0.22, s = 0.08, tint = RGB(242, 224, 255) },
			bloom = { i = 0.62, th = 1.78 },
		},
	}, function(env)
		local fx, ui, score, origin = env.fx, env.ui, env.score, env.origin
		local T_BURST = 10.2

		Kit.NewPart(fx, {
			Shape = Enum.PartType.Cylinder, Size = V(6, 150, 150),
			CFrame = origin * CFrame.new(0, -3, 0) * CFrame.Angles(0, 0, math.pi / 2),
			Color = RGB(76, 68, 92), Material = Enum.Material.Slate,
		})
		-- Hakai ilə dağılacaq daşlar
		local rocks = {}
		for i = 1, 16 do
			local s = Kit.Rnd(0.8, 1.8)
			local a = (i / 16) * math.pi * 2
			local r = Kit.Rnd(6, 14)
			local p = Kit.NewPart(fx, {
				Size = V(s, s * 0.8, s), Color = RGB(68, 60, 82), Material = Enum.Material.Slate,
				CFrame = origin * CFrame.new(math.cos(a) * r, s * 0.4, math.sin(a) * r),
			})
			table.insert(rocks, { part = p, a = a, r = r, h = Kit.Rnd(2, 8), spd = Kit.Rnd(0.5, 1.2) })
		end

		local fromRig = Kit.BuildFighter(fx, d.from, d, origin)
		local toRig = Kit.BuildFighter(fx, d.to, d, origin)
		local sc = fromRig and fromRig.model:GetScale() or 1
		if toRig then
			Kit.SetVisible(toRig, false)
			for _, ir in ipairs(toRig.irises) do
				ir.Color = HAKAI_L
				ir.Material = Enum.Material.Neon
			end
		end

		local hl = Instance.new("Highlight")
		hl.FillTransparency = 1
		hl.OutlineColor = HAKAI
		hl.OutlineTransparency = 0.25
		hl.DepthMode = Enum.HighlightDepthMode.Occluded
		if fromRig then hl.Parent = fromRig.model end

		local emit = Kit.NewPart(fx, { Size = V(3.4, 0.3, 3.4) * sc, CFrame = origin * CFrame.new(0, 0.3, 0), Transparency = 1 })
		local flames = Instance.new("ParticleEmitter")
		flames.Texture = "rbxasset://textures/particles/fire_main.dds"
		flames.Color = ColorSequence.new({
			ColorSequenceKeypoint.new(0, HAKAI),
			ColorSequenceKeypoint.new(0.6, HAKAI_L),
			ColorSequenceKeypoint.new(1, WHITE),
		})
		flames.LightEmission = 1
		flames.Squash = NumberSequence.new(1.65)
		flames.Size = NumberSequence.new({ NumberSequenceKeypoint.new(0, 1.65 * sc), NumberSequenceKeypoint.new(1, 0.2) })
		flames.Transparency = NumberSequence.new({ NumberSequenceKeypoint.new(0, 0.28), NumberSequenceKeypoint.new(1, 1) })
		flames.Lifetime = NumberRange.new(0.45, 0.9)
		flames.Speed = NumberRange.new(10, 18)
		flames.SpreadAngle = Vector2.new(16, 16)
		flames.Acceleration = V(0, 10, 0)
		flames.Rate = 20
		flames.EmissionDirection = Enum.NormalId.Top
		flames.Parent = emit

		local light = Instance.new("PointLight")
		light.Color = HAKAI
		light.Range = 28
		light.Brightness = 0.9
		light.Shadows = false
		light.Parent = emit

		score:music("beerus", { sync = os.clock() + T_BURST, fade = 1.2, mult = 0.55 })
		score:loop("wind", { vol = 0.4, fade = 0.6, key = "uWind" })

		local swapped = false
		local shake = 0

		return function(t: number, dt: number)
			if env.once("intro", true) then
				Kit.SetSubtitle(ui, "VEGETA", "\"Forget instinct... My power is pure Destruction!\"", HAKAI_L)
			end
			if env.once("vortex", t >= 3.5) then
				Kit.SetSubtitle(ui, "", "")
				Kit.ShowTitle(ui, "POWER OF DESTRUCTION", HAKAI_L)
				flames.Rate = 75
				score:sfx("powerUp", { vol = 0.95 })
				score:sfx("fireWhoosh", { vol = 0.85 })
				score:loop("rumble", { vol = 0.5, fade = 0.5, pitch = 0.7, key = "uRumble" })
				Kit.Tween(light, 2.0, { Brightness = 2.2 })
			end
			if env.once("unleash", t >= 7.2) then
				flames.Rate = 105
				score:sfx("scream", { vol = 0.95 })
				score:sfx("groundCrack", { vol = 0.9 })
				score:sfx("riser", { vol = 0.85 })
				shake = 0.95
			end
			if env.once("burst", t >= T_BURST) then
				swapped = true
				score:fade("uRumble", 0, 0.3)
				local GameAudio = require(game:GetService("ReplicatedStorage").Shared.GameAudio)
				GameAudio.setMusicVolume(1.2, 0.1)
				score:sfx("transform", { vol = 1.0 })
				score:sfx("cosmicBoom", { vol = 1.0 })
				score:sfx("bass", { vol = 1.0 })

				ui.flash.BackgroundColor3 = HAKAI_L
				ui.flash.BackgroundTransparency = 0.1
				Kit.Tween(ui.flash, 0.95, { BackgroundTransparency = 1 })
				Kit.Tween(light, 0.6, { Brightness = 1.65 })

				if fromRig then Kit.SetVisible(fromRig, false) end
				if toRig then
					Kit.SetVisible(toRig, true)
					hl.Parent = toRig.model
					hl.OutlineColor = HAKAI_L
					hl.OutlineTransparency = 0.14
				end
				-- Qayalar Hakai ilə yox olur
				for _, rk in ipairs(rocks) do
					rk.part.Color = HAKAI
					rk.part.Material = Enum.Material.Neon
					Kit.Tween(rk.part, 0.7, { Size = V(0.05, 0.05, 0.05), Transparency = 1 })
				end
				flames:Emit(70)
				flames.Rate = 70
				Kit.Shockwave(fx, origin * CFrame.new(0, 0.25, 0), HAKAI, 74 * sc, 0.9, 0.45)
				Kit.Shockwave(fx, origin * CFrame.new(0, 3.3 * sc, 0) * CFrame.Angles(0.3, 0, 0), HAKAI_L, 56 * sc, 1.15, 0.45)
				Kit.SetSubtitle(ui, "VEGETA", "\"Call this... Ultra Ego!\"", HAKAI_L)
				shake = 1.35
			end
			if env.once("card", t >= 14.0) then
				Kit.SetSubtitle(ui, "", "")
				Kit.ShowCard(ui, d, HAKAI, score)
			end
			if env.once("outro", t >= M.Duration - 0.8) then
				score:fade("uWind", 0, 0.6)
				Kit.FadeOutro(ui)
			end

			local p
			if not swapped then
				p = Kit.LerpPose(POSE.Ready, POSE.Cross, Kit.Smooth(Kit.Seg(t, 3.5, 5.2)))
				p = Kit.LerpPose(p, POSE.Unleash, Kit.Smooth(Kit.Seg(t, 7.0, 7.8)))
				Kit.PoseRig(fromRig, p, origin)
			else
				p = Kit.LerpPose(POSE.Unleash, POSE.EgoStance, Kit.Smooth(Kit.Seg(t, T_BURST + 0.3, T_BURST + 1.6)))
				p = table.clone(p)
				p.pel += V(0, math.sin(t * 2.5) * 0.035, 0)
				Kit.PoseRig(toRig, p, origin)
			end

			if not swapped and t >= 3.5 then
				local up = Kit.Smooth(Kit.Seg(t, 3.5, 7.5))
				for _, rk in ipairs(rocks) do
					rk.a += rk.spd * dt * 1.4
					local h = 0.5 + rk.h * up + math.sin(t * 3 + rk.a) * 0.3
					rk.part.CFrame = origin * CFrame.new(math.cos(rk.a) * rk.r * sc, h * sc, math.sin(rk.a) * rk.r * sc)
						* CFrame.Angles(t, rk.a, t * 0.7)
				end
			end

			if t > 3.5 and math.random() < 12 * dt then
				local c = (origin * CFrame.new(0, 3.4 * sc, 0)).Position
				Kit.Bolt(fx, c + V(Kit.Rnd(-1, 1), Kit.Rnd(-1.4, 1.5), Kit.Rnd(-1, 1)) * 1.6,
					c + V(Kit.Rnd(-1, 1), Kit.Rnd(-1.4, 1.7), Kit.Rnd(-1, 1)) * 5.2,
					math.random() < 0.5 and HAKAI or HAKAI_L, 0.11)
			end

			shake = math.max(0, shake - dt * 1.5)

			local camPos, camLook, fov = V(0, 4, -10), V(0, 4, 0), 50
			if t < 3.5 then
				local k = Kit.Smooth(Kit.Seg(t, 0, 3.5))
				camPos = V(2.6, 4.2, -8.2):Lerp(V(0.8, 4.5, -5.2), k) * sc
				camLook = V(0, 4.4, 0) * sc
				fov = 44
			elseif t < 7.2 then
				local k = Kit.Seg(t, 3.5, 7.2)
				local a = -0.3 + k * 1.3
				camPos = V(math.sin(a) * 11, 2.8 + 1.8 * k, -math.cos(a) * 11) * sc
				camLook = V(0, 4.0, 0) * sc
				fov = 54
			elseif t < T_BURST then
				local k = Kit.Smooth(Kit.Seg(t, 7.2, T_BURST))
				camPos = V(0, 3.0, -9.5):Lerp(V(0, 3.8, -13.5), k) * sc
				camLook = V(0, 4.3, 0) * sc
				fov = 56 + 10 * k
			elseif t < 14.0 then
				local k = Kit.Smooth(Kit.Seg(t, T_BURST, 14.0))
				camPos = V(-3.4, 2.2, -11.5):Lerp(V(-1.0, 4.3, -6.8), k) * sc
				camLook = V(0, 4.5, 0) * sc
				fov = 56 - 10 * k
			else
				local k = Kit.Smooth(Kit.Seg(t, 14.0, M.Duration))
				local a = -0.18 + 0.42 * k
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
