-- ModuleScript: ReplicatedStorage/Shared/GameAudio (client only)
-- The game's sound engine: AudioPlayer -> (AudioEmitter -> AudioListener) -> AudioFader (Music / SFX) -> AudioDeviceOutput.
-- Sounds and songs are listed in Shared/AudioLibrary. Settings keys: "Music", "SFX" (VisualSettings).
--   A.sfx(name, { pos = Vector3?, vol = 1, pitch = 1, at = 0, dur = s?, world = bool? })   world = muted during cutscenes
--   A.music(slot, key | "silence" | nil, { fade, keep, start, sync })   one song at a time: the highest slot in PRIORITY wins
--        sync = os.clock() moment at which the song's hook must sound
--   A.setMusicVolume(mult, dur)   volume of the current song (1 = normal)
--   A.menuSong()                  one opening song for the first minute
--   local s = A.scene(owner)      a cutscene: mutes the world music
--        s:music(key, o)  s:quiet(fade)  s:sfx(name, o)  s:loop(name, { vol, fade, pitch, key })  s:fade(key, vol, dur)
--        s:bind(instance) = finish when it is destroyed   s:finish(keepMusicSeconds?)
--   A.adopt(sound, "Music" | "SFX")   an old Sound object follows the settings too
local ContentProvider = game:GetService("ContentProvider")
local SoundService = game:GetService("SoundService")
local TweenService = game:GetService("TweenService")
local Lib = require(script.Parent:WaitForChild("AudioLibrary"))
local VisualSettings = require(script.Parent:WaitForChild("VisualSettings"))

local A = {}
A.Lib = Lib

local PRIORITY = { farm = 1, area = 2, window = 3, menu = 5, zone = 10, event = 20, mode = 30, boss = 40, spectate = 50, cutscene = 60, test = 70 }
local MAX_VOICES = 3
local GROUP = "KFF"

---------------------------------------------------------------- buses
local folder = Instance.new("Folder")
folder.Name = "KFF_Audio"
folder.Parent = SoundService
local function wire(from: Instance, to: Instance)
	local w = Instance.new("Wire")
	w.SourceInstance = from
	w.TargetInstance = to
	w.Parent = to
end
local output = Instance.new("AudioDeviceOutput")
output.Parent = folder
local function bus(name: string)
	local f = Instance.new("AudioFader")
	f.Name = name
	f.Volume = VisualSettings.Get(name) and 1 or 0
	f.Parent = folder
	wire(f, output)
	local g = Instance.new("SoundGroup")
	g.Name = "KFF_" .. name
	g.Volume = f.Volume
	g.Parent = SoundService
	return { fader = f, group = g }
end
local BUS = { Music = bus("Music"), SFX = bus("SFX") }
VisualSettings.Changed:Connect(function(key)
	local b = BUS[key]
	if not b then return end
	local v = VisualSettings.Get(key) and 1 or 0
	TweenService:Create(b.fader, TweenInfo.new(0.3), { Volume = v }):Play()
	b.group.Volume = v
end)

local listener = Instance.new("AudioListener")
listener.AudioInteractionGroup = GROUP
listener.Parent = workspace.CurrentCamera
wire(listener, BUS.SFX.fader)
workspace:GetPropertyChangedSignal("CurrentCamera"):Connect(function()
	if workspace.CurrentCamera then listener.Parent = workspace.CurrentCamera end
end)

local anchor = Instance.new("Part") -- holds the attachments of the 3D voices
anchor.Name = "KFF_AudioAnchor"
anchor.Anchored, anchor.CanCollide, anchor.CanQuery, anchor.CanTouch = true, false, false, false
anchor.Transparency, anchor.Size, anchor.CFrame = 1, Vector3.one, CFrame.identity
anchor.Parent = workspace

-- wire an AudioPlayer to one of these: "Music" | "SFX"
function A.fader(name: string): AudioFader
	return BUS[name].fader
end

function A.adopt(s: Sound, name: string)
	s.SoundGroup = BUS[name].group
end

---------------------------------------------------------------- effects
local voices: { [string]: { any } } = {} -- [name .. 2d/3d] = voices
local lastPlay: { [string]: number } = {}
local sceneOn = 0

local function newVoice(name: string, def, spatial: boolean)
	local p = Instance.new("AudioPlayer")
	p.Name = name
	local v = { player = p, token = 0 }
	if spatial then
		local at = Instance.new("Attachment")
		at.Parent = anchor
		local e = Instance.new("AudioEmitter")
		e.AudioInteractionGroup = GROUP
		local range = def.range or 80
		e:SetDistanceAttenuation({ [0] = 1, [range * 0.12] = 1, [range * 0.4] = 0.4, [range] = 0 })
		e.Parent = at
		wire(p, e)
		p.Parent = at
		v.at = at
	else
		p.Parent = folder
		wire(p, BUS.SFX.fader)
	end
	return v
