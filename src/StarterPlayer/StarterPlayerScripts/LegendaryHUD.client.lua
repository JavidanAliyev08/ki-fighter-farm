-- LocalScript: StarterPlayer/StarterPlayerScripts/LegendaryHUD
-- Legendary Super Saiyan boss döyüşünün HUD-u (yalnız LegendaryState == "Fight" olanda):
--   * animasiyalı HP bar: sürətli doluluq + gecikən "zərər izi", zərbədə titrəmə/ağ parıltı, axan parıltı
--   * nazik Rage xətti; Rage rejimində barın içində "IMMUNE" + geri sayım, bar və ad qırmızı olur
--   * kiçik droplar (Shared/BossDrops): ikon + zərər payına görə canlı faiz; düymə adları və zərər cədvəlini açır
--   * taymer, sənin zərərin, replikalar (titrəyən böyük yazı), qələbə / məğlubiyyət banneri
-- Məlumat: arena.LegendaryBoss.Anchor atributları + Remotes.LegendaryFX (Quote / Rage / Defeat / Escape).
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local TweenService = game:GetService("TweenService")
local HttpService = game:GetService("HttpService")

local player = Players.LocalPlayer
local Shared = ReplicatedStorage:WaitForChild("Shared")
local C = require(Shared:WaitForChild("LegendaryBossConfig"))
local BC = require(Shared:WaitForChild("BlackGokuBossConfig"))
local Config = require(Shared:WaitForChild("GameConfig"))
local CombatFx = require(Shared:WaitForChild("CombatFx"))
local BossDrops = require(Shared:WaitForChild("BossDrops"))
local BossDropsUI = require(Shared:WaitForChild("BossDropsUI"))
local TraitConfig = require(Shared:WaitForChild("TraitConfig"))
local FX = ReplicatedStorage:WaitForChild("Remotes"):WaitForChild("LegendaryFX")
-- Eyni HUD Goku Black döyüşündə də işləyir (BlackGokuState == "Fight"): profil dəyişir (ad, rənglər, anchor, atributlar)
local FX2 = ReplicatedStorage:WaitForChild("Remotes"):WaitForChild("BlackGokuFX")

local fmt = Config.FormatNumber
local RGB = Color3.fromRGB
local GREEN = C.Colors.Green
local RAGE = C.Colors.Rage

---------------------------------------------------------------- UI
local gui = Instance.new("ScreenGui")
gui.Name = "LegendaryHUD"
gui.ResetOnSpawn = false
gui.DisplayOrder = 30
gui.Enabled = false
gui.Parent = player:WaitForChild("PlayerGui")

local function corner(p, r) local c = Instance.new("UICorner"); c.CornerRadius = UDim.new(0, r); c.Parent = p end
local function stroke(p, col, th) local s = Instance.new("UIStroke"); s.Color = col; s.Thickness = th; s.ApplyStrokeMode = Enum.ApplyStrokeMode.Border; s.Parent = p; return s end
local function label(parent, text, size, pos, color, font)
	local l = Instance.new("TextLabel")
	l.BackgroundTransparency = 1
	l.Text = text
	l.Size = size
	l.Position = pos
	l.Font = font or Enum.Font.GothamBlack
	l.TextScaled = true
	l.TextColor3 = color or Color3.new(1, 1, 1)
	local s = Instance.new("UIStroke"); s.Thickness = 2; s.Color = RGB(5, 10, 5); s.Parent = l
	l.Parent = parent
	return l
end

local root = Instance.new("Frame")
root.Name = "BossBar"
root.AnchorPoint = Vector2.new(0.5, 0)
root.Position = UDim2.new(0.5, 0, 0, 118)
root.Size = UDim2.new(0.39, 0, 0, 104) -- telefonda sağdakı Events düyməsinə dəymir
root.BackgroundTransparency = 1
root.Parent = gui
local sizeC = Instance.new("UISizeConstraint"); sizeC.MaxSize = Vector2.new(620, 104); sizeC.MinSize = Vector2.new(340, 104); sizeC.Parent = root

