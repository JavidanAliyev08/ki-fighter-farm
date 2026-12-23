-- Cutscene səsi: yeni Audio API (AudioPlayer -> Wire -> GameAudio Music / SFX fader, 2D). def.start = trekin başladığı saniyə.
-- id = 0 olan səslər ötürülür. Hamısı SoundService altında yaranır, sonda silinir.
-- def.layers = eyni anda çalınan bir neçə səs { id, volume, start, speed, delay, length }; def.voice = danışanın effekt zənciri ilə.
-- Dialoq: AudioTextToSpeech. Roblox limiti 1 + 6 x oyunçu sorğu/dəq olduğu üçün replikalar bir neçə böyük mətndə toplanıb,
-- hər replika öz saniyə aralığı ilə çalınır (uzunluq hər generasiyada bir az dəyişir: quiet() ən yaxın sükutu tapır).
local SoundService = game:GetService("SoundService")
local TweenService = game:GetService("TweenService")
local Debris = game:GetService("Debris")
local GameAudio = require(script.Parent.Parent:WaitForChild("GameAudio"))

local CutsceneAudio = {}
CutsceneAudio.__index = CutsceneAudio

local function new(cls: string, props: { [string]: any }, parent: Instance?): any
	local o = Instance.new(cls)
	for k, v in props do (o :: any)[k] = v end
	o.Parent = parent
	return o
end

local function wire(from: Instance, to: Instance)
	new("Wire", { SourceInstance = from, TargetInstance = to }, from)
end

function CutsceneAudio.new(defs: { [string]: any }, voices: { [string]: any }?)
	local self = setmetatable({}, CutsceneAudio)
	self.defs = defs
	self.voices = voices or {}
	self.players = {} -- key -> { AudioPlayer }
	self.gen = {} -- key -> say (stop gözləyən qatları da ləğv edir)
	self.sayGen = 0
	self.folder = new("Folder", { Name = "KFF_CutsceneAudio" }, SoundService)
	-- danışıq zamanı musiqi yumşaq alçalır
	self.music = new("AudioFader", { Name = "MusicDuck" }, self.folder)
	wire(self.music, GameAudio.fader("Music"))
	self.chains, self.tts, self.env = {}, {}, {}
	for name, v in self.voices do
		self:chain(v.speaker)
		local s = new("AudioTextToSpeech", {
			Name = "Voice_" .. name, VoiceId = v.voice, Pitch = v.pitch or 0, Speed = v.speed or 1,
			PlaybackSpeed = v.playback or 1, Volume = v.volume or 1.8, AutoLocalize = false, Text = v.text,
		}, self.folder)
		wire(s, self.chains[v.speaker])
		self.tts[name] = s
	end
	-- bir-bir yüklənir (client limiti 4 sorğu/san): ilk danışan birinci, alınmasa təkrar
	local order = {}
	for name in self.tts do table.insert(order, name) end
	table.sort(order, function(a, b) return self.voices[a].order < self.voices[b].order end)
	task.spawn(function()
		for _, name in order do
			local s, status = self.tts[name], nil
			for try = 1, 4 do
				if not self.folder.Parent then return end
				local ok, res = pcall(s.LoadAsync, s)
				status = res
				if ok and res == Enum.AssetFetchStatus.Success then break end
				task.wait(try)
			end
			if s.IsLoaded then self:measure(name) else warn("[CutsceneAudio] voice " .. name .. ": " .. tostring(status)) end
			task.wait(0.35)
		end
	end)
	return self
end

-- danışanın zənciri: EQ -> (təhrif + xor, yalnız canavar) -> açıq düzənlik əks-sədası -> SFX
function CutsceneAudio:chain(speaker: string): Instance
	if self.chains[speaker] then return self.chains[speaker] end
	local monster = speaker == "MAJIN BUU"
	local eq = new("AudioEqualizer", { Name = "Chain_" .. speaker, LowGain = monster and 4 or 2, MidGain = 1, HighGain = -2 }, self.folder)
	local tail: Instance = eq
	if monster then
		local dist = new("AudioDistortion", { Level = 0.18 }, self.folder)
		local chorus = new("AudioChorus", { Mix = 0.3, Depth = 0.25, Rate = 1.2 }, self.folder)
		wire(eq, dist)
		wire(dist, chorus)
		tail = chorus
	end
	local reverb = new("AudioReverb", { DecayTime = monster and 2.4 or 1.8, WetLevel = monster and -11 or -15 }, self.folder)
	wire(tail, reverb)
	wire(reverb, GameAudio.fader("SFX"))
	self.chains[speaker] = eq
	return eq
end

-- preload üçün asset siyahısı
function CutsceneAudio.assetList(defs): { any }
	local list = {}
	for _, def in defs do
		for _, d in def.layers or { def } do
			if (d.id or 0) > 0 then -- AudioPlayer: düz id mətni şəkil sayılır və xəbərdarlıq verir
				local p = Instance.new("AudioPlayer")
				p.Asset = "rbxassetid://" .. d.id
				table.insert(list, p)
			end
		end
	end
	return list
end

