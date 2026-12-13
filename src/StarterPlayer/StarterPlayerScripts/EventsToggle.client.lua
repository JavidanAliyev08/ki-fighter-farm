-- LocalScript: StarterPlayer/StarterPlayerScripts/EventsToggle (yalnız client)
-- Events panelinin (Studio-dakı EventsUI) sol küncünə, "EVENTS" başlığı hündürlüyündə yarımşəffaf düymə qoyur.
-- Basanda panel sağa sürüşüb ekrandan çıxır (düymə ekranın sağ kənarında qalır), yenidən basanda geri gəlir.
-- Panelin mənbəyi src-də olmadığı üçün "EVENTS" başlığı və "Ki Rift" sətri ilə tapılır (LegendaryEventButton kimi).
local Players = game:GetService("Players")
local RunService = game:GetService("RunService")
local TweenService = game:GetService("TweenService")

local player = Players.LocalPlayer
local playerGui = player:WaitForChild("PlayerGui")

local HEADER_TEXT = "EVENTS"
local ROW_TEXT = "Time Chamber" -- köhnə "Ki Rift" (TimeChamberRename.build.lua)
local BTN_NAME = "KFF_EventsToggle"
local BTN_SIZE = 40
local GAP = 6
local SLIDE = TweenInfo.new(0.35, Enum.EasingStyle.Quint, Enum.EasingDirection.Out)

local isOpen = true
local panel: GuiObject? = nil
local header: GuiObject? = nil
local screen: ScreenGui? = nil
local button: TextButton? = nil
local openPos: UDim2 = UDim2.new()
local useVisible = false -- panel layout içindədirsə Position işləmir -> Visible ilə gizlət
local tween: Tween? = nil
local fitShift = 0 -- gui offset vahidində
local fitScaleObj: UIScale? = nil
local fitScaleBase = 1
local fitScaleSet = 1

local function textOf(inst: Instance): string?
	if inst:IsA("TextLabel") or inst:IsA("TextButton") then
		return (inst :: TextLabel).Text
	end
	return nil
end

local function hasText(root: Instance, s: string): boolean
	for _, d in ipairs(root:GetDescendants()) do
		local t = textOf(d)
		if t and string.find(t, s, 1, true) then
			return true
		end
	end
	return false
end

-- "EVENTS" başlığı -> "Ki Rift" sətrini də saxlayan ilk valideyn -> panel ölçülü ən böyük valideyn
local function findPanel(): (GuiObject?, GuiObject?, ScreenGui?)
	for _, d in ipairs(playerGui:GetDescendants()) do
		local t = textOf(d)
		if t and d.Name ~= BTN_NAME and #t < 24 and string.find(string.upper(t), HEADER_TEXT, 1, true) then
			local sg = d:FindFirstAncestorWhichIsA("ScreenGui")
			local node = d.Parent
			while node and node ~= sg and not hasText(node, ROW_TEXT) do
				node = node.Parent
			end
			if sg and node and node ~= sg and node:IsA("GuiObject") then
				local limit = sg.AbsoluteSize.X * 0.5
				while node.Parent and node.Parent:IsA("GuiObject") and (node.Parent :: GuiObject).AbsoluteSize.X < limit do
					node = node.Parent
				end
				return node :: GuiObject, d :: GuiObject, sg
			end
		end
	end
	return nil, nil, nil
end

local function apply(instant: boolean)
	if not panel then return end
	if button then
		button.Text = isOpen and "»" or "«"
	end
	if useVisible then
		panel.Visible = isOpen
		return
	end
	-- valideynin eni qədər sağa: panel tam ekrandan çıxır
	local target = isOpen and openPos or (openPos + UDim2.new(1, 0, 0, 0))
	if tween then
		tween:Cancel()
		tween = nil
	end
	if instant then
		panel.Position = target
	else
		tween = TweenService:Create(panel, SLIDE, { Position = target })
		tween:Play()
	end
end

local function makeButton(sg: ScreenGui): TextButton
	local b = Instance.new("TextButton")
	b.Name = BTN_NAME
	b.AnchorPoint = Vector2.new(0, 0.5)
	b.Size = UDim2.fromOffset(BTN_SIZE, BTN_SIZE)
	b.BackgroundColor3 = Color3.fromRGB(20, 20, 32)
	b.BackgroundTransparency = 0.55
	b.AutoButtonColor = true
	b.Font = Enum.Font.GothamBlack
	b.TextSize = 26
	b.TextColor3 = Color3.fromRGB(255, 255, 255)
	b.TextTransparency = 0.1
	b.Text = "»"
	b.ZIndex = 50
	local corner = Instance.new("UICorner")
	corner.CornerRadius = UDim.new(0, 10)
	corner.Parent = b
	local stroke = Instance.new("UIStroke")
	stroke.ApplyStrokeMode = Enum.ApplyStrokeMode.Border
	stroke.Color = Color3.fromRGB(255, 255, 255)
	stroke.Transparency = 0.55
	stroke.Thickness = 1.5
	stroke.Parent = b
	b.Activated:Connect(function()
		isOpen = not isOpen
		apply(false)
	end)
	b.Parent = sg
	return b
end

local function attach()
	if panel and panel.Parent and button and button.Parent and screen and screen.Parent then return end
	local p, h, sg = findPanel()
	if not p or not h or not sg then return end
	if button then
		button:Destroy()
	end
	panel, header, screen = p, h, sg
	local parent = p.Parent
	useVisible = parent ~= nil and parent:FindFirstChildWhichIsA("UIGridStyleLayout") ~= nil
	openPos = p.Position
	fitShift = 0
	fitScaleObj = nil
	button = makeButton(sg)
	apply(true)
end

