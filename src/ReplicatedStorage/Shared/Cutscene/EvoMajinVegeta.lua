-- ModuleScript: ReplicatedStorage/Shared/Cutscene/EvoMajinVegeta (yalnız client)
-- Babidi-nin Majin Vegeta Oyanışı (18.5s):
--   0.0 -  3.6s  Vegeta başını tutub əzab içində çökür, tünd bənövşəyi sehr dumanı ("Get out of my head...!!")
--   3.6 -  7.2s  Yerdə işıqlı bənövşəyi çatlar yayılır, Vegeta müqaviməti buraxıb qürurla gülümsəyir
--   7.2 - 10.5s  Alnında "M" damğası parlayır + qızılı-qaranlıq SSJ2 qışqırığı!
--  10.5 - 13.8s  PARTLAYIŞ! Majin Vegeta (Kairex) + qızılı SSJ2 aurası + mavi ildırımlar + Vegeta teması!
--  13.8 - 18.5s  Qəhrəman dövrəsi + Evolution Complete kartı
local Kit = require(script.Parent:WaitForChild("EvoCinematicKit"))

local M = {}
M.Duration = 18.5

local V = Vector3.new
local RGB = Color3.fromRGB
local WHITE = Color3.new(1, 1, 1)
local MAJIN = RGB(235, 65, 175)
local GOLD = RGB(255, 215, 70)
local BLUE = RGB(110, 195, 255)
local J = Kit.Joints

local POSE = {
	Clutch = Kit.MakePose({
		pel = V(0, -0.7, 0), pelR = V(0, 0, 0),
		chest = V(-0.42, 0, 0), head = V(-0.38, 0, 0),
		uaR = V(2.15, 0, -0.15), laR = V(1.85, 0, -0.5),
		uaL = V(2.15, 0, 0.15), laL = V(1.85, 0, 0.5),
		fR = J.FootR + V(0.35, 0, 0.25), fL = J.FootL + V(-0.35, 0, -0.25),
		frR = V(0, -0.25, 0), frL = V(0, 0.25, 0),
	}),
	Roar = Kit.MakePose({
		pel = V(0, -0.5, 0), pelR = V(0, 0, 0),
		chest = V(0.36, 0, 0), head = V(0.5, 0, 0),
		uaR = V(-0.1, 0, 1.0), laR = V(0.4, 0, -0.15),
		uaL = V(-0.1, 0, -1.0), laL = V(0.4, 0, 0.15),
		fR = J.FootR + V(0.55, 0, 0.15), fL = J.FootL + V(-0.55, 0, 0.15),
		frR = V(0, -0.3, 0), frL = V(0, 0.3, 0),
	}),
	MajinPride = Kit.MakePose({
		pel = V(0, -0.14, 0), pelR = V(0, -0.16, 0),
		chest = V(0.08, 0.12, 0), head = V(-0.06, 0.06, 0),
		uaR = V(0.45, 0, 0.3), laR = V(1.4, 0, -0.2),
		uaL = V(0.12, 0, -0.32), laL = V(0.45, 0, 0.12),
		fR = J.FootR + V(0.34, 0, 0.2), fL = J.FootL + V(-0.32, 0, -0.2),
		frR = V(0, -0.28, 0), frL = V(0, 0.2, 0),
	}),
}

