-- src-managed: Events panelinə (Studio-dakı EventsUI) "The Legendary Super Saiyan" sətri əlavə edir.
-- EventsUI-nin mənbəyi src-də olmadığı üçün "Gravity Dome" sətri klonlanır və yaşıl rəngə boyanır.
-- GO -> Remotes.LegendaryEnter: server oyunçunu arenaya aparır və intro cutscene başlayır (LegendaryCutscene.client.lua).
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local TweenService = game:GetService("TweenService")

local player = Players.LocalPlayer
local playerGui = player:WaitForChild("PlayerGui")
local EnterEvent = ReplicatedStorage:WaitForChild("Remotes"):WaitForChild("LegendaryEnter")

local TEMPLATE_TEXT = "Gravity Dome" -- klonlanan sətir
local NEIGHBOR_TEXT = "Time Chamber"      -- sətirlərin konteynerini tapmaq üçün
local TITLE = "The Legendary Super Saiyan"
local STATUS = "Boss awakens - press GO!"
local ROW_NAME = "LegendarySSJEvent"
local GREEN = Color3.fromRGB(80, 255, 110)
local GREEN_DARK = Color3.fromRGB(20, 120, 45)

local function textOf(inst: Instance): string?
	if inst:IsA("TextLabel") or inst:IsA("TextButton") then
		return (inst :: TextLabel).Text
	end
	return nil
end

local function findText(root: Instance, s: string): GuiObject?
	for _, d in ipairs(root:GetDescendants()) do
		local t = textOf(d)
		if t and string.find(t, s, 1, true) then
			return d :: GuiObject
		end
	end
	return nil
end

-- şablon sətir: başlıqdan yuxarı qalxıb, valideyni qonşu sətri (Ki Rift) də saxlayan ilk element
local function findTemplateRow(): (GuiObject?, TextLabel?)
	for _, title in ipairs(playerGui:GetDescendants()) do
		local t = textOf(title)
		if t and string.find(t, TEMPLATE_TEXT, 1, true) and not title:FindFirstAncestor(ROW_NAME) then
			local node: Instance = title
			while node.Parent and node.Parent ~= playerGui do
				local parent = node.Parent :: Instance
				for _, sib in ipairs(parent:GetChildren()) do
					if sib ~= node and sib.Name ~= ROW_NAME and findText(sib, NEIGHBOR_TEXT) then
						return node :: GuiObject, title :: TextLabel
					end
				end
				node = parent
			end
		end
	end
	return nil, nil
end

-- şablonun rəngli hissələrini yaşıl çalara keçirir (parlaqlıq/doyma qalır -> digər sətirlər kimi tünd fon)
local GREEN_HUE = 0.36
local function toGreen(c: Color3): Color3
	local _, s, v = c:ToHSV()
	if s < 0.12 then return c end -- ağ / boz / qara toxunulmur
	return Color3.fromHSV(GREEN_HUE, s, v)
end

local statusLbl: TextLabel? = nil
local flashUntil = 0

local function flash(lbl: TextLabel?, text: string)
	if not lbl then return end
	lbl.Text = text
	flashUntil = os.clock() + 2
end

-- 40 dəqiqə countdown (server: workspace.NextBossAt). Countdown bitəndə və ya boss arenadadırsa "Boss awakens"
local function statusText(): string
	local arena = workspace:FindFirstChild("LegendaryArena")
	if arena and arena:FindFirstChild("LegendaryBoss") then return STATUS end
	local nextAt = workspace:GetAttribute("NextBossAt")
	if type(nextAt) ~= "number" then return "Boss in --:--" end
	local left = nextAt - workspace:GetServerTimeNow()
	if left <= 0 then return STATUS end
	return ("Boss in %02d:%02d"):format(math.floor(left / 60), math.floor(left % 60))
end

task.spawn(function()
	while true do
		if statusLbl and statusLbl.Parent and os.clock() >= flashUntil then
			statusLbl.Text = statusText()
		end
		task.wait(0.5)
	end
end)

