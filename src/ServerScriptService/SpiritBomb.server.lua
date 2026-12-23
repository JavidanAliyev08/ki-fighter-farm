-- Script: ServerScriptService/SpiritBomb
-- Spirit Bomb (SpiritBombConfig): Remotes.SpiritBomb (client -> server: "Start" | "Give"; server -> hamı: "Launch", data / "Fizzle").
-- Vəziyyət workspace atributlarında (bütün client-lər görür): SB_Active, SB_Energy, SB_Need, SB_Ends, SB_By, SB_Boss, SB_ReadyAt.
local GameConfig = require(game:GetService("ReplicatedStorage"):WaitForChild("Shared"):WaitForChild("GameConfig"))
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local ServerStorage = game:GetService("ServerStorage")

local C = require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("SpiritBombConfig"))
local Modules = script.Parent:WaitForChild("Modules")
local Notify = require(Modules:WaitForChild("Notify"))

local remotes = ReplicatedStorage:WaitForChild("Remotes")
local remote = remotes:FindFirstChild("SpiritBomb") :: RemoteEvent?
if not remote then
	remote = Instance.new("RemoteEvent")
	remote.Name = "SpiritBomb"
	remote.Parent = remotes
end
local sbRemote = remote :: RemoteEvent

local function now(): number
	return workspace:GetServerTimeNow()
end

local function api(method: string, player: Player, ...)
	local fn = ServerStorage:FindFirstChild("KFF_ServerApi")
	if not fn then return nil end
	local ok, res = pcall(fn.Invoke, fn, method, player, ...)
	return ok and res or nil
end

-- hansı boss döyüşündədir: "Legendary" | "Black" | nil
local function bossOf(p: Player): string?
	if p:GetAttribute("LegendaryState") == "Fight" then return "Legendary" end
	if p:GetAttribute("BlackGokuState") == "Fight" then return "Black" end
	return nil
end

local function fightModule(kind: string)
	return require(Modules:WaitForChild(kind == "Legendary" and "LegendaryFight" or "BlackGokuFight"))
end

local S = nil -- { kind, energy, need, ends, donors = { [Player] = energy }, by }
local lastGive: { [Player]: number } = {}

local function publish()
	workspace:SetAttribute("SB_Active", S ~= nil)
	workspace:SetAttribute("SB_Energy", S and S.energy or 0)
	workspace:SetAttribute("SB_Need", S and S.need or 0)
	workspace:SetAttribute("SB_Ends", S and S.ends or 0)
	workspace:SetAttribute("SB_By", S and S.by or "")
	workspace:SetAttribute("SB_Boss", S and S.kind or "")
end

local function finish(success: boolean)
	local s = S
	if not s then return end
	S = nil
	workspace:SetAttribute("SB_ReadyAt", now() + C.Cooldown)
	publish()
	if not success then
		sbRemote:FireAllClients("Fizzle")
		for _, p in ipairs(Players:GetPlayers()) do
			Notify.Send(p, "The Spirit Bomb faded... not enough energy was gathered.", "error")
		end
		return
	end
	local donors = 0
	for _ in pairs(s.donors) do donors += 1 end
	local frac = C.Damage(donors)
	local Fight = fightModule(s.kind)
	local pos = Fight.BossPosition and Fight.BossPosition()
	sbRemote:FireAllClients("Launch", { boss = s.kind, pos = pos, t0 = now(), fall = C.FallTime, donors = donors, frac = frac })
	task.delay(C.FallTime, function()
		local ok = Fight.SpiritBomb and Fight.SpiritBomb(frac)
		for p in pairs(s.donors) do
			if p.Parent then
				local ki = math.max(C.MinReward, math.floor((tonumber(api("GetIncome", p)) or 0) * C.RewardSeconds))
				api("AddKi", p, ki)
				Notify.Send(p, ok and ("🙌 SPIRIT BOMB HIT! -" .. math.floor(frac * 100) .. "% boss HP. Thanks for your energy: +" .. GameConfig.FormatKi(ki, p) .. " Ki")
					or ("🙌 The boss blocked the Spirit Bomb with his aura! You still get +" .. GameConfig.FormatKi(ki, p) .. " Ki for helping"), ok and "success" or "info")
			end
		end
	end)
end

local function start(p: Player)
	if S then return end
	local kind = bossOf(p)
	if not kind then
		Notify.Send(p, "You can only start a Spirit Bomb during a boss fight!", "error")
		return
	end
	local Fight = fightModule(kind)
	if not (Fight.IsActive and Fight.IsActive()) then return end
	local ready = tonumber(workspace:GetAttribute("SB_ReadyAt")) or 0
	if now() < ready then
		Notify.Send(p, ("The Spirit Bomb needs %ds to gather again"):format(math.ceil(ready - now())), "error")
		return
	end
	S = { kind = kind, energy = 0, need = C.Need(#Players:GetPlayers()), ends = now() + C.Window, donors = {}, by = p.DisplayName }
	publish()
	for _, o in ipairs(Players:GetPlayers()) do
		Notify.Send(o, "🙌 " .. p.DisplayName .. " is forming a SPIRIT BOMB! Raise your hands (press G or 🙌) to lend energy!", "success")
	end
end

local function give(p: Player)
	if not S then return end
	local t = os.clock()
	if t - (lastGive[p] or 0) < C.GiveCooldown then return end
	lastGive[p] = t
	local amount = bossOf(p) == S.kind and C.FighterGive or C.OutsiderGive
	S.energy = math.min(S.need, S.energy + amount)
	S.donors[p] = (S.donors[p] or 0) + amount
	workspace:SetAttribute("SB_Energy", S.energy)
	if S.energy >= S.need then finish(true) end
end

sbRemote.OnServerEvent:Connect(function(p: Player, kind)
	if kind == "Start" then
		start(p)
	elseif kind == "Give" then
		give(p)
	end
end)

Players.PlayerRemoving:Connect(function(p)
	lastGive[p] = nil
	if S then S.donors[p] = nil end
end)

-- vaxt / boss bitdi
task.spawn(function()
	publish()
	while true do
		task.wait(0.5)
		if S then
			local Fight = fightModule(S.kind)
			if not (Fight.IsActive and Fight.IsActive()) then
				S = nil
				publish()
				sbRemote:FireAllClients("Fizzle")
			elseif now() >= S.ends then
				finish(false)
			end
		end
	end
end)

-- Admin testi (AdminService "SpiritBombTest"): ServerStorage.SpiritBombAdmin:Invoke(player, "fill" | "start")
local bf = Instance.new("BindableFunction")
bf.Name = "SpiritBombAdmin"
bf.OnInvoke = function(p: Player, mode)
	if mode == "start" then
		workspace:SetAttribute("SB_ReadyAt", 0)
		start(p)
		return S ~= nil, S and "Spirit Bomb started" or "Join a boss fight first"
	elseif mode == "fill" then
		if not S then return false, "No Spirit Bomb is forming" end
		S.donors[p] = (S.donors[p] or 0) + S.need
		S.energy = S.need
		finish(true)
		return true, "Spirit Bomb launched"
	end
	return false, "Unknown mode"
end
bf.Parent = ServerStorage
