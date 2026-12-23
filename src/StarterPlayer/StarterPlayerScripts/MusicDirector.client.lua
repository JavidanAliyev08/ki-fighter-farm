-- LocalScript: StarterPlayer/StarterPlayerScripts/MusicDirector
-- Chooses the background music from what the player is doing (Shared/GameAudio plays it, Shared/AudioLibrary lists it).
-- Cutscenes, Spectate and the opening song use their own slots and win over this script when their slot is higher.
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Audio = require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("GameAudio"))
local UIFx = require(ReplicatedStorage.Shared:WaitForChild("UIFx"))

local player = Players.LocalPlayer
local LOOKOUT = Vector3.new(0, 620, 0)

local function bossAnchor(arena: string, boss: string): Instance?
	local a = workspace:FindFirstChild(arena)
	local b = a and a:FindFirstChild(boss)
	return b and b:FindFirstChild("Anchor")
end

-- the boss fell: the song stops and the victory jingle plays once
local won = false
local function fell(an: Instance?): boolean
	local down = an ~= nil and an:GetAttribute("Phase") == "Defeated"
	if down and not won then Audio.sfx("victory") end
	won = down
	return down
end

local function boss(): string?
	if player:GetAttribute("BlackGokuState") == "Fight" then
		local an = bossAnchor("BlackGokuArena", "BlackGokuBoss")
		if fell(an) or (an and an:GetAttribute("Phase") == "Transform") then return "silence" end
		return an and an:GetAttribute("Stage") == 2 and "rose" or "black"
	end
	local st = player:GetAttribute("LegendaryState")
	if st == "Intro" then return "silence" end
	if st == "Fight" then
		local an = bossAnchor("LegendaryArena", "LegendaryBoss")
		if fell(an) or (an and an:GetAttribute("Phase") == "Transform") then return "silence" end
		return an and an:GetAttribute("Stage") == 2 and "broly2" or "broly"
	end
	won = false
	return nil
end

local function mode(): string?
	if player:GetAttribute("ToP") == "Fight" then return "top" end
	local gui = player:FindFirstChildOfClass("PlayerGui")
	local tower = gui and gui:FindFirstChild("TowerBattle")
	if tower and tower:IsA("ScreenGui") and tower.Enabled then
		return tower:GetAttribute("Kind") == "boss" and "towerboss" or "tower"
	end
	return nil
end

local function near(pos: Vector3?, radius: number): boolean
	local char = player.Character
	local root = char and char:FindFirstChild("HumanoidRootPart") :: BasePart?
	return root ~= nil and pos ~= nil and (root.Position - pos).Magnitude < radius
end

local function event(): string?
	if (workspace:GetAttribute("INV_State") or "Idle") ~= "Idle" then
		local tp = workspace:FindFirstChild("TeleportPoints", true)
		local plaza = tp and tp:FindFirstChild("Plaza")
		if plaza and plaza:IsA("BasePart") and near(plaza.Position, 220) then return "invasion" end
	end
	local visit = workspace:FindFirstChild("BeerusVisit")
	if visit and workspace:GetAttribute("BEE_State") == "Hungry" then
		local b = visit:FindFirstChild("Beerus")
		if b and b:IsA("Model") and near(b:GetPivot().Position, 120) then return "beerus" end
	end
	return nil
end

local function zone(): string?
	if player:GetAttribute("InTimeChamber") then return "chamber" end
	if player:GetAttribute("KFF_InCosmos") == true then return "wish" end
	if near(LOOKOUT, 220) then return "lookout" end
	return nil
end

-- places on the ground with their own tune
local AREAS = {
	{ path = { "Expansion", "CapsuleMarket" }, radius = 45, song = "shop" },
	{ path = { "Expansion", "TrainingDojo" }, radius = 40, song = "training" },
	{ path = { "KingKai" }, radius = 32, song = "training" },
}
local function area(): string?
	for _, a in ipairs(AREAS) do
		local inst: Instance? = workspace
		for _, name in ipairs(a.path) do inst = inst and inst:FindFirstChild(name) end
		if inst and inst:IsA("Model") and near(inst:GetPivot().Position, a.radius) then return a.song end
	end
	return nil
end

local function window(): string?
	for _, title in ipairs(UIFx.openWindows()) do
		local song = Audio.Lib.WindowSongs[title]
		if song then return song end
	end
	return nil
end

-- instant transmission: any teleport moves the character far in one frame
do
	local last: Vector3? = nil
	game:GetService("RunService").Heartbeat:Connect(function()
		local char = player.Character
		local root = char and char:FindFirstChild("HumanoidRootPart") :: BasePart?
		if not root then
			last = nil
			return
		end
		local p = root.Position
		if last and (p - last).Magnitude > 90 then Audio.sfx("teleport", { world = true }) end
		last = p
	end)
end

Audio.music("farm", math.random() < 0.5 and "farm1" or "farm2", { fade = 3 })
while true do
	Audio.music("boss", boss())
	Audio.music("mode", mode())
	Audio.music("event", event(), { fade = 2 })
	Audio.music("zone", zone(), { fade = 2 })
	Audio.music("area", area(), { fade = 2 })
	Audio.music("window", window(), { fade = 0.8 })
	task.wait(0.5)
end
