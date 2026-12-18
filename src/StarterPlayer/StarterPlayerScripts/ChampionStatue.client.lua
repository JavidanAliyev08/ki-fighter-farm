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
	bb.Size = UDim2.new(0, 360, 0, 145)
	bb.StudsOffset = V(0, 16, 0)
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

	lbl("Crown", "👑 #1 STRONGEST FIGHTER", GOLD, 0.0, 0.20)
	lbl("FighterLine", "...", Color3.new(1, 1, 1), 0.20, 0.26)
	lbl("OwnerLine", "", RGB(205, 215, 240), 0.46, 0.15)
	lbl("PowerLine", "⚡ Power: 0", RGB(255, 200, 90), 0.62, 0.18)
	lbl("KiLine", "💰 0 Ki/s", RGB(120, 235, 255), 0.81, 0.18)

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

	local varTag = (fvar ~= "" and fvar ~= "Normal") and ("[" .. fvar .. "] ") or ""
	local fLbl = card:FindFirstChild("FighterLine") :: TextLabel?
	local oLbl = card:FindFirstChild("OwnerLine") :: TextLabel?
	local pLbl = card:FindFirstChild("PowerLine") :: TextLabel?
	local kLbl = card:FindFirstChild("KiLine") :: TextLabel?

	if fLbl then fLbl.Text = varTag .. fname .. "  (Lv." .. flv .. ")" end
	if oLbl then oLbl.Text = oname ~= "" and ("Owner: " .. oname) or "" end
	if pLbl then
		local tp = tpow > 0 and ("  •  Team: " .. Config.FormatNumber(math.floor(tpow))) or ""
		pLbl.Text = "⚡ Power: " .. Config.FormatNumber(math.floor(fpow)) .. tp
	end
	if kLbl then
		local tot = tkips > 0 and ("  •  Base: " .. Config.FormatNumber(math.floor(tkips)) .. " Ki/s") or ""
		kLbl.Text = "💰 " .. Config.FormatNumber(math.floor(fkips)) .. " Ki/s" .. tot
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

local function spawnFighter(fid: string, level: number, variant: string)
	destroyLive()
	if fid == "" or not statue or not standSpot then return end

	-- FighterBuilder.Build (client-də FighterLookPatch avtomatik işləyir: mesh baş/saç/aksesuar/aura)
	local ok, model = pcall(function()
		return FighterBuilder.Build(fid, level, CFrame.identity, variant)
	end)
	if not ok or not model or not statue or not statue.Parent or not standSpot then
		if ok and model then model:Destroy() end
		return
	end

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
		Vfx.burst("spark", standSpot.Position + V(0, 14, 0), GOLD_BRIGHT, Vfx.low() and 10 or 24, 1.5, 16)
	end
end

local function onStatueChanged()
	if not statue then return end
	local fid = tostring(statue:GetAttribute("FighterId") or "")
	local flv = tonumber(statue:GetAttribute("FighterLevel")) or 1
	local fvar = tostring(statue:GetAttribute("FighterVariant") or "Normal")
	local key = fid .. "|" .. fvar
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

	for _, attr in ipairs({ "FighterId", "FighterName", "FighterLevel", "FighterVariant", "FighterPower", "FighterKiPS", "OwnerName", "TeamPower", "TotalKiPS" }) do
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
RunService.Heartbeat:Connect(function(dt: number)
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
			Vfx.burst("spark", standSpot.Position + V(0, 14, 0), GOLD_BRIGHT, Vfx.low() and 8 or 18, 1.4, 14)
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
