-- ModuleScript: ServerScriptService/Modules/TournamentRewards
-- Turnir MÜKAFAT sistemi (yalnız mükafat; turnirin bina / səhnə / qeydiyyat hissəsinə toxunmur).
-- Qayda:
--   * 2-dən az iştirakçı varsa heç kim mükafat almır.
--   * 2 və ya daha çox iştirakçı varsa ən güclü 3 nəfər rewardSeconds / minRewards ilə mükafat alır.
--   * Qalan iştirakçılar participation mükafatı alır (participationSeconds / minParticipation).
-- Giriş: TournamentRewards.Grant(entries)  entries = { { player = Player, power = number }, ... }
-- Qeyd: power = turnir gücü (server hesablayır). Eyni güc olsa, daha əvvəl qeydiyyatda olan öndə sayılır.
local ServerStorage = game:GetService("ServerStorage")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Notify = require(script.Parent:WaitForChild("Notify"))
local E = require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("EventConfig"))
local Config = require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("GameConfig"))

local T = E.Tournament
local TournamentRewards = {}

local function api(method: string, player: Player, ...)
	local fn = ServerStorage:FindFirstChild("KFF_ServerApi")
	if not fn then return nil end
	local ok, res = pcall(fn.Invoke, fn, method, player, ...)
	return ok and res or nil
end

-- Oyunçunun gəlirinə görə mükafat: seconds saniyəlik gəlir, minimum min Ki
local function rewardFor(player: Player, seconds: number, min: number): number
	local income = tonumber(api("GetIncome", player)) or 0
	return math.max(min, math.floor(income * seconds))
end

-- Turnir hələ hazır deyil: heç bir mükafat (Ki / pul) verilmir, oyunçulara "Coming soon..." bildirilir.
local COMING_SOON = true

function TournamentRewards.Grant(entries: { { player: Player, power: number } })
	if COMING_SOON then
		for _, e in ipairs(entries) do
			if e.player.Parent then
				Notify.Send(e.player, "Tournament: Coming soon...", "info")
			end
		end
		return
	end
	if #entries < 2 then
		for _, e in ipairs(entries) do
			if e.player.Parent then
				Notify.Send(e.player, "Tournament needs at least 2 players - no reward this time.", "info")
			end
		end
		return
	end

	-- ən güclü birinci; eyni güc olsa, siyahıda əvvəl olan öndə
	table.sort(entries, function(a, b)
		if a.power ~= b.power then return a.power > b.power end
		return false
	end)

	for rank, e in ipairs(entries) do
		local p = e.player
		if p.Parent then
			local amount: number
			local label: string
			if rank <= #T.rewardSeconds then
				amount = rewardFor(p, T.rewardSeconds[rank], T.minRewards[rank])
				label = ({ "1st", "2nd", "3rd" })[rank]
			else
				amount = rewardFor(p, T.participationSeconds, T.minParticipation)
				label = "participation"
			end
			api("AddKi", p, amount)
			Notify.Send(p, ("Tournament %s place! +%s %s"):format(label, Config.FormatNumber(amount), Config.CurrencyName), "success")
		end
	end
end

return TournamentRewards
