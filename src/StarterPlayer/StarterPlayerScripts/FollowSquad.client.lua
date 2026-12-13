-- LocalScript: StarterPlayerScripts/FollowSquad
-- Base-dən kənarda hər oyunçunun ən güclü fighterləri (atribut "FollowSquad", SquadFollow.server.lua) onun arxasınca gəzir:
--   * formasiya: sahibin arxasında 3 cərgə; qaçanda ayaqlar addımlayır, sahib uçanda onlar da uçur
--   * döyüş: sahibin yaxınlığında CollectionService "SquadTarget" teqli düşmən (Frieza Force və s.) varsa onu əhatə edib
--     Ki partlayışı / Rush ilə hücum edir (görüntü; real zərər hədəfin server skriptindədir, məs. Invasion squadTick)
-- Gizlənir: öz plotunda, boss döyüşündə (LegendarySquad çəkir), Time Chamber-də, Tournament of Power-də.
-- Öz squad: 6, başqalarınınkı: 3 (və yalnız kameraya yaxın olanda).
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local CollectionService = game:GetService("CollectionService")
local HttpService = game:GetService("HttpService")

local player = Players.LocalPlayer
local Shared = ReplicatedStorage:WaitForChild("Shared")
local Builder = require(Shared:WaitForChild("FighterBuilder"))
local FRig = require(Shared:WaitForChild("FighterRig"))

local V = Vector3.new
local HAND_R = V(1.33, 2.3, -0.1)
local SCALE = 0.8
local OWN_MAX, OTHER_MAX = 6, 3
local OTHER_RANGE = 220
local FIGHT_RANGE = (function()
	local ok, E = pcall(require, Shared:WaitForChild("EventConfig"))
	return ok and E.Invasion and E.Invasion.squadRange or 90
end)()
-- formasiya (sahibin lokal fəzası: +Z = arxa)
local SLOTS = { V(-3.5, 0, 5), V(3.5, 0, 5), V(-7.5, 0, 8.5), V(7.5, 0, 8.5), V(-2.5, 0, 11), V(2.5, 0, 11) }
local rng = Random.new()

local folder = Instance.new("Folder")
folder.Name = "FollowSquad_Local"
folder.Parent = workspace

local squads = {} -- [Player] = { json, soldiers }
local shots = {}

local function ease(x: number): number
	x = math.clamp(x, 0, 1)
	return x * x * (3 - 2 * x)
end
local function pulse(u: number, a: number, b: number): number
	if u <= a or u >= b then return 0 end
	return math.sin((u - a) / (b - a) * math.pi)
end

local function fxPart(color: Color3, size: Vector3, cf: CFrame): Part
	local p = Instance.new("Part")
	p.Anchored = true
	p.CanCollide = false
	p.CanQuery = false
	p.CanTouch = false
	p.CastShadow = false
	p.Material = Enum.Material.Neon
	p.Shape = Enum.PartType.Ball
	p.Color = color
	p.Size = size
	p.CFrame = cf
	p.Parent = folder
	return p
end
local function hitFlash(pos: Vector3, color: Color3)
	local p = fxPart(color, V(1, 1, 1), CFrame.new(pos))
	local t0 = os.clock()
	local c
	c = RunService.RenderStepped:Connect(function()
		local k = (os.clock() - t0) / 0.3
		if k >= 1 then c:Disconnect() p:Destroy() return end
		local d = 3 * (0.4 + k)
		p.Size = V(d, d, d)
		p.Transparency = 0.1 + 0.9 * k
	end)
end

---------------------------------------------------------------- vəziyyət
local function hiddenFor(p: Player): boolean
	return p:GetAttribute("LegendaryState") ~= nil or p:GetAttribute("BlackGokuState") ~= nil
		or p:GetAttribute("InTimeChamber") == true or p:GetAttribute("ToP") ~= nil
end

