-- LocalScript: StarterPlayerScripts/TraderUI (yalnız client)
-- Trader (SellShop) prompt-u açır: kapsul siyahısı, seçmək üçün klik, "Sell Selected" və "Sell All".
-- Server: Remotes.TraderOpen (açır), Request "SellCapsules" (uid siyahısı qəbul edir, qiyməti server hesablayır).
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Config = require(Shared:WaitForChild("GameConfig"))
local Remotes = ReplicatedStorage:WaitForChild("Remotes")
local Request = Remotes:WaitForChild("Request")
local DataUpdate = Remotes:WaitForChild("DataUpdate")
local TraderOpen = Remotes:WaitForChild("TraderOpen")

local SELL_RATE = 0.5 -- GameServer CAPSULE_SELL_RATE ilə eyni olmalıdır
local PANEL = Color3.fromRGB(40, 37, 58)
local CARD = Color3.fromRGB(52, 48, 74)
local SELECTED = Color3.fromRGB(90, 180, 90)
local GOLD = Color3.fromRGB(255, 200, 60)
local FONT = Enum.Font.FredokaOne

local player = Players.LocalPlayer
local capsules = {} -- [uid] = capsuleId
local selected = {} -- [uid] = true
local busy = false

local gui = Instance.new("ScreenGui")
gui.Name = "TraderUI"
gui.ResetOnSpawn = false
gui.DisplayOrder = 40
gui.Enabled = false
gui.Parent = player:WaitForChild("PlayerGui")

local panel = Instance.new("Frame")
panel.AnchorPoint = Vector2.new(0.5, 0.5)
panel.Position = UDim2.fromScale(0.5, 0.5)
panel.Size = UDim2.new(0.5, 0, 0.7, 0)
panel.BackgroundColor3 = PANEL
panel.BorderSizePixel = 0
panel.Parent = gui
local sizeLimit = Instance.new("UISizeConstraint")
sizeLimit.MinSize = Vector2.new(300, 380)
sizeLimit.MaxSize = Vector2.new(520, 620)
sizeLimit.Parent = panel
local pc = Instance.new("UICorner")
pc.CornerRadius = UDim.new(0, 16)
pc.Parent = panel
local ps = Instance.new("UIStroke")
ps.Color = GOLD
ps.Thickness = 3
ps.Parent = panel

local function label(parent: Instance, text: string, size: UDim2, pos: UDim2, color: Color3?, xAlign: Enum.TextXAlignment?): TextLabel
	local t = Instance.new("TextLabel")
	t.BackgroundTransparency = 1
	t.Size = size
	t.Position = pos
	t.Font = FONT
	t.TextScaled = true
	t.TextColor3 = color or Color3.new(1, 1, 1)
	t.TextXAlignment = xAlign or Enum.TextXAlignment.Left
	t.Text = text
	t.Parent = parent
	return t
end

local function button(parent: Instance, text: string, size: UDim2, pos: UDim2, color: Color3): TextButton
	local b = Instance.new("TextButton")
	b.Size = size
	b.Position = pos
	b.BackgroundColor3 = color
	b.BorderSizePixel = 0
	b.Font = FONT
	b.TextScaled = true
	b.TextColor3 = Color3.new(1, 1, 1)
	b.Text = text
	b.AutoButtonColor = true
	b.Parent = parent
	local c = Instance.new("UICorner")
	c.CornerRadius = UDim.new(0, 10)
	c.Parent = b
	return b
end

local title = label(panel, "🛒 Trader — Sell Capsules", UDim2.new(1, -60, 0, 36), UDim2.fromOffset(16, 10), GOLD)
local closeBtn = button(panel, "X", UDim2.fromOffset(36, 36), UDim2.new(1, -46, 0, 10), Color3.fromRGB(200, 70, 80))

local info = label(panel, "", UDim2.new(1, -32, 0, 22), UDim2.fromOffset(16, 52), Color3.fromRGB(200, 200, 215))

local list = Instance.new("ScrollingFrame")
list.Position = UDim2.fromOffset(16, 82)
list.Size = UDim2.new(1, -32, 1, -220)
list.BackgroundColor3 = CARD
list.BorderSizePixel = 0
list.ScrollBarThickness = 6
list.CanvasSize = UDim2.new()
list.AutomaticCanvasSize = Enum.AutomaticSize.Y
list.Parent = panel
local lc = Instance.new("UICorner")
lc.CornerRadius = UDim.new(0, 10)
lc.Parent = list
local layout = Instance.new("UIListLayout")
layout.Padding = UDim.new(0, 6)
layout.SortOrder = Enum.SortOrder.LayoutOrder
layout.Parent = list
local pad = Instance.new("UIPadding")
pad.PaddingTop = UDim.new(0, 6)
pad.PaddingLeft = UDim.new(0, 6)
pad.PaddingRight = UDim.new(0, 6)
pad.Parent = list

