-- Time Chamber portalı (köhnə Ki Rift eventi, EventsServer açır/bağlayır: EventState.RiftPhase "open"/"closed").
-- Açıq olanda: halqadan (KiRift.Rift diski) keçən və ya "EnterTimeChamber" promptunu basan oyunçu workspace.TimeChamber-ə
-- (_build/TimeChamber.build.lua) gedir. Çıxış: otaqdakı "LeaveTimeChamber" qapısı. Event bağlananda içəridəkilər çıxarılır.
-- Oyunçu atributu InTimeChamber = true (TimeChamber.client.lua effektləri / HUD).
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Notify = require(script.Parent:WaitForChild("Modules"):WaitForChild("Notify"))

local state = ReplicatedStorage:WaitForChild("EventState")
local rift = workspace:WaitForChild("Expansion"):WaitForChild("EventPlaces"):WaitForChild("KiRift")
local disc: BasePart = rift:WaitForChild("Rift")
local platform: BasePart = rift:WaitForChild("Platform")
local chamber = workspace:WaitForChild("TimeChamber")
local arrival: BasePart = chamber:WaitForChild("Arrival")
local exitDoor: BasePart = chamber:WaitForChild("ExitDoor")

local function isOpen(): boolean
	return state:GetAttribute("RiftPhase") == "open"
end

local function rootOf(p: Player): BasePart?
	local c = p.Character
	local h = c and c:FindFirstChildOfClass("Humanoid")
	if not h or h.Health <= 0 then return nil end
	return c:FindFirstChild("HumanoidRootPart") :: BasePart?
end

-- halqanın altında, platformada "Enter" promptu (yalnız açıq olanda)
local anchor = rift:FindFirstChild("PortalPrompt") :: BasePart?
if not anchor then
	anchor = Instance.new("Part")
	anchor.Name = "PortalPrompt"
	anchor.Size = Vector3.new(1, 1, 1)
	anchor.Transparency = 1
	anchor.Anchored = true
	anchor.CanCollide = false
	anchor.CanQuery = false
	anchor.CanTouch = false
	anchor.Position = Vector3.new(disc.Position.X, platform.Position.Y + platform.Size.Y / 2 + 3, disc.Position.Z)
	anchor.Parent = rift
end
local enterPrompt = anchor:FindFirstChild("EnterTimeChamber") or Instance.new("ProximityPrompt")
enterPrompt.Name = "EnterTimeChamber"
enterPrompt.ActionText = "Enter"
enterPrompt.ObjectText = "Time Chamber"
enterPrompt.HoldDuration = 0.4
enterPrompt.MaxActivationDistance = 16
enterPrompt.RequiresLineOfSight = false
enterPrompt.Parent = anchor

local leavePrompt = exitDoor:WaitForChild("LeaveTimeChamber") :: ProximityPrompt

local lastMove: { [Player]: number } = {}

local function enter(p: Player)
	local r = rootOf(p)
	if not r or p:GetAttribute("InTimeChamber") then return end
	if not isOpen() then
		Notify.Send(p, "The Time Chamber door is closed - watch the Events panel!", "error")
		return
	end
	if os.clock() - (lastMove[p] or 0) < 2 then return end
	lastMove[p] = os.clock()
	local off = Vector3.new(math.random(-6, 6), 3, math.random(-3, 3))
	p.Character:PivotTo(arrival.CFrame + off)
	p:SetAttribute("InTimeChamber", true)
	Notify.Send(p, "⏳ You entered the Time Chamber! One day outside is a year in here.", "success")
end

local function leave(p: Player, why: string?)
	if not p:GetAttribute("InTimeChamber") then return end
	p:SetAttribute("InTimeChamber", nil)
	lastMove[p] = os.clock()
	local r = rootOf(p)
	if r then
		local top = platform.Position.Y + platform.Size.Y / 2
		local spot = Vector3.new(platform.Position.X - 16 + math.random(-4, 4), top + 4, platform.Position.Z + math.random(-6, 6))
		p.Character:PivotTo(CFrame.lookAt(spot, Vector3.new(disc.Position.X, spot.Y, disc.Position.Z)))
	end
	if why then Notify.Send(p, why, "info") end
end

enterPrompt.Triggered:Connect(enter)
leavePrompt.Triggered:Connect(function(p) leave(p, "You left the Time Chamber.") end)

Players.PlayerAdded:Connect(function(p)
	p.CharacterAdded:Connect(function()
		p:SetAttribute("InTimeChamber", nil) -- ölüb yenidən doğulan oyunçu artıq içəridə deyil
	end)
end)
for _, p in ipairs(Players:GetPlayers()) do
	p.CharacterAdded:Connect(function() p:SetAttribute("InTimeChamber", nil) end)
end
Players.PlayerRemoving:Connect(function(p) lastMove[p] = nil end)

-- başqa teleportla (My Base / Market / Events GO və s.) otaqdan çıxan oyunçu artıq içəridə sayılmır
local chamberCenter = arrival.Position
local LEAVE_DIST = 700 -- otağın sərhədi ±600

-- halqadan keçid + bağlananda çıxarma
local wasOpen = isOpen()
while true do
	for _, p in ipairs(Players:GetPlayers()) do
		if p:GetAttribute("InTimeChamber") then
			local r = rootOf(p)
			if r and (r.Position - chamberCenter).Magnitude > LEAVE_DIST then
				p:SetAttribute("InTimeChamber", nil)
			end
		end
	end
	local open = isOpen()
	enterPrompt.Enabled = open
	if open then
		local cf = disc.CFrame
		local radius = math.min(disc.Size.Y, disc.Size.Z) / 2
		for _, p in ipairs(Players:GetPlayers()) do
			local r = rootOf(p)
			if r and not p:GetAttribute("InTimeChamber") then
				local lp = cf:PointToObjectSpace(r.Position) -- disk normalı = X oxu
				if math.abs(lp.X) < 2.5 and Vector2.new(lp.Y, lp.Z).Magnitude < radius then
					enter(p)
				end
			end
		end
	elseif wasOpen then
		for _, p in ipairs(Players:GetPlayers()) do
			leave(p, "⏳ The Time Chamber door closed - you were sent back outside.")
		end
	end
	wasOpen = open
	task.wait(0.2)
end
