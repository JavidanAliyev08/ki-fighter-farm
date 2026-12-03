-- Konveyer crate animasiyası (yalnız görüntü). Server crate-i mərkəzə qoyur və
-- Phase/PhaseTime atributlarını yazır; burada hər kadr local olaraq hərəkət etdirilir.
--   Arrive: maşından fırlanaraq, böyüyərək mərkəzə gəlir, yerə enəndə partlayış
--   Idle:   mərkəzdə yavaş fırlanır və yuxarı-aşağı üzür
--   Leave:  lentin sonuna sürüşüb düşür və yox olur
--   Bought: yuxarı qalxır, böyüyür, parıldayıb yox olur
local CollectionService = game:GetService("CollectionService")
local RunService = game:GetService("RunService")
local TweenService = game:GetService("TweenService")

local TAG = "ConveyorCrate"
local tracked = {} -- [Model] = info

local function easeOutCubic(t)
	return 1 - (1 - t) ^ 3
end

local function easeOutBack(t)
	local c1 = 1.70158
	local c3 = c1 + 1
	return 1 + c3 * (t - 1) ^ 3 + c1 * (t - 1) ^ 2
end

local function burst(model: Model, count: number)
	local body = model.PrimaryPart
	local emitter = body and body:FindFirstChild("Burst")
	if emitter then
		emitter:Emit(count)
	end
end

local function flash(model: Model, size: number)
	local body = model.PrimaryPart
	if not body then
		return
	end
	local light = body:FindFirstChildOfClass("PointLight")
	local ball = Instance.new("Part")
	ball.Shape = Enum.PartType.Ball
	ball.Anchored = true
	ball.CanCollide = false
	ball.CanQuery = false
	ball.CanTouch = false
	ball.CastShadow = false
	ball.Material = Enum.Material.Neon
	ball.Color = light and light.Color or Color3.new(1, 1, 1)
	ball.Transparency = 0.3
	ball.Size = Vector3.one
	ball.CFrame = body.CFrame
	ball.Parent = workspace
	local tween = TweenService:Create(ball, TweenInfo.new(0.4, Enum.EasingStyle.Quad, Enum.EasingDirection.Out), {
		Size = Vector3.one * size,
		Transparency = 1,
	})
	tween:Play()
	tween.Completed:Once(function()
		ball:Destroy()
	end)
end

local function track(model: Instance)
	if tracked[model] or not model:IsA("Model") then
		return
	end
	local info = { landed = model:GetAttribute("Phase") ~= "Arrive", bought = false, scale = 1, yaw = 0, yaw0 = 0, phase = nil, trans = {} }
	for _, d in ipairs(model:GetDescendants()) do
		if d:IsA("BasePart") then
			info.trans[d] = d.Transparency
		end
	end
	tracked[model] = info
end

local function setAlpha(model: Model, info, alpha: number)
	for p, base in pairs(info.trans) do
		if p.Parent then
			p.Transparency = base + (1 - base) * alpha
		end
	end
end

local function setGuisVisible(model: Model, visible: boolean)
	for _, d in ipairs(model:GetDescendants()) do
		if d:IsA("BillboardGui") or d:IsA("SurfaceGui") then
			d.Enabled = visible
		end
	end
end

for _, m in ipairs(CollectionService:GetTagged(TAG)) do
	track(m)
end
CollectionService:GetInstanceAddedSignal(TAG):Connect(track)
CollectionService:GetInstanceRemovedSignal(TAG):Connect(function(m)
	tracked[m] = nil
end)

RunService.RenderStepped:Connect(function()
	local t = workspace:GetServerTimeNow()
	for model, info in pairs(tracked) do
		if not model.Parent then
			tracked[model] = nil
			continue
		end
		local body = model.PrimaryPart
		local s0 = model:GetAttribute("StartPos")
		local c = model:GetAttribute("CenterPos")
		local e = model:GetAttribute("EndPos")
		if not (body and s0 and c and e) then
			continue
		end

		local phase = model:GetAttribute("Phase")
		local pt = model:GetAttribute("PhaseTime") or t
		if phase ~= info.phase then
			info.phase = phase
			info.yaw0 = info.yaw
			if phase == "Leave" or phase == "Bought" then
				setGuisVisible(model, false)
			end
		end

		local dir = (e - s0).Unit
		local pos, scale, yaw, alpha = c, 1, 0, 0

		if phase == "Arrive" then
			local travel = model:GetAttribute("Travel") or 2
			local k = math.clamp((t - pt) / travel, 0, 1)
			local ek = easeOutCubic(k)
			pos = s0:Lerp(c, ek) + Vector3.new(0, math.sin(k * math.pi) * 1.5, 0)
			scale = 0.2 + 0.8 * easeOutBack(math.clamp(k * 2, 0, 1))
			yaw = (1 - ek) * math.pi * 4
			if k >= 1 and not info.landed then
				info.landed = true
				burst(model, 30)
				flash(model, 10)
			end
		elseif phase == "Idle" then
			if not info.landed then
				info.landed = true
				burst(model, 30)
				flash(model, 10)
			end
			local it = t - pt
			pos = c + Vector3.new(0, 0.4 * math.sin(it * 2.4), 0)
			yaw = it * 0.9
			scale = 1 + 0.1 * math.sin(math.clamp(it / 0.3, 0, 1) * math.pi)
		elseif phase == "Leave" then
			local lt = math.clamp((t - pt) / (model:GetAttribute("LeaveTime") or 1), 0, 1)
			local k = lt * lt
			pos = c:Lerp(e, k) - Vector3.new(0, 4 * k * k, 0)
			scale = 1 - 0.7 * k
			yaw = info.yaw0 + lt * 3
			alpha = math.clamp((lt - 0.5) * 2, 0, 1)
		elseif phase == "Bought" then
			local bt = math.clamp((t - pt) / 0.8, 0, 1)
			if not info.bought then
				info.bought = true
				burst(model, 45)
				flash(model, 14)
			end
			pos = c + Vector3.new(0, 7 * easeOutCubic(bt), 0)
			scale = 1 + 0.5 * bt
			yaw = info.yaw0 + bt * 10
			alpha = bt
		end

		info.yaw = yaw
		scale = math.max(scale, 0.05)
		if math.abs(scale - info.scale) > 0.002 then
			info.scale = scale
			model:ScaleTo(scale)
		end
		model:PivotTo(CFrame.lookAt(pos, pos + dir) * CFrame.Angles(0, yaw, 0))
		if alpha > 0 then
			setAlpha(model, info, alpha)
		end
	end
end)
