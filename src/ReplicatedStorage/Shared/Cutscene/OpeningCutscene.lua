-- ModuleScript: ReplicatedStorage/Shared/Cutscene/OpeningCutscene (yalnız client)
-- "The Prince's Sacrifice" (DBZ Ep. 237 — Majin Vegeta: Final Atonement)
-- Yüksək keyfiyyətli oyun modelləri (AsterDesigns + FighterBuilder), emosional piano/epik xor musiqisi,
-- real qışqırıq/gülüş/partlayış səsləri, AOS animasiya, Majin Vegeta-nın ikonik pozaları və tam Final Explosion!
--
--   0.0 -  5.8s  Qürub krateri: yaralı Majin Vegeta diz üstə, qarşıda Majin Buu gülür (MusicTension)
--   5.8 - 12.8s  Trunks enir (MusicPiano — kədərli piano!) -> İlk və son emosional qucaqlama -> Boyun zərbəsi (Chop)
--  12.8 - 17.0s  Piccolo enir, Trunks-ı QOLUNDA (sinəsində) götürüb üfüqi uçuşla səmaya qalxır
--  17.0 - 22.8s  Vegeta tək qalxır, soyuq sükutda son vida ("Bulma... Trunks... And even you, Kakarot... Goodbye.")
--  22.8 - 30.8s  İkonik Majin Pride pozası -> Çatlar, qalxan qayalar, mavi/qızılı ildırımlar -> İkonik Çarmıx (Final Explosion) pozası -> Buu qorxur -> 0.8s sükut
--  30.8 - 34.2s  TAM FINAL EXPLOSION: Buu ağarıb parçalanaraq yox olur, 420+ stud nəhəng qübbə + səma sütunu bütün ekranı udur!
--  34.2 - 37.0s  Səssiz kül krateri (hər ikisi tamamilə yox olub, yağan kül)
--  37.0 - 40.5s  "KI FIGHTER FARM" loqo ekranı -> oyuna yumşaq keçid
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local TweenService = game:GetService("TweenService")
local Lighting = game:GetService("Lighting")
local StarterGui = game:GetService("StarterGui")
local SoundService = game:GetService("SoundService")
local CollectionService = game:GetService("CollectionService")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local GameConfig = require(Shared:WaitForChild("GameConfig"))
local Config = require(Shared:WaitForChild("OpeningCutsceneConfig"))
local FighterBuilder = require(Shared:WaitForChild("FighterBuilder"))
local Rig = require(Shared:WaitForChild("FighterRig"))
local GameAudio = require(Shared:WaitForChild("GameAudio"))

-- Oyunun real heykəltəraşlıq (AsterDesigns) + FighterLookPatch mesh modellərini client-də aktivləşdir!
pcall(function()
	local lp = ReplicatedStorage:FindFirstChild("FighterLookPatch")
	if lp and lp:IsA("ModuleScript") then require(lp).Install() end
end)
pcall(function()
	local fbFolder = Shared:FindFirstChild("FighterBuilder")
	local ad = fbFolder and fbFolder:FindFirstChild("AsterDesigns")
	if ad and ad:IsA("ModuleScript") then
		require(ad).install(FighterBuilder, Rig, GameConfig)
	end
end)

local OpeningCutscene = {}
OpeningCutscene.Playing = false

local V = Vector3.new
local RGB = Color3.fromRGB
local WHITE = Color3.new(1, 1, 1)
local BLACK = Color3.new(0, 0, 0)
local GOLD = RGB(255, 215, 72)
local GOLD_W = RGB(255, 246, 195)
local CYAN_ARC = RGB(55, 245, 255)
local CRIMSON_ARC = RGB(255, 58, 32)
local BLUE_BOLT = RGB(95, 225, 255)
local MAJIN_PINK = RGB(255, 110, 195)
local FONT = Enum.Font.FredokaOne

local ORIGIN = CFrame.new(0, 2600, 0)
local VEG_POS = V(0, 0, 10)
local BUU_POS = V(0, 0, -24)

local T_CHARGE = 22.8
local T_OPEN = 26.2
local T_SILENCE = 30.0
local T_BLAST = 30.8
local T_AFTER = 34.4
local T_LOGO = 37.2
local T_END = 40.5

-- Riyazi köməkçilər & Anticipation-Overshoot-Settle (AOS) ---------------------
local function clamp01(x: number): number return math.clamp(x, 0, 1) end
local function seg(t: number, a: number, b: number): number return clamp01((t - a) / (b - a)) end
local function smooth(x: number): number x = clamp01(x) return x * x * (3 - 2 * x) end
local function outCubic(x: number): number x = clamp01(x) return 1 - (1 - x) ^ 3 end
local function rnd(a: number, b: number): number return a + math.random() * (b - a) end
local function aos(x: number, amt: number?): number
	local a = amt or 1
	if x <= 0 then return 0 elseif x >= 1 then return 1 end
	if x < 0.14 then return -0.06 * a * math.sin(math.pi * x / 0.14) end
	if x < 0.58 then return smooth((x - 0.14) / 0.44) * (1 + 0.08 * a) end
	local s = (x - 0.58) / 0.42
	return 1 + 0.08 * a * math.exp(-5.2 * s) * math.cos(3 * math.pi * s)
end
local function tween(o: Instance, dur: number, goal, style, dir)
	local tw = TweenService:Create(o, TweenInfo.new(dur, style or Enum.EasingStyle.Quad, dir or Enum.EasingDirection.Out), goal)
	tw:Play()
	return tw
end

-- Xüsusi audio pleyeri (OpeningCutsceneConfig-in əsl piano/xor/qışqırıq səsləri!)
local function newAudioRig()
	local folder = Instance.new("Folder")
	folder.Name = "KFF_IntroAudio"
	folder.Parent = SoundService
	local active = {}
	local musicNode: AudioPlayer? = nil

	local function wire(p: AudioPlayer, busName: string)
		local w = Instance.new("Wire")
		w.SourceInstance = p
		w.TargetInstance = GameAudio.fader(busName)
		w.Parent = p
	end

	local rig = {}
	function rig:playMusic(entry, fade: number?, mult: number?)
		if not entry or not entry.id or entry.id == 0 then return end
		if musicNode then
			local old = musicNode
			tween(old, fade or 0.8, { Volume = 0 })
			task.delay((fade or 0.8) + 0.1, function() if old.Parent then old:Destroy() end end)
		end
		local p = Instance.new("AudioPlayer")
		p.Asset = "rbxassetid://" .. entry.id
		p.Looping = true
		p.Volume = 0
		p.Parent = folder
		wire(p, "Music")
		musicNode = p
		table.insert(active, p)
		task.spawn(function()
			local t0 = os.clock()
			while not p.IsReady and os.clock() - t0 < 5 and p.Parent do task.wait(0.05) end
			if not p.Parent or musicNode ~= p then return end
			p.TimePosition = entry.start or 0
			p:Play()
			tween(p, fade or 1.0, { Volume = (entry.volume or 0.5) * (mult or 1) })
		end)
	end
	function rig:setMusicVol(vol: number, dur: number?)
		if musicNode and musicNode.Parent then
			tween(musicNode, dur or 0.3, { Volume = vol })
		end
	end
	function rig:playSfx(entry, mult: number?)
		if not entry then return end
		local layers = entry.layers or (entry.id and { entry }) or {}
		for _, L in ipairs(layers) do
			if L.id and L.id > 0 then
				task.delay(L.delay or 0, function()
					if not folder.Parent then return end
					local p = Instance.new("AudioPlayer")
					p.Asset = "rbxassetid://" .. L.id
					p.PlaybackSpeed = L.speed or 1
					p.Volume = (L.volume or 0.7) * (mult or 1)
					p.Parent = folder
					wire(p, "SFX")
					table.insert(active, p)
					task.spawn(function()
						local t0 = os.clock()
						while not p.IsReady and os.clock() - t0 < 3 and p.Parent do task.wait(0.03) end
						if not p.Parent then return end
						p.TimePosition = L.start or 0
						p:Play()
						local dur = L.length or 4.5
						task.delay(dur, function() if p.Parent then p:Destroy() end end)
					end)
				end)
			end
		end
	end
	function rig:destroy()
		musicNode = nil
		for _, p in ipairs(active) do if p.Parent then p:Destroy() end end
		if folder.Parent then folder:Destroy() end
	end
	return rig
end

-- FighterRig v2 Pozaları (Yüksək keyfiyyətli anime pozaları) ------------------
local J = Rig.Joints
local function makePose(t: { [string]: Vector3 })
	local p = Rig.RestPose()
	for k, v in pairs(t) do p[k] = v end
	return p
end
local function lerpPose(a, b, k: number)
	local out = {}
	for _, f in ipairs(Rig.Fields) do out[f] = a[f]:Lerp(b[f], k) end
	return out
end

