-- ModuleScript: ReplicatedStorage/Shared/CameraDirector (client only)
-- One owner for scripted camera moves of the new presentation scenes. The normal third-person camera always comes back:
-- on release, on death, on respawn, when the character is teleported into a fight, or when another script takes the camera.
--   local shot = CameraDirector.push(owner, priority, onLost?)   nil = someone more important has the camera
--   shot:set(cframe, fov?)   shot:release()
local Players = game:GetService("Players")
local RunService = game:GetService("RunService")

local CameraDirector = {}
local player = Players.LocalPlayer
local KEY = "KFF_CameraDirector"
local FIGHT_ATTRS = { "LegendaryState", "BlackGokuState", "InTimeChamber", "KFF_InCosmos", "CutsceneWalk" }

local current: any = nil
local saved: any = nil

local Shot = {}
Shot.__index = Shot

local function restore()
	RunService:UnbindFromRenderStep(KEY)
	local s = saved
	saved = nil
	if not s then return end
	local cam = workspace.CurrentCamera
	if not cam then return end
	-- another script took the camera meanwhile (a boss cutscene): leave its settings alone
	if s.stolen then return end
	local char = player.Character
	local hum = char and char:FindFirstChildOfClass("Humanoid")
	cam.FieldOfView = s.fov
	cam.CameraType = Enum.CameraType.Custom
	if hum then cam.CameraSubject = hum end
end

local function drop(shot, lost: boolean)
	if current ~= shot then return end
	current = nil
	shot.live = false
	restore()
	if lost and shot.onLost then task.spawn(shot.onLost) end
end

-- true while some other script (cutscene, clash, intro) is moving the camera
function CameraDirector.busy(): boolean
	local cam = workspace.CurrentCamera
	return current == nil and cam ~= nil and cam.CameraType == Enum.CameraType.Scriptable
end

function CameraDirector.active(): string?
	return current and current.owner or nil
end

function CameraDirector.push(owner: string, priority: number, onLost: (() -> ())?)
	local cam = workspace.CurrentCamera
	if not cam or CameraDirector.busy() then return nil end
	if current then
		if current.priority >= priority then return nil end
		drop(current, true)
	end
	local shot = setmetatable({ owner = owner, priority = priority, onLost = onLost, live = true, cf = cam.CFrame, fov = cam.FieldOfView }, Shot)
	saved = { fov = cam.FieldOfView > 60 and cam.FieldOfView < 80 and cam.FieldOfView or 70 }
	current = shot
	cam.CameraType = Enum.CameraType.Scriptable
	RunService:BindToRenderStep(KEY, Enum.RenderPriority.Camera.Value + 2, function()
		local c = workspace.CurrentCamera
		if not c or current ~= shot then return end
		if c.CameraType ~= Enum.CameraType.Scriptable then
			saved.stolen = true
			drop(shot, true)
			return
		end
		c.CFrame = shot.cf
		c.FieldOfView = shot.fov
	end)
	return shot
end

function Shot:set(cf: CFrame, fov: number?)
	self.cf = cf
	if fov then self.fov = fov end
end

function Shot:release()
	drop(self, false)
end

local function lose()
	if current then drop(current, true) end
end
local function watch(char: Model)
	lose()
	local hum = char:WaitForChild("Humanoid", 15) :: Humanoid?
	if hum then hum.Died:Connect(lose) end
end
if player then
	player.CharacterAdded:Connect(watch)
	if player.Character then task.spawn(watch, player.Character) end
	for _, a in ipairs(FIGHT_ATTRS) do
		player:GetAttributeChangedSignal(a):Connect(function()
			if player:GetAttribute(a) then lose() end
		end)
	end
end

return CameraDirector
