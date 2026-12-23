-- LocalScript: StarterPlayer/StarterPlayerScripts/LandmarkAmbience
-- Xəritənin əsas məkanlarını canlandıran client-only, FPS-safe animasiya sistemi:
--   * CoastSky: buludların (Trade winds) külək istiqamətində səmada üzməsi (10 Hz, BulkMoveTo)
--   * SolarFountain: mərkəzi Günəş linzasının fırlanması + qızılı enerji parıltısı
--   * SkyIslands: CelestialIsle HaloRing-lərin əks istiqamətdə fırlanması + ObeliskTip,
--     CrystalIsle HeartCrystal levitasiya + qığılcımlar, WaterfallIsle şəlalə dumanı/axını,
--     EmberIsle lava qığılcımları + alov, FrostPeak qar zərrələri, AncientRuins üzən Orb
--   * InfinityTower: BrazierFire canlı alov zərrələri + RoofOrb levitasiyası
--   * ChampionStatue: PillarOrb1..4 dalğalı levitasiyası
--   * KamiLookout: DomeOrb müqəddəs parıltı + yüksək hündürlük süzülüşü
--   * Expansion.EventPlaces: GravityDome GravityRing fırlanması, KiRift (Time Chamber) portal dalğası,
--     TournamentArena KiOrb-lar, RaidCrater meteor közləri
--   * HubSigns: Plaza-dan məkanlara gedən neon yol xətlərinin canlı "marching energy" dalğası
-- Bütün CFrame hərəkətləri tək bir workspace:BulkMoveTo çağırışında toplanır, VisualSettings "WorldFX"
-- və zəif cihaz rejiminə hörmət edir; uzaq/ekrandan kənar obyektlər öz yerinə qayıdır.
local Players = game:GetService("Players")
local RunService = game:GetService("RunService")
local UserInputService = game:GetService("UserInputService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local VisualSettings = require(Shared:WaitForChild("VisualSettings"))

local player = Players.LocalPlayer
local V = Vector3.new

local LOW = (function()
	local touch = UserInputService.TouchEnabled and not UserInputService.KeyboardEnabled
	local ok, lvl = pcall(function() return UserSettings():GetService("UserGameSettings").SavedQualityLevel.Value end)
	return touch or (ok and lvl > 0 and lvl <= 3)
end)()

local MAX_PARTS_PER_FRAME = LOW and 160 or 380

local function isEnabled(): boolean
	if not VisualSettings.Get("WorldFX") then return false end
	if player:GetAttribute("InTimeChamber") then return false end
	return true
end

---------------------------------------------------------------- animasiya elementləri
type AnimItem = {
	kind: string, -- "bob" | "spinY" | "spinAxis" | "halo" | "orbit"
	part: BasePart,
	base: CFrame,
	pivot: Vector3,
	speed: number,
	amp: number,
	ph: number,
	range: number,
	active: boolean,
}

type CloudGroup = {
	parts: { BasePart },
	bases: { CFrame },
	center: Vector3,
	speed: number,
	bobAmp: number,
	ph: number,
	span: number,
	active: boolean,
}

type PulseItem = {
	part: BasePart,
	baseT: number,
	ph: number,
	speed: number,
	amp: number,
	pos: Vector3,
	range: number,
	active: boolean,
}

type EmitterItem = {
	emitter: ParticleEmitter,
	pos: Vector3,
	range: number,
}

local anims: { AnimItem } = {}
local clouds: { CloudGroup } = {}
local pulses: { PulseItem } = {}
local emitters: { EmitterItem } = {}

local function addAnim(kind: string, p: BasePart, speed: number, amp: number, ph: number, range: number, pivot: Vector3?)
	if not p.Anchored then return end
	table.insert(anims, {
		kind = kind,
		part = p,
		base = p.CFrame,
		pivot = pivot or p.Position,
		speed = speed,
		amp = amp,
		ph = ph,
		range = range,
		active = false,
	})
end

local function addPulse(p: BasePart, speed: number, amp: number, ph: number, range: number)
	table.insert(pulses, {
		part = p,
		baseT = p.Transparency,
		ph = ph,
		speed = speed,
		amp = amp,
		pos = p.Position,
		range = range,
		active = false,
	})
end

local function makeEmitter(parent: BasePart, props: { [string]: any }, range: number): ParticleEmitter?
	if LOW then return nil end
	local old = parent:FindFirstChild("KFF_LandmarkFx")
	if old then old:Destroy() end
	local e = Instance.new("ParticleEmitter")
	e.Name = "KFF_LandmarkFx"
	for k, v in pairs(props) do
		(e :: any)[k] = v
	end
	e.Enabled = false
	e.Parent = parent
	table.insert(emitters, { emitter = e, pos = parent.Position, range = range })
	return e
end

---------------------------------------------------------------- quraşdırma (tək dəfə, məkanlar üzrə)
local function setupLandmarks()
	-- 1) CoastSky buludları (Trade winds 1..11)
	local coastSky = workspace:FindFirstChild("CoastSky")
	if coastSky then
		for idx, m in ipairs(coastSky:GetChildren()) do
			if m:IsA("Model") then
				local ps, bs = {}, {}
				local sum = Vector3.zero
				for _, d in ipairs(m:GetDescendants()) do
					if d:IsA("BasePart") and d.Anchored then
						table.insert(ps, d)
						table.insert(bs, d.CFrame)
						sum += d.Position
					end
				end
				if #ps > 0 then
					table.insert(clouds, {
						parts = ps,
						bases = bs,
						center = sum / #ps,
						speed = 2.4 + (idx % 4) * 0.65,
						bobAmp = 1.4 + (idx % 3) * 0.5,
						ph = idx * 1.13,
						span = 260,
						active = false,
					})
				end
			end
		end
	end

	-- 2) SolarFountain (mərkəzi Plaza günəş linzası)
	local sf = workspace:FindFirstChild("SolarFountain")
	if sf then
		local lens = sf:FindFirstChild("Solar lens")
		if lens then
			local axis = lens:FindFirstChild("Axis") :: BasePart?
			local pivot = axis and axis.Position or lens:GetPivot().Position
			for i, d in ipairs(lens:GetDescendants()) do
				if d:IsA("BasePart") and d ~= axis then
					addAnim("orbit", d, 0.55, 0.9, i * 0.9, 380, pivot)
				end
			end
			if axis then
				makeEmitter(axis, {
					Texture = "rbxasset://textures/particles/sparkles_main.dds",
					Color = ColorSequence.new(Color3.fromRGB(255, 240, 170), Color3.fromRGB(255, 195, 70)),
					LightEmission = 0.9,
					Size = NumberSequence.new({ NumberSequenceKeypoint.new(0, 0), NumberSequenceKeypoint.new(0.4, 0.45), NumberSequenceKeypoint.new(1, 0) }),
					Transparency = NumberSequence.new({ NumberSequenceKeypoint.new(0, 1), NumberSequenceKeypoint.new(0.3, 0.25), NumberSequenceKeypoint.new(1, 1) }),
					Lifetime = NumberRange.new(2.2, 3.8),
					Speed = NumberRange.new(1.5, 4.0),
					SpreadAngle = Vector2.new(180, 180),
					Rate = 10,
				}, 240)
			end
		end
	end

	-- 3) SkyIslands (7 tematik ada)
	local sky = workspace:FindFirstChild("SkyIslands")
	if sky then
		-- CelestialIsle: HaloRing-lər + ObeliskTip
		local cel = sky:FindFirstChild("CelestialIsle")
		if cel then
			local hIdx = 0
			for _, d in ipairs(cel:GetDescendants()) do
				if d:IsA("BasePart") then
					if d.Name == "HaloRing" then
						hIdx += 1
						local dir = (hIdx % 2 == 0) and -1 or 1
						addAnim("halo", d, dir * (0.35 + hIdx * 0.14), 1.1, hIdx * 1.4, 650)
					elseif d.Name == "ObeliskTip" then
						addAnim("spinY", d, 0.85, 1.4, 0.4, 520)
						makeEmitter(d, {
							Texture = "rbxasset://textures/particles/sparkles_main.dds",
							Color = ColorSequence.new(Color3.fromRGB(255, 230, 120), Color3.fromRGB(160, 220, 255)),
							LightEmission = 1,
							Size = NumberSequence.new({ NumberSequenceKeypoint.new(0, 0), NumberSequenceKeypoint.new(0.35, 0.55), NumberSequenceKeypoint.new(1, 0) }),
							Transparency = NumberSequence.new({ NumberSequenceKeypoint.new(0, 1), NumberSequenceKeypoint.new(0.3, 0.2), NumberSequenceKeypoint.new(1, 1) }),
							Lifetime = NumberRange.new(2, 3.5),
							Speed = NumberRange.new(2, 5),
							SpreadAngle = Vector2.new(180, 180),
							Acceleration = V(0, 1.5, 0),
							Rate = 10,
						}, 320)
					end
				end
			end
		end

		-- CrystalIsle: HeartCrystal levitasiya + spin + bənövşəyi Ki zərrələri
		local cry = sky:FindFirstChild("CrystalIsle")
		if cry then
			local hc = cry:FindFirstChild("HeartCrystal") :: BasePart?
			if hc then
				addAnim("spinY", hc, 0.55, 1.8, 0.2, 520)
				makeEmitter(hc, {
					Texture = "rbxasset://textures/particles/sparkles_main.dds",
					Color = ColorSequence.new(Color3.fromRGB(205, 150, 255), Color3.fromRGB(130, 80, 255)),
					LightEmission = 1,
					Size = NumberSequence.new({ NumberSequenceKeypoint.new(0, 0), NumberSequenceKeypoint.new(0.35, 0.6), NumberSequenceKeypoint.new(1, 0) }),
					Transparency = NumberSequence.new({ NumberSequenceKeypoint.new(0, 1), NumberSequenceKeypoint.new(0.25, 0.2), NumberSequenceKeypoint.new(1, 1) }),
					Lifetime = NumberRange.new(2, 3.6),
					Speed = NumberRange.new(2, 5),
					SpreadAngle = Vector2.new(180, 180),
					Acceleration = V(0, 2.5, 0),
					Rate = 12,
				}, 320)
			end
		end

		-- WaterfallIsle: şəlalə su axını + ağ duman
		local wf = sky:FindFirstChild("WaterfallIsle")
		if wf then
			local fall = wf:FindFirstChild("Waterfall") :: BasePart?
			if fall then
				makeEmitter(fall, {
					Texture = "rbxasset://textures/particles/smoke_main.dds",
					Color = ColorSequence.new(Color3.fromRGB(220, 245, 255), Color3.fromRGB(160, 215, 255)),
					LightInfluence = 0.5,
					Size = NumberSequence.new({ NumberSequenceKeypoint.new(0, 1.8), NumberSequenceKeypoint.new(0.6, 3.5), NumberSequenceKeypoint.new(1, 5.5) }),
					Transparency = NumberSequence.new({ NumberSequenceKeypoint.new(0, 0.85), NumberSequenceKeypoint.new(0.35, 0.55), NumberSequenceKeypoint.new(1, 1) }),
					Lifetime = NumberRange.new(1.8, 3.0),
					Speed = NumberRange.new(6, 12),
					EmissionDirection = Enum.NormalId.Bottom,
					SpreadAngle = Vector2.new(22, 22),
					Acceleration = V(0, -18, 0),
					Rate = 16,
				}, 420)
			end
		end

		-- EmberIsle: lava közləri + müsbət Squash alov
		local emb = sky:FindFirstChild("EmberIsle")
		if emb then
			local lava = emb:FindFirstChild("LavaPool") :: BasePart?
			if lava then
				makeEmitter(lava, {
					Texture = "rbxasset://textures/particles/sparkles_main.dds",
					Color = ColorSequence.new(Color3.fromRGB(255, 210, 90), Color3.fromRGB(255, 70, 20)),
					LightEmission = 1,
					Size = NumberSequence.new({ NumberSequenceKeypoint.new(0, 0.35), NumberSequenceKeypoint.new(1, 0) }),
					Transparency = NumberSequence.new({ NumberSequenceKeypoint.new(0, 0.1), NumberSequenceKeypoint.new(0.7, 0.2), NumberSequenceKeypoint.new(1, 1) }),
					Lifetime = NumberRange.new(1.8, 3.4),
					Speed = NumberRange.new(4, 9),
					EmissionDirection = Enum.NormalId.Right, -- silindrin üstü (+X)
					SpreadAngle = Vector2.new(45, 45),
					Acceleration = V(0, 4, 0),
					Drag = 0.8,
					Rate = 14,
				}, 360)
			end
			local flame = emb:FindFirstChild("Flame") :: BasePart?
			if flame then
				addAnim("bob", flame, 2.2, 0.35, 0.5, 320)
				makeEmitter(flame, {
					Texture = "rbxasset://textures/particles/fire_main.dds",
					Color = ColorSequence.new(Color3.fromRGB(255, 220, 100), Color3.fromRGB(255, 65, 15)),
					LightEmission = 1,
					Squash = NumberSequence.new(0.55), -- hündür alov
					Size = NumberSequence.new({ NumberSequenceKeypoint.new(0, 1.4), NumberSequenceKeypoint.new(1, 0.1) }),
					Transparency = NumberSequence.new({ NumberSequenceKeypoint.new(0, 0.25), NumberSequenceKeypoint.new(1, 1) }),
					Lifetime = NumberRange.new(0.7, 1.3),
					Speed = NumberRange.new(3, 6),
					EmissionDirection = Enum.NormalId.Top,
					SpreadAngle = Vector2.new(15, 15),
					Rate = 12,
				}, 320)
			end
		end

		-- FrostPeak: yumşaq qar dənəcikləri
		local frost = sky:FindFirstChild("FrostPeak")
		if frost then
			local pad = frost:FindFirstChild("ReturnPad") :: BasePart?
			if pad then
				makeEmitter(pad, {
					Texture = "rbxasset://textures/particles/sparkles_main.dds",
					Color = ColorSequence.new(Color3.fromRGB(235, 248, 255)),
					LightInfluence = 0.4,
					Size = NumberSequence.new({ NumberSequenceKeypoint.new(0, 0.28), NumberSequenceKeypoint.new(1, 0.18) }),
					Transparency = NumberSequence.new({ NumberSequenceKeypoint.new(0, 0.9), NumberSequenceKeypoint.new(0.25, 0.15), NumberSequenceKeypoint.new(1, 1) }),
					Lifetime = NumberRange.new(3.5, 5.5),
					Speed = NumberRange.new(1, 2.5),
					EmissionDirection = Enum.NormalId.Top,
					SpreadAngle = Vector2.new(80, 80),
					Acceleration = V(1.8, -0.6, 0.8),
					Rate = 12,
				}, 320)
			end
		end

		-- AncientRuins: üzən Orb
		local ruins = sky:FindFirstChild("AncientRuins")
		if ruins then
			local orb = ruins:FindFirstChild("Orb") :: BasePart?
			if orb then
				addAnim("bob", orb, 1.5, 1.3, 1.1, 400)
			end
		end
	end

	-- 4) InfinityTower: BrazierFire alovu + RoofOrb levitasiyası
	local tower = workspace:FindFirstChild("InfinityTower")
	if tower then
		for i, c in ipairs(tower:GetChildren()) do
			if c:IsA("BasePart") then
				if c.Name == "RoofOrb" then
					addAnim("bob", c, 1.35, 1.2, 0.3, 450)
				elseif c.Name == "BrazierFire" then
					addAnim("bob", c, 2.8, 0.25, i * 1.7, 260)
					makeEmitter(c, {
						Texture = "rbxasset://textures/particles/fire_main.dds",
						Color = ColorSequence.new(Color3.fromRGB(255, 225, 110), Color3.fromRGB(255, 80, 20)),
						LightEmission = 1,
						Squash = NumberSequence.new(0.55),
						Size = NumberSequence.new({ NumberSequenceKeypoint.new(0, 1.6), NumberSequenceKeypoint.new(1, 0.15) }),
						Transparency = NumberSequence.new({ NumberSequenceKeypoint.new(0, 0.2), NumberSequenceKeypoint.new(1, 1) }),
						Lifetime = NumberRange.new(0.6, 1.2),
						Speed = NumberRange.new(3.5, 6.5),
						EmissionDirection = Enum.NormalId.Top,
						SpreadAngle = Vector2.new(14, 14),
						Rate = 14,
					}, 260)
				end
			end
		end
	end

	-- 5) ChampionStatue: PillarOrb1..4 dalğalı levitasiya
	local champ = workspace:FindFirstChild("ChampionStatue")
	if champ then
		for i = 1, 4 do
			local orb = champ:FindFirstChild("PillarOrb" .. i) :: BasePart?
			if orb then
				addAnim("bob", orb, 1.6, 0.75, i * (math.pi * 0.5), 340)
			end
		end
	end

	-- 6) KamiLookout: DomeOrb
	local kami = workspace:FindFirstChild("KamiLookout")
	if kami then
		local domeOrb = kami:FindFirstChild("DomeOrb") :: BasePart?
		if domeOrb then
			addAnim("bob", domeOrb, 1.25, 1.0, 0.7, 420)
		end
	end

	-- 7) Expansion.EventPlaces (GravityDome, KiRift, TournamentArena, RaidCrater)
	local exp = workspace:FindFirstChild("Expansion")
	local ep = exp and exp:FindFirstChild("EventPlaces")
	if ep then
		local gd = ep:FindFirstChild("GravityDome")
		if gd then
			local gr = gd:FindFirstChild("GravityRing", true) :: BasePart?
			if gr then addAnim("spinY", gr, 0.65, 0.3, 0, 320) end
			local ant = gd:FindFirstChild("AntennaTip", true) :: BasePart?
			if ant then addPulse(ant, 3.2, 0.45, 0, 260) end
		end
		local kr = ep:FindFirstChild("KiRift")
		if kr then
			local rIdx = 0
			for _, d in ipairs(kr:GetDescendants()) do
				if d:IsA("BasePart") and d.Name == "RingRune" then
					rIdx += 1
					addPulse(d, 2.6, 0.45, rIdx * 0.55, 280)
				end
			end
		end
		local ta = ep:FindFirstChild("TournamentArena")
		if ta then
			local kIdx = 0
			for _, d in ipairs(ta:GetDescendants()) do
				if d:IsA("BasePart") and (d.Name == "KiOrb" or d.Name == "CornerOrb") then
					kIdx += 1
					addAnim("bob", d, 1.7, 0.65, kIdx * 0.9, 300)
				end
			end
			-- tribunadakı tamaşaçılar növbə ilə yüngülcə tullanır (yalnız yaxında)
			local cIdx = 0
			for _, d in ipairs(ta:GetDescendants()) do
				if d:IsA("BasePart") and d.Name == "Crowd" then
					cIdx += 1
					addAnim("bob", d, 5 + (cIdx % 3) * 0.8, 0.22, cIdx * 2.1, 230)
				end
			end
		end
		local rc = ep:FindFirstChild("RaidCrater")
		if rc then
			local mg = rc:FindFirstChild("MeteorGlow", true) :: BasePart?
			if mg then
				makeEmitter(mg, {
					Texture = "rbxasset://textures/particles/sparkles_main.dds",
					Color = ColorSequence.new(Color3.fromRGB(255, 180, 70), Color3.fromRGB(255, 60, 20)),
					LightEmission = 1,
					Size = NumberSequence.new({ NumberSequenceKeypoint.new(0, 0.35), NumberSequenceKeypoint.new(1, 0) }),
					Transparency = NumberSequence.new({ NumberSequenceKeypoint.new(0, 0.1), NumberSequenceKeypoint.new(1, 1) }),
					Lifetime = NumberRange.new(1.8, 3.2),
					Speed = NumberRange.new(3, 7),
					EmissionDirection = Enum.NormalId.Top,
					SpreadAngle = Vector2.new(40, 40),
					Acceleration = V(0, 3, 0),
					Rate = 10,
				}, 280)
			end
		end
	end

	-- 8) HubSigns: Plaza neon yönləndirici yol xətlərində irəliləyən enerji dalğası
	local signs = workspace:FindFirstChild("HubSigns")
	if signs then
		local post = signs:FindFirstChild("Signpost")
		local topOrb = post and post:FindFirstChild("TopOrb") :: BasePart?
		if topOrb then
			addAnim("bob", topOrb, 1.5, 0.35, 0, 240)
		end
		for _, folder in ipairs(signs:GetChildren()) do
			if folder:IsA("Folder") and folder.Name:sub(1, 5) == "Path_" then
				local idx = 0
				for _, dash in ipairs(folder:GetChildren()) do
					if dash:IsA("BasePart") and dash.Name == "Dash" then
						idx += 1
						-- mənfi faza sürüşməsi: işıq dalğası Plazadan məkana doğru axır
						addPulse(dash, 3.2, 0.28, -idx * 0.65, 220)
					end
				end
			end
		end
	end
