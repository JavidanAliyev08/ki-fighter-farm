-- Script: ServerScriptService/StrongestStatue
-- Serverin ən güclüsü: hər REFRESH saniyədə bütün oyunçuların ən güclü fighterini (KFF_ServerApi "GetChampion",
-- TowerConfig.ItemPower + Damage Boost) müqayisə edir, qalibi workspace.StrongestStatue atributlarına yazır:
--   ChampUserId, ChampName, ChampDisplay, ChampPower, ChampKi, ChampFighter (JSON: id/level/variant/rank/zk/weapon/trait/kiId/kiMult/evoP)
-- Model və lövhə: StrongestStatue.client.lua. Postament: _build/StrongestStatue.build.lua.
-- Yeni lider (fərqli oyunçu) olanda hamıya bildiriş (ANNOUNCE_GAP fasilə ilə).
local Players = game:GetService("Players")
local ServerStorage = game:GetService("ServerStorage")
local HttpService = game:GetService("HttpService")
local Notify = require(script.Parent:WaitForChild("Modules"):WaitForChild("Notify"))
local Format = require(game:GetService("ReplicatedStorage"):WaitForChild("Shared"):WaitForChild("Format"))

local REFRESH = 10 -- saniyə
local ANNOUNCE_GAP = 60 -- iki "yeni lider" bildirişi arası minimum

local function api(method: string, player: Player, ...)
	local fn = ServerStorage:FindFirstChild("KFF_ServerApi")
	if not fn then return nil end
	local ok, res = pcall(fn.Invoke, fn, method, player, ...)
	return ok and res or nil
end

local function statue(): Instance?
	return workspace:FindFirstChild("StrongestStatue")
end

local function setAttr(inst: Instance, k: string, v: any)
	if inst:GetAttribute(k) ~= v then inst:SetAttribute(k, v) end
end

local lastAnnounce = 0
local lastChamp: number? = nil

local function tick()
	local s = statue()
	if not s then return end
	local bestP, bestPlayer, best = -1, nil, nil
	for _, p in ipairs(Players:GetPlayers()) do
		local c = api("GetChampion", p)
		if type(c) == "table" and type(c.power) == "number" and c.power > bestP then
			bestP, bestPlayer, best = c.power, p, c
		end
	end
	if not best or not bestPlayer then
		setAttr(s, "ChampUserId", 0)
		setAttr(s, "ChampName", "")
		setAttr(s, "ChampDisplay", "")
		setAttr(s, "ChampFighter", "")
		setAttr(s, "ChampPower", 0)
		setAttr(s, "ChampKi", 0)
		lastChamp = nil
		return
	end
	local look = { id = best.id, level = best.level, variant = best.variant, rank = best.rank, zk = best.zk,
		weapon = best.weapon, trait = best.trait, kiId = best.kiId, kiMult = best.kiMult, evoP = best.evoP }
	setAttr(s, "ChampUserId", bestPlayer.UserId)
	setAttr(s, "ChampName", bestPlayer.Name)
	setAttr(s, "ChampDisplay", bestPlayer.DisplayName)
	setAttr(s, "ChampFighter", HttpService:JSONEncode(look))
	setAttr(s, "ChampPower", best.power)
	setAttr(s, "ChampKi", best.ki or 0)

	if lastChamp ~= bestPlayer.UserId then
		local first = lastChamp == nil
		lastChamp = bestPlayer.UserId
		local now = os.clock()
		if not first and #Players:GetPlayers() > 1 and now - lastAnnounce >= ANNOUNCE_GAP then
			lastAnnounce = now
			for _, p in ipairs(Players:GetPlayers()) do
				Notify.Send(p, ("👑 %s is now the STRONGEST on the server! (Power %s) - see the statue at the Shrine"):format(
					bestPlayer.DisplayName, Format.Number(best.power)), p == bestPlayer and "success" or "info")
			end
		end
	end
end

Players.PlayerRemoving:Connect(function()
	task.delay(1, function() pcall(tick) end) -- lider çıxanda heykəl tez yenilənsin
end)

while true do
	local ok, err = pcall(tick)
	if not ok then warn("[StrongestStatue]", err) end
	task.wait(REFRESH)
end