local baseCache = {} -- [userId] = { part, t }
local function homeBase(p: Player): BasePart?
	local c = baseCache[p.UserId]
	if c and os.clock() - c.t < 3 then return c.part end
	local found
	local plots = workspace:FindFirstChild("Plots")
	if plots then
		for _, plot in ipairs(plots:GetChildren()) do
			if plot:GetAttribute("OwnerId") == p.UserId then
				found = plot:FindFirstChild("Base")
				break
			end
		end
	end
	baseCache[p.UserId] = { part = found, t = os.clock() }
	return found
end
local function atBase(p: Player, pos: Vector3): boolean
	local b = homeBase(p)
	if not (b and b:IsA("BasePart")) then return false end
	local lp = b.CFrame:PointToObjectSpace(pos)
	return math.abs(lp.X) <= b.Size.X / 2 + 12 and math.abs(lp.Z) <= b.Size.Z / 2 + 12 and lp.Y > -20 and lp.Y < 80
end

---------------------------------------------------------------- əsgər
local function buildSoldier(e)
	local ok, m = pcall(Builder.Build, e.id, e.level, CFrame.new(), e.variant, e.rank, e.zk, e.weapon)
	if not ok or not m then return nil end
	CollectionService:RemoveTag(m, "KFF_Fighter")
	CollectionService:AddTag(m, "KFF_Squad") -- Settings effektləri bu əsgərlərə də tətbiq etsin (KFF_Fighter-dən kənar qalır)
	local info = m:FindFirstChild("Info")
	if info then info:Destroy() end
	m:ScaleTo(m:GetScale() * SCALE)
	m:PivotTo(CFrame.new())
	for _, d in ipairs(m:GetDescendants()) do
		if d:IsA("BasePart") then
			d.Anchored = true
			d.CanCollide = false
			d.CanQuery = false
			d.CanTouch = false
		end
	end
	m.Parent = folder
	local cap = FRig.Capture(m)
	local s = { model = m, cap = cap, solved = {}, cfs = {}, base = nil, ki = m:GetAttribute("KiColor") or Color3.fromRGB(120, 200, 255),
		nextAct = os.clock() + rng:NextNumber(0.4, 2), ph = rng:NextNumber(0, 6.28), extras = {}, rels = {}, groundY = nil, nextRay = 0 }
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
	local json = p:GetAttribute("FollowSquad")
	local sq = squads[p]
	if sq and sq.json == json then return sq end
	destroySquad(p)
	local ok, list = pcall(HttpService.JSONDecode, HttpService, json or "[]")
	if not ok or type(list) ~= "table" then list = {} end
	local limit = p == player and OWN_MAX or OTHER_MAX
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
	local k = math.clamp(speed / 16, 0, 1)
	local w = math.sin(t * 13 + ph)
	pose.fR += V(0, math.max(0, w) * 0.5 * k, w * 0.7 * k)
	pose.fL += V(0, math.max(0, -w) * 0.5 * k, -w * 0.7 * k)
	pose.chest += V(-0.25 * k, 0, 0)
	pose.uaR += V(-w * 0.5 * k, 0, 0)
	pose.uaL += V(w * 0.5 * k, 0, 0)
end
local function flyPose(pose)
	pose.fR = V(0.5, 0.9, 0.7)
	pose.fL = V(-0.5, 1.3, 1.0)
	pose.chest += V(-0.15, 0, 0)
	pose.uaR = V(0.3, 0, 0.35)
	pose.uaL = V(0.3, 0, -0.35)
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
local function handWorld(s): Vector3
	local cf = FRig.BoneWorld(s.cap, s.solved.LArmR)
	return cf * (HAND_R * s.cap.scale)
end

