-- Applies the fighter look upgrade (ReplicatedStorage.FighterLookPatch) to FighterBuilder on the server, where
-- GameServer builds the fighters that stand on the pads.
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local ok, err = pcall(function()
	require(ReplicatedStorage:WaitForChild("FighterLookPatch")).Apply()
end)
if not ok then warn("[FighterLookPatch] server:", err) end
