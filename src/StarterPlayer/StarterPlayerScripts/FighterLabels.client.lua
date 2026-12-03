-- LocalScript: StarterPlayer/StarterPlayerScripts/FighterLabels (yalnız client)
-- Fighterlərin üstündəki "Info" paneli (ad, Lv, Rank, Trait, Zenkai, Power, Ki/s ...) həmişə görünür.
-- Qeyd: BillboardGui.Enabled-a toxunmur (SettingsUI həmin xassəni idarə edir). Panel yalnız
-- kamera məsafəsinə görə (MaxDistance, FighterBuilder-də 150) gizlənir.
local Workspace = game:GetService("Workspace")

local tracked = {} -- [BillboardGui] = true (izlənilən Info panelləri)

local function track(inst: Instance)
	if not inst:IsA("BillboardGui") or inst.Name ~= "Info" or tracked[inst] then return end
	tracked[inst] = true
	inst.Destroying:Connect(function()
		tracked[inst] = nil
	end)
end

Workspace.DescendantAdded:Connect(track)
for _, d in ipairs(Workspace:GetDescendants()) do
	track(d)
end
