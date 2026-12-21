-- ModuleScript: ReplicatedStorage/Shared/Combat/ActorLoop (client only)
-- One PreRender loop for every Actor, with distance and screen checks, plus the hand-over point with FighterIdle:
--   ActorLoop.Rigs[model] = { cap, cur, vel }  FighterIdle stores its captured rig here, an Actor borrows the same tables
--   ActorLoop.Owns(model)                      true while an Actor moves the model (FighterIdle then leaves it alone)
local RunService = game:GetService("RunService")
local Rig = require(script.Parent.Parent:WaitForChild("FighterRig"))

local ActorLoop = {}
ActorLoop.Limit = { PC = 10, Phone = 4 } -- farm battles at once (Phase 2 reads this)
ActorLoop.Rigs = setmetatable({}, { __mode = "k" }) :: { [Model]: any }
ActorLoop.LastMs = 0 -- script time of the last frame

local NEAR, FAR = 90, 260 -- full rate inside NEAR, 15 per second after it, no drawing past FAR
local actors, byModel, conn = {}, {}, nil

local function stepAll()
	local t0 = os.clock()
	local cam = workspace.CurrentCamera
	local eye = cam and cam.CFrame.Position or Vector3.zero
	for i = #actors, 1, -1 do
		local a = actors[i]
		local pos = a.root.Position
		local dist = (pos - eye).Magnitude
		local draw = dist < FAR
		if draw and cam and dist > 25 then
			local _, seen = cam:WorldToViewportPoint(pos + Vector3.new(0, 3, 0))
			draw = seen
		end
		-- a fighter that only stands and breathes needs 30 updates a second, a fighting one all of them
		local calm = not (a.act or a.ab or a.mv or a.hit or a.gone or a.intro)
		if not draw or t0 - a.drawn >= (dist > NEAR and 1 / 15 or calm and 1 / 31 or 0) then
			local ok, err = pcall(a.step, a, t0, draw)
			if not ok then
				warn("[Actor] " .. tostring(a.model), err)
				ActorLoop.Remove(a)
			end
		end
	end
	ActorLoop.LastMs = (os.clock() - t0) * 1000
end

function ActorLoop.Add(a)
	if byModel[a.model] then return end
	byModel[a.model] = a
	table.insert(actors, a)
	if not conn then conn = RunService.PreRender:Connect(stepAll) end
end

function ActorLoop.Remove(a)
	if byModel[a.model] ~= a then return end
	byModel[a.model] = nil
	local i = table.find(actors, a)
	if i then table.remove(actors, i) end
	if #actors == 0 and conn then
		conn:Disconnect()
		conn = nil
	end
end

-- the captured rig of a model; measures it when nobody has yet (the model must still stand in its rest pose)
function ActorLoop.Rig(model: Model)
	local r = ActorLoop.Rigs[model]
	if not r then
		local cap = Rig.Capture(model)
		if not cap then return nil end
		r = { cap = cap, cur = Rig.GuardPose(), vel = {} }
		for _, f in ipairs(Rig.Fields) do r.vel[f] = Vector3.zero end
		ActorLoop.Rigs[model] = r
	end
	return r
end

function ActorLoop.Owns(model: Instance): boolean
	return byModel[model] ~= nil
end

function ActorLoop.Count(): number
	return #actors
end

return ActorLoop