-- yer hündürlüyü (hər 0.25 saniyədə bir ray)
local rayParams = RaycastParams.new()
rayParams.FilterType = Enum.RaycastFilterType.Exclude
local function groundAt(s, pos: Vector3, t: number): number
	if t >= s.nextRay or not s.groundY then
		s.nextRay = t + 0.25
		local ex = { folder }
		for _, pl in ipairs(Players:GetPlayers()) do if pl.Character then table.insert(ex, pl.Character) end end
		local ff = workspace:FindFirstChild("FriezaForce")
		if ff then table.insert(ex, ff) end
		rayParams.FilterDescendantsInstances = ex
		local hit = workspace:Raycast(pos + V(0, 12, 0), V(0, -60, 0), rayParams)
		s.groundY = hit and hit.Position.Y or (s.groundY or pos.Y - 3)
	end
	return s.groundY
end

---------------------------------------------------------------- yeniləmə
local function stepSoldier(s, goal: CFrame, enemyPos: Vector3?, flying: boolean, t: number, dt: number)
	local act = s.act
	local u = act and (t - s.actStart) or 0
	if act == "Rush" and enemyPos then
		local from = goal.Position
		local dir = V(from.X - enemyPos.X, 0, from.Z - enemyPos.Z)
		dir = dir.Magnitude > 0.1 and dir.Unit or V(0, 0, -1)
		local near = V(enemyPos.X, from.Y, enemyPos.Z) + dir * 3.5
		local k = ease(u / 0.35) * (1 - ease((u - 0.9) / 0.4))
		goal = CFrame.lookAt(from:Lerp(near, k), V(enemyPos.X, from.Y, enemyPos.Z))
	end
	if not s.base then s.base = goal end
	local prev = s.base.Position
	-- uzaqda qalıbsa (teleport) dərhal yanına
	if (goal.Position - prev).Magnitude > 120 then s.base = goal prev = goal.Position end
	local a = 1 - math.exp(-(act == "Rush" and 16 or 6) * dt)
	s.base = s.base:Lerp(goal, a)
	local speed = (s.base.Position - prev).Magnitude / math.max(dt, 1e-3)

	if not s.cap then
		s.model:PivotTo(s.base)
		return
	end
	s.cap.base = s.base
	local pose = FRig.GuardPose()
	local br = math.sin(t * 2.1 + s.ph)
	pose.pel += V(0, br * 0.04, 0)
	if flying then
		flyPose(pose)
	elseif act ~= "Rush" or u > 1.0 then
		runPose(pose, t, speed, s.ph)
	end
	if act == "Blast" then
		blastPose(pose, u)
	elseif act == "Rush" then
		punchPose(pose, u)
	end
	FRig.Solve(pose, s.solved)
	FRig.Frames(s.cap, s.solved, s.cfs)
	local all, allCf = table.clone(s.cap.parts), table.clone(s.cfs)
	for i, p in ipairs(s.extras) do
		table.insert(all, p)
		table.insert(allCf, s.base * s.rels[i])
	end
	pcall(workspace.BulkMoveTo, workspace, all, allCf, Enum.BulkMoveMode.FireCFrameChanged)

	-- hücum (yalnız düşmən varsa)
	if not enemyPos then
		s.act = nil
		return
	end
	local chest = enemyPos + V(0, 1, 0)
	if act == "Blast" then
		if u >= 0.25 and not s.fired then
			s.fired = true
			local from = handWorld(s)
			table.insert(shots, { part = fxPart(s.ki, V(0.9, 0.9, 0.9), CFrame.new(from)), from = from,
				to = chest + V(rng:NextNumber(-1.5, 1.5), rng:NextNumber(-1, 2), rng:NextNumber(-1.5, 1.5)), t0 = t, dur = 0.3, color = s.ki })
		end
		if u >= 0.75 then s.act = nil end
	elseif act == "Rush" then
		for _, hitAt in ipairs({ 0.45, 0.62, 0.8 }) do
			if u >= hitAt and not s.hits[hitAt] then
				s.hits[hitAt] = true
				hitFlash(handWorld(s), s.ki)
			end
		end
		if u >= 1.35 then s.act = nil end
	elseif t >= s.nextAct then
		s.act = rng:NextNumber() < 0.6 and "Blast" or "Rush"
		s.actStart = t
		s.fired = false
		s.hits = {}
		s.nextAct = t + rng:NextNumber(1, 2.4)
	end
