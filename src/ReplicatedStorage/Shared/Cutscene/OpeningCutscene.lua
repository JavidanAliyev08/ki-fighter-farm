-- Opening cutscene rejissoru: planları ardıcıl oynadır, altyazı / səs / FX / aktyorları idarə edir.
-- OpeningCutscene.play({ gui = ScreenGui?, loading = bool, onProgress = fn? })  -> bitənə qədər gözləyir.
--   loading = true: giriş yükləmə ekranı (oyun tam yüklənənə qədər loqoda qalır).
local Players = game:GetService("Players")
local StarterGui = game:GetService("StarterGui")
local ContentProvider = game:GetService("ContentProvider")
local ContextActionService = game:GetService("ContextActionService")
local UserInputService = game:GetService("UserInputService")
local TweenService = game:GetService("TweenService")

local Shared = script.Parent.Parent
local Config = require(Shared:WaitForChild("OpeningCutsceneConfig"))
local CutsceneCamera = require(script.Parent:WaitForChild("CutsceneCamera"))
local CutsceneActors = require(script.Parent:WaitForChild("CutsceneActors"))
local CutsceneFx = require(script.Parent:WaitForChild("CutsceneFx"))
local CutsceneAudio = require(script.Parent:WaitForChild("CutsceneAudio"))
local Subtitles = require(script.Parent:WaitForChild("CutsceneSubtitles"))

local OpeningCutscene = {}
OpeningCutscene.Playing = false

local RGB = Color3.fromRGB
local BLOCK_ACTION = "KFF_OpeningBlock"

local function new(cls: string, props: { [string]: any }, parent: Instance?): any
	local o = Instance.new(cls)
	for k, v in props do (o :: any)[k] = v end
	o.Parent = parent
	return o
end

local function tw(obj: Instance, props: { [string]: any }, dur: number, style: Enum.EasingStyle?)
	local t = TweenService:Create(obj, TweenInfo.new(dur, style or Enum.EasingStyle.Quad, Enum.EasingDirection.Out), props)
	t:Play()
	return t
end

-- mobil / zəif qrafika -> az partikl
local function qualityScale(): number
	local touch = false
	pcall(function()
		touch = tostring(UserInputService.PreferredInput):find("Touch") ~= nil
	end)
	if not touch then touch = UserInputService.TouchEnabled and not UserInputService.KeyboardEnabled end
	local lowGfx = false
	pcall(function()
		local lvl = UserSettings():GetService("UserGameSettings").SavedQualityLevel.Value
		lowGfx = lvl > 0 and lvl <= 3
	end)
	return (touch or lowGfx) and Config.LowQualityScale or 1
end

