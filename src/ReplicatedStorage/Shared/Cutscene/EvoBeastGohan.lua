-- ModuleScript: ReplicatedStorage/Shared/Cutscene/EvoBeastGohan (yalnız client)
-- DBS: Super Hero — Beast Gohan Oyanışı (18.5s):
--   0.0 -  3.5s  Fırtınalı qaranlıq krater, Ultimate Gohan bir dizi üstə ("That's... enough...")
--   3.5 -  6.2s  Sükut, ürək döyüntüsü, üzə yaxınlaşma
--   6.2 -  7.1s  İKONİK QIRMIZI XƏTT (Red Line Snap!) — ekran qaralır, qırmızı üfüqi xətt kəsir!
--   7.1 - 10.2s  Qırmızı-bənövşəyi şimşək fırtınası və qəzəb qışqırığı
--  10.2 - 13.8s  PARTLAYIŞ! Beast Gohan (AzureVexkai) gümüş saç + qırmızı göz + soyuq baxış ("Now it's my turn.")
--  13.8 - 18.5s  Qəhrəman dövrəsi + Evolution Complete kartı
local Kit = require(script.Parent:WaitForChild("EvoCinematicKit"))

local M = {}
M.Duration = 18.5

local V = Vector3.new
local RGB = Color3.fromRGB
local WHITE = Color3.new(1, 1, 1)
local CRIMSON = RGB(255, 45, 85)
local MAGENTA = RGB(215, 75, 255)
local SILVER = RGB(230, 235, 250)
local J = Kit.Joints

local POSE = {
	Kneel = Kit.MakePose({
		pel = V(0, -1.1, 0), pelR = V(0, 0, 0),
		chest = V(-0.45, 0, 0), head = V(-0.4, 0, 0),
		uaR = V(0.7, 0, 0.2), laR = V(0.65, 0, -0.25),
		uaL = V(0.7, 0, -0.2), laL = V(0.65, 0, 0.25),
		fR = J.FootR + V(0.2, 0, -0.7), fL = J.FootL + V(-0.2, 0, 0.85),
		frR = V(0, -0.1, 0), frL = V(-0.65, 0, 0),
	}),
	SnapRoar = Kit.MakePose({
		pel = V(0, -0.45, 0), pelR = V(0, 0, 0),
		chest = V(0.38, 0, 0), head = V(0.55, 0, 0),
		uaR = V(-0.12, 0, 1.08), laR = V(0.35, 0, -0.15),
		uaL = V(-0.12, 0, -1.08), laL = V(0.35, 0, 0.15),
		fR = J.FootR + V(0.55, 0, 0.15), fL = J.FootL + V(-0.55, 0, 0.15),
		frR = V(0, -0.3, 0), frL = V(0, 0.3, 0),
	}),
	BeastGlare = Kit.MakePose({
		pel = V(0, -0.12, 0), pelR = V(0, -0.14, 0),
		chest = V(0.06, 0.12, 0), head = V(-0.08, 0.04, 0),
		uaR = V(0.14, 0, 0.32), laR = V(0.42, 0, -0.1),
		uaL = V(0.18, 0, -0.32), laL = V(0.4, 0, 0.1),
		fR = J.FootR + V(0.32, 0, 0.18), fL = J.FootL + V(-0.3, 0, -0.18),
		frR = V(0, -0.25, 0), frL = V(0, 0.2, 0),
	}),
}

