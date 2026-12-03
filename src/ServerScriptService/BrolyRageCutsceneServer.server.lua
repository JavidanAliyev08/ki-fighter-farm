-- Script: ServerScriptService/BrolyRageCutsceneServer
-- Broly (Workspace.Bosses.Broly) reaches 0 HP -> rage cutscene for all players -> Phase 2.
-- Server: Broly pose/animations/scale/levitation, cosmic sky (persists in Phase 2), player lock attributes.
-- ServerStorage.BrolyRageTrigger (BindableEvent): Fire("Start") / Fire("Reset"). ServerStorage.BrolyPhase2Started fires when Phase 2 begins.

---------------------------------------------------------------- Animation IDs
local ANIM_LYING_INJURED = "rbxassetid://0"
local ANIM_RAGE_TALK = "rbxassetid://0"
local ANIM_STRUGGLE = "rbxassetid://0"
local ANIM_RISE_UP = "rbxassetid://0"
local ANIM_TRANSFORM = "rbxassetid://0"
local ANIM_LEVITATE = "rbxassetid://0"
local ANIM_FINAL_STARE = "rbxassetid://0"

local ANIMATION_IDS = {
	LyingInjured = ANIM_LYING_INJURED,
	RageTalk = ANIM_RAGE_TALK,
	Struggle = ANIM_STRUGGLE,
	RiseUp = ANIM_RISE_UP,
	Transform = ANIM_TRANSFORM,
	Levitate = ANIM_LEVITATE,
	FinalStare = ANIM_FINAL_STARE,
}

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local ServerStorage = game:GetService("ServerStorage")
local TweenService = game:GetService("TweenService")
local RunService = game:GetService("RunService")

local Cutscene = require(ReplicatedStorage:WaitForChild("Modules"):WaitForChild("BrolyRageCutscene"))
local Janitor = Cutscene.Janitor
local CFG = Cutscene.Broly

---------------------------------------------------------------- Remotes / bindables
local function ensure(parent: Instance, className: string, name: string): Instance
	local inst = parent:FindFirstChild(name)
	if not inst then
		inst = Instance.new(className)
		inst.Name = name
		inst.Parent = parent
	end
	return inst
end

local remotes = ensure(ReplicatedStorage, "Folder", "Remotes")
local remote = ensure(remotes, "RemoteEvent", Cutscene.RemoteName) :: RemoteEvent
local trigger = ensure(ServerStorage, "BindableEvent", "BrolyRageTrigger") :: BindableEvent
local phase2Started = ensure(ServerStorage, "BindableEvent", "BrolyPhase2Started") :: BindableEvent
trigger:SetAttribute("Running", false)
print("[BrolyRageCutsceneServer] ready")

---------------------------------------------------------------- State
local running = false

-- fərdi skip: yalnız skip edən oyunçu Phase 2-yə keçir (LegendaryFight.SkipRage); qalanları cutscene davam edir
local skipBindable = ensure(ServerStorage, "BindableEvent", "BrolyRageSkip") :: BindableEvent
remote.OnServerEvent:Connect(function(player: Player, action: any)
	if action ~= "Skip" or not running or typeof(player) ~= "Instance" or not player:IsA("Player") then return end
	player:SetAttribute("CutsceneWalk", nil)
	remote:FireClient(player, "Phase2")
	skipBindable:Fire(player)
end)
local runJanitor = Janitor.new()
local bossJanitor = Janitor.new()
local hookedModel: Model? = nil
local original: { [string]: any } = {}

local function log(msg: string)
	warn("[BrolyRageCutsceneServer] " .. msg)
end

local function safe(label: string, fn: (...any) -> (), ...)
	local ok, err = pcall(fn, ...)
	if not ok then
		log(label .. ": " .. tostring(err))
	end
	return ok
end

---------------------------------------------------------------- Broly helpers
type Rig = {
	model: Model,
	humanoid: Humanoid,
	root: BasePart,
	animator: Animator,
}

