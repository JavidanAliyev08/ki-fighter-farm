-- LocalScript: StarterPlayerScripts/ShenronUI
-- 7 Dragon Ball yığılanda sağda "Summon Shenron" düyməsi çıxır -> arzu pəncərəsi (ShenronConfig.Wishes)
-- -> Request "ShenronWish" -> server Remotes.ShenronSummon göndərir -> burada lokal Shenron + qaranlıq səma effekti.
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local TweenService = game:GetService("TweenService")
local Lighting = game:GetService("Lighting")

local player = Players.LocalPlayer
local Shared = ReplicatedStorage:WaitForChild("Shared")
local C = require(Shared:WaitForChild("ShenronConfig"))
local Remotes = ReplicatedStorage:WaitForChild("Remotes")
local RequestFn = Remotes:WaitForChild("Request")
local DataEvent = Remotes:WaitForChild("DataUpdate")

local okB, ButtonStyle = pcall(require, Shared:WaitForChild("ButtonStyle", 5))
local okP, PanelStyle = pcall(require, Shared:WaitForChild("PanelStyle", 5))

local FONT = Enum.Font.FredokaOne
local RGB = Color3.fromRGB
local GOLD = RGB(255, 200, 60)
local DRAGON = RGB(70, 200, 90)

local state = { balls = 0, readyAt = 0 }

-- UI ------------------------------------------------------------------------
local gui = Instance.new("ScreenGui")
gui.Name = "ShenronUI"
gui.ResetOnSpawn = false
gui.ZIndexBehavior = Enum.ZIndexBehavior.Sibling
gui.DisplayOrder = 6
gui.Parent = player:WaitForChild("PlayerGui")

local function corner(p, r)
	local c = Instance.new("UICorner"); c.CornerRadius = UDim.new(0, r or 10); c.Parent = p
end
local function stroke(p, color, t)
	local s = Instance.new("UIStroke"); s.Color = color; s.Thickness = t or 2
	s.ApplyStrokeMode = Enum.ApplyStrokeMode.Border; s.Parent = p
	return s
end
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
	b.BackgroundColor3 = color; b.TextColor3 = Color3.new(1, 1, 1)
	b.Parent = parent
	if okB and ButtonStyle and ButtonStyle.apply then pcall(ButtonStyle.apply, b, color) else corner(b, 10) end
	return b
end

-- Çağırış düyməsi (yalnız 7+ top olanda): solda, Inventory düyməsinin altında (sağdakı Events paneli ilə üst-üstə düşməsin)
local summonBtn = button(gui, "🐉 Summon Shenron", UDim2.new(0, 190, 0, 44), UDim2.new(0, 10, 0.62, 0), RGB(40, 120, 60))
summonBtn.Visible = false
stroke(summonBtn, GOLD, 2.5)

local function placeSummon(inv: GuiObject)
	local rel = inv.AbsolutePosition - gui.AbsolutePosition
	summonBtn.Position = UDim2.fromOffset(rel.X, rel.Y + inv.AbsoluteSize.Y + 10)
end
task.spawn(function()
	local ui = player.PlayerGui:WaitForChild("InventoryButtonUI", 30)
	local inv = ui and ui:WaitForChild("InventoryButton", 10)
	if not (inv and inv:IsA("GuiObject")) then return end
	placeSummon(inv)
	inv:GetPropertyChangedSignal("AbsolutePosition"):Connect(function() placeSummon(inv) end)
	inv:GetPropertyChangedSignal("AbsoluteSize"):Connect(function() placeSummon(inv) end)
end)

-- Arzu pəncərəsi
local win = Instance.new("Frame")
win.AnchorPoint = Vector2.new(0.5, 0.5)
win.Position = UDim2.fromScale(0.5, 0.5)
win.Size = UDim2.fromScale(0.42, 0.62)
win.BackgroundColor3 = RGB(24, 34, 30)
win.Visible = false
win.Parent = gui
do
	local c = Instance.new("UISizeConstraint")
	c.MinSize = Vector2.new(340, 330); c.MaxSize = Vector2.new(560, 460); c.Parent = win