-- Bütün hissələr Body-nin içindədir: Studio-dakı FarmArcade BossBar-ın birbaşa uşaqlarının fonunu və çərçivəsini silir.
local INK = RGB(12, 12, 24)
local function box(parent, name, pos, size, col, tr, r)
	local f = Instance.new("Frame")
	f.Name, f.Position, f.Size = name, pos, size
	f.BackgroundColor3, f.BackgroundTransparency, f.BorderSizePixel = col, tr, 0
	f.Parent = parent
	if r then corner(f, r) end
	return f
end
local function txt(parent, text, pos, size, px, col, align, font)
	local l = label(parent, text, size, pos, col, font or Enum.Font.GothamBold)
	l.TextScaled, l.TextSize = false, px
	l.TextXAlignment = Enum.TextXAlignment[align or "Left"]
	local s = l:FindFirstChildOfClass("UIStroke") :: UIStroke
	s.Thickness, s.Color = 1.2, INK
	return l
end

local body = box(root, "Body", UDim2.new(), UDim2.new(1, 0, 0, 104), INK, 1)

-- başlıq: ad | can faizi | vaxt | siyahı düyməsi
local nameLbl = txt(body, C.Name, UDim2.new(), UDim2.new(1, -186, 0, 26), 21, Color3.new(1, 1, 1), "Left", Enum.Font.FredokaOne)
nameLbl.TextTruncate = Enum.TextTruncate.AtEnd
nameLbl.TextScaled = true -- dar ekranda ad kiçilir
local nameCap = Instance.new("UITextSizeConstraint"); nameCap.MaxTextSize, nameCap.MinTextSize = 21, 14; nameCap.Parent = nameLbl
local hpPct = txt(body, "", UDim2.new(1, -186, 0, -2), UDim2.fromOffset(90, 28), 27, Color3.new(1, 1, 1), "Right", Enum.Font.FredokaOne)
local timerLbl = txt(body, "", UDim2.new(1, -90, 0, 2), UDim2.fromOffset(54, 24), 19, RGB(255, 222, 110), "Right", Enum.Font.FredokaOne)
local infoBtn = Instance.new("TextButton")
infoBtn.Name = "Info"
infoBtn.Text = ""
infoBtn.BackgroundTransparency = 1
infoBtn.AnchorPoint = Vector2.new(1, 0)
infoBtn.Position = UDim2.new(1, 8, 0, -7)
infoBtn.Size = UDim2.fromOffset(44, 36) -- barmaq üçün görünən nişandan böyükdür
infoBtn.ZIndex = 6
infoBtn.Parent = body
local infoIcon = box(infoBtn, "Icon", UDim2.new(1, -36, 0, 11), UDim2.fromOffset(28, 20), INK, 0.2, 6)
for i = 0, 2 do box(infoIcon, "Row", UDim2.fromOffset(7, 5 + i * 4), UDim2.fromOffset(14, 2), Color3.new(1, 1, 1), 0) end

-- HP bar
local hpBack = box(body, "HP", UDim2.fromOffset(0, 30), UDim2.new(1, 0, 0, 22), INK, 0.15, 6)
hpBack.ClipsDescendants = true
local hpStroke = stroke(hpBack, GREEN, 1.5)
local trail = box(hpBack, "Trail", UDim2.new(), UDim2.fromScale(1, 1), RGB(255, 60, 50), 0, 6)
local fill = box(hpBack, "Fill", UDim2.new(), UDim2.fromScale(1, 1), Color3.new(1, 1, 1), 0, 6)
local fillGrad = Instance.new("UIGradient")
fillGrad.Rotation = 90
fillGrad.Parent = fill
local shine = box(fill, "Shine", UDim2.new(), UDim2.new(0.18, 0, 1, 0), Color3.new(1, 1, 1), 0.85)
local shineGrad = Instance.new("UIGradient")
shineGrad.Transparency = NumberSequence.new({ NumberSequenceKeypoint.new(0, 1), NumberSequenceKeypoint.new(0.5, 0), NumberSequenceKeypoint.new(1, 1) })
shineGrad.Parent = shine
for q = 1, 3 do -- 25 / 50 / 75% bölgüləri
	box(hpBack, "Tick", UDim2.new(q / 4, -1, 0, 0), UDim2.new(0, 1, 1, 0), INK, 0.55).ZIndex = 2
