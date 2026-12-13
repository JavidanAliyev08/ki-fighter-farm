-- LocalScript: StarterPlayer/StarterPlayerScripts/LegendarySquad
-- Legendary boss döyüşündə hər döyüşən oyunçunun pad fighterləri onun yanında ƏSGƏR kimi gəzir və bossa hücum edir:
--   * formasiya: sahibinin ətrafında yarımdairə, üzü bossa; qaçanda ayaqlar addımlayır
--   * hücumlar: Ki partlayışı (əldən bossa uçan kürə) və Rush (bossa atılıb yumruq seriyası, geri qayıdış)
--   * boss onlara toxunmur (yalnız görüntü); real zərəri server hesablayır (LegendaryFight: boss gücü × DPS)
-- Siyahı: oyunçu atributu "LegendarySquad" (JSON, server). Öz əsgərlərin: C.SquadOwn, digərlərininki: C.SquadOther.
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local CollectionService = game:GetService("CollectionService")
local HttpService = game:GetService("HttpService")

local player = Players.LocalPlayer
local Shared = ReplicatedStorage:WaitForChild("Shared")
local Builder = require(Shared:WaitForChild("FighterBuilder"))
local FRig = require(Shared:WaitForChild("FighterRig"))
local C = require(Shared:WaitForChild("LegendaryBossConfig"))
local CombatFx = require(Shared:WaitForChild("CombatFx"))

local V = Vector3.new
local HAND_R = V(1.33, 2.3, -0.1)
local HAND_L = V(-1.33, 2.3, -0.1)
local SCALE = 0.85
local SPREAD = { -40, 40, -75, 75, -110, 110 } -- bossa baxan istiqamətə görə bucaqlar
local rng = Random.new()

local folder = Instance.new("Folder")
folder.Name = "_LegendarySquad"
folder.Parent = workspace

local squads = {} -- [Player] = { json, soldiers = { ... } }
local shots = {} -- uçan Ki kürələri

local function ease(x: number): number
	x = math.clamp(x, 0, 1)
	return x * x * (3 - 2 * x)
end
local function pulse(u: number, a: number, b: number): number
	if u <= a or u >= b then return 0 end
	return math.sin((u - a) / (b - a) * math.pi)
end

-- Bu skript həm Broly (LegendaryState), həm də Goku Black (BlackGokuState) döyüşündə əsgərləri çəkir
local function stateOf(p: Player): string?
	if p:GetAttribute("BlackGokuState") == "Fight" then return "Fight" end
	return p:GetAttribute("LegendaryState")
end

local function findAnchor(): BasePart?
	local a, b
	if player:GetAttribute("BlackGokuState") == "Fight" then
		a = workspace:FindFirstChild("BlackGokuArena")
		b = a and a:FindFirstChild("BlackGokuBoss")
	else
		a = workspace:FindFirstChild("LegendaryArena")
		b = a and a:FindFirstChild("LegendaryBoss")
	end
	local p = b and b:FindFirstChild("Anchor")
	return p and p:IsA("BasePart") and p or nil
end

local function fxPart(color: Color3, size: Vector3, cf: CFrame, shape: Enum.PartType?): Part
	local p = Instance.new("Part")
	p.Anchored = true
	p.CanCollide = false
	p.CanQuery = false
	p.CanTouch = false
	p.CastShadow = false
	p.Material = Enum.Material.Neon
	p.Shape = shape or Enum.PartType.Ball
	p.Color = color
	p.Size = size
	p.CFrame = cf
	p.Parent = folder
	return p
end

-- bossa dəyən zərbənin parıltısı (rage-də ağ/qırmızı "immune" qığılcımı)
local function hitFlash(pos: Vector3, color: Color3, immune: boolean)
	-- sparks + camera-facing ring (immune: few dull grey sparks)
	CombatFx.sparks(pos, immune and Color3.fromRGB(150, 150, 160) or color, immune and 3 or 7)
	if not immune then CombatFx.impactRing(pos, color, 4.5) end
	local p = fxPart(immune and Color3.fromRGB(255, 230, 230) or color, V(1, 1, 1), CFrame.new(pos))
	p.Transparency = 0.1
	local t0 = os.clock()
	local conn
	conn = RunService.RenderStepped:Connect(function()
		local k = (os.clock() - t0) / 0.25
		if k >= 1 or not p.Parent then
			conn:Disconnect()
			p:Destroy()
			return
		end
		local d = (immune and 2 or 3.2) * (0.4 + k)
		p.Size = V(d, d, d)
		p.Transparency = 0.1 + 0.9 * k
	end)
end

