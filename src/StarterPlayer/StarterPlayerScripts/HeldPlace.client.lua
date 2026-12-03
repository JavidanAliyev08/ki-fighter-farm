-- src-managed: Əldəki kapsul / fighter / silah Tool-unu (GameServer syncTools, atribut HeldKey) pad-a qoymaq.
--  * Silah ("W..."): yalnız fighteri olan pad-lar bənövşəyi parlayır, "Equip <silah>" -> fighterə taxılır.
--  * Tool equip olunanda öz plotundakı uyğun pad-lar yaşıl parlayır və üstündə "Place" prompt-u (E) çıxır.
--  * Pad-a klikləmək / toxunmaq da qoyur. Kapsul yalnız boş pad-a, fighter boş və ya dolu pad-a (yer dəyişir).
--  * Başqasının plotunda "Pick Up" prompt-larını söndürür.
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local CollectionService = game:GetService("CollectionService")
local TweenService = game:GetService("TweenService")

local player = Players.LocalPlayer
local mouse = player:GetMouse()
local Remotes = ReplicatedStorage:WaitForChild("Remotes")
local RequestFn = Remotes:WaitForChild("Request")
local DataEvent = Remotes:WaitForChild("DataUpdate")
local ConfirmDialog = require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("ConfirmDialog"))

local GREEN = Color3.fromRGB(90, 255, 140)
local ORANGE = Color3.fromRGB(255, 180, 60)
local PURPLE = Color3.fromRGB(190, 110, 255) -- silah taxma

local data = nil
local heldTool: Tool? = nil
local marks = {} -- [pad] = { plate = Part, prompt = ProximityPrompt }
local busy = false

local function myPlot(): Model?
	local plots = workspace:FindFirstChild("Plots")
	for _, p in ipairs(plots and plots:GetChildren() or {}) do
		if p:GetAttribute("OwnerUserId") == player.UserId then
			return p
		end
	end
	return nil
end

-- pad-ın vəziyyəti: "empty" / "fighter" / "busy" (yumurta, kilid)
local function padState(slot: string): string
	if not data then return "busy" end
	local n = tonumber(slot) or 0
	if n > (data.UnlockedSlots or 0) then return "busy" end
	if data.Eggs and data.Eggs[slot] then return "busy" end
	if data.Placed and data.Placed[slot] then return "fighter" end
	return "empty"
end

local function slotOfPad(pad: Instance): string?
	return string.match(pad.Name, "^Pad(%d+)$")
end

-- Inventory (E) "Pick Pad" rejimi: əldə Tool olmadan LocalPlayer atributu InvHeld = "C<uid>" / "W<id>#1", InvHeldName = ad
local function heldKey(): string?
	if heldTool then return heldTool:GetAttribute("HeldKey") end
	local k = player:GetAttribute("InvHeld")
	return (type(k) == "string" and k ~= "") and k or nil
end
local function heldName(): string
	if heldTool then return heldTool.Name end
	return tostring(player:GetAttribute("InvHeldName") or "")
end

local function place(slot: string)
	local key = heldKey()
	if busy or not key then return end
	local virtual = heldTool == nil
	busy = true
	local ok, res = pcall(function()
		return RequestFn:InvokeServer("PlaceHeld", key, slot, false)
	end)
	if ok and type(res) == "table" and res.confirm then
		-- fighterdə köhnə silah var: təsdiq soruşulur, "Yes" -> yeni silah taxılır
		ConfirmDialog.ask(res.msg or "Previous weapon will be deleted. Are you sure?", function()
			pcall(function()
				RequestFn:InvokeServer("PlaceHeld", key, slot, true)
			end)
			if virtual then player:SetAttribute("InvHeld", nil) end
		end)
	elseif virtual and ok and type(res) == "table" and res.ok then
		player:SetAttribute("InvHeld", nil)
	end
	busy = false
end

local function clearMarks()
	for _, m in pairs(marks) do
		m.plate:Destroy()
		m.prompt:Destroy()
	end
	marks = {}
end

local function refreshMarks()
	clearMarks()
	if not heldKey() then return end
	local plot = myPlot()
	local pads = plot and plot:FindFirstChild("Pads")
	if not pads then return end
	local kind = string.sub(heldKey() or "", 1, 1)
	local isCapsule = kind == "C"
	local isWeapon = kind == "W" -- silah yalnız fighteri olan pad-a (fighterə taxılır)
	for _, pad in ipairs(pads:GetChildren()) do
		local slot = pad:IsA("BasePart") and slotOfPad(pad)
		if slot then
			local st = padState(slot)
			local ok
			if isWeapon then
				ok = st == "fighter"
			else
				ok = st == "empty" or (st == "fighter" and not isCapsule)
			end
			if ok then
				local plate = Instance.new("Part")
				plate.Name = "HeldPlaceMark"
				plate.Anchored = true
				plate.CanCollide = false
				plate.CanTouch = false
				plate.CanQuery = false
				plate.CastShadow = false
				plate.Material = Enum.Material.Neon
				plate.Color = isWeapon and PURPLE or (st == "empty" and GREEN or ORANGE)
				plate.Transparency = 0.55
				plate.Size = Vector3.new(pad.Size.X - 0.8, 0.12, pad.Size.Z - 0.8)
				plate.CFrame = pad.CFrame * CFrame.new(0, pad.Size.Y / 2 + 0.08, 0)
				plate.Parent = workspace
				TweenService:Create(plate, TweenInfo.new(0.6, Enum.EasingStyle.Sine, Enum.EasingDirection.InOut, -1, true),
					{ Transparency = 0.85 }):Play()

				local pp = Instance.new("ProximityPrompt")
				pp.Name = "HeldPlacePrompt"
				if isWeapon then
					pp.ActionText = "Equip " .. heldName()
				else
					pp.ActionText = isCapsule and "Place Capsule" or (st == "empty" and "Place Fighter" or "Swap Fighter")
				end
				pp.ObjectText = "Slot " .. slot
				pp.HoldDuration = 0
				pp.MaxActivationDistance = 14
				pp.RequiresLineOfSight = false
				pp.Parent = pad
				pp.Triggered:Connect(function()
					place(slot)
				end)
				marks[pad] = { plate = plate, prompt = pp }
			end
		end
	end