------------------------------------------------------------------ GUI
local function buildGui(gui: ScreenGui)
	local ui = {}
	local barH = 0.1
	ui.barTop = new("Frame", { Size = UDim2.new(1, 0, barH, 0), BackgroundColor3 = Color3.new(), BorderSizePixel = 0, ZIndex = 20 }, gui)
	ui.barBot = new("Frame", { AnchorPoint = Vector2.new(0, 1), Position = UDim2.fromScale(0, 1), Size = UDim2.new(1, 0, barH, 0), BackgroundColor3 = Color3.new(), BorderSizePixel = 0, ZIndex = 20 }, gui)
	ui.fade = new("Frame", { Name = "Fade", Size = UDim2.fromScale(1, 1), BackgroundColor3 = Color3.new(), BorderSizePixel = 0, ZIndex = 50 }, gui)

	-- yükləmə zolağı
	ui.load = new("Frame", { AnchorPoint = Vector2.new(0, 0.5), Position = UDim2.new(0, 28, 1 - barH / 2, 0), Size = UDim2.new(0.3, 0, 0, 30), BackgroundTransparency = 1, ZIndex = 60 }, gui)
	ui.loadLbl = new("TextLabel", { Size = UDim2.new(1, 0, 0, 16), BackgroundTransparency = 1, Font = Enum.Font.GothamBold, Text = "LOADING  0%", TextColor3 = RGB(235, 235, 245), TextSize = 14, TextXAlignment = Enum.TextXAlignment.Left, ZIndex = 61 }, ui.load)
	local track = new("Frame", { Position = UDim2.new(0, 0, 0, 22), Size = UDim2.new(1, 0, 0, 5), BackgroundColor3 = Color3.new(1, 1, 1), BackgroundTransparency = 0.82, BorderSizePixel = 0, ZIndex = 61 }, ui.load)
	new("UICorner", { CornerRadius = UDim.new(1, 0) }, track)
	ui.fill = new("Frame", { Size = UDim2.fromScale(0, 1), BackgroundColor3 = Color3.new(1, 1, 1), BorderSizePixel = 0, ZIndex = 62 }, track)
	new("UICorner", { CornerRadius = UDim.new(1, 0) }, ui.fill)
	new("UIGradient", { Color = ColorSequence.new(RGB(255, 200, 70), RGB(255, 110, 40)) }, ui.fill)

	-- SKIP
	ui.skip = new("TextButton", {
		AnchorPoint = Vector2.new(1, 0.5), Position = UDim2.new(1, -28, 1 - barH / 2, 0), Size = UDim2.new(0, 132, 0, 38),
		BackgroundColor3 = RGB(20, 20, 28), BackgroundTransparency = 0.25, AutoButtonColor = false, Font = Enum.Font.GothamBlack,
		Text = "SKIP  >>", TextColor3 = Color3.new(1, 1, 1), TextSize = 17, ZIndex = 61, Visible = false,
	}, gui)
	new("UICorner", { CornerRadius = UDim.new(0, 8) }, ui.skip)
	new("UIStroke", { Color = Color3.new(1, 1, 1), Transparency = 0.5, Thickness = 1.5, ApplyStrokeMode = Enum.ApplyStrokeMode.Border }, ui.skip)

	-- loqo ekranı
	ui.title = new("Frame", { Size = UDim2.fromScale(1, 1), BackgroundColor3 = Color3.new(1, 1, 1), BackgroundTransparency = 1, BorderSizePixel = 0, ZIndex = 44, Visible = false }, gui)
	new("UIGradient", { Color = ColorSequence.new({ ColorSequenceKeypoint.new(0, RGB(40, 25, 10)), ColorSequenceKeypoint.new(0.55, RGB(10, 8, 14)), ColorSequenceKeypoint.new(1, RGB(5, 5, 8)) }), Rotation = 90 }, ui.title)
	ui.tTxt = new("TextLabel", { AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromScale(0.5, 0.44), Size = UDim2.fromScale(0.78, 0.2), BackgroundTransparency = 1, Font = Enum.Font.FredokaOne, Text = Config.Title, TextScaled = true, TextColor3 = Color3.new(1, 1, 1), TextTransparency = 1, ZIndex = 46 }, ui.title)
	ui.tGrad = new("UIGradient", { Color = ColorSequence.new({ ColorSequenceKeypoint.new(0, RGB(255, 240, 120)), ColorSequenceKeypoint.new(0.5, RGB(255, 170, 40)), ColorSequenceKeypoint.new(1, RGB(255, 90, 30)) }), Rotation = 90 }, ui.tTxt)
	ui.tStroke = new("UIStroke", { Thickness = 4, Color = RGB(60, 20, 0), Transparency = 1 }, ui.tTxt)
	ui.tScale = new("UIScale", { Scale = 1.25 }, ui.tTxt)
	ui.tSub = new("TextLabel", { AnchorPoint = Vector2.new(0.5, 0), Position = UDim2.fromScale(0.5, 0.58), Size = UDim2.fromScale(0.6, 0.05), BackgroundTransparency = 1, Font = Enum.Font.GothamBold, Text = Config.Subtitle, TextScaled = true, TextColor3 = RGB(220, 215, 230), TextTransparency = 1, ZIndex = 46 }, ui.title)
	return ui
end

local function showLogo(ui)
	if ui.logoShown then return end
	ui.logoShown = true
	ui.title.Visible = true
	tw(ui.title, { BackgroundTransparency = 0 }, 0.8)
	tw(ui.tTxt, { TextTransparency = 0 }, 1.1)
	tw(ui.tStroke, { Transparency = 0 }, 1.1)
	tw(ui.tScale, { Scale = 1 }, 1.6, Enum.EasingStyle.Back)
	task.delay(0.8, function() tw(ui.tSub, { TextTransparency = 0 }, 0.8) end)
	-- qızılı parıltı sürüşür
	task.spawn(function()
		local t = 0
		while ui.title.Parent do
			t += task.wait()
			ui.tGrad.Offset = Vector2.new(0, math.sin(t * 2) * 0.2)
		end
	end)
end