-- Panel ekranın ortasından aşağı uzanır; sətir çoxdursa (Broly + SOS) telefonda alt sətirlər ekrandan çıxır.
-- Alt kənar ekrana sığmırsa panel yuxarı qaldırılır (topbar-a qədər), yenə sığmırsa PhoneTrim / öz UIScale ilə kiçildilir.
local FIT_MARGIN = 10
local FIT_TOP = 52

local function guiK(sg: ScreenGui): number
	local us = sg:FindFirstChildOfClass("UIScale")
	return (us and us.Scale > 0) and us.Scale or 1
end

local function fitPanel()
	if not (panel and screen and panel.Parent) or useVisible then return end
	local k = guiK(screen)
	local H = screen.AbsoluteSize.Y
	local relTop = panel.AbsolutePosition.Y - screen.AbsolutePosition.Y
	local h = panel.AbsoluteSize.Y
	-- köçürülməmiş üst kənar (piksel)
	local baseTop = relTop + fitShift * k
	local over = baseTop + h - (H - FIT_MARGIN)
	local shiftPx = math.clamp(over, 0, math.max(0, baseTop - FIT_TOP))
	local newShift = shiftPx / k
	if math.abs(newShift - fitShift) > 0.5 then
		local d = newShift - fitShift
		fitShift = newShift
		openPos = openPos - UDim2.fromOffset(0, d)
		if not (tween and tween.PlaybackState == Enum.PlaybackState.Playing) then
			panel.Position = isOpen and openPos or (openPos + UDim2.new(1, 0, 0, 0))
		end
	end
	-- qaldırmaq bəs etmir -> kiçilt
	local sc = panel:FindFirstChildOfClass("UIScale")
	if not sc then
		sc = Instance.new("UIScale")
		sc.Name = "KFF_FitScale"
		sc.Parent = panel
	end
	if sc ~= fitScaleObj or math.abs(sc.Scale - fitScaleSet) > 0.001 then
		fitScaleObj, fitScaleBase, fitScaleSet = sc, sc.Scale, sc.Scale -- başqa skript dəyişib -> yeni baza
	end
	local avail = H - FIT_MARGIN - FIT_TOP
	local unscaledH = h / math.max(fitScaleSet, 0.05)
	local want = math.min(fitScaleBase, math.max(0.55, avail / math.max(unscaledH, 1)))
	if math.abs(want - fitScaleSet) > 0.01 then
		fitScaleSet = want
		sc.Scale = want
	end
end

-- düymə panelin sol kənarını izləyir; panel ekrandan çıxanda sağ kənarda qalır
RunService.RenderStepped:Connect(function()
	pcall(fitPanel)
	if not (button and panel and header and screen) or not button.Parent then return end
	local origin = screen.AbsolutePosition
	local k = guiK(screen)
	local maxX = screen.AbsoluteSize.X - (BTN_SIZE + GAP) * k
	local x = panel.AbsolutePosition.X - origin.X - (BTN_SIZE + GAP) * k
	if useVisible and not isOpen then
		x = maxX
	end
	local y = header.AbsolutePosition.Y - origin.Y + header.AbsoluteSize.Y / 2
	-- hesab pikseldədir, Position isə gui-nin UIScale-i (MobileScale) ilə böyüyür -> offset vahidinə çevir
	button.Position = UDim2.fromOffset(math.min(x, maxX) / k, y / k)
end)

---------------------------------------------------------------- Contract (Quest) paneli Events-in üstünə qalxır (üst-üstə düşməsin)
local CONTRACT_TEXT = "CONTRACT"
local CONTRACT_GAP = 8
local contract: GuiObject? = nil
local contractBase: UDim2 = UDim2.new()
local contractShift = 0

local function findContract(): GuiObject?
	if not panel or not screen then return nil end
	for _, d in ipairs(playerGui:GetDescendants()) do
		local t = textOf(d)
		if t and #t < 32 and string.find(t, CONTRACT_TEXT, 1, true) and not d:IsDescendantOf(panel) then
			local sg = d:FindFirstAncestorWhichIsA("ScreenGui")
			local node = d.Parent
			if sg and node and node ~= sg and node:IsA("GuiObject") then
				local limit = sg.AbsoluteSize.X * 0.5
				while node.Parent and node.Parent ~= sg and node.Parent:IsA("GuiObject")
					and (node.Parent :: GuiObject).AbsoluteSize.X < limit and not panel:IsDescendantOf(node.Parent) do
					node = node.Parent
				end
				if not panel:IsDescendantOf(node) then
					return node :: GuiObject
				end
			end
		end
	end
	return nil
end

local function attachContract()
	if contract and contract.Parent then return end
	local c = findContract()
	if not c then return end
	contract = c
	contractBase = c.Position
	contractShift = 0
end

RunService.RenderStepped:Connect(function()
	if not (contract and contract.Parent and panel and panel.Parent) then return end
	-- köçürülməmiş (orijinal) alt kənar
	local bottom = contract.AbsolutePosition.Y + contract.AbsoluteSize.Y + contractShift
	local top = contract.AbsolutePosition.Y + contractShift
	local need = bottom - (panel.AbsolutePosition.Y - CONTRACT_GAP)
	need = math.clamp(need, 0, math.max(0, top - GAP)) -- ekranın yuxarısından çıxmasın
	if math.abs(need - contractShift) > 0.5 then
		contractShift = need
		local csg = contract:FindFirstAncestorWhichIsA("ScreenGui")
		contract.Position = contractBase - UDim2.fromOffset(0, need / (csg and guiK(csg) or 1))
	end
end)

-- EventsUI gec yarana və ya respawn-da yenidən qurula bilər -> mütəmadi yoxla
while true do
	pcall(attach)
	pcall(attachContract)
	task.wait(2)
end
