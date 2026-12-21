-- Same fighter look on the client as on the pads: Tower, squads, Index, previews and cutscenes build their own models.
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local ok, err = pcall(function()
	require(ReplicatedStorage:WaitForChild("FighterLookPatch")).Apply()
end)
if not ok then warn("[FighterLookPatch] client:", err) end
