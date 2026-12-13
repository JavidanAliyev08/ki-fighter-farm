-- LocalScript: StarterPlayer/StarterPlayerScripts/FullscreenGuard
-- Böyük panel (Inventory, Fighters, Tower, Trait, Index, Weapon, Aura, Evolution...) açıq olanda üstə çıxan
-- HUD hissələri (Events + » düyməsi, Contract, My Base/Market/Sell, mentor ipucu, Blessing, Beerus, Invasion,
-- tutorial, NPC dialoqu) panelin ARXASINA keçirilir (DisplayOrder mənfiyə endirilir), panel bağlananda geri qaytarılır.
-- Enabled-ə toxunulmur (həmin skriptlərin öz məntiqi pozulmasın).
local Players = game:GetService("Players")

local player = Players.LocalPlayer
local playerGui = player:WaitForChild("PlayerGui")

-- arxaya keçirilən HUD-lar
local OVERLAYS = {
	TravelHud = true, MentorTips = true, BlessingUI = true, BeerusUI = true, InvasionUI = true,
	StarterTutorial = true, StoryDialog = true, SpiritBombUI = true, ToPUI = true,
	EventsGui = true, QuestGui = true,
}
-- Admin düyməsi (AdminTools) yalnız admin panel bağlıdırsa arxaya keçir
local ADMIN_GUI = "AdminTools"
-- panel sayılmayan gui-lər
local IGNORE = { AdminTools = true, Freecam = true, NotifyGui = true, RankFxGui = true }
local BEHIND = -5
local MIN_W, MIN_H = 0.35, 0.45 -- ekranın bu hissəsini örtən görünən, şəffaf olmayan çərçivə = panel

local saved: { [ScreenGui]: number } = {}

local function isPanel(g: GuiObject, sw: number, sh: number): boolean
	return g.Visible and g.BackgroundTransparency < 0.5
		and g.AbsoluteSize.X >= sw * MIN_W and g.AbsoluteSize.Y >= sh * MIN_H
end

local function panelOpen(): boolean
	for _, sg in ipairs(playerGui:GetChildren()) do
		if sg:IsA("ScreenGui") and sg.Enabled and not OVERLAYS[sg.Name] and not IGNORE[sg.Name] then
			local sw, sh = sg.AbsoluteSize.X, sg.AbsoluteSize.Y
			if sw > 0 then
				for _, c in ipairs(sg:GetChildren()) do
					if c:IsA("GuiObject") and isPanel(c, sw, sh) then return true end
				end
			end
		end
	end
	return false
end

while true do
	task.wait(0.2)
	local open = false
	pcall(function() open = panelOpen() end)
	if open then
		for _, sg in ipairs(playerGui:GetChildren()) do
			local isAdmin = sg.Name == ADMIN_GUI and sg:IsA("ScreenGui") and not (function()
				local p = sg:FindFirstChild("AdminPanel")
				return p and p:IsA("GuiObject") and p.Visible
			end)()
			if sg:IsA("ScreenGui") and (OVERLAYS[sg.Name] or isAdmin) and not saved[sg] then
				saved[sg] = sg.DisplayOrder
				sg.DisplayOrder = BEHIND
			end
		end
	elseif next(saved) then
		for sg, order in pairs(saved) do
			if sg.Parent then sg.DisplayOrder = order end
		end
		table.clear(saved)
	end
end