local P = {
	-- Yaralı Vegeta diz üstə, nəfəs alır
	Kneel = makePose({
		pel = V(0, -1.22, 0), pelR = V(0, 0, 0),
		chest = V(-0.34, 0, 0), head = V(-0.3, 0, 0),
		uaR = V(0.55, 0, 0.22), laR = V(0.75, 0, -0.25),
		uaL = V(0.72, 0, -0.15), laL = V(0.62, 0, 0.2),
		fR = J.FootR + V(0.12, -0.22, 1.32), fL = J.FootL + V(-0.12, 0, -0.85),
		frR = V(0.85, 0, 0), frL = V(0, 0.1, 0),
	}),
	-- Başını qaldırıb Trunks-a baxır (yumşalma)
	KneelLookUp = makePose({
		pel = V(0, -1.16, 0), pelR = V(0, 0, 0),
		chest = V(-0.16, 0, 0), head = V(0.18, 0, 0),
		uaR = V(0.45, 0, 0.2), laR = V(0.6, 0, -0.15),
		uaL = V(0.55, 0, -0.18), laL = V(0.6, 0, 0.15),
		fR = J.FootR + V(0.12, -0.22, 1.32), fL = J.FootL + V(-0.12, 0, -0.85),
		frR = V(0.85, 0, 0), frL = V(0, 0.1, 0),
	}),
	-- İlk və son qucaqlama (Embrace — qollar kənardan sarılır, gövdəyə GİRMİR!)
	Embrace = makePose({
		pel = V(0, -1.08, -0.10), pelR = V(0, 0, 0),
		chest = V(-0.10, 0, 0), head = V(-0.22, 0.14, 0.06),
		uaR = V(1.02, 0.28, 0.56), laR = V(0.76, 0, -0.44),
		uaL = V(1.02, -0.28, -0.56), laL = V(0.76, 0, 0.44),
		fR = J.FootR + V(0.12, -0.22, 1.32), fL = J.FootL + V(-0.12, 0, -0.85),
		frR = V(0.85, 0, 0), frL = V(0, 0.1, 0),
	}),
	-- Boyun zərbəsi hazırlıq -> vuruş (təmiz məsafə, qol kəsişməsi yoxdur!)
	ChopWind = makePose({
		pel = V(0, -1.06, 0.05), pelR = V(0, -0.22, 0),
		chest = V(0.06, -0.26, 0), head = V(0.04, 0.18, 0),
		uaR = V(1.42, 0.56, 0.72), laR = V(0.45, 0, -0.12),
		uaL = V(0.76, -0.18, -0.34), laL = V(0.68, 0, 0.24),
		fR = J.FootR + V(0.12, -0.22, 1.32), fL = J.FootL + V(-0.12, 0, -0.85),
		frR = V(0.85, 0, 0), frL = V(0, 0.1, 0),
	}),
	ChopHit = makePose({
		pel = V(0, -1.06, -0.06), pelR = V(0, 0.16, 0),
		chest = V(-0.08, 0.24, 0), head = V(-0.06, -0.12, 0),
		uaR = V(1.18, -0.18, 0.14), laR = V(0.55, 0, 0.18),
		uaL = V(0.76, -0.18, -0.34), laL = V(0.68, 0, 0.24),
		fR = J.FootR + V(0.12, -0.22, 1.32), fL = J.FootL + V(-0.12, 0, -0.85),
		frR = V(0.85, 0, 0), frL = V(0, 0.1, 0),
	}),
	-- İKONİK LEGENDS POZASI #1: Sağ yumruq önə sıxılı, sol qol yanda, baş aşağıdan sərt baxış!
	MajinPride = makePose({
		pel = V(0, -0.12, 0), pelR = V(0, -0.28, 0),
		chest = V(0.05, 0.22, 0), head = V(-0.22, 0.10, 0),
		uaR = V(0.54, 0.10, 0.30), laR = V(0.92, 0, -0.18),
		uaL = V(-0.12, 0, -0.34), laL = V(0.32, 0, 0.12),
		fR = J.FootR + V(0.38, 0, 0.26), fL = J.FootL + V(-0.34, 0, -0.22),
		frR = V(0, -0.34, 0), frL = V(0, 0.24, 0),
	}),
	-- Enerji yığımı: yumruqlar döşə/yanlara sıxılır (Coil!)
	ChargeCoil = makePose({
		pel = V(0, -0.52, 0), pelR = V(0, 0, 0),
		chest = V(-0.22, 0, 0), head = V(-0.2, 0, 0),
		uaR = V(0.45, 0, 0.58), laR = V(1.15, 0, -0.38),
		uaL = V(0.45, 0, -0.58), laL = V(1.15, 0, 0.38),
		fR = J.FootR + V(0.56, 0, 0.16), fL = J.FootL + V(-0.56, 0, 0.16),
		frR = V(0, -0.34, 0), frL = V(0, 0.34, 0),
	}),
	-- İKONİK POZA #2: FINAL EXPLOSION ÇARMIX POZASI (qollar tam yana açıq, sinə önə, baş tam arxaya göyə!)
	FinalOpen = makePose({
		pel = V(0, -0.28, 0), pelR = V(0.12, 0, 0),
		chest = V(0.46, 0, 0), head = V(0.62, 0, 0),
		uaR = V(-0.12, 0, 1.48), laR = V(0.14, 0, -0.05),
		uaL = V(-0.12, 0, -1.48), laL = V(0.14, 0, 0.05),
		fR = J.FootR + V(0.62, 0, 0.18), fL = J.FootL + V(-0.62, 0, 0.18),
		frR = V(0, -0.36, 0), frL = V(0, 0.36, 0),
	}),
	-- Trunks pozaları
	TrunksRush = makePose({
		pel = V(0, -0.25, 0), pelR = V(0, 0, 0),
		chest = V(-0.22, 0, 0), head = V(0.16, 0, 0),
		uaR = V(0.75, 0, 0.2), laR = V(0.55, 0, -0.1),
		uaL = V(0.75, 0, -0.2), laL = V(0.55, 0, 0.1),
		fR = J.FootR + V(0.2, 0, 0.35), fL = J.FootL + V(-0.2, 0, -0.35),
		frR = V(0, -0.2, 0), frL = V(0, 0.2, 0),
	}),
	TrunksHugged = makePose({
		pel = V(0, -0.12, 0), pelR = V(0, 0, 0),
		chest = V(-0.06, 0, 0), head = V(0.08, -0.08, 0),
		uaR = V(0.72, 0.18, 0.26), laR = V(0.68, 0, -0.18),
		uaL = V(0.72, -0.18, -0.26), laL = V(0.68, 0, 0.18),
		fR = J.FootR + V(0.16, 0, 0.1), fL = J.FootL + V(-0.16, 0, -0.1),
		frR = V(0, -0.15, 0), frL = V(0, 0.15, 0),
	}),
	TrunksSleep = makePose({
		pel = V(0, -0.15, 0), pelR = V(0, 0, 0),
		chest = V(-0.18, 0, 0.08), head = V(-0.35, 0.12, 0.15),
		uaR = V(0.15, 0, 0.18), laR = V(0.4, 0, -0.1),
		uaL = V(0.15, 0, -0.18), laL = V(0.4, 0, 0.1),
		fR = J.FootR + V(0.12, 0.15, 0.1), fL = J.FootL + V(-0.12, 0.15, -0.1),
		frR = V(-0.3, 0, 0), frL = V(-0.3, 0, 0),
	}),
	-- Piccolo: qollar irəli açıq beşik kimi (kəsişməsiz!) + havada sinəsində daşıyaraq uçuş!
	PiccoloHold = makePose({
		pel = V(0, -0.18, 0), pelR = V(0, 0, 0),
		chest = V(0.06, 0, 0), head = V(-0.10, 0.08, 0),
		uaR = V(1.12, 0.10, 0.36), laR = V(0.95, 0, -0.24),
		uaL = V(1.12, -0.10, -0.36), laL = V(0.95, 0, 0.24),
		fR = J.FootR + V(0.28, 0, 0.2), fL = J.FootL + V(-0.28, 0, -0.2),
		frR = V(0, -0.2, 0), frL = V(0, 0.2, 0),
	}),
	PiccoloFlyCarry = makePose({
		pel = V(0, 0, 0), pelR = V(-0.22, 0, 0),
		chest = V(0.10, 0, 0), head = V(0.22, 0, 0),
		uaR = V(1.16, 0.10, 0.36), laR = V(0.98, 0, -0.24),
		uaL = V(1.16, -0.10, -0.36), laL = V(0.98, 0, 0.24),
		fR = V(0.32, 0.25, 0.45), fL = V(-0.32, 0.55, 0.15),
		frR = V(-0.85, 0, 0), frL = V(-0.85, 0, 0),
	}),
	-- Majin Buu: istehzalı gülüş -> dəhşətli qorxu
	BuuLaugh = makePose({
		pel = V(0, -0.16, 0), pelR = V(0, 0, 0),
		chest = V(0.24, 0, 0), head = V(0.34, 0, 0),
		uaR = V(0.2, 0, 0.88), laR = V(0.95, 0, -0.3),
		uaL = V(0.2, 0, -0.88), laL = V(0.95, 0, 0.3),
		fR = J.FootR + V(0.36, 0, 0.15), fL = J.FootL + V(-0.36, 0, -0.15),
		frR = V(0, -0.25, 0), frL = V(0, 0.25, 0),
	}),
	BuuFear = makePose({
		pel = V(0, -0.35, 0.38), pelR = V(0.16, 0, 0),
		chest = V(0.26, 0, 0), head = V(0.22, 0, 0),
		uaR = V(1.42, -0.22, 0.52), laR = V(0.98, 0, -0.35),
		uaL = V(1.42, 0.22, -0.52), laL = V(0.98, 0, 0.35),
		fR = J.FootR + V(0.42, 0, -0.25), fL = J.FootL + V(-0.42, 0, 0.25),
		frR = V(0, -0.2, 0), frL = V(0, 0.2, 0),
	}),
}

-- Hissə & təmiz AsterDesigns fighter qurucusu ---------------------------------
local function newPart(parent: Instance, props): BasePart
	local p = Instance.new(props.ClassName or "Part") :: BasePart
	props.ClassName = nil
	p.Anchored = true
	p.CanCollide = false
	p.CanQuery = false
	p.CanTouch = false
	p.CastShadow = false
	p.TopSurface = Enum.SurfaceType.Smooth
	p.BottomSurface = Enum.SurfaceType.Smooth
	p.Material = Enum.Material.Neon
	for k, v in pairs(props) do (p :: any)[k] = v end
	p.Parent = parent
	return p
end

local STRIP = { RarityRing = true, RarityGlow = true, Aura = true, AuraBall = true, AuraSphere = true, GodRing = true, GodRingOrb = true }
local function buildModel(parent: Instance, id: string, cf: CFrame, scale: number?, evoArg: any?)
	local ok, m = pcall(FighterBuilder.Build, id, 60, cf, "Normal", nil, nil, nil, nil, nil, evoArg)
	if not ok or not m then return nil end
	CollectionService:RemoveTag(m, "KFF_Fighter")
	for _, x in ipairs(m:GetDescendants()) do
		if x:IsA("BillboardGui") or x:IsA("Script") or x:IsA("LocalScript")
			or x:IsA("ParticleEmitter") or x:IsA("PointLight") or x:IsA("Highlight") then
			x:Destroy()
		elseif x:IsA("BasePart") then
			if x.Material == Enum.Material.ForceField or STRIP[x.Name] or x.Name:sub(1, 7) == "GodRing" then
				x:Destroy()
			end
		end
	end
	if scale and scale ~= 1 then m:ScaleTo(m:GetScale() * scale) end
	m.Parent = parent
	local rig = { model = m, cap = Rig.Capture(m), extras = {}, looks = {} }
	local base = m:GetPivot()
	local known = rig.cap and rig.cap.known or {}
	for _, p in ipairs(m:GetDescendants()) do
		if p:IsA("BasePart") then
			if not known[p] then
				table.insert(rig.extras, { part = p, rel = base:ToObjectSpace(p.CFrame) })
			end
			if p.Transparency < 1 then
				table.insert(rig.looks, { part = p, color = p.Color, mat = p.Material, tr = p.Transparency })
			end
		end
	end
	return rig
