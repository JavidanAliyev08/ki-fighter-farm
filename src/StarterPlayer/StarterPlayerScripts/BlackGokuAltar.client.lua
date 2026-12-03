-- LocalScript: StarterPlayer/StarterPlayerScripts/BlackGokuAltar (yalnız client)
-- "SOS from the future" arenası (client tərəfi):
--   * qurbangahdakı "Place Dragon Balls" prompt-u -> "Are you sure you want to summon the Calamity?" təsdiqi -> Remotes.BlackGokuPlace
--     (topu çatmayan oyunçuya pəncərə açılmır, server səbəbi bildirir)
--   * Remotes.BlackGokuSummon: ritual tamamlandı -> "Zamasu's Wish" cutscene-i (ZamasuWishCutscene.client.lua)
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local ProximityPromptService = game:GetService("ProximityPromptService")

local player = Players.LocalPlayer
local Shared = ReplicatedStorage:WaitForChild("Shared")
local C = require(Shared:WaitForChild("BlackGokuConfig"))
local ConfirmDialog = require(Shared:WaitForChild("ConfirmDialog"))
local Remotes = ReplicatedStorage:WaitForChild("Remotes")
local PlaceEvent = Remotes:WaitForChild("BlackGokuPlace") :: RemoteEvent
local DataEvent = Remotes:WaitForChild("DataUpdate") :: RemoteEvent

local balls: number? = nil -- son DataUpdate-dən (bilinmirsə server yoxlayır)
DataEvent.OnClientEvent:Connect(function(d)
	if type(d) == "table" and type(d.DragonBalls) == "number" then
		balls = d.DragonBalls
	end
end)

local function arena(): Instance?
	return workspace:FindFirstChild(C.ArenaName)
end

---------------------------------------------------------------- qurbangah prompt-u
ProximityPromptService.PromptTriggered:Connect(function(prompt: ProximityPrompt)
	if prompt.Name ~= "PlaceDragonBalls" then return end
	local a = arena()
	if not a or not prompt:IsDescendantOf(a) then return end
	-- döyüş gedir: "Join the Fight" (top xərclənmir, təsdiq yoxdur)
	if a:GetAttribute("AltarState") == "Fight" then
		PlaceEvent:FireServer()
		return
	end
	if balls ~= nil and balls < C.BallsRequired then
		PlaceEvent:FireServer() -- server "You need 7 Dragon Balls (you have X)" bildirir
		return
	end
	ConfirmDialog.ask(C.ConfirmText, function()
		PlaceEvent:FireServer()
	end)
end)

-- ritual tamamlandı (Remotes.BlackGokuSummon) -> "Zamasu's Wish" cutscene-i: ZamasuWishCutscene.client.lua

---------------------------------------------------------------- qurbangahın üstündə sadə yazı (cooldown / döyüş vaxtı)
-- arena atributu CooldownUntil (server vaxtı, çağırışdan 1 saat); döyüş gedəndə Goku Black-in qalan vaxtı
local board = Instance.new("BillboardGui")
board.Name = "BlackGokuAltarTimer"
board.Size = UDim2.fromOffset(320, 34)
board.StudsOffset = Vector3.new(0, 16, 0)
board.MaxDistance = 320
board.LightInfluence = 0
board.ResetOnSpawn = false
board.Enabled = false
board.Parent = player:WaitForChild("PlayerGui")
local boardTxt = Instance.new("TextLabel")
boardTxt.BackgroundTransparency = 1
boardTxt.Size = UDim2.fromScale(1, 1)
boardTxt.Font = Enum.Font.GothamMedium
boardTxt.TextScaled = true
boardTxt.TextColor3 = Color3.fromRGB(240, 235, 245)
boardTxt.TextStrokeTransparency = 0.6
boardTxt.Parent = board

local function clock(s: number): string
	s = math.max(0, math.floor(s))
	return ("%d:%02d"):format(s // 60, s % 60)
end

task.spawn(function()
	while true do
		task.wait(0.25)
		local a = arena()
		local origin
		if a then
			for _, c in ipairs(a:GetChildren()) do
				if c.Name == "Origin" and c:IsA("BasePart") then origin = c break end
			end
		end
		local show, txt = false, ""
		if origin then
			local now = workspace:GetServerTimeNow()
			local st = a:GetAttribute("AltarState")
			local cd = (a:GetAttribute("CooldownUntil") or 0) - now
			if st == "Fight" then
				local boss = a:FindFirstChild("BlackGokuBoss")
				local anchor = boss and boss:FindFirstChild("Anchor")
				local left = anchor and (anchor:GetAttribute("EndsAt") or now) - now or 0
				if anchor and anchor:GetAttribute("TimePaused") == true then -- Phase 1 sonu: taymer donub
					left = tonumber(anchor:GetAttribute("TimeLeft")) or 0
				end
				show, txt = true, "Goku Black is here  ·  " .. clock(left) .. " left"
			elseif st == "Idle" and cd > 0 then
				show, txt = true, "Next ritual in " .. clock(cd)
			end
		end
		board.Adornee = origin
		board.Enabled = show
		boardTxt.Text = txt
	end
end)