end

-- klik / toxunma ilə qoyma: hədəfin aid olduğu pad-ı tap
local function padUnderMouse(): string?
	local target = mouse.Target
	local plot = myPlot()
	local pads = plot and plot:FindFirstChild("Pads")
	while target and pads and target ~= workspace do
		if target.Parent == pads then
			return slotOfPad(target)
		end
		target = target.Parent
	end
	return nil
end

local function onEquipped(tool: Tool)
	heldTool = tool
	player:SetAttribute("InvHeld", nil)
	refreshMarks()
end

-- Inventory "Pick Pad" rejimi
player:GetAttributeChangedSignal("InvHeld"):Connect(function()
	if heldTool then return end
	refreshMarks()
end)
game:GetService("UserInputService").InputBegan:Connect(function(input, processed)
	if heldTool or not player:GetAttribute("InvHeld") then return end
	if input.KeyCode == Enum.KeyCode.Escape or input.UserInputType == Enum.UserInputType.MouseButton2 then
		player:SetAttribute("InvHeld", nil)
		return
	end
	if processed then return end
	if input.UserInputType ~= Enum.UserInputType.MouseButton1 and input.UserInputType ~= Enum.UserInputType.Touch then return end
	local slot = padUnderMouse()
	if not slot then return end
	for pad in pairs(marks) do
		if slotOfPad(pad) == slot then
			place(slot)
			return
		end
	end
end)

local function hookTool(tool: Instance)
	if not tool:IsA("Tool") or tool:GetAttribute("HeldKey") == nil or tool:GetAttribute("HeldHooked") then return end
	tool:SetAttribute("HeldHooked", true)
	tool.Equipped:Connect(function()
		onEquipped(tool)
	end)
	tool.Unequipped:Connect(function()
		if heldTool == tool then
			heldTool = nil
			clearMarks()
		end
	end)
	tool.Activated:Connect(function()
		local slot = padUnderMouse()
		if not slot then return end
		for pad in pairs(marks) do
			if slotOfPad(pad) == slot then
				place(slot)
				return
			end
		end
	end)
	tool.AncestryChanged:Connect(function()
		if not tool.Parent and heldTool == tool then
			heldTool = nil
			clearMarks()
		end
	end)
end

local function watchContainer(c: Instance?)
	if not c then return end
	for _, t in ipairs(c:GetChildren()) do hookTool(t) end
	c.ChildAdded:Connect(function(t)
		hookTool(t)
		-- server EquipTool edəndə Tool birbaşa personaja düşür
		if t:IsA("Tool") and t.Parent == player.Character and t:GetAttribute("HeldKey") then
			onEquipped(t)
		end
	end)
end

watchContainer(player:WaitForChild("Backpack"))
player.CharacterAdded:Connect(function(char)
	watchContainer(char)
	watchContainer(player:WaitForChild("Backpack"))
end)
if player.Character then watchContainer(player.Character) end

local function statesKey(): string
	local parts = {}
	for i = 1, 16 do
		parts[i] = padState(tostring(i))
	end
	return table.concat(parts, ",")
end

local lastKey = ""
DataEvent.OnClientEvent:Connect(function(d)
	if type(d) ~= "table" then return end
	data = d
	-- pad vəziyyəti dəyişibsə işarələri yenilə
	local key = statesKey()
	if key ~= lastKey then
		lastKey = key
		if heldKey() then refreshMarks() end
	end
end)

-- Başqasının plotunda "Pick Up" görünməsin (Enabled-i server idarə edir, ona görə məsafə ilə gizlədirik)
local function gatePickUp(pp: Instance)
	if not pp:IsA("ProximityPrompt") then return end
	local plot: Instance? = pp
	while plot and plot.Parent and plot.Parent.Name ~= "Plots" do
		plot = plot.Parent
	end
	if not plot or not plot.Parent then return end
	local range = pp.MaxActivationDistance
	local function apply()
		pp.MaxActivationDistance = (plot :: Instance):GetAttribute("OwnerUserId") == player.UserId and range or 0
	end
	apply()
	plot:GetAttributeChangedSignal("OwnerUserId"):Connect(apply)
end
CollectionService:GetInstanceAddedSignal("KFF_PickUp"):Connect(gatePickUp)
for _, pp in ipairs(CollectionService:GetTagged("KFF_PickUp")) do
	gatePickUp(pp)
end
