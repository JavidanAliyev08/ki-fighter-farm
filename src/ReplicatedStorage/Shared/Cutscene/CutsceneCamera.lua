-- Kinematik kamera: Workspace.CutsceneShots Part-larını oxuyur və TweenService ilə oynadır.
-- Part attribute-ları:
--   Duration (san)  hərəkət müddəti        Hold (san)  hərəkətdən sonra dayanma
--   FOV / FOVEnd    başlanğıc / son FOV     Ease "Sine|Quad|Linear|Back..."  EaseDir "In|Out|InOut"
--   Cut (bool, default true) true = bu plana kəsik, false = əvvəlki kameradan tween
--   Orbit (dərəcə)  Focus ətrafında fırlanma (Focus = Vector3 attribute və ya uşaq Part "Focus")
-- Uşaq Part "End" varsa kamera Duration ərzində Shot -> End hərəkət edir (push-in / pan / crane).
local RunService = game:GetService("RunService")
local TweenService = game:GetService("TweenService")

local CutsceneCamera = {}
CutsceneCamera.__index = CutsceneCamera

export type Shot = {
	name: string,
	cf: CFrame,
	endCf: CFrame?,
	duration: number,
	hold: number,
	fov: number,
	fovEnd: number,
	style: Enum.EasingStyle,
	dir: Enum.EasingDirection,
	cut: boolean,
	orbit: number,
	focus: Vector3?,
}

local function enumOr(enum: any, name: any, default: any)
	if typeof(name) ~= "string" then return default end
	local ok, v = pcall(function() return enum[name] end)
	return ok and v or default
end

-- Shot01..ShotNN-i ada görə sıralı oxu
function CutsceneCamera.readShots(folder: Instance): { Shot }
	local list = {}
	for _, p in folder:GetChildren() do
		if p:IsA("BasePart") then
			-- kamera Part-ları cutscene-də görünməsin (yalnız bu client)
			p.LocalTransparencyModifier = 1
			for _, c in p:GetChildren() do
				if c:IsA("BasePart") then c.LocalTransparencyModifier = 1 end
			end
			local endPart = p:FindFirstChild("End")
			local focusPart = p:FindFirstChild("Focus")
			local focus = p:GetAttribute("Focus")
			local fov = tonumber(p:GetAttribute("FOV")) or 70
			table.insert(list, {
				name = p.Name,
				cf = p.CFrame,
				endCf = (endPart and endPart:IsA("BasePart")) and endPart.CFrame or nil,
				duration = math.max(tonumber(p:GetAttribute("Duration")) or 2, 0),
				hold = math.max(tonumber(p:GetAttribute("Hold")) or 0, 0),
				fov = fov,
				fovEnd = tonumber(p:GetAttribute("FOVEnd")) or fov,
				style = enumOr(Enum.EasingStyle, p:GetAttribute("Ease"), Enum.EasingStyle.Sine),
				dir = enumOr(Enum.EasingDirection, p:GetAttribute("EaseDir"), Enum.EasingDirection.InOut),
				cut = p:GetAttribute("Cut") ~= false,
				orbit = tonumber(p:GetAttribute("Orbit")) or 0,
				focus = (focusPart and focusPart:IsA("BasePart") and focusPart.Position)
					or (typeof(focus) == "Vector3" and p.CFrame:PointToWorldSpace(focus))
					or nil,
			})
		end
	end
	table.sort(list, function(a, b) return a.name < b.name end)
	return list
end

function CutsceneCamera.new()
	local self = setmetatable({}, CutsceneCamera)
	self.cfValue = Instance.new("CFrameValue")
	self.fovValue = Instance.new("NumberValue")
	self.fovValue.Value = 70
	self.shakeAmp = 0
	self.shakeDecay = 4
	self.tweens = {}
	self.clock = 0
	self.renderName = "KFF_CutsceneCam_" .. tostring(math.random(1, 1e6))
	return self
end

