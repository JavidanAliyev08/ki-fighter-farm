-- Script: ServerScriptService/AutoUpdate (yalnız server, Studio-da işləmir)
-- Studio-dan Publish ediləndə köhnə serverlərdəki bütün oyunçular avtomatik yeni versiyaya keçirilir (soft shutdown):
--   1) Hər server CHECK_EVERY saniyədən bir öz game.PlaceVersion-unu MessagingService ilə elan edir.
--   2) Daha yeni versiya gəlibsə: oyunçulara xəbərdarlıq, WARN_SECONDS sonra hamı müvəqqəti (reserved) serverə teleport olunur.
--   3) Müvəqqəti server oyunçunu bir neçə saniyə sonra əsas oyuna qaytarır -> yeni versiyalı serverə düşür.
-- Əlavə: "Shut down all servers" (Creator Hub) zamanı da eyni yolla rejoin (BindToClose).
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local TeleportService = game:GetService("TeleportService")

local CHECK_EVERY = 60   -- saniyə: publish yoxlaması
local WARN_SECONDS = 8   -- xəbərdarlıqdan teleporta qədər
local RETURN_DELAY = 4   -- müvəqqəti serverdən geri qayıtmaqdan əvvəl
local MIGRATE_FLAG = "KFF_UpdateMigrate"

if RunService:IsStudio() then return end

local function notifyAll(text: string)
	local remotes = ReplicatedStorage:FindFirstChild("Remotes")
	local ev = remotes and remotes:FindFirstChild("Notify")
	if ev and ev:IsA("RemoteEvent") then
		ev:FireAllClients(text, "info")
	end
end

local function teleportBack(list: { Player })
	if #list == 0 then return end
	local ok, err = pcall(function()
		TeleportService:TeleportAsync(game.PlaceId, list)
	end)
	if not ok then warn("[AutoUpdate] geri teleport alınmadı: " .. tostring(err)) end
end

---------------------------------------------------------------- müvəqqəti (reserved) server: oyunçuları əsas oyuna qaytarır
local isReserved = game.PrivateServerId ~= "" and game.PrivateServerOwnerId == 0
if isReserved then
	local function onJoin(player: Player)
		local data = player:GetJoinData()
		local td = data and data.TeleportData
		if type(td) == "table" and td[MIGRATE_FLAG] then
			task.delay(RETURN_DELAY, function()
				if player.Parent then teleportBack({ player }) end
			end)
		end
	end
	Players.PlayerAdded:Connect(onJoin)
	for _, p in ipairs(Players:GetPlayers()) do onJoin(p) end
	return
end

---------------------------------------------------------------- əsas server: publish-i izləyir
local migrating = false

local function migrate(reason: string)
	if migrating then return end
	migrating = true
	notifyAll(reason .. " Rejoining in " .. WARN_SECONDS .. " seconds...")
	task.wait(WARN_SECONDS)
	local ok, code = pcall(function()
		return TeleportService:ReserveServer(game.PlaceId)
	end)
	local function send(list: { Player })
		if #list == 0 then return end
		local options = Instance.new("TeleportOptions")
		options:SetTeleportData({ [MIGRATE_FLAG] = true })
		if ok and code then
			options.ReservedServerAccessCode = code
		end
		local tok, err = pcall(function()
			TeleportService:TeleportAsync(game.PlaceId, list, options)
		end)
		if not tok then warn("[AutoUpdate] teleport alınmadı: " .. tostring(err)) end
	end
	send(Players:GetPlayers())
	-- bu ara qoşulan və ya teleportu alınmayanlar
	Players.PlayerAdded:Connect(function(p) send({ p }) end)
	task.delay(20, function()
		send(Players:GetPlayers())
	end)
end

-- Köhnə üsul (MarketplaceService "Updated") Team Create-in hər save-ində dəyişirdi -> Publish olmadan da hamı rejoin olurdu.
-- İndi yalnız real Publish: hər server öz game.PlaceVersion-unu MessagingService ilə elan edir; daha yeni versiyalı
-- server görən köhnə server oyunçuları köçürür (yeni versiya = kimsə Publish-dən sonra yeni serverə qoşulub).
local MessagingService = game:GetService("MessagingService")
local TOPIC = "KFF_PlaceVersion"
local myVersion = game.PlaceVersion

local subOk, subErr = pcall(function()
	MessagingService:SubscribeAsync(TOPIC, function(msg)
		local v = tonumber(msg and msg.Data)
		if v and myVersion > 0 and v > myVersion then
			migrate("The game has been updated!")
		end
	end)
end)
if not subOk then warn("[AutoUpdate] MessagingService abunəsi alınmadı: " .. tostring(subErr)) end

task.spawn(function()
	while not migrating do
		pcall(function()
			MessagingService:PublishAsync(TOPIC, myVersion)
		end)
		task.wait(CHECK_EVERY)
	end
end)

-- Creator Hub-dan "Shut down all servers" və ya server bağlananda: oyunçular itirilmir, rejoin olunur
game:BindToClose(function()
	if #Players:GetPlayers() == 0 then return end
	task.spawn(migrate, "Server restarting!")
	task.wait(WARN_SECONDS + 10)
end)
