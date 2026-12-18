-- LocalScript: StarterPlayer/StarterPlayerScripts/FarmLifeUI
-- 📜 Quests düyməsi (HudColumn slot 5) + "Training Log" pəncərəsi: Gifts (playtime) / Roshi (missiyalar) / Sagas (nailiyyət) /
-- Potions (+ Z Fighters Bond) / Mutations (bələdçi) / Porunga (Namek topları, 3 dilək) / Codes.
-- Ekranın yuxarı ortasında aktiv iksir taymerləri. Data: DataUpdate.Life (server Modules/FarmLife). Porunga effekti: Remotes.PorungaSummon.
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local TweenService = game:GetService("TweenService")
local RunService = game:GetService("RunService")
local Lighting = game:GetService("Lighting")
local HttpService = game:GetService("HttpService")

local player = Players.LocalPlayer
local Shared = ReplicatedStorage:WaitForChild("Shared")
local Remotes = ReplicatedStorage:WaitForChild("Remotes")
local C = require(Shared:WaitForChild("FarmLifeConfig"))
local Config = require(Shared:WaitForChild("GameConfig"))
local PanelStyle = require(Shared:WaitForChild("PanelStyle"))
local ButtonStyle = require(Shared:WaitForChild("ButtonStyle"))
local UIFx = require(Shared:WaitForChild("UIFx"))
local HudColumn = require(Shared:WaitForChild("HudColumn"))
local SkyEventConfig = require(Shared:WaitForChild("SkyEventConfig"))
local RequestFn = Remotes:WaitForChild("Request")
local DataEvent = Remotes:WaitForChild("DataUpdate")

local RGB = Color3.fromRGB
local ACCENT = RGB(90, 200, 140)
local DARK = PanelStyle.DARK
local fmt = Config.FormatNumber