-- kameranı ələ al (Scriptable) və hər kadr tətbiq et
function CutsceneCamera:start()
	local cam = workspace.CurrentCamera
	self.cfValue.Value = cam.CFrame
	RunService:BindToRenderStep(self.renderName, Enum.RenderPriority.Camera.Value + 1, function(dt)
		local c = workspace.CurrentCamera
		if not c then return end
		self.clock += dt
		c.CameraType = Enum.CameraType.Scriptable
		self.shakeAmp *= math.exp(-dt * self.shakeDecay)
		local off = CFrame.identity
		local a = self.shakeAmp
		if a > 0.002 then
			local t = self.clock
			off = CFrame.new(math.noise(t * 24, 1.3) * a, math.noise(t * 24, 7.1) * a, 0)
				* CFrame.Angles(0, 0, math.noise(t * 19, 3.7) * a * 0.035)
		end
		c.CFrame = self.cfValue.Value * off
		c.FieldOfView = self.fovValue.Value
	end)
end

function CutsceneCamera:cancelTweens()
	for _, tw in self.tweens do
		tw:Cancel()
	end
	table.clear(self.tweens)
	if self.orbitConn then
		self.orbitConn:Disconnect()
		self.orbitConn = nil
	end
end

function CutsceneCamera:tween(obj: Instance, props: { [string]: any }, dur: number, style: Enum.EasingStyle, dir: Enum.EasingDirection)
	local tw = TweenService:Create(obj, TweenInfo.new(dur, style, dir), props)
	table.insert(self.tweens, tw)
	tw:Play()
	return tw
end

-- bir planı başlat (gözləmir; müddəti shot.duration + shot.hold)
function CutsceneCamera:playShot(shot: Shot)
	self:cancelTweens()
	if shot.cut then
		self.cfValue.Value = shot.cf
		self.fovValue.Value = shot.fov
	end
	local dur = shot.duration
	if dur <= 0 then
		self.cfValue.Value = shot.endCf or shot.cf
		self.fovValue.Value = shot.fovEnd
		return
	end
	-- FOV
	local fovTarget = shot.cut and shot.fovEnd or shot.fov
	if math.abs(fovTarget - self.fovValue.Value) > 0.01 then
		self:tween(self.fovValue, { Value = fovTarget }, dur, shot.style, shot.dir)
	end
	if shot.orbit ~= 0 then
		-- Focus ətrafında fırlanma: bucaq NumberValue-su tween olunur
		local focus = shot.focus or (shot.cf * CFrame.new(0, 0, -10)).Position
		local base = shot.cf
		local angle = Instance.new("NumberValue")
		self.orbitConn = angle.Changed:Connect(function(v)
			local rot = CFrame.new(focus) * CFrame.Angles(0, math.rad(v), 0) * CFrame.new(-focus)
			self.cfValue.Value = rot * base
		end)
		self:tween(angle, { Value = shot.orbit }, dur, shot.style, shot.dir)
	elseif shot.endCf then
		self:tween(self.cfValue, { Value = shot.endCf }, dur, shot.style, shot.dir)
	elseif not shot.cut then
		self:tween(self.cfValue, { Value = shot.cf }, dur, shot.style, shot.dir)
	end
end

-- titrəmə: amp (stud), decay (böyük = tez sönür)
function CutsceneCamera:shake(amp: number, decay: number?)
	self.shakeAmp = math.max(self.shakeAmp, amp)
	self.shakeDecay = decay or 4
end

-- kameranı oyunçuya qaytar
function CutsceneCamera:stop()
	self:cancelTweens()
	pcall(RunService.UnbindFromRenderStep, RunService, self.renderName)
	local c = workspace.CurrentCamera
	if c then
		c.CameraType = Enum.CameraType.Custom
		c.FieldOfView = 70
		local player = game:GetService("Players").LocalPlayer
		local hum = player.Character and player.Character:FindFirstChildOfClass("Humanoid")
		if hum then c.CameraSubject = hum end
	end
	self.cfValue:Destroy()
	self.fovValue:Destroy()
end

return CutsceneCamera