end

local function nearestEnemy(pos: Vector3): Vector3?
	local best, bd
	for _, m in ipairs(CollectionService:GetTagged("SquadTarget")) do
		if m:IsA("Model") and m:IsDescendantOf(workspace) then
			local r = m:FindFirstChild("HumanoidRootPart") or m.PrimaryPart
			if r and r:IsA("BasePart") then
				local d = (r.Position - pos).Magnitude
				if d <= FIGHT_RANGE and (not bd or d < bd) then best, bd = r.Position, d end
			end
		end
	end
	return best
end

RunService.RenderStepped:Connect(function(dt)
	local t = os.clock()
	local cam = workspace.CurrentCamera
	for p in pairs(squads) do
		if not p.Parent then destroySquad(p) end
	end
	for _, p in ipairs(Players:GetPlayers()) do
		local char = p.Character
		local root = char and char:FindFirstChild("HumanoidRootPart") :: BasePart?
		local hum = char and char:FindFirstChildOfClass("Humanoid")
		local show = root ~= nil and hum ~= nil and hum.Health > 0 and p:GetAttribute("FollowSquad") ~= nil and not hiddenFor(p)
		if show and p ~= player and cam and (root.Position - cam.CFrame.Position).Magnitude > OTHER_RANGE then show = false end
		if show and atBase(p, root.Position) then show = false end
		if not show then
			if squads[p] then destroySquad(p) end
			continue
		end
		local sq = ensureSquad(p)
		local flying = p:GetAttribute("Flying") == true or char:FindFirstChild("Nimbus") ~= nil
		local enemy = nearestEnemy(root.Position)
		local look = root.CFrame.LookVector * V(1, 0, 1)
		look = look.Magnitude > 0.01 and look.Unit or V(0, 0, -1)
		local frame = CFrame.lookAt(root.Position, root.Position + look)
		for _, s in ipairs(sq.soldiers) do
			local goalPos, facing
			if enemy then
				-- düşmənin ətrafında yarımdairə
				local toMe = V(root.Position.X - enemy.X, 0, root.Position.Z - enemy.Z)
				toMe = toMe.Magnitude > 0.1 and toMe.Unit or V(0, 0, 1)
				local ang = math.rad(({ -35, 35, -70, 70, -105, 105 })[((s.slot - 1) % 6) + 1])
				local dir = CFrame.fromAxisAngle(Vector3.yAxis, ang):VectorToWorldSpace(toMe)
				goalPos = enemy + dir * (8 + math.floor((s.slot - 1) / 2) * 1.5)
				facing = enemy
			else
				goalPos = frame:PointToWorldSpace(SLOTS[((s.slot - 1) % #SLOTS) + 1])
				facing = goalPos + look
			end
			local y
			if flying then
				y = root.Position.Y - 2.5 + math.sin(t * 2 + s.ph) * 0.4
			else
				y = groundAt(s, goalPos, t)
			end
			goalPos = V(goalPos.X, y, goalPos.Z)
			local goal = CFrame.lookAt(goalPos, V(facing.X, y, facing.Z))
			local ok, err = pcall(stepSoldier, s, goal, enemy and V(enemy.X, y, enemy.Z) or nil, flying, t, dt)
			if not ok then warn("[FollowSquad] " .. tostring(err)) end
		end
	end
	-- uçan Ki kürələri
	for i = #shots, 1, -1 do
		local sh = shots[i]
		local k = (t - sh.t0) / sh.dur
		if k >= 1 then
			hitFlash(sh.to, sh.color)
			sh.part:Destroy()
			table.remove(shots, i)
		else
			sh.part.CFrame = CFrame.new(sh.from:Lerp(sh.to, k) + V(0, math.sin(k * math.pi) * 1.5, 0))
		end
	end
end)
