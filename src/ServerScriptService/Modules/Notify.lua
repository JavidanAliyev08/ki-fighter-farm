local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Notify = {}

local remotes = ReplicatedStorage:FindFirstChild("Remotes")
if not remotes then
	remotes = Instance.new("Folder")
	remotes.Name = "Remotes"
	remotes.Parent = ReplicatedStorage
end

local event = remotes:FindFirstChild("Notify")
if not event then
	event = Instance.new("RemoteEvent")
	event.Name = "Notify"
	event.Parent = remotes
end

-- kind: "info" | "success" | "error" | "rare"
function Notify.Send(player: Player, text: string, kind: string?, color: Color3?)
	event:FireClient(player, text, kind or "info", color)
end

return Notify
