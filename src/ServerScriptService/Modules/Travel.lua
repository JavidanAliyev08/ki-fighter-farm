local ReplicatedStorage = game:GetService("ReplicatedStorage")

local PlotService = require(script.Parent.PlotService)
local Notify = require(script.Parent.Notify) -- Remotes qovluğunu yaradır

local Travel = {}

local COOLDOWN = 1
local last = {} -- [Player] = os.clock()

local function pointCFrame(path: { string }): CFrame?
	local cur: Instance? = workspace
	for _, name in ipairs(path) do
		cur = cur and cur:FindFirstChild(name)
	end
	if cur and cur:IsA("BasePart") then
		return cur.CFrame
	end
	return nil
end

local DESTINATIONS = {
	Plaza = { "TeleportPoints", "Plaza" },
	Sell = { "SellShop", "TeleportPoint" },
	Tower = { "InfinityTower", "TeleportPoint" }, -- _build/InfinityTower.build.lua
}

-- Puts the character on the real floor at the point. The stored height is only a hint: the map was raised after the points
-- were built, so the Plaza point sits under the stone path and players fell through the world.
local SEARCH_UP, SEARCH_DOWN = 8, 40
local function place(char: Model, cf: CFrame)
	local params = RaycastParams.new()
	params.FilterType = Enum.RaycastFilterType.Exclude
	params.RespectCanCollide = true
	local ignore: { Instance } = {}
	for _, p in ipairs(game:GetService("Players"):GetPlayers()) do
		if p.Character then table.insert(ignore, p.Character) end
	end
	params.FilterDescendantsInstances = ignore
	-- from the point itself first (a roof above it must not win), then from a little higher
	local hit = workspace:Raycast(cf.Position + Vector3.new(0, 1, 0), Vector3.new(0, -SEARCH_DOWN, 0), params)
		or workspace:Raycast(cf.Position + Vector3.new(0, SEARCH_UP, 0), Vector3.new(0, -SEARCH_DOWN, 0), params)
	local root = char:FindFirstChild("HumanoidRootPart") :: BasePart?
	local hum = char:FindFirstChildOfClass("Humanoid")
	if hit and root and hum then
		local stand = hum.HipHeight + root.Size.Y / 2
		if hum.RigType == Enum.HumanoidRigType.R6 then stand = 3 end
		cf = cf.Rotation + Vector3.new(cf.X, hit.Position.Y + stand + 0.2, cf.Z)
	end
	char:PivotTo(cf)
	if root then root.AssemblyLinearVelocity = Vector3.zero end
end

function Travel.Go(player: Player, destination: string)
	local now = os.clock()
	if last[player] and now - last[player] < COOLDOWN then
		return
	end
	last[player] = now

	if destination == "Home" then
		-- bazanı GameServer təyin edir (OwnerUserId), ona görə plotu onun atributundan tapırıq
		local plot
		for _, p in ipairs(workspace.Plots:GetChildren()) do
			if p:GetAttribute("OwnerUserId") == player.UserId then
				plot = p
				break
			end
		end
		local char = player.Character
		local sp = plot and plot:FindFirstChild("SpawnPoint")
		if not plot or not sp or not plot.PrimaryPart then
			Notify.Send(player, "You don't have a base yet!", "error")
			return
		end
		if char then
			char:PivotTo(CFrame.lookAt(sp.Position + Vector3.new(0, 3, 0), plot.PrimaryPart.Position + Vector3.new(0, 3, 0)))
		end
		return
	end

	local path = DESTINATIONS[destination]
	if not path then
		return
	end
	local cf = pointCFrame(path)
	local char = player.Character
	if not cf then
		warn("[Travel] missing teleport point for " .. destination)
		return
	end
	if char then
		place(char, cf)
	end
end

function Travel.Init()
	local event = Instance.new("RemoteEvent")
	event.Name = "Teleport"
	event.Parent = ReplicatedStorage:WaitForChild("Remotes")
	event.OnServerEvent:Connect(function(player, destination)
		if type(destination) == "string" then
			Travel.Go(player, destination)
		end
	end)
	game:GetService("Players").PlayerRemoving:Connect(function(player)
		last[player] = nil
	end)
end

return Travel
