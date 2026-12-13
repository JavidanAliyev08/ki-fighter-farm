-- LocalScript: StarterPlayerScripts/SettingsUI
-- ⚙️ Settings: oyunçu fighter effektlərini (VFX) və başqa oyunçuların fighterlərinin / auralarının görünməsini söndürə bilir.
-- Ayarlar Shared/VisualSettings-dədir (FighterIdle, AuraFX, PlayerAura də oxuyur), serverdə saxlanır (Actions.SaveSettings).
-- Bu skript pad-dakı fighterlərə (tag "KFF_Fighter") tətbiq edir: gizlətmə = LocalTransparencyModifier, effekt = Enabled.
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local CollectionService = game:GetService("CollectionService")

local player = Players.LocalPlayer
local Shared = ReplicatedStorage:WaitForChild("Shared")
local VS = require(Shared:WaitForChild("VisualSettings"))
local ButtonStyle = require(Shared:WaitForChild("ButtonStyle"))
local PanelStyle = require(Shared:WaitForChild("PanelStyle"))
local Remotes = ReplicatedStorage:WaitForChild("Remotes")
local RequestFn = Remotes:WaitForChild("Request")
local DataEvent = Remotes:WaitForChild("DataUpdate")

local FONT = Enum.Font.FredokaOne
local PANEL = Color3.fromRGB(40, 37, 58)
local ROW = Color3.fromRGB(22, 20, 32)
local ACCENT = Color3.fromRGB(110, 120, 160)
local ON = Color3.fromRGB(60, 170, 90)
local OFF = Color3.fromRGB(110, 100, 110)

---------------------------------------------------------------------------
-- Fighterlərə tətbiq
---------------------------------------------------------------------------
local FX_CLASSES = {
	ParticleEmitter = true, Beam = true, Trail = true, Fire = true, Smoke = true, Sparkles = true,
	PointLight = true, SpotLight = true, SurfaceLight = true,
}
local orig = setmetatable({}, { __mode = "k" }) -- [obj] = söndürməzdən əvvəlki Enabled
local tracked = {} -- [Model] = holder

local function setEnabled(obj, on: boolean)
	if on then
		if orig[obj] ~= nil then
			obj.Enabled = orig[obj]
			orig[obj] = nil
		end
	else
		if orig[obj] == nil then orig[obj] = obj.Enabled end
		obj.Enabled = false
	end
end

local function applyTo(d: Instance, visible: boolean, fx: boolean)
	if FX_CLASSES[d.ClassName] then
		setEnabled(d, fx)
	elseif d:IsA("BasePart") then
		local isAura = d.Name:sub(1, 4) == "Aura" -- Aura / AuraVolume / AuraMotes ... (effekt hissələri)
		d.LocalTransparencyModifier = (not visible or (isAura and not fx)) and 1 or 0
	elseif d:IsA("BillboardGui") or d:IsA("SurfaceGui") then
		setEnabled(d, visible)
	end
end

local function holderOf(m: Model): Instance
	local p = m.Parent
	return (p and p.Name == "Fighter") and p or m -- pad: Folder "Fighter" = model + upgrade paneli
end

local function applyFighter(m: Model)
	local holder = tracked[m]
	if not holder or not m.Parent then return end
	local visible = VS.FighterVisible(m)
	local fx = visible and VS.FxAllowed(m)
	for _, d in ipairs(holder:GetDescendants()) do
		applyTo(d, visible, fx)
	end
end

local function track(m: Instance)
	if not m:IsA("Model") then return end
	task.defer(function()
		if not m.Parent or tracked[m] then return end
		local holder = holderOf(m)
		tracked[m] = holder
		holder.DescendantAdded:Connect(function(d)
			local visible = VS.FighterVisible(m)
			applyTo(d, visible, visible and VS.FxAllowed(m))
		end)
		applyFighter(m)
	end)
end

for _, tag in ipairs({ "KFF_Fighter", "KFF_Squad" }) do
	for _, m in ipairs(CollectionService:GetTagged(tag)) do track(m) end
	CollectionService:GetInstanceAddedSignal(tag):Connect(track)
	CollectionService:GetInstanceRemovedSignal(tag):Connect(function(m) tracked[m] = nil end)
end

VS.Changed:Connect(function()
	for m in pairs(tracked) do
		if m.Parent then applyFighter(m) else tracked[m] = nil end
	end
end)

---------------------------------------------------------------------------
-- UI
---------------------------------------------------------------------------
local function label(parent, text, size, pos, color)
	local l = Instance.new("TextLabel")
	l.BackgroundTransparency = 1; l.Font = FONT; l.TextScaled = true
	l.Text = text; l.Size = size; l.Position = pos or UDim2.new()
	l.TextColor3 = color or Color3.new(1, 1, 1)
	l.Parent = parent
	local st = Instance.new("UIStroke"); st.Thickness = 1.5; st.Parent = l
	return l