end

local function poseRig(rig, pose, rootCF: CFrame)
	if not rig then return end
	local parts, cfs = {}, {}
	if rig.cap then
		rig.cap.base = rootCF
		local frames = Rig.Frames(rig.cap, Rig.Solve(pose))
		for i, p in ipairs(rig.cap.parts) do
			parts[#parts + 1] = p
			cfs[#cfs + 1] = frames[i]
		end
	end
	for _, e in ipairs(rig.extras) do
		parts[#parts + 1] = e.part
		cfs[#cfs + 1] = rootCF * e.rel
	end
	if #parts > 0 then workspace:BulkMoveTo(parts, cfs, Enum.BulkMoveMode.FireCFrameChanged) end
end

local function setVisible(rig, vis: boolean)
	if not rig then return end
	for _, l in ipairs(rig.looks) do l.part.Transparency = vis and l.tr or 1 end
end

local function flashWhite(rig, amt: number, col: Color3?)
	if not rig then return end
	local c = col or WHITE
	for _, l in ipairs(rig.looks) do
		l.part.Color = l.color:Lerp(c, amt)
		l.part.Material = amt > 0.55 and Enum.Material.Neon or l.mat
	end
end

-- Majin Buu-nun partlayışda parçalanıb yox olması!
local function disintegrateRig(parent: Instance, rig, color: Color3)
	if not rig then return end
	for _, l in ipairs(rig.looks) do
		local src = l.part
		if src.Transparency < 0.9 and math.random() < 0.65 then
			local shard = newPart(parent, {
				Size = src.Size * 0.75,
				CFrame = src.CFrame,
				Color = math.random() < 0.5 and WHITE or color,
				Transparency = 0.1,
			})
			local dir = V(rnd(-1, 1), rnd(0.2, 1.4), rnd(-1, 1)).Unit * rnd(18, 46)
			tween(shard, rnd(0.6, 1.1), { CFrame = shard.CFrame + dir, Size = V(0.1, 0.1, 0.1), Transparency = 1 })
			task.delay(1.2, function() if shard.Parent then shard:Destroy() end end)
		end
	end
	setVisible(rig, false)
end

local function bolt(parent: Instance, a: Vector3, b: Vector3, color: Color3, w: number, life: number?)
	local pts = { a }
	for i = 1, 4 do
		table.insert(pts, a:Lerp(b, i / 5) + V(rnd(-1, 1), rnd(-1, 1), rnd(-1, 1)) * 0.85)
	end
	table.insert(pts, b)
	local d = life or rnd(0.06, 0.13)
	for i = 1, #pts - 1 do
		local p0, p1 = pts[i], pts[i + 1]
		local s = newPart(parent, {
			Size = V(w, w, math.max((p1 - p0).Magnitude, 0.1)),
			CFrame = CFrame.lookAt((p0 + p1) / 2, p1),
			Color = color,
		})
		task.delay(d, function() if s.Parent then s:Destroy() end end)
	end
end

local function shockwave(parent: Instance, cf: CFrame, color: Color3, rEnd: number, dur: number, th: number?)
	local w = newPart(parent, {
		Shape = Enum.PartType.Cylinder, Size = V(th or 0.5, 4, 4),
		CFrame = cf * CFrame.Angles(0, 0, math.pi / 2), Color = color, Transparency = 0.06,
	})
	tween(w, dur, { Size = V(th or 0.5, rEnd, rEnd), Transparency = 1 })
	task.delay(dur + 0.1, function() if w.Parent then w:Destroy() end end)
end

-- Real DBZ Qaya Kanyonu & Döyüş Meydanı (çoxqatlı qayalar, dağ zirvələri, krater, duman & köz!)
local function buildWasteland(parent: Instance)
	local st = Instance.new("Folder")
	st.Name = "SacrificeWasteland"
	st.Parent = parent

	-- 1. Geniş kanyon döşəməsi (Rock + Slate qatları)
	newPart(st, {
		Shape = Enum.PartType.Cylinder, Size = V(10, 460, 460),
		CFrame = ORIGIN * CFrame.new(0, -5, 0) * CFrame.Angles(0, 0, math.pi / 2),
		Color = RGB(104, 76, 66), Material = Enum.Material.Rock, CastShadow = true,
	})
	-- Daxili döyüş meydanı lövhəsi
	newPart(st, {
		Shape = Enum.PartType.Cylinder, Size = V(0.5, 130, 130),
		CFrame = ORIGIN * CFrame.new(0, -0.2, 0) * CFrame.Angles(0, 0, math.pi / 2),
		Color = RGB(122, 92, 78), Material = Enum.Material.Sandstone,
	})
	-- Partlayış sonrası dərin yanmış krater (aftermath-da görünür)
	local scorch = newPart(st, {
		Shape = Enum.PartType.Cylinder, Size = V(0.35, 136, 136),
		CFrame = ORIGIN * CFrame.new(VEG_POS.X, 0.08, VEG_POS.Z) * CFrame.Angles(0, 0, math.pi / 2),
		Color = RGB(28, 24, 28), Material = Enum.Material.Basalt, Transparency = 1,
	})

	local rng = Random.new(237)

	-- 2. Mərkəzi krater kənarı (sınmış, çölə əyilmiş qaya lövhələri — döyüş izi!)
	for i = 1, 22 do
		local a = (i / 22) * math.pi * 2 + rng:NextNumber(-0.08, 0.08)
		local r = rng:NextNumber(21, 30)
		local w = rng:NextNumber(4.5, 8.5)
		local d = rng:NextNumber(3.5, 6.5)
		newPart(st, {
			Size = V(w, rng:NextNumber(1.1, 2.4), d),
			CFrame = ORIGIN * CFrame.new(math.cos(a) * r, rng:NextNumber(0.1, 0.7), math.sin(a) * r)
				* CFrame.Angles(rng:NextNumber(-0.22, 0.22), -a + math.pi / 2, rng:NextNumber(0.18, 0.42)),
			Color = i % 2 == 0 and RGB(106, 78, 68) or RGB(90, 66, 60),
			Material = Enum.Material.Slate, CastShadow = true,
		})
	end

	-- 3. Buu-nun dayandığı qaya çıxıntısı (təbii daş pillə)
	newPart(st, {
		Size = V(13, 2.2, 11),
		CFrame = ORIGIN * CFrame.new(BUU_POS.X, -0.8, BUU_POS.Z) * CFrame.Angles(0.05, 0.25, -0.04),
		Color = RGB(84, 62, 58), Material = Enum.Material.Basalt, CastShadow = true,
	})

	-- 4. Orta zolaqda təbii dağınıq qayalar & dağılmış sütunlar (yaxın kadr dərinliyi!)
	for i = 1, 26 do
		local a = (i / 26) * math.pi * 2 + rng:NextNumber(-0.15, 0.15)
		-- Kamera xəttini (Veg↔Buu dəhlizini) boş saxla
		local r = rng:NextNumber(28, 56)
		local px, pz = math.cos(a) * r, math.sin(a) * r
		if math.abs(px) > 10 or pz > 20 or pz < -36 then
			local bw = rng:NextNumber(3.5, 9.5)
			local bh = rng:NextNumber(2.5, 11)
			newPart(st, {
				Size = V(bw, bh, bw * rng:NextNumber(0.7, 1.3)),
				CFrame = ORIGIN * CFrame.new(px, bh * 0.36, pz)
					* CFrame.Angles(rng:NextNumber(-0.25, 0.25), rng:NextNumber(0, 6.28), rng:NextNumber(-0.25, 0.25)),
				Color = i % 3 == 0 and RGB(96, 70, 62) or RGB(114, 82, 70),
				Material = i % 2 == 0 and Enum.Material.Rock or Enum.Material.Slate, CastShadow = true,
			})
		end
	end

	-- 5. Kanyon Divarları & Çoxqatlı DBZ Qaya Qalaları (Mesas / Cliffs, r = 64..108, h = 26..72!)
	for i = 1, 28 do
		local a = (i / 28) * math.pi * 2 + rng:NextNumber(-0.09, 0.09)
		local r = rng:NextNumber(64, 108)
		local h = rng:NextNumber(26, 72)
		local w = rng:NextNumber(14, 28)
		local d = rng:NextNumber(12, 22)
		local baseCF = ORIGIN * CFrame.new(math.cos(a) * r, 0, math.sin(a) * r) * CFrame.Angles(0, -a + math.pi / 2 + rng:NextNumber(-0.3, 0.3), 0)
		-- Alt qat (geniş tünd bazalt)
		newPart(st, {
			Size = V(w * 1.18, h * 0.42, d * 1.15),
			CFrame = baseCF * CFrame.new(0, h * 0.18, 0) * CFrame.Angles(rng:NextNumber(-0.08, 0.08), 0, rng:NextNumber(-0.08, 0.08)),
			Color = RGB(74, 54, 52), Material = Enum.Material.Basalt, CastShadow = true,
		})
		-- Orta qat (qırmızımtıl-qəhvəyi qaya)
		newPart(st, {
			Size = V(w * 0.88, h * 0.46, d * 0.86),
			CFrame = baseCF * CFrame.new(rng:NextNumber(-2, 2), h * 0.52, rng:NextNumber(-2, 2)) * CFrame.Angles(rng:NextNumber(-0.1, 0.1), 0.18, rng:NextNumber(-0.1, 0.1)),
			Color = RGB(102, 72, 64), Material = Enum.Material.Rock, CastShadow = true,
		})
		-- Üst zirvə (iti qaya ucu / mesa papağı)
		newPart(st, {
			ClassName = "WedgePart",
			Size = V(w * 0.65, h * 0.36, d * 0.72),
			CFrame = baseCF * CFrame.new(0, h * 0.86, 0) * CFrame.Angles(0, rng:NextNumber(0, 6.28), 0),
			Color = RGB(122, 86, 74), Material = Enum.Material.Sandstone, CastShadow = true,
		})
	end

	-- 6. Uzaq Üfüq Dağ Zirvələri (r = 140..195, h = 85..155 — heç bir kadrda boş üfüq yoxdur!)
	for i = 1, 20 do
		local a = (i / 20) * math.pi * 2 + rng:NextNumber(-0.1, 0.1)
		local r = rng:NextNumber(140, 195)
		local h = rng:NextNumber(85, 155)
		local w = rng:NextNumber(34, 58)
		newPart(st, {
			ClassName = "WedgePart",
			Size = V(w, h, w * 0.9),
			CFrame = ORIGIN * CFrame.new(math.cos(a) * r, h * 0.42, math.sin(a) * r)
				* CFrame.Angles(0, -a + rng:NextNumber(-0.5, 0.5), 0),
			Color = RGB(64, 46, 56), Material = Enum.Material.Basalt,
		})
	end

	-- 7. Döyüş meydanında yavaş qalxan toz dumanı və isti köz zərrəcikləri
	local dustBox = newPart(st, { Size = V(85, 1, 85), CFrame = ORIGIN * CFrame.new(0, 1.5, 0), Transparency = 1 })
	local dust = Instance.new("ParticleEmitter")
	dust.Texture = "rbxasset://textures/particles/smoke_main.dds"
	dust.Color = ColorSequence.new(RGB(145, 102, 88), RGB(92, 64, 66))
	dust.Size = NumberSequence.new({ NumberSequenceKeypoint.new(0, 6), NumberSequenceKeypoint.new(1, 14) })
	dust.Transparency = NumberSequence.new({ NumberSequenceKeypoint.new(0, 1), NumberSequenceKeypoint.new(0.4, 0.86), NumberSequenceKeypoint.new(1, 1) })
	dust.Lifetime = NumberRange.new(5, 8)
	dust.Speed = NumberRange.new(1.2, 3.2)
	dust.Rate = 10
	dust.EmissionDirection = Enum.NormalId.Top
	dust.Parent = dustBox

	return st, scorch
end

-- Legends üslublu enerji qövsü / şimşək lenti (Cyan + Crimson!)
local function energyArc(parent: Instance, center: Vector3, radius: number, color: Color3, life: number)
	local a0 = rnd(0, math.pi * 2)
	local tiltX, tiltZ = rnd(-0.85, 0.85), rnd(-0.85, 0.85)
	local yOff = rnd(0.5, 7.5)
	local arcCF = CFrame.new(center + V(0, yOff, 0)) * CFrame.Angles(tiltX, a0, tiltZ)
	local segs = 5
	local sweep = rnd(0.9, 1.65)
	for i = 0, segs - 1 do
		local t0, t1 = (i / segs) * sweep, ((i + 1) / segs) * sweep
		local p0 = (arcCF * CFrame.new(math.cos(t0) * radius, (i - segs * 0.5) * 0.45, math.sin(t0) * radius)).Position
		local p1 = (arcCF * CFrame.new(math.cos(t1) * radius, (i + 1 - segs * 0.5) * 0.45, math.sin(t1) * radius)).Position
		local thick = (1 - math.abs((i + 0.5) / segs - 0.5) * 1.5) * 0.42 + 0.12
		local part = newPart(parent, {
			Size = V(thick, thick * 0.55, math.max((p1 - p0).Magnitude + 0.25, 0.2)),
			CFrame = CFrame.lookAt((p0 + p1) * 0.5, p1),
			Color = color,
			Transparency = 0.08,
		})
		tween(part, life, { Transparency = 1, Size = V(0.05, 0.05, part.Size.Z * 1.15) })
		task.delay(life + 0.05, function() if part.Parent then part:Destroy() end end)
	end
end

-- Qızılı xatirə silueti (Legends şəklindəki arxadakı qucaqlama xatirəsi!)
local function setMemoryAlpha(rig, alpha: number)
	if not rig then return end
	local vis = alpha > 0.02
	for _, l in ipairs(rig.looks) do
		l.part.Color = l.color:Lerp(RGB(255, 224, 118), 0.72)
		l.part.Material = Enum.Material.Neon
		l.part.Transparency = vis and (1 - alpha * 0.52) or 1
	end
end

-- İşıq & Atmosfer -------------------------------------------------------------
local LIGHT_KEYS = {
	"ClockTime", "Brightness", "ExposureCompensation", "OutdoorAmbient", "Ambient",
	"ColorShift_Top", "ColorShift_Bottom", "EnvironmentDiffuseScale", "EnvironmentSpecularScale",
	"FogColor", "FogStart", "FogEnd",
}
local ATM_KEYS = { "Density", "Offset", "Color", "Decay", "Glare", "Haze" }

local function setupLighting()
	local saved = { light = {}, disabled = {}, oldSkies = {}, atmSaved = nil, ownAtm = false }
	for _, k in ipairs(LIGHT_KEYS) do
		local ok, v = pcall(function() return (Lighting :: any)[k] end)
		if ok then saved.light[k] = v end
	end
	for _, e in ipairs(Lighting:GetChildren()) do
		if (e:IsA("ColorCorrectionEffect") or e:IsA("BloomEffect") or e:IsA("SunRaysEffect") or e:IsA("DepthOfFieldEffect")) and e.Enabled then
			e.Enabled = false
			table.insert(saved.disabled, e)
		elseif e:IsA("Sky") then
			e.Parent = nil
			table.insert(saved.oldSkies, e)
		end
	end
	local atm = Lighting:FindFirstChildOfClass("Atmosphere")
	if atm then
		saved.atmSaved = {}
		for _, k in ipairs(ATM_KEYS) do saved.atmSaved[k] = (atm :: any)[k] end
	else
		atm = Instance.new("Atmosphere")
		atm.Name = "KFF_IntroAtm"
		atm.Parent = Lighting
		saved.ownAtm = true
	end
	saved.atm = atm

	-- İsti apokaliptik qürub (səma da, üzlər də aydın və dramatik!)
	Lighting.ClockTime = 17.35
	Lighting.Brightness = 2.2
	Lighting.ExposureCompensation = 0.14
	Lighting.OutdoorAmbient = RGB(114, 78, 86)
	Lighting.Ambient = RGB(68, 46, 56)
	Lighting.ColorShift_Top = RGB(255, 152, 115)
	Lighting.ColorShift_Bottom = RGB(105, 52, 78)
	Lighting.EnvironmentDiffuseScale = 0.55
	Lighting.EnvironmentSpecularScale = 0.7
	Lighting.FogColor = RGB(126, 66, 76)
	Lighting.FogStart = 45
	Lighting.FogEnd = 360

	atm.Density = 0.36
	atm.Offset = 0.14
	atm.Color = RGB(214, 118, 108)
	atm.Decay = RGB(96, 44, 72)
	atm.Glare = 0.55
	atm.Haze = 2.4

	local cc = Instance.new("ColorCorrectionEffect")
	cc.Name = "KFF_IntroCC"
	cc.Brightness = -0.01
	cc.Contrast = 0.2
	cc.Saturation = 0.06
	cc.TintColor = RGB(255, 232, 218)
	cc.Parent = Lighting

	local bloom = Instance.new("BloomEffect")
	bloom.Name = "KFF_IntroBloom"
	bloom.Intensity = 0.55
	bloom.Size = 24
	bloom.Threshold = 1.78
	bloom.Parent = Lighting

	local dof = Instance.new("DepthOfFieldEffect")
	dof.Name = "KFF_IntroDOF"
	dof.FarIntensity = 0.35
	dof.NearIntensity = 0.05
	dof.FocusDistance = 16
	dof.InFocusRadius = 12
	dof.Parent = Lighting

	saved.cc, saved.bloom, saved.dof = cc, bloom, dof
	return saved
end

local function restoreLighting(saved)
	if not saved then return end
	for _, s in ipairs(saved.oldSkies or {}) do s.Parent = Lighting end
	if saved.cc then saved.cc:Destroy() end
	if saved.bloom then saved.bloom:Destroy() end
	if saved.dof then saved.dof:Destroy() end
	if saved.ownAtm and saved.atm then
		saved.atm:Destroy()
	elseif saved.atm and saved.atmSaved then
		for k, v in pairs(saved.atmSaved) do pcall(function() (saved.atm :: any)[k] = v end) end
	end
	for k, v in pairs(saved.light) do pcall(function() (Lighting :: any)[k] = v end) end
	for _, e in ipairs(saved.disabled) do if e.Parent then e.Enabled = true end end
end

-- UI --------------------------------------------------------------------------
local function makeLabel(parent, text: string, size: UDim2, pos: UDim2, color: Color3?, z: number?)
	local l = Instance.new("TextLabel")
	l.BackgroundTransparency = 1
	l.Font = FONT
	l.TextScaled = true
	l.Text = text
	l.Size = size
	l.Position = pos
	l.TextColor3 = color or WHITE
	l.ZIndex = z or 6
	l.Parent = parent
	local st = Instance.new("UIStroke")
	st.Thickness = 2.4
	st.Color = BLACK
	st.Parent = l
	return l
end

local function buildUi(existingGui: ScreenGui?)
	local player = Players.LocalPlayer
	local ownGui = existingGui == nil
	local g = existingGui or Instance.new("ScreenGui")
	if ownGui then
		g.Name = "KFF_LoadingCutscene"
		g.IgnoreGuiInset = true
		g.ResetOnSpawn = false
		g.DisplayOrder = 1000
		g.ZIndexBehavior = Enum.ZIndexBehavior.Sibling
		g.Parent = player:WaitForChild("PlayerGui")
	end

	local root = Instance.new("Frame")
	root.Name = "IntroRoot"
	root.Size = UDim2.fromScale(1, 1)
	root.BackgroundTransparency = 1
	root.Parent = g

	local ui = { gui = g, root = root, ownGui = ownGui }
	local function bar(top: boolean)
		local f = Instance.new("Frame")
		f.BackgroundColor3 = BLACK
		f.BorderSizePixel = 0
		f.AnchorPoint = Vector2.new(0, top and 0 or 1)
		f.Position = UDim2.fromScale(0, top and 0 or 1)
		f.Size = UDim2.fromScale(1, 0.115)
		f.ZIndex = 4
		f.Parent = root
		return f
	end
	ui.barTop, ui.barBot = bar(true), bar(false)

	ui.flash = Instance.new("Frame")
	ui.flash.Size = UDim2.fromScale(1, 1)
	ui.flash.BorderSizePixel = 0
	ui.flash.BackgroundColor3 = WHITE
	ui.flash.BackgroundTransparency = 1
	ui.flash.ZIndex = 12
	ui.flash.Parent = root

	ui.fade = Instance.new("Frame")
	ui.fade.Size = UDim2.fromScale(1, 1)
	ui.fade.BorderSizePixel = 0
	ui.fade.BackgroundColor3 = BLACK
	ui.fade.BackgroundTransparency = 0
	ui.fade.ZIndex = 15
	ui.fade.Parent = root

	ui.title = makeLabel(root, "", UDim2.new(0.65, 0, 0.052, 0), UDim2.new(0.175, 0, 0.025, 0), GOLD, 8)
	ui.title.TextTransparency, ui.title.UIStroke.Transparency = 1, 1

	ui.subSpeaker = makeLabel(root, "", UDim2.new(0.5, 0, 0.032, 0), UDim2.new(0.25, 0, 0.892, 0), GOLD, 9)
	ui.subText = makeLabel(root, "", UDim2.new(0.84, 0, 0.048, 0), UDim2.new(0.08, 0, 0.928, 0), WHITE, 9)
	ui.subSpeaker.TextTransparency, ui.subSpeaker.UIStroke.Transparency = 1, 1
	ui.subText.TextTransparency, ui.subText.UIStroke.Transparency = 1, 1

	local logo = Instance.new("Frame")
	logo.Size = UDim2.fromScale(0.82, 0.34)
	logo.AnchorPoint = Vector2.new(0.5, 0.5)
	logo.Position = UDim2.fromScale(0.5, 0.48)
	logo.BackgroundTransparency = 1
	logo.Visible = false
	logo.ZIndex = 18
	logo.Parent = root
	ui.logo = logo
	ui.logoScale = Instance.new("UIScale"); ui.logoScale.Parent = logo
	ui.logoTitle = makeLabel(logo, Config.Title or "KI FIGHTER FARM", UDim2.fromScale(1, 0.56), UDim2.fromScale(0, 0.08), WHITE, 18)
	local grad = Instance.new("UIGradient")
	grad.Color = ColorSequence.new({
		ColorSequenceKeypoint.new(0, GOLD),
		ColorSequenceKeypoint.new(0.5, WHITE),
		ColorSequenceKeypoint.new(1, RGB(255, 145, 45)),
	})
	grad.Parent = ui.logoTitle
	ui.logoSub = makeLabel(logo, Config.Subtitle or "Every legend begins with a sacrifice...", UDim2.fromScale(0.9, 0.22), UDim2.fromScale(0.05, 0.68), RGB(230, 220, 210), 18)

	ui.skip = Instance.new("TextButton")
	ui.skip.AnchorPoint = Vector2.new(1, 1)
	ui.skip.Position = UDim2.new(1, -24, 1, -24)
	ui.skip.Size = UDim2.fromOffset(120, 40)
	ui.skip.BackgroundColor3 = RGB(24, 26, 42)
	ui.skip.BackgroundTransparency = 0.25
	ui.skip.Font = FONT
	ui.skip.TextScaled = true
	ui.skip.Text = "SKIP ⏭"
	ui.skip.TextColor3 = WHITE
	ui.skip.ZIndex = 25
	ui.skip.Visible = false
	ui.skip.Parent = root
	local c = Instance.new("UICorner"); c.CornerRadius = UDim.new(0, 10); c.Parent = ui.skip
	local s = Instance.new("UIStroke"); s.Color = GOLD; s.Thickness = 2; s.ApplyStrokeMode = Enum.ApplyStrokeMode.Border; s.Parent = ui.skip
	local pad = Instance.new("UIPadding"); pad.PaddingTop = UDim.new(0, 6); pad.PaddingBottom = UDim.new(0, 6); pad.Parent = ui.skip

	return ui
end

local function setSub(ui, speaker: string, text: string, color: Color3?)
	if text == "" then
		tween(ui.subSpeaker, 0.18, { TextTransparency = 1 })
		tween(ui.subSpeaker.UIStroke, 0.18, { Transparency = 1 })
		tween(ui.subText, 0.18, { TextTransparency = 1 })
		tween(ui.subText.UIStroke, 0.18, { Transparency = 1 })
		return
	end
	ui.subSpeaker.Text = speaker
	ui.subSpeaker.TextColor3 = color or GOLD
	ui.subText.Text = text
	ui.subText.TextColor3 = WHITE
	ui.subSpeaker.TextTransparency, ui.subSpeaker.UIStroke.Transparency = 0, 0
	ui.subText.TextTransparency, ui.subText.UIStroke.Transparency = 0, 0
end

local function showTitle(ui, text: string)
	ui.title.Text = text
	if text == "" then
		tween(ui.title, 0.3, { TextTransparency = 1 })
		tween(ui.title.UIStroke, 0.3, { Transparency = 1 })
		return
	end
	ui.title.TextTransparency, ui.title.UIStroke.Transparency = 1, 1
	tween(ui.title, 0.35, { TextTransparency = 0 })
	tween(ui.title.UIStroke, 0.35, { Transparency = 0 })
end

-- Əsas icra -------------------------------------------------------------------
function OpeningCutscene.play(opts)
	opts = opts or {}
	if OpeningCutscene.Playing then return end
	OpeningCutscene.Playing = true

	local player = Players.LocalPlayer
	local char = player.Character
	local hum = char and char:FindFirstChildOfClass("Humanoid")
	local hrp = char and char:FindFirstChild("HumanoidRootPart") :: BasePart?
	local cam = workspace.CurrentCamera
	while not cam do task.wait(0.05) cam = workspace.CurrentCamera end

	local fx = Instance.new("Folder")
	fx.Name = "OpeningCutsceneFX"
	fx.Parent = workspace

	local ui = buildUi(opts.gui)
	local light = setupLighting()
	local audio = newAudioRig()
	local gameScene = GameAudio.scene("OpeningCutscene")
	gameScene.keep = 0
	gameScene:bind(fx)

	local hiddenGuis = {}
	local function hideGuis()
		for _, g in ipairs(player.PlayerGui:GetChildren()) do
			if g:IsA("ScreenGui") and g ~= ui.gui and g.Enabled then
				g.Enabled = false
				if not table.find(hiddenGuis, g) then table.insert(hiddenGuis, g) end
			end
		end
	end
	hideGuis()
	local coreTypes = { Enum.CoreGuiType.PlayerList, Enum.CoreGuiType.Backpack, Enum.CoreGuiType.Health, Enum.CoreGuiType.EmotesMenu }
	local coreWas = {}
	for _, ct in ipairs(coreTypes) do
		local ok, en = pcall(StarterGui.GetCoreGuiEnabled, StarterGui, ct)
		coreWas[ct] = ok and en
		pcall(StarterGui.SetCoreGuiEnabled, StarterGui, ct, false)
	end
	local oldFov = cam.FieldOfView
	local hrpWasAnchored = hrp and hrp.Anchored
	if hrp then hrp.Anchored = true end
	cam.CameraType = Enum.CameraType.Scriptable

	-- Səhnə & oyunun real heykəltəraşlıq (AsterDesigns) modelləri
	local _, scorch = buildWasteland(fx)
	local vegCF = ORIGIN * CFrame.new(VEG_POS)
	local buuCF = ORIGIN * CFrame.new(BUU_POS) * CFrame.Angles(0, math.pi, 0)

	local vegRig = buildModel(fx, "Kairex", vegCF, 1.0, { majin = 2 })
	local trunksRig = buildModel(fx, "HiddenKid", vegCF * CFrame.new(0, 0, -2.5) * CFrame.Angles(0, math.pi, 0), 0.78)
	local picRig = buildModel(fx, "ZarkonFinal", vegCF * CFrame.new(12, 24, -6), 1.06)
	local buuRig = buildModel(fx, "VossAssassin", buuCF, 1.32)
	local sc = vegRig and vegRig.model:GetScale() or 1
	if trunksRig then setVisible(trunksRig, false) end
	if picRig then setVisible(picRig, false) end

	-- LEGENDS XATİRƏ SİLUETİ: Vegeta-nın arxasında parlayan qızılı qucaqlama xatirəsi!
	local memBaseCF = vegCF * CFrame.new(-4.8 * sc, 4.4 * sc, 7.6 * sc) * CFrame.Angles(0, 0.25, 0)
	local memVegRig = buildModel(fx, "Kairex", memBaseCF, 1.55, { majin = 2 })
	local memTrunksRig = buildModel(fx, "HiddenKid", memBaseCF * CFrame.new(0, 0, -3.2 * sc) * CFrame.Angles(0, math.pi, 0), 1.2)
	if memVegRig then
		poseRig(memVegRig, P.Embrace, memBaseCF)
		setMemoryAlpha(memVegRig, 0)
	end
	if memTrunksRig then
		poseRig(memTrunksRig, P.TrunksHugged, memBaseCF * CFrame.new(0, 0, -3.2 * sc) * CFrame.Angles(0, math.pi, 0))
		setMemoryAlpha(memTrunksRig, 0)
	end

	local vegHL = Instance.new("Highlight")
	vegHL.FillTransparency = 1
	vegHL.OutlineColor = GOLD
	vegHL.OutlineTransparency = 0.6
	vegHL.DepthMode = Enum.HighlightDepthMode.Occluded
	if vegRig then vegHL.Parent = vegRig.model end

	local vegEmit = newPart(fx, { Size = V(3.4, 0.3, 3.4) * sc, CFrame = vegCF * CFrame.new(0, 0.3, 0), Transparency = 1 })
	local vegFlames = Instance.new("ParticleEmitter")
	vegFlames.Texture = "rbxasset://textures/particles/fire_main.dds"
	vegFlames.Color = ColorSequence.new(GOLD, WHITE)
	vegFlames.LightEmission = 1
	vegFlames.Squash = NumberSequence.new(1.6)
	vegFlames.Size = NumberSequence.new({ NumberSequenceKeypoint.new(0, 1.6 * sc), NumberSequenceKeypoint.new(1, 0.2) })
	vegFlames.Transparency = NumberSequence.new({ NumberSequenceKeypoint.new(0, 0.3), NumberSequenceKeypoint.new(1, 1) })
	vegFlames.Lifetime = NumberRange.new(0.45, 0.9)
	vegFlames.Speed = NumberRange.new(9, 20)
	vegFlames.SpreadAngle = Vector2.new(16, 16)
	vegFlames.Acceleration = V(0, 11, 0)
	vegFlames.Rate = 8
	vegFlames.EmissionDirection = Enum.NormalId.Top
	vegFlames.Parent = vegEmit

	-- Legends qara mürəkkəb/kül zərrəcikləri (şəkildəki dramatik qara qığılcımlar!)
	local inkSparks = Instance.new("ParticleEmitter")
	inkSparks.Texture = "rbxasset://textures/particles/sparkles_main.dds"
	inkSparks.Color = ColorSequence.new(RGB(14, 12, 18), RGB(32, 24, 34))
	inkSparks.LightEmission = 0
	inkSparks.Size = NumberSequence.new({ NumberSequenceKeypoint.new(0, 0.35 * sc), NumberSequenceKeypoint.new(1, 0.08) })
	inkSparks.Transparency = NumberSequence.new({ NumberSequenceKeypoint.new(0, 0.1), NumberSequenceKeypoint.new(1, 1) })
	inkSparks.Lifetime = NumberRange.new(0.8, 1.5)
	inkSparks.Speed = NumberRange.new(7, 16)
	inkSparks.SpreadAngle = Vector2.new(42, 42)
	inkSparks.Acceleration = V(0, 8, 0)
	inkSparks.Rate = 0
	inkSparks.EmissionDirection = Enum.NormalId.Top
	inkSparks.Parent = vegEmit

	local ashEmit = newPart(fx, { Size = V(65, 1, 65), CFrame = ORIGIN * CFrame.new(0, 28, 0), Transparency = 1 })
	local ash = Instance.new("ParticleEmitter")
	ash.Texture = "rbxasset://textures/particles/sparkles_main.dds"
	ash.Color = ColorSequence.new(GOLD_W, RGB(175, 170, 180))
	ash.LightEmission = 0.65
	ash.Size = NumberSequence.new(0.32, 0.08)
	ash.Lifetime = NumberRange.new(3.5, 5.5)
	ash.Speed = NumberRange.new(2, 4.5)
	ash.Rate = 0
	ash.EmissionDirection = Enum.NormalId.Bottom
	ash.Parent = ashEmit

	local vegLight = Instance.new("PointLight")
	vegLight.Color = GOLD
	vegLight.Range = 30
	vegLight.Brightness = 0.85
	vegLight.Shadows = false
	vegLight.Parent = vegEmit

	-- TAM FINAL EXPLOSION obyektləri (420+ stud qübbə + 120 stud enli səma sütunu!)
	local dome = newPart(fx, { Shape = Enum.PartType.Ball, Size = V(1, 1, 1), CFrame = vegCF * CFrame.new(0, 3 * sc, 0), Color = GOLD_W, Transparency = 1 })
	local domeOuter = newPart(fx, { Shape = Enum.PartType.Ball, Size = V(1, 1, 1), CFrame = vegCF * CFrame.new(0, 3 * sc, 0), Color = GOLD, Transparency = 1 })
	local pillar = newPart(fx, {
		Shape = Enum.PartType.Cylinder, Size = V(520, 1, 1),
		CFrame = vegCF * CFrame.new(0, 260, 0) * CFrame.Angles(0, 0, math.pi / 2),
		Color = GOLD_W, Transparency = 1,
	})
	local cracks = {}
	for i = 1, 10 do
		local a = (i / 10) * math.pi * 2
		local c = newPart(fx, { Size = V(0.55, 0.08, 1), Color = GOLD, Transparency = 1, CFrame = vegCF })
		table.insert(cracks, { part = c, a = a })
	end
	local rocks = {}
	for i = 1, 18 do
		local s = rnd(0.6, 1.6)
		local p = newPart(fx, { Size = V(s, s * 0.7, s), Color = RGB(84, 68, 62), Material = Enum.Material.Slate, CFrame = vegCF * CFrame.new(0, -5, 0) })
		table.insert(rocks, { part = p, a = rnd(0, math.pi * 2), r = rnd(5, 14), h = rnd(2, 10), spd = rnd(0.5, 1.2) })
	end

	-- Başlanğıc musiqisi & külək
	audio:playMusic(Config.Audio.MusicTension, 0.8, 1.0)
	gameScene:loop("wind", { vol = 0.45, fade = 0.6, key = "introWind" })

	local skip = false
	ui.skip.Activated:Connect(function() skip = true end)

	local fired = {}
	local function once(name: string, cond: boolean): boolean
		if cond and not fired[name] then fired[name] = true return true end
		return false
	end

	local shake = 0
	local vegColor = Config.Speakers.VEGETA or RGB(120, 175, 255)
	local trunksColor = Config.Speakers.TRUNKS or RGB(195, 155, 255)
	local buuColor = Config.Speakers["MAJIN BUU"] or MAJIN_PINK

	local function update(t: number, dt: number)
		if once("fadeIn", true) then tween(ui.fade, 0.9, { BackgroundTransparency = 1 }) end
		if once("skipBtn", t >= (Config.SkipDelay or 0.8)) then ui.skip.Visible = true end

		-- 1. Buu istehza ilə gülür
		if once("buuLaugh", t >= 1.3) then
			setSub(ui, "MAJIN BUU", "\"Hahaha! More! Give me more!\"", buuColor)
			audio:playSfx(Config.Audio.Laugh, 1.0)
		end
		-- 2. Trunks enir + Kədərli Piano (MusicPiano) başlayır!
		if once("trunksIn", t >= 5.8) then
			setVisible(trunksRig, true)
			audio:playSfx(Config.Audio.Land, 0.9)
			audio:playMusic(Config.Audio.MusicPiano, 1.4, 1.25)
			tween(light.cc, 1.4, { TintColor = RGB(255, 236, 212), Contrast = 0.16, Saturation = 0.02 })
			setSub(ui, "TRUNKS", "\"Dad! Let's beat him together!\"", trunksColor)
		end
		-- 3. İlk və son qucaqlama (Embrace)
		if once("hug", t >= 7.8) then
			setSub(ui, "VEGETA", "\"Trunks... I've never hugged you since you were a baby.\"", vegColor)
		end
		if once("hug2", t >= 10.1) then
			setSub(ui, "VEGETA", "\"Look after your mother... Forgive me.\"", vegColor)
		end
		-- 4. Qoruyucu boyun zərbəsi (Chop)
		if once("chop", t >= 11.45) then
			audio:playSfx(Config.Audio.Chop, 1.2)
			setSub(ui, "", "")
		end
		-- 5. Piccolo enir və Trunks-ı QOLUNDA götürür!
		if once("piccoloIn", t >= 12.8) then
			setVisible(picRig, true)
			audio:playSfx(Config.Audio.Land, 1.0)
			shockwave(fx, vegCF * CFrame.new(2.8, 0.15, -2.5), RGB(215, 198, 182), 14 * sc, 0.45, 0.25)
			setSub(ui, "VEGETA", "\"Take him far away from here, Piccolo!\"", vegColor)
		end
		if once("piccoloFly", t >= 15.0) then
			audio:playSfx(Config.Audio.FlyOff, 1.1)
			gameScene:sfx("sonicBoom", { vol = 0.85 })
			setSub(ui, "", "")
		end
		if once("piccoloGone", t >= 16.9) then
			setVisible(picRig, false)
			setVisible(trunksRig, false)
		end
		-- 6. Soyuq sükutlu son vida + LEGENDS XATİRƏ SƏHNƏSİ (qızılı aura + mavi/qırmızı enerji lentləri!)
		if once("farewell", t >= 17.6) then
			tween(light.cc, 1.8, { Saturation = 0.08, Contrast = 0.28, Brightness = -0.05, TintColor = RGB(240, 228, 255) })
			tween(Lighting, 2.0, { ClockTime = 17.85, Brightness = 1.65 })
			vegFlames.Rate = 55
			inkSparks.Rate = 45
			vegHL.OutlineColor = CYAN_ARC
			vegHL.OutlineTransparency = 0.22
			setSub(ui, "VEGETA", "\"Bulma... Trunks...\"", vegColor)
			ash.Rate = 22
		end
		if once("farewell2", t >= 20.1) then
			setSub(ui, "VEGETA", "\"And even you, Kakarot... Goodbye.\"", vegColor)
			vegHL.OutlineColor = GOLD
			vegFlames.Rate = 85
			inkSparks.Rate = 70
		end
		-- 7. İKONİK MAJIN PRIDE -> FINAL EXPLOSION YIĞIMI (MusicEpic + real səslər!)
		if once("charge", t >= T_CHARGE) then
			setSub(ui, "", "")
			showTitle(ui, "THE PRINCE'S FINAL PRIDE")
			audio:playMusic(Config.Audio.MusicEpic, 0.6, 1.25)
			audio:playSfx(Config.Audio.Ignite, 1.1)
			audio:playSfx(Config.Audio.Aura, 1.0)
			gameScene:sfx("groundCrack", { vol = 0.95 })
			vegFlames.Rate = 115
			inkSparks.Rate = 95
			vegHL.OutlineColor = GOLD
			vegHL.OutlineTransparency = 0.12
			tween(vegLight, 2.0, { Brightness = 2.8 })
			tween(light.cc, 1.6, { Saturation = 0.18, Contrast = 0.30, TintColor = RGB(255, 232, 182) })
			shake = 0.85
		end
		if once("pulse1", t >= 24.4) then audio:playSfx(Config.Audio.Pulse, 1.0) end
		if once("pulse2", t >= 25.3) then audio:playSfx(Config.Audio.Pulse, 1.1) end
		-- 8. İKONİK ÇARMIX POZASI (FinalOpen) + real qışqırıq!
		if once("finalOpen", t >= T_OPEN) then
			setSub(ui, "VEGETA", "\"WITNESS THE FINAL PRIDE OF A PRINCE!!\"", GOLD)
			audio:playSfx(Config.Audio.Scream, 1.2)
			audio:playSfx(Config.Audio.Burst, 1.1)
			vegFlames.Rate = 140
			shake = 1.2
		end
		if once("buuFear", t >= 28.4) then
			setSub(ui, "MAJIN BUU", "\"W-wait! What are you doing?!\"", buuColor)
			audio:playSfx(Config.Audio.Gasp, 1.2)
		end
		-- 9. 0.8s ÜRƏK DÖYÜNTÜSÜ SÜKUTU (sıxılan parlaq ağ kürə!)
		if once("silence", t >= T_SILENCE) then
			setSub(ui, "", "")
			showTitle(ui, "")
			gameScene:fade("introWind", 0, 0.12)
			audio:setMusicVol(0.05, 0.12)
			audio:playSfx(Config.Audio.Pulse, 1.3)
			dome.Size = V(18, 18, 18) * sc
			dome.Transparency = 0.18
			tween(dome, 0.72, { Size = V(2.5, 2.5, 2.5) * sc, Transparency = 0.02 }, Enum.EasingStyle.Quad, Enum.EasingDirection.In)
		end
		-- 9b. ANİME IMPACT FRAME (partlayışdan 0.10s əvvəl dramatik ağ-qara şok kadrı!)
		if once("impactFrame", t >= T_BLAST - 0.10) then
			ui.flash.BackgroundColor3 = BLACK
			ui.flash.BackgroundTransparency = 0.18
			light.cc.Saturation = -1
			light.cc.Contrast = 1.4
		end
		-- 10. 30.8s TAM FINAL EXPLOSION!! HƏR İKİSİ (VEGETA VƏ BUU) YOX OLUR!
		if once("blast", t >= T_BLAST) then
			audio:setMusicVol(0.95, 0.1)
			audio:playSfx(Config.Audio.LastScream, 1.15)
			audio:playSfx(Config.Audio.Boom, 1.35)
			gameScene:sfx("cosmicBoom", { vol = 1.0 })
			gameScene:sfx("bass", { vol = 1.0 })

			-- Vegeta və Buu ağarıb tamamilə yox olur!
			flashWhite(vegRig, 1, WHITE)
			flashWhite(buuRig, 1, WHITE)
			task.delay(0.32, function()
				if fx.Parent then
					disintegrateRig(fx, buuRig, MAJIN_PINK)
					disintegrateRig(fx, vegRig, GOLD)
				end
			end)

			-- Nəhəng, bütün ekranı udan qübbə + səma sütunu + 5 şok dalğası!
			ui.flash.BackgroundColor3 = WHITE
			ui.flash.BackgroundTransparency = 0.0
			tween(ui.flash, 1.8, { BackgroundTransparency = 1 })

			dome.Transparency = 0.02
			domeOuter.Transparency = 0.12
			pillar.Transparency = 0.06
			tween(dome, 2.8, { Size = V(380, 380, 380), Transparency = 0.25 }, Enum.EasingStyle.Quad, Enum.EasingDirection.Out)
			tween(domeOuter, 3.0, { Size = V(460, 460, 460), Transparency = 0.45 }, Enum.EasingStyle.Quad, Enum.EasingDirection.Out)
			tween(pillar, 2.8, { Size = V(560, 125, 125), Transparency = 0.35 })
			shockwave(fx, vegCF * CFrame.new(0, 0.4, 0), WHITE, 320, 1.5, 0.9)
			shockwave(fx, vegCF * CFrame.new(0, 12, 0) * CFrame.Angles(0.22, 0, 0), GOLD, 260, 1.8, 0.9)
			shockwave(fx, vegCF * CFrame.new(0, 24, 0) * CFrame.Angles(-0.25, 0, 0), GOLD_W, 220, 2.0, 0.8)
			tween(light.bloom, 0.4, { Intensity = 1.6, Threshold = 0.85 })
			shake = 2.0
		end
		-- 11. 34.4s SƏSSİZ KÜL KRATERİ (AFTERMATH — ikisi də yoxdur!)
		if once("aftermath", t >= T_AFTER) then
			audio:setMusicVol(0, 1.2)
			setVisible(vegRig, false)
			setVisible(buuRig, false)
			vegFlames.Rate = 0
			inkSparks.Rate = 0
			tween(vegLight, 0.5, { Brightness = 0 })
			tween(dome, 0.9, { Transparency = 1 })
			tween(domeOuter, 0.9, { Transparency = 1 })
			tween(pillar, 0.9, { Transparency = 1 })
			scorch.Transparency = 0.05
			tween(light.bloom, 1.0, { Intensity = 0.45, Threshold = 1.78 })
			tween(light.cc, 1.2, { Saturation = -0.75, Contrast = 0.12, Brightness = -0.04, TintColor = RGB(215, 220, 232) })
			ash.Rate = 75
		end
		-- 12. 37.2s LOQO EKRANI
		if once("logo", t >= T_LOGO) then
			tween(ui.fade, 0.8, { BackgroundTransparency = 0.25 })
			ui.logo.Visible = true
			ui.logoScale.Scale = 0.7
			tween(ui.logoScale, 0.7, { Scale = 1 }, Enum.EasingStyle.Back)
			audio:playSfx(Config.Audio.Impact, 1.1)
		end
		if once("outro", t >= T_END - 0.7) then
			tween(ui.fade, 0.65, { BackgroundTransparency = 0 })
		end

		-- MAJIN VEGETA ANİMASİYASI
		if t < T_BLAST + 0.35 then
			local vPose = P.Kneel
			if t < 6.4 then
				vPose = P.Kneel
			elseif t < 7.4 then
				vPose = lerpPose(P.Kneel, P.KneelLookUp, smooth(seg(t, 6.4, 7.3)))
			elseif t < 10.6 then
				vPose = lerpPose(P.KneelLookUp, P.Embrace, aos(seg(t, 7.4, 8.3), 0.6))
			elseif t < 11.4 then
				vPose = lerpPose(P.Embrace, P.ChopWind, smooth(seg(t, 10.6, 11.35)))
			elseif t < 12.2 then
				vPose = lerpPose(P.ChopWind, P.ChopHit, aos(seg(t, 11.4, 11.72), 1.25))
			elseif t < 17.0 then
				vPose = lerpPose(P.ChopHit, P.Kneel, smooth(seg(t, 12.2, 13.0)))
			elseif t < T_CHARGE then
				-- İKONİK MAJIN PRIDE POZASINA QALXIŞ
				vPose = lerpPose(P.Kneel, P.MajinPride, aos(seg(t, 17.0, 19.0), 0.5))
			elseif t < T_OPEN then
				vPose = lerpPose(P.MajinPride, P.ChargeCoil, aos(seg(t, T_CHARGE, T_CHARGE + 1.0), 0.9))
			else
				-- İKONİK FINAL EXPLOSION ÇARMIX POZASI!
				vPose = lerpPose(P.ChargeCoil, P.FinalOpen, aos(seg(t, T_OPEN, T_OPEN + 0.85), 1.15))
			end
			vPose = table.clone(vPose)
			vPose.pel += V(0, math.sin(t * 2.5) * 0.035, 0)
			local vShake = (t >= T_CHARGE and t < T_BLAST) and 0.07 * sc or 0
			poseRig(vegRig, vPose, vegCF * CFrame.new(rnd(-vShake, vShake), 0, rnd(-vShake, vShake)))
		end

		-- TRUNKS & PICCOLO (KƏSİŞMƏSİZ: Təmiz məsafəli qucaqlama + Piccolo qollarında daşıma!)
		if t >= 5.8 and t < 16.9 then
			if t < 7.0 then
				local k = outCubic(seg(t, 5.8, 6.8))
				local trCF = (vegCF * CFrame.new(-10, 6, -12)):Lerp(vegCF * CFrame.new(0, 0, -2.55 * sc), k) * CFrame.Angles(0, math.pi, 0)
				poseRig(trunksRig, P.TrunksRush, trCF)
			elseif t < 11.55 then
				local k = smooth(seg(t, 7.4, 8.3))
				local trCF = vegCF * CFrame.new(0, 0, (-2.55 + 0.30 * k) * sc) * CFrame.Angles(0, math.pi, 0)
				poseRig(trunksRig, lerpPose(P.TrunksRush, P.TrunksHugged, k), trCF)
			elseif t < 14.3 then
				local k = smooth(seg(t, 11.55, 12.2))
				local trCF = vegCF * CFrame.new(0.45 * k, -0.3 * k, -2.35 * sc) * CFrame.Angles(0, math.pi, 0)
				poseRig(trunksRig, lerpPose(P.TrunksHugged, P.TrunksSleep, k), trCF)
			else
				-- Piccolo Trunks-ı ön qollarının üzərində (kəsişməsiz, yanakı beşikdə) qaldırıb göyə uçur!
				local pick = smooth(seg(t, 14.3, 15.0))
				local fly = seg(t, 15.0, 16.9) ^ 2
				local pBase = (vegCF * CFrame.new(3.2 * sc, 0, -2.9 * sc)):Lerp(vegCF * CFrame.new(32, 56, -18), fly)
				local pTilt = CFrame.Angles(-0.35 * fly, math.pi * 0.85, 0)
				local pCF = pBase * pTilt
				poseRig(picRig, lerpPose(P.PiccoloHold, P.PiccoloFlyCarry, smooth(seg(t, 14.9, 15.4))), pCF)
				-- Yalnız Z ətrafında 90° (CFrame.Angles(-0.3, 0, math.pi/2)) -> Trunks Piccolo-nun sinəsinə paralel (X oxu boyunca) uzanır, içinə GİRMİR!
				local cradleCF = pCF * CFrame.new(0, 3.45 * sc, -2.35 * sc) * CFrame.Angles(-0.3, 0, math.pi / 2) * CFrame.new(0, -1.85 * sc, 0)
				local floorCF = vegCF * CFrame.new(0.45, -0.3, -2.35 * sc) * CFrame.Angles(0, math.pi, 0)
				poseRig(trunksRig, P.TrunksSleep, floorCF:Lerp(cradleCF, pick))
			end
			if t >= 12.8 and t < 14.3 then
				local k = outCubic(seg(t, 12.8, 13.7))
				local pCF = (vegCF * CFrame.new(12, 22, -8)):Lerp(vegCF * CFrame.new(3.2 * sc, 0, -2.9 * sc), k) * CFrame.Angles(0, math.pi * 0.85, 0)
				poseRig(picRig, P.PiccoloHold, pCF)
			end
		end

		-- LEGENDS QIZILI XATİRƏ SİLUETİ (17.6–23.8s: Vegeta-nın arxasında Trunks-la qucaqlama xatirəsi!)
		if t >= 17.5 and t <= 24.2 then
			local mIn = smooth(seg(t, 17.6, 19.4))
			local mOut = 1 - smooth(seg(t, 22.4, 24.0))
			local mAlpha = mIn * mOut
			local floatY = math.sin(t * 1.4) * 0.35 * sc
			local mCF = memBaseCF * CFrame.new(0, floatY, 0)
			if memVegRig then
				poseRig(memVegRig, P.Embrace, mCF)
				setMemoryAlpha(memVegRig, mAlpha)
			end
			if memTrunksRig then
				poseRig(memTrunksRig, P.TrunksHugged, mCF * CFrame.new(0, 0, -3.2 * sc) * CFrame.Angles(0, math.pi, 0))
				setMemoryAlpha(memTrunksRig, mAlpha)
			end
		end

		-- MAJIN BUU
		if t < T_BLAST + 0.35 then
			local bPose = t >= 28.0 and lerpPose(P.BuuLaugh, P.BuuFear, smooth(seg(t, 28.0, 28.5))) or P.BuuLaugh
			bPose = table.clone(bPose)
			bPose.pel += V(0, math.sin(t * 4.2) * 0.08, 0)
			poseRig(buuRig, bPose, buuCF)
		end

		-- Çatlar, qalxan qayalar, ildırımlar
		local ck = smooth(seg(t, T_CHARGE, T_SILENCE))
		for _, c in ipairs(cracks) do
			local len = 2 + 26 * ck * sc
			c.part.Size = V(0.55, 0.08, len)
			c.part.CFrame = vegCF * CFrame.new(math.cos(c.a) * (len * 0.5 + 1.2), 0.06, math.sin(c.a) * (len * 0.5 + 1.2))
				* CFrame.Angles(0, -c.a + math.pi / 2, 0)
			c.part.Transparency = t >= T_AFTER and 0.65 or (1 - 0.9 * ck)
		end
		if t >= T_CHARGE + 0.2 and t < T_AFTER then
			local up = smooth(seg(t, T_CHARGE + 0.2, T_OPEN + 1.5))
			for _, rk in ipairs(rocks) do
				rk.a += rk.spd * dt * 1.5
				local h = -1.5 + (rk.h + 1.5) * up + math.sin(t * 3 + rk.a) * 0.3
				rk.part.CFrame = vegCF * CFrame.new(math.cos(rk.a) * rk.r * sc, h * sc, math.sin(rk.a) * rk.r * sc) * CFrame.Angles(t, rk.a, t * 0.6)
			end
		end
		-- Legends CYAN + CRIMSON enerji qövsləri & SSJ2 ildırımları (17.6s -> T_BLAST!)
		if t >= 17.6 and t < T_BLAST then
			local intensity = t >= T_CHARGE and 1.0 or 0.6
			if math.random() < (20 * intensity) * dt then
				local c = (vegCF * CFrame.new(0, 3.5 * sc, 0)).Position
				bolt(fx, c + V(rnd(-1, 1), rnd(-1.4, 1.5), rnd(-1, 1)) * 1.5,
					c + V(rnd(-1, 1), rnd(-1.4, 1.9), rnd(-1, 1)) * 6.2,
					math.random() < 0.65 and CYAN_ARC or GOLD, 0.14)
			end
			if math.random() < (10 * intensity) * dt then
				local c = vegCF.Position
				local col = math.random() < 0.55 and CYAN_ARC or CRIMSON_ARC
				energyArc(fx, c, rnd(3.2, 7.8) * sc, col, rnd(0.22, 0.42))
			end
		end

		shake = math.max(0, shake - dt * 1.5)

		-- Kamera koreoqrafiyası + canlı əl kamerası nəfəsi (handheld micro-sway!)
		local camPos, camLook, fov = V(0, 4, 0), VEG_POS + V(0, 3.5, 0), 50
		if t < 3.0 then
			local k = smooth(seg(t, 0, 3.0))
			camPos = VEG_POS + V(-4.2, 2.8, 7.5):Lerp(V(-2.8, 3.1, 5.8), k) * sc
			camLook = BUU_POS + V(0, 4.0, 0)
			fov = 52
		elseif t < 5.8 then
			local k = smooth(seg(t, 3.0, 5.8))
			camPos = BUU_POS + V(2.4, 4.6, 9.5):Lerp(V(1.2, 4.8, 7.2), k) * sc
			camLook = BUU_POS + V(0, 5.0, 0) * sc
			fov = 46
		elseif t < 10.8 then
			-- Emosional qucaqlama yaxın planı (yavaş yaxınlaşma — hər iki baş və üz aydın kadrda!)
			local k = smooth(seg(t, 5.8, 10.8))
			camPos = VEG_POS + V(7.6, 3.9, -4.0):Lerp(V(5.3, 4.15, -2.2), k) * sc
			camLook = VEG_POS + V(0, 3.85, -1.1) * sc
			fov = 46 - 4 * k
		elseif t < 12.8 then
			-- Boyun zərbəsi
			local k = smooth(seg(t, 10.8, 12.8))
			camPos = VEG_POS + V(-3.8, 3.4, -3.6):Lerp(V(-4.4, 3.2, -4.2), k) * sc
			camLook = VEG_POS + V(0, 3.2, -1.5) * sc
			fov = 42
		elseif t < 17.0 then
			-- Piccolo qucağında Trunks-la uçur
			local k = smooth(seg(t, 12.8, 17.0))
			camPos = VEG_POS + V(-5.5, 3.2, 4.8):Lerp(V(-3.8, 5.2, 8.2), k) * sc
			camLook = VEG_POS + V(2.2 + 12 * seg(t, 15.0, 17.0), 3.8 + 20 * seg(t, 15.0, 17.0), -4)
			fov = 54
		elseif t < 19.8 then
			-- Vegeta tək qalxır -> LEGENDS İKONİK KADRI (ön planda Vegeta, arxa sağda qızılı xatirə!)
			local k = smooth(seg(t, 17.0, 19.8))
			camPos = VEG_POS + V(1.6, 2.2, -10.5):Lerp(V(2.8, 4.1, -8.2), k) * sc
			camLook = VEG_POS + V(-0.9, 4.4, 1.2) * sc
			fov = 48
		elseif t < T_CHARGE then
			-- LEGENDS SACRIFICE CLIMAX (ön planda sıxılı yumruq + arxada qızılı qucaqlama xatirəsi + mavi/qırmızı enerji!)
			local k = smooth(seg(t, 19.8, T_CHARGE))
			camPos = VEG_POS + V(2.8, 4.1, -8.2):Lerp(V(2.0, 4.35, -6.4), k) * sc
			camLook = VEG_POS + V(-1.1, 4.55, 1.8) * sc
			fov = 44 - 5 * k
		elseif t < T_OPEN then
			-- Enerji yığımı (dairəvi fırlanma)
			local k = seg(t, T_CHARGE, T_OPEN)
			local a = -0.3 + 1.0 * k
			camPos = VEG_POS + V(math.sin(a) * 11.2, 3.0 + 1.4 * k, -math.cos(a) * 11.2) * sc
			camLook = VEG_POS + V(0, 4.0, 0) * sc
			fov = 54
		elseif t < 28.4 then
			-- İKONİK FINAL EXPLOSION ÇARMIX POZASI!
			local k = smooth(seg(t, T_OPEN, 28.4))
			camPos = VEG_POS + V(0, 2.8, -10.0):Lerp(V(0, 4.2, -15.5), k) * sc
			camLook = VEG_POS + V(0, 4.6, 0) * sc
			fov = 60 + 10 * k
		elseif t < T_SILENCE then
			-- Majin Buu qorxu kadrı
			local k = smooth(seg(t, 28.4, T_SILENCE))
			camPos = BUU_POS + V(0.6, 4.8, 5.4):Lerp(V(0.2, 4.9, 4.2), k) * sc
			camLook = BUU_POS + V(0, 5.0, 0) * sc
			fov = 42
		elseif t < T_BLAST then
			-- 0.8s sükut & sıxılan ağ kürə
			local k = smooth(seg(t, T_SILENCE, T_BLAST))
			camPos = VEG_POS + V(0, 4.2, -13):Lerp(V(0, 4.5, -10), k) * sc
			camLook = VEG_POS + V(0, 4.2, 0) * sc
			fov = 52 - 8 * k
		elseif t < T_AFTER then
			-- TAM FINAL EXPLOSION (uzaqlaşan geniş miqyaslı partlayış!)
			local k = smooth(seg(t, T_BLAST, T_AFTER))
			camPos = V(0, 16, -54):Lerp(V(16, 48, -135), k)
			camLook = VEG_POS + V(0, 24, 0)
			fov = 72 + 18 * k
		else
			-- Səssiz boş krater (Aftermath + Logo)
			local k = smooth(seg(t, T_AFTER, T_END))
			camPos = V(8, 12, -36):Lerp(V(0, 16, -46), k)
			camLook = VEG_POS + V(0, 2, 0)
			fov = 54
		end

		-- Canlı əl kamerası mikro-hərəkəti
		local handX = math.sin(t * 1.4) * 0.06
		local handY = math.cos(t * 1.9) * 0.05
		local wPos = (ORIGIN * CFrame.new(camPos + V(handX, handY, 0))).Position
		local wLook = (ORIGIN * CFrame.new(camLook)).Position
		local camCF = CFrame.lookAt(wPos, wLook)
		if shake > 0.01 then
			camCF *= CFrame.Angles(rnd(-1, 1) * shake * 0.028, rnd(-1, 1) * shake * 0.028, rnd(-1, 1) * shake * 0.015)
		end
		cam.CFrame = camCF
		cam.FieldOfView = fov
		light.dof.FocusDistance = (wLook - wPos).Magnitude
	end

	local ok, err = pcall(function()
		local startAt = tonumber(opts.startAt) or 0
		local t0 = os.clock() - startAt
		while not skip do
			local dt = RunService.RenderStepped:Wait()
			local t = os.clock() - t0
			if t >= T_END then
				if not opts.loading or game:IsLoaded() then break end
			end
			update(math.min(t, T_END), dt)
			hideGuis()
			if cam.CameraType ~= Enum.CameraType.Scriptable then cam.CameraType = Enum.CameraType.Scriptable end
		end
	end)
	if not ok then warn("[OpeningCutscene] " .. tostring(err)) end

	audio:destroy()
	restoreLighting(light)
	if fx then fx:Destroy() end
	if ui.ownGui then ui.gui:Destroy() else ui.root:Destroy() end
	for _, g in ipairs(hiddenGuis) do if g.Parent then g.Enabled = true end end
	for _, ct in ipairs(coreTypes) do
		if coreWas[ct] then pcall(StarterGui.SetCoreGuiEnabled, StarterGui, ct, true) end
	end
	if hrp and hrp.Parent then hrp.Anchored = hrpWasAnchored == true end
	cam.FieldOfView = oldFov
	cam.CameraType = Enum.CameraType.Custom
	if hum and hum.Parent then cam.CameraSubject = hum end
	OpeningCutscene.Playing = false
	if opts.loading then pcall(GameAudio.menuSong) end
end

return OpeningCutscene