---------------------------------------------------------------- əsgər qurmaq
local function buildSoldier(e)
	local ok, m = pcall(Builder.Build, e.id, e.level, CFrame.new(), e.variant, e.rank, e.zk, e.weapon)
	if not ok or not m then return nil end
	CollectionService:RemoveTag(m, "KFF_Fighter") -- FighterIdle / AuraFX bunu idarə etməsin
	local info = m:FindFirstChild("Info")
	if info then info:Destroy() end
	m:ScaleTo(m:GetScale() * SCALE)
	m:PivotTo(CFrame.new())
	for _, d in ipairs(m:GetDescendants()) do
		if d:IsA("BasePart") then
			d.CanCollide = false
			d.CanQuery = false
			d.CanTouch = false
		end
	end
	m.Parent = folder
	local cap = FRig.Capture(m)
	local s = { model = m, cap = cap, solved = {}, cfs = {}, base = nil, ki = m:GetAttribute("KiColor") or Color3.fromRGB(120, 200, 255),
		nextAct = os.clock() + rng:NextNumber(0.5, 2.5), ph = rng:NextNumber(0, 6.28), extras = {}, rels = {} }
	-- sümüksüz hissələr (aura, variant halqası, kök) bazaya bərkidilir
	local known = cap and cap.known or {}
	for _, d in ipairs(m:GetDescendants()) do
		if d:IsA("BasePart") and not known[d] then
			table.insert(s.extras, d)
			table.insert(s.rels, d.CFrame)
		end
	end
	return s
end

local function destroySquad(p: Player)
	local sq = squads[p]
	if not sq then return end
	for _, s in ipairs(sq.soldiers) do
		if s.model then s.model:Destroy() end
	end
	squads[p] = nil
end

