-- LocalScript: StarterPlayer/StarterPlayerScripts/ChampionStatue.client.lua
-- Xəritənin Capsule Market-ə əks tərəfindəki workspace.ChampionStatue podiumunda
-- bütün bazalar arasından Power Level + Ki/s-i ən yüksək olan XARAKTERİ nəhəng (5.5x) ölçüdə çəkir.
-- Animasiya: Claude-un Shared/FighterRig + Shared/Combat/Styles animasiya paketi (hər fighter öz döyüş stili
--   ilə nəfəs alır, yaxın oyunçuya baxır, dövri PowerUp aura partlayışı edir) + Shared/Vfx.
local Players = game:GetService("Players")
local RunService = game:GetService("RunService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Config = require(Shared:WaitForChild("GameConfig"))
local FighterBuilder = require(Shared:WaitForChild("FighterBuilder"))
local Rig = require(Shared:WaitForChild("FighterRig"))
local Styles = require(Shared:WaitForChild("Combat"):WaitForChild("Styles"))
local Vfx = require(Shared:WaitForChild("Vfx"))
local VisualSettings = require(Shared:WaitForChild("VisualSettings"))
local RankConfig = require(Shared:WaitForChild("RankConfig"))
local TraitConfig = require(Shared:WaitForChild("TraitConfig"))
local WeaponConfig = require(Shared:WaitForChild("WeaponConfig"))
local FarmLifeConfig = require(Shared:WaitForChild("FarmLifeConfig"))

local localPlayer = Players.LocalPlayer
local RGB = Color3.fromRGB
local V = Vector3.new
local clamp, sin = math.clamp, math.sin

local STATUE_SCALE = 7.5 -- nəhəng abidə ölçüsü (~45 stud boy + 12.2 stud podium = ~57 stud)
local ANIM_RANGE = 420
local LOOK_RANGE = 95
local GOLD = RGB(255, 212, 75)
local GOLD_BRIGHT = RGB(255, 240, 160)

local statue: Model? = nil
local standSpot: BasePart? = nil
local currentKey = ""

-- Aktiv nəhəng fighter state-i
local live: {
	model: Model,
	cap: any,
	style: any,
	kiColor: Color3,
	bones: { [string]: CFrame },
	cfs: { CFrame },
	yaw: number,
	pitch: number,
	billboard: BillboardGui?,
	aura: ParticleEmitter?,
	pulseAt: number,
	flexUntil: number,
	nextFlexAt: number,
	fx: any,
}? = nil

local function destroyLive()
	if live then
		if live.model and live.model.Parent then
			live.model:Destroy()
		end
		live = nil
	end
end

local function makeBillboard(parent: BasePart): BillboardGui
	local bb = Instance.new("BillboardGui")
	bb.Name = "ChampionHeader"
	bb.Adornee = parent
	-- stud ölçüsü: kart heykəllə birgə miqyaslanır, yaxından baxanda başı örtmür
	bb.Size = UDim2.fromScale(30, 14)
	bb.StudsOffset = V(0, 17, 0)
	bb.MaxDistance = 380
	bb.AlwaysOnTop = false
	bb.LightInfluence = 0

	local frame = Instance.new("Frame")
	frame.Name = "Card"
	frame.Size = UDim2.fromScale(1, 1)
	frame.BackgroundColor3 = RGB(14, 16, 28)
	frame.BackgroundTransparency = 0.18
	frame.Parent = bb

	local corner = Instance.new("UICorner")
	corner.CornerRadius = UDim.new(0, 14)
	corner.Parent = frame

	local stroke = Instance.new("UIStroke")
	stroke.Color = GOLD
	stroke.Thickness = 2.5
	stroke.Parent = frame

	local pad = Instance.new("UIPadding")
	pad.PaddingTop = UDim.new(0, 6)
	pad.PaddingBottom = UDim.new(0, 6)
	pad.PaddingLeft = UDim.new(0, 10)
	pad.PaddingRight = UDim.new(0, 10)
	pad.Parent = frame

	local function lbl(name: string, text: string, color: Color3, yPos: number, ySize: number): TextLabel
		local t = Instance.new("TextLabel")
		t.Name = name
		t.BackgroundTransparency = 1
		t.Position = UDim2.fromScale(0, yPos)
		t.Size = UDim2.fromScale(1, ySize)
		t.Font = Enum.Font.FredokaOne
		t.TextScaled = true
		t.Text = text
		t.TextColor3 = color
		local s = Instance.new("UIStroke")
		s.Thickness = 1.8
		s.Color = RGB(8, 8, 14)
		s.Parent = t
		t.Parent = frame
		return t
	end

	lbl("Crown", "👑 #1 STRONGEST FIGHTER", GOLD, 0.0, 0.16)
	lbl("FighterLine", "...", Color3.new(1, 1, 1), 0.16, 0.21)
	lbl("GradeLine", "", Color3.new(1, 1, 1), 0.37, 0.15).RichText = true
	lbl("OwnerLine", "", RGB(205, 215, 240), 0.52, 0.13)
	lbl("PowerLine", "⚡ Power: 0", RGB(255, 200, 90), 0.66, 0.16)
	lbl("KiLine", "💰 0 Ki/s", RGB(120, 235, 255), 0.83, 0.16)

	bb.Parent = parent
	return bb
end

local function updateBillboard()
	if not live or not live.billboard or not statue then return end
	local card = live.billboard:FindFirstChild("Card")
	if not card then return end

	local fname = tostring(statue:GetAttribute("FighterName") or "")
	local flv = tonumber(statue:GetAttribute("FighterLevel")) or 1
	local fvar = tostring(statue:GetAttribute("FighterVariant") or "Normal")
	local fpow = tonumber(statue:GetAttribute("FighterPower")) or 0
	local fkips = tonumber(statue:GetAttribute("FighterKiPS")) or 0
	local oname = tostring(statue:GetAttribute("OwnerName") or "")
	local tpow = tonumber(statue:GetAttribute("TeamPower")) or 0
	local tkips = tonumber(statue:GetAttribute("TotalKiPS")) or 0

	local vdef = Config.VariantById[fvar]
	local varTag = (vdef and fvar ~= "Normal") and ("[" .. fvar .. "] ") or ""
	local fLbl = card:FindFirstChild("FighterLine") :: TextLabel?
	local oLbl = card:FindFirstChild("OwnerLine") :: TextLabel?
	local pLbl = card:FindFirstChild("PowerLine") :: TextLabel?
	local kLbl = card:FindFirstChild("KiLine") :: TextLabel?

	if fLbl then
		fLbl.Text = varTag .. fname .. "  (Lv." .. flv .. ")"
		fLbl.TextColor3 = vdef and fvar ~= "Normal" and vdef.color or Color3.new(1, 1, 1)
	end
	-- Grade (rank) • Trait • Silah • Zenkai • Mutasiya: hər biri öz rəngində
	local gLbl = card:FindFirstChild("GradeLine") :: TextLabel?
	if gLbl then
		local function hex(c: Color3) return string.format("#%02X%02X%02X", c.R * 255, c.G * 255, c.B * 255) end
		local parts = {}
		local r = RankConfig.ById[statue:GetAttribute("FighterRank") or "E"]
		if r then table.insert(parts, ('<font color="%s">Grade %s</font>'):format(hex(r.color), r.id)) end
		local tr = TraitConfig.Get(statue:GetAttribute("FighterTrait"))
		if tr then table.insert(parts, ('<font color="%s">%s %s</font>'):format(hex(TraitConfig.TierColor(tr.id)), tr.icon or "🔮", tr.name)) end
		local w = WeaponConfig.Get(statue:GetAttribute("FighterWeapon"))
		if w then table.insert(parts, ('<font color="%s">⚔ %s</font>'):format(hex(WeaponConfig.TierColor(w.id)), w.name)) end
		local zk = tonumber(statue:GetAttribute("FighterZk")) or 0
		if zk > 0 then table.insert(parts, ('<font color="#FFC846">Z+%d</font>'):format(zk)) end
		local mu = FarmLifeConfig.MutById[statue:GetAttribute("FighterMut") or ""]
		if mu then table.insert(parts, ('<font color="%s">%s %s</font>'):format(hex(mu.color), mu.icon, mu.name)) end
		gLbl.Text = table.concat(parts, "  •  ")
	end
	if oLbl then oLbl.Text = oname ~= "" and ("Owner: " .. oname) or "" end
	if pLbl then
		local tp = tpow > 0 and ("  •  Team: " .. Config.FormatNumber(math.floor(tpow))) or ""
		pLbl.Text = "⚡ Power: " .. Config.FormatNumber(math.floor(fpow)) .. tp
	end
	if kLbl then
		-- rəqəmlər sahibin Ki səviyyəsi ilə (statue atributu KiTierMult)
		local tot = tkips > 0 and ("  •  Base: " .. Config.FormatKi(math.floor(tkips), statue) .. " Ki/s") or ""
		kLbl.Text = "💰 " .. Config.FormatKi(math.floor(fkips), statue) .. " Ki/s" .. tot
	end
end

local function attachAura(parent: BasePart, kiColor: Color3): ParticleEmitter
	local pe = Instance.new("ParticleEmitter")
	pe.Name = "ChampionStatueAura"
	pe.Texture = "rbxasset://textures/particles/fire_main.dds"
	pe.Color = ColorSequence.new({
		ColorSequenceKeypoint.new(0, GOLD_BRIGHT),
		ColorSequenceKeypoint.new(0.45, kiColor),
		ColorSequenceKeypoint.new(1, GOLD),
	})
	pe.Size = NumberSequence.new({
		NumberSequenceKeypoint.new(0, 4.5),
		NumberSequenceKeypoint.new(0.55, 7.2),
		NumberSequenceKeypoint.new(1, 1.5),
	})
	pe.Transparency = NumberSequence.new({
		NumberSequenceKeypoint.new(0, 0.86),
		NumberSequenceKeypoint.new(0.3, 0.58),
		NumberSequenceKeypoint.new(1, 1),
	})
	pe.Squash = NumberSequence.new(0.55) -- müsbət Squash: hündür şaquli alov
	pe.Lifetime = NumberRange.new(0.85, 1.35)
	pe.Rate = Vfx.low() and 8 or 18
	pe.Speed = NumberRange.new(7, 13)
	pe.SpreadAngle = Vector2.new(16, 16)
	pe.EmissionDirection = Enum.NormalId.Top
	pe.LightEmission = 0.85
	pe.LightInfluence = 0
	pe.LockedToPart = true
	pe.Parent = parent
	return pe
end

-- Variant / mutasiya effektləri (heykəl ölçüsündə). Hamısı modelin içindədir: model silinəndə gedir.
-- Rig.Capture-dan SONRA əlavə olunur, ona görə BulkMoveTo onları tərpətmir (zəmin halqaları yerində qalır).
local SPARK = "rbxasset://textures/particles/sparkles_main.dds"
local SMOKE = "rbxasset://textures/particles/smoke_main.dds"
local FIRE = "rbxasset://textures/particles/fire_main.dds"

local function emit(parent: Instance, props): ParticleEmitter
	local pe = Instance.new("ParticleEmitter")
	pe.LightInfluence = 0
	for k, v in props do (pe :: any)[k] = v end
	if Vfx.low() then pe.Rate = math.max(1, pe.Rate * 0.45) end
	pe.Parent = parent
	return pe
end

local function ringPart(model: Model, cf: CFrame, d: number, color: Color3, transparency: number): BasePart
	local p = Instance.new("Part")
	p.Name = "StatueFxRing"
	p.Shape = Enum.PartType.Cylinder
	p.Size = V(0.2, d, d)
	p.CFrame = cf * CFrame.Angles(0, 0, math.pi / 2)
	p.Material = Enum.Material.Neon
	p.Color = color
	p.Transparency = transparency
	p.Anchored, p.CanCollide, p.CanTouch, p.CanQuery, p.CastShadow = true, false, false, false, false
	p.Parent = model
	return p
end

local function buildVariantFx(model: Model, torso: BasePart, variant: string, mutId: string?)
	local fx = { spin = {}, flicker = {} }
	local v = Config.VariantById[variant]
	local base = standSpot.CFrame * CFrame.new(0, 0.35, 0)
	local seq = NumberSequence.new
	if v and variant ~= "Normal" then
		local c = v.color
		local hl = Instance.new("Highlight")
		hl.Name = "StatueVariantHL"
		hl.DepthMode = Enum.HighlightDepthMode.Occluded
		hl.OutlineColor = c
		hl.FillColor = c
		hl.Parent = model
		local light = Instance.new("PointLight")
		light.Color = c
		light.Shadows = false
		light.Parent = torso
		if variant == "Shiny" then
			-- ağ-qızılı parıltı: bütün bədəndə ulduzcuqlar yanıb-sönür
			hl.FillTransparency, hl.OutlineTransparency = 0.9, 0.35
			light.Brightness, light.Range = 2, 40
			emit(torso, { Texture = SPARK, Color = ColorSequence.new(Color3.new(1, 1, 1), c), Size = seq({ NumberSequenceKeypoint.new(0, 0), NumberSequenceKeypoint.new(0.3, 3), NumberSequenceKeypoint.new(1, 0) }),
				Lifetime = NumberRange.new(0.6, 1.1), Rate = 26, Speed = NumberRange.new(1, 3), SpreadAngle = Vector2.new(180, 180), LightEmission = 1, Rotation = NumberRange.new(0, 360) })
			emit(torso, { Shape = Enum.ParticleEmitterShape.Box, ShapeStyle = Enum.ParticleEmitterShapeStyle.Volume, Texture = SPARK, Color = ColorSequence.new(c),
				Size = seq(1.2, 0), Lifetime = NumberRange.new(1.5, 2.5), Rate = 14, Speed = NumberRange.new(2, 5), EmissionDirection = Enum.NormalId.Top, LightEmission = 1 })
			table.insert(fx.spin, { part = ringPart(model, base, 30, c, 0.45), speed = 0.4, base = base })
		elseif variant == "Golden" then
			-- qızılı: parlaq qızıl üzlük, yuxarı qalxan qızıl lopalar, güclü işıq, iki fırlanan halqa
			hl.FillTransparency, hl.OutlineTransparency = 0.55, 0.15
			light.Brightness, light.Range = 4, 55
			emit(torso, { Shape = Enum.ParticleEmitterShape.Cylinder, Texture = SPARK, Color = ColorSequence.new(RGB(255, 246, 190), c),
				Size = seq({ NumberSequenceKeypoint.new(0, 2.4), NumberSequenceKeypoint.new(1, 0) }), Lifetime = NumberRange.new(1.6, 2.6), Rate = 30,
				Speed = NumberRange.new(6, 12), EmissionDirection = Enum.NormalId.Top, LightEmission = 1, Rotation = NumberRange.new(0, 360), RotSpeed = NumberRange.new(-90, 90) })
			emit(torso, { Texture = FIRE, Color = ColorSequence.new(c), Size = seq({ NumberSequenceKeypoint.new(0, 9), NumberSequenceKeypoint.new(1, 2) }),
				Transparency = seq({ NumberSequenceKeypoint.new(0, 0.8), NumberSequenceKeypoint.new(1, 1) }), Lifetime = NumberRange.new(0.8, 1.2), Rate = 10,
				Speed = NumberRange.new(8, 14), EmissionDirection = Enum.NormalId.Top, Squash = seq(0.6), LightEmission = 0.9 })
			table.insert(fx.spin, { part = ringPart(model, base, 34, c, 0.3), speed = 0.6, base = base })
			table.insert(fx.spin, { part = ringPart(model, base * CFrame.new(0, 0.15, 0), 24, GOLD_BRIGHT, 0.4), speed = -0.9, base = base * CFrame.new(0, 0.15, 0) })
		elseif variant == "Corrupted" then
			-- pozulmuş: qara-qırmızı tüstü, qırmızı çatırtılar, titrəyən qan rəngli işıq
			hl.FillColor = RGB(40, 0, 15)
			hl.FillTransparency, hl.OutlineTransparency = 0.5, 0.1
			light.Brightness, light.Range = 3, 45
			emit(torso, { Texture = SMOKE, Color = ColorSequence.new(RGB(30, 0, 10), c), Size = seq({ NumberSequenceKeypoint.new(0, 7), NumberSequenceKeypoint.new(1, 18) }),
				Transparency = seq({ NumberSequenceKeypoint.new(0, 0.4), NumberSequenceKeypoint.new(1, 1) }), Lifetime = NumberRange.new(2, 3.2), Rate = 20,
				Speed = NumberRange.new(3, 7), SpreadAngle = Vector2.new(60, 60), EmissionDirection = Enum.NormalId.Top, Rotation = NumberRange.new(0, 360), RotSpeed = NumberRange.new(-30, 30) })
			emit(torso, { Texture = SPARK, Color = ColorSequence.new(RGB(255, 60, 90)), Size = seq({ NumberSequenceKeypoint.new(0, 3.5), NumberSequenceKeypoint.new(1, 0) }),
				Lifetime = NumberRange.new(0.12, 0.25), Rate = 22, Speed = NumberRange.new(20, 34), SpreadAngle = Vector2.new(180, 180), LightEmission = 1,
				Squash = seq(0.8) })
			table.insert(fx.flicker, { light = light, base = 3 })
			table.insert(fx.spin, { part = ringPart(model, base, 32, RGB(120, 0, 30), 0.35), speed = -0.35, base = base })
		elseif variant == "Cosmic" then
			-- kosmik: bənövşəyi qalaktika, bədən ətrafında fırlanan ulduzlar, ulduz tozlu halqa
			hl.FillTransparency, hl.OutlineTransparency = 0.6, 0.05
			light.Brightness, light.Range = 4, 60
			emit(torso, { Shape = Enum.ParticleEmitterShape.Sphere, ShapeStyle = Enum.ParticleEmitterShapeStyle.Surface, Texture = SPARK,
				Color = ColorSequence.new({ ColorSequenceKeypoint.new(0, RGB(120, 200, 255)), ColorSequenceKeypoint.new(0.5, c), ColorSequenceKeypoint.new(1, RGB(255, 120, 220)) }),
				Size = seq({ NumberSequenceKeypoint.new(0, 0), NumberSequenceKeypoint.new(0.4, 2.6), NumberSequenceKeypoint.new(1, 0) }), Lifetime = NumberRange.new(2, 3),
				Rate = 34, Speed = NumberRange.new(0.5, 2), LightEmission = 1, Rotation = NumberRange.new(0, 360), RotSpeed = NumberRange.new(-120, 120) })
			emit(torso, { Texture = SMOKE, Color = ColorSequence.new(RGB(70, 30, 160), RGB(30, 60, 170)), Size = seq({ NumberSequenceKeypoint.new(0, 10), NumberSequenceKeypoint.new(1, 20) }),
				Transparency = seq({ NumberSequenceKeypoint.new(0, 0.75), NumberSequenceKeypoint.new(1, 1) }), Lifetime = NumberRange.new(2.5, 3.5), Rate = 6,
				Speed = NumberRange.new(1, 3), SpreadAngle = Vector2.new(180, 180), LightEmission = 0.6, Rotation = NumberRange.new(0, 360), RotSpeed = NumberRange.new(-20, 20) })
			table.insert(fx.spin, { part = ringPart(model, base, 38, c, 0.35), speed = 0.25, base = base })
			table.insert(fx.spin, { part = ringPart(model, base * CFrame.new(0, 0.15, 0), 28, RGB(120, 200, 255), 0.5), speed = -0.5, base = base * CFrame.new(0, 0.15, 0) })
			table.insert(fx.flicker, { light = light, base = 4, slow = true })
		end
	end
	-- mutasiya: öz rəngində qalxan hissəciklər (pad-dakı MutationFX-in heykəl ölçüsü)
	local mu = mutId and FarmLifeConfig.MutById[mutId]
	if mu then
		emit(torso, { Texture = mu.id == "Charged" and SPARK or FIRE, Color = ColorSequence.new(mu.color), Size = seq({ NumberSequenceKeypoint.new(0, 3), NumberSequenceKeypoint.new(1, 0) }),
			Transparency = seq({ NumberSequenceKeypoint.new(0, 0.3), NumberSequenceKeypoint.new(1, 1) }), Lifetime = NumberRange.new(1, 1.6), Rate = 12,
			Speed = NumberRange.new(5, 9), SpreadAngle = Vector2.new(40, 40), EmissionDirection = Enum.NormalId.Top, LightEmission = 0.8 })
	end
	return fx
end

local function spawnFighter(fid: string, level: number, variant: string)
	destroyLive()
	if fid == "" or not statue or not standSpot then return end

	-- FighterBuilder.Build (client-də FighterLookPatch avtomatik işləyir: mesh baş/saç/aksesuar/aura)
	local ok, model = pcall(function()
		local a = statue:GetAttribute("FighterKiId")
		local evo = { kiId = a, kiMult = statue:GetAttribute("FighterKiMult"), evoP = statue:GetAttribute("FighterEvoP") }
		return FighterBuilder.Build(fid, level, CFrame.identity, variant, statue:GetAttribute("FighterRank"), statue:GetAttribute("FighterZk"),
			statue:GetAttribute("FighterWeapon"), nil, statue:GetAttribute("FighterTrait"), evo)
	end)
	if not ok or not model or not statue or not statue.Parent or not standSpot then
		if ok and model then model:Destroy() end
		return
	end

	-- FighterIdle bu modeli də animasiya etməsin: iki döngü eyni hissələri hər kadr çəkirdi -> heykəl titrəyirdi
	game:GetService("CollectionService"):RemoveTag(model, "KFF_Fighter")

	-- Adi pad-ın kiçik "Info" billboard-unu sil, bütün hissələri fizikasız et
	for _, d in ipairs(model:GetDescendants()) do
		if d:IsA("BillboardGui") then
			d:Destroy()
		elseif d:IsA("BasePart") then
			d.Anchored = true
			d.CanCollide = false
			d.CanTouch = false
			d.CanQuery = false
			d.Massless = true
		end
	end

	-- Modeli əvvəl nəhəng ölçüyə böyüt və StandSpot-a oturt, sonra Rig.Capture ilə tut (bütün hissələr dəqiq yerində qalır)
	model.Name = "KFF_ChampionFighter"
	model:ScaleTo(STATUE_SCALE)
	model:PivotTo(standSpot.CFrame)
	model.Parent = statue

	local cap = Rig.Capture(model)
	if not cap then
		cap = { base = model:GetPivot(), scale = model:GetScale(), parts = {}, rels = {}, bones = {}, known = {} }
		Rig.AddParts(cap, model)
	end

	-- Baş hissəni tap (BillboardGui üçün)
	local headPart = (model:FindFirstChild("Head", true) or model.PrimaryPart or model:FindFirstChildWhichIsA("BasePart", true)) :: BasePart?
	local torsoPart = (model:FindFirstChild("Torso", true) or model:FindFirstChild("Chest", true) or headPart) :: BasePart?
	local kiColor = (model:GetAttribute("KiColor") :: Color3?) or GOLD
	local vdef = Config.VariantById[variant]
	if vdef and variant ~= "Normal" then kiColor = kiColor:Lerp(vdef.color, 0.65) end -- aura variant rənginə çalır

	local bb = headPart and makeBillboard(headPart) or nil
	local aura = torsoPart and attachAura(torsoPart, kiColor) or nil

	local now = os.clock()
	live = {
		model = model,
		cap = cap,
		style = Styles.Of(fid),
		kiColor = kiColor,
		bones = {},
		cfs = table.create(#cap.parts),
		yaw = 0,
		pitch = 0,
		billboard = bb,
		aura = aura,
		pulseAt = now,
		flexUntil = 0,
		nextFlexAt = now + 5.5,
		fx = torsoPart and buildVariantFx(model, torsoPart, variant, statue:GetAttribute("FighterMut")) or { spin = {}, flicker = {} },
	}

	updateBillboard()

	-- İlk kadrı dərhal tətbiq et
	local pose = Styles.Pose(live.style, now, 0, false)
	local bones = Rig.Solve(pose, live.bones)
	Rig.Frames(cap, bones, live.cfs)
	workspace:BulkMoveTo(cap.parts, live.cfs, Enum.BulkMoveMode.FireCFrameChanged)

	local fxOn = VisualSettings.Get("WorldFX") ~= false
	if fxOn then
		Vfx.groundRing(standSpot.Position + V(0, 0.4, 0), kiColor, 20, 0.85, 1.1)
		Vfx.burst("spark", standSpot.Position + V(0, 14, 0), GOLD_BRIGHT, Vfx.low() and 10 or 24, 1.5)
	end
end

local function onStatueChanged()
	if not statue then return end
	local fid = tostring(statue:GetAttribute("FighterId") or "")
	local flv = tonumber(statue:GetAttribute("FighterLevel")) or 1
	local fvar = tostring(statue:GetAttribute("FighterVariant") or "Normal")
	local key = table.concat({ fid, fvar, tostring(statue:GetAttribute("FighterRank")), tostring(statue:GetAttribute("FighterTrait")),
		tostring(statue:GetAttribute("FighterWeapon")), tostring(statue:GetAttribute("FighterZk")), tostring(statue:GetAttribute("FighterMut")),
		tostring(statue:GetAttribute("FighterEvoP")) }, "|")
	if key ~= currentKey then
		currentKey = key
		spawnFighter(fid, flv, fvar)
	else
		updateBillboard()
	end
end

local function bindStatue(m: Model)
	statue = m
	standSpot = m:WaitForChild("StandSpot", 10) :: BasePart?
	if not standSpot then return end

	for _, attr in ipairs({ "FighterId", "FighterName", "FighterLevel", "FighterVariant", "FighterPower", "FighterKiPS", "OwnerName", "TeamPower", "TotalKiPS",
		"FighterRank", "FighterTrait", "FighterWeapon", "FighterZk", "FighterMut", "FighterEvoP", "KiTierMult" }) do
		m:GetAttributeChangedSignal(attr):Connect(onStatueChanged)
	end
	onStatueChanged()
end

task.spawn(function()
	local m = workspace:WaitForChild("ChampionStatue", 120)
	if m and m:IsA("Model") then
		bindStatue(m)
	end
end)

workspace.ChildAdded:Connect(function(child)
	if child.Name == "ChampionStatue" and child:IsA("Model") then
		currentKey = ""
		bindStatue(child)
	end
end)

-- Claude-un FighterRig + Combat/Styles animasiya döngüsü
RunService.PreRender:Connect(function(dt: number)
	if not live or not live.model.Parent or not standSpot then return end

	local cam = workspace.CurrentCamera
	local camPos = cam and cam.CFrame.Position or standSpot.Position
	local dist = (standSpot.Position - camPos).Magnitude
	local fxOn = VisualSettings.Get("WorldFX") ~= false

	if live.aura then
		live.aura.Enabled = fxOn and dist < ANIM_RANGE
	end
	if dist > ANIM_RANGE then return end

	local now = os.clock()
	-- zəmin halqaları nəfəs alır (ölçü + şəffaflıq dalğası; simmetrik halqanı fırlatmaq görünmür)
	for _, sp in live.fx.spin do
		sp.t0 = sp.t0 or sp.part.Transparency
		sp.d = sp.d or sp.part.Size.Y
		local w = 0.5 + 0.5 * sin(now * math.abs(sp.speed) * 4 + (sp.speed < 0 and math.pi or 0))
		sp.part.Transparency = clamp(sp.t0 + 0.25 * w, 0, 1)
		sp.part.Size = V(0.2, sp.d * (1 + 0.05 * w), sp.d * (1 + 0.05 * w))
	end
	for _, fl in live.fx.flicker do
		fl.light.Brightness = fl.slow and fl.base * (0.75 + 0.25 * sin(now * 1.7)) or fl.base * (math.random() < 0.12 and 0.2 or 0.85 + 0.15 * sin(now * 23))
	end
	local feet = standSpot.CFrame

	-- Yaxın oyunçuya baxış
	local yawT, pitchT = sin(now * 0.35) * 0.28, -0.05
	local myHead = localPlayer.Character and localPlayer.Character:FindFirstChild("Head") :: BasePart?
	if myHead and (myHead.Position - feet.Position).Magnitude < LOOK_RANGE then
		local lp = feet:PointToObjectSpace(myHead.Position) - V(0, 5.5 * STATUE_SCALE, 0)
		yawT = clamp(math.atan2(-lp.X, -lp.Z), -0.85, 0.85)
		pitchT = clamp(math.atan2(lp.Y, math.sqrt(lp.X * lp.X + lp.Z * lp.Z)), -0.38, 0.22)
	end
	local k = 1 - math.exp(-4 * dt)
	live.yaw += (yawT - live.yaw) * k
	live.pitch += (pitchT - live.pitch) * k

	-- Styles.Pose: hər fighter-in öz döyüş stili (Divine / Powerhouse / Brawler / KiMaster / ...)
	local p = Styles.Pose(live.style, now, 0, false)
	p.head = (p.head or Vector3.zero) + V(live.pitch * 0.75, live.yaw * 0.7, 0)
	p.chest = (p.chest or Vector3.zero) + V(0, live.yaw * 0.16, 0)

	-- Dövri PowerUp güc yığma animasiyası (hər ~8-12 saniyədən bir)
	if now >= live.nextFlexAt then
		live.flexUntil = now + 2.4
		live.nextFlexAt = now + 9 + math.random() * 4
		if fxOn and dist < 200 then
			Vfx.groundRing(standSpot.Position + V(0, 0.4, 0), live.kiColor, 19, 0.75, 0.95)
			Vfx.burst("spark", standSpot.Position + V(0, 14, 0), GOLD_BRIGHT, Vfx.low() and 8 or 18, 1.4)
		end
	end
	if now < live.flexUntil then
		local u = 1 - (live.flexUntil - now) / 2.4
		local env = sin(u * math.pi)
		local vib = sin(now * 32) * 0.03 * env
		p.chest = (p.chest or Vector3.zero) + V(-0.18 * env, 0, vib)
		p.head = (p.head or Vector3.zero) + V(-0.22 * env, 0, 0)
		p.uaR = V(0.35, 0, 0.75):Lerp(p.uaR or Vector3.zero, 1 - env)
		p.uaL = V(0.35, 0, -0.75):Lerp(p.uaL or Vector3.zero, 1 - env)
		p.laR = V(1.35, 0, -0.15):Lerp(p.laR or Vector3.zero, 1 - env)
		p.laL = V(1.35, 0, 0.15):Lerp(p.laL or Vector3.zero, 1 - env)
	end

	local cap = live.cap
	local bones = Rig.Solve(p, live.bones)
	Rig.Frames(cap, bones, live.cfs)
	workspace:BulkMoveTo(cap.parts, live.cfs, Enum.BulkMoveMode.FireCFrameChanged)
end)
