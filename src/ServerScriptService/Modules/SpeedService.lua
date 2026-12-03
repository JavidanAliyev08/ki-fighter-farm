-- Walk Speed upgrade-ini tətbiq edir: GameServer data.Upgrades.Speed (KFF_ServerApi "GetData") -> Humanoid.WalkSpeed.
-- Hər saniyə yoxlayır (alışdan və respawn-dan sonra ən çox 1 saniyəyə tətbiq olunur).
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local ServerStorage = game:GetService("ServerStorage")

local Config = require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("GameConfig"))

local SpeedService = {}

local BASE_SPEED = 30-- başlanğıc yeriş sürəti (Roblox default 16; upgrade bonusları bunun üzərinə vurulur)
local POLL = 1

local BASE_HP = 100

-- döndürür: (yeriş sürəti, maksimum can). Health upgrade: BASE_HP × (1 + 5% × level), 10 səviyyə = +50%
local function targetSpeed(player: Player): (number?, number?)
	-- cutscene zamanı yavaş, ağır yeriş (LegendaryBossService təyin edir)
	local cutscene = tonumber(player:GetAttribute("CutsceneWalk"))
	if cutscene then
		return cutscene, nil
	end
	local api = ServerStorage:FindFirstChild("KFF_ServerApi")
	if not api then
		return nil, nil
	end
	local ok, data = pcall(api.Invoke, api, "GetData", player)
	if not ok or type(data) ~= "table" then
		return nil, nil
	end
	local ups = type(data.Upgrades) == "table" and data.Upgrades or {}
	local maxHp = BASE_HP * (1 + Config.UpgradeBonus("Health", tonumber(ups.Health) or 0))
	local level = tonumber(ups.Speed) or 0
	local adminMult = tonumber(player:GetAttribute("AdminSpeed")) or 1 -- AdminService təyin edir
	local blessing = require(ReplicatedStorage.Shared.BlessingConfig).Mult("speed") -- Gods' Blessing
	local wrath = os.time() < (tonumber(player:GetAttribute("WrathUntil")) or 0) and require(ReplicatedStorage.Shared.LegendaryBossConfig).Wrath.mult or 1 -- Broly's Wrath
	return BASE_SPEED * (1 + Config.UpgradeBonus("Speed", level)) * adminMult * blessing * wrath, maxHp
end

local function apply(player: Player)
	local char = player.Character
	local humanoid = char and char:FindFirstChildOfClass("Humanoid")
	if not humanoid or humanoid.Health <= 0 then
		return
	end
	local speed, maxHp = targetSpeed(player)
	if speed and math.abs(humanoid.WalkSpeed - speed) > 0.01 then
		humanoid.WalkSpeed = speed
	end
	if maxHp and math.abs(humanoid.MaxHealth - maxHp) > 0.01 then
		-- can upgrade-i dəyişəndə tam can verilir
		humanoid.MaxHealth = maxHp
		humanoid.Health = maxHp
	end
end

function SpeedService.Init()
	task.spawn(function()
		while true do
			task.wait(POLL)
			for _, player in ipairs(Players:GetPlayers()) do
				task.spawn(apply, player)
			end
		end
	end)
end

return SpeedService