end
local hitFlash = box(hpBack, "Flash", UDim2.new(), UDim2.fromScale(1, 1), Color3.new(1, 1, 1), 1)
hitFlash.ZIndex = 3
local hpText = txt(hpBack, "", UDim2.new(), UDim2.fromScale(1, 1), 15, Color3.new(1, 1, 1), "Center", Enum.Font.FredokaOne) -- "312B / 500B" və ya "IMMUNE 5.1s"
hpText.ZIndex = 4

-- Rage xətti
local rageBack = box(body, "Rage", UDim2.fromOffset(0, 56), UDim2.new(1, 0, 0, 6), INK, 0.2, 3)
rageBack.ClipsDescendants = true
local rageFill = box(rageBack, "Fill", UDim2.new(), UDim2.fromScale(0, 1), Color3.new(1, 1, 1), 0, 3)
local rageGrad = Instance.new("UIGradient")
rageGrad.Color = ColorSequence.new(RGB(150, 60, 255), RAGE)
rageGrad.Parent = rageFill

-- kiçik droplar: ikon + faiz
local dropRow = box(body, "Rewards", UDim2.fromOffset(-2, 69), UDim2.new(1, 4, 0, 34), INK, 1)
local dropStrip = BossDropsUI.new(dropRow, true)

-- siyahı (düymə ilə açılır): zərər cədvəli, drop adları, hər qalibin aldığı
local details = box(body, "Details", UDim2.new(1, 0, 0, 111), UDim2.fromOffset(270, 0), RGB(16, 17, 32), 0.12, 8)
details.AnchorPoint = Vector2.new(1, 0)
details.AutomaticSize = Enum.AutomaticSize.Y
details.Visible = false
local pad = Instance.new("UIPadding")
pad.PaddingTop, pad.PaddingBottom, pad.PaddingLeft, pad.PaddingRight = UDim.new(0, 8), UDim.new(0, 8), UDim.new(0, 10), UDim.new(0, 10)
pad.Parent = details
local detailLbl = txt(details, "", UDim2.new(), UDim2.fromScale(1, 0), 14, Color3.new(1, 1, 1))
detailLbl.AutomaticSize = Enum.AutomaticSize.Y
detailLbl.RichText = true
detailLbl.LineHeight = 1.15
detailLbl.TextYAlignment = Enum.TextYAlignment.Top
infoBtn.Activated:Connect(function() details.Visible = not details.Visible end)

-- replika
local quoteLbl = label(gui, "", UDim2.new(0.8, 0, 0, 46), UDim2.new(0.1, 0, 0, 324), GREEN)
quoteLbl.Font = Enum.Font.GothamBlack
quoteLbl.TextTransparency = 1
local quoteStroke = quoteLbl:FindFirstChildOfClass("UIStroke") :: UIStroke
quoteStroke.Thickness = 3
quoteStroke.Transparency = 1
local quoteScale = Instance.new("UIScale"); quoteScale.Parent = quoteLbl

-- banner (qələbə / məğlubiyyət)
local banner = label(gui, "", UDim2.new(0.8, 0, 0, 80), UDim2.new(0.1, 0, 0.35, 0), GREEN)
banner.TextTransparency = 1
local bannerStroke = banner:FindFirstChildOfClass("UIStroke") :: UIStroke
bannerStroke.Thickness = 4
bannerStroke.Transparency = 1

---------------------------------------------------------------- vəziyyət
local anchor: BasePart? = nil
local shownHp, trailHp = 1, 1
local trailHoldUntil = 0
local lastHp = nil
local shakeT, shakeAmp = 0, 0
local quoteUntil, quoteStart, quoteRage = 0, 0, false