function M.Play(d)
	Kit.PreloadMusic("gohan")
	Kit.Run(d, {
		duration = M.Duration,
		accent = CRIMSON,
		keepMusic = 10,
		origin = CFrame.new(0, 3700, 0),
		lighting = {
			stars = 1600,
			light = {
				ClockTime = 0, Brightness = 1.35, ExposureCompensation = 0.04,
				OutdoorAmbient = RGB(52, 34, 64), Ambient = RGB(28, 18, 36),
				ColorShift_Top = RGB(145, 70, 150), ColorShift_Bottom = RGB(70, 24, 48),
				FogColor = RGB(30, 18, 42), FogStart = 35, FogEnd = 300,
			},
			atm = { Density = 0.4, Offset = 0.1, Color = RGB(96, 48, 110), Decay = RGB(28, 16, 42), Glare = 0.12, Haze = 2.6 },
			cc = { b = -0.04, c = 0.2, s = -0.15, tint = RGB(240, 224, 248) },
			bloom = { i = 0.6, th = 1.78 },
		},
	}, function(env)
		local fx, ui, score, origin = env.fx, env.ui, env.score, env.origin
		local T_BURST = 10.2

		Kit.NewPart(fx, {
			Shape = Enum.PartType.Cylinder, Size = V(6, 145, 145),
			CFrame = origin * CFrame.new(0, -3, 0) * CFrame.Angles(0, 0, math.pi / 2),
			Color = RGB(76, 74, 88), Material = Enum.Material.Slate,
		})
		local rng = Random.new(2022)
		for i = 1, 14 do
			local a = (i / 14) * math.pi * 2
			local r = rng:NextNumber(24, 52)
			local h = rng:NextNumber(6, 18)
			Kit.NewPart(fx, {
				Size = V(rng:NextNumber(4, 7), h, rng:NextNumber(4, 7)),
				CFrame = origin * CFrame.new(math.cos(a) * r, h * 0.4, math.sin(a) * r) * CFrame.Angles(rng:NextNumber(-0.2, 0.2), a, 0),
				Color = RGB(56, 54, 68), Material = Enum.Material.Slate,
			})
		end

		local fromRig = Kit.BuildFighter(fx, d.from, d, origin)
		local toRig = Kit.BuildFighter(fx, d.to, d, origin)
		local sc = fromRig and fromRig.model:GetScale() or 1
		if toRig then
			Kit.SetVisible(toRig, false)
			for _, ir in ipairs(toRig.irises) do
				ir.Color = CRIMSON
				ir.Material = Enum.Material.Neon
			end
		end

		local hl = Instance.new("Highlight")
		hl.FillTransparency = 1
		hl.OutlineColor = CRIMSON
		hl.OutlineTransparency = 1
		hl.DepthMode = Enum.HighlightDepthMode.Occluded
		if fromRig then hl.Parent = fromRig.model end

		local emit = Kit.NewPart(fx, { Size = V(3.2, 0.3, 3.2) * sc, CFrame = origin * CFrame.new(0, 0.3, 0), Transparency = 1 })
		local flames = Instance.new("ParticleEmitter")
		flames.Texture = "rbxasset://textures/particles/fire_main.dds"
		flames.Color = ColorSequence.new({
			ColorSequenceKeypoint.new(0, MAGENTA),
			ColorSequenceKeypoint.new(0.5, CRIMSON),
			ColorSequenceKeypoint.new(1, SILVER),
		})
		flames.LightEmission = 1
		flames.Squash = NumberSequence.new(1.6)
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
		light.Color = CRIMSON
		light.Range = 28
		light.Brightness = 0.5
		light.Shadows = false
		light.Parent = emit

		score:loop("wind", { vol = 0.45, fade = 0.6, key = "bWind" })

		local swapped = false
		local shake = 0

		return function(t: number, dt: number)
			if env.once("intro", true) then
				Kit.SetSubtitle(ui, "GOHAN", "\"That's... enough...\"", SILVER)
			end
			if env.once("silence", t >= 3.5) then
				Kit.SetSubtitle(ui, "", "")
				score:fade("bWind", 0, 0.4)
				score:sfx("heartbeat", { vol = 1.0 })
				Kit.Tween(env.light.cc, 1.4, { Saturation = -0.7, Contrast = 0.26 })
			end
			if env.once("hb2", t >= 4.9) then
				score:sfx("heartbeat", { vol = 1.0, pitch = 1.15 })
			end
			-- İKONİK QIRMIZI XƏTT (6.2s)
			if env.once("redline", t >= 6.2) then
				ui.tint.BackgroundColor3 = Color3.new(0, 0, 0)
				ui.tint.BackgroundTransparency = 0.15
				ui.redLine.Visible = true
				ui.redLine.Size = UDim2.fromScale(1, 0.004)
				Kit.Tween(ui.redLine, 0.14, { Size = UDim2.fromScale(1, 0.022) })
				score:sfx("gong", { vol = 0.9, pitch = 1.35 })
				score:sfx("glass", { vol = 0.95 })
				score:music("gohan", { sync = os.clock() + (T_BURST - t), fade = 0.2, mult = 0.65 })
			end
			if env.once("roar", t >= 7.0) then
				ui.redLine.Visible = false
				Kit.Tween(ui.tint, 0.4, { BackgroundTransparency = 1 })
				Kit.ShowTitle(ui, "THE BEAST AWAKENS", CRIMSON)
				flames.Rate = 95
				hl.OutlineTransparency = 0.2
				Kit.Tween(light, 1.5, { Brightness = 2.2 })
				Kit.Tween(env.light.cc, 1.0, { Saturation = 0.1, TintColor = RGB(255, 222, 240) })
				score:sfx("scream", { vol = 1.0 })
				score:sfx("lightning", { vol = 0.9 })
				score:sfx("groundCrack", { vol = 0.9 })
				shake = 1.0
			end
			if env.once("burst", t >= T_BURST) then
				swapped = true
				local GameAudio = require(game:GetService("ReplicatedStorage").Shared.GameAudio)
				GameAudio.setMusicVolume(1.2, 0.1)
				score:sfx("transform", { vol = 1.0 })
				score:sfx("cosmicBoom", { vol = 1.0 })
				score:sfx("bass", { vol = 1.0 })

				ui.flash.BackgroundColor3 = CRIMSON
				ui.flash.BackgroundTransparency = 0.12
				Kit.Tween(ui.flash, 0.95, { BackgroundTransparency = 1 })
				Kit.Tween(light, 0.6, { Brightness = 1.6, Color = MAGENTA })

				if fromRig then Kit.SetVisible(fromRig, false) end
				if toRig then
					Kit.SetVisible(toRig, true)
					hl.Parent = toRig.model
					hl.OutlineColor = CRIMSON
					hl.OutlineTransparency = 0.12
				end
				flames:Emit(65)
				flames.Rate = 65
				Kit.Shockwave(fx, origin * CFrame.new(0, 0.25, 0), CRIMSON, 72 * sc, 0.9, 0.4)
				Kit.Shockwave(fx, origin * CFrame.new(0, 3.3 * sc, 0) * CFrame.Angles(0.3, 0, 0), MAGENTA, 54 * sc, 1.15, 0.45)
				Kit.SetSubtitle(ui, "GOHAN", "\"Now it's my turn.\"", CRIMSON)
				shake = 1.35
			end
			if env.once("card", t >= 14.0) then
				Kit.SetSubtitle(ui, "", "")
				Kit.ShowCard(ui, d, CRIMSON, score)
			end
			if env.once("outro", t >= M.Duration - 0.8) then
				Kit.FadeOutro(ui)
			end

			local p
			if not swapped then
				p = Kit.LerpPose(POSE.Kneel, POSE.SnapRoar, Kit.Smooth(Kit.Seg(t, 6.8, 7.6)))
				Kit.PoseRig(fromRig, p, origin)
			else
				p = Kit.LerpPose(POSE.SnapRoar, POSE.BeastGlare, Kit.Smooth(Kit.Seg(t, T_BURST + 0.25, T_BURST + 1.5)))
				p = table.clone(p)
				p.pel += V(0, math.sin(t * 2.4) * 0.035, 0)
				Kit.PoseRig(toRig, p, origin)
			end

			-- Qırmızı-bənövşəyi şimşəklər
			if t > 7.0 and math.random() < (swapped and 10 or 18) * dt then
				local c = (origin * CFrame.new(0, 3.5 * sc, 0)).Position
				Kit.Bolt(fx, c + V(Kit.Rnd(-1, 1), Kit.Rnd(-1.4, 1.6), Kit.Rnd(-1, 1)) * 1.5,
					c + V(Kit.Rnd(-1, 1), Kit.Rnd(-1.4, 1.8), Kit.Rnd(-1, 1)) * 5.2,
					math.random() < 0.5 and CRIMSON or MAGENTA, 0.11)
			end

			shake = math.max(0, shake - dt * 1.5)

			local camPos, camLook, fov = V(0, 4, -10), V(0, 4, 0), 50
			if t < 3.5 then
				local k = Kit.Smooth(Kit.Seg(t, 0, 3.5))
				camPos = V(3.2, 2.8, -8.2):Lerp(V(1.5, 3.0, -5.8), k) * sc
				camLook = V(0, 3.2, 0) * sc
				fov = 46
			elseif t < 7.0 then
				local k = Kit.Smooth(Kit.Seg(t, 3.5, 6.2))
				camPos = V(0.5, 3.4, -5.2):Lerp(V(0.1, 3.5, -3.4), k) * sc
				camLook = V(0, 3.6, 0) * sc
				fov = 42 - 8 * k
			elseif t < T_BURST then
				local k = Kit.Smooth(Kit.Seg(t, 7.0, T_BURST))
				camPos = V(-3.5, 2.6, -10.0):Lerp(V(0, 3.8, -13.5), k) * sc
				camLook = V(0, 4.3, 0) * sc
				fov = 56 + 10 * k
			elseif t < 14.0 then
				local k = Kit.Smooth(Kit.Seg(t, T_BURST, 14.0))
				camPos = V(-2.5, 2.2, -11.5):Lerp(V(-0.8, 4.4, -6.5), k) * sc
				camLook = V(0, 4.6, 0) * sc
				fov = 56 - 12 * k
			else
				local k = Kit.Smooth(Kit.Seg(t, 14.0, M.Duration))
				local a = -0.18 + 0.4 * k
				camPos = V(math.sin(a) * 10.5, 3.9, -math.cos(a) * 10.5) * sc
				camLook = V(0, 4.2, 0) * sc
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