local function getRig(model: Model?): Rig?
	if not model then
		return nil
	end
	local humanoid = model:FindFirstChildOfClass("Humanoid")
	local root = model:FindFirstChild("HumanoidRootPart")
	if not humanoid or not root or not root:IsA("BasePart") then
		return nil
	end
	if not model:FindFirstChildOfClass("AnimationController") then
		local ac = Instance.new("AnimationController")
		ac.Parent = model
	end
	local ac = model:FindFirstChildOfClass("AnimationController") :: AnimationController
	if not ac:FindFirstChildOfClass("Animator") then
		Instance.new("Animator").Parent = ac
	end
	local animator = humanoid:FindFirstChildOfClass("Animator")
	if not animator then
		animator = Instance.new("Animator")
		animator.Parent = humanoid
	end
	if not model.PrimaryPart then
		model.PrimaryPart = root
	end
	return { model = model, humanoid = humanoid, root = root, animator = animator :: Animator }
end

local function feetOffset(rig: Rig): number
	local hip = rig.humanoid.RigType == Enum.HumanoidRigType.R6 and 2 or rig.humanoid.HipHeight
	return rig.root.Size.Y / 2 + hip
end

local tracks: { [string]: AnimationTrack } = {}
local currentTrack: AnimationTrack? = nil

local function loadTracks(rig: Rig, jan)
	table.clear(tracks)
	for name, id in pairs(ANIMATION_IDS) do
		if Cutscene.IsValidAssetId(id) then
			safe("load " .. name, function()
				local anim = Instance.new("Animation")
				anim.AnimationId = id
				local track = rig.animator:LoadAnimation(anim)
				track.Priority = Enum.AnimationPriority.Action4
				tracks[name] = track
				jan:Add(track)
				jan:Add(anim)
			end)
		end
	end
end

local function playAnim(name: string, fade: number?, looped: boolean?)
	local track = tracks[name]
	if currentTrack and currentTrack ~= track then
		local prev = currentTrack
		safe("stop anim", function()
			prev:Stop(fade or 0.35)
		end)
	end
	currentTrack = track
	if track then
		safe("play " .. name, function()
			track.Looped = looped ~= false
			track:Play(fade or 0.35)
		end)
	end
end

---------------------------------------------------------------- Player lock
local viewers: { Player } = {} -- cutscene-i görən oyunçular (boşdursa hamı)

local function setPlayersLocked(locked: boolean)
	for _, p in ipairs(locked and viewers or Players:GetPlayers()) do
		if p.Parent then
			p:SetAttribute("InCutscene", locked or nil)
			p:SetAttribute("CutsceneWalk", locked and Cutscene.Player.ApproachWalkSpeed or nil)
		end
	end
end

local function fireViewers(...)
	for _, p in ipairs(viewers) do
		if p.Parent then
			remote:FireClient(p, ...)
		end
	end
end

---------------------------------------------------------------- Phase 2
local function finishPhase2(rig: Rig)
	safe("phase2 restore", function()
		local hum, root = rig.humanoid, rig.root
		hum.PlatformStand = false
		root.Anchored = original.rootAnchored == true
		hum.AutoRotate = true
		hum.UseJumpPower = true
		hum.WalkSpeed = CFG.Phase2WalkSpeed
		hum.JumpPower = CFG.Phase2JumpPower
		hum.MaxHealth = (original.maxHealth or hum.MaxHealth) * CFG.Phase2HealthMult
		hum.Health = hum.MaxHealth
		hum:SetStateEnabled(Enum.HumanoidStateType.Dead, true) -- Phase 2 can end in a real death
		if not root.Anchored then
			pcall(function()
				root:SetNetworkOwner(nil)
			end)
		end
		rig.model:SetAttribute("Phase", 2)
		rig.model:SetAttribute("InCutscene", false)
		rig.model:SetAttribute("Invulnerable", false)
	end)
end

local function stopRun()
	running = false
	trigger:SetAttribute("Running", false)
	currentTrack = nil
	runJanitor:Cleanup()
	setPlayersLocked(false)
end