local totalLbl = label(panel, "", UDim2.new(1, -32, 0, 24), UDim2.new(0, 16, 1, -132), GOLD)
local resultLbl = label(panel, "", UDim2.new(1, -32, 0, 22), UDim2.new(0, 16, 1, -104), Color3.fromRGB(180, 230, 180))
local sellSelBtn = button(panel, "Sell Selected", UDim2.new(0.5, -22, 0, 52), UDim2.new(0, 16, 1, -70), SELECTED)
local sellAllBtn = button(panel, "Sell All", UDim2.new(0.5, -22, 0, 52), UDim2.new(0.5, 6, 1, -70), Color3.fromRGB(230, 140, 40))

local function sellValue(capId: string): number
	local cube = Config.CapsuleById[capId]
	if not cube or not cube.price then return 0 end
	return math.floor(cube.price * SELL_RATE)
end

local function selectedTotal(): number
	local total = 0
	for uid in pairs(selected) do
		local capId = capsules[uid]
		if capId then total += sellValue(capId) end
	end
	return total
end

local function sellableUids(): { string }
	local out = {}
	for uid, capId in pairs(capsules) do
		if Config.CapsuleById[capId] and Config.CapsuleById[capId].price then
			table.insert(out, uid)
		end
	end
	table.sort(out)
	return out
end

local rows = {}
local refresh

local function rebuildList()
	for _, r in pairs(rows) do r:Destroy() end
	rows = {}
	local uids = sellableUids()
	for i, uid in ipairs(uids) do
		local capId = capsules[uid]
		local cube = Config.CapsuleById[capId]
		local row = button(list, "", UDim2.new(1, 0, 0, 44), UDim2.new(), CARD)
		row.LayoutOrder = i
		row.Name = uid
		row.Text = ""
		local box = Instance.new("Frame")
		box.Size = UDim2.fromOffset(26, 26)
		box.Position = UDim2.fromOffset(10, 9)
		box.BackgroundColor3 = selected[uid] and SELECTED or Color3.fromRGB(30, 28, 44)
		box.Parent = row
		local bc = Instance.new("UICorner")
		bc.CornerRadius = UDim.new(0, 6)
		bc.Parent = box
		local mark = label(box, selected[uid] and "✓" or "", UDim2.fromScale(1, 1), UDim2.new(), Color3.new(1, 1, 1))
		mark.TextXAlignment = Enum.TextXAlignment.Center
		local name = label(row, cube.name, UDim2.new(0.6, -50, 1, -8), UDim2.fromOffset(46, 4), Color3.new(1, 1, 1))
		name.TextScaled = true
		local val = label(row, Config.FormatNumber(sellValue(capId)) .. " " .. Config.CurrencyName,
			UDim2.new(0.4, -12, 1, -8), UDim2.new(0.6, 0, 0, 4), GOLD, Enum.TextXAlignment.Right)
		val.TextScaled = true
		row.MouseButton1Click:Connect(function()
			selected[uid] = (not selected[uid]) or nil
			refresh()
		end)
		rows[uid] = row
	end
	if #uids == 0 then
		local empty = label(list, "No capsules in your inventory", UDim2.new(1, -12, 0, 40), UDim2.new(), Color3.fromRGB(180, 180, 200), Enum.TextXAlignment.Center)
		empty.LayoutOrder = 1
		rows.empty = empty
	end
end

refresh = function()
	-- seçilmiş, artıq olmayan uid-ləri təmizlə
	for uid in pairs(selected) do
		if not capsules[uid] then selected[uid] = nil end
	end
	local count = 0
	for _ in pairs(selected) do count += 1 end
	info.Text = "Select capsules to sell (50% of their price)"
	totalLbl.Text = ("Selected: %d  •  Value: %s %s"):format(count, Config.FormatNumber(selectedTotal()), Config.CurrencyName)
	sellSelBtn.Text = count > 0 and ("Sell Selected (%d)"):format(count) or "Sell Selected"
	sellSelBtn.BackgroundColor3 = count > 0 and SELECTED or Color3.fromRGB(90, 85, 110)
	rebuildList()
end

local function sell(uids: { string })
	if busy or #uids == 0 then
		resultLbl.Text = #uids == 0 and "Nothing to sell" or resultLbl.Text
		return
	end
	busy = true
	local ok, res = pcall(function() return Request:InvokeServer("SellCapsules", uids) end)
	busy = false
	if ok and type(res) == "table" and res.ok then
		resultLbl.Text = ("Sold %d capsules for %s %s"):format(res.sold, Config.FormatNumber(res.value), Config.CurrencyName)
		selected = {}
	else
		resultLbl.Text = (ok and type(res) == "table" and res.msg) or "Sale failed"
	end
	refresh()
end

sellSelBtn.MouseButton1Click:Connect(function()
	local uids = {}
	for uid in pairs(selected) do table.insert(uids, uid) end
	sell(uids)
end)

sellAllBtn.MouseButton1Click:Connect(function()
	sell(sellableUids())
end)

closeBtn.MouseButton1Click:Connect(function()
	gui.Enabled = false
end)

TraderOpen.OnClientEvent:Connect(function()
	resultLbl.Text = ""
	selected = {}
	gui.Enabled = true
	refresh()
end)

DataUpdate.OnClientEvent:Connect(function(d)
	if type(d) ~= "table" or type(d.Capsules) ~= "table" then return end
	capsules = d.Capsules
	if gui.Enabled then refresh() end
end)