end

function A.sfx(name: string, o: any?)
	local def = Lib.Sfx[name]
	o = o or {}
	if not def or not VisualSettings.Get("SFX") then return end
	if o.world and sceneOn > 0 then return end
	local spatial = o.pos ~= nil
	if spatial then
		local cam = workspace.CurrentCamera
		if not cam or (cam.CFrame.Position - o.pos).Magnitude > (def.range or 80) then return end
	end
	local now = os.clock()
	if now - (lastPlay[name] or -9) < (def.gap or 0.05) then return end
	lastPlay[name] = now

	local pool = name .. (spatial and "3" or "2")
	local list = voices[pool]
	if not list then
		list = {}
		voices[pool] = list
	end
	local v
	for _, c in ipairs(list) do
		if not c.player.IsPlaying then v = c break end
	end
	if not v then
		if #list < (def.max or MAX_VOICES) then
			v = newVoice(name, def, spatial)
		else
			v = table.remove(list, 1) -- the oldest one starts again
		end
	else
		table.remove(list, table.find(list, v) :: number)
	end
	table.insert(list, v)

	v.token += 1
	local token, p = v.token, v.player
	local id = Lib.Asset(def.ids[math.random(#def.ids)])
	if p.Asset ~= id then p.Asset = id end
	if spatial then v.at.WorldPosition = o.pos end
	local sp = def.speed
	p.PlaybackSpeed = (sp and sp[1] + math.random() * (sp[2] - sp[1]) or 1) * (o.pitch or 1)
	p.Volume = def.vol * (o.vol or 1)
	p.TimePosition = o.at or 0
	p:Play()
	local dur = o.dur or def.dur
	if dur then
		task.delay(dur, function()
			if v.token ~= token then return end
			TweenService:Create(p, TweenInfo.new(0.25), { Volume = 0 }):Play()
			task.delay(0.27, function()
				if v.token == token then p:Stop() end
			end)
		end)
	end
end

---------------------------------------------------------------- music
local slots: { [string]: any } = {}
local current: any = nil -- { key, player, vol, mult }
local position: { [string]: number } = {} -- farm songs go on where they stopped

local function fadeOut(m, dur: number)
	m.dead = true
	local p = m.player
	local def = Lib.Music[m.key]
	if p.IsReady and def and (def.next or def.resume) then position[m.key] = p.TimePosition end
	TweenService:Create(p, TweenInfo.new(dur), { Volume = 0 }):Play()
	task.delay(dur + 0.05, function() p:Destroy() end)
end

local startSong
local function resolve(key: string)
	local def = Lib.Music[key]
	if key == "ui" and Lib.UltraInstinct.id > 0 then
		return { id = Lib.UltraInstinct.id, hook = Lib.UltraInstinct.hook, vol = def.vol, name = "Ultra Instinct", fallback = "ui2" }
	end
	return def
end

function startSong(key: string, o, wanted: string)
	local def = resolve(key)
	local p = Instance.new("AudioPlayer")
	p.Name = "Music_" .. key
	p.Volume = 0
	p.Asset = Lib.Asset(def.id)
	p.Parent = folder
	wire(p, BUS.Music.fader)
	local m = { key = wanted, song = key, name = def.name, player = p, vol = def.vol, mult = o.mult or 1, dead = false }
	current = m
	task.spawn(function()
		local t0 = os.clock()
		while not p.IsReady and os.clock() - t0 < 10 and not m.dead do task.wait(0.05) end
		if m.dead then return end
		if not p.IsReady then
			warn("[GameAudio] song did not load: " .. key .. " (" .. def.id .. ")")
			p:Destroy()
			if current == m then
				if def.fallback then startSong(def.fallback, o, wanted) else current = nil end
			end
			return
		end
		local start = o.start or position[key] or def.hook
		if o.sync then start = def.hook - (o.sync - os.clock()) end
		if start < 0 then -- the hook is closer to the beginning than the moment it must sound: start later
			task.wait(-start)
			if m.dead then return end
			start = 0
		end
		local len = p.TimeLength
		p.TimePosition = math.clamp(start, 0, math.max(0, len - 1))
		p:Play()
		TweenService:Create(p, TweenInfo.new(o.fade or 1.2), { Volume = m.vol * m.mult }):Play()
	end)
	p.Ended:Connect(function()
		if m.dead or current ~= m then return end
		if def.next then
			position[key] = 0
			slots.farm = { key = def.next, o = {} }
			current = nil
			p:Destroy()
			A._refresh()
		else
			p.TimePosition = def.loop or def.hook
			p:Play()
		end
	end)
end

function A._refresh(fade: number?)
	local best, top
	for slot, s in pairs(slots) do
		if not top or PRIORITY[slot] > PRIORITY[top] then best, top = s, slot end
	end
	local key = best and best.key or "silence"
	if current and current.key == key then return end
	if current then
		fadeOut(current, fade or (best and best.o.fade) or 1.2)
		current = nil
	end
	if key ~= "silence" then startSong(key, best.o, key) end
end

function A.music(slot: string, key: string?, o: any?)
	assert(PRIORITY[slot], "unknown music slot " .. slot)
	if key ~= nil and key ~= "silence" and not Lib.Music[key] then
		warn("[GameAudio] unknown song " .. tostring(key))
		return
	end
	local old = slots[slot]
	if key == nil then
		if not old then return end
		slots[slot] = nil
	else
		if old and old.key == key then return end
		slots[slot] = { key = key, o = o or {} }
	end
	A._refresh(o and o.fade)
end

function A.setMusicVolume(mult: number, dur: number?)
	local m = current
	if not m then return end
	m.mult = mult
	TweenService:Create(m.player, TweenInfo.new(dur or 0.5), { Volume = m.vol * mult }):Play()
end

-- name of the song that sounds now (nil = silence)
function A.nowPlaying(): (string?, string?)
	if current then return current.name, current.song end
	return nil, nil
end

-- plays once per join: the opening logo starts it, it goes on over the first minute on the farm
local menuDone = false
function A.menuSong(force: boolean?)
	if menuDone and not force then return end
	menuDone = true
	local key = Lib.MenuSongs[math.random(#Lib.MenuSongs)]
	A.music("menu", key, { fade = 0.8 })
	task.delay(75, function()
		if slots.menu and slots.menu.key == key then A.music("menu", nil, { fade = 5 }) end
	end)
end

---------------------------------------------------------------- cutscenes
local Scene = {}
Scene.__index = Scene
local activeScene: any = nil

function A.scene(owner: string)
	if activeScene then activeScene:finish() end
	local s = setmetatable({ owner = owner, alive = true, loops = {} }, Scene)
	activeScene = s
	sceneOn += 1
	A.music("cutscene", "silence", { fade = 0.8 })
	task.delay(120, function() s:finish() end) -- safety net: a broken cutscene must not keep the game silent
	return s
end

function Scene:music(key: string, o: any?)
	if self.alive then A.music("cutscene", key, o) end
end
function Scene:quiet(fade: number?)
	if self.alive then A.music("cutscene", "silence", { fade = fade or 0.4 }) end
end
function Scene:sfx(name: string, o: any?)
	if self.alive then A.sfx(name, o) end
end
function Scene:loop(name: string, o: any?)
	local def = Lib.Sfx[name]
	if not self.alive or not def then return end
	o = o or {}
	local key = o.key or name
	self:fade(key, 0, 0.2)
	local p = Instance.new("AudioPlayer")
	p.Name = "Loop_" .. key
	p.Asset = Lib.Asset(def.ids[1])
	p.Looping = true
	p.PlaybackSpeed = o.pitch or 1
	p.Volume = 0
	p.Parent = folder
	wire(p, BUS.SFX.fader)
	p:Play()
	TweenService:Create(p, TweenInfo.new(o.fade or 0.5), { Volume = def.vol * (o.vol or 1) }):Play()
	self.loops[key] = { player = p, vol = def.vol }
end
-- vol 0 = stop and remove
function Scene:fade(key: string, vol: number, dur: number?)
	local l = self.loops[key]
	if not l then return end
	local d = dur or 0.5
	TweenService:Create(l.player, TweenInfo.new(d), { Volume = l.vol * vol }):Play()
	if vol <= 0 then
		self.loops[key] = nil
		task.delay(d + 0.05, function() l.player:Destroy() end)
	end
end
function Scene:bind(inst: Instance)
	inst.Destroying:Once(function() self:finish() end)
end
function Scene:finish(keep: number?)
	if not self.alive then return end
	self.alive = false
	sceneOn = math.max(0, sceneOn - 1)
	for key in pairs(table.clone(self.loops)) do self:fade(key, 0, 0.6) end
	keep = keep or self.keep or 0
	local function release()
		if activeScene == self or activeScene == nil then
			activeScene = nil
			A.music("cutscene", nil, { fade = keep > 0 and 3 or 1.2 })
		end
	end
	if keep > 0 then task.delay(keep, release) else release() end
end

---------------------------------------------------------------- preload the sounds that must be instant
task.spawn(function()
	local list = {}
	for _, n in ipairs({ "click", "pop", "coin", "error", "ding", "punch", "dash", "whoosh", "eggCrack", "explosion", "sparkle", "gong", "bass", "riser", "land", "kiBlast" }) do
		for _, id in ipairs(Lib.Sfx[n].ids) do
			local p = Instance.new("AudioPlayer")
			p.Asset = Lib.Asset(id)
			table.insert(list, p)
		end
	end
	pcall(ContentProvider.PreloadAsync, ContentProvider, list)
	for _, p in ipairs(list) do p:Destroy() end
end)

return A