local life -- son DataUpdate.Life
local income = 0
local playBase, playAt = 0, os.clock()
local function now() return workspace:GetServerTimeNow() end
local function playNow() return playBase + (os.clock() - playAt) end
local function clock(s: number): string
	s = math.max(0, math.floor(s))
	if s >= 86400 then return ("%dd %dh"):format(s // 86400, (s % 86400) // 3600) end
	if s >= 3600 then return ("%d:%02d:%02d"):format(s // 3600, (s % 3600) // 60, s % 60) end
	return ("%d:%02d"):format(s // 60, s % 60)
end

-- UI helpers --------------------------------------------------------------------------
local function label(parent, text, size, pos, color, align)
	local l = Instance.new("TextLabel")
	l.BackgroundTransparency = 1
	l.Size = size
	l.Position = pos or UDim2.new()
	l.Font = Enum.Font.FredokaOne
	l.TextScaled = true
	l.TextColor3 = color or Color3.new(1, 1, 1)
	l.Text = text
	l.TextXAlignment = align or Enum.TextXAlignment.Center
	l.RichText = true
	local st = Instance.new("UIStroke"); st.Thickness = 1.5; st.Color = RGB(15, 12, 25); st.Parent = l
	l.Parent = parent
	return l
end
local function button(parent, text, size, pos, color)
	local b = Instance.new("TextButton")
	b.Size = size
	b.Position = pos or UDim2.new()
	b.BackgroundColor3 = color
	b.Font = Enum.Font.FredokaOne
	b.TextScaled = true
	b.TextColor3 = Color3.new(1, 1, 1)
	b.Text = text
	b.AutoButtonColor = true
	b.Parent = parent
	pcall(ButtonStyle.apply, b, color)
	return b
end
local function frame(parent, size, pos, color, radius)
	local f = Instance.new("Frame")
	f.Size = size
	f.Position = pos or UDim2.new()
	f.BackgroundColor3 = color or DARK
	f.BorderSizePixel = 0
	f.Parent = parent
	PanelStyle.corner(f, radius or 10)
	return f
end

local gui = Instance.new("ScreenGui")
gui.Name = "FarmLifeUI"
gui.ResetOnSpawn = false
gui.DisplayOrder = 4
gui.Parent = player:WaitForChild("PlayerGui")
local panelGui = Instance.new("ScreenGui")
panelGui.Name = "FarmLifePanel"
panelGui.ResetOnSpawn = false
panelGui.DisplayOrder = 7
panelGui.Parent = gui.Parent

local toastL = label(panelGui, "", UDim2.fromOffset(520, 30), UDim2.fromScale(0.5, 0.78), RGB(120, 255, 140))
toastL.AnchorPoint = Vector2.new(0.5, 0.5)
toastL.Visible = false
toastL.ZIndex = 50
local function toast(text, good)
	toastL.Text = text
	toastL.TextColor3 = good and RGB(120, 255, 140) or RGB(255, 130, 120)
	toastL.Visible = true
	task.delay(3.5, function() if toastL.Text == text then toastL.Visible = false end end)
end
local function request(action, ...)
	local ok, res = pcall(RequestFn.InvokeServer, RequestFn, action, ...)
	if not ok or type(res) ~= "table" then toast("Connection problem, try again") return nil end
	if not res.ok and res.msg and res.msg ~= "Slow down!" then toast(res.msg) end
	return res
end
local function granted(res)
	if res and res.ok and res.lines then
		toast("Got: " .. table.concat(res.lines, "   "), true)
		UIFx.sound("success")
	end
end

-- 📜 HUD düyməsi (slot 5) — digər HUD düymələri (Menu/Shop/Upgrade/Best) ilə eyni 3D glossy dizayn
local hudBtn = Instance.new("TextButton")
hudBtn.Name = "QuestsButton"
hudBtn.Size = UDim2.fromOffset(84, 80)
hudBtn.BackgroundColor3 = RGB(46, 212, 124)
hudBtn.Text = ""
hudBtn.Parent = gui
ButtonStyle.apply(hudBtn, RGB(46, 212, 124), { radius = 16, outline = 3, depth = 5 })
ButtonStyle.addShine(hudBtn)

local hudFace = hudBtn:FindFirstChild("Face") or hudBtn
-- Yuxarıda böyük parlaq ikon (Shop/Upgrade/Best ikon nisbətinə uyğun)
local hudIcon = label(hudFace, "🎁", UDim2.new(1, -2, 0, 52), UDim2.fromOffset(1, -2), Color3.new(1, 1, 1))
hudIcon.ZIndex = 5
do
	local st = hudIcon:FindFirstChildOfClass("UIStroke")
	if st then st.Thickness = 2.6; st.Color = RGB(16, 18, 30) end
end

-- Aşağıda qalın konturlu ağ/qızılı taymer etiketi (Shop / Upgrade / Best yazı stili)
local hudPill = frame(hudFace, UDim2.new(1, -10, 0, 22), UDim2.new(0, 5, 1, -24), RGB(16, 48, 34), 9)
hudPill.BackgroundTransparency = 0.35
hudPill.ZIndex = 5
local hudSub = label(hudPill, "Quests", UDim2.new(1, -6, 1, -2), UDim2.fromOffset(3, 1), RGB(255, 252, 230))
hudSub.ZIndex = 6
do
	local st = hudSub:FindFirstChildOfClass("UIStroke")
	if st then st.Thickness = 2.2; st.Color = RGB(12, 14, 24) end
end

-- Menu-dakı qırmızı badge ilə eyni stil (ağ konturlu dairə)
local badge = frame(hudBtn, UDim2.fromOffset(26, 26), UDim2.new(1, -18, 0, -8), RGB(238, 48, 62), 13)
badge.ZIndex = 8
PanelStyle.stroke(badge, Color3.new(1, 1, 1), 2.2)
local badgeL = label(badge, "0", UDim2.fromScale(1, 1), nil, Color3.new(1, 1, 1))
badgeL.ZIndex = 9
badge.Visible = false
HudColumn.Bind(hudBtn, 5)

-- aktiv boost taymerləri (yuxarı orta) -------------------------------------------------------
local pills = Instance.new("Frame")
pills.Name = "BoostPills"
pills.BackgroundTransparency = 1
-- sol-aşağı: Ki sayğacının üstü (yuxarı orta My Base / Market / Sell düymələri ilə toqquşmasın)
pills.AnchorPoint = Vector2.new(0, 1)
pills.Position = UDim2.new(0, 12, 1, -142)
pills.Size = UDim2.fromOffset(600, 30)
pills.Parent = gui
local pl = Instance.new("UIListLayout")
pl.FillDirection = Enum.FillDirection.Horizontal
pl.HorizontalAlignment = Enum.HorizontalAlignment.Left
pl.Padding = UDim.new(0, 6)
pl.Parent = pills
local pillByPotion = {}
for i, p in ipairs(C.Potions) do
	local f = frame(pills, UDim2.fromOffset(104, 28), nil, RGB(30, 26, 44), 14)
	f.LayoutOrder = i
	PanelStyle.stroke(f, p.color, 2)
	local l = label(f, "", UDim2.new(1, -10, 1, -6), UDim2.fromOffset(5, 3), p.color)
	f.Visible = false
	pillByPotion[p.id] = { f = f, l = l }
end
local bondPill = frame(pills, UDim2.fromOffset(104, 28), nil, RGB(30, 26, 44), 14)
bondPill.LayoutOrder = 99
PanelStyle.stroke(bondPill, RGB(255, 170, 220), 2)
local bondL = label(bondPill, "", UDim2.new(1, -10, 1, -6), UDim2.fromOffset(5, 3), RGB(255, 190, 230))
bondPill.Visible = false

-- pəncərə ---------------------------------------------------------------------------------------
local win = Instance.new("Frame")
win.Name = "TrainingLog"
win.AnchorPoint = Vector2.new(0.5, 0.5)
win.Position = UDim2.fromScale(0.5, 0.5)
win.Size = UDim2.fromOffset(620, 460)
win.Visible = false
win.Parent = panelGui
local winScale = Instance.new("UIScale"); winScale.Parent = win
local function fit()
	local cam = workspace.CurrentCamera
	local vs = cam and cam.ViewportSize or Vector2.new(1280, 720)
	winScale.Scale = math.min(1, (vs.X - 30) / 620, (vs.Y - 60) / 460)
end
fit()
if workspace.CurrentCamera then workspace.CurrentCamera:GetPropertyChangedSignal("ViewportSize"):Connect(fit) end

local close = button(win, "X", UDim2.fromOffset(40, 40), UDim2.new(1, -54, 0, 13), RGB(220, 70, 70))
close.ZIndex = 10

local TABS = {
	{ id = "Gifts", text = "🎁 Gifts" }, { id = "Roshi", text = "🐢 Roshi" }, { id = "Sagas", text = "🏅 Sagas" },
	{ id = "Potions", text = "🧪 Potions" }, { id = "Mutations", text = "🧬 Mutate" }, { id = "Porunga", text = "🐉 Porunga" },
	{ id = "Codes", text = "🔑 Codes" },
}
local tab = "Gifts"
local tabBtns = {}
local tabDots = {}
local body = Instance.new("ScrollingFrame")
body.Name = "Body"
body.Position = UDim2.fromOffset(12, 108)
body.Size = UDim2.new(1, -24, 1, -120)
body.BackgroundTransparency = 1
body.BorderSizePixel = 0
body.ScrollBarThickness = 6
body.AutomaticCanvasSize = Enum.AutomaticSize.Y
body.CanvasSize = UDim2.new()
body.Parent = win
local bl = Instance.new("UIListLayout")
bl.Padding = UDim.new(0, 8)
bl.SortOrder = Enum.SortOrder.LayoutOrder
bl.Parent = body

local timers = {} -- { label, fn() -> string } hər saniyə yenilənir
local render -- forward
local lastSig = ""

local function setTab(id)
	tab = id
	lastSig = ""
	for tid, b in pairs(tabBtns) do
		b.BackgroundColor3 = tid == id and RGB(90, 200, 140) or RGB(60, 52, 88) -- ButtonStyle rəngi özü yeniləyir
	end
	render(true)
end

do
	local w = (620 - 24 - 6 * 4) / #TABS
	for i, t in ipairs(TABS) do
		local b = button(win, t.text, UDim2.fromOffset(w, 34), UDim2.fromOffset(12 + (i - 1) * (w + 4), 66), RGB(60, 52, 88))
		b.ZIndex = 5
		b.Name = "Tab" .. t.id
		tabBtns[t.id] = b
		local dot = frame(b, UDim2.fromOffset(12, 12), UDim2.new(1, -8, 0, -4), RGB(230, 50, 60), 6)
		dot.ZIndex = 7
		dot.Visible = false
		tabDots[t.id] = dot
		b.MouseButton1Click:Connect(function() setTab(t.id) end)
	end
end

local styled = false
local function open(on)
	if on and not styled then
		styled = true
		PanelStyle.window(win, ACCENT, "Training Log", "📜")
		close.ZIndex = 10
	end
	win.Visible = on
	if on then
		fit()
		render(true)
	end
end
hudBtn.MouseButton1Click:Connect(function() UIFx.sound("click"); open(not win.Visible) end)
close.MouseButton1Click:Connect(function() open(false) end)

-- sətir / kart yaradanlar ----------------------------------------------------------------------
local order = 0
local function nextOrder() order += 1 return order end
local function clearBody()
	for _, c in ipairs(body:GetChildren()) do
		if c:IsA("GuiObject") then c:Destroy() end
	end
	table.clear(timers)
	order = 0
end
local function header(text, color)
	local h = label(body, text, UDim2.new(1, -8, 0, 26), nil, color or RGB(255, 230, 120), Enum.TextXAlignment.Left)
	h.LayoutOrder = nextOrder()
	return h
end
local function row(height, color)
	local r = frame(body, UDim2.new(1, -8, 0, height), nil, color or RGB(36, 30, 56), 12)
	r.LayoutOrder = nextOrder()
	return r
end
local function bar(parent, frac, pos, size, color)
	local bg = frame(parent, size, pos, RGB(20, 16, 30), 6)
	local fill = frame(bg, UDim2.fromScale(math.clamp(frac, 0, 1), 1), nil, color, 6)
	return bg, fill
end
local function rewardText(r)
	if r.kind == "ki" then
		return "💰 " .. fmt(math.max(r.min or 0, income * 60 * (r.minutes or 0))) .. " Ki"
	end
	return C.RewardText(r)
end
local function rewardsText(list)
	local t = {}
	for _, r in ipairs(list) do table.insert(t, rewardText(r)) end
	return table.concat(t, "  +  ")
end

-- claimable say (badge) ------------------------------------------------------------------------
local function counts()
	local n = { Gifts = 0, Roshi = 0, Sagas = 0, Porunga = 0 }
	if not life then return n end
	local play = playNow()
	for i, g in ipairs(C.Playtime) do
		if not life.PlayClaimed[tostring(i)] and play >= g.min * 60 then n.Gifts += 1 end
	end
	for _, set in ipairs({ life.Daily or {}, life.Weekly or {} }) do
		for _, m in ipairs(set) do
			if not m.done and m.prog >= m.goal then n.Roshi += 1 end
		end
	end
	for _, a in ipairs(C.Achievements) do
		local s = life.Ach[a.id]
		if s and not s.claimed and s.prog >= a.goal then n.Sagas += 1 end
	end
	if life.Namek >= C.Porunga.need and now() >= life.PorungaReady then n.Porunga = 1 end
	return n
end

-- tablar ------------------------------------------------------------------------------------------
local builders = {}

function builders.Gifts()
	header("🎁 Capsule Corp delivery - gifts for playing this session")
	local grid = Instance.new("Frame")
	grid.BackgroundTransparency = 1
	grid.Size = UDim2.new(1, -8, 0, math.ceil(#C.Playtime / 3) * 118)
	grid.LayoutOrder = nextOrder()
	grid.Parent = body
	local gl = Instance.new("UIGridLayout")
	gl.CellSize = UDim2.new(1 / 3, -6, 0, 110)
	gl.CellPadding = UDim2.fromOffset(8, 8)
	gl.SortOrder = Enum.SortOrder.LayoutOrder
	gl.Parent = grid
	for i, g in ipairs(C.Playtime) do
		local claimed = life.PlayClaimed[tostring(i)] == true
		local card = frame(grid, UDim2.new(), nil, DARK, 12)
		card.LayoutOrder = i
		PanelStyle.stroke(card, claimed and RGB(80, 80, 95) or RGB(255, 200, 90), 2)
		label(card, rewardText(g.reward), UDim2.new(1, -12, 0, 34), UDim2.fromOffset(6, 8), claimed and RGB(140, 140, 150) or Color3.new(1, 1, 1))
		label(card, g.min .. " min", UDim2.new(1, -12, 0, 18), UDim2.fromOffset(6, 42), RGB(180, 180, 210))
		if claimed then
			label(card, "✔ Opened", UDim2.new(1, -16, 0, 30), UDim2.new(0, 8, 1, -38), RGB(120, 255, 140))
		else
			local b = button(card, "", UDim2.new(1, -16, 0, 32), UDim2.new(0, 8, 1, -40), RGB(70, 66, 90))
			local function upd()
				local left = g.min * 60 - playNow()
				if left <= 0 then
					b.Text = "OPEN 🎁"
					b.BackgroundColor3 = RGB(255, 170, 40)
				else
					b.Text = "⏳ " .. clock(left)
				end
				return nil
			end
			upd()
			table.insert(timers, upd)
			b.MouseButton1Click:Connect(function()
				if g.min * 60 - playNow() > 0 then toast("Keep playing - this gift opens in " .. clock(g.min * 60 - playNow())) return end
				granted(request("PlaytimeClaim", i))
			end)
		end
	end
end

local function missionRows(list, weekly)
	for _, m in ipairs(list) do
		local def = C.MissionById[m.id]
		if def then
			local r = row(64)
			local goalText = def.goalKi and fmt(m.goal) or tostring(m.goal)
			label(r, (def.text):format(goalText), UDim2.new(1, -150, 0, 24), UDim2.fromOffset(12, 6), Color3.new(1, 1, 1), Enum.TextXAlignment.Left)
			bar(r, m.prog / math.max(1, m.goal), UDim2.fromOffset(12, 38), UDim2.new(1, -250, 0, 14), weekly and RGB(150, 110, 255) or RGB(90, 200, 140))
			label(r, (def.goalKi and fmt(m.prog) or m.prog) .. " / " .. goalText, UDim2.fromOffset(120, 18), UDim2.new(1, -228, 0, 36), RGB(200, 200, 220), Enum.TextXAlignment.Right)
			if m.done then
				label(r, "✔", UDim2.fromOffset(40, 40), UDim2.new(1, -50, 0, 12), RGB(120, 255, 140))
			else
				local can = m.prog >= m.goal
				local b = button(r, can and "CLAIM" or "...", UDim2.fromOffset(84, 40), UDim2.new(1, -94, 0, 12), can and RGB(255, 170, 40) or RGB(70, 66, 90))
				b.MouseButton1Click:Connect(function()
					if not can then toast("Keep training!") return end
					granted(request("MissionClaim", weekly, m.id))
				end)
			end
		end
	end
end

function builders.Roshi()
	local h = header("")
	table.insert(timers, function() h.Text = "🐢 Daily training  -  new in " .. clock(life.DayEnds - now()) end)
	label(row(26, RGB(30, 26, 44)), "Each: " .. rewardsText(C.DailyReward) .. "   |   All 3: " .. rewardsText(C.DailyAllReward)
		.. (life.DailyAll and "  ✔" or ""), UDim2.new(1, -16, 1, -6), UDim2.fromOffset(8, 3), RGB(200, 230, 200))
	missionRows(life.Daily or {}, false)
	local h2 = header("", RGB(200, 170, 255))
	table.insert(timers, function() h2.Text = "📅 Weekly training  -  new in " .. clock(life.WeekEnds - now()) end)
	label(row(26, RGB(30, 26, 44)), "Each: " .. rewardsText(C.WeeklyReward) .. "   |   All 3: " .. rewardsText(C.WeeklyAllReward)
		.. (life.WeeklyAll and "  ✔" or ""), UDim2.new(1, -16, 1, -6), UDim2.fromOffset(8, 3), RGB(220, 210, 250))
	missionRows(life.Weekly or {}, true)
end

function builders.Sagas()
	header("🏅 Saga achievements - one-time rewards")
	local list = table.clone(C.Achievements)
	table.sort(list, function(a, b)
		local sa, sb = life.Ach[a.id], life.Ach[b.id]
		local ra = (sa and not sa.claimed and sa.prog >= a.goal) and 0 or (sa and sa.claimed) and 2 or 1
		local rb = (sb and not sb.claimed and sb.prog >= b.goal) and 0 or (sb and sb.claimed) and 2 or 1
		if ra ~= rb then return ra < rb end
		return (sa and sa.prog / a.goal or 0) > (sb and sb.prog / b.goal or 0)
	end)
	for _, a in ipairs(list) do
		local s = life.Ach[a.id] or { prog = 0, claimed = false }
		local r = row(62, s.claimed and RGB(30, 40, 34) or nil)
		label(r, a.icon, UDim2.fromOffset(44, 44), UDim2.fromOffset(8, 9))
		label(r, a.name, UDim2.new(1, -200, 0, 24), UDim2.fromOffset(58, 5), s.claimed and RGB(150, 220, 160) or Color3.new(1, 1, 1), Enum.TextXAlignment.Left)
		label(r, rewardsText(a.reward), UDim2.new(1, -200, 0, 16), UDim2.fromOffset(58, 30), RGB(220, 200, 140), Enum.TextXAlignment.Left)
		bar(r, s.prog / a.goal, UDim2.fromOffset(58, 49), UDim2.new(1, -200, 0, 6), RGB(255, 200, 80))
		if s.claimed then
			label(r, "✔", UDim2.fromOffset(40, 40), UDim2.new(1, -50, 0, 11), RGB(120, 255, 140))
		else
			local can = s.prog >= a.goal
			local b = button(r, can and "CLAIM" or (fmt(s.prog) .. "/" .. fmt(a.goal)), UDim2.fromOffset(120, 40), UDim2.new(1, -130, 0, 11),
				can and RGB(255, 170, 40) or RGB(70, 66, 90))
			b.MouseButton1Click:Connect(function()
				if not can then return end
				granted(request("AchievementClaim", a.id))
			end)
		end
	end
end

function builders.Potions()
	header("🧪 Potions - drink to boost for 15 min (stacks up to 2h)")
	for _, p in ipairs(C.Potions) do
		local have = life.Potions[p.id] or 0
		local r = row(70)
		PanelStyle.stroke(r, p.color, 1.5)
		label(r, p.icon, UDim2.fromOffset(48, 48), UDim2.fromOffset(8, 11))
		label(r, p.name .. "  <font color='#cccccc'>x" .. have .. "</font>", UDim2.new(1, -220, 0, 26), UDim2.fromOffset(64, 6), p.color, Enum.TextXAlignment.Left)
		label(r, p.desc, UDim2.new(1, -220, 0, 18), UDim2.fromOffset(64, 36), RGB(210, 210, 230), Enum.TextXAlignment.Left)
		local act = label(r, "", UDim2.fromOffset(140, 16), UDim2.new(1, -150, 0, 50), RGB(120, 255, 140))
		table.insert(timers, function()
			local left = (tonumber(life.Boosts[p.id]) or 0) - now()
			act.Text = left > 0 and ("Active " .. clock(left)) or ""
		end)
		local b = button(r, "DRINK", UDim2.fromOffset(110, 38), UDim2.new(1, -125, 0, 8), have > 0 and p.color or RGB(70, 66, 90))
		b.TextColor3 = have > 0 and RGB(20, 20, 30) or Color3.new(1, 1, 1)
		b.MouseButton1Click:Connect(function()
			if have <= 0 then toast("Get potions from gifts, Roshi, sagas, codes and Porunga") return end
			local res = request("PotionUse", p.id)
			if res and res.ok then toast(p.icon .. " " .. res.name .. " active!", true) UIFx.sound("success") end
		end)
	end
	local bond = life.Bond or 0
	local r = row(56, RGB(44, 30, 50))
	label(r, "🤝 Z Fighters Bond: " .. bond .. " friend" .. (bond == 1 and "" or "s") .. " in this server  →  +" .. math.floor(bond * C.Bond.per * 100) .. "% Ki",
		UDim2.new(1, -16, 0, 26), UDim2.fromOffset(8, 4), RGB(255, 190, 230))
	label(r, "Play with Roblox friends: +" .. math.floor(C.Bond.per * 100) .. "% Ki each (max +" .. math.floor(C.Bond.per * C.Bond.max * 100) .. "%)",
		UDim2.new(1, -16, 0, 18), UDim2.fromOffset(8, 32), RGB(210, 190, 220))
end

function builders.Mutations()
	header("🧬 Mutations - fighters on your farm can mutate during sky events")
	local ev = workspace:GetAttribute("SKY_Event")
	local active = ev and ev ~= "" and now() < (workspace:GetAttribute("SKY_Until") or 0) and ev or nil
	for _, m in ipairs(C.Mutations) do
		local r = row(58)
		PanelStyle.stroke(r, m.color, active and m.event == active and 3 or 1.5)
		label(r, m.icon, UDim2.fromOffset(44, 44), UDim2.fromOffset(8, 7))
		label(r, m.name .. "  <font color='#ffe680'>x" .. m.mult .. " Ki</font>", UDim2.new(1, -70, 0, 24), UDim2.fromOffset(58, 5), m.color, Enum.TextXAlignment.Left)
		local how
		if m.porunga then
			how = "Only from Porunga's Eternal Power wish"
		else
			local e = SkyEventConfig.ById[m.event]
			how = "During " .. (e and (e.icon .. " " .. e.name) or m.event) .. (m.saiyan and " - Saiyans only" or "")
				.. (active == m.event and "  <font color='#7dff8c'>● ACTIVE NOW</font>" or "")
		end
		label(r, how, UDim2.new(1, -70, 0, 18), UDim2.fromOffset(58, 32), RGB(210, 210, 230), Enum.TextXAlignment.Left)
	end
	label(row(44, RGB(30, 26, 44)), "A better mutation replaces a weaker one. Mutated fighters are never sold by 🗑 Sell Junk.",
		UDim2.new(1, -16, 1, -10), UDim2.fromOffset(8, 5), RGB(200, 200, 220))
end

local picks = {}
function builders.Porunga()
	local P = C.Porunga
	header("🐉 Porunga - the Namekian Eternal Dragon grants 3 wishes")
	local r = row(70, RGB(24, 40, 30))
	for i = 1, P.need do
		local on = i <= life.Namek
		local ball = frame(r, UDim2.fromOffset(44, 44), UDim2.fromOffset(14 + (i - 1) * 52, 13), on and RGB(90, 230, 110) or RGB(40, 50, 44), 22)
		PanelStyle.stroke(ball, on and RGB(255, 240, 150) or RGB(70, 80, 72), 2)
		label(ball, on and "★" or "", UDim2.fromScale(1, 1), nil, RGB(200, 40, 40))
	end
	label(r, life.Namek .. "/" .. P.need, UDim2.fromOffset(80, 30), UDim2.new(1, -94, 0, 20), RGB(150, 255, 160))
	label(row(26, RGB(30, 26, 44)), "Namek balls: Frieza Force wins, Tower bosses, gifts, weekly training, sagas, codes",
		UDim2.new(1, -16, 1, -6), UDim2.fromOffset(8, 3), RGB(200, 220, 200))
	local grid = Instance.new("Frame")
	grid.BackgroundTransparency = 1
	grid.Size = UDim2.new(1, -8, 0, 2 * 92)
	grid.LayoutOrder = nextOrder()
	grid.Parent = body
	local gl = Instance.new("UIGridLayout")
	gl.CellSize = UDim2.new(1 / 3, -6, 0, 86)
	gl.CellPadding = UDim2.fromOffset(8, 6)
	gl.Parent = grid
	local cards = {}
	local function paint()
		for id, c in pairs(cards) do
			local on = table.find(picks, id) ~= nil
			c.BackgroundColor3 = on and RGB(40, 90, 55) or DARK
			c.UIStroke.Color = on and RGB(120, 255, 150) or RGB(70, 70, 90)
		end
	end
	for _, w in ipairs(P.Wishes) do
		local c = Instance.new("TextButton")
		c.Text = ""
		c.AutoButtonColor = true
		c.BackgroundColor3 = DARK
		c.Parent = grid
		PanelStyle.corner(c, 12)
		PanelStyle.stroke(c, RGB(70, 70, 90), 2)
		label(c, w.icon .. " " .. w.name, UDim2.new(1, -10, 0, 24), UDim2.fromOffset(5, 6), RGB(150, 255, 170))
		label(c, w.desc, UDim2.new(1, -10, 0, 44), UDim2.fromOffset(5, 34), RGB(210, 210, 230))
		cards[w.id] = c
		c.MouseButton1Click:Connect(function()
			local i = table.find(picks, w.id)
			if i then table.remove(picks, i)
			elseif #picks < P.wishes then table.insert(picks, w.id)
			else toast("Pick only " .. P.wishes .. " wishes") end
			paint()
		end)
	end
	paint()
	local br = row(54, RGB(20, 34, 26))
	local b = button(br, "", UDim2.new(1, -16, 1, -12), UDim2.fromOffset(8, 6), RGB(60, 190, 90))
	table.insert(timers, function()
		local wait = life.PorungaReady - now()
		if life.Namek < P.need then b.Text = "Need " .. P.need .. " Namek Dragon Balls (" .. life.Namek .. "/" .. P.need .. ")"
		elseif wait > 0 then b.Text = "Porunga is resting... " .. clock(wait)
		else b.Text = "TAKKARAPUTO! Summon Porunga (" .. #picks .. "/" .. P.wishes .. " wishes)" end
	end)
	b.MouseButton1Click:Connect(function()
		if #picks ~= P.wishes then toast("Pick " .. P.wishes .. " different wishes") return end
		local res = request("PorungaWish", picks)
		if res and res.ok then
			table.clear(picks)
			granted(res)
			open(false)
		end
	end)
end

function builders.Codes()
	header("🔑 Redeem a code")
	local r = row(64)
	local box = Instance.new("TextBox")
	box.Size = UDim2.new(1, -170, 0, 44)
	box.Position = UDim2.fromOffset(10, 10)
	box.BackgroundColor3 = RGB(20, 16, 30)
	box.TextColor3 = Color3.new(1, 1, 1)
	box.PlaceholderText = "Enter code..."
	box.PlaceholderColor3 = RGB(130, 130, 150)
	box.Font = Enum.Font.FredokaOne
	box.TextScaled = true
	box.Text = ""
	box.ClearTextOnFocus = false
	box.Parent = r
	PanelStyle.corner(box, 10)
	local b = button(r, "REDEEM", UDim2.fromOffset(140, 44), UDim2.new(1, -150, 0, 10), RGB(255, 170, 40))
	b.MouseButton1Click:Connect(function()
		if box.Text == "" then return end
		local res = request("CodeRedeem", box.Text)
		if res and res.ok then box.Text = "" granted(res) end
	end)
	label(row(30, RGB(30, 26, 44)), "Codes are shared on our group and in updates. Each code works once.",
		UDim2.new(1, -16, 1, -8), UDim2.fromOffset(8, 4), RGB(200, 200, 220))
end

-- render: tab dəyişəndə və ya data imzası dəyişəndə yenidən qurulur (taymerlər ayrıca yenilənir)
function render(force: boolean?)
	if not win.Visible or not life then return end
	local sig
	if tab == "Codes" then
		sig = "codes"
	elseif tab == "Mutations" then
		sig = tostring(workspace:GetAttribute("SKY_Event")) .. tostring(workspace:GetAttribute("SKY_Until"))
	else
		local ok, j = pcall(HttpService.JSONEncode, HttpService, {
			life.Potions, life.PlayClaimed, life.Daily, life.Weekly, life.Ach, life.Namek, life.PorungaReady, life.Bond,
			life.DailyAll, life.WeeklyAll, tab == "Gifts" and math.floor(income) or 0,
			tab == "Gifts" and math.floor(playNow() / 60) or 0, -- dəqiqədə bir: düymə rəngi
		})
		sig = ok and j or tostring(os.clock())
	end
	sig = tab .. sig
	if not force and sig == lastSig then return end
	lastSig = sig
	local scroll = body.CanvasPosition
	clearBody()
	local ok, err = pcall(builders[tab])
	if not ok then warn("[FarmLifeUI]", tab, err) end
	body.CanvasPosition = scroll
	for _, fn in ipairs(timers) do pcall(fn) end
end

-- data ---------------------------------------------------------------------------------------------
DataEvent.OnClientEvent:Connect(function(d)
	if type(d) ~= "table" or type(d.Life) ~= "table" then return end
	life = d.Life
	income = tonumber(d.Income) or income
	playBase, playAt = tonumber(life.Play) or 0, os.clock()
	render(false)
end)

-- hər saniyə: taymerlər, badge, pill-lər, düymə altı yazı
task.spawn(function()
	while true do
		task.wait(1)
		if life then
			if win.Visible then
				for _, fn in ipairs(timers) do pcall(fn) end
			end
			local n = counts()
			local total = n.Gifts + n.Roshi + n.Sagas + n.Porunga
			badge.Visible = total > 0
			badgeL.Text = tostring(total)
			for id, dot in pairs(tabDots) do dot.Visible = (n[id] or 0) > 0 end
			-- növbəti hədiyyə
			local nextLeft
			for i, g in ipairs(C.Playtime) do
				if not life.PlayClaimed[tostring(i)] then
					nextLeft = g.min * 60 - playNow()
					break
				end
			end
			if n.Gifts > 0 then
				hudIcon.Text = "🎁"
				hudSub.Text = "CLAIM!"
				hudSub.TextColor3 = RGB(255, 232, 95)
			elseif nextLeft then
				hudIcon.Text = "🎁"
				hudSub.Text = clock(nextLeft)
				hudSub.TextColor3 = RGB(255, 252, 235)
			else
				hudIcon.Text = "📜"
				hudSub.Text = "Quests"
				hudSub.TextColor3 = RGB(255, 252, 235)
			end
			-- pill-lər
			local t = now()
			for _, p in ipairs(C.Potions) do
				local left = (tonumber(life.Boosts[p.id]) or 0) - t
				local pill = pillByPotion[p.id]
				pill.f.Visible = left > 0
				if left > 0 then pill.l.Text = p.icon .. " x" .. p.mult .. " " .. clock(left) end
			end
			local bond = life.Bond or 0
			bondPill.Visible = bond > 0
			bondL.Text = "🤝 +" .. math.floor(bond * C.Bond.per * 100) .. "% Ki"
		end
	end
end)

-- Porunga effekti (hamı görür; çağıran oyunçu əjdahanı da görür) -----------------------------------------
local PorungaSummon = Remotes:WaitForChild("PorungaSummon", 30)
local summoning = false
local function greenify(model: Instance)
	for _, p in ipairs(model:GetDescendants()) do
		if p:IsA("BasePart") then
			local h, s, v = p.Color:ToHSV()
			if s > 0.25 and (h < 0.2 or h > 0.92) and not (h < 0.03 and s > 0.8 and v > 0.8) then
				-- qızılı / narıncı / qırmızı üzgəclər -> Porunga yaşılı (göz qırmızı qalır)
				p.Color = Color3.fromHSV(0.33 + (h - 0.1) * 0.3, math.clamp(s * 0.85, 0.35, 0.9), v * 0.85)
			end
		end
	end
end

if PorungaSummon then
	PorungaSummon.OnClientEvent:Connect(function(userId, name)
		if summoning then return end
		summoning = true
		local mine = userId == player.UserId
		local cc = Instance.new("ColorCorrectionEffect")
		cc.Name = "PorungaCC"
		cc.Parent = Lighting
		TweenService:Create(cc, TweenInfo.new(1.5), { TintColor = RGB(150, 230, 160), Brightness = -0.12, Contrast = 0.15 }):Play()
		local who = Players:GetPlayerByUserId(userId)
		local hrp = who and who.Character and who.Character:FindFirstChild("HumanoidRootPart")
		local folder = Instance.new("Folder")
		folder.Name = "PorungaFX"
		folder.Parent = workspace
		local dragon
		if hrp then
			local beam = Instance.new("Part")
			beam.Anchored, beam.CanCollide, beam.CanQuery, beam.CastShadow = true, false, false, false
			beam.Material = Enum.Material.Neon
			beam.Color = RGB(120, 255, 150)
			beam.Shape = Enum.PartType.Cylinder
			beam.Size = Vector3.new(600, 6, 6)
			beam.CFrame = CFrame.new(hrp.Position + Vector3.new(0, 300, 0)) * CFrame.Angles(0, 0, math.rad(90))
			beam.Transparency = 0.2
			beam.Parent = folder
			TweenService:Create(beam, TweenInfo.new(2.5, Enum.EasingStyle.Quad, Enum.EasingDirection.Out), { Size = Vector3.new(600, 26, 26), Transparency = 0.6 }):Play()
			pcall(function()
				local Vfx = require(Shared:WaitForChild("Vfx"))
				Vfx.groundRing(hrp.Position - Vector3.new(0, 2.5, 0), RGB(120, 255, 150), 30, 1.4, 3)
				Vfx.burst("ember", hrp.Position, RGB(140, 255, 160), 40, 2)
			end)
			pcall(function()
				local CameraShake = require(Shared:WaitForChild("CameraShake"))
				CameraShake.near(hrp.Position, 220, 1.4, 1.2)
			end)
			if mine then
				local ok, res = pcall(function()
					local Models = require(Shared:WaitForChild("CalamityModels"))
					local look = workspace.CurrentCamera.CFrame.LookVector
					local dir = Vector3.new(look.X, 0, look.Z)
					dir = dir.Magnitude > 0.01 and dir.Unit or Vector3.new(0, 0, -1)
					local base = hrp.Position + dir * 140 + Vector3.new(0, -55, 0)
					local d = Models.SuperShenron(CFrame.lookAt(base, base + dir), hrp.Position + Vector3.new(0, 2, 0))
					greenify(d.model)
					d.SetAlpha(1)
					d.model.Parent = folder
					return d
				end)
				if ok then dragon = res end
			end
		end
		local text
		if mine then
			text = label(gui, "TAKKARAPUTO! PORUNGA!", UDim2.new(0.7, 0, 0.09, 0), UDim2.new(0.15, 0, 0.14, 0), RGB(140, 255, 160))
			text.TextTransparency = 1
			TweenService:Create(text, TweenInfo.new(0.8), { TextTransparency = 0 }):Play()
		end
		local DUR = 8
		local t0 = os.clock()
		local conn
		conn = RunService.Heartbeat:Connect(function()
			local t = os.clock() - t0
			if dragon then
				pcall(dragon.SetAlpha, 1 - math.min(math.clamp(t / 1.5, 0, 1), math.clamp((DUR - t) / 2, 0, 1)))
				pcall(dragon.Update, t)
			end
			if t >= DUR then
				conn:Disconnect()
				folder:Destroy()
				if text then text:Destroy() end
				local tw = TweenService:Create(cc, TweenInfo.new(1.2), { TintColor = Color3.new(1, 1, 1), Brightness = 0, Contrast = 0 })
				tw.Completed:Connect(function() cc:Destroy() end)
				tw:Play()
				summoning = false
			end
		end)
		if not mine then toast("🐉 " .. tostring(name) .. " summoned Porunga!", true) end
	end)
end
