-- Script: ServerScriptService/SquadFollow
-- Hər oyunçunun pad-dakı ən güclü SQUAD fighteri base-dən kənarda onun arxasınca gəzir (FollowSquad.client.lua çəkir).
-- Oyunçu atributu "FollowSquad" = JSON [{ id, level, variant, rank, zk, weapon }] (yalnız dəyişəndə yazılır).
-- Döyüş: CollectionService "SquadTarget" teqli modellərə (Frieza Force və s.) squad avtomatik hücum edir;
-- real zərəri hədəfin öz server skripti verir (məs. Invasion.server.lua squadTick).
local Players = game:GetService("Players")
local ServerStorage = game:GetService("ServerStorage")
local HttpService = game:GetService("HttpService")

local SQUAD = 6
local REFRESH = 4 -- saniyə

local function api(method: string, player: Player, ...)
	local fn = ServerStorage:FindFirstChild("KFF_ServerApi")
	if not fn then return nil end
	local ok, res = pcall(fn.Invoke, fn, method, player, ...)
	return ok and res or nil
end

while true do
	for _, p in ipairs(Players:GetPlayers()) do
		local list = api("GetSquad", p, SQUAD)
		if type(list) == "table" then
			local out = {}
			for _, e in ipairs(list) do
				table.insert(out, { id = e.id, level = e.level, variant = e.variant, rank = e.rank, zk = e.zk, weapon = e.weapon })
			end
			local json = HttpService:JSONEncode(out)
			if p:GetAttribute("FollowSquad") ~= json then p:SetAttribute("FollowSquad", json) end
		end
	end
	task.wait(REFRESH)
end
