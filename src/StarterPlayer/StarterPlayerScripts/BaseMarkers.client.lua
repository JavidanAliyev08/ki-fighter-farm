-- LocalScript: StarterPlayerScripts/BaseMarkers
-- Hər base-in üstündə xəritə işarəsi: sahibinin avatarı halqa içində + adı. Öz base-in qızılı, başqaları ağ.
-- Uzaqdan ölçüsü az dəyişir və evlərin arxasından da görünür; base-ə yaxınlaşanda yığılıb yox olur.
-- Yalnız client. Sahib = Plot atributu OwnerUserId (0 = boş base, işarə yoxdur).
local Players = game:GetService("Players")
local RunService = game:GetService("RunService")

local player = Players.LocalPlayer
local playerGui = player:WaitForChild("PlayerGui")
if playerGui:FindFirstChild("KFF_BaseMarkers") then return end -- ikinci nüsxə işləməsin

local HEIGHT = 58 -- işarənin ucu Base mərkəzindən nə qədər yuxarıdır (2-ci mərtəbənin toriisi ~42)
local HIDE_NEAR, SHOW_NEAR = 75, 110 -- kameradan base mərkəzinə üfüqi məsafə: bundan yaxında yoxdur / tam ölçü
local BIG_AT, SMALL_AT = 150, 900 -- ölçü bu məsafələr arasında 1 -> SMALL
local SMALL = 0.7
local HIDE_FAR = 1700 -- arenalar və kəsik səhnələr xəritədən uzaqdır
local MINE, OTHER = Color3.fromRGB(255, 201, 60), Color3.fromRGB(255, 255, 255)

-- Streaming açıq qalsa, uzaq Base hissəsi client-də olmaya bilər: xəritədəki yerlər
local CENTERS = {
	Plot1 = Vector3.new(520, 1, 0), Plot2 = Vector3.new(367.7, 1, 367.7),
	Plot3 = Vector3.new(0, 1, 520), Plot4 = Vector3.new(-367.7, 1, 367.7),
	Plot5 = Vector3.new(-520, 1, 0), Plot6 = Vector3.new(-367.7, 1, -367.7),
	Plot7 = Vector3.new(0, 1, -520), Plot8 = Vector3.new(367.7, 1, -367.7),
}

local folder = Instance.new("Folder")
folder.Name = "KFF_BaseMarkers"
folder.Parent = playerGui

local function round(gui: GuiObject)
	local c = Instance.new("UICorner")
	c.CornerRadius = UDim.new(1, 0)
	c.Parent = gui
end

local function build(plotName: string, center: Vector3)
	local at = Instance.new("Attachment") -- Terrain həmişə yüklüdür
	at.Name = "BaseMarker_" .. plotName
	at.Parent = workspace.Terrain
	at.WorldPosition = center + Vector3.new(0, HEIGHT, 0)

	local bb = Instance.new("BillboardGui")
	bb.Name = plotName
	bb.Adornee = at
	bb.Size = UDim2.fromOffset(190, 134)
	bb.SizeOffset = Vector2.new(0, 0.5) -- alt kənar (ucu) nöqtənin üstündə
	bb.AlwaysOnTop = true
	bb.LightInfluence = 0
	bb.MaxDistance = math.huge
	bb.ResetOnSpawn = false
	bb.ZIndexBehavior = Enum.ZIndexBehavior.Sibling
	bb.Enabled = false

	local root = Instance.new("Frame")
	root.BackgroundTransparency = 1
	root.AnchorPoint = Vector2.new(0.5, 1)
	root.Position = UDim2.fromScale(0.5, 1)
	root.Size = UDim2.fromOffset(190, 134)
	root.Parent = bb
	local scale = Instance.new("UIScale")
	scale.Parent = root

	local tail = Instance.new("Frame") -- 45° dönmüş kvadratın alt küncü = işarənin ucu
	tail.AnchorPoint = Vector2.new(0.5, 0.5)
	tail.Position = UDim2.new(0.5, 0, 0, 107)
	tail.Size = UDim2.fromOffset(34, 34)
	tail.Rotation = 45
	tail.BorderSizePixel = 0
	tail.Parent = root

	local ring = Instance.new("Frame")
	ring.AnchorPoint = Vector2.new(0.5, 0)
	ring.Position = UDim2.new(0.5, 0, 0, 28)
	ring.Size = UDim2.fromOffset(86, 86)
	ring.BorderSizePixel = 0
	ring.ZIndex = 2
	round(ring)
	ring.Parent = root

	local img = Instance.new("ImageLabel")
	img.AnchorPoint = Vector2.new(0.5, 0.5)
	img.Position = UDim2.fromScale(0.5, 0.5)
	img.Size = UDim2.fromOffset(74, 74)
	img.BackgroundColor3 = Color3.fromRGB(205, 220, 240)
	img.BorderSizePixel = 0
	round(img)
	img.Parent = ring

	local name = Instance.new("TextLabel")
	name.BackgroundTransparency = 1
	name.Size = UDim2.new(1, 0, 0, 24)
	name.Font = Enum.Font.GothamBlack
	name.TextSize = 19
	name.TextTruncate = Enum.TextTruncate.AtEnd
	name.ZIndex = 3
	local st = Instance.new("UIStroke")
	st.Thickness = 2.5
	st.Color = Color3.fromRGB(16, 19, 31)
	st.Parent = name
	name.Parent = root

	bb.Parent = folder
	return { at = at, bb = bb, scale = scale, tail = tail, ring = ring, img = img, name = name, center = center, owner = 0 }
