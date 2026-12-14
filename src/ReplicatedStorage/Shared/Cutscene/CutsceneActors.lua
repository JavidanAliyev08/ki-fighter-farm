-- Cutscene aktyorları: Workspace.OpeningSet.Actors.<Ad> (R15 rig, HumanoidRootPart anchored).
-- Yalnız bu client-də hərəkət etdirilir / animasiya olunur, sonda hər şey əvvəlki halına qaytarılır.
local TweenService = game:GetService("TweenService")

local CutsceneActors = {}
CutsceneActors.__index = CutsceneActors

function CutsceneActors.new(set: Instance)
	local self = setmetatable({}, CutsceneActors)
	local originPart = set:FindFirstChild("Origin")
	self.origin = (originPart and originPart:IsA("BasePart")) and originPart.CFrame or CFrame.new(set:GetPivot().Position)
	self.models = {} -- ad -> Model
	self.roots = {} -- ad -> HumanoidRootPart
	self.saved = {} -- part -> {cf, transparency}
	self.tracks = {} -- ad -> klip -> AnimationTrack
	self.current = {} -- ad -> klip adı
	self.conns = {}
	local folder = set:FindFirstChild("Actors")
	if folder then
		for _, m in folder:GetChildren() do
			local root = m:IsA("Model") and m:FindFirstChild("HumanoidRootPart")
			if root and root:IsA("BasePart") then
				self.models[m.Name] = m
				self.roots[m.Name] = root
				for _, p in m:GetDescendants() do
					if p:IsA("BasePart") or p:IsA("Decal") then
						self.saved[p] = { cf = p:IsA("BasePart") and p.CFrame or nil, tr = p.Transparency }
					end
				end
			end
		end
	end
	return self
end

function CutsceneActors:get(name: string): Model?
	return self.models[name]
end

function CutsceneActors:root(name: string): BasePart?
	return self.roots[name]
end

-- Config.Spots-dakı yer (yerə nisbətən) -> HRP üçün dünya CFrame-i (rig-in öz hündürlüyü saxlanır)
function CutsceneActors:spotCFrame(name: string, spot: CFrame): CFrame?
	local root = self.roots[name]
	if not root then return nil end
	local saved = self.saved[root]
	local height = (saved and saved.cf or root.CFrame).Position.Y - self.origin.Position.Y
	return self.origin * CFrame.new(0, height, 0) * spot
end

function CutsceneActors:move(name: string, target: CFrame, dur: number)
	local root = self.roots[name]
	if not root then return end
	if dur <= 0.02 then
		root.CFrame = target
	else
		TweenService:Create(root, TweenInfo.new(dur, Enum.EasingStyle.Sine, Enum.EasingDirection.InOut), { CFrame = target }):Play()
	end
end

-- animasiyaları yüklə; onMarker(eventName, param) animasiya marker-ləri üçün
function CutsceneActors:loadAnimations(defs: { [string]: { [string]: number } }, markerNames: { string }, onMarker: (string, string?) -> ())
	for actor, clips in defs do
		local m = self.models[actor]
		local hum = m and m:FindFirstChildOfClass("Humanoid")
		if hum then
			local animator = hum:FindFirstChildOfClass("Animator") or Instance.new("Animator", hum)
			self.tracks[actor] = {}
			for clip, id in clips do
				if (id or 0) > 0 then
					local a = Instance.new("Animation")
					a.AnimationId = "rbxassetid://" .. id
					local ok, track = pcall(animator.LoadAnimation, animator, a)
					if ok and track then
						track.Priority = Enum.AnimationPriority.Action
						self.tracks[actor][clip] = track
						for _, ev in markerNames do
							table.insert(self.conns, track:GetMarkerReachedSignal(ev):Connect(function(param)
								onMarker(ev, param)
							end))
						end
					end
				end
			end
		end
	end
end

-- preload üçün animasiya asset-ləri
function CutsceneActors.assetList(defs): { string }
	local list = {}
	for _, clips in defs do
		for _, id in clips do
			if (id or 0) > 0 then table.insert(list, "rbxassetid://" .. id) end
		end
	end
	return list
end

function CutsceneActors:hasClip(actor: string, clip: string?): boolean
	return clip ~= nil and self.tracks[actor] ~= nil and self.tracks[actor][clip] ~= nil
end

function CutsceneActors:play(actor: string, clip: string)
	local set = self.tracks[actor]
	local track = set and set[clip]
	if not track then return end
	for name, t in set do
		if name ~= clip and t.IsPlaying then t:Stop(0.25) end
	end
	track:Play(0.2)
	self.current[actor] = clip
end

-- aktyoru gizlət (yalnız bu client-də)
function CutsceneActors:hide(name: string)
	local m = self.models[name]
	if not m then return end
	for _, p in m:GetDescendants() do
		if p:IsA("BasePart") or p:IsA("Decal") then p.Transparency = 1 end
	end
end

-- hər şeyi əvvəlki halına qaytar
function CutsceneActors:restore()
	for _, c in self.conns do c:Disconnect() end
	table.clear(self.conns)
	for _, set in self.tracks do
		for _, t in set do pcall(t.Stop, t, 0) end
	end
	for p, s in self.saved do
		if p.Parent then
			p.Transparency = s.tr
			if s.cf and p:IsA("BasePart") and p.Name == "HumanoidRootPart" then p.CFrame = s.cf end
		end
	end
end

return CutsceneActors