------------------------------------------------------------------ oyunçu HUD / idarəetmə
local function lockPlayer(gui: ScreenGui)
	local playerGui = Players.LocalPlayer:WaitForChild("PlayerGui")
	local hidden = {}
	local conns = {}
	local function hide(g: Instance)
		if not g:IsA("ScreenGui") or g == gui then return end
		if g.Enabled then
			g.Enabled = false
			hidden[g] = true
		end
		-- sonradan açılan GUI-lər (tutorial, popup) də cutscene bitənə qədər bağlı qalır
		table.insert(conns, g:GetPropertyChangedSignal("Enabled"):Connect(function()
			if g.Enabled then
				g.Enabled = false
				hidden[g] = true
			end
		end))
	end
	for _, g in playerGui:GetChildren() do hide(g) end
	local conn = playerGui.ChildAdded:Connect(hide)
	pcall(StarterGui.SetCoreGuiEnabled, StarterGui, Enum.CoreGuiType.All, false)
	ContextActionService:BindActionAtPriority(BLOCK_ACTION, function()
		return Enum.ContextActionResult.Sink
	end, false, 3000, Enum.KeyCode.W, Enum.KeyCode.A, Enum.KeyCode.S, Enum.KeyCode.D, Enum.KeyCode.Space,
		Enum.KeyCode.Up, Enum.KeyCode.Down, Enum.KeyCode.Left, Enum.KeyCode.Right, Enum.KeyCode.Thumbstick1, Enum.KeyCode.ButtonA)
	return function()
		conn:Disconnect()
		for _, c in conns do c:Disconnect() end
		ContextActionService:UnbindAction(BLOCK_ACTION)
		for g in hidden do
			if g.Parent then g.Enabled = true end
		end
		pcall(StarterGui.SetCoreGuiEnabled, StarterGui, Enum.CoreGuiType.All, true)
	end
end

