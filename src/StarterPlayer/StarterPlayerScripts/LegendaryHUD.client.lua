-- LocalScript: StarterPlayer/StarterPlayerScripts/LegendaryHUD
-- Legendary Super Saiyan boss döyüşünün HUD-u (yalnız LegendaryState == "Fight" olanda):
--   * animasiyalı HP bar: sürətli doluluq + gecikən "zərər izi", zərbədə titrəmə/ağ parıltı, axan parıltı
--   * Rage bar: dolduqca pulsasiya; Rage rejimində "IMMUNE" + geri sayım, bar tükənir, HP bar qırmızı olur
--   * drop plitələri (Shared/BossDrops): hər əşyanın sənin zərər payına görə canlı faizi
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
root.Size = UDim2.new(0.5, 0, 0, 104)
root.BackgroundTransparency = 1
root.Parent = gui
local sizeC = Instance.new("UISizeConstraint"); sizeC.MaxSize = Vector2.new(680, 104); sizeC.MinSize = Vector2.new(340, 104); sizeC.Parent = root
local rootScale = Instance.new("UIScale"); rootScale.Parent = root

local nameLbl = label(root, "☠  " .. C.Name .. "  ☠", UDim2.new(1, 0, 0, 26), UDim2.new(), Color3.new(1, 1, 1))
local nameGrad = Instance.new("UIGradient")
nameGrad.Color = ColorSequence.new({ ColorSequenceKeypoint.new(0, RGB(210, 255, 190)), ColorSequenceKeypoint.new(0.5, GREEN), ColorSequenceKeypoint.new(1, RGB(40, 170, 70)) })
nameGrad.Parent = nameLbl

-- HP bar
local hpBack = Instance.new("Frame")
hpBack.Name = "HP"
hpBack.Position = UDim2.fromOffset(0, 30)
hpBack.Size = UDim2.new(1, 0, 0, 28)
hpBack.BackgroundColor3 = RGB(18, 20, 24)
hpBack.ClipsDescendants = true
hpBack.Parent = root
corner(hpBack, 8)
local hpStroke = stroke(hpBack, GREEN, 2.5)
local trail = Instance.new("Frame")
trail.Name = "Trail"
trail.Size = UDim2.fromScale(1, 1)
trail.BackgroundColor3 = RGB(255, 240, 160)
trail.BorderSizePixel = 0
trail.Parent = hpBack
corner(trail, 8)
local fill = Instance.new("Frame")
fill.Name = "Fill"
fill.Size = UDim2.fromScale(1, 1)
fill.BackgroundColor3 = Color3.new(1, 1, 1)
fill.BorderSizePixel = 0
fill.Parent = hpBack
corner(fill, 8)
local fillGrad = Instance.new("UIGradient")
fillGrad.Rotation = 90
fillGrad.Parent = fill
local shine = Instance.new("Frame")
shine.Name = "Shine"
shine.Size = UDim2.new(0.18, 0, 1, 0)
shine.BackgroundColor3 = Color3.new(1, 1, 1)
shine.BackgroundTransparency = 0.75
shine.BorderSizePixel = 0
shine.Parent = fill
local shineGrad = Instance.new("UIGradient")
shineGrad.Transparency = NumberSequence.new({ NumberSequenceKeypoint.new(0, 1), NumberSequenceKeypoint.new(0.5, 0), NumberSequenceKeypoint.new(1, 1) })
shineGrad.Parent = shine
local hitFlash = Instance.new("Frame")
hitFlash.Size = UDim2.fromScale(1, 1)
hitFlash.BackgroundColor3 = Color3.new(1, 1, 1)
hitFlash.BackgroundTransparency = 1
hitFlash.BorderSizePixel = 0
hitFlash.ZIndex = 3
hitFlash.Parent = hpBack
local hpText = label(hpBack, "", UDim2.new(1, -16, 1, -6), UDim2.fromOffset(8, 3), Color3.new(1, 1, 1), Enum.Font.GothamBold)
hpText.ZIndex = 4
local immuneLbl = label(hpBack, "IMMUNE", UDim2.new(1, 0, 1, -4), UDim2.fromOffset(0, 2), RGB(255, 230, 230))
immuneLbl.ZIndex = 5
immuneLbl.Visible = false

