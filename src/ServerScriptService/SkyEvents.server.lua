-- Script: ServerScriptService/SkyEvents
-- Runs server-wide sky events (SkyEventConfig). Visuals are local (SkyEvents.client.lua); income via GameServer.
-- Admin: ServerStorage.SkyAdmin (BindableFunction) mode = "<eventId>" | "random" | "end"  (AdminService.SkyTest)
local ServerStorage = game:GetService("ServerStorage")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local C = require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("SkyEventConfig"))
local rng = Random.new()

local function now() return workspace:GetServerTimeNow() end

local function clear()
	workspace:SetAttribute("SKY_Event", "")
	workspace:SetAttribute("SKY_Mult", 1)
	workspace:SetAttribute("SKY_Until", 0)
	workspace:SetAttribute("SKY_Next", now() + C.Interval)
end

local function start(e)
	workspace:SetAttribute("SKY_Mult", e.mult)
	workspace:SetAttribute("SKY_Until", now() + e.duration)
	workspace:SetAttribute("SKY_Event", e.id)
	workspace:SetAttribute("SKY_Next", now() + e.duration + C.Interval)
end

workspace:SetAttribute("SKY_Event", "")
workspace:SetAttribute("SKY_Mult", 1)
workspace:SetAttribute("SKY_Until", 0)
workspace:SetAttribute("SKY_Next", now() + C.FirstDelay)

local bf = Instance.new("BindableFunction")
bf.Name = "SkyAdmin"
bf.OnInvoke = function(_player, mode)
	mode = tostring(mode)
	if mode == "end" then
		clear()
		return true, "Sky event ended"
	end
	local e = mode == "random" and C.Roll(rng) or C.ById[mode]
	if not e then return false, "Unknown sky event" end
	start(e)
	return true, e.name .. " started"
end
bf.Parent = ServerStorage

while true do
	task.wait(1)
	local t = now()
	local cur = workspace:GetAttribute("SKY_Event")
	if cur and cur ~= "" then
		if t >= (workspace:GetAttribute("SKY_Until") or 0) then clear() end
	elseif t >= (workspace:GetAttribute("SKY_Next") or math.huge) then
		start(C.Roll(rng))
	end
end