end
local header
if okP and PanelStyle and PanelStyle.window then
	local ok, h = pcall(PanelStyle.window, win, DRAGON, "Shenron", "🐉")
	if ok then header = h end
	pcall(PanelStyle.shadow, win, 10, 0.5)
end
if not header then
	corner(win, 14)
	stroke(win, DRAGON, 3)
	header = Instance.new("Frame")
	header.BackgroundTransparency = 1
	header.Size = UDim2.new(1, 0, 0, 48)
	header.Parent = win
	label(header, "🐉 Shenron", UDim2.new(0.6, 0, 0, 36), UDim2.new(0.2, 0, 0, 6), GOLD)
end
local closeBtn = button(header, "X", UDim2.new(0, 42, 0, 40), UDim2.new(1, -48, 0, 4), RGB(230, 70, 70))

local quote = label(win, "\"State your wish. I shall grant one wish... any wish.\"", UDim2.new(0.92, 0, 0, 26), UDim2.new(0.04, 0, 0, 58), RGB(200, 240, 200))
local statusLabel = label(win, "", UDim2.new(0.92, 0, 0, 20), UDim2.new(0.04, 0, 1, -26), RGB(255, 130, 130))

local list = Instance.new("Frame")
list.BackgroundTransparency = 1
list.Size = UDim2.new(0.92, 0, 1, -128)
list.Position = UDim2.new(0.04, 0, 0, 92)
list.Parent = win
do
	local l = Instance.new("UIListLayout")
	l.Padding = UDim.new(0, 8); l.SortOrder = Enum.SortOrder.LayoutOrder; l.Parent = list
end

local busy = false
local function setStatus(text, good)
	statusLabel.Text = text or ""
	statusLabel.TextColor3 = good and RGB(120, 255, 140) or RGB(255, 130, 130)
end

for i, w in ipairs(C.Wishes) do
	local card = Instance.new("TextButton")
	card.LayoutOrder = i
	card.Size = UDim2.new(1, 0, 0.25, -6)
	card.BackgroundColor3 = RGB(34, 48, 42)
	card.AutoButtonColor = true
	card.Text = ""
	card.Parent = list
	corner(card, 10)
	stroke(card, w.color, 2)
	label(card, w.icon, UDim2.new(0, 40, 0.8, 0), UDim2.new(0, 8, 0.1, 0))
	local n = label(card, w.name, UDim2.new(1, -60, 0.48, 0), UDim2.new(0, 54, 0.06, 0), w.color)
	n.TextXAlignment = Enum.TextXAlignment.Left
	local d = label(card, w.desc, UDim2.new(1, -60, 0.36, 0), UDim2.new(0, 54, 0.56, 0), RGB(215, 225, 220))
	d.TextXAlignment = Enum.TextXAlignment.Left
	card.Activated:Connect(function()
		if busy then return end
		busy = true
		local ok, res = pcall(RequestFn.InvokeServer, RequestFn, "ShenronWish", w.id)
		busy = false
		if ok and type(res) == "table" and res.ok then
			win.Visible = false
			setStatus("")
		else
			setStatus(ok and type(res) == "table" and res.msg or "Request failed")
		end
	end)
end

