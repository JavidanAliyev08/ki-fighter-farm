-- LocalScript: StarterPlayer/StarterPlayerScripts/MobileScale (yalnız client)
-- Telefonda (touch var, mouse yox) bütün ScreenGui-lərin üst səviyyə elementlərini ekran hündürlüyünə görə kiçildir,
-- beləliklə fixed-piksel UI-lar (pəncərələr, side menyu, boss bar, HUD) telefonda sığır.
-- Desktop/tablet-də heç nə dəyişmir. Ekran dönəndə / ölçü dəyişəndə avtomatik yenilənir.
-- Qeyd: UIScale-i artıq olan elementlərə toxunmur (animasiyalı pəncərələr öz UIScale-ini qoruyur).
local Players = game:GetService("Players")
local UserInputService = game:GetService("UserInputService")

local player = Players.LocalPlayer
local playerGui = player:WaitForChild("PlayerGui")

-- UI ~820 px hündürlüyə görə dizayn olunub: telefonda (landscape ~360-430 px) ~0.45-0.5-ə kiçilir.
-- (köhnə: 600 / 0.55 -> telefonda düymələr və event paneli çox böyük qalırdı)
local REFERENCE_HEIGHT = 820
local MIN_SCALE = 0.4
local SCALE_NAME = "MobileScale"
-- Roblox-un öz GUI-ləri və tam ekran effektləri (cutscene, fade) toxunulmur
local SKIP_GUI = { TouchGui = true, Chat = true, BubbleChat = true }
local SKIP_KEYWORDS = { "Cutscene", "PostFade", "Flash" }

-- touch ekran və kiçik ölçü = telefon (bəzi Android-lər MouseEnabled = true qaytarır, ona görə yalnız ona baxmırıq)
local function isPhone(): boolean
	if not UserInputService.TouchEnabled then return false end
	local cam = workspace.CurrentCamera
	local vp = cam and cam.ViewportSize or Vector2.new(1280, 720)
	return not UserInputService.MouseEnabled or math.min(vp.X, vp.Y) < 600
end

local function currentScale(): number
	if not isPhone() then return 1 end
	local cam = workspace.CurrentCamera
	local vp = cam and cam.ViewportSize or Vector2.new(1280, 720)
	local minDim = math.min(vp.X, vp.Y)
	return math.clamp(minDim / REFERENCE_HEIGHT, MIN_SCALE, 1)
end

local function shouldSkipGui(gui: ScreenGui): boolean
	if SKIP_GUI[gui.Name] then return true end
	for _, k in ipairs(SKIP_KEYWORDS) do
		if string.find(gui.Name, k, 1, true) then return true end
	end
	return false
end

-- tam ekrana yayılan (genişliyi 1 scale, offset 0) elementlər ölçülənmir
local function isFullscreen(obj: GuiObject): boolean
	return obj.Size.X.Scale >= 0.95 and obj.Size.X.Offset == 0 and obj.Size.Y.Scale >= 0.95 and obj.Size.Y.Offset == 0
end

-- həm eni, həm hündürlüyü ekran faizi ilə olan elementlər (məs. 0.6 x 0.7 pəncərələr) onsuz da ekrana uyğunlaşır:
-- onları əlavə kiçiltmək telefonda oxunmaz edir
local function isResponsive(obj: GuiObject): boolean
	return obj.Size.X.Scale >= 0.2 and obj.Size.Y.Scale >= 0.2
end

local function applyScale(obj: GuiObject, s: number)
	if isResponsive(obj) then s = 1 end
	local sc = obj:FindFirstChild(SCALE_NAME)
	if sc and sc:IsA("UIScale") then
		sc.Scale = s
	elseif not obj:FindFirstChildOfClass("UIScale") and not isFullscreen(obj) then
		local n = Instance.new("UIScale")
		n.Name = SCALE_NAME
		n.Scale = s
		n.Parent = obj
	end
end

local function applyGui(gui: Instance, s: number)
	if not gui:IsA("ScreenGui") or shouldSkipGui(gui) then return end
	-- çentik / ekran kənarı altında qalmasın (dəstəklənirsə)
	pcall(function()
		(gui :: any).ScreenInsets = Enum.ScreenInsets.DeviceSafeInsets
	end)
	for _, c in ipairs(gui:GetChildren()) do
		if c:IsA("GuiObject") then
			applyScale(c, s)
		end
	end
end

local function refresh()
	local s = currentScale()
	for _, gui in ipairs(playerGui:GetChildren()) do
		applyGui(gui, s)
	end
end

playerGui.ChildAdded:Connect(function(gui)
	task.defer(function()
		applyGui(gui, currentScale())
	end)
end)

-- sonradan əlavə olunan elementlər (məs. pəncərə açılanda yaranan) üçün
for _, gui in ipairs(playerGui:GetChildren()) do
	task.defer(applyGui, gui, currentScale())
end

local cam = workspace.CurrentCamera
if cam then
	cam:GetPropertyChangedSignal("ViewportSize"):Connect(refresh)
end
workspace:GetPropertyChangedSignal("CurrentCamera"):Connect(function()
	local c = workspace.CurrentCamera
	if c then c:GetPropertyChangedSignal("ViewportSize"):Connect(refresh) end
	refresh()
end)

-- hər 3 saniyədə bir yeni yaranmış elementləri yoxla (köhnə skriptlər sonradan GUI yarada bilər)
task.spawn(function()
	while true do
		task.wait(3)
		refresh()
	end
end)

refresh()
