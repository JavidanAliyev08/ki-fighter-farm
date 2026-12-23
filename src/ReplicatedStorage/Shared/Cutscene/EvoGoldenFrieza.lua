-- ModuleScript: ReplicatedStorage/Shared/Cutscene/EvoGoldenFrieza (yalnız client)
-- Resurrection 'F' Golden Frieza Transformasiyası (18.5s):
--   0.0 -  2.4s  Final Form Frieza məğrur duruş, tünd bənövşəyi təzyiq ("Allow me to show you...")
--   2.4 -  5.4s  Ayaqları bir-birinə birləşir, zərif şəkildə havaya yüksəlir, bənövşəyi-qızılı enerji halqaları
--   5.4 -  8.2s  İkonik poza: havada ayaqlar bitişik, qollar tam yana açıq, baş arxaya atılıb + qızılı işıq sütunu!
--   8.2 - 10.5s  Kamera qızılı sütunun ətrafında yuxarı fırlanır, bədən metalik qızıla bürünür
--  10.5 - 13.8s  PARTLAYIŞ! Golden Frieza (LordBast) qızılı-bənövşəyi parıltı ilə süzülür + Frieza tema musiqisi!
--  13.8 - 18.5s  Alçaq rakurslu əzəmətli dövrə + Evolution Complete kartı
local Kit = require(script.Parent:WaitForChild("EvoCinematicKit"))

local M = {}
M.Duration = 18.5

local V = Vector3.new
local RGB = Color3.fromRGB
local WHITE = Color3.new(1, 1, 1)
local GOLD = RGB(255, 210, 55)
local GOLD_BRIGHT = RGB(255, 240, 140)
local PURPLE = RGB(165, 65, 235)
local J = Kit.Joints

local POSE = {
	-- Məğrur dik duruş
	Regal = Kit.MakePose({
		pel = V(0, -0.05, 0), pelR = V(0, -0.1, 0),
		chest = V(0.06, 0.08, 0), head = V(-0.08, 0.04, 0),
		uaR = V(0.08, 0, 0.22), laR = V(0.28, 0, -0.08),
		uaL = V(0.08, 0, -0.22), laL = V(0.28, 0, 0.08),
		fR = J.FootR + V(0.15, 0, 0.05), fL = J.FootL + V(-0.15, 0, -0.05),
		frR = V(0, -0.2, 0), frL = V(0, 0.2, 0),
	}),
	-- Ayaqlar bir-birinə bitişir, qollar yüngül yığılıb yüksəlir
	Rise = Kit.MakePose({
		pel = V(0, 0.1, 0), pelR = V(0.05, 0, 0),
		chest = V(0.12, 0, 0), head = V(0.18, 0, 0),
		uaR = V(0.15, 0, 0.35), laR = V(0.45, 0, -0.15),
		uaL = V(0.15, 0, -0.35), laL = V(0.45, 0, 0.15),
		fR = V(0.22, 0.38, 0.06), fL = V(-0.22, 0.38, 0.06),
		frR = V(-0.65, 0, 0), frL = V(-0.65, 0, 0),
	}),
	-- İKONİK GOLDEN FRIEZA POZASI: ayaqlar tam bitişik, qollar iki yana geniş açıq, baş arxaya atılıb!
	AscendOpen = Kit.MakePose({
		pel = V(0, 0.15, 0), pelR = V(0.12, 0, 0),
		chest = V(0.36, 0, 0), head = V(0.54, 0, 0),
		uaR = V(-0.1, 0, 1.38), laR = V(0.18, 0, -0.05),
		uaL = V(-0.1, 0, -1.38), laL = V(0.18, 0, 0.05),
		fR = V(0.18, 0.28, 0.14), fL = V(-0.18, 0.28, 0.14),
		frR = V(-0.8, 0, 0), frL = V(-0.8, 0, 0),
	}),
	-- Final: havada süzülən əzəmətli qızıl duruş (bir diz yüngül bükük, qollar açıq/göstərişli)
	GoldenHover = Kit.MakePose({
		pel = V(0, 0, 0), pelR = V(0, -0.14, 0),
		chest = V(0.08, 0.12, 0), head = V(-0.08, 0.04, 0),
		uaR = V(0.18, 0, 0.62), laR = V(0.55, 0, -0.22),
		uaL = V(0.18, 0, -0.62), laL = V(0.55, 0, 0.22),
		fR = V(0.36, 0.42, 0.12), fL = V(-0.42, 0.95, -0.35),
		frR = V(-0.65, -0.1, 0), frL = V(-0.75, 0.1, 0),
	}),
}