local function ensureSquad(p: Player)
	local json = p:GetAttribute("LegendarySquad")
	local sq = squads[p]
	if sq and sq.json == json then return sq end
	destroySquad(p)
	local ok, list = pcall(HttpService.JSONDecode, HttpService, json or "[]")
	if not ok or type(list) ~= "table" then list = {} end
	local limit = p == player and C.SquadOwn or C.SquadOther
	sq = { json = json, soldiers = {} }
	for i = 1, math.min(#list, limit) do
		local s = buildSoldier(list[i])
		if s then
			s.slot = i
			table.insert(sq.soldiers, s)
		end
	end
	squads[p] = sq
	return sq
end

---------------------------------------------------------------- pozalar
local function runPose(pose, t: number, speed: number, ph: number)
	if speed < 1.5 then return end
	local k = math.clamp(speed / 14, 0, 1)
	local w = math.sin(t * 13 + ph)
	pose.fR += V(0, math.max(0, w) * 0.5 * k, w * 0.7 * k)
	pose.fL += V(0, math.max(0, -w) * 0.5 * k, -w * 0.7 * k)
	pose.chest += V(-0.25 * k, 0, 0)
	pose.uaR += V(-w * 0.5 * k, 0, 0)
	pose.uaL += V(w * 0.5 * k, 0, 0)
end

local function blastPose(pose, u: number)
	local k = pulse(u, 0, 0.7)
	pose.uaR = pose.uaR:Lerp(V(1.5, 0, -0.2), k)
	pose.laR = pose.laR:Lerp(V(0.1, 0, 0), k)
	pose.chest += V(0, 0.35 * k, 0)
end

local function punchPose(pose, u: number)
	local r = pulse(u, 0.35, 0.55) + pulse(u, 0.7, 0.9)
	local l = pulse(u, 0.52, 0.74)
	pose.uaR = pose.uaR:Lerp(V(1.55, 0, -0.12), r)
	pose.laR = pose.laR:Lerp(V(0.08, 0, 0), r)
	pose.uaL = pose.uaL:Lerp(V(1.55, 0, 0.12), l)
	pose.laL = pose.laL:Lerp(V(0.08, 0, 0), l)
	pose.chest += V(0, 0.5 * r - 0.35 * l, 0)
end

local function handWorld(s, side: string): Vector3
	local cap = s.cap
	local cf = FRig.BoneWorld(cap, s.solved["LArm" .. side])
	return cf * ((side == "R" and HAND_R or HAND_L) * cap.scale)
end

---------------------------------------------------------------- yeniləmə
local function stepSoldier(s, target: CFrame, bossPos: Vector3, groundY: number, t: number, dt: number, immune: boolean)
	-- hərəkət (Rush zamanı bossa atılır)
	local goal = target
	local act = s.act
	local u = act and (t - s.actStart) or 0
	if act == "Rush" then
		local fromPos = target.Position
		local dir = Vector3.new(fromPos.X - bossPos.X, 0, fromPos.Z - bossPos.Z)
		dir = dir.Magnitude > 0.1 and dir.Unit or Vector3.new(0, 0, -1)
		local near = Vector3.new(bossPos.X, groundY, bossPos.Z) + dir * 7
		local k = ease(u / 0.35) * (1 - ease((u - 0.9) / 0.4))
		goal = CFrame.lookAt(fromPos:Lerp(near, k), Vector3.new(bossPos.X, groundY, bossPos.Z))
	end
	if not s.base then s.base = goal end
	local prev = s.base.Position
	local a = 1 - math.exp(-(act == "Rush" and 16 or 7) * dt)
	s.base = s.base:Lerp(goal, a)
	local speed = (s.base.Position - prev).Magnitude / math.max(dt, 1e-3)

	if not s.cap then
		s.model:PivotTo(s.base)
		return
	end
	s.cap.base = s.base

	-- poza
	local pose = FRig.GuardPose()
	local br = math.sin(t * 2.1 + s.ph)
	pose.pel += V(0, br * 0.04, 0)
	pose.chest += V(br * 0.04, 0, 0)
	if act ~= "Rush" or u > 1.0 then
		runPose(pose, t, speed, s.ph)
	end
	if act == "Blast" then
		blastPose(pose, u)
	elseif act == "Rush" then
		punchPose(pose, u)
	end
	FRig.Solve(pose, s.solved)
	FRig.Frames(s.cap, s.solved, s.cfs)
	local parts, cfs = s.cap.parts, s.cfs
	local all, allCf = table.clone(parts), table.clone(cfs)
	for i, p in ipairs(s.extras) do
		table.insert(all, p)
		table.insert(allCf, s.base * s.rels[i])
	end
	pcall(workspace.BulkMoveTo, workspace, all, allCf, Enum.BulkMoveMode.FireCFrameChanged)

	-- hücum zamanlaması
	local chest = bossPos + V(0, 2, 0)
	if act == "Blast" then
		if u >= 0.25 and not s.fired then
			s.fired = true
			local from = handWorld(s, "R")
			local ball = fxPart(s.ki, V(0.9, 0.9, 0.9), CFrame.new(from))
			CombatFx.kiTrail(ball, s.ki, 0.9)
			table.insert(shots, { part = ball, from = from, to = chest + V(rng:NextNumber(-2, 2), rng:NextNumber(-2, 3), rng:NextNumber(-2, 2)), t0 = t, dur = 0.35, color = s.ki })
		end
		if u >= 0.75 then s.act = nil end
	elseif act == "Rush" then
		for _, hitAt in ipairs({ 0.45, 0.62, 0.8 }) do
			if u >= hitAt and not s.hits[hitAt] then
				s.hits[hitAt] = true
				hitFlash(handWorld(s, hitAt == 0.62 and "L" or "R"), s.ki, immune)
			end
		end
		if u >= 1.35 then s.act = nil end
	elseif t >= s.nextAct then
		s.act = rng:NextNumber() < 0.7 and "Blast" or "Rush"
		s.actStart = t
		s.fired = false
		s.hits = {}
		s.nextAct = t + rng:NextNumber(1.2, 2.6)
	end
end

RunService.RenderStepped:Connect(function(dt)
	local anchor = findAnchor()
	local localState = stateOf(player)
	-- cutscene zamanı və ya döyüş yoxdursa: hamısını sil
	if not anchor or localState == "Intro" or anchor:GetAttribute("Phase") ~= "Fight" then
		for p in pairs(squads) do destroySquad(p) end
		for i = #shots, 1, -1 do shots[i].part:Destroy(); shots[i] = nil end
		return
	end
	local t = os.clock()
	local bossPos = anchor.Position
	local groundY = bossPos.Y - 7
	local immune = workspace:GetServerTimeNow() < (anchor:GetAttribute("RageUntil") or 0)

	for p in pairs(squads) do
		if not p.Parent or stateOf(p) ~= "Fight" then destroySquad(p) end
	end
	for _, p in ipairs(Players:GetPlayers()) do
		local root = p.Character and p.Character:FindFirstChild("HumanoidRootPart")
		if stateOf(p) == "Fight" and p:GetAttribute("LegendarySquad") and root then
			local sq = ensureSquad(p)
			local pos = Vector3.new(root.Position.X, groundY, root.Position.Z)
			local toBoss = Vector3.new(bossPos.X - pos.X, 0, bossPos.Z - pos.Z)
			toBoss = toBoss.Magnitude > 0.1 and toBoss.Unit or Vector3.new(0, 0, 1)
			for _, s in ipairs(sq.soldiers) do
				local ang = math.rad(SPREAD[((s.slot - 1) % #SPREAD) + 1])
				local dir = CFrame.fromAxisAngle(Vector3.yAxis, ang):VectorToWorldSpace(toBoss)
				local dist = 6 + math.floor((s.slot - 1) / 2) * 1.5
				local spot = pos + dir * dist
				local target = CFrame.lookAt(spot, Vector3.new(bossPos.X, groundY, bossPos.Z))
				local ok, err = pcall(stepSoldier, s, target, bossPos, groundY, t, dt, immune)
				if not ok then warn("[LegendarySquad] " .. tostring(err)) end
			end
		end
	end

	-- uçan Ki kürələri
	for i = #shots, 1, -1 do
		local sh = shots[i]
		local k = (t - sh.t0) / sh.dur
		if k >= 1 then
			hitFlash(sh.to, sh.color, immune)
			sh.part:Destroy()
			table.remove(shots, i)
		else
			local arc = math.sin(k * math.pi) * 2
			sh.part.CFrame = CFrame.new(sh.from:Lerp(sh.to, k) + V(0, arc, 0))
		end
	end
end)
