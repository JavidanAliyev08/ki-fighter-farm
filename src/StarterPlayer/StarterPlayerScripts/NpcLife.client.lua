-- LocalScript: StarterPlayer/StarterPlayerScripts/NpcLife
-- Shop / story NPCs are anchored part statues (no rig, no Humanoid). Near the camera they breathe (upper body sways
-- from the hips) and turn the head toward the local player. Client picture only; parts go back home when far,
-- off screen or with VisualSettings WorldFX off. Models: attribute "Service" or a name in NAMES.
local Players = game:GetService("Players")
local RunService = game:GetService("RunService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local VisualSettings = require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("VisualSettings"))

local player = Players.LocalPlayer
local V = Vector3.new
local NAMES = { KingKaiNPC = true, Paragus = true }
local SKIP_PARENT = { QuestGiver = true } -- CoastAttendants moves that head already
local FACE = { "eye", "mouth", "nose", "iris", "brow", "grin" }
local NEAR, LOOK, RATE = 70, 24, 1 / 30

type Npc = { m: Model, ph: number, ready: boolean, dirty: boolean, active: boolean, last: number, yaw: number, pitch: number,
	parts: { BasePart }, base: { CFrame }, rel: { CFrame }, isHead: { boolean }, hip: CFrame, neckInHip: CFrame, eye: Vector3,
	ps: { BasePart }, cs: { CFrame }, failed: boolean }

local npcs: { Npc } = {}
local known = setmetatable({}, { __mode = "k" })

local function isFace(name: string): boolean
	local n = name:lower()
	for _, w in FACE do
		if n:find(w, 1, true) then return true end
	end
	return false
end

local function flat(v: Vector3, fallback: Vector3): Vector3
	local f = V(v.X, 0, v.Z)
	return if f.Magnitude > 1e-3 then f.Unit else fallback
end

local function restore(n: Npc)
	if not n.active then return end
	n.active = false
	table.clear(n.ps)
	table.clear(n.cs)
	for i, p in n.parts do
		if p.Parent then
			table.insert(n.ps, p)
			table.insert(n.cs, n.base[i])
		end
	end
	if #n.ps > 0 then workspace:BulkMoveTo(n.ps, n.cs, Enum.BulkMoveMode.FireCFrameChanged) end
end

-- measure the statue once (it must stand in its home pose)
local function setup(n: Npc): boolean
	local m = n.m
	local parts, base = {}, {}
	local faceSum, faceN = Vector3.zero, 0
	-- Use authored sections for statues with tall hair, broad collars or long sleeves.
	local pose: {[BasePart]: string} = {}
	for _, d in m:GetDescendants() do
		if d:IsA("BasePart") and d.Anchored then
			local group = if d.Parent then d.Parent:GetAttribute("NpcPoseGroup") else nil
			if group == "Fixed" then continue end
			if group == "Head" or group == "Torso" then pose[d] = group end
			table.insert(parts, d)
			table.insert(base, d.CFrame)
			if isFace(d.Name) then
				faceSum += d.Position
				faceN += 1
			end
		end
	end
	if #parts == 0 or faceN == 0 then return false end
	local box, size = m:GetBoundingBox()
	local h = size.Y
	local bottom = box.Position.Y - h / 2
	local face = faceSum / faceN
	local neckY = face.Y - 0.09 * h
	local hipY = bottom + 0.42 * h
	local function near(q: Vector3, c: Vector3, r: number): boolean
		return (V(q.X, 0, q.Z) - V(c.X, 0, c.Z)).Magnitude < r
	end
	local hs, hn = Vector3.zero, 0
	for _, p in parts do
		if pose[p] == "Head" or (not pose[p] and p.Position.Y > neckY and near(p.Position, face, 0.3 * h)) then
			hs += p.Position
			hn += 1
		end
	end
	local headC = if hn > 0 then hs / hn else face
	local front = flat(face - headC, flat(box.LookVector, V(0, 0, -1)))
	local hip = CFrame.lookAlong(V(headC.X, hipY, headC.Z), front)
	local neck = CFrame.lookAlong(V(headC.X, neckY, headC.Z), front)
	local keep, keepBase, rel, isHead = {}, {}, {}, {}
	for i, p in parts do
		local q = p.Position
		local head = pose[p] == "Head" or (not pose[p] and q.Y > neckY and near(q, headC, 0.3 * h))
		if head or pose[p] == "Torso" or (q.Y > hipY and near(q, headC, 0.45 * h)) then
			table.insert(keep, p)
			table.insert(keepBase, base[i])
			table.insert(isHead, head)
			table.insert(rel, if head then neck:Inverse() * base[i] else hip:Inverse() * base[i])
		end
	end
	n.parts, n.base, n.rel, n.isHead = keep, keepBase, rel, isHead
	n.hip, n.neckInHip, n.eye = hip, hip:Inverse() * neck, face
	n.ready, n.dirty = true, false
	return #keep > 0
end

local function track(m: Instance)
	if known[m] or not m:IsA("Model") then return end
	if not (m:GetAttribute("Service") ~= nil or NAMES[m.Name]) then return end
	if m:FindFirstChildOfClass("Humanoid") or (m.Parent and SKIP_PARENT[m.Parent.Name]) then return end
	known[m] = true
	local n: Npc = { m = m, ph = math.random() * 6, ready = false, dirty = false, active = false, last = 0, yaw = 0, pitch = 0,
		parts = {}, base = {}, rel = {}, isHead = {}, hip = CFrame.identity, neckInHip = CFrame.identity, eye = m:GetPivot().Position,
		ps = {}, cs = {}, failed = false }
	-- streaming adds parts later: measure again from the home pose
	m.DescendantAdded:Connect(function(d) if d:IsA("BasePart") then n.dirty = true end end)
	table.insert(npcs, n)
end

task.defer(function()
	for _, d in workspace:GetDescendants() do track(d) end
	workspace.DescendantAdded:Connect(function(d)
		if d:IsA("Model") then task.defer(track, d) end
	end)
end)

local function step(n: Npc, t: number, dt: number, eye: Vector3?)
	-- breathing: the upper body rocks a little around the hips
	local b = math.sin(t * 1.55 + n.ph)
	local hip = n.hip * CFrame.Angles(b * 0.011, 0, math.sin(t * 0.6 + n.ph) * 0.006)
	-- head: toward the player when close and in front, else a slow look around
	local neck0 = n.hip * n.neckInHip
	local yawT, pitchT = math.sin(t * 0.3 + n.ph) * 0.25, math.sin(t * 0.47 + n.ph) * 0.04
	if eye then
		local lp = neck0:PointToObjectSpace(eye)
		if lp.Magnitude < LOOK and lp.Z < 3 then
			yawT = math.clamp(math.atan2(-lp.X, -lp.Z), -0.75, 0.75)
			pitchT = math.clamp(math.atan2(lp.Y, math.sqrt(lp.X * lp.X + lp.Z * lp.Z)), -0.3, 0.3)
		end
	end
	local k = 1 - math.exp(-4.5 * dt)
	n.yaw += (yawT - n.yaw) * k
	n.pitch += (pitchT - n.pitch) * k
	local neck = hip * n.neckInHip * CFrame.Angles(0, n.yaw, 0) * CFrame.Angles(n.pitch, 0, 0)
	table.clear(n.ps)
	table.clear(n.cs)
	for i, p in n.parts do
		if p.Parent then
			table.insert(n.ps, p)
			table.insert(n.cs, (if n.isHead[i] then neck else hip) * n.rel[i])
		end
	end
	if #n.ps > 0 then workspace:BulkMoveTo(n.ps, n.cs, Enum.BulkMoveMode.FireCFrameChanged) end
	n.active = true
end

local lastT = os.clock()
RunService.PreRender:Connect(function()
	local t = os.clock()
	local dt = math.min(t - lastT, 0.1)
	lastT = t
	local cam = workspace.CurrentCamera
	if not cam then return end
	local camPos = cam.CFrame.Position
	local on = VisualSettings.Get("WorldFX")
	local char = player.Character
	local head = char and char:FindFirstChild("Head") :: BasePart?
	local eye = head and head.Position or nil
	for i = #npcs, 1, -1 do
		local n = npcs[i]
		if not n.m.Parent then
			table.remove(npcs, i)
			continue
		end
		local want = on and (n.eye - camPos).Magnitude < NEAR
		if want and n.ready then
			local _, seen = cam:WorldToViewportPoint(n.eye)
			want = seen
		elseif want and not n.ready then
			if n.failed and not n.dirty then
				want = false
			else
				want = setup(n)
				n.failed = not want
				n.dirty = false
			end
		end
		if n.dirty and n.ready then
			-- new parts streamed in: back home, then measure again next frame
			restore(n)
			n.ready = false
			continue
		end
		if not want then
			restore(n)
		elseif t - n.last >= RATE then
			step(n, t, math.max(dt, t - n.last), eye)
			n.last = t
		end
	end
end)