---------------------------------------------------------------- boss profilləri (Broly / Goku Black)
local PROFILES = {
	Broly = {
		name = C.Name, main = C.Colors.Green, rage = C.Colors.Rage,
		arena = "LegendaryArena", boss = "LegendaryBoss", state = "LegendaryState", dmg = "LegendaryDamage",
		drops = "legendary", shards = TraitConfig.Shards.legendary,
		defeat = "THE LEGENDARY SUPER SAIYAN IS DEFEATED!", escape = "TIME'S UP - HE WAS TOO STRONG...",
		rageQuotes = { Rage = true, Gogeta = true }, grad = { RGB(210, 255, 190), C.Colors.Green, RGB(40, 170, 70) },
	},
	Black = {
		name = BC.Name, main = RGB(190, 110, 255), rage = BC.Colors.Rage,
		arena = "BlackGokuArena", boss = "BlackGokuBoss", state = "BlackGokuState", dmg = "BlackGokuDamage",
		drops = "blackgoku", shards = BC.Reward.shards,
		defeat = "GOKU BLACK IS DEFEATED!", escape = "GOKU BLACK VANISHED THROUGH TIME...",
		rageQuotes = { Rage = true }, grad = { RGB(255, 225, 250), RGB(190, 110, 255), RGB(110, 30, 160) },
	},
}
-- Goku Black Phase 2 (Super Saiyan Rose): eyni anchor, ad və rənglər çəhrayı
PROFILES.Rose = table.clone(PROFILES.Black)
PROFILES.Rose.name = BC.Phase2 and BC.Phase2.name or "SUPER SAIYAN ROSE"
PROFILES.Rose.main = BC.Colors.Rose or RGB(255, 115, 190)
PROFILES.Rose.grad = { RGB(255, 235, 245), RGB(255, 140, 205), RGB(200, 50, 140) }
local prof = PROFILES.Broly

local function applyProfile(p)
	if prof == p then return end
	prof = p
	GREEN, RAGE = p.main, p.rage
	nameLbl.Text = p.name
	nameLbl.TextColor3 = p.grad[1]
	rageGrad.Color = ColorSequence.new(RGB(150, 60, 255), RAGE)
	anchor = nil
	lastHp = nil
end

local function findAnchor(): BasePart?
	local a = workspace:FindFirstChild(prof.arena)
	local b = a and a:FindFirstChild(prof.boss)
	local p = b and b:FindFirstChild("Anchor")
	return p and p:IsA("BasePart") and p or nil
end

