-- OpeningCutscene (LocalScript, ReplicatedFirst) - köhnə LoadingCutscene-in yerinə.
-- Girişdə dərhal qara ekran göstərir, sonra Shared/Cutscene/OpeningCutscene modulunu oynadır.
-- ScreenGui adı "KFF_LoadingCutscene" saxlanılır: StarterTutorial / OfflineEarningsUI onun silinməsini gözləyir.
local ReplicatedFirst = game:GetService("ReplicatedFirst")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Players = game:GetService("Players")

ReplicatedFirst:RemoveDefaultLoadingScreen()

local player = Players.LocalPlayer
local playerGui = player:WaitForChild("PlayerGui")

local gui = Instance.new("ScreenGui")
gui.Name = "KFF_LoadingCutscene"
gui.IgnoreGuiInset = true
gui.ResetOnSpawn = false
gui.DisplayOrder = 1000
gui.ZIndexBehavior = Enum.ZIndexBehavior.Sibling
gui.Parent = playerGui

-- modul gələnə qədər qara ekran
local black = Instance.new("Frame")
black.Size = UDim2.fromScale(1, 1)
black.BackgroundColor3 = Color3.new()
black.BorderSizePixel = 0
black.ZIndex = 100
black.Parent = gui

local ok, err = pcall(function()
	local cutscene = require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("Cutscene"):WaitForChild("OpeningCutscene"))
	black:Destroy()
	cutscene.play({ gui = gui, loading = true })
end)
if not ok then
	warn("[OpeningCutscene] " .. tostring(err))
end
if gui.Parent then gui:Destroy() end
