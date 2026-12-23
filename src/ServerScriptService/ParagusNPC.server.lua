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

local Players=game:GetService("Players")
local Boss=require(ServerScriptService.Modules.LegendaryBossService)
local Notify=require(ServerScriptService.Modules.Notify)
local head=workspace:WaitForChild("Paragus"):WaitForChild("Head")
local talk=head:WaitForChild("ParagusPrompt")
local enter=head:WaitForChild("EnterArena")
local status=head:WaitForChild("BillboardGui"):WaitForChild("Arena")
local busy={}
local function inRange(player,prompt)
 local root=player.Character and player.Character:FindFirstChild("HumanoidRootPart")
 return root and (root.Position-head.Position).Magnitude<=prompt.MaxActivationDistance+3
end
talk.Triggered:Connect(function(player)
 if not inRange(player,talk) or os.clock()<(busy[player] or 0) then return end
 busy[player]=os.clock()+4
 storyEvent:FireClient(player,"Paragus",LINES)
end)
Players.PlayerRemoving:Connect(function(player) busy[player]=nil end)
enter.Triggered:Connect(function(player)
 if not inRange(player,enter) then return end
 local ok,msg=Boss.StartIntro(player)
 if not ok then Notify.Send(player,msg,"error") end
end)
local function sync()
 local isOpen=Boss.Fight.IsActive()==true
 local desc=isOpen and "Broly Arena  •  OPEN" or "Broly Arena  •  Resting"
 if status.Text~=desc then
  status.Text=desc
  status.TextColor3=isOpen and Color3.fromRGB(174,255,92) or Color3.fromRGB(255,212,122)
 end
 enter.Enabled=isOpen
 local offset=Vector2.new(0,isOpen and -41 or 0)
 if talk.UIOffset~=offset then talk.UIOffset=offset end
end
while head.Parent do sync() task.wait(2) end