function M.Play(d)
	Kit.PreloadMusic("frieza")
	Kit.Run(d, {
		duration = M.Duration,
		accent = GOLD,
		keepMusic = 10,
		origin = CFrame.new(0, 3400, 0),
		lighting = {
			stars = 2000,
			light = {
				ClockTime = 0, Brightness = 1.6, ExposureCompensation = 0.08,
				OutdoorAmbient = RGB(58, 46, 76), Ambient = RGB(30, 24, 42),
				ColorShift_Top = RGB(180, 130, 230), ColorShift_Bottom = RGB(80, 52, 30),
				FogColor = RGB(36, 24, 52), FogStart = 45, FogEnd = 340,
			},
			atm = { Density = 0.34, Offset = 0.14, Color = RGB(120, 82, 160), Decay = RGB(38, 24, 58), Glare = 0.2, Haze = 2.2 },
			cc = { b = -0.02, c = 0.18, s = 0.08, tint = RGB(255, 244, 224) },
			bloom = { i = 0.6, th = 1.78 },
		},
	}, function(env)
		local fx, ui, score, origin = env.fx, env.ui, env.score, env.origin
		local T_BURST = 10.5

		-- Səhnə: qayalıq krater
		Kit.NewPart(fx, {
			Shape = Enum.PartType.Cylinder, Size = V(6, 150, 150),
			CFrame = origin * CFrame.new(0, -3, 0) * CFrame.Angles(0, 0, math.pi / 2),
			Color = RGB(125, 112, 102), Material = Enum.Material.Slate,
		})
		local rng = Random.new(530000)
		for i = 1, 16 do
			local a = (i / 16) * math.pi * 2
			local r = rng:NextNumber(24, 54)
			local h = rng:NextNumber(6, 18)
			Kit.NewPart(fx, {
				Size = V(rng:NextNumber(4, 8), h, rng:NextNumber(4, 8)),
				CFrame = origin * CFrame.new(math.cos(a) * r, h * 0.4, math.sin(a) * r) * CFrame.Angles(rng:NextNumber(-0.2, 0.2), a, 0),
				Color = RGB(92, 82, 76), Material = Enum.Material.Slate,
			})
		end

		local baseCF = origin
		local fromRig = Kit.BuildFighter(fx, d.from, d, baseCF)
		local toRig = Kit.BuildFighter(fx, d.to, d, baseCF)
		local sc = fromRig and fromRig.model:GetScale() or 1
		if toRig then
			Kit.SetVisible(toRig, false)
			for _, ir in ipairs(toRig.irises) do
				ir.Color = RGB(255, 45, 55)
				ir.Material = Enum.Material.Neon
			end
		end

		local hl = Instance.new("Highlight")
		hl.FillTransparency = 1
		hl.OutlineColor = PURPLE
		hl.OutlineTransparency = 0.25
		hl.DepthMode = Enum.HighlightDepthMode.Occluded
		if fromRig then hl.Parent = fromRig.model end

		-- Qızılı işıq sütunu və hissəciklər
		local pillar = Kit.NewPart(fx, {
			Shape = Enum.PartType.Cylinder, Size = V(160, 0.2, 0.2),
			CFrame = origin * CFrame.new(0, 80, 0) * CFrame.Angles(0, 0, math.pi / 2),
			Color = GOLD, Transparency = 1,
		})
		local emit = Kit.NewPart(fx, { Size = V(3, 0.3, 3) * sc, CFrame = origin * CFrame.new(0, 0.4, 0), Transparency = 1 })
		local flames = Instance.new("ParticleEmitter")
		flames.Texture = "rbxasset://textures/particles/fire_main.dds"
		flames.Color = ColorSequence.new(PURPLE, GOLD)
		flames.LightEmission = 1
		flames.Squash = NumberSequence.new(1.5)
		flames.Size = NumberSequence.new({ NumberSequenceKeypoint.new(0, 1.4 * sc), NumberSequenceKeypoint.new(1, 0.2) })
		flames.Transparency = NumberSequence.new({ NumberSequenceKeypoint.new(0, 0.32), NumberSequenceKeypoint.new(1, 1) })
		flames.Lifetime = NumberRange.new(0.5, 0.95)
		flames.Speed = NumberRange.new(9, 16)
		flames.SpreadAngle = Vector2.new(14, 14)
		flames.Acceleration = V(0, 8, 0)
		flames.Rate = 0
		flames.EmissionDirection = Enum.NormalId.Top
		flames.Parent = emit

		local sparkles = Instance.new("ParticleEmitter")
		sparkles.Texture = "rbxasset://textures/particles/sparkles_main.dds"
		sparkles.Color = ColorSequence.new(WHITE, GOLD)
		sparkles.LightEmission = 1
		sparkles.Size = NumberSequence.new(0.42 * sc, 0)
		sparkles.Lifetime = NumberRange.new(0.8, 1.5)
		sparkles.Speed = NumberRange.new(4, 10)
		sparkles.SpreadAngle = Vector2.new(35, 35)
		sparkles.Rate = 0
		sparkles.EmissionDirection = Enum.NormalId.Top
		sparkles.Parent = emit

		local light = Instance.new("PointLight")
		light.Color = PURPLE
		light.Range = 28
		light.Brightness = 0.8
		light.Shadows = false
		light.Parent = emit

		-- Yüksələn enerji halqaları
		local rings = {}
		for i = 1, 5 do
			local r = Kit.NewPart(fx, {
				Shape = Enum.PartType.Cylinder, Size = V(0.18, 6 * sc, 6 * sc),
				CFrame = origin * CFrame.new(0, -5, 0) * CFrame.Angles(0, 0, math.pi / 2),
				Color = i % 2 == 0 and GOLD or PURPLE, Transparency = 1,
			})
			table.insert(rings, r)
		end

		-- Frieza tema musiqisi: 10.5s partlayış anına sinxron
		score:music("frieza", { sync = os.clock() + T_BURST, fade = 1.2, mult = 0.55 })
		score:loop("wind", { vol = 0.35, fade = 0.6, key = "fWind" })

		local swapped = false
		local shake = 0

		return function(t: number, dt: number)
			if env.once("intro", true) then
				Kit.SetSubtitle(ui, "FRIEZA", "\"Allow me to show you... my further evolution.\"", GOLD_BRIGHT)
				score:sfx("evilLaugh", { vol = 0.65 })
			end
			if env.once("rise", t >= 2.4) then
				flames.Rate = 40
				sparkles.Rate = 25
				score:sfx("powerUp", { vol = 0.85 })
				score:loop("rumble", { vol = 0.4, fade = 0.5, pitch = 0.7, key = "fRumble" })
				Kit.Tween(light, 2.5, { Color = GOLD, Brightness = 2.0 })
			end
			if env.once("open", t >= 5.4) then
				Kit.SetSubtitle(ui, "", "")
				Kit.ShowTitle(ui, "GOLDEN METAMORPHOSIS", GOLD)
				flames.Color = ColorSequence.new(GOLD, WHITE)
				flames.Rate = 85
				sparkles.Rate = 65
				hl.OutlineColor = GOLD
				Kit.Tween(pillar, 2.2, { Size = V(160, 10 * sc, 10 * sc), Transparency = 0.25 }, Enum.EasingStyle.Quad, Enum.EasingDirection.In)
				Kit.Tween(env.light.cc, 1.5, { TintColor = RGB(255, 240, 195), Contrast = 0.24 })
				score:sfx("powerUp", { vol = 1.0, pitch = 1.1 })
				score:sfx("riser", { vol = 0.8, at = 0.3 })
				shake = 0.6
			end
			if env.once("burst", t >= T_BURST) then
				swapped = true
				score:fade("fRumble", 0, 0.3)
				local GameAudio = require(game:GetService("ReplicatedStorage").Shared.GameAudio)
				GameAudio.setMusicVolume(1.15, 0.12)
				score:sfx("transform", { vol = 1.0 })
				score:sfx("cosmicBoom", { vol = 0.95 })
				score:sfx("glass", { vol = 0.9 })
				score:sfx("bass", { vol = 0.9 })

				ui.flash.BackgroundColor3 = GOLD_BRIGHT
				ui.flash.BackgroundTransparency = 0.08
				Kit.Tween(ui.flash, 1.0, { BackgroundTransparency = 1 })
				Kit.Tween(pillar, 0.7, { Size = V(160, 0.2, 0.2), Transparency = 1 })
				Kit.Tween(light, 0.6, { Brightness = 1.6, Color = GOLD })
				Kit.Tween(env.light.cc, 1.0, { TintColor = RGB(255, 246, 224), Contrast = 0.18 })

				if fromRig then Kit.SetVisible(fromRig, false) end
				if toRig then
					Kit.SetVisible(toRig, true)
					hl.Parent = toRig.model
					hl.OutlineColor = GOLD
					hl.OutlineTransparency = 0.15
				end
				flames:Emit(55)
				sparkles:Emit(80)
				flames.Rate = 55
				sparkles.Rate = 45

				local liftPos = origin * CFrame.new(0, 6.5 * sc, 0)
				Kit.Shockwave(fx, liftPos, WHITE, 64 * sc, 0.9, 0.4)
				Kit.Shockwave(fx, liftPos * CFrame.Angles(0.35, 0, 0), GOLD, 52 * sc, 1.1, 0.45)
				Kit.SetSubtitle(ui, "FRIEZA", "\"I chose gold... Behold — Golden Frieza!\"", GOLD_BRIGHT)
				shake = 1.1
			end
			if env.once("card", t >= 14.0) then
				Kit.SetSubtitle(ui, "", "")
				Kit.ShowCard(ui, d, GOLD, score)
			end
			if env.once("outro", t >= M.Duration - 0.8) then
				score:fade("fWind", 0, 0.6)
				Kit.FadeOutro(ui)
			end

			-- Yüksəlmə hündürlüyü
			local lift = 0
			if t < 2.4 then
				lift = 0
			elseif t < T_BURST then
				lift = 6.8 * Kit.Smooth(Kit.Seg(t, 2.4, 6.2))
			else
				lift = 6.8 - 3.6 * Kit.Smooth(Kit.Seg(t, T_BURST, 13.5)) + math.sin(t * 2.4) * 0.22
			end

			-- Poza
			local p
			if not swapped then
				p = Kit.LerpPose(POSE.Regal, POSE.Rise, Kit.Smooth(Kit.Seg(t, 2.4, 4.4)))
				p = Kit.LerpPose(p, POSE.AscendOpen, Kit.Smooth(Kit.Seg(t, 5.2, 7.0)))
				if t > 7.5 then
					Kit.GlowRig(fromRig, Kit.Smooth(Kit.Seg(t, 7.5, T_BURST - 0.15)), GOLD_BRIGHT)
				end
			else
				p = Kit.LerpPose(POSE.AscendOpen, POSE.GoldenHover, Kit.Smooth(Kit.Seg(t, T_BURST + 0.25, T_BURST + 1.8)))
			end
			local cf = origin * CFrame.new(0, lift * sc, 0)
			Kit.PoseRig(swapped and toRig or fromRig, p, cf)
			emit.CFrame = cf * CFrame.new(0, 0.4, 0)

			-- Yüksələn enerji halqaları
			for i, r in ipairs(rings) do
				if t >= 2.6 and t < T_BURST then
					local k = ((t * 1.1 + i * 0.2) % 1)
					local rad = (5.5 + 3.5 * math.sin(k * math.pi)) * sc
					r.Size = V(0.16, rad, rad)
					r.CFrame = origin * CFrame.new(0, k * (lift + 6) * sc, 0) * CFrame.Angles(0, 0, math.pi / 2)
					r.Transparency = 0.2 + 0.8 * math.abs(k - 0.5) * 2
					r.Color = t > 5.4 and GOLD or PURPLE
				else
					r.Transparency = 1
				end
			end

			-- Qızılı şimşəklər
			if t > 5.4 and math.random() < (swapped and 7 or 14) * dt then
				local c = (cf * CFrame.new(0, 3.2 * sc, 0)).Position
				Kit.Bolt(fx, c + V(Kit.Rnd(-1, 1), Kit.Rnd(-1.5, 1.5), Kit.Rnd(-1, 1)) * 1.6,
					c + V(Kit.Rnd(-1, 1), Kit.Rnd(-1.5, 1.5), Kit.Rnd(-1, 1)) * 5.2,
					math.random() < 0.5 and GOLD or PURPLE, 0.11)
			end

			shake = math.max(0, shake - dt * 1.5)

			-- Kamera
			local camPos, camLook, fov = V(0, 4, -12), V(0, 3.8, 0), 50
			if t < 2.4 then
				local k = Kit.Smooth(Kit.Seg(t, 0, 2.4))
				camPos = V(2.4, 4.4, -8.5):Lerp(V(1.0, 4.7, -5.8), k) * sc
				camLook = V(0, 4.6, 0) * sc
				fov = 44
			elseif t < 5.4 then
				-- Ayaqların birləşməsi -> yuxarı qalxışı izləyən aşağı rakurs
				local k = Kit.Smooth(Kit.Seg(t, 2.4, 5.4))
				camPos = V(-2.2, 1.4, -7.5):Lerp(V(-3.2, 2.2 + lift * 0.4, -10.5), k) * sc
				camLook = V(0, 1.2 + lift * 0.85, 0) * sc
				fov = 52
			elseif t < 8.2 then
				-- İkonik qolları açıq, başı arxada kadrı!
				local k = Kit.Smooth(Kit.Seg(t, 5.4, 8.2))
				camPos = V(0, lift - 0.8, -11.5):Lerp(V(4.2, lift + 1.5, -10.0), k) * sc
				camLook = V(0, lift + 3.6, 0) * sc
				fov = 54
			elseif t < T_BURST then
				-- Qızılı sütun ətrafında sürətli spiral
				local k = Kit.Seg(t, 8.2, T_BURST)
				local a = 0.4 + k * math.pi * 1.4
				camPos = V(math.sin(a) * 13, lift + 2.0 + 3.5 * k, -math.cos(a) * 13) * sc
				camLook = V(0, lift + 3.6, 0) * sc
				fov = 58
			elseif t < 14.0 then
				-- Alçaq əzəmətli rakurs: Golden Frieza göydən baxır!
				local k = Kit.Smooth(Kit.Seg(t, T_BURST, 14.0))
				camPos = V(-4.5, lift + 0.5, -13.5):Lerp(V(-2.0, lift + 2.2, -9.0), k) * sc
				camLook = V(0, lift + 3.8, 0) * sc
				fov = 58 - 10 * k
			else
				local k = Kit.Smooth(Kit.Seg(t, 14.0, M.Duration))
				local a = -0.22 + 0.44 * k
				camPos = V(math.sin(a) * 10.5, lift + 2.6, -math.cos(a) * 10.5) * sc
				camLook = V(0, lift + 3.6, 0) * sc
				fov = 48
			end

			local wPos, wLook = (origin * CFrame.new(camPos)).Position, (origin * CFrame.new(camLook)).Position
			local camCF = CFrame.lookAt(wPos, wLook)
			if shake > 0.01 then
				camCF *= CFrame.Angles(Kit.Rnd(-1, 1) * shake * 0.022, Kit.Rnd(-1, 1) * shake * 0.022, 0)
			end
			env.cam.CFrame = camCF
			env.cam.FieldOfView = fov
			env.light.dof.FocusDistance = (wLook - wPos).Magnitude
		end
	end)
end

return M
