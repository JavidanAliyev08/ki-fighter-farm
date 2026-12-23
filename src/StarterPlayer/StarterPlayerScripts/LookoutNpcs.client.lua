-- LocalScript: StarterPlayer/StarterPlayerScripts/LookoutNpcs
-- Kami's Lookout NPC-ləri (Shared/LookoutNpcs): yalnız oyunçu yaxındadırsa qurulur və canlandırılır.
-- Server (KamiLookout.server.lua) "Piccolo" / "Gohan" modelində görünməz kök + prompt saxlayır; görünən bədən buradadır.
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local Players = game:GetService("Players")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Npcs = require(Shared:WaitForChild("LookoutNpcs"))
local Rig = require(Shared:WaitForChild("FighterRig"))

local RANGE = 260
local V = Vector3.new
local player = Players.LocalPlayer
local L = workspace:WaitForChild("KamiLookout", 600)
if not L then return end

local function aim(joint: Vector3, dir: Vector3): CFrame -- aşağı baxan sümüyü dir istiqamətinə çevirir
	return CFrame.new(joint) * CFrame.fromMatrix(Vector3.zero, (-dir):Cross(V(0, 0, 1)).Unit, -dir) * CFrame.new(-joint)
end

-- lotus: budlar çölə-irəli, baldırlar içəri (çanağa nisbətən sabit)
local LOTUS = {}
for _, s in ipairs({ -1, 1 }) do
	local n = s > 0 and "R" or "L"
	local hip, knee = Rig.Joints["ULeg" .. n], Rig.Joints["LLeg" .. n]
	local td = V(0.78 * s, -0.2, -0.6).Unit
	local sd = V(-0.93 * s, s > 0 and -0.14 or -0.02, -0.3).Unit
	local k = hip + td * (knee - hip).Magnitude
	LOTUS["ULeg" .. n] = aim(hip, td)
	LOTUS["LLeg" .. n] = CFrame.new(k - knee) * aim(knee, sd)
	LOTUS["Foot" .. n] = LOTUS["LLeg" .. n]
end

local live = {}

local function spawn(id: string, anchor: BasePart)
	local info = Npcs.List[id]
	local m = Npcs.Build(id)
	local cap = { base = CFrame.identity, scale = 1, parts = {}, rels = {}, bones = {}, known = {} }
	Rig.AddParts(cap, m)
	m:ScaleTo(info.scale)
	for i, r in ipairs(cap.rels) do cap.rels[i] = r.Rotation + r.Position * info.scale end
	cap.scale = info.scale
	m.Name = "NpcBody"
	m.Parent = workspace
	live[id] = { m = m, cap = cap, info = info, anchor = anchor, yaw = 0, pitch = 0, pose = Rig.RestPose(), bones = {}, cfs = table.create(#cap.parts) }
end

local function step(n, t: number, dt: number)
	local s, info = n.info.scale, n.info
	local feet = n.anchor.CFrame * CFrame.new(0, -3 + (info.float or 0) + (info.lotus and math.sin(t * 1.1) * 0.35 or 0), 0)
	-- yaxın oyunçuya bax
	local head = player.Character and player.Character:FindFirstChild("Head") :: BasePart?
	local yawT, pitchT = math.sin(t * 0.3) * 0.25, 0
	if head and (head.Position - feet.Position).Magnitude < 28 then
		local p = feet:PointToObjectSpace(head.Position) - V(0, 5.9 * s, 0)
		yawT = math.clamp(math.atan2(-p.X, -p.Z), -0.9, 0.9)
		pitchT = math.clamp(math.atan2(p.Y, math.sqrt(p.X * p.X + p.Z * p.Z)), -0.3, 0.3)
	end
	local k = 1 - math.exp(-4 * dt)
	n.yaw += (yawT - n.yaw) * k
	n.pitch += (pitchT - n.pitch) * k
	local br = math.sin(t * 1.7)
	local p = n.pose
	p.head = V(n.pitch * 0.8, n.yaw * 0.75, 0)
	if info.lotus then -- əllər dizlərin üstündə
		p.chest = V(br * 0.02, n.yaw * 0.12, 0)
		p.uaR, p.laR = V(0.62, 0, 0.34 + br * 0.015), V(0.5, 0, -0.3)
		p.uaL, p.laL = V(0.62, 0, -0.34 - br * 0.015), V(0.5, 0, 0.3)
	else -- fənər sağ əldə, sol əl hərdən salam verir
		local w = math.clamp(math.sin(t * 0.45) * 6 - 4.6, 0, 1)
		w = w * w * (3 - 2 * w)
		p.pel = V(math.sin(t * 0.85) * 0.05, br * 0.02 - 0.04, 0)
		p.chest = V(br * 0.025, n.yaw * 0.2, math.sin(t * 0.85) * 0.03)
		p.uaR, p.laR = V(0.55 + br * 0.03, 0, 0.12), V(0.9, 0, 0)
		p.uaL = V(0.05, 0, -0.12):Lerp(V(0.5, 0, -2.1), w)
		p.laL = V(0.25, 0, 0):Lerp(V(0.3, 0, -0.5 + math.sin(t * 9) * 0.35), w)
	end
	local bones = Rig.Solve(p, n.bones)
	if info.lotus then
		for b, cf in pairs(LOTUS) do bones[b] = bones.Pelvis * cf end
		bones.Orbit = CFrame.new(0, math.sin(t * 0.9) * 0.2, 0) * CFrame.Angles(0, t * 0.35, 0)
	end
	local cap = n.cap
	cap.base = feet
	local world = {}
	for b, cf in pairs(bones) do world[b] = Rig.BoneWorld(cap, cf) end
	for i, b in ipairs(cap.bones) do n.cfs[i] = world[b] * cap.rels[i] end
	workspace:BulkMoveTo(cap.parts, n.cfs, Enum.BulkMoveMode.FireCFrameChanged)
end

RunService.PreRender:Connect(function(dt)
	local cam = workspace.CurrentCamera
	if not cam then return end
	local t = os.clock()
	for id in pairs(Npcs.List) do
		local n = live[id]
		local holder = L:FindFirstChild(id)
		local anchor = holder and holder:FindFirstChild("HumanoidRootPart") :: BasePart?
		local near = anchor and (anchor.Position - cam.CFrame.Position).Magnitude < RANGE
		if n and (not near or n.anchor ~= anchor) then
			n.m:Destroy()
			live[id] = nil
		elseif near and not n then
			spawn(id, anchor :: BasePart)
		end
		n = live[id]
		if n then step(n, t, dt) end
	end
end)
