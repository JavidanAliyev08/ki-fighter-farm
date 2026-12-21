-- src-managed: Ki Fighter Farm - upgrade effects on the pad (local only). The hatch pillar lives in Combat/SlotFx.Pillar.
-- Pulse on the pad when one of my placed fighters gains a level, changes rank or gets a weapon (read from DataUpdate).
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local TweenService = game:GetService("TweenService")
local Debris = game:GetService("Debris")

local player = Players.LocalPlayer
local Shared = ReplicatedStorage:WaitForChild("Shared")
local Config = require(Shared:WaitForChild("GameConfig"))
local VisualSettings = require(Shared:WaitForChild("VisualSettings"))
local Vfx = require(Shared:WaitForChild("Vfx"))
local CameraShake = require(Shared:WaitForChild("CameraShake"))
local Remotes = ReplicatedStorage:WaitForChild("Remotes")

local function myPlot(): Instance?
	local plots = workspace:FindFirstChild("Plots")
	for _, p in ipairs(plots and plots:GetChildren() or {}) do
		if p:GetAttribute("OwnerUserId") == player.UserId then return p end
	end
	return nil
end

local function pivotOf(inst: Instance?): CFrame?
	if not inst then return nil end
	if inst:IsA("BasePart") then return inst.CFrame * CFrame.new(0, inst.Size.Y / 2, 0) end
	if inst:IsA("Model") then
		local cf, size = inst:GetBoundingBox()
		return cf * CFrame.new(0, -size.Y / 2, 0)
	end
	return nil
end

-- fighter stand slot first (where the fighter actually shows), then the pad
local function slotCFrame(slot: string): CFrame?
	local plot = myPlot()
	if not plot then return nil end
	local stand = plot:FindFirstChild("FighterStand")
	local slots = stand and stand:FindFirstChild("Slots")
	local s = slots and slots:FindFirstChild("Slot" .. slot)
	local cf = pivotOf(s)
	if cf then return cf end
	local pads = plot:FindFirstChild("Pads")
	cf = pivotOf(pads and pads:FindFirstChild("Pad" .. slot))
	if cf then return cf end
	local f2 = plot:FindFirstChild("Floor2")
	local p2 = f2 and f2:FindFirstChild("Pads")
	return pivotOf(p2 and p2:FindFirstChild("Pad" .. slot))
end

-- Upgrade pulse ---------------------------------------------------------------
local RankConfig = require(Shared:WaitForChild("RankConfig"))
local LEVEL_COLOR = Color3.fromRGB(110, 215, 255)
local WEAPON_COLOR = Color3.fromRGB(255, 210, 90)

local SlotFx = require(Shared:WaitForChild("Combat"):WaitForChild("SlotFx"))
local function padOf(slot: string): BasePart?
	local plot = myPlot()
	local p = plot and plot:FindFirstChild("Pads")
	return p and p:FindFirstChild("Pad" .. slot) :: BasePart?
end

local function pulse(slot: string, color: Color3, strong: boolean)
	local base = slotCFrame(slot)
	if not base then return end
	local pos = base.Position
	Vfx.groundRing(pos + Vector3.new(0, 0.25, 0), color, strong and 6.5 or 4.5, 0.5, strong and 0.8 or 0.5)
	Vfx.burst("ember", pos + Vector3.new(0, 0.8, 0), color, strong and 18 or 10, strong and 1.2 or 0.9)
	Vfx.burst("core", pos + Vector3.new(0, 3, 0), color, 1, strong and 8 or 5)
	Vfx.light(pos + Vector3.new(0, 3, 0), color, 14, strong and 4 or 2.5, 0.5)
end

local seen: { [string]: { level: number, rank: any, weapon: any } } = {}
local primed = false
local lastPulse: { [string]: number } = {}
Remotes:WaitForChild("DataUpdate").OnClientEvent:Connect(function(d)
	if type(d) ~= "table" or type(d.Inventory) ~= "table" or type(d.Placed) ~= "table" then return end
	local show = primed and VisualSettings.Get("MyFX")
	local now = os.clock()
	local fresh = {}
	for slot, uid in d.Placed do
		local item = d.Inventory[uid]
		if type(item) ~= "table" then continue end
		local cur = { level = item.level or 1, rank = item.rank, weapon = item.weapon }
		fresh[uid] = cur
		local old = seen[uid]
		slot = tostring(slot)
		if show and old and now - (lastPulse[slot] or 0) > 0.35 then
			local r = cur.rank ~= old.rank and cur.rank and RankConfig.Get(cur.rank)
			local color = r and r.color or (cur.level > old.level and LEVEL_COLOR) or (cur.weapon and cur.weapon ~= old.weapon and WEAPON_COLOR) or nil
			if color then
				lastPulse[slot] = now
				local pad = padOf(slot)
				if r and pad then
					SlotFx.Rank(pad, cur.rank, color)
				else
					pulse(slot, color, cur.level % 10 == 0)
					if pad and cur.level > old.level then SlotFx.Level(pad, cur.level, color) end
				end
			end
		end
	end
	seen = fresh
	primed = true
end)