-- Rage bar
local rageBack = Instance.new("Frame")
rageBack.Name = "Rage"
rageBack.Position = UDim2.new(0, 64, 0, 64)
rageBack.Size = UDim2.new(1, -64, 0, 14)
rageBack.BackgroundColor3 = RGB(24, 14, 18)
rageBack.ClipsDescendants = true
rageBack.Parent = root
corner(rageBack, 7)
local rageStroke = stroke(rageBack, RGB(160, 60, 200), 2)
local rageFill = Instance.new("Frame")
rageFill.Size = UDim2.fromScale(0, 1)
rageFill.BackgroundColor3 = Color3.new(1, 1, 1)
rageFill.BorderSizePixel = 0
rageFill.Parent = rageBack
corner(rageFill, 7)
local rageGrad = Instance.new("UIGradient")
rageGrad.Color = ColorSequence.new(RGB(150, 60, 255), RAGE)
rageGrad.Parent = rageFill
local rageLbl = label(root, "RAGE", UDim2.fromOffset(58, 16), UDim2.fromOffset(0, 63), RGB(220, 120, 255))

-- alt sətir: taymer + sənin zərərin
local timerLbl = label(root, "", UDim2.new(0.35, 0, 0, 18), UDim2.fromOffset(0, 84), Color3.new(1, 1, 1), Enum.Font.GothamBold)
timerLbl.TextXAlignment = Enum.TextXAlignment.Left
local dmgLbl = label(root, "", UDim2.new(0.65, 0, 0, 18), UDim2.new(0.35, 0, 0, 84), RGB(255, 230, 120), Enum.Font.GothamBold)
dmgLbl.TextXAlignment = Enum.TextXAlignment.Right

-- Drop plitələri: boss bar-ının altında, faizlər zərər payına görə canlı dəyişir
local dropHead = label(root, "", UDim2.new(0.5, 0, 0, 15), UDim2.fromOffset(0, 107), RGB(255, 225, 120), Enum.Font.GothamBlack)
dropHead.TextXAlignment = Enum.TextXAlignment.Left
local dropSure = label(root, "", UDim2.new(0.5, 0, 0, 15), UDim2.new(0.5, 0, 0, 107), RGB(150, 255, 170), Enum.Font.GothamBold)
dropSure.TextXAlignment = Enum.TextXAlignment.Right
local dropRow = Instance.new("Frame")
dropRow.Name = "Drops"
dropRow.BackgroundTransparency = 1
dropRow.Position = UDim2.fromOffset(0, 127)
dropRow.Size = UDim2.new(1, 0, 0, 70)
dropRow.Parent = root
local dropStrip = BossDropsUI.new(dropRow)

