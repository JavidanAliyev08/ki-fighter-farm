-- LocalScript: StarterPlayer/StarterPlayerScripts/BlackGokuEventButton (yalnız client)
-- Events panelinə (Studio-dakı EventsUI) Broly sətrinin düz altına Black Goku boss event sətri əlavə edir.
-- Başlıq "SOS from the future" (bossun adı çəkilmir). LegendaryEventButton kimi: "Gravity Dome" sətri klonlanır,
-- çəhrayı-bənövşəyi rəngə boyanır.
-- Panel yeni sətri tutmursa hündürlüyü artırılır. GO -> Remotes.BlackGokuEnter (arenaya teleport).
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local TweenService = game:GetService("TweenService")

local player = Players.LocalPlayer
local playerGui = player:WaitForChild("PlayerGui")

local TEMPLATE_TEXT = "Gravity Dome" -- klonlanan sətir
local NEIGHBOR_TEXT = "Time Chamber"      -- sətirlərin konteynerini tapmaq üçün
local BROLY_ROW = "LegendarySSJEvent" -- LegendaryEventButton.client.lua-nın sətri (bunun altına qoyulur)
local ROW_NAME = "BlackGokuEvent"
local TITLE = "SOS from the future" -- bossun adı çəkilmir (referans)
local STATUS = "Incoming transmission..."
local PINK = Color3.fromRGB(255, 90, 215)      -- başlıq
local LAVENDER = Color3.fromRGB(215, 150, 255) -- başlıq nəbzi
local HUE = 0.86 -- çəhrayı-bənövşəyi (magenta)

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
local function findTemplateRow(): GuiObject?
	for _, title in ipairs(playerGui:GetDescendants()) do
		local t = textOf(title)
		if t and string.find(t, TEMPLATE_TEXT, 1, true) and not title:FindFirstAncestor(ROW_NAME) and not title:FindFirstAncestor(BROLY_ROW) then
			local node: Instance = title
			while node.Parent and node.Parent ~= playerGui do
				local parent = node.Parent :: Instance
				for _, sib in ipairs(parent:GetChildren()) do
					if sib ~= node and sib.Name ~= ROW_NAME and sib.Name ~= BROLY_ROW and findText(sib, NEIGHBOR_TEXT) then
						return node :: GuiObject
					end
				end
				node = parent
			end
		end
	end
	return nil
end

-- rəngli hissələri çəhrayı-bənövşəyi çalara keçirir (parlaqlıq/doyma qalır -> digər sətirlər kimi tünd fon)
local function tint(c: Color3): Color3
	local _, s, v = c:ToHSV()
	if s < 0.12 then return c end -- ağ / boz / qara toxunulmur
	return Color3.fromHSV(HUE, s, v)
end

local function bottomOf(g: GuiObject): number
	return g.AbsolutePosition.Y + g.AbsoluteSize.Y
end

-- panel (konteyner və onun valideynləri) yeni sətri tutmursa hündürlüyünü artırır
local function growToFit(container: Instance, row: GuiObject, margin: number)
	local need = bottomOf(row) + margin
	local node: Instance? = container
	while node and node:IsA("GuiObject") do
		local g = node :: GuiObject
		if g:IsA("ScrollingFrame") then
			local sf = g :: ScrollingFrame
			if sf.AutomaticCanvasSize == Enum.AutomaticSize.None then
				local canvasBottom = sf.AbsolutePosition.Y - sf.CanvasPosition.Y + sf.AbsoluteCanvasSize.Y
				if canvasBottom < need then
					sf.CanvasSize += UDim2.fromOffset(0, math.ceil(need - canvasBottom))
				end
			end
			return -- sürüşən siyahı: çərçivənin özü böyüməsin
		end
		if g.AutomaticSize ~= Enum.AutomaticSize.Y and g.AutomaticSize ~= Enum.AutomaticSize.XY then
			local short = need - bottomOf(g)
			if short > 0 then
				g.Size += UDim2.fromOffset(0, math.ceil(short))
			end
		end
		node = g.Parent
	end
end

local statusLbl: TextLabel? = nil
local flashUntil = 0

task.spawn(function()
	while true do
		if statusLbl and statusLbl.Parent and os.clock() >= flashUntil then
			-- qurbangah vəziyyəti (BlackGokuService: arena atributu AltarState)
			local arena = workspace:FindFirstChild("BlackGokuArena")
			local st = arena and arena:GetAttribute("AltarState")
			statusLbl.Text = st == "Fight" and "The Calamity is here!"
				or ((st == "Placing" or st == "Summoned") and "The Calamity is coming!" or STATUS)
		end
		task.wait(0.5)
	end
end)

