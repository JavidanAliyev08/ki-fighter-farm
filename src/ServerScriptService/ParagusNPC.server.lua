-- Script: Paragus NPC dialoqu (Broly vs Gogeta). Prompt: workspace.Paragus.Head.ParagusPrompt
local ServerScriptService = game:GetService("ServerScriptService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
require(ServerScriptService.Modules.Notify) -- Remotes qovluğunu yaradır
local remotes = ReplicatedStorage:WaitForChild("Remotes")
local storyEvent = remotes:FindFirstChild("StoryDialog")
if not storyEvent then
	storyEvent = Instance.new("RemoteEvent")
	storyEvent.Name = "StoryDialog"
	storyEvent.Parent = remotes
end

local LINES = {
	"I am Paragus... Broly's father.",
	"Broly and Gogeta clashed. The battle raged on for hours across the wastelands.",
	"Broly grew furious and unleashed his Super Saiyan power to the limit. But Gogeta's strength pushed him back.",
	"Gogeta landed the final blow and Broly was smashed into the ground. Broly lost.",
	"My son was defeated... but his pride has not died. Go and see for yourself how Broly is doing.",
}

local busy = {}
local prompt = workspace:WaitForChild("Paragus"):WaitForChild("Head"):WaitForChild("ParagusPrompt")

prompt.Triggered:Connect(function(player)
	if busy[player] then return end
	busy[player] = true
	storyEvent:FireClient(player, "Paragus", LINES)
	task.delay(60, function() busy[player] = nil end) -- client paneli bağlanana qədər təkrar açılmasın
end)