---------------------------------------------------------------- Timeline
local function startCutscene(targets: { Player }?)
	if running then
		log("start ignored: a cutscene is already running")
		return
	end
	viewers = {}
	for _, p in ipairs(typeof(targets) == "table" and targets or Players:GetPlayers()) do
		if typeof(p) == "Instance" and p:IsA("Player") then
			table.insert(viewers, p)
		end
	end
	local model = Cutscene.GetBroly()
	local rig = getRig(model)
	local injured = Cutscene.GetWaypoint(Cutscene.Paths.InjuredPosition)
	if not injured then
		log("missing BrolyInjuredPosition (Workspace.Cutscenes.BrolyRage) - build has not run")
		return
	end
	if rig and rig.model:GetAttribute("Phase") == 2 then
		return
	end
	running = true
	trigger:SetAttribute("Running", true) -- LegendaryFight bunu yoxlayır (cutscene başladımı?)
	print(("[BrolyRageCutsceneServer] cutscene started for %d player(s)%s"):format(#viewers, rig and " (+ server Broly)" or ""))
	local jan = runJanitor

	-- Ortaq hissə: oyunçular, client cutscene (Legendary rig), Phase 2 siqnalı.
	-- Kosmik səmanı client-lər lokal qurur (yalnız cutscene-i görənlər / arenada olanlar).
	-- Workspace.Bosses.Broly olmasa da cutscene tam oynayır (Broly-ni client-in öz rig-i göstərir).
	local startAt = Cutscene.ServerNow() + Cutscene.ServerLead
	local function at(t: number, label: string, fn: () -> ())
		jan:Add(task.spawn(function()
			local delay = startAt + t - Cutscene.ServerNow()
			if delay > 0 then
				task.wait(delay)
			end
			if running then
				safe(label, fn)
			end
		end))
	end

	setPlayersLocked(true)
	fireViewers("Start", {
		startAt = startAt,
		duration = Cutscene.Duration,
		boss = rig and rig.model or nil,
	})
	at(Cutscene.Duration, "phase2", function()
		if rig then
			finishPhase2(rig)
		end
		local list = viewers
		stopRun()
		viewers = list
		fireViewers("Phase2")
		phase2Started:Fire(rig and rig.model or nil)
	end)
	jan:Add(task.delay(Cutscene.Duration + Cutscene.ServerLead + 8, function()
		if running then
			log("failsafe end")
			if rig then
				finishPhase2(rig)
			end
			stopRun()
			fireViewers("Phase2")
			phase2Started:Fire(rig and rig.model or nil)
		end
	end))

	if not rig then
		return
	end

	-- Server Broly (varsa): Phase 2 üçün hazırlanır (cutscene vaxtı oyunçularda gizlidir)
	local hum, root, m = rig.humanoid, rig.root, rig.model

	-- Freeze + invulnerable
	if original.rootAnchored == nil then
		original.rootAnchored = root.Anchored
	end
	original.maxHealth = original.maxHealth or hum.MaxHealth
	original.scale = original.scale or m:GetScale()
	m:SetAttribute("InCutscene", true)
	m:SetAttribute("Invulnerable", true)
	local ff = Instance.new("ForceField")
	ff.Visible = false
	ff.Parent = m
	jan:Add(ff)
	hum.Health = math.max(hum.Health, 1)
	jan:Add(hum.HealthChanged:Connect(function(h)
		if running and h < 1 then
			hum.Health = 1
		end
	end))

	root.Anchored = true
	hum.WalkSpeed = 0
	hum.UseJumpPower = true
	hum.JumpPower = 0
	hum.AutoRotate = false

	local scale0 = m:GetScale()
	local feet = feetOffset(rig) -- at current scale
	local floorY = tonumber(injured:GetAttribute("FloorY")) or (injured.Position.Y - 1)
	local lyingCF = injured.CFrame * CFrame.Angles(CFG.LyingTilt, 0, 0)
	local floorCF = CFrame.new(injured.Position.X, floorY, injured.Position.Z) * injured.CFrame.Rotation
	local uprightCF = floorCF * CFrame.new(0, feet, 0)

	-- Pose driver: tweened CFrameValue + tremble, applied every Heartbeat while anchored
	local pose = Instance.new("CFrameValue")
	pose.Value = lyingCF
	jan:Add(pose)
	local scaleValue = Instance.new("NumberValue")
	scaleValue.Value = scale0
	jan:Add(scaleValue)
	local trembleAmp = 0.04
	local scaleMode = false
	local poseActive = true
	m:PivotTo(lyingCF)

	jan:Add(RunService.Heartbeat:Connect(function()
		if not poseActive or not m.Parent then
			return
		end
		local cf = pose.Value
		if scaleMode then
			local s = scaleValue.Value
			if math.abs(m:GetScale() - s) > 0.005 then
				m:ScaleTo(s)
			end
			cf = floorCF * CFrame.new(0, feet * (s / scale0), 0)
		end
		if trembleAmp > 0 then
			local t = os.clock() * 23
			cf *= CFrame.new(math.noise(t, 1) * trembleAmp, math.noise(t, 2) * trembleAmp, math.noise(t, 3) * trembleAmp)
				* CFrame.Angles(math.noise(t, 4) * trembleAmp * 0.5, 0, math.noise(t, 5) * trembleAmp * 0.5)
		end
		m:PivotTo(cf)
	end))

	loadTracks(rig, jan)
	playAnim("LyingInjured", 0, true)

	local function tweenPose(target: CFrame, time: number, style: Enum.EasingStyle?)
		local tw = TweenService:Create(pose, TweenInfo.new(time, style or Enum.EasingStyle.Sine, Enum.EasingDirection.InOut), { Value = target })
		jan:Add(tw)
		tw:Play()
	end

	at(3, "fist", function()
		trembleAmp = 0.06
	end)
	at(12, "rage talk", function()
		playAnim("RageTalk", 0.5, true)
		trembleAmp = 0.05
	end)
	at(19, "debris", function()
		trembleAmp = 0.08
	end)
	at(24, "struggle", function()
		playAnim("Struggle", 0.4, true)
		trembleAmp = 0.12
		tweenPose(lyingCF:Lerp(uprightCF, CFG.StruggleLift), 4.5)
	end)
	at(29, "rise", function()
		playAnim("RiseUp", 0.3, false)
		trembleAmp = 0.08
		tweenPose(uprightCF, 3.2, Enum.EasingStyle.Quad)
	end)
	at(33, "transform", function()
		playAnim("Transform", 0.25, true)
		trembleAmp = 0.15
		scaleMode = true
		local tw = TweenService:Create(scaleValue, TweenInfo.new(CFG.TransformTime, Enum.EasingStyle.Back, Enum.EasingDirection.Out), { Value = scale0 * CFG.TransformScale })
		jan:Add(tw)
		tw:Play()
	end)
	at(37.6, "settle", function()
		trembleAmp = 0.05
	end)
	at(42, "levitate", function()
		-- finish scaling, unanchor and float with constraints (no MoveTo)
		poseActive = false
		scaleMode = false
		if math.abs(m:GetScale() - scaleValue.Value) > 0.001 then
			m:ScaleTo(scaleValue.Value)
		end
		local ratio = m:GetScale() / scale0
		m:PivotTo(floorCF * CFrame.new(0, feet * ratio, 0))
		playAnim("Levitate", 0.4, true)

		local att = Instance.new("Attachment")
		att.Name = "BrolyRageAlign"
		att.Parent = root
		jan:Add(att)
		local ap = Instance.new("AlignPosition")
		ap.Mode = Enum.PositionAlignmentMode.OneAttachment
		ap.Attachment0 = att
		ap.Position = root.Position
		ap.MaxForce = 1e8
		ap.MaxVelocity = 30
		ap.Responsiveness = 18
		ap.Parent = root
		jan:Add(ap)
		local ao = Instance.new("AlignOrientation")
		ao.Mode = Enum.OrientationAlignmentMode.OneAttachment
		ao.Attachment0 = att
		ao.CFrame = root.CFrame.Rotation
		ao.MaxTorque = 1e8
		ao.Responsiveness = 15
		ao.Parent = root
		jan:Add(ao)

		hum.PlatformStand = true
		root.Anchored = false
		pcall(function()
			root:SetNetworkOwner(nil)
		end)
		local tw = TweenService:Create(ap, TweenInfo.new(4, Enum.EasingStyle.Sine, Enum.EasingDirection.InOut), { Position = root.Position + Vector3.new(0, CFG.LevitateHeight, 0) })
		jan:Add(tw)
		tw:Play()

		at(46, "final stare", function()
			playAnim("FinalStare", 0.3, true)
			local cam11 = Cutscene.GetWaypoint("Cam11")
			if cam11 then
				local look = cam11.Position - root.Position
				look = Vector3.new(look.X, 0, look.Z)
				if look.Magnitude > 0.1 then
					ao.CFrame = CFrame.lookAt(Vector3.zero, look.Unit)
				end
			end
		end)
		at(48, "descend", function()
			local p2 = Cutscene.GetWaypoint(Cutscene.Paths.Phase2Position)
			if p2 then
				local groundY = tonumber(p2:GetAttribute("GroundY")) or p2.Position.Y
				local target = Vector3.new(p2.Position.X, groundY + feet * ratio, p2.Position.Z)
				local d = TweenService:Create(ap, TweenInfo.new(1.8, Enum.EasingStyle.Quad, Enum.EasingDirection.Out), { Position = target })
				jan:Add(d)
				d:Play()
			end
		end)
	end)
end

local function resetAll()
	local wasRunning = running
	stopRun()
	local rig = getRig(Cutscene.GetBroly())
	if rig then
		safe("reset broly", function()
			if original.scale then
				rig.model:ScaleTo(original.scale)
			end
			rig.humanoid:SetStateEnabled(Enum.HumanoidStateType.Dead, false)
			rig.humanoid.PlatformStand = false
			rig.root.Anchored = original.rootAnchored == true
			if original.maxHealth then
				rig.humanoid.MaxHealth = original.maxHealth
			end
			rig.humanoid.Health = rig.humanoid.MaxHealth
			rig.model:SetAttribute("Phase", 1)
			rig.model:SetAttribute("InCutscene", false)
			rig.model:SetAttribute("Invulnerable", false)
		end)
	end
	table.clear(original)
	remote:FireAllClients(wasRunning and "Abort" or "Reset")
end

---------------------------------------------------------------- Hook Broly (0 HP -> cutscene)
local function hookBroly(model: Model)
	bossJanitor:Cleanup()
	hookedModel = model
	local rig = getRig(model)
	if not rig then
		return
	end
	local hum = rig.humanoid
	safe("hook", function()
		hum.BreakJointsOnDeath = false
		hum.RequiresNeck = false
		hum:SetStateEnabled(Enum.HumanoidStateType.Dead, false)
		if not rig.root.Anchored then
			rig.root:SetNetworkOwner(nil)
		end
	end)
	if model:GetAttribute("Phase") == nil then
		model:SetAttribute("Phase", 1)
	end
	bossJanitor:Add(hum.HealthChanged:Connect(function(h)
		if not running and model:GetAttribute("Phase") ~= 2 and h <= CFG.DeathThreshold then
			task.spawn(function()
				if not safe("start", startCutscene) then
					stopRun()
				end
			end)
		end
	end))
	bossJanitor:Add(model.AncestryChanged:Connect(function()
		if not model:IsDescendantOf(workspace) then
			bossJanitor:Cleanup()
			hookedModel = nil
		end
	end))
end

task.spawn(function()
	while true do
		local m = Cutscene.GetBroly()
		if m and m ~= hookedModel then
			safe("hookBroly", hookBroly, m)
		end
		task.wait(1)
	end
end)

-- Fire("Start", { Player }?) -> cutscene yalnız həmin oyunçulara (boşdursa hamıya); Fire("Reset")
trigger.Event:Connect(function(action: string?, targets: { Player }?)
	if action == "Reset" then
		safe("reset", resetAll)
	else
		task.spawn(function()
			if not safe("start", startCutscene, targets) then
				stopRun()
			end
		end)
	end
end)

game:BindToClose(function()
	stopRun()
end)