local function fadeOut(p: any, t: number)
	TweenService:Create(p, TweenInfo.new(t), { Volume = 0 }):Play()
	Debris:AddItem(p, t + 0.05)
end

function CutsceneAudio:play(key: string, loop: boolean?)
	local def = self.defs[key]
	if not def then return end
	local list = self.players[key] or {}
	self.players[key] = list
	local gen = self.gen[key] or 0
	local out = def.voice and self:chain(def.voice) or (string.sub(key, 1, 5) == "Music" and self.music or GameAudio.fader("SFX"))
	for _, d in def.layers or { def } do
		if (d.id or 0) <= 0 then continue end
		local function start()
			if not self.folder.Parent or (self.gen[key] or 0) ~= gen then return end
			local p = new("AudioPlayer", {
				Name = key, Asset = "rbxassetid://" .. d.id, Volume = d.volume or 0.6,
				PlaybackSpeed = d.speed or 1, Looping = loop == true,
			}, self.folder)
			if loop and d.region then p.LoopRegion = d.region end
			wire(p, out)
			p.TimePosition = d.start or 0
			table.insert(list, p)
			p.Destroying:Once(function()
				local i = table.find(list, p)
				if i then table.remove(list, i) end
			end)
			p.Ended:Once(function() p:Destroy() end)
			p:Play()
			if d.length then
				task.delay(d.length, function()
					if p.Parent then fadeOut(p, 0.25) end
				end)
			end
		end
		if d.delay then task.delay(d.delay, start) else start() end
	end
end

-- yavaşca söndür
function CutsceneAudio:stop(key: string, fadeTime: number?)
	self.gen[key] = (self.gen[key] or 0) + 1
	for _, p in table.clone(self.players[key] or {}) do
		fadeOut(p, fadeTime or 0.6)
	end
end

function CutsceneAudio:stopAll(fadeTime: number?)
	for key in self.players do
		self:stop(key, fadeTime)
	end
	self:hush()
end

-- say = { "səs adı", delay = san, { from, to, gap = əvvəlki fasilə }, ... }; qaytarır: replikanın uzunluğu (ağız hərəkəti üçün)
function CutsceneAudio.sayLength(voices: { [string]: any }, say: any): number
	local sum = say.delay or 0
	for _, seg in ipairs(say) do
		if type(seg) == "table" then sum += (seg.gap or 0) + (seg[2] - seg[1]) / (voices[say[1]].playback or 1) end
	end
	return sum
end

-- səsin 10 ms-lik səviyyə cədvəli
function CutsceneAudio:measure(name: string)
	local s = self.tts[name]
	local n = math.floor(s.TimeLength * 100)
	local ok, wave = pcall(s.GetWaveformAsync, s, NumberRange.new(0, s.TimeLength), n * 20)
	if not ok or #wave < n then return end
	local env, per = table.create(n), #wave / n
	for i = 1, n do
		local m = 0
		for k = math.floor((i - 1) * per) + 1, math.floor(i * per) do m = math.max(m, math.abs(wave[k])) end
		env[i] = m
	end
	self.env[name] = env
end

-- ölçülmüş saniyə -> bu generasiyada ən yaxın sükut (±0.14 san)
function CutsceneAudio:quiet(name: string, x: number): number
	local s, env = self.tts[name], self.env[name]
	local at = x * s.TimeLength / self.voices[name].length
	if not env then return at end
	local best, bestV = at, math.huge
	for i = math.max(2, math.floor((at - 0.14) * 100)), math.min(#env - 1, math.floor((at + 0.14) * 100)) do
		local v = env[i - 1] + env[i] + env[i + 1] + math.abs(i / 100 - at) * 0.25
		if v < bestV then best, bestV = i / 100, v end
	end
	return best
end

function CutsceneAudio:hush()
	self.sayGen += 1
	for _, s in self.tts do
		if s.IsPlaying then s:Pause() end
	end
	TweenService:Create(self.music, TweenInfo.new(0.5), { Volume = 1 }):Play()
end

function CutsceneAudio:say(say: any)
	local s, v = self.tts[say[1]], self.voices[say[1]]
	if not s or not s.IsLoaded or math.abs(s.TimeLength - v.length) > 0.4 then return end
	self:hush()
	local gen = self.sayGen
	task.spawn(function()
		if say.delay then task.wait(say.delay) end
		if self.sayGen ~= gen or not self.folder.Parent then return end
		TweenService:Create(self.music, TweenInfo.new(0.2), { Volume = 0.5 }):Play()
		for i = 2, #say do
			local seg = say[i]
			if seg.gap then task.wait(seg.gap) end
			if self.sayGen ~= gen or not self.folder.Parent then return end
			local from, to = self:quiet(say[1], seg[1]), self:quiet(say[1], seg[2])
			s.TimePosition = from
			s:Play()
			task.wait((to - from) / (v.playback or 1))
			if self.sayGen ~= gen or not self.folder.Parent then return end
			s:Pause()
		end
		self:hush()
	end)
end

function CutsceneAudio:destroy()
	self.sayGen += 1
	self.folder:Destroy()
	table.clear(self.players)
end

return CutsceneAudio