end
local function button(parent, text, size, pos, color)
	local b = Instance.new("TextButton")
	b.AutoButtonColor = true; b.Font = FONT; b.TextScaled = true
	b.Text = text; b.Size = size; b.Position = pos or UDim2.new()
	b.BackgroundColor3 = color
	b.TextColor3 = Color3.new(1, 1, 1)
	b.Parent = parent
	ButtonStyle.apply(b, color)
	return b
end

local gui = Instance.new("ScreenGui")
gui.Name = "SettingsUI"
gui.ResetOnSpawn = false
gui.ZIndexBehavior = Enum.ZIndexBehavior.Sibling
gui.DisplayOrder = 6
gui.Parent = player:WaitForChild("PlayerGui")

-- ⚙️ düyməsi: hər cihazda sağ aşağı
local gear = button(gui, "⚙️", UDim2.fromOffset(56, 56), UDim2.new(1, -10, 1, -70), ACCENT)
gear.Name = "SettingsButton"
gear.AnchorPoint = Vector2.new(1, 0)
-- sağ aşağıda telefon DASH / tullanma düymələri ilə toqquşurdu: ✨ Extras sırasına (ExtrasUI "ExtrasTray") köçür
task.spawn(function()
	local ui = player.PlayerGui:WaitForChild("ExtrasUI", 30)
	local tray = ui and ui:WaitForChild("ExtrasTray", 10)
	if not tray then return end
	gear.Size = UDim2.fromOffset(60, 60)
	gear.LayoutOrder = 10
	gear.Parent = tray
end)

local win = Instance.new("Frame")
win.AnchorPoint = Vector2.new(0.5, 0.5)
win.Position = UDim2.fromScale(0.5, 0.5)
win.Size = UDim2.fromOffset(520, 96 + #VS.List * 78)
win.BackgroundColor3 = PANEL
win.Visible = false
win.Parent = gui
local header = PanelStyle.window(win, ACCENT, "Settings", "⚙️")
PanelStyle.shadow(win, 10, 0.5)
local closeBtn = button(header, "X", UDim2.new(0, 42, 0, 40), UDim2.new(1, -48, 0, 4), Color3.fromRGB(230, 70, 70))
local scale = Instance.new("UIScale"); scale.Parent = win
local function fit()
	local cam = workspace.CurrentCamera
	if cam then
		local vp = cam.ViewportSize
		scale.Scale = math.clamp(math.min(vp.X / 580, vp.Y / (win.Size.Y.Offset + 60)), 0.45, 1)
	end
end
fit()
workspace.CurrentCamera:GetPropertyChangedSignal("ViewportSize"):Connect(fit)

local toggles = {} -- [key] = button
local function paint(key: string)
	local b = toggles[key]
	local on = VS.Get(key)
	b.Text = on and "ON" or "OFF"
	b.BackgroundColor3 = on and ON or OFF
end

-- dəyişiklik serverdə saxlanır (tez-tez kliklərdə bir dəfə)
local saveToken = 0
local function queueSave()
	saveToken += 1
	local my = saveToken
	task.delay(1, function()
		if my ~= saveToken then return end
		pcall(RequestFn.InvokeServer, RequestFn, "SaveSettings", VS.All())
	end)
end

for i, s in ipairs(VS.List) do
	local row = Instance.new("Frame")
	row.Position = UDim2.fromOffset(14, 70 + (i - 1) * 78)
	row.Size = UDim2.new(1, -28, 0, 70)
	row.BackgroundColor3 = ROW
	row.Parent = win
	local c = Instance.new("UICorner"); c.CornerRadius = UDim.new(0, 10); c.Parent = row
	local n = label(row, s.name, UDim2.new(1, -140, 0, 30), UDim2.fromOffset(12, 6))
	n.TextXAlignment = Enum.TextXAlignment.Left
	local d = label(row, s.desc, UDim2.new(1, -140, 0, 20), UDim2.fromOffset(12, 40), Color3.fromRGB(190, 190, 210))
	d.TextXAlignment = Enum.TextXAlignment.Left
	local b = button(row, "", UDim2.fromOffset(100, 46), UDim2.new(1, -112, 0.5, -23), ON)
	toggles[s.key] = b
	b.Activated:Connect(function()
		VS.Set(s.key, not VS.Get(s.key))
		queueSave()
	end)
	paint(s.key)
end

VS.Changed:Connect(function(key)
	if toggles[key] then paint(key) end
end)

gear.Activated:Connect(function()
	win.Visible = not win.Visible
end)
closeBtn.Activated:Connect(function()
	win.Visible = false
end)

-- Saxlanmış ayarlar: ilk DataUpdate-də bir dəfə yüklənir
local loaded = false
DataEvent.OnClientEvent:Connect(function(d)
	if loaded or type(d) ~= "table" then return end
	loaded = true
	VS.Load(d.Settings)
end)