end

local markers = {}

local function setName(m)
	local p = Players:GetPlayerByUserId(m.owner)
	if p then m.name.Text = p.DisplayName end
end

local function watch(plot: Instance)
	local center = CENTERS[plot.Name]
	local base = plot:FindFirstChild("Base")
	if base and base:IsA("BasePart") then center = base.Position end
	if not center or markers[plot] then return end
	local m = build(plot.Name, center)
	markers[plot] = m

	local function refresh()
		local id = tonumber(plot:GetAttribute("OwnerUserId")) or 0
		m.owner = id
		m.name.Text = ""
		if id == 0 then
			m.img.Image = ""
			return
		end
		local color = if id == player.UserId then MINE else OTHER
		m.ring.BackgroundColor3 = color
		m.tail.BackgroundColor3 = color
		m.name.TextColor3 = color
		-- Studio test oyunçularının id-si mənfidir, onların avatarı yoxdur: Roblox hesabının şəkli
		m.img.Image = ("rbxthumb://type=AvatarHeadShot&id=%d&w=150&h=150"):format(math.max(id, 1))
		setName(m)
	end
	plot:GetAttributeChangedSignal("OwnerUserId"):Connect(refresh)
	refresh()
end

local plots = workspace:WaitForChild("Plots")
plots.ChildAdded:Connect(watch)
plots.ChildRemoved:Connect(function(plot)
	local m = markers[plot]
	if not m then return end
	markers[plot] = nil
	m.bb:Destroy()
	m.at:Destroy()
end)
for _, p in ipairs(plots:GetChildren()) do watch(p) end
-- atribut oyunçudan əvvəl gələ bilər
Players.PlayerAdded:Connect(function()
	for _, m in pairs(markers) do
		if m.owner ~= 0 then setName(m) end
	end
end)

RunService.PreRender:Connect(function()
	local cam = workspace.CurrentCamera
	if not cam then return end
	local pos = cam.CFrame.Position
	local cine = cam.CameraType == Enum.CameraType.Scriptable -- kəsik səhnədə gizli
	local screen = math.clamp(cam.ViewportSize.Y / 800, 0.6, 1.15) -- telefonda kiçik
	for _, m in pairs(markers) do
		local k = 0
		if m.owner ~= 0 and not cine then
			local d = pos - m.center
			local flat = Vector3.new(d.X, 0, d.Z).Magnitude
			local dist = d.Magnitude
			if dist < HIDE_FAR then
				local near = math.clamp((flat - HIDE_NEAR) / (SHOW_NEAR - HIDE_NEAR), 0, 1)
				local far = math.clamp((dist - BIG_AT) / (SMALL_AT - BIG_AT), 0, 1)
				k = near * (1 + (SMALL - 1) * far) * screen
			end
		end
		local on = k > 0.02
		if m.bb.Enabled ~= on then m.bb.Enabled = on end
		if on and math.abs(m.scale.Scale - k) > 0.003 then m.scale.Scale = k end
	end
end)
