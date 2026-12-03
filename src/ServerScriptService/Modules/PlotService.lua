local Players = game:GetService("Players")

local PlotService = {}

local plotsFolder = workspace:WaitForChild("Plots")
local owned = {} -- [Player] = plot

local function setSign(plot: Model, text: string)
	local sign = plot:FindFirstChild("Sign")
	local label = sign and sign:FindFirstChild("OwnerLabel", true)
	if label then
		label.Text = text
	end
end

local function sortedPlots()
	local list = {}
	for _, p in ipairs(plotsFolder:GetChildren()) do
		if p:IsA("Model") then
			table.insert(list, p)
		end
	end
	table.sort(list, function(a, b)
		return (tonumber(a.Name:match("%d+")) or 0) < (tonumber(b.Name:match("%d+")) or 0)
	end)
	return list
end

function PlotService.GetPlots()
	return sortedPlots()
end

function PlotService.Get(player: Player)
	return owned[player]
end

function PlotService.GetOwner(plot: Model): Player?
	local id = plot:GetAttribute("OwnerId")
	return id and Players:GetPlayerByUserId(id) or nil
end

function PlotService.SpawnCFrame(plot: Model): CFrame
	local spawnPart = plot:FindFirstChild("SpawnPoint") or plot:FindFirstChild("Base")
	local base = plot:FindFirstChild("Base")
	local pos = spawnPart.Position + Vector3.new(0, 4, 0)
	local inward = base and -base.CFrame.LookVector or Vector3.zAxis
	return CFrame.lookAt(pos, pos + inward)
end

-- Hər plotda görünməz SpawnLocation: oyunçu yalnız öz bazasında doğulur
local function ensureHomeSpawn(plot: Model): SpawnLocation?
	local base = plot:FindFirstChild("Base")
	if not base then
		return nil
	end
	local spawn = plot:FindFirstChild("HomeSpawn")
	if not spawn then
		spawn = Instance.new("SpawnLocation")
		spawn.Name = "HomeSpawn"
		spawn.Size = Vector3.new(6, 1, 6)
		spawn.Anchored = true
		spawn.Neutral = true
		spawn.Transparency = 1
		spawn.CanQuery = false
		spawn.Parent = plot
	end
	local pos = PlotService.SpawnCFrame(plot).Position
	local top = base.Position.Y + base.Size.Y / 2
	spawn.CFrame = CFrame.new(pos.X, top + spawn.Size.Y / 2, pos.Z)
	return spawn
end

function PlotService.Assign(player: Player): Model?
	for _, plot in ipairs(sortedPlots()) do
		if not plot:GetAttribute("OwnerId") then
			plot:SetAttribute("OwnerId", player.UserId)
			owned[player] = plot
			setSign(plot, player.DisplayName .. "'s Base")
			player.RespawnLocation = ensureHomeSpawn(plot)
			return plot
		end
	end
	warn("[PlotService] no free plot for " .. player.Name)
	return nil
end

function PlotService.Release(player: Player)
	local plot = owned[player]
	if not plot then
		return
	end
	owned[player] = nil
	plot:SetAttribute("OwnerId", nil)
	setSign(plot, "Empty Plot")
end

function PlotService.TeleportHome(player: Player)
	local plot = owned[player]
	local char = player.Character
	if plot and char then
		char:PivotTo(PlotService.SpawnCFrame(plot))
	end
end

return PlotService