end

task.defer(setupLandmarks)

---------------------------------------------------------------- əsas dövr (tək BulkMoveTo)
local moveParts: { BasePart } = {}
local moveCfs: { CFrame } = {}
local wasOn: boolean? = nil
local lastAnim, lastCloud, lastPulse, lastEmit = 0, 0, 0, 0

RunService.PreRender:Connect(function()
	local t = os.clock()
	local on = isEnabled()
	local cam = workspace.CurrentCamera
	local camPos = cam and cam.CFrame.Position or Vector3.zero

	if on ~= wasOn then
		wasOn = on
		if not on then
			table.clear(moveParts)
			table.clear(moveCfs)
			for _, a in anims do
				if a.active and a.part.Parent then
					table.insert(moveParts, a.part)
					table.insert(moveCfs, a.base)
				end
				a.active = false
			end
			for _, cl in clouds do
				if cl.active then
					for i, p in cl.parts do
						if p.Parent then
							table.insert(moveParts, p)
							table.insert(moveCfs, cl.bases[i])
						end
					end
				end
				cl.active = false
			end
			if #moveParts > 0 then
				pcall(workspace.BulkMoveTo, workspace, moveParts, moveCfs, Enum.BulkMoveMode.FireCFrameChanged)
			end
			for _, pu in pulses do
				if pu.active and pu.part.Parent then pu.part.Transparency = pu.baseT end
				pu.active = false
			end
			for _, em in emitters do
				if em.emitter.Parent then em.emitter.Enabled = false end
			end
			return
		end
	end
	if not on then return end

	table.clear(moveParts)
	table.clear(moveCfs)
	local budget = MAX_PARTS_PER_FRAME

	-- 1) Landmark CFrame animasiyaları (~30 Hz)
	if t - lastAnim >= 1 / 30 then
		lastAnim = t
		for i = #anims, 1, -1 do
			local a = anims[i]
			local p = a.part
			if not p.Parent then
				table.remove(anims, i)
				continue
			end
			local dist = (a.pivot - camPos).Magnitude
			local want = dist < a.range and budget > 0
			if want and cam and dist > 45 then
				local _, seen = cam:WorldToViewportPoint(a.pivot)
				want = seen
			end
			if want then
				a.active = true
				budget -= 1
				local cf: CFrame
				if a.kind == "bob" then
					cf = a.base + V(0, math.sin(t * a.speed + a.ph) * a.amp, 0)
				elseif a.kind == "spinY" then
					local dy = math.sin(t * 1.4 + a.ph) * a.amp
					cf = CFrame.new(a.base.Position + V(0, dy, 0)) * CFrame.Angles(0, t * a.speed + a.ph, 0) * a.base.Rotation
				elseif a.kind == "halo" then
					local dy = math.sin(t * 1.1 + a.ph) * a.amp
					local tilt = math.sin(t * 0.7 + a.ph) * 0.08
					cf = CFrame.new(a.base.Position + V(0, dy, 0)) * CFrame.Angles(tilt, t * a.speed + a.ph, tilt * 0.6) * a.base.Rotation
				elseif a.kind == "orbit" then
					local dy = math.sin(t * 1.3 + a.ph) * a.amp
					local pv = a.pivot
					cf = CFrame.new(pv + V(0, dy, 0)) * CFrame.Angles(0, t * a.speed, 0) * CFrame.new(-pv) * a.base
				else
					cf = a.base
				end
				table.insert(moveParts, p)
				table.insert(moveCfs, cf)
			elseif a.active then
				a.active = false
				table.insert(moveParts, p)
				table.insert(moveCfs, a.base)
			end
		end
	end

	-- 2) Səma buludlarının üzməsi (~12 Hz, külək istiqamətində yumşaq dövrə)
	if t - lastCloud >= 1 / 12 then
		lastCloud = t
		for _, cl in clouds do
			if budget >= #cl.parts and (cl.center - camPos).Magnitude < 1400 then
				cl.active = true
				budget -= #cl.parts
				-- dairəvi elliptik sürüşmə (kənarlarda kəskin sıçramadan yumşaq axın)
				local ang = t * (cl.speed * 0.015) + cl.ph
				local off = V(math.sin(ang) * 48, math.sin(t * 0.45 + cl.ph) * cl.bobAmp, math.cos(ang) * 24)
				for i, p in cl.parts do
					if p.Parent then
						table.insert(moveParts, p)
						table.insert(moveCfs, cl.bases[i] + off)
					end
				end
			elseif cl.active then
				cl.active = false
				for i, p in cl.parts do
					if p.Parent then
						table.insert(moveParts, p)
						table.insert(moveCfs, cl.bases[i])
					end
				end
			end
		end
	end

	if #moveParts > 0 then
		pcall(workspace.BulkMoveTo, workspace, moveParts, moveCfs, Enum.BulkMoveMode.FireCFrameChanged)
	end

	-- 3) Neon yol dalğaları və portal runları (~12 Hz)
	if t - lastPulse >= 1 / 12 then
		lastPulse = t
		for i = #pulses, 1, -1 do
			local pu = pulses[i]
			local p = pu.part
			if not p.Parent then
				table.remove(pulses, i)
				continue
			end
			if (pu.pos - camPos).Magnitude < pu.range then
				pu.active = true
				local w = 0.5 + 0.5 * math.sin(t * pu.speed + pu.ph)
				p.Transparency = math.clamp(pu.baseT + (w - 0.5) * pu.amp * 2, 0.05, 0.85)
			elseif pu.active then
				pu.active = false
				p.Transparency = pu.baseT
			end
		end
	end

	-- 4) Landmark particle emitter LOD (saniyədə 1 dəfə)
	if t - lastEmit >= 1.0 then
		lastEmit = t
		for i = #emitters, 1, -1 do
			local em = emitters[i]
			if not em.emitter.Parent then
				table.remove(emitters, i)
				continue
			end
			em.emitter.Enabled = (em.pos - camPos).Magnitude < em.range
		end
	end
end)