local function fmtTime(s)
	s = math.max(0, math.ceil(s))
	if s >= 3600 then
		return string.format("%d:%02d:%02d", s // 3600, (s // 60) % 60, s % 60)
	end
	return string.format("%d:%02d", s // 60, s % 60)
end

local function refreshButton()
	local enough = state.balls >= C.BallCost
	summonBtn.Visible = enough
	if not enough then
		if win.Visible then win.Visible = false end
		return
	end
	local left = state.readyAt - workspace:GetServerTimeNow()
	if left > 0 then
		summonBtn.Text = "🐉 Shenron rests " .. fmtTime(left)
		summonBtn.BackgroundColor3 = RGB(60, 70, 65)
	else
		summonBtn.Text = "🐉 Summon Shenron (" .. C.BallCost .. "★)"
		summonBtn.BackgroundColor3 = RGB(40, 120, 60)
	end
end

summonBtn.Activated:Connect(function()
	win.Visible = not win.Visible
	setStatus("")
end)
closeBtn.Activated:Connect(function() win.Visible = false end)

DataEvent.OnClientEvent:Connect(function(d)
	if type(d) ~= "table" then return end
	state.balls = tonumber(d.DragonBalls) or state.balls
	state.readyAt = tonumber(d.ShenronReadyAt) or state.readyAt
	refreshButton()
end)

task.spawn(function()
	while true do
		task.wait(1)
		if summonBtn.Visible then refreshButton() end
	end
end)

-- Effekt: səma qaralır, Shenron oyunçunun üstündə qıvrılır, "WISH GRANTED" yazısı ----------------
local playing = false
local function playShenron(wishId)
	if playing then return end
	playing = true
	local cc = Instance.new("ColorCorrectionEffect")
	cc.Name = "ShenronDark"
	cc.Parent = Lighting
	TweenService:Create(cc, TweenInfo.new(1.5), { Brightness = -0.22, Contrast = 0.15, TintColor = RGB(185, 215, 200) }):Play()

	local folder = Instance.new("Folder")
	folder.Name = "ShenronFX"
	folder.Parent = workspace
	local dragon
	local char = player.Character
	local hrp = char and char:FindFirstChild("HumanoidRootPart")
	if hrp then
		local ok, res = pcall(function()
			local Models = require(Shared:WaitForChild("CalamityModels"))
			local look = workspace.CurrentCamera.CFrame.LookVector
			local dir = Vector3.new(look.X, 0, look.Z)
			dir = dir.Magnitude > 0.01 and dir.Unit or Vector3.new(0, 0, -1)
			-- model arena üçündür (baş origin-dən 70 yuxarı, bədən 100+): aşağı salırıq ki, baş oyunçunun göz səviyyəsinə ensin
			local base = hrp.Position + dir * 140 + Vector3.new(0, -55, 0)
			local origin = CFrame.lookAt(base, base + dir) -- lokal +Z oyunçuya baxır (baş oyunçuya yaxın enir)
			local d = Models.SuperShenron(origin, hrp.Position + Vector3.new(0, 2, 0))
			d.SetAlpha(1)
			d.model.Parent = folder
			return d
		end)
		if ok then dragon = res else warn("[ShenronUI] Shenron model failed:", res) end
	end

	local text = label(gui, "YOUR WISH HAS BEEN GRANTED!", UDim2.new(0.7, 0, 0.09, 0), UDim2.new(0.15, 0, 0.16, 0), GOLD)
	text.TextTransparency = 1
	TweenService:Create(text, TweenInfo.new(0.8), { TextTransparency = 0 }):Play()
	local w = C.ById[wishId]
	local sub = label(gui, w and (w.icon .. "  " .. w.name) or "", UDim2.new(0.5, 0, 0.05, 0), UDim2.new(0.25, 0, 0.25, 0), RGB(220, 255, 220))

	local t0 = os.clock()
	local conn
	conn = RunService.Heartbeat:Connect(function()
		local t = os.clock() - t0
		if dragon then
			local fadeIn = math.clamp(t / 1.5, 0, 1)
			local fadeOut = math.clamp((C.EffectTime - t) / 2, 0, 1)
			pcall(dragon.SetAlpha, 1 - math.min(fadeIn, fadeOut))
			pcall(dragon.Update, t)
		end
		if t >= C.EffectTime then
			conn:Disconnect()
			folder:Destroy()
			text:Destroy()
			sub:Destroy()
			local tw = TweenService:Create(cc, TweenInfo.new(1.2), { Brightness = 0, Contrast = 0, TintColor = Color3.new(1, 1, 1) })
			tw.Completed:Connect(function() cc:Destroy() end)
			tw:Play()
			playing = false
		end
	end)
end

Remotes:WaitForChild("ShenronSummon").OnClientEvent:Connect(playShenron)
