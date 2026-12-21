-- Cutscene səsi: yeni Audio API (AudioPlayer -> Wire -> AudioDeviceOutput, 2D).
-- id = 0 olan səslər ötürülür. Hamısı SoundService altında yaranır, sonda silinir.
local SoundService = game:GetService("SoundService")
local TweenService = game:GetService("TweenService")

local CutsceneAudio = {}
CutsceneAudio.__index = CutsceneAudio

function CutsceneAudio.new(defs: { [string]: { id: number, volume: number? } })
	local self = setmetatable({}, CutsceneAudio)
	self.defs = defs
	self.players = {} -- key -> AudioPlayer
	local folder = Instance.new("Folder")
	folder.Name = "KFF_CutsceneAudio"
	local out = Instance.new("AudioDeviceOutput")
	out.Parent = folder
	folder.Parent = SoundService
	self.folder, self.out = folder, out
	return self
end

-- preload üçün asset siyahısı
function CutsceneAudio.assetList(defs): { string }
	local list = {}
	for _, d in defs do
		if (d.id or 0) > 0 then table.insert(list, "rbxassetid://" .. d.id) end
	end
	return list
end

function CutsceneAudio:play(key: string, loop: boolean?)
	local d = self.defs[key]
	if not d or (d.id or 0) <= 0 then return end
	local p = self.players[key]
	if not p then
		p = Instance.new("AudioPlayer")
		p.Name = key
		p.Asset = "rbxassetid://" .. d.id
		p.Parent = self.folder
		local w = Instance.new("Wire")
		w.SourceInstance = p
		w.TargetInstance = self.out
		w.Parent = p
		self.players[key] = p
	end
	p.Volume = d.volume or 0.6
	p.Looping = loop == true
	p.TimePosition = 0
	p:Play()
end

-- yavaşca söndür
function CutsceneAudio:stop(key: string, fadeTime: number?)
	local p = self.players[key]
	if not p then return end
	local t = fadeTime or 0.6
	TweenService:Create(p, TweenInfo.new(t), { Volume = 0 }):Play()
	task.delay(t, function()
		if p.Parent then p:Stop() end
	end)
end

function CutsceneAudio:stopAll(fadeTime: number?)
	for key in self.players do
		self:stop(key, fadeTime)
	end
end

function CutsceneAudio:destroy()
	self.folder:Destroy()
	table.clear(self.players)
end

return CutsceneAudio
