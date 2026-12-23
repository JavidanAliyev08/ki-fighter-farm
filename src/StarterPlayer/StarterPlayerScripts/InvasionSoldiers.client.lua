-- LocalScript: StarterPlayer/StarterPlayerScripts/InvasionSoldiers
-- Draws the Frieza Force soldiers and Golden Frieza (Shared/InvasionSoldiers) over the invisible Humanoids that Invasion.server.lua walks in
-- workspace.FriezaForce: stance, run, cannon shot (Remotes.Invasion "Blast" with the model), hit reaction, fall when beaten.
-- The bodies are out of the world while FriezaCutscene shows its own copies (workspace.KFF_FriezaIntro).
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Soldiers = require(Shared:WaitForChild("InvasionSoldiers"))
local Vfx = require(Shared:WaitForChild("Vfx"))
local remote = ReplicatedStorage:WaitForChild("Remotes"):WaitForChild("Invasion") :: RemoteEvent

local V = Vector3.new
local FAR = 350
local FALL = 0.8

local folder = Instance.new("Folder")
folder.Name = "KFF_InvasionBodies"
folder.Parent = workspace

local live: { [Model]: any } = {}
local falling: { any } = {}

local function flat(v: Vector3): Vector3?
	local f = V(v.X, 0, v.Z)
	return f.Magnitude > 0.05 and f.Unit or nil
end

local function add(m: Model)
	local look = m:GetAttribute("SoldierLook")
	local root = m:FindFirstChild("HumanoidRootPart") :: BasePart?
	local hum = m:FindFirstChildOfClass("Humanoid")
	local boss = m:GetAttribute("SoldierBoss") == true
	if not (look or boss) or not root or not hum then return end
	local s = (boss and Soldiers.NewBoss() or not boss and Soldiers.New(look, m:GetAttribute("SoldierElite") == true)) :: any
	if not s then return end
	s.root, s.hum, s.ph, s.speed = root, hum, math.random() * 6.28, 0
	s.dir = flat(root.CFrame.LookVector) or V(0, 0, -1)
	s.model.Parent = folder
	live[m] = s
end

local function drop(m: Model, s: any)
	live[m] = nil
	-- removed while the invasion runs = beaten; when it ends (state Idle) the rest just leave
	local beaten = workspace:GetAttribute("INV_State") ~= "Idle" or (s.boss and workspace:GetAttribute("INV_Won") == true)
	if beaten and s.feet and folder.Parent then
		s.fallAt = os.clock()
		Vfx.impact(s.feet.Position + V(0, 3 * s.scale, 0), Color3.fromRGB(255, 240, 200), 0.8)
		table.insert(falling, s)
	else
		s.model:Destroy()
	end
end

local function poseOf(s: any, t: number, speed: number)
	if s.boss then return Soldiers.BossStance(t, speed) end
	local pose = Soldiers.Stance(t, s.ph)
	Soldiers.Run(pose, t, speed, s.ph)
	return pose
end

local function step(s: any, t: number, dt: number)
	local root = s.root :: BasePart
	local vel = root.AssemblyLinearVelocity
	s.speed += (V(vel.X, 0, vel.Z).Magnitude - s.speed) * math.min(1, dt * 10)
	local shot = s.shotAt and t - s.shotAt or 9
	local want = shot < 0.8 and s.shotDir or (s.speed > 1 and flat(vel)) or nil
	if want then
		local now, goal = math.atan2(-s.dir.X, -s.dir.Z), math.atan2(-want.X, -want.Z)
		local d = (goal - now + math.pi) % (2 * math.pi) - math.pi
		s.dir = CFrame.Angles(0, now + d * (1 - math.exp(-14 * dt)), 0).LookVector
	end
	s.feet = CFrame.lookAlong(root.Position - V(0, s.hum.HipHeight + root.Size.Y / 2, 0), s.dir)
	local pose = poseOf(s, t, s.speed)
	if shot < 0.8 then (s.boss and Soldiers.BossShoot or Soldiers.Shoot)(pose, shot) end
	if s.hurtAt and t - s.hurtAt < 0.5 then Soldiers.Hurt(pose, t - s.hurtAt) end
	s:Apply(pose, s.feet)
end

-- knocked back onto the floor, then faded out
local function stepFall(s: any, t: number): boolean
	local u = t - s.fallAt
	local k = math.clamp(u / 0.45, 0, 1)
	local pose = poseOf(s, s.fallAt, 0)
	pose.uaR, pose.uaL = pose.uaR:Lerp(V(1.9, 0, 0.9), k), pose.uaL:Lerp(V(1.9, 0, -0.9), k)
	s:Apply(pose, s.feet * CFrame.new(0, math.sin(k * math.pi) * 1.8 + 0.5 * k, 4.5 * k) * CFrame.Angles(1.5 * k * k * (3 - 2 * k), 0, 0))
	local fade = math.clamp((u - 0.45) / (FALL - 0.45), 0, 1)
	for _, p in ipairs(s.cap.parts) do p.LocalTransparencyModifier = fade end
	if s.boss and fade > 0 then
		for _, d in ipairs(s.model:GetDescendants()) do
			if d:IsA("ParticleEmitter") or d:IsA("Light") then d.Enabled = false end
		end
	end
	return u >= FALL
end

local function nearest(pos: Vector3): any
	local best, bd = nil, 4
	for _, s in pairs(live) do
		local d = (s.root.Position - pos).Magnitude
		if d < bd then best, bd = s, d end
	end
	return best
end

remote.OnClientEvent:Connect(function(kind, a, b, m)
	if kind == "Blast" and m and live[m] then
		local s = live[m]
		s.shotAt, s.shotDir = os.clock(), flat(b - s.root.Position) or s.dir
	elseif kind == "Hit" and typeof(a) == "Vector3" then
		local s = nearest(a)
		if s then s.hurtAt = os.clock() end
	end
end)

RunService.PreRender:Connect(function(dt)
	local force = workspace:FindFirstChild("FriezaForce")
	if force then
		for _, m in ipairs(force:GetChildren()) do
			if m:IsA("Model") and not live[m] then add(m) end
		end
	elseif next(live) == nil and #falling == 0 then
		return
	end
	local intro = workspace:FindFirstChild("KFF_FriezaIntro") ~= nil
	if intro == (folder.Parent ~= nil) then folder.Parent = not intro and workspace or nil end
	local cam = workspace.CurrentCamera
	local t = os.clock()
	for m, s in pairs(live) do
		if not m:IsDescendantOf(workspace) or not s.root.Parent then
			drop(m, s)
		elseif not intro and cam and (s.root.Position - cam.CFrame.Position).Magnitude < FAR then
			step(s, t, dt)
		end
	end
	for i = #falling, 1, -1 do
		if stepFall(falling[i], t) then
			falling[i].model:Destroy()
			table.remove(falling, i)
		end
	end
end)
