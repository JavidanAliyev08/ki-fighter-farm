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
local Kit = require(Shared:WaitForChild("PanelKit"))
local RequestFn = Remotes:WaitForChild("Request")
local DataEvent = Remotes:WaitForChild("DataUpdate")

local RGB = Color3.fromRGB
local ACCENT = RGB(90, 200, 140)
local DARK = PanelStyle.DARK
local fmt = Config.FormatNumber
local fmtKi = Config.FormatKi or fmt -- Ki (pul) üçün; fmt = Power, say, XP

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
panelGui.ZIndexBehavior = Enum.ZIndexBehavior.Sibling
panelGui.Parent = gui.Parent

local toastL = label(panelGui, "", UDim2.fromOffset(520, 30), UDim2.fromScale(0.5, 0.78), RGB(120, 255, 140))
toastL.AnchorPoint = Vector2.new(0.5, 0.5)
toastL.Visible = false
toastL.ZIndex = 50
local sayNote, celebrate -- pəncərə qurulanda təyin olunur
local function toast(text, good)
	if sayNote and sayNote(text, good) then return end -- pəncərə açıqdırsa yazı onun altındadır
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
		celebrate()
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
hudSub.Name = "HudText" -- FarmArcade (liveTile) bu yazını öz düyməsinə köçürür
do
	local st = hudSub:FindFirstChildOfClass("UIStroke")
	if st then st.Thickness = 2.2; st.Color = RGB(12, 14, 24) end
end

-- Menu-dakı qırmızı badge ilə eyni stil (ağ konturlu dairə)
local badge = frame(hudBtn, UDim2.fromOffset(26, 26), UDim2.new(1, -18, 0, -8), RGB(238, 48, 62), 13)
badge.ZIndex = 8
badge.Name = "Badge"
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

-- pəncərə (PanelKit; son görünüşü FarmArcade verir) ------------------------------------------------
local win, close = Kit.addWindow(panelGui, "TrainingLog", 860, 600, ACCENT, "Training Log", "📜")
local note = Kit.text(win, "", UDim2.new(0, 16, 1, -29), UDim2.new(1, -32, 0, 22), 17, Kit.MUTED)

local TABS = {
	{ id = "Gifts", text = "Gifts", icon = 21, hint = "Gifts open while you play. New ones every day at 00:00 UTC." },
	{ id = "Roshi", text = "Roshi", icon = "turtle", hint = "Finish all 3 missions for a bonus reward." },
	{ id = "Sagas", text = "Sagas", icon = 14, hint = "Each saga pays its reward once." },
	{ id = "Potions", text = "Potions", icon = "potion:KiDrink", hint = "Each drink adds 15 min, up to 2 hours." },
	{ id = "Mutations", text = "Mutate", icon = "energy", hint = "One Weather, one Lunar and one Divine mutation multiply together." },
	{ id = "Links", text = "Links", icon = "link", hint = "Place matching fighters on pads next to each other. Links stack up to +75% Ki." },
	{ id = "Porunga", text = "Porunga", icon = "namek", hint = "Namek Balls: Frieza Force wins, Tower bosses, gifts, weekly missions, sagas and codes." },
	{ id = "Codes", text = "Codes", icon = "key", hint = "Codes come with updates and in our group. Each one works once." },
}
local tab = "Gifts"
local tabBtns = {}
local tabDots = {}
local BODY_POS = UDim2.fromOffset(10, 132)
local body = Kit.list(win, BODY_POS, UDim2.new(1, -20, 1, -166), 8)
body.Name = "Body"

local noteToken = 0
local function showHint()
	for _, t in ipairs(TABS) do
		if t.id == tab then note.Text = t.hint end
	end
	note.TextColor3 = Kit.MUTED
end
showHint()
function sayNote(text, good)
	if not win.Visible then return false end
	noteToken += 1
	local my = noteToken
	note.Text = Kit.plain(text)
	note.TextColor3 = good and Kit.GREEN or Kit.RED
	task.delay(4, function() if noteToken == my then showHint() end end)
	return true
end
function celebrate()
	if win.Visible then UIFx.burst(win, Kit.GOLD, 24, UDim2.fromScale(0.5, 0.5), 40) end
