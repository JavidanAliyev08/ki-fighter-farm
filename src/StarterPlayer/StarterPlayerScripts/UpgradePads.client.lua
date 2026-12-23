-- src-managed: Slotların qarşısındakı mini upgrade panelləri (GameServer addPadUpgrade "KFF_UpgradePanel" tag-ı ilə qurur).
-- Rejim seçimi x1 / x10 / MAX (bütün panellər üçün ortaq), qiymət seçilən rejimə görə hesablanır.
-- Düymə -> Request("PadUpgrade", slot, mode). Başqasının plotunda yalnız səviyyə göstərilir.
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local CollectionService = game:GetService("CollectionService")
local TweenService = game:GetService("TweenService")

local player = Players.LocalPlayer
local Shared = ReplicatedStorage:WaitForChild("Shared")
local Config = require(Shared:WaitForChild("GameConfig"))
local Remotes = ReplicatedStorage:WaitForChild("Remotes")
local RequestFn = Remotes:WaitForChild("Request")
local DataEvent = Remotes:WaitForChild("DataUpdate")

local fmt = Config.FormatKi or Config.FormatNumber -- bu skriptdə yalnız Ki göstərilir
local CUR = Config.CurrencyName
local FONT = Enum.Font.FredokaOne
local RGB = Color3.fromRGB

local MODES = { { key = 1, text = "x1" }, { key = 10, text = "x10" }, { key = "max", text = "MAX" } }
local C_GREEN = RGB(70, 210, 110)
local C_GREY = RGB(90, 95, 115)
local C_MODE = RGB(55, 70, 110)
local C_MODE_ON = RGB(80, 200, 255)
local C_GOLD = RGB(255, 210, 70)

local mode = 1
local coins = 0
local busy = false
local guis = {} -- [panel] = { gui = SurfaceGui, ... }

local function corner(p, r)
	local c = Instance.new("UICorner")
	c.CornerRadius = UDim.new(0, r or 12)
	c.Parent = p
end
local function stroke(p, t, color)
	local s = Instance.new("UIStroke")
	s.Thickness = t or 2
	s.Color = color or Color3.new(0, 0, 0)
	s.ApplyStrokeMode = Enum.ApplyStrokeMode.Border
	s.Parent = p
end
local function text(parent, cls, txt, pos, size, color)
	local l = Instance.new(cls)
	l.BackgroundTransparency = 1
	l.Font = FONT
	l.TextScaled = true
	l.Text = txt
	l.Position = pos
	l.Size = size
	l.TextColor3 = color or Color3.new(1, 1, 1)
	local st = Instance.new("UIStroke")
	st.Thickness = 2
	st.Parent = l
	l.Parent = parent
	return l
end
local function btn(parent, txt, pos, size, color)
	local b = text(parent, "TextButton", txt, pos, size)
	b.BackgroundTransparency = 0
	b.BackgroundColor3 = color
	b.AutoButtonColor = true
	corner(b, 12)
	stroke(b, 3)
	local pad = Instance.new("UIPadding")
	pad.PaddingTop = UDim.new(0, 6)
	pad.PaddingBottom = UDim.new(0, 6)
	pad.Parent = b
	return b
end

-- seçilən rejimdə neçə level və neçəyə: n, total, affordable
local function preview(id: string, lv: number, variant: string?, m)
	local isMax = m == "max"
	local want = isMax and math.huge or m
	local n, total = 0, 0
	while n < want and lv + n < Config.MaxLevel do
		local c = Config.GetUpgradeCost(id, lv + n, variant)
		if isMax and total + c > coins then break end
		total += c
		n += 1
	end
	if n == 0 and lv < Config.MaxLevel then
		return 1, Config.GetUpgradeCost(id, lv, variant), false
	end
	return n, total, coins >= total
end

local function render(panel: BasePart)
	local g = guis[panel]
	if not g then return end
	local id = panel:GetAttribute("FighterId")
	local lv = panel:GetAttribute("Level") or 1
	local variant = panel:GetAttribute("Variant")
	local mine = panel:GetAttribute("OwnerUserId") == player.UserId
	local maxed = lv >= Config.MaxLevel

	g.can = false
	g.maxLabel.Visible = maxed
	g.main.Visible = not maxed
	if maxed then
		g.maxLabel.Text = "MAX LEVEL  Lv " .. lv
		return
	end
	g.up.Visible = mine
	g.modes.Visible = mine
	if not mine then
		g.lv.Text = "Lv " .. lv .. " / " .. Config.MaxLevel
		g.cost.Text = ""
		return
	end
	local ok, n, total, can = pcall(preview, id, lv, variant, mode)
	if not ok then return end
	g.can = can
	g.lv.Text = "Lv " .. lv .. "  →  " .. (lv + n)
	g.cost.Text = fmt(total) .. " " .. CUR
	g.cost.TextColor3 = can and C_GOLD or RGB(255, 90, 90)
	g.up.BackgroundColor3 = can and C_GREEN or C_GREY
	for key, b in pairs(g.modeBtns) do
		b.BackgroundColor3 = (key == mode) and C_MODE_ON or C_MODE
	end