function M.Play(d)
	Kit.PreloadMusic("vegeta")
	Kit.Run(d, {
		duration = M.Duration,
		accent = MAJIN,
		keepMusic = 10,
		origin = CFrame.new(0, 3850, 0),
		lighting = {
			stars = 1500,
			light = {
				ClockTime = 0, Brightness = 1.4, ExposureCompensation = 0.05,
				OutdoorAmbient = RGB(62, 34, 68), Ambient = RGB(32, 18, 38),
				ColorShift_Top = RGB(165, 70, 185), ColorShift_Bottom = RGB(80, 30, 75),
				FogColor = RGB(34, 18, 46), FogStart = 38, FogEnd = 310,
			},
			atm = { Density = 0.38, Offset = 0.12, Color = RGB(115, 48, 130), Decay = RGB(32, 16, 48), Glare = 0.15, Haze = 2.5 },
			cc = { b = -0.04, c = 0.22, s = -0.05, tint = RGB(246, 222, 255) },
			bloom = { i = 0.6, th = 1.76 },
		},
	}, function(env)
		local fx, ui, score, origin = env.fx, env.ui, env.score, env.origin
		local T_BURST = 10.5

		Kit.NewPart(fx, {
			Shape = Enum.PartType.Cylinder, Size = V(6, 145, 145),
			CFrame = origin * CFrame.new(0, -3, 0) * CFrame.Angles(0, 0, math.pi / 2),
			Color = RGB(84, 72, 92), Material = Enum.Material.Slate,
		})
		-- Yerdə işıqlı bənövşəyi sehr çatları
		local cracks = {}
		for i = 1, 8 do
			local a = (i / 8) * math.pi * 2
			local c = Kit.NewPart(fx, {
				Size = V(0.45, 0.08, 1), Color = MAJIN, Transparency = 1,
				CFrame = origin * CFrame.new(math.cos(a) * 2, 0.06, math.sin(a) * 2) * CFrame.Angles(0, -a + math.pi / 2, 0),
			})
			table.insert(cracks, { part = c, a = a })
		end

		local fromRig = Kit.BuildFighter(fx, d.from, d, origin)
		local toRig = Kit.BuildFighter(fx, d.to, d, origin)
		local sc = fromRig and fromRig.model:GetScale() or 1
		if toRig then Kit.SetVisible(toRig, false) end

		local hl = Instance.new("Highlight")
		hl.FillTransparency = 1
		hl.OutlineColor = MAJIN
		hl.OutlineTransparency = 0.25
		hl.DepthMode = Enum.HighlightDepthMode.Occluded
		if fromRig then hl.Parent = fromRig.model end

		local emit = Kit.NewPart(fx, { Size = V(3.2, 0.3, 3.2) * sc, CFrame = origin * CFrame.new(0, 0.3, 0), Transparency = 1 })
		local flames = Instance.new("ParticleEmitter")
		flames.Texture = "rbxasset://textures/particles/fire_main.dds"
		flames.Color = ColorSequence.new(MAJIN, GOLD)
		flames.LightEmission = 1
		flames.Squash = NumberSequence.new(1.5)
		flames.Size = NumberSequence.new({ NumberSequenceKeypoint.new(0, 1.5 * sc), NumberSequenceKeypoint.new(1, 0.2) })
		flames.Transparency = NumberSequence.new({ NumberSequenceKeypoint.new(0, 0.3), NumberSequenceKeypoint.new(1, 1) })
		flames.Lifetime = NumberRange.new(0.45, 0.85)
		flames.Speed = NumberRange.new(9, 17)
		flames.SpreadAngle = Vector2.new(14, 14)
		flames.Acceleration = V(0, 9, 0)
		flames.Rate = 30
		flames.EmissionDirection = Enum.NormalId.Top
		flames.Parent = emit

		local light = Instance.new("PointLight")
		light.Color = MAJIN
		light.Range = 28
		light.Brightness = 1.1
		light.Shadows = false
		light.Parent = emit

		score:music("vegeta", { sync = os.clock() + T_BURST, fade = 1.2, mult = 0.5 })
		score:loop("rumble", { vol = 0.45, fade = 0.6, pitch = 0.65, key = "mRumble" })

		local swapped = false
		local shake = 0

		return function(t: number, dt: number)
			if env.once("intro", true) then
				Kit.SetSubtitle(ui, "VEGETA", "\"Get out of my head...!!\"", MAJIN)
				score:sfx("magic", { vol = 0.85 })
			end
			if env.once("accept", t >= 3.8) then
				Kit.SetSubtitle(ui, "VEGETA", "\"Give me back the ruthless Saiyan I used to be!\"", GOLD)
				score:sfx("groundCrack", { vol = 0.85 })
				score:sfx("powerUp", { vol = 0.9 })
				flames.Rate = 65
			end
			if env.once("mark", t >= 7.2) then
				Kit.SetSubtitle(ui, "", "")
				Kit.ShowTitle(ui, "THE MAJIN SEAL", MAJIN)
				score:sfx("scream", { vol = 0.95 })
				score:sfx("zap", { vol = 0.95 })
				score:sfx("riser", { vol = 0.8 })
				flames.Color = ColorSequence.new(GOLD, WHITE)
				flames.Rate = 95
				Kit.Tween(light, 1.5, { Color = GOLD, Brightness = 2.2 })
				shake = 0.9
			end
			if env.once("burst", t >= T_BURST) then
				swapped = true
				score:fade("mRumble", 0, 0.3)
				local GameAudio = require(game:GetService("ReplicatedStorage").Shared.GameAudio)
				GameAudio.setMusicVolume(1.2, 0.1)
				score:sfx("transform", { vol = 1.0 })
				score:sfx("cosmicBoom", { vol = 1.0 })
				score:sfx("bass", { vol = 1.0 })

				ui.flash.BackgroundColor3 = GOLD
				ui.flash.BackgroundTransparency = 0.1
				Kit.Tween(ui.flash, 0.95, { BackgroundTransparency = 1 })
				Kit.Tween(light, 0.6, { Brightness = 1.6, Color = GOLD })

				if fromRig then Kit.SetVisible(fromRig, false) end
				if toRig then
					Kit.SetVisible(toRig, true)
					hl.Parent = toRig.model
					hl.OutlineColor = GOLD
					hl.OutlineTransparency = 0.15
				end
				flames:Emit(65)
				flames.Rate = 65
				Kit.Shockwave(fx, origin * CFrame.new(0, 0.25, 0), MAJIN, 70 * sc, 0.9, 0.4)
				Kit.Shockwave(fx, origin * CFrame.new(0, 3.2 * sc, 0) * CFrame.Angles(0.3, 0, 0), GOLD, 54 * sc, 1.15, 0.45)
				Kit.SetSubtitle(ui, "MAJIN VEGETA", "\"I'm finally free... Kakarot!\"", GOLD)
				shake = 1.3
			end
			if env.once("card", t >= 14.0) then
				Kit.SetSubtitle(ui, "", "")
				Kit.ShowCard(ui, d, MAJIN, score)
			end
			if env.once("outro", t >= M.Duration - 0.8) then
				Kit.FadeOutro(ui)
			end

			-- Yerdəki çatlar böyüyür
			local ck = Kit.Smooth(Kit.Seg(t, 3.5, 8.0))
			for _, c in ipairs(cracks) do
				local len = 2 + 18 * ck * sc
				c.part.Size = V(0.45, 0.08, len)
				c.part.CFrame = origin * CFrame.new(math.cos(c.a) * (len * 0.5 + 1), 0.06, math.sin(c.a) * (len * 0.5 + 1))
					* CFrame.Angles(0, -c.a + math.pi / 2, 0)
				c.part.Transparency = 1 - 0.85 * ck
			end

			local p
			if not swapped then
				p = Kit.LerpPose(POSE.Clutch, POSE.Roar, Kit.Smooth(Kit.Seg(t, 6.9, 7.7)))
				if t < 6.8 then
					p = table.clone(p)
					p.chest += V(0, math.sin(t * 7) * 0.14, math.sin(t * 9) * 0.08)
				end
				Kit.PoseRig(fromRig, p, origin)
			else
				p = Kit.LerpPose(POSE.Roar, POSE.MajinPride, Kit.Smooth(Kit.Seg(t, T_BURST + 0.3, T_BURST + 1.6)))
				p = table.clone(p)
				p.pel += V(0, math.sin(t * 2.5) * 0.035, 0)
				Kit.PoseRig(toRig, p, origin)
			end

			-- Mavi SSJ2 & Majin ildırımları
			if math.random() < (swapped and 12 or 14) * dt then
				local c = (origin * CFrame.new(0, 3.3 * sc, 0)).Position
				Kit.Bolt(fx, c + V(Kit.Rnd(-1, 1), Kit.Rnd(-1.4, 1.5), Kit.Rnd(-1, 1)) * 1.5,
					c + V(Kit.Rnd(-1, 1), Kit.Rnd(-1.4, 1.6), Kit.Rnd(-1, 1)) * 5.0,
					swapped and BLUE or MAJIN, 0.11)
			end

			shake = math.max(0, shake - dt * 1.5)

			local camPos, camLook, fov = V(0, 4, -10), V(0, 4, 0), 50
			if t < 3.8 then
				local k = Kit.Smooth(Kit.Seg(t, 0, 3.8))
				camPos = V(-2.8, 3.5, -7.8):Lerp(V(-1.4, 3.6, -5.2), k) * sc
				camLook = V(0, 3.7, 0) * sc
				fov = 46
			elseif t < 7.2 then
				local k = Kit.Smooth(Kit.Seg(t, 3.8, 7.2))
				camPos = V(2.4, 4.0, -6.2):Lerp(V(0.4, 4.4, -4.0), k) * sc
				camLook = V(0, 4.3, 0) * sc
				fov = 42
			elseif t < T_BURST then
				local k = Kit.Smooth(Kit.Seg(t, 7.2, T_BURST))
				camPos = V(0, 3.2, -9.2):Lerp(V(0, 3.8, -13.2), k) * sc
				camLook = V(0, 4.2, 0) * sc
				fov = 54 + 10 * k
			elseif t < 14.0 then
				local k = Kit.Smooth(Kit.Seg(t, T_BURST, 14.0))
				camPos = V(3.2, 2.4, -11.0):Lerp(V(1.2, 4.2, -6.8), k) * sc
				camLook = V(0, 4.4, 0) * sc
				fov = 56 - 10 * k
			else
				local k = Kit.Smooth(Kit.Seg(t, 14.0, M.Duration))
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