end

local timers = {} -- hər saniyə çağırılan funksiyalar
local render -- forward
local lastSig = ""

local function paintTabs()
	for tid, b in pairs(tabBtns) do
		b.BackgroundColor3 = tid == tab and Kit.BTN_GREEN or RGB(62, 68, 96) -- ButtonStyle rəngi özü yeniləyir
	end
end
local function setTab(id)
	tab = id
	lastSig = ""
	noteToken += 1
	showHint()
	paintTabs()
	render(true)
	body.CanvasPosition = Vector2.zero
	body.Position = BODY_POS + UDim2.fromOffset(0, 16)
	TweenService:Create(body, TweenInfo.new(0.24, Enum.EasingStyle.Back, Enum.EasingDirection.Out), { Position = BODY_POS }):Play()
end

do
	local bar = Instance.new("Frame")
	bar.Name = "Tabs"
	bar.BackgroundTransparency = 1
	bar.Position = UDim2.fromOffset(12, 67)
	bar.Size = UDim2.new(1, -24, 0, 58)
	bar.ZIndex = 5
	bar.Parent = win
	for i, t in ipairs(TABS) do
		local b = Kit.button(bar, t.text, UDim2.new((i - 1) / #TABS, 3, 0, 0), UDim2.new(1 / #TABS, -6, 1, 0), RGB(62, 68, 96))
		b.Name = "Tab" .. t.id
		local face = b:FindFirstChild("Face")
		face.Label.Position = UDim2.fromScale(0, 0.54)
		face.Label.Size = UDim2.fromScale(1, 0.44)
		Kit.glyph(face, UDim2.new(0.5, -15, 0, 2), UDim2.fromOffset(30, 30), t.icon)
		tabBtns[t.id] = b
		local dot = frame(b, UDim2.fromOffset(15, 15), UDim2.new(1, -11, 0, -4), RGB(238, 48, 62), 8)
		dot.ZIndex = 12
		PanelStyle.stroke(dot, Kit.INK, 2)
		dot.Visible = false
		tabDots[t.id] = dot
		b.MouseButton1Click:Connect(function() setTab(t.id) end)
	end
	paintTabs()
end

local function open(on)
	win.Visible = on
	if on then setTab(tab) end
end
hudBtn.MouseButton1Click:Connect(function() UIFx.sound("click"); open(not win.Visible) end)
close.MouseButton1Click:Connect(function() open(false) end)

-- sətir / kart yaradanlar ----------------------------------------------------------------------
local order = 0
local function nextOrder() order += 1 return order end
local function clearBody()
	Kit.clear(body)
	table.clear(timers)
	order = 0
end
local function row(height, color, selected)
	local r = Kit.card(body, UDim2.new(), UDim2.new(1, 0, 0, height), color, selected)
	r.LayoutOrder = nextOrder()
	return r
end
local function plainRow(height)
	local r = Kit.pane(body, UDim2.new(), UDim2.new(1, 0, 0, height))
	r.LayoutOrder = nextOrder()
	return r
end
-- bölmə başlığı: ikon + ad, sağda canlı yazı üçün label qaytarır
local function section(title, icon, color)
	local h = Instance.new("Frame")
	h.BackgroundTransparency = 1
	h.Size = UDim2.new(1, 0, 0, 30)
	h.LayoutOrder = nextOrder()
	h.Parent = body
	Kit.glyph(h, UDim2.fromOffset(2, 0), UDim2.fromOffset(30, 30), icon)
	Kit.text(h, title, UDim2.fromOffset(40, 2), UDim2.new(0.5, -40, 0, 26), 22, color, Kit.LEFT)
	return Kit.text(h, "", UDim2.new(0.5, 0, 0, 5), UDim2.new(0.5, -6, 0, 20), 16, Kit.MUTED, Kit.RIGHT)
end
local function gridOf(height, cell)
	local grid = Instance.new("Frame")
	grid.BackgroundTransparency = 1
	grid.Size = UDim2.new(1, 0, 0, height)
	grid.LayoutOrder = nextOrder()
	grid.Parent = body
	local gl = Instance.new("UIGridLayout")
	gl.CellSize = UDim2.new(1 / 3, -6, 0, cell)
	gl.CellPadding = UDim2.fromOffset(9, 8)
	gl.SortOrder = Enum.SortOrder.LayoutOrder
	gl.Parent = grid
	return grid
end
local function rewardText(r)
	if r.kind == "ki" then
		return fmtKi(math.max(r.min or 0, income * 60 * (r.minutes or 0))) .. " Ki"
	end
	return Kit.plain(C.RewardText(r))
end
local function rewardsText(list)
	local t = {}
	for _, r in ipairs(list) do table.insert(t, rewardText(r)) end
	return table.concat(t, "  +  ")
end
-- tapşırıq sətri: ikon, ad, mükafat, zolaq və sağda Claim / faiz / ✔
local function taskRow(o)
	local color = o.done and Kit.BTN_OFF or (o.ready and Kit.GOLD or o.color)
	local r = row(o.sub and 82 or 66, color)
	local y = o.sub and 13 or 9
	local slot = Kit.slot(r, UDim2.fromOffset(11, y), o.sub and 56 or 48, o.color, o.icon, "")
	local x = o.sub and 80 or 72
	Kit.text(r, o.title, UDim2.fromOffset(x, 8), UDim2.new(1, -x - 140, 0, 25), 21, o.done and Kit.MUTED or Kit.WHITE, Kit.LEFT)
	if o.sub then
		Kit.text(r, o.sub, UDim2.fromOffset(x, 33), UDim2.new(1, -x - 140, 0, 18), 15, Kit.GOLD, Kit.LEFT)
	end
	local fill = Kit.meter(r, UDim2.fromOffset(x, o.sub and 55 or 38), UDim2.new(1, -x - 142, 0, 18), o.done and Kit.BTN_OFF or o.color, 0)
	local count = Kit.text(r, "", UDim2.fromOffset(x, o.sub and 55 or 38), UDim2.new(1, -x - 142, 0, 18), 14)
	count.ZIndex = 6
	local pct
	if o.done then
		Kit.glyph(r, UDim2.new(1, -86, 0.5, -20), UDim2.fromOffset(40, 40), "check")
	elseif o.ready then
		Kit.wiggle(slot)
		local b = Kit.button(r, "Claim", UDim2.new(1, -124, 0.5, -21), UDim2.fromOffset(110, 42), RGB(245, 150, 30))
		b.Activated:Connect(o.claim)
	else
		pct = Kit.text(r, "", UDim2.new(1, -124, 0.5, -14), UDim2.fromOffset(110, 28), 22, Kit.MUTED)
	end
	-- irəliləyiş sətri yenidən qurmadan hər saniyə yenilənir
	table.insert(timers, function()
		local prog = o.done and o.goal or math.min(o.prog(), o.goal)
		local k = math.clamp(prog / math.max(1, o.goal), 0, 1)
		fill.Size = UDim2.fromScale(k, 1)
		local f = o.total and Config.FormatKiTotal or (o.ki and fmtKi or fmt)
		count.Text = f(prog) .. " / " .. f(o.goal)
		if pct then pct.Text = math.floor(k * 100) .. "%" end
	end)
	return r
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
	local last = C.Playtime[#C.Playtime].min
	local top = row(72, Kit.BTN_GREEN)
	Kit.slot(top, UDim2.fromOffset(11, 9), 54, RGB(75, 160, 255), 22, "")
	local played = Kit.text(top, "", UDim2.fromOffset(78, 8), UDim2.new(0.6, -78, 0, 25), 21, Kit.WHITE, Kit.LEFT)
	local nextL = Kit.text(top, "", UDim2.new(0.6, 0, 0, 10), UDim2.new(0.4, -16, 0, 21), 17, Kit.GOLD, Kit.RIGHT)
	local fill = Kit.meter(top, UDim2.fromOffset(78, 41), UDim2.new(1, -94, 0, 17), Kit.BTN_GREEN, 0)
	for _, g in ipairs(C.Playtime) do -- hər hədiyyənin yeri zolaqda
		if g.min < last then
			local tick = frame(fill.Parent, UDim2.new(0, 3, 1, -4), UDim2.new(g.min / last, -1, 0, 2), Kit.WHITE, 2)
			tick.BackgroundTransparency = 0.45
			tick.ZIndex = 5
		end
	end
	table.insert(timers, function()
		local play = playNow()
		played.Text = "Played today: " .. math.floor(play / 60) .. " min"
		fill.Size = UDim2.fromScale(math.clamp(play / (last * 60), 0, 1), 1)
		local left
		for _, g in ipairs(C.Playtime) do
			if g.min * 60 > play then left = g.min * 60 - play break end
		end
		nextL.Text = left and ("Next gift in " .. clock(left)) or ("New gifts in " .. clock(life.DayEnds - now()))
	end)

	local grid = gridOf(math.ceil(#C.Playtime / 3) * 114 - 8, 106)
	for i, g in ipairs(C.Playtime) do
		local claimed = life.PlayClaimed[tostring(i)] == true
		local ready = not claimed and playNow() >= g.min * 60
		local icon, color = Kit.reward(g.reward)
		local card = Kit.card(grid, UDim2.new(), UDim2.new(), claimed and Kit.BTN_OFF or (ready and Kit.GOLD or color), ready or claimed or g.big == true)
		card.LayoutOrder = i
		local slot = Kit.slot(card, UDim2.fromOffset(10, 10), 52, claimed and Kit.BTN_OFF or color, icon, "")
		Kit.text(card, rewardText(g.reward), UDim2.fromOffset(71, 9), UDim2.new(1, -80, 0, 32), 20, claimed and Kit.MUTED or Kit.WHITE, Kit.LEFT)
		Kit.text(card, g.min .. " min of play", UDim2.fromOffset(71, 42), UDim2.new(1, -80, 0, 19), 15, Kit.MUTED, Kit.LEFT)
		if claimed then
			Kit.glyph(card, UDim2.new(0.5, -50, 1, -36), UDim2.fromOffset(27, 27), "check")
			Kit.text(card, "Opened", UDim2.new(0.5, -18, 1, -34), UDim2.fromOffset(90, 23), 18, Kit.GREEN, Kit.LEFT)
		elseif ready then
			Kit.wiggle(slot)
			local b = Kit.button(card, "Open!", UDim2.new(0, 10, 1, -40), UDim2.new(1, -20, 0, 32), RGB(245, 150, 30))
			b.Activated:Connect(function() granted(request("PlaytimeClaim", i)) end)
		else
			local pos, size = UDim2.new(0, 12, 1, -32), UDim2.new(1, -24, 0, 21)
			local bar = Kit.meter(card, pos, size, color, 0)
			local t = Kit.text(card, "", pos, size, 16)
			t.ZIndex = 6
			table.insert(timers, function()
				t.Text = clock(g.min * 60 - playNow())
				bar.Size = UDim2.fromScale(math.clamp(playNow() / (g.min * 60), 0, 1), 1)
			end)
		end
	end
end

local MISSION_ICON = { Hatch = 16, Tower = 19, Earn = 12, Aura = 15, Trait = 5, Play = 22, Mutate = "energy", Potion = "potion:KiDrink" }
local function missionRows(list, weekly)
	for _, m in ipairs(list) do
		local def = C.MissionById[m.id]
		if def then
			local goalText = def.goalKi and fmtKi(m.goal) or tostring(m.goal)
			taskRow({
				icon = MISSION_ICON[m.id] or 13, color = weekly and RGB(165, 110, 255) or RGB(60, 200, 130),
				title = (def.text):format(goalText), goal = m.goal, ki = def.goalKi,
				prog = function()
					for _, live in ipairs((weekly and life.Weekly or life.Daily) or {}) do
						if live.id == m.id then return live.prog end
					end
					return m.prog
				end,
				done = m.done, ready = not m.done and m.prog >= m.goal,
				claim = function() granted(request("MissionClaim", weekly, m.id)) end,
			})
		end
	end
end
local function bonusRow(each, all, got)
	local r = plainRow(46)
	Kit.text(r, "Each mission:  <font color='#ffffff'>" .. rewardsText(each) .. "</font>", UDim2.fromOffset(12, 3), UDim2.new(1, -24, 0, 20), 15, Kit.MUTED, Kit.LEFT)
	Kit.text(r, "All 3 done:  <font color='#ffdb48'>" .. rewardsText(all) .. "</font>" .. (got and "  <font color='#61ff8f'>Received</font>" or ""),
		UDim2.fromOffset(12, 23), UDim2.new(1, -24, 0, 20), 15, Kit.MUTED, Kit.LEFT)
end

function builders.Roshi()
	local d = section("Daily missions", "turtle", RGB(140, 255, 170))
	table.insert(timers, function() d.Text = "New in " .. clock(life.DayEnds - now()) end)
	bonusRow(C.DailyReward, C.DailyAllReward, life.DailyAll)
	missionRows(life.Daily or {}, false)
	local w = section("Weekly missions", 17, RGB(205, 175, 255))
	table.insert(timers, function() w.Text = "New in " .. clock(life.WeekEnds - now()) end)
	bonusRow(C.WeeklyReward, C.WeeklyAllReward, life.WeeklyAll)
	missionRows(life.Weekly or {}, true)
end

local SAGA_ICON = { -- stat -> ikon, rəng
	discovered = { 8, RGB(60, 205, 200) }, towerBest = { 19, RGB(240, 80, 90) }, boosts = { 15, RGB(255, 140, 50) },
	total = { 2, RGB(90, 210, 100) }, mutateAll = { "energy", RGB(80, 175, 255) }, ["ownMut:GreatApe"] = { "moon", RGB(170, 120, 255) },
	["ownVariant:Cosmic"] = { "planet", RGB(130, 120, 255) }, porunga = { "namek", RGB(70, 205, 100) }, fusions = { "fusion", RGB(60, 205, 200) },
}
function builders.Sagas()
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
		local look = SAGA_ICON[a.stat] or { 14, Kit.GOLD }
		taskRow({
			icon = look[1], color = look[2], title = a.name, sub = rewardsText(a.reward),
			goal = a.goal, total = a.stat == "total", prog = function() return life.Ach[a.id] and life.Ach[a.id].prog or 0 end,
			done = s.claimed, ready = not s.claimed and s.prog >= a.goal,
			claim = function() granted(request("AchievementClaim", a.id)) end,
		})
	end
end

function builders.Potions()
	for _, p in ipairs(C.Potions) do
		local have = life.Potions[p.id] or 0
		local r = row(82, p.color, have > 0)
		Kit.slot(r, UDim2.fromOffset(11, 11), 60, p.color, "potion:" .. p.id, "")
		Kit.text(r, p.name .. "  <font color='#ffdb48'>x" .. have .. "</font>", UDim2.fromOffset(84, 9), UDim2.new(1, -230, 0, 27), 23, p.color:Lerp(Kit.WHITE, 0.35), Kit.LEFT)
		Kit.text(r, p.desc, UDim2.fromOffset(84, 37), UDim2.new(1, -230, 0, 18), 15, Kit.MUTED, Kit.LEFT)
		local act = Kit.text(r, "", UDim2.fromOffset(84, 56), UDim2.new(1, -230, 0, 18), 15, Kit.GREEN, Kit.LEFT)
		table.insert(timers, function()
			local left = (tonumber(life.Boosts[p.id]) or 0) - now()
			act.Text = left > 0 and ("Active for " .. clock(left)) or ""
		end)
		local b = Kit.button(r, "Drink", UDim2.new(1, -134, 0, 19), UDim2.fromOffset(120, 44), have > 0 and Kit.BTN_GREEN or Kit.BTN_OFF)
		b.Activated:Connect(function()
			if have <= 0 then toast("Get potions from gifts, Roshi, sagas, codes and Porunga") return end
			local res = request("PotionUse", p.id)
			if res and res.ok then toast(res.name .. " is active!", true) UIFx.sound("success") celebrate() end
		end)
	end
	local bond = life.Bond or 0
	local r = row(70, RGB(255, 130, 200), bond > 0)
	Kit.slot(r, UDim2.fromOffset(11, 10), 50, RGB(255, 130, 200), 7, "")
	Kit.text(r, "Z Fighters Bond:  <font color='#ffdb48'>+" .. math.floor(bond * C.Bond.per * 100) .. "% Ki</font>", UDim2.fromOffset(74, 9), UDim2.new(1, -90, 0, 26), 21, Kit.WHITE, Kit.LEFT)
	Kit.text(r, bond .. (bond == 1 and " friend" or " friends") .. " in this server. Each one gives +" .. math.floor(C.Bond.per * 100) .. "% Ki, up to +"
		.. math.floor(C.Bond.per * C.Bond.max * 100) .. "%.", UDim2.fromOffset(74, 37), UDim2.new(1, -90, 0, 20), 15, Kit.MUTED, Kit.LEFT)
end

local MUT_ICON = { Charged = 12, Namekian = "luck", Starborn = "meteor", Overdrive = 15, GreatApe = "moon", GoldenApe = 14, GodKi = "energy", Eternal = "namek" }
function builders.Mutations()
	local ev = workspace:GetAttribute("SKY_Event")
	local active = ev and ev ~= "" and now() < (workspace:GetAttribute("SKY_Until") or 0) and ev or nil
	for _, m in ipairs(C.Mutations) do
		local live = active ~= nil and (m.event == active or m.rodOnly == true)
		local how
		if m.porunga then
			how = "Porunga's Eternal Power wish"
		elseif m.rodOnly then
			how = "Any Sky Event, with a Ki Lightning Rod or the Realm of Gods link"
		else
			local e = SkyEventConfig.ById[m.event]
			how = "During " .. (e and e.name or m.event)
				.. (m.event == "FullMoon" and " or near a Blutz Projector" or "")
				.. (m.saiyan and ", Saiyans only" or (m.nonSaiyan and ", non-Saiyans only" or ""))
				.. (m.needsWeather and ", needs a Weather mutation first" or "")
		end
		local r = row(68, m.color, live)
		Kit.slot(r, UDim2.fromOffset(11, 9), 50, m.color, MUT_ICON[m.id] or 10, m.icon)
		local cat = m.slot or "weather"
		Kit.text(r, m.name .. "  <font color='#a8c4ff'>• " .. cat:sub(1, 1):upper() .. cat:sub(2) .. "</font>", UDim2.fromOffset(74, 8), UDim2.new(1, -210, 0, 26), 21, m.color:Lerp(Kit.WHITE, 0.35), Kit.LEFT)
		Kit.text(r, how, UDim2.fromOffset(74, 37), UDim2.new(1, -210, 0, 20), 15, Kit.MUTED, Kit.LEFT)
		Kit.text(r, "x" .. m.mult .. " Ki", UDim2.new(1, -124, 0, live and 8 or 20), UDim2.fromOffset(110, 28), 23, Kit.GOLD, Kit.RIGHT)
		if live then Kit.text(r, "Active now", UDim2.new(1, -124, 0, 38), UDim2.fromOffset(110, 19), 15, Kit.GREEN, Kit.RIGHT) end
	end
end

local LINK_ICON = { Rivals = 15, GodRealm = "planet", MajinChaos = "majin", Reactor = 12, Mentor = "turtle", FriezaForce = "saucer", ZDefenders = 7 }
function builders.Links()
	local SynergyConfig = require(Shared:WaitForChild("SynergyConfig"))
	local activeCounts = (life and life.Links) or {}
	for _, link in ipairs(SynergyConfig.Links) do
		local n = tonumber(activeCounts[link.id]) or 0
		local r = row(70, n > 0 and Kit.GREEN or link.color, n > 0)
		Kit.slot(r, UDim2.fromOffset(11, 10), 50, link.color, LINK_ICON[link.id] or "link", link.icon)
		Kit.text(r, link.name, UDim2.fromOffset(74, 8), UDim2.new(1, -220, 0, 26), 21, link.color:Lerp(Kit.WHITE, 0.35), Kit.LEFT)
		Kit.text(r, link.desc, UDim2.fromOffset(74, 36), UDim2.new(1, -90, 0, 22), 15, Kit.MUTED, Kit.LEFT)
		if n > 0 then Kit.text(r, n .. (n > 1 and " links active" or " link active"), UDim2.new(1, -144, 0, 11), UDim2.fromOffset(130, 21), 16, Kit.GREEN, Kit.RIGHT) end
	end
end

local picks = {}
local WISH_ICON = { Eternal = "namek", VariantUp = 10, Potions = "potion:NamekWater", Riches = 2, Shards = 5, Senzu = "senzu" }
function builders.Porunga()
	local P = C.Porunga
	local r = row(86, Kit.BTN_GREEN, life.Namek >= P.need)
	for i = 1, P.need do
		Kit.glyph(r, UDim2.new(0, 14 + (i - 1) * 62, 0, 15), UDim2.fromOffset(56, 56), i <= life.Namek and "namek" or "namek:off")
	end
	Kit.text(r, math.min(life.Namek, P.need) .. " / " .. P.need, UDim2.new(1, -190, 0, 13), UDim2.fromOffset(174, 34), 30, Kit.GREEN, Kit.RIGHT)
	Kit.text(r, "Namek Balls", UDim2.new(1, -190, 0, 49), UDim2.fromOffset(174, 20), 16, Kit.MUTED, Kit.RIGHT)
	local title = section("Pick " .. P.wishes .. " wishes", 10, Kit.GOLD)
	local grid = gridOf(2 * 104 - 8, 96)
	for i, w in ipairs(P.Wishes) do
		local holder = Instance.new("Frame")
		holder.BackgroundTransparency = 1
		holder.LayoutOrder = i
		holder.Parent = grid
		local function paint()
			title.Text = #picks .. " / " .. P.wishes .. " picked"
			local on = table.find(picks, w.id) ~= nil
			Kit.clear(holder)
			local c = Kit.card(holder, UDim2.new(), UDim2.fromScale(1, 1), on and Kit.GREEN or RGB(75, 160, 255), on)
			Kit.slot(c, UDim2.fromOffset(10, 10), 46, RGB(60, 190, 120), WISH_ICON[w.id] or 10, w.icon)
			Kit.text(c, w.name, UDim2.fromOffset(64, 9), UDim2.new(1, on and -104 or -72, 0, 24), 19, on and Kit.GREEN or Kit.WHITE, Kit.LEFT)
			Kit.text(c, w.desc, UDim2.fromOffset(64, 35), UDim2.new(1, -74, 0, 54), 14, Kit.MUTED, Kit.LEFT).TextYAlignment = Enum.TextYAlignment.Top
			if on then Kit.glyph(c, UDim2.new(1, -35, 0, 7), UDim2.fromOffset(28, 28), "check") end
			Kit.hit(c, function()
				local at = table.find(picks, w.id)
				if at then table.remove(picks, at)
				elseif #picks < P.wishes then table.insert(picks, w.id)
				else toast("Pick only " .. P.wishes .. " wishes") return end
				paint()
			end)
		end
		paint()
	end
	local holder = Instance.new("Frame")
	holder.BackgroundTransparency = 1
	holder.Size = UDim2.new(1, 0, 0, 56)
	holder.LayoutOrder = nextOrder()
	holder.Parent = body
	local b = Kit.button(holder, "", UDim2.fromScale(0.15, 0.04), UDim2.fromScale(0.7, 0.88), Kit.BTN_OFF)
	b.Text = "Summon Porunga"
	table.insert(timers, function()
		local wait = life.PorungaReady - now()
		local ready = false
		if life.Namek < P.need then b.Text = "Need " .. (P.need - life.Namek) .. " more Namek Ball" .. (P.need - life.Namek == 1 and "" or "s")
		elseif wait > 0 then b.Text = "Porunga rests for " .. clock(wait)
		else b.Text = "Summon Porunga!" ready = true end
		b.BackgroundColor3 = ready and Kit.BTN_GREEN or Kit.BTN_OFF
	end)
	b.Activated:Connect(function()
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
	local r = row(150, Kit.GOLD)
	Kit.slot(r, UDim2.fromOffset(14, 14), 58, RGB(255, 170, 50), "key", "")
	Kit.text(r, "Got a code?", UDim2.fromOffset(86, 14), UDim2.new(1, -100, 0, 31), 26, Kit.WHITE, Kit.LEFT)
	Kit.text(r, "Type it below to get free rewards.", UDim2.fromOffset(86, 47), UDim2.new(1, -100, 0, 21), 16, Kit.MUTED, Kit.LEFT)
	local box = Instance.new("TextBox")
	box.Name = "CodeBox"
	box.Position = UDim2.fromOffset(16, 88)
	box.Size = UDim2.new(1, -190, 0, 46)
	box.BackgroundColor3 = Kit.INK
	box.TextColor3 = Kit.WHITE
	box.PlaceholderText = "Enter code"
	box.PlaceholderColor3 = RGB(130, 140, 180)
	box.Font = Enum.Font.FredokaOne
	box.TextSize = 24
	box.Text = ""
	box.ClearTextOnFocus = false
	box.ZIndex = 5
	box.Parent = r
	PanelStyle.corner(box, 11)
	PanelStyle.stroke(box, RGB(95, 110, 180), 2)
	local b = Kit.button(r, "Redeem", UDim2.new(1, -162, 0, 88), UDim2.fromOffset(146, 46), Kit.BTN_GREEN)
	b.Activated:Connect(function()
		if box.Text == "" then return end
		local res = request("CodeRedeem", box.Text)
		if res and res.ok then box.Text = "" granted(res) end
	end)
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
		-- yalnız bu tabın görünüşünü dəyişən şeylər (rəqəmlər taymerlə yenilənir, siyahı hər saniyə qurulmur)
		local parts = {}
		if tab == "Gifts" then
			parts = { life.PlayClaimed, fmt(income * 60), math.floor(playNow() / 60) } -- dəqiqədə bir: hazır olan hədiyyə
		elseif tab == "Roshi" then
			parts = { tostring(life.DailyAll), tostring(life.WeeklyAll), fmt(income * 60) }
			for _, set in ipairs({ life.Daily or {}, life.Weekly or {} }) do
				for _, m in ipairs(set) do table.insert(parts, { m.id, m.goal, tostring(m.done), m.prog >= m.goal }) end
			end
		elseif tab == "Sagas" then
			for _, a in ipairs(C.Achievements) do
				local s = life.Ach[a.id]
				table.insert(parts, s and (s.claimed and 2 or (s.prog >= a.goal and 1)) or 0)
			end
		elseif tab == "Potions" then
			parts = { life.Potions, life.Bond or 0 }
		elseif tab == "Links" then
			parts = { life.Links or {} }
		else
			parts = { life.Namek }
		end
		local ok, j = pcall(HttpService.JSONEncode, HttpService, parts)
		sig = ok and j or tostring(os.clock())
	end
	sig = tab .. sig .. "x" .. Config.KiMult()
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
			hudBtn:SetAttribute("Ready", total > 0)
			if total > 0 then
				hudIcon.Text = "🎁"
				hudSub.Text = "CLAIM!"
				hudSub.TextColor3 = RGB(255, 232, 95)
			elseif nextLeft then
				hudIcon.Text = "🎁"
				hudSub.Text = clock(nextLeft)
				hudSub.TextColor3 = RGB(255, 252, 235)
			else
				-- bugünkü hədiyyələrin hamısı açılıb: "Quests" ilə yeni hədiyyələrə qalan vaxt növbələşir
				local reset = tonumber(life.DayEnds) and (tonumber(life.DayEnds) - now()) or nil
				if reset and reset > 0 then
					hudIcon.Text = "🎁"
					hudSub.Text = clock(reset)
					hudSub.TextColor3 = RGB(190, 220, 255)
				else
					hudIcon.Text = "📜"
					hudSub.Text = "Done"
					hudSub.TextColor3 = RGB(255, 252, 235)
				end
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
		local GameAudio = require(Shared:WaitForChild("GameAudio"))
		if mine then
			local score = GameAudio.scene("Porunga")
			score:bind(folder)
			score:music("shenron", { fade = 1.5 })
			score:loop("wind", { vol = 1.2, fade = 1.5 })
			score:sfx("thunder")
			task.delay(1.2, function() score:sfx("dragonRoar", { pitch = 0.88 }) end)
			task.delay(4, function() score:sfx("gong") score:sfx("sparkle") end)
		elseif hrp then
			GameAudio.sfx("lightning", { pos = hrp.Position, world = true })
		end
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
