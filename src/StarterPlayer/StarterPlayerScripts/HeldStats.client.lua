-- LocalScript: StarterPlayer/StarterPlayerScripts/HeldStats (yalnız client)
-- Əldə tutulan fighter-in Ki/s və Power-ını ekranın aşağısında göstərir.
-- Dəyərlər server-də Tool atributlarından gəlir: KiPS, Power (GameServer syncTools).
local GameConfig = require(game:GetService("ReplicatedStorage"):WaitForChild("Shared"):WaitForChild("GameConfig"))
local Players = game:GetService("Players")

local player = Players.LocalPlayer

local function fmt(n: number): string
	local abs = math.abs(n)
	if abs >= 1e12 then return string.format("%.2fT", n / 1e12) end
	if abs >= 1e9 then return string.format("%.2fB", n / 1e9) end
	if abs >= 1e6 then return string.format("%.2fM", n / 1e6) end
	if abs >= 1e3 then return string.format("%.2fK", n / 1e3) end
	return tostring(math.floor(n))
end

-- karakterin başının üstündə mini BillboardGui (yalnız əldə tutulan fighter üçün)
local function makeBoard(head: BasePart): (BillboardGui, TextLabel)
	local bb = Instance.new("BillboardGui")
	bb.Name = "HeldStats"
	bb.Adornee = head
	bb.Size = UDim2.fromOffset(200, 44)
	bb.StudsOffset = Vector3.new(0, 1.2, 0)
	bb.SizeOffset = Vector2.new(0, 0.5) -- alt kənar başın üstündə qalır (sətir artdıqca yuxarı böyüyür)
	bb.AlwaysOnTop = true
	bb.MaxDistance = 80
	local label = Instance.new("TextLabel")
	label.Name = "Stats"
	label.Size = UDim2.fromScale(1, 1)
	label.BackgroundTransparency = 1
	label.Font = Enum.Font.GothamBold
	label.TextScaled = true
	label.TextColor3 = Color3.fromRGB(255, 255, 255)
	label.TextStrokeColor3 = Color3.new(0, 0, 0)
	label.TextStrokeTransparency = 0.3
	label.Parent = bb
	return bb, label
end

local shownTool: Tool? = nil
local conn: RBXScriptConnection? = nil
local board: BillboardGui? = nil
local label: TextLabel? = nil

local function refresh()
	local tool = shownTool
	local ki = tool and tool:GetAttribute("KiPS")
	local pw = tool and tool:GetAttribute("Power")
	if not board or not label then return end
	if type(ki) ~= "number" or type(pw) ~= "number" then
		board.Enabled = false
		return
	end
	local function a(k: string, d: any): any
		local v = tool:GetAttribute(k)
		if v == nil or v == "" then return d end
		return v
	end
	local lines = {
		string.format("%s (%s)  Lv %s", a("FName", "?"), a("Rarity", "?"), tostring(a("Level", 1))),
		string.format("%s  •  Rank %s  •  Zenkai %s", a("Variant", "Normal"), a("Rank", "E"), tostring(a("Zk", 0))),
	}
	local trait, weapon = a("TraitName", nil), a("WeaponName", nil)
	if trait or weapon then
		local parts = {}
		if trait then table.insert(parts, trait) end
		if weapon then table.insert(parts, "⚔ " .. weapon) end
		table.insert(lines, table.concat(parts, "  •  "))
	end
	table.insert(lines, string.format("Ki/s %s  •  Pw %s", GameConfig.FormatKi(ki), fmt(pw)))
	label.Text = table.concat(lines, "\n")
	board.Size = UDim2.fromOffset(240, 18 * #lines)
	board.Enabled = true
end

local function show(tool: Tool?)
	if conn then
		conn:Disconnect()
		conn = nil
	end
	shownTool = tool
	if board then
		board:Destroy()
		board = nil
		label = nil
	end
	if not tool then return end
	-- etiket əldəki fighterin başının üstündə (oyunçunun yox); başı tapılmasa Handle
	local head = tool:FindFirstChild("Head", true)
	if not (head and head:IsA("BasePart")) then head = tool:FindFirstChild("Handle") end
	if not head or not head:IsA("BasePart") then return end
	board, label = makeBoard(head)
	board.Parent = tool
	conn = tool.AttributeChanged:Connect(function(attr: string)
		if attr ~= "HeldHooked" then refresh() end
	end)
	refresh()
end

local function isFighterTool(c: Instance): boolean
	local k = c:GetAttribute("HeldKey")
	return c:IsA("Tool") and type(k) == "string" and string.sub(k, 1, 1) == "F"
end

local function hookCharacter(char: Model)
	char.ChildAdded:Connect(function(c)
		if isFighterTool(c) then show(c :: Tool) end
	end)
	char.ChildRemoved:Connect(function(c)
		if c == shownTool then show(nil) end
	end)
	for _, c in ipairs(char:GetChildren()) do
		if isFighterTool(c) then show(c :: Tool) end
	end
end

player.CharacterAdded:Connect(hookCharacter)
if player.Character then hookCharacter(player.Character) end