end

-- level-up almaq mümkün olanda panelin çərçivəsi qızılı nəfəs alır və ox tullanır
task.spawn(function()
	local BLUE = RGB(80, 200, 255)
	while true do
		task.wait(0.07)
		local k = 0.5 + 0.5 * math.sin(os.clock() * 4.5)
		for panel, g in pairs(guis) do
			if g.can or g.glow then
				local rim = panel.Parent and panel.Parent:FindFirstChild("Rim")
				if rim then rim.Color = g.can and BLUE:Lerp(C_GOLD, 0.35 + 0.65 * k) or BLUE end
				g.up.Position = UDim2.fromScale(0.015, 0.06 - (g.can and 0.05 * k or 0))
				g.glow = g.can
			end
		end
	end
end)

local function renderAll()
	for panel in pairs(guis) do
		render(panel)
	end
end

local function pop(obj: GuiObject)
	local sc = obj:FindFirstChildOfClass("UIScale") or Instance.new("UIScale")
	sc.Parent = obj
	sc.Scale = 0.85
	TweenService:Create(sc, TweenInfo.new(0.2, Enum.EasingStyle.Back, Enum.EasingDirection.Out), { Scale = 1 }):Play()
end

local function doUpgrade(panel: BasePart, upBtn: GuiObject)
	if busy then return end
	busy = true
	pop(upBtn)
	pcall(function()
		RequestFn:InvokeServer("PadUpgrade", panel:GetAttribute("Slot"), mode)
	end)
	busy = false
end

local function add(panel: Instance)
	if not panel:IsA("BasePart") or guis[panel] then return end
	local gui = Instance.new("SurfaceGui")
	gui.Name = "UpgradePanelGui"
	gui.Adornee = panel
	gui.Face = Enum.NormalId.Front
	gui.SizingMode = Enum.SurfaceGuiSizingMode.PixelsPerStud
	gui.PixelsPerStud = 60
	gui.LightInfluence = 0
	gui.MaxDistance = 70
	gui.ResetOnSpawn = false
	gui.ZIndexBehavior = Enum.ZIndexBehavior.Sibling

	-- panel uzununadır (en 6..12 stud, hündürlük 2.4): hər şey scale ilə
	local main = Instance.new("Frame")
	main.BackgroundTransparency = 1
	main.Size = UDim2.fromScale(1, 1)
	main.Parent = gui

	local up = btn(main, "⬆", UDim2.fromScale(0.015, 0.06), UDim2.fromScale(0.22, 0.88), C_GREEN)
	local ar = Instance.new("UIAspectRatioConstraint")
	ar.AspectRatio = 1.2
	ar.Parent = up
	local lv = text(main, "TextLabel", "", UDim2.fromScale(0.25, 0.04), UDim2.fromScale(0.41, 0.48))
	local cost = text(main, "TextLabel", "", UDim2.fromScale(0.25, 0.54), UDim2.fromScale(0.41, 0.4), C_GOLD)

	local modes = Instance.new("Frame")
	modes.BackgroundTransparency = 1
	modes.Position = UDim2.fromScale(0.67, 0.14)
	modes.Size = UDim2.fromScale(0.32, 0.72)
	modes.Parent = main
	local modeBtns = {}
	for i, m in ipairs(MODES) do
		local b = btn(modes, m.text, UDim2.fromScale((i - 1) * 0.345, 0), UDim2.fromScale(0.31, 1), C_MODE)
		modeBtns[m.key] = b
		b.Activated:Connect(function()
			mode = m.key
			pop(b)
			renderAll()
		end)
	end

	local maxLabel = text(gui, "TextLabel", "", UDim2.fromScale(0.03, 0.12), UDim2.fromScale(0.94, 0.76), C_GOLD)
	maxLabel.Visible = false

	up.Activated:Connect(function()
		doUpgrade(panel :: BasePart, up)
	end)

	guis[panel] = { gui = gui, main = main, up = up, lv = lv, cost = cost, modes = modes, modeBtns = modeBtns, maxLabel = maxLabel }
	gui.Parent = player:WaitForChild("PlayerGui")
	render(panel :: BasePart)
end

local function remove(panel: Instance)
	local g = guis[panel]
	if g then
		g.gui:Destroy()
		guis[panel] = nil
	end
end

CollectionService:GetInstanceAddedSignal("KFF_UpgradePanel"):Connect(add)
CollectionService:GetInstanceRemovedSignal("KFF_UpgradePanel"):Connect(remove)
for _, p in ipairs(CollectionService:GetTagged("KFF_UpgradePanel")) do
	add(p)
end

DataEvent.OnClientEvent:Connect(function(data)
	if type(data) == "table" and type(data.Coins) == "number" then
		coins = data.Coins
		renderAll()
	end
end)
