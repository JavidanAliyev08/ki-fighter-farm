-- ModuleScript: ReplicatedStorage/Shared/CameraShake (yalnız client)
-- Bütün oyun üçün BİR kamera titrəməsi (boss döyüşləri, Golem, rank roll, hatch, Scouter, yerə düşmə hamısı bunu çağırır).
--   CameraShake.add(amp, dur)                 -- amp ~ 0.2 yüngül, 1 orta, 3 çox güclü; dur saniyə
--   CameraShake.near(pos, radius, amp, dur)   -- məsafəyə görə zəifləyir, radius-dan kənarda heç nə
-- Yumşaq Perlin küyü (kvadratik sönmə), cəmi MAX-dan çox olmur. Titrəmə növbəti kadrda kamera skriptindən ƏVVƏL geri
-- alınır, ona görə oyunçunun baxış bucağı sürüşmür. Titrəmə yoxdursa heç nə işləmir. Settings: VisualSettings "CameraShake".
local Players = game:GetService("Players")
local RunService = game:GetService("RunService")
local VisualSettings = require(script.Parent:WaitForChild("VisualSettings"))

local CameraShake = {}

local MAX = 3
local FREQ = 21
local POS = 0.55 -- studs / amp
local ANG = 0.02 -- radian / amp

local live = {} -- { t0, amp, dur }
local bound = false
local before: CFrame?, after: CFrame? = nil, nil -- titrəmədən əvvəlki / sonrakı kamera

local function undo()
	local cam = workspace.CurrentCamera
	-- kameranı bizdən sonra başqası dəyişməyibsə, titrəməsiz yerinə qaytar
	if cam and before and cam.CFrame == after then cam.CFrame = before end
	before, after = nil, nil
end

local function unbind()
	undo()
	RunService:UnbindFromRenderStep("KFF_CameraShakeUndo")
	RunService:UnbindFromRenderStep("KFF_CameraShake")
	bound = false
end

local function apply()
	local t = os.clock()
	local amp = 0
	for i = #live, 1, -1 do
		local s = live[i]
		local k = (t - s[1]) / s[3]
		if k >= 1 then
			table.remove(live, i)
		else
			amp += s[2] * (1 - k) ^ 2
		end
	end
	if amp <= 0 then
		if #live == 0 then unbind() end
		return
	end
	local cam = workspace.CurrentCamera
	if not cam then return end
	amp = math.min(amp, MAX)
	local n = math.noise
	before = cam.CFrame
	cam.CFrame = cam.CFrame * CFrame.new(n(t * FREQ, 1.3) * amp * POS, n(t * FREQ, 2.7) * amp * POS, 0)
		* CFrame.Angles(n(t * FREQ, 4.1) * amp * ANG, n(t * FREQ, 5.9) * amp * ANG, n(t * FREQ * 0.8, 7.3) * amp * ANG)
	after = cam.CFrame
end

function CameraShake.add(amp: number, dur: number)
	if amp <= 0 or dur <= 0 or not VisualSettings.Get("CameraShake") then return end
	if #live >= 16 then table.remove(live, 1) end
	table.insert(live, { os.clock(), amp, dur })
	if bound then return end
	bound = true
	RunService:BindToRenderStep("KFF_CameraShakeUndo", Enum.RenderPriority.Camera.Value - 1, undo)
	RunService:BindToRenderStep("KFF_CameraShake", Enum.RenderPriority.Camera.Value + 2, apply)
end

function CameraShake.near(pos: Vector3, radius: number, amp: number, dur: number)
	local char = Players.LocalPlayer.Character
	local root = char and char:FindFirstChild("HumanoidRootPart") :: BasePart?
	if not root then return end
	local d = (root.Position - pos).Magnitude
	if d < radius then CameraShake.add(amp * (1 - d / radius * 0.7), dur) end
end

return CameraShake