local function build()
	local template = findTemplateRow()
	if not template then return end
	local container = template.Parent :: Instance
	if container:FindFirstChild(ROW_NAME) then return end
	local broly = container:FindFirstChild(BROLY_ROW) :: GuiObject?
	if not broly then return end -- Broly sətri hələ qurulmayıb (növbəti yoxlamada)

	-- Broly sətrinin altı ilə panelin altı arasındakı boşluq (yeni sətirdən sonra da eyni qalsın)
	local margin = math.max(8, bottomOf(container :: GuiObject) - bottomOf(broly))

	local row = template:Clone()
	row.Name = ROW_NAME

	local newTitle: TextLabel? = nil
	local status: TextLabel? = nil
	for _, d in ipairs({ row, unpack(row:GetDescendants()) }) do
		local t = textOf(d)
		if t and string.find(t, TEMPLATE_TEXT, 1, true) then
			newTitle = d :: any
			(d :: TextLabel).Text = TITLE
		elseif t and t ~= "" and #t > 3 and not status then
			status = d :: any
			(d :: TextLabel).Text = STATUS
		end
		if d:IsA("GuiObject") then
			d.BackgroundColor3 = tint(d.BackgroundColor3)
		end
		if d:IsA("TextLabel") or d:IsA("TextButton") then
			d.TextColor3 = tint(d.TextColor3)
			d.TextStrokeColor3 = tint(d.TextStrokeColor3)
		end
		if d:IsA("ImageLabel") or d:IsA("ImageButton") then
			d.ImageColor3 = tint(d.ImageColor3)
		end
		if d:IsA("UIStroke") then
			d.Color = tint(d.Color)
		elseif d:IsA("UIGradient") then
			local kps = {}
			for _, kp in ipairs(d.Color.Keypoints) do
				table.insert(kps, ColorSequenceKeypoint.new(kp.Time, tint(kp.Value)))
			end
			d.Color = ColorSequence.new(kps)
		end
	end
	statusLbl = status
	if newTitle then newTitle.TextColor3 = PINK end

	-- yerləşmə: Broly sətrinin düz altı
	local layout = container:FindFirstChildWhichIsA("UIGridStyleLayout")
	if layout then
		for _, sib in ipairs(container:GetChildren()) do
			if sib ~= broly and sib:IsA("GuiObject") and sib.LayoutOrder > broly.LayoutOrder then
				sib.LayoutOrder += 1
			end
		end
		row.LayoutOrder = broly.LayoutOrder + 1
	else
		-- sətirlər arası addım = Broly ilə Gravity Dome arasındakı fərq
		row.Position = broly.Position + (broly.Position - template.Position)
	end
	row.Parent = container

	-- yerləşəndən sonra panel lazım olsa böyüyür
	task.defer(function()
		task.wait()
		if row.Parent then growToFit(container, row, margin) end
	end)

	-- çəhrayı parıltı (nəbz)
	local rowStroke = row:FindFirstChildOfClass("UIStroke")
	local glow = rowStroke or Instance.new("UIStroke")
	if not rowStroke then
		glow.Color = PINK
		glow.Thickness = 2
		glow.ApplyStrokeMode = Enum.ApplyStrokeMode.Border
		glow.Parent = row
	end
	TweenService:Create(glow, TweenInfo.new(0.9, Enum.EasingStyle.Sine, Enum.EasingDirection.InOut, -1, true),
		{ Thickness = glow.Thickness + 2, Transparency = 0.4 }):Play()
	if newTitle then
		TweenService:Create(newTitle, TweenInfo.new(0.9, Enum.EasingStyle.Sine, Enum.EasingDirection.InOut, -1, true),
			{ TextColor3 = LAVENDER }):Play()
	end

	-- klik: arenanın girişinə teleport (BlackGokuService.Enter)
	local enterEvent = ReplicatedStorage:WaitForChild("Remotes"):WaitForChild("BlackGokuEnter") :: RemoteEvent
	local lastClick = 0
	local function onClick()
		if os.clock() - lastClick < 1 then return end
		lastClick = os.clock()
		if status then
			status.Text = "Opening the time gate..."
			flashUntil = os.clock() + 2
		end
		enterEvent:FireServer()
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
