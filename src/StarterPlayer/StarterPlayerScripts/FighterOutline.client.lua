-- Cel-shaded outline (anime style) on the fighters standing on YOUR base.
-- Roblox draws at most ~31 Highlights at once, so only your own fighters get one (capped at MAX).
-- Client-only: other players see outlines on their own fighters.
local Players = game:GetService("Players")
local CollectionService = game:GetService("CollectionService")

local player = Players.LocalPlayer
local MAX = 16
local TAG = "KFF_Fighter"
local OUTLINE = Color3.fromRGB(20, 16, 24)

local active = {} -- [Model] = Highlight
local count = 0

local function myPlot(): Instance?
	local plots = workspace:FindFirstChild("Plots")
	if not plots then return nil end
	for _, p in ipairs(plots:GetChildren()) do
		if p:GetAttribute("OwnerUserId") == player.UserId then return p end
	end
	return nil
end

local function remove(m: Instance)
	local h = active[m]
	if h then
		active[m] = nil
		count -= 1
		h:Destroy()
	end
end

local function consider(m: Instance)
	if not m:IsA("Model") or active[m] or count >= MAX then return end
	local plot = myPlot()
	if not plot or not m:IsDescendantOf(plot) then return end
	local h = Instance.new("Highlight")
	h.Name = "CelOutline"
	h.FillTransparency = 1
	h.OutlineColor = OUTLINE
	h.OutlineTransparency = 0.1
	h.DepthMode = Enum.HighlightDepthMode.Occluded
	h.Adornee = m
	h.Parent = m
	active[m] = h
	count += 1
	m.AncestryChanged:Connect(function()
		if not m:IsDescendantOf(workspace) then remove(m) end
	end)
end

for _, m in ipairs(CollectionService:GetTagged(TAG)) do consider(m) end
CollectionService:GetInstanceAddedSignal(TAG):Connect(function(m) task.defer(consider, m) end)
CollectionService:GetInstanceRemovedSignal(TAG):Connect(remove)
-- your plot is assigned a moment after joining: check again once it is
task.spawn(function()
	for _ = 1, 20 do
		task.wait(1)
		for _, m in ipairs(CollectionService:GetTagged(TAG)) do consider(m) end
	end
end)