-- Damage cədvəli: drop-ların altında, hər oyunçunun zərər faizi (sənin sətrin sarı)
local boardLbl = Instance.new("TextLabel")
boardLbl.Name = "Board"
boardLbl.BackgroundTransparency = 1
boardLbl.Position = UDim2.new(0, 0, 0, 204)
boardLbl.Size = UDim2.new(1, 0, 0, 130)
boardLbl.Font = Enum.Font.GothamBold
boardLbl.TextSize = 15
boardLbl.RichText = true
boardLbl.TextXAlignment = Enum.TextXAlignment.Left
boardLbl.TextYAlignment = Enum.TextYAlignment.Top
boardLbl.TextColor3 = Color3.new(1, 1, 1)
boardLbl.Text = ""
local boardStroke = Instance.new("UIStroke")
boardStroke.Thickness = 1.5
boardStroke.Color = RGB(5, 10, 5)
boardStroke.Parent = boardLbl
boardLbl.Parent = root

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
		name = C.Name, main = C.Colors.Green, rage = C.Colors.Rage, rageWord = "RAGE", immune = "RAGE MODE  —  IMMUNE",
		arena = "LegendaryArena", boss = "LegendaryBoss", state = "LegendaryState", dmg = "LegendaryDamage",
		drops = "legendary", shards = TraitConfig.Shards.legendary,
		defeat = "THE LEGENDARY SUPER SAIYAN IS DEFEATED!", escape = "TIME'S UP - HE WAS TOO STRONG...",
		rageQuotes = { Rage = true, Gogeta = true }, grad = { RGB(210, 255, 190), C.Colors.Green, RGB(40, 170, 70) },
	},
	Black = {
		name = BC.Name, main = RGB(190, 110, 255), rage = BC.Colors.Rage, rageWord = "WRATH", immune = "DIVINE WRATH  —  IMMUNE",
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
	nameLbl.Text = "☠  " .. p.name .. "  ☠"
	nameGrad.Color = ColorSequence.new({ ColorSequenceKeypoint.new(0, p.grad[1]), ColorSequenceKeypoint.new(0.5, p.grad[2]), ColorSequenceKeypoint.new(1, p.grad[3]) })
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
	local lines = { ('<b>⚔ DAMAGE</b>   <font color="#9AA0B0">Kills: %d</font>'):format(kills) }
	if #rows == 0 then
		table.insert(lines, '<font color="#9AA0B0">No hits yet - fight!</font>')
	end
	for i, r in ipairs(rows) do
		local color = r.n == player.DisplayName and "#FFE060" or "#FFFFFF"
		table.insert(lines, ('<font color="%s">%d. %s  —  %.1f%%</font>'):format(color, i, esc(tostring(r.n)), tonumber(r.p) or 0))
	end
	boardLbl.Text = table.concat(lines, "\n")
end

-- serverdəki pay ilə eyni: öz zərərin / bütün oyunçuların zərəri (atributlar replikasiya olunur)
local nextDropAt, dropProf = 0, nil
local function updateDrops(t: number)
	if t < nextDropAt and dropProf == prof then return end
	nextDropAt, dropProf = t + 0.3, prof
	local my, total = tonumber(player:GetAttribute(prof.dmg)) or 0, 0
	for _, p in ipairs(Players:GetPlayers()) do total += tonumber(p:GetAttribute(prof.dmg)) or 0 end
	if my > 0 and total > 0 then
		local share = my / total
		dropHead.Text = ("🎁 YOUR DROPS  •  %.1f%% of damage"):format(share * 100)
		dropStrip.set(BossDrops.Event(prof.drops, share))
	else
		dropHead.Text = "🎁 MAX DROPS  •  deal 25%+ of damage"
		dropStrip.set(BossDrops.Event(prof.drops, 1))
	end
	dropSure.Text = ("100%%:  💰 Ki  •  🔮 %d  •  ⚡ Zenkai XP"):format(prof.shards)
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
		trailHoldUntil = t + 0.45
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

	-- rəng: HP-yə görə yaşıl -> sarı -> qırmızı; rage-də tünd qırmızı nəbz
	local hpColor
	if raging then
		local p = 0.5 + 0.5 * math.sin(t * 10)
		hpColor = RGB(150, 20, 30):Lerp(RAGE, p)
	elseif frac > 0.5 then
		hpColor = RGB(255, 220, 60):Lerp(GREEN, (frac - 0.5) * 2)
	else
		hpColor = RGB(255, 60, 50):Lerp(RGB(255, 220, 60), frac * 2)
	end
	fillGrad.Color = ColorSequence.new(hpColor:Lerp(Color3.new(1, 1, 1), 0.25), hpColor:Lerp(Color3.new(0, 0, 0), 0.25))
	hpStroke.Color = raging and RAGE or GREEN
	hpText.Text = ("%s / %s   •   %.1f%%"):format(fmt(math.floor(hp)), fmt(maxHp), frac * 100)
	immuneLbl.Visible = raging
	if raging then
		immuneLbl.Text = ("%s  %.1fs"):format(prof.immune, rageUntil - now)
		immuneLbl.TextTransparency = 0.15 + 0.35 * (0.5 + 0.5 * math.sin(t * 12))
		hpText.TextTransparency = 1
	else
		hpText.TextTransparency = 0
	end

	-- rage bar
	rageFill.Size = UDim2.fromScale(math.clamp(rage, 0, 1), 1)
	local full = rage > 0.85 or raging
	rageStroke.Color = full and RAGE:Lerp(Color3.new(1, 1, 1), 0.5 + 0.5 * math.sin(t * 14)) or RGB(160, 60, 200)
	rageStroke.Thickness = full and 3 or 2
	rageLbl.TextColor3 = raging and RAGE or RGB(220, 120, 255)
	rageLbl.Text = raging and (prof.rageWord .. "!") or prof.rageWord
	rageGrad.Offset = Vector2.new(raging and math.sin(t * 6) * 0.3 or 0, 0)

	-- taymer + zərər
	local endsAt = anchor:GetAttribute("EndsAt") or now
	local left = endsAt - now
	if anchor:GetAttribute("TimePaused") == true then -- Goku Black Phase 1 sonu: taymer donub
		left = tonumber(anchor:GetAttribute("TimeLeft")) or 0
	end
	timerLbl.Text = anchor:GetAttribute("EndsAt") and ("⏱ " .. clock(left)) or "⏱ waiting for challengers"
	timerLbl.TextColor3 = left < 30 and RAGE or Color3.new(1, 1, 1)
	local my = player:GetAttribute(prof.dmg) or 0
	dmgLbl.Text = ("Your damage: %s  (%.1f%%)"):format(fmt(my), my / maxHp * 100)
	updateBoardText(anchor)
	updateDrops(t)

	-- titrəmə
	local k = math.max(0, 1 - (t - shakeT) / 0.5)
	local amp = shakeAmp * k * k
	root.Position = UDim2.new(0.5, math.noise(t * 40, 1) * amp * 2, 0, 118 + math.noise(t * 40, 2) * amp * 2)
	root.Rotation = math.noise(t * 30, 3) * amp * 0.3
	rootScale.Scale = 1 + (raging and 0.03 * math.sin(t * 8) or 0)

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