------------------------------------------------------------------ əsas
function OpeningCutscene.play(opts: { gui: ScreenGui?, loading: boolean?, startShot: number? }?)
	opts = opts or {}
	if OpeningCutscene.Playing then return end
	OpeningCutscene.Playing = true
	local player = Players.LocalPlayer
	local playerGui = player:WaitForChild("PlayerGui")
	local gui = opts.gui or new("ScreenGui", { Name = "KFF_OpeningReplay", IgnoreGuiInset = true, ResetOnSpawn = false, DisplayOrder = 1000, ZIndexBehavior = Enum.ZIndexBehavior.Sibling }, playerGui)
	local ui = buildGui(gui)
	local unlock = lockPlayer(gui)

	local state = { skipped = false, ended = false }
	local camera, fx, audio, actors, subs

	-- skip / bitmə üçün kəsilə bilən gözləmə
	local function waitFor(sec: number)
		local t = 0
		while t < sec and not state.skipped do
			t += task.wait()
		end
	end

	-- yükləmə faizi: asset preload + oyunun yüklənməsi
	local progress, shown = 0, 0
	task.spawn(function()
		while not state.ended and ui.load.Parent do
			local dt = task.wait()
			local target = progress
			if opts.loading and not game:IsLoaded() then target = math.min(target, 0.9) end
			shown += (target - shown) * math.min(dt * 4, 1)
			ui.fill.Size = UDim2.fromScale(shown, 1)
			ui.loadLbl.Text = ("LOADING  %d%%"):format(math.floor(shown * 100 + 0.5))
		end
	end)

	ui.skip.MouseButton1Click:Connect(function()
		if state.skipped then return end
		state.skipped = true
		ui.skip.Visible = false
		if subs then subs:clear() end
		if audio then audio:stopAll(0.4) end
	end)
	task.delay(Config.SkipDelay, function()
		if not state.skipped and not state.ended then ui.skip.Visible = true end
	end)

	local function cleanup()
		if state.ended then return end
		state.ended = true
		if camera then camera:stop() end
		if fx then fx:destroy() end
		if actors then actors:restore() end
		if audio then audio:destroy() end
		if subs then subs:destroy() end
		unlock()
		gui:Destroy()
		OpeningCutscene.Playing = false
	end
	-- ehtiyat: skript ilişsə belə oyunçu qara ekranda qalmır
	task.delay(Config.Failsafe, function()
		if not state.ended then
			warn("[OpeningCutscene] məcburi bağlanma")
			cleanup()
		end
	end)

	local ok, err = pcall(function()
		-- 1) səhnəni gözlə
		local shotsFolder = workspace:WaitForChild("CutsceneShots", Config.ShotsWait)
		local set = workspace:WaitForChild("OpeningSet", 5)
		progress = 0.2
		if not shotsFolder or not set then
			warn("[OpeningCutscene] Workspace.CutsceneShots / OpeningSet tapılmadı - yalnız loqo")
			state.skipped = true
			return
		end
		local shots = CutsceneCamera.readShots(shotsFolder)

		-- 2) preload (ContentProvider)
		local assets = {}
		for _, a in CutsceneActors.assetList(Config.Animations) do table.insert(assets, a) end
		for _, a in CutsceneAudio.assetList(Config.Audio) do table.insert(assets, a) end
		table.insert(assets, "rbxasset://textures/particles/fire_main.dds")
		table.insert(assets, "rbxasset://textures/particles/smoke_main.dds")
		table.insert(assets, "rbxasset://textures/particles/sparkles_main.dds")
		local total, done = #assets, 0
		pcall(ContentProvider.PreloadAsync, ContentProvider, assets, function()
			done += 1
			progress = 0.2 + 0.6 * (done / math.max(total, 1))
		end)
		progress = 0.85

		-- 3) sistemlər
		actors = CutsceneActors.new(set)
		camera = CutsceneCamera.new()
		subs = Subtitles.new(gui, Config.Speakers)
		audio = CutsceneAudio.new(Config.Audio)
		fx = CutsceneFx.new({ actors = actors, camera = camera, gui = gui, quality = qualityScale(), onLogo = function() showLogo(ui) end })
		actors:loadAnimations(Config.Animations, Config.MarkerEvents, function(name, param)
			fx:trigger(name, param)
		end)
		camera:start()
		progress = 1

		-- giriş: qaradan açıl
		tw(ui.fade, { BackgroundTransparency = 1 }, 0.9)
		task.delay(1.2, function()
			if ui.load.Parent and (not opts.loading or game:IsLoaded()) then ui.load.Visible = false end
		end)

		-- 4) planlar (opts.startShot = test üçün N-ci plandan başla)
		for i, shot in shots do
			if state.skipped then break end
			if i < (opts.startShot or 1) then continue end
			local data = Config.Shots[shot.name] or {}
			camera:playShot(shot)
			-- animasiyalar
			if data.anims then
				for actor, clip in data.anims do actors:play(actor, clip) end
			end
			-- aktyor hərəkəti
			if data.moves then
				for actor, mv in data.moves do
					task.delay(mv.t or 0, function()
						if state.skipped then return end
						local target
						if mv.spot and Config.Spots[mv.spot] then
							target = actors:spotCFrame(actor, Config.Spots[mv.spot])
						elseif mv.y then
							local r = actors:root(actor)
							target = r and r.CFrame * CFrame.new(0, mv.y, 0)
						end
						if target then actors:move(actor, target, mv.dur or 1) end
					end)
				end
			end
			-- FX event-ləri (aktyorun klipi varsa event animasiya marker-indən gəlir)
			for _, ev in data.events or {} do
				local clip = ev.anim and data.anims and data.anims[ev.anim]
				if not (ev.anim and actors:hasClip(ev.anim, clip)) then
					task.delay(ev.t or 0, function()
						if not state.skipped then fx:trigger(ev.name, ev.arg) end
					end)
				end
			end
			-- səs
			for _, s in data.audio or {} do
				task.delay(s.t or 0, function()
					if state.skipped then return end
					if s.stop then audio:stop(s.key) else audio:play(s.key, s.loop) end
				end)
			end
			-- altyazı
			for _, sb in data.sub or {} do
				task.delay(sb.t or 0, function()
					if not state.skipped then subs:show(sb.who, sb.text, sb.dur or 2.5) end
				end)
			end
			waitFor(shot.duration + shot.hold)
		end
	end)
	if not ok then warn("[OpeningCutscene] " .. tostring(err)) end

	-- 5) final: loqo (skip-də də göstərilir), oyun yüklənənə qədər gözlə
	ui.skip.Visible = false
	if subs then subs:clear() end
	showLogo(ui)
	local t0 = os.clock()
	if opts.loading then
		ui.load.Visible = true
		while not game:IsLoaded() and os.clock() - t0 < 60 do task.wait(0.1) end
		task.wait(0.4)
		ui.load.Visible = false
	end
	while os.clock() - t0 < Config.TitleHold do task.wait(0.05) end
	if audio then audio:stopAll(0.8) end
	ui.fade.ZIndex = 70
	tw(ui.fade, { BackgroundTransparency = 0 }, 0.6).Completed:Wait()
	if camera then camera:stop() camera = nil end
	if fx then fx:destroy() fx = nil end
	-- oyuna qaradan açıl
	ui.title.Visible = false
	ui.barTop.Visible = false
	ui.barBot.Visible = false
	tw(ui.fade, { BackgroundTransparency = 1 }, 0.7).Completed:Wait()
	cleanup()
end

return OpeningCutscene
