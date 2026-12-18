-- ModuleScript: ReplicatedStorage/Shared/JointPose (yalnız client)
-- Personaj oynaqlarına prosedur pozaların ortaq qatı. R15 avatarlar artıq Motor6D yox, AnimationConstraint
-- (Avatar Joint Upgrade) ilə gəlir: C0/C1 yazmaq olmaz. Tövsiyə olunan yol: client PreSimulation-da
-- joint.Transform = offset * joint.Transform (Animator.EvaluationThrottled olanda keçilir). Motor6D-də də eyni işləyir.
--
--   JointPose.set(char, layer, jointName, cframe, replace?)  -- replace = animasiyanı əvəz edir (dash/salto/uçuş)
--   JointPose.clear(char, layer, fade?)                       -- qatı sil, oynaqlar animasiyaya qayıdır (replace qatı yumşaq sönür)
--   JointPose.has(char, layer) -> bool
--   JointPose.find(char, jointName) -> AnimationConstraint | Motor6D | nil
-- Oynaq adları R15: Root, Waist, Neck, RightShoulder, LeftShoulder, RightElbow, LeftElbow, RightHip, LeftHip,
--   RightKnee, LeftKnee (R6 adları "Right Shoulder", "RootJoint" ... avtomatik uyğunlaşdırılır).
-- Qatlar: əvvəl replace qatları (qoyulma sırası ilə, çəkiyə görə qarışır), sonra bütün compose qatları eyni sıra ilə vurulur.
-- Replace qatları FADE_IN / FADE_OUT ilə girib-çıxır: uçuşa keçid və enmə sıçrayışsız olur.
local RunService = game:GetService("RunService")

local JointPose = {}

local FADE_IN, FADE_OUT = 0.18, 0.22 -- replace qatları üçün saniyə

local ALIASES = {
	Root = { "Root", "RootJoint" },
	Waist = { "Waist" },
	Neck = { "Neck" },
	RightShoulder = { "RightShoulder", "Right Shoulder" },
	LeftShoulder = { "LeftShoulder", "Left Shoulder" },
	RightElbow = { "RightElbow" },
	LeftElbow = { "LeftElbow" },
	RightHip = { "RightHip", "Right Hip" },
	LeftHip = { "LeftHip", "Left Hip" },
	RightKnee = { "RightKnee" },
	LeftKnee = { "LeftKnee" },
}

local function isJoint(d: Instance): boolean
	return d:IsA("AnimationConstraint") or d:IsA("Motor6D")
end

-- [char] = { joints = {[name]=joint|false}, layers = {[layer]={replace, order, w = çəki 0..1, out = sönmə müddəti, cf={[name]=CFrame}}},
--            sorted = {layer, ...}, rec = {[joint]={written, base}} }
local chars = setmetatable({}, { __mode = "k" })
local order = 0

local function entry(char: Model)
	local e = chars[char]
	if not e then
		e = { joints = {}, layers = {}, rec = {}, rot = setmetatable({}, { __mode = "k" }) }
		chars[char] = e
	end
	return e
end

function JointPose.find(char: Model, name: string): Instance?
	local e = entry(char)
	local j = e.joints[name]
	if j and j.Parent then return j end
	if j == false and os.clock() < (e.retryAt or 0) then return nil end -- tapılmayan oynaq hər kadr axtarılmasın
	j = nil
	for _, n in ALIASES[name] or { name } do
		local d = char:FindFirstChild(n, true)
		if d and isJoint(d) then
			j = d
			break
		end
	end
	e.joints[name] = j or false
	if not j then e.retryAt = os.clock() + 1 end
	return j
end

function JointPose.set(char: Model, layer: string, name: string, cf: CFrame, replace: boolean?)
	if not char then return end
	local e = entry(char)
	local L = e.layers[layer]
	if not L then
		order += 1
		L = { cf = {}, order = order, replace = replace == true, w = replace and 0 or 1 }
		e.layers[layer] = L
		e.sorted = nil
	end
	L.out = nil
	L.cf[name] = cf
end

