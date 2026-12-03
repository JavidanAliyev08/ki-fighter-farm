local Players = game:GetService("Players")

local Modules = script.Parent:WaitForChild("Modules")
local PlotService = require(Modules.PlotService)
local Travel = require(Modules.Travel)
local AdminService = require(Modules.AdminService)
local SpeedService = require(Modules.SpeedService)
local LegendaryBossService = require(Modules.LegendaryBossService)

-- Personajları özümüz yükləyirik ki, hər dəfə birbaşa öz bazasında doğulsun
Players.CharacterAutoLoads = false

Travel.Init()
AdminService.Init()
SpeedService.Init()
LegendaryBossService.Init()

local function spawnAtHome(player: Player)
	if not player.Parent then
		return
	end
	player:LoadCharacter()
	PlotService.TeleportHome(player)
	local char = player.Character
	local humanoid = char and char:FindFirstChildOfClass("Humanoid")
	if humanoid then
		humanoid.Died:Once(function()
			task.wait(Players.RespawnTime)
			spawnAtHome(player)
		end)
	end
end

local function onPlayerAdded(player: Player)
	PlotService.Assign(player)
	task.spawn(spawnAtHome, player)
end

Players.PlayerAdded:Connect(onPlayerAdded)
for _, player in ipairs(Players:GetPlayers()) do
	task.spawn(onPlayerAdded, player)
end

Players.PlayerRemoving:Connect(function(player)
	PlotService.Release(player)
end)

print("[KFF] Server started")