local function build()
	local template, title = findTemplateRow()
	if not template or not title then return end
	local container = template.Parent :: Instance
	if container:FindFirstChild(ROW_NAME) then return end

	local row = template:Clone()
	row.Name = ROW_NAME

	local newTitle, status
	for _, d in ipairs({ row, unpack(row:GetDescendants()) }) do
		local t = textOf(d)
		if t and string.find(t, TEMPLATE_TEXT, 1, true) then
			newTitle = d
			d.Text = TITLE
		elseif t and (d:IsA("TextLabel") or d:IsA("TextButton")) and t ~= "" and #t > 3 then
			if not status then
				status = d
				statusLbl = d :: any
				d.Text = statusText()
				d.Text = STATUS
			end
		end
		-- bütün rəngləri yaşıl çalara keçir (digər sətirlər kimi: tünd fon, parlaq zolaq və düymə)
		if d:IsA("GuiObject") then
			d.BackgroundColor3 = toGreen(d.BackgroundColor3)
		end
		if d:IsA("TextLabel") or d:IsA("TextButton") then
			d.TextColor3 = toGreen(d.TextColor3)
			d.TextStrokeColor3 = toGreen(d.TextStrokeColor3)
		end
		if d:IsA("ImageLabel") or d:IsA("ImageButton") then
			d.ImageColor3 = toGreen(d.ImageColor3)
		end
		if d:IsA("UIStroke") then
			d.Color = toGreen(d.Color)
		elseif d:IsA("UIGradient") then
			local kps = {}
			for _, kp in ipairs(d.Color.Keypoints) do
				table.insert(kps, ColorSequenceKeypoint.new(kp.Time, toGreen(kp.Value)))
			end
			d.Color = ColorSequence.new(kps)
		end
	end
	if newTitle then newTitle.TextColor3 = GREEN end
	local rowStroke = row:FindFirstChildOfClass("UIStroke")

	-- yerləşmə: layout varsa LayoutOrder, yoxdursa sətirlər arası addım qədər aşağı
	local layout = container:FindFirstChildWhichIsA("UIGridStyleLayout")
	if layout then
		-- Gravity Dome-dan sonrakı hər şeyi (boşluq / spacer) bir pillə aşağı it -> sətir düz altına yapışır
		for _, sib in ipairs(container:GetChildren()) do
			if sib ~= template and sib:IsA("GuiObject") and sib.LayoutOrder > template.LayoutOrder then
				sib.LayoutOrder += 1
			end
		end
		row.LayoutOrder = template.LayoutOrder + 1
	else
		local neighbor
		for _, sib in ipairs(container:GetChildren()) do
			if sib ~= template and sib:IsA("GuiObject") and findText(sib, NEIGHBOR_TEXT) then neighbor = sib end
		end
		local step = neighbor and (template.Position - (neighbor :: GuiObject).Position) or UDim2.fromOffset(0, template.AbsoluteSize.Y + 6)
		row.Position = template.Position + step
	end
	row.Parent = container

	-- yoxlama: Gravity Dome ilə yeni sətir arası digər sətirlər arası boşluqla eyni olsun
	task.defer(function()
		task.wait()
		local neighbor: GuiObject? = nil
		for _, sib in ipairs(container:GetChildren()) do
			if sib ~= template and sib ~= row and sib:IsA("GuiObject") and findText(sib, NEIGHBOR_TEXT) then neighbor = sib end
		end
		local bottom = template.AbsolutePosition.Y + template.AbsoluteSize.Y
		local gap = neighbor and (template.AbsolutePosition.Y - (neighbor.AbsolutePosition.Y + neighbor.AbsoluteSize.Y)) or 6
		local extra = row.AbsolutePosition.Y - (bottom + gap)
		if math.abs(extra) < 2 then return end
		if layout then
			-- arada qalan görünməz element varsa onu sətrin arxasına at
			for _, sib in ipairs(container:GetChildren()) do
				if sib ~= row and sib ~= template and sib:IsA("GuiObject")
					and sib.AbsolutePosition.Y >= bottom - 1 and sib.AbsolutePosition.Y < row.AbsolutePosition.Y - 1 then
					sib.LayoutOrder = row.LayoutOrder + 1
				end
			end
		else
			row.Position -= UDim2.fromOffset(0, extra)
		end
	end)

	-- yaşıl parıltı (nəbz)
	local glow = rowStroke or Instance.new("UIStroke")
	if not rowStroke then
		glow.Color = GREEN
		glow.Thickness = 2
		glow.ApplyStrokeMode = Enum.ApplyStrokeMode.Border
		glow.Parent = row
	end
	TweenService:Create(glow, TweenInfo.new(0.8, Enum.EasingStyle.Sine, Enum.EasingDirection.InOut, -1, true),
		{ Thickness = glow.Thickness + 2, Transparency = 0.4 }):Play()
	if newTitle then
		TweenService:Create(newTitle, TweenInfo.new(0.8, Enum.EasingStyle.Sine, Enum.EasingDirection.InOut, -1, true),
			{ TextColor3 = Color3.fromRGB(190, 255, 190) }):Play()
	end

	-- klik: klonlanmış düymələrin bağlantısı yoxdur -> hamısı "Coming soon" göstərir
	local lastClick = 0
	local function onClick()
		if os.clock() - lastClick < 1 then return end
		lastClick = os.clock()
		flash(status :: TextLabel?, "⚡ Entering the wasteland...")
		EnterEvent:FireServer() -- LegendaryBossService: teleport + intro cutscene
	end
	for _, d in ipairs(row:GetDescendants()) do
		if d:IsA("GuiButton") then
			(d :: GuiButton).Activated:Connect(onClick)
		end
	end
	if row:IsA("GuiButton") then
		(row :: GuiButton).Activated:Connect(onClick)
	else
		local hit = Instance.new("TextButton")
		hit.Name = "Hit"
		hit.BackgroundTransparency = 1
		hit.Text = ""
		hit.Size = UDim2.fromScale(1, 1)
		hit.ZIndex = 0
		hit.Parent = row
		hit.Activated:Connect(onClick)
	end
end

-- EventsUI gec yarana və ya respawn-da yenidən qurula bilər -> mütəmadi yoxla
while true do
	pcall(build)
	task.wait(2)
end