local function clock(s: number): string
	s = math.max(0, math.floor(s))
	return ("%d:%02d"):format(s // 60, s % 60)
end

local function showQuote(text: string, kind: string?)
	quoteLbl.Text = "“" .. text .. "”"
	quoteRage = kind ~= nil and prof.rageQuotes[kind] == true
	quoteLbl.TextColor3 = quoteRage and RAGE or GREEN
	quoteStart = os.clock()
	quoteUntil = quoteStart + (quoteRage and 3.2 or 2.6)
	quoteScale.Scale = 1.6
	TweenService:Create(quoteScale, TweenInfo.new(0.35, Enum.EasingStyle.Back, Enum.EasingDirection.Out), { Scale = 1 }):Play()
end

local function showBanner(text: string, color: Color3)
	banner.Text = text
	banner.TextColor3 = color
	banner.TextTransparency = 0
	bannerStroke.Transparency = 0
	local sc = banner:FindFirstChildOfClass("UIScale") or Instance.new("UIScale")
	sc.Parent = banner
	sc.Scale = 0.3
	TweenService:Create(sc, TweenInfo.new(0.5, Enum.EasingStyle.Back, Enum.EasingDirection.Out), { Scale = 1 }):Play()
	task.delay(4, function()
		TweenService:Create(banner, TweenInfo.new(0.8), { TextTransparency = 1 }):Play()
		TweenService:Create(bannerStroke, TweenInfo.new(0.8), { Transparency = 1 }):Play()
	end)
end

local function onFX(p, kind: string, a, b)
	if player:GetAttribute(p.state) ~= "Fight" and (p == PROFILES.Black or (kind ~= "Defeat" and kind ~= "Escape")) then return end
	if kind == "Quote" then
		showQuote(tostring(a), b)
	elseif kind == "Rage" then
		shakeT, shakeAmp = os.clock(), 10
	elseif kind == "Defeat" then
		showBanner(p.defeat, p.main)
	elseif kind == "Escape" then
		showBanner(p.escape, p.rage)
	end
end
FX.OnClientEvent:Connect(function(kind: string, a, b)
	onFX(PROFILES.Broly, kind, a, b)
end)
FX2.OnClientEvent:Connect(function(kind: string, a, b)
	if kind ~= "Skill" then onFX(PROFILES.Black, kind, a, b) end
end)

---------------------------------------------------------------- hər kadr
local lastBoardRaw, lastKills = nil, nil
local boardText, dropText = "", ""
local function esc(s: string): string
	return (s:gsub("&", "&amp;"):gsub("<", "&lt;"):gsub(">", "&gt;"))
end
local function updateBoardText(a: BasePart)
	local raw = a:GetAttribute("Board") or "[]"
	local kills = a:GetAttribute("Kills") or 0
	if raw == lastBoardRaw and kills == lastKills then return end
	lastBoardRaw, lastKills = raw, kills
	local ok, rows = pcall(HttpService.JSONDecode, HttpService, raw)
	if not ok or type(rows) ~= "table" then rows = {} end
	local lines = { ('<b>DAMAGE</b>   <font color="#A0A8C4">Kills %d</font>'):format(kills) }
	if #rows == 0 then
		table.insert(lines, '<font color="#9AA0B0">No hits yet - fight!</font>')
	end
	for i, r in ipairs(rows) do
		local color = r.n == player.DisplayName and "#FFE060" or "#FFFFFF"
		table.insert(lines, ('<font color="%s">%d. %s  %.1f%%</font>'):format(color, i, esc(tostring(r.n)), tonumber(r.p) or 0))
	end
	boardText = table.concat(lines, "\n")
end

-- serverdəki pay ilə eyni: öz zərərin / bütün oyunçuların zərəri (atributlar replikasiya olunur)
local nextDropAt, dropProf = 0, nil
local function updateDrops(t: number)
	if t < nextDropAt and dropProf == prof then return end
	nextDropAt, dropProf = t + 0.3, prof
	local my, total = tonumber(player:GetAttribute(prof.dmg)) or 0, 0
	for _, p in ipairs(Players:GetPlayers()) do total += tonumber(p:GetAttribute(prof.dmg)) or 0 end
	local share = (my > 0 and total > 0) and my / total or nil
	local rows = BossDrops.Event(prof.drops, share or 1)
	dropStrip.set(rows)
	if not details.Visible then return end
	local lines = { share and ('<b>DROPS</b>   <font color="#A0A8C4">%.1f%% damage share</font>'):format(share * 100)
		or '<b>DROPS</b>   <font color="#A0A8C4">best odds at 25%+ damage</font>' }
	for _, r in ipairs(rows) do
		table.insert(lines, ('<font color="#%s">%s</font>  %s'):format(r.color:Lerp(Color3.new(1, 1, 1), 0.35):ToHex(), esc(r.name) .. (r.count > 1 and " x" .. r.count or ""),
			r.chance > 0 and BossDrops.Percent(r.chance) or ("needs %d%% damage"):format(math.floor((r.needShare or 0) * 100 + 0.5))))
	end
	table.insert(lines, ('<font color="#A0A8C4">Always: Ki, %d Shards, Zenkai XP</font>'):format(prof.shards))
	dropText = table.concat(lines, "\n")
end

-- bu oyunçu hələ Phase 2 cutscene-inə baxır (başqası skip edib, boss artıq "Fight"-dadır): bar cutscene-in üstünə çıxmasın
local RageCut: any = nil
task.spawn(function()
	local mods = ReplicatedStorage:WaitForChild("Modules", 30)
	local m = mods and mods:WaitForChild("BrolyRageCutscene", 30)
	local ok, res = pcall(function() return m and require(m) end)
	if ok then RageCut = res end
end)
local function watchingCutscene(): boolean
	if prof == PROFILES.Broly then return RageCut ~= nil and RageCut.Playing == true end
	return player:GetAttribute("CutsceneWalk") == 0
end

local dmgPending, nextDmgAt = 0, 0
CombatFx.watchHurt(function()
	return player:GetAttribute("LegendaryState") == "Fight" or player:GetAttribute("BlackGokuState") == "Fight"
end)

RunService.RenderStepped:Connect(function(dt)
	local want = PROFILES.Broly
	if player:GetAttribute("BlackGokuState") == "Fight" then
		local ba = workspace:FindFirstChild("BlackGokuArena")
		local bb = ba and ba:FindFirstChild("BlackGokuBoss")
		local an = bb and bb:FindFirstChild("Anchor")
		want = (an and an:GetAttribute("Stage") == 2) and PROFILES.Rose or PROFILES.Black
	end
	applyProfile(want)
	local fighting = player:GetAttribute(prof.state) == "Fight"
	if not anchor or not anchor.Parent then
		anchor = findAnchor()
		lastHp = nil
	end
	gui.Enabled = (fighting and anchor ~= nil) or banner.TextTransparency < 1
	-- Goku Black Super Saiyan Rose cutscene-i (Phase = "Transform") gedəndə boss barı gizlənir, bitəndə geri gəlir
	local inCutscene = anchor ~= nil and (anchor:GetAttribute("Phase") == "Transform" or watchingCutscene()
		or anchor:GetAttribute("ClashTarget") == player.UserId) -- boğma səhnəsi: replika və "BREAK FREE" bar-la üst-üstə düşməsin
	root.Visible = fighting and anchor ~= nil and not inCutscene
	if not root.Visible or not anchor then
		quoteLbl.TextTransparency = 1 -- yarımçıq replika cutscene boyu ekranda donub qalmasın
		quoteStroke.Transparency = 1
		return
	end

	local now = workspace:GetServerTimeNow()
	local t = os.clock()
	local maxHp = anchor:GetAttribute("MaxHP") or 1
	local hp = anchor:GetAttribute("HP") or maxHp
	local frac = math.clamp(hp / maxHp, 0, 1)
	local rage = (anchor:GetAttribute("Rage") or 0) / 100
	local rageUntil = anchor:GetAttribute("RageUntil") or 0
	local raging = now < rageUntil

	-- zərbə: trail gecikir, ağ parıltı, böyük zərbədə titrəmə
	if lastHp and hp < lastHp then
		local chunk = (lastHp - hp) / maxHp
		dmgPending += lastHp - hp
		CombatFx.bossHit(0.35 + chunk * 60)
		trailHoldUntil = t + 0.5
		hitFlash.BackgroundTransparency = math.max(0.55, 1 - chunk * 40)
		if chunk > 0.004 then
			shakeT, shakeAmp = t, math.min(6, 2 + chunk * 400)
		end
	end
	lastHp = hp
	-- floating damage numbers over the boss, batched so they stay readable
	if dmgPending > 0 and t >= nextDmgAt then
		nextDmgAt = t + 0.22
		local share = dmgPending / maxHp
		local big = share >= 0.008
		local pos = anchor.Position + Vector3.new(math.random(-50, 50) / 10, (anchor:GetAttribute("Size") or 1) * 9 + math.random(0, 40) / 10, math.random(-50, 50) / 10)
		local col = big and RGB(255, 210, 60) or RGB(255, 255, 255)
		if raging then col = RGB(255, 120, 120) end
		CombatFx.damageNumber(pos, (big and "-" or "") .. fmt(dmgPending) .. (big and "!" or ""), col, big)
		dmgPending = 0
	end
	shownHp += (frac - shownHp) * math.min(1, dt * 14)
	if t > trailHoldUntil then
		trailHp += (shownHp - trailHp) * math.min(1, dt * 4)
	end
	if trailHp < shownHp then trailHp = shownHp end
	fill.Size = UDim2.fromScale(shownHp, 1)
	trail.Size = UDim2.fromScale(trailHp, 1)
	hitFlash.BackgroundTransparency = math.min(1, hitFlash.BackgroundTransparency + dt * 3)
	shine.Position = UDim2.fromScale(((t * 0.45) % 1.4) - 0.2, 0)

	-- rəng: bossun öz rəngi, 35%-dən aşağı qırmızıya keçir; rage-də tünd qırmızı nəbz
	local hpColor
	if raging then
		local p = 0.5 + 0.5 * math.sin(t * 10)
		hpColor = RGB(150, 20, 30):Lerp(RAGE, p)
	else
		hpColor = GREEN:Lerp(RGB(255, 60, 50), math.clamp((0.35 - frac) / 0.2, 0, 1))
	end
	fillGrad.Color = ColorSequence.new(hpColor:Lerp(Color3.new(1, 1, 1), 0.25), hpColor:Lerp(Color3.new(0, 0, 0), 0.25))
	hpStroke.Color = raging and RAGE or GREEN
	-- son zərbələr qırmızı görünür; bar özü qırmızı olanda iz açıq rəngdədir
	trail.BackgroundColor3 = (raging or frac < 0.35) and RGB(255, 240, 190) or RGB(255, 60, 50)
	hpPct.Text = ("%.1f%%"):format(frac * 100)
	hpText.Text = raging and ("IMMUNE  %.1fs"):format(rageUntil - now) or ("%s / %s"):format(fmt(math.floor(hp)), fmt(maxHp))
	nameLbl.TextColor3 = raging and RAGE:Lerp(Color3.new(1, 1, 1), 0.3 + 0.25 * math.sin(t * 10)) or prof.grad[1]

	-- rage bar
	rageFill.Size = UDim2.fromScale(math.clamp(rage, 0, 1), 1)
	rageBack.BackgroundColor3 = (rage > 0.85 or raging) and INK:Lerp(RAGE, 0.35 + 0.35 * math.sin(t * 14)) or INK
	rageGrad.Offset = Vector2.new(raging and math.sin(t * 6) * 0.3 or 0, 0)

	-- taymer + zərər
	local endsAt = anchor:GetAttribute("EndsAt") or now
	local left = endsAt - now
	if anchor:GetAttribute("TimePaused") == true then -- Goku Black Phase 1 sonu: taymer donub
		left = tonumber(anchor:GetAttribute("TimeLeft")) or 0
	end
	timerLbl.Text = anchor:GetAttribute("EndsAt") and clock(left) or "--:--"
	timerLbl.TextColor3 = left < 30 and RAGE or RGB(255, 222, 110)
	local my = player:GetAttribute(prof.dmg) or 0
	updateBoardText(anchor)
	updateDrops(t)
	if details.Visible then
		detailLbl.Text = ('Your damage  <font color="#FFDE6E">%s</font>\n\n%s\n\n%s'):format(fmt(my), boardText, dropText)
	end

	-- titrəmə
	local k = math.max(0, 1 - (t - shakeT) / 0.5)
	local amp = shakeAmp * k * k
	root.Position = UDim2.new(0.5, math.noise(t * 40, 1) * amp * 2, 0, 118 + math.noise(t * 40, 2) * amp * 2)
	root.Rotation = math.noise(t * 30, 3) * amp * 0.3

	-- replika: titrəyir, sonra sönür
	if t < quoteUntil then
		local fade = math.clamp((quoteUntil - t) / 0.5, 0, 1)
		quoteLbl.TextTransparency = 1 - fade
		quoteStroke.Transparency = 1 - fade
		local j = quoteRage and 4 or 1.5
		quoteLbl.Position = UDim2.new(0.1, math.noise(t * 35, 7) * j * 2, 0, 324 + math.noise(t * 35, 8) * j * 2)
		quoteLbl.Rotation = quoteRage and math.noise(t * 25, 9) * 3 or 0
	else
		quoteLbl.TextTransparency = 1
		quoteStroke.Transparency = 1
	end
end)