function JointPose.clear(char: Model?, layer: string, fade: number?)
	local e = char and chars[char]
	local L = e and e.layers[layer]
	if not L or L.out then return end
	local t = fade or (L.replace and FADE_OUT or 0)
	if t > 0 then
		L.out = t
	else
		e.layers[layer] = nil
		e.sorted = nil
	end
end

function JointPose.has(char: Model?, layer: string): boolean
	local e = char and chars[char]
	local L = e and e.layers[layer]
	return L ~= nil and not L.out -- sönməkdə olan qat artıq "yoxdur"
end

local function throttled(e, char: Model): boolean
	local an = e.animator
	if not an or not an.Parent then
		local hum = char:FindFirstChildOfClass("Humanoid")
		an = hum and hum:FindFirstChildOfClass("Animator")
		e.animator = an
	end
	return an ~= nil and an.EvaluationThrottled
end

-- qatları sırala: replace əvvəl, compose sonra, hər biri qoyulma sırası ilə (CFrame vurması sıradan asılıdır)
local function sortLayers(e)
	local list = {}
	for _, L in e.layers do table.insert(list, L) end
	table.sort(list, function(x, y)
		if x.replace ~= y.replace then return x.replace end
		return x.order < y.order
	end)
	e.sorted = list
	return list
end

-- R6 Motor6D-lərin C0-ı döndərilib: pozalar gövdə oxlarında yazıldığı üçün həmin oxa çevrilir (R15-də nil)
local function axes(e, joint): CFrame?
	local rot = e.rot[joint]
	if rot == nil then
		rot = false
		if joint:IsA("Motor6D") then
			local r = joint.C0.Rotation
			if (r.LookVector - CFrame.identity.LookVector).Magnitude > 1e-3 or (r.UpVector - Vector3.yAxis).Magnitude > 1e-3 then rot = r end
		end
		e.rot[joint] = rot
	end
	return rot or nil
end

local active = {} -- hər kadr təkrar istifadə olunur
RunService.PreSimulation:Connect(function(dt)
	for char, e in chars do
		if not char.Parent then
			chars[char] = nil
			continue
		end
		-- çəkilər: yumşaq giriş / çıxış
		for name, L in e.layers do
			if L.out then
				L.w -= dt / L.out
				if L.w <= 0 then
					e.layers[name] = nil
					e.sorted = nil
				end
			elseif L.w < 1 then
				L.w = math.min(1, L.w + dt / FADE_IN)
			end
		end
		local layers = e.sorted or sortLayers(e)
		table.clear(active)
		for _, L in layers do
			for name in L.cf do active[name] = true end
		end
		-- Animator bu kadr hesablamayıbsa oynaqlara toxunmuruq: yazdığımız poza yerində qalır
		if next(active) ~= nil and throttled(e, char) then continue end
		-- qatı qalmayan oynaqları animasiyaya qaytar
		for joint, r in e.rec do
			if not joint.Parent then
				e.rec[joint] = nil
			elseif not active[r.name] then
				if (joint :: any).Transform == r.written then (joint :: any).Transform = r.base end
				e.rec[joint] = nil
			end
		end
		for name in active do
			local joint = JointPose.find(char, name)
			if not joint then continue end
			local r = e.rec[joint]
			local cur = (joint :: any).Transform
			-- Animator bu kadr oynağa yazmayıbsa (animasiya yoxdur), üst-üstə yığılmasın: əvvəlki bazanı götür
			local base = (r and cur == r.written) and r.base or cur
			local result = base
			local rot = axes(e, joint)
			for _, L in layers do
				local cf = L.cf[name]
				if cf then
					if rot then cf = rot:Inverse() * cf * rot end
					local w = L.w
					w = w * w * (3 - 2 * w)
					if L.replace then
						result = w >= 1 and cf or result:Lerp(cf, w)
					else
						result = (w >= 1 and cf or CFrame.identity:Lerp(cf, w)) * result
					end
				end
			end
			;(joint :: any).Transform = result
			if r then
				r.written, r.base = result, base
			else
				e.rec[joint] = { name = name, written = result, base = base }
			end
		end
	end
end)

return JointPose
