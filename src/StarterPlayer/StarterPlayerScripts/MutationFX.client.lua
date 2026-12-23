-- LocalScript: StarterPlayer/StarterPlayerScripts/MutationFX
-- Pad fighterinin mutasiyası (server FarmLife -> pad Fighter folder attr "Mut"): başın üstündə etiket + rəngli hissəciklər + işıq.
-- Yeni mutasiya gələndə partlayış. VisualSettings FxAllowed (MyFX / OtherFX) nəzərə alınır. Hamısı lokal, server heç nə qurmur.
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Shared = ReplicatedStorage:WaitForChild("Shared")
local C = require(Shared:WaitForChild("FarmLifeConfig"))
local VisualSettings = require(Shared:WaitForChild("VisualSettings"))
local Vfx = require(Shared:WaitForChild("Vfx"))

local plots = workspace:WaitForChild("Plots", 60)
if not plots then return end

local FX_NAME = "KFF_MutFX"

local function clear(holder: Instance)
	local old = holder:FindFirstChild(FX_NAME)
	if old then old:Destroy() end
end

local function build(holder: Instance, burst: boolean)
	clear(holder)
	local ids = C.ParseMuts(holder:GetAttribute("Mut") or "")
	if #ids == 0 then return end
	local muts = {}
	local best = nil
	for _, id in ipairs(ids) do
		local m = C.MutById[id]
		if m then
			table.insert(muts, m)
			if not best or m.mult > best.mult then best = m end
		end
	end
	if not best then return end
	local model = holder:FindFirstChildWhichIsA("Model")
	if not model or not VisualSettings.FxAllowed(holder) then return end
	local cf, size = model:GetBoundingBox()
	local anchor = Instance.new("Part")
	anchor.Name = FX_NAME
	anchor.Anchored, anchor.CanCollide, anchor.CanQuery, anchor.CanTouch, anchor.CastShadow = true, false, false, false, false
	anchor.Transparency = 1
	anchor.Size = Vector3.new(size.X * 0.85, size.Y * 0.92, size.Z * 0.85)
	anchor.CFrame = CFrame.new(cf.Position)
	for _, m in ipairs(muts) do
		local pe = Instance.new("ParticleEmitter")
		pe.Texture = "rbxasset://textures/particles/sparkles_main.dds"
		pe.Color = ColorSequence.new(m.color)
		pe.LightEmission = 0.75
		pe.Size = NumberSequence.new({ NumberSequenceKeypoint.new(0, 0.36), NumberSequenceKeypoint.new(1, 0) })
		pe.Transparency = NumberSequence.new(0.1, 1)
		pe.Lifetime = NumberRange.new(1, 1.6)
		pe.Rate = math.max(5, math.floor((6 + m.order * 2) / math.max(1, #muts * 0.65)))
		pe.Speed = NumberRange.new(0.6, 1.5)
		pe.SpreadAngle = Vector2.new(180, 180)
		pe.Acceleration = Vector3.new(0, 1.5, 0)
		pe.Shape = Enum.ParticleEmitterShape.Box
		pe.ShapeStyle = Enum.ParticleEmitterShapeStyle.Volume
		pe.Parent = anchor
	end
	local light = Instance.new("PointLight")
	light.Color = best.color
	light.Range = 8 + best.order + (#muts - 1) * 2
	light.Brightness = 0.85 + (#muts - 1) * 0.25
	light.Shadows = false
	light.Parent = anchor
	local bb = Instance.new("BillboardGui")
	bb.Size = UDim2.fromOffset(#muts > 1 and 185 or 145, 26)
	bb.StudsOffsetWorldSpace = Vector3.new(0, size.Y / 2 + 1.6, 0)
	bb.MaxDistance = 75
	bb.LightInfluence = 0
	local l = Instance.new("TextLabel")
	l.BackgroundTransparency = 1
	l.Size = UDim2.fromScale(1, 1)
	l.Font = Enum.Font.FredokaOne
	l.TextScaled = true
	l.TextColor3 = best.color
	if #muts == 1 then
		l.Text = best.icon .. " " .. string.upper(best.name) .. " x" .. best.mult
	else
		local icons = {}
		for _, m in ipairs(muts) do table.insert(icons, m.icon) end
		l.Text = table.concat(icons, "") .. string.format(" %d-STACK x%.2g", #muts, C.MutMult(ids))
	end
	local st = Instance.new("UIStroke"); st.Thickness = 2; st.Color = Color3.fromRGB(15, 12, 25); st.Parent = l
	l.Parent = bb
	bb.Parent = anchor
	anchor.Parent = holder
	if burst then
		pcall(Vfx.burst, "spark", cf.Position, best.color, 26, 1.45)
		pcall(Vfx.ring, CFrame.new(cf.Position) * CFrame.Angles(math.rad(90), 0, 0), best.color, size.Y * 0.85, 0.7, 0.6)
		pcall(Vfx.light, cf.Position, best.color, 18, 3, 0.6)
	end
end

local watched = setmetatable({}, { __mode = "k" })
local function watch(holder: Instance)
	if watched[holder] or holder.Name ~= "Fighter" or not holder:IsA("Folder") then return end
	watched[holder] = true
	holder:GetAttributeChangedSignal("Mut"):Connect(function() build(holder, true) end)
	-- model bir az sonra gələ bilər (patch / replikasiya)
	holder.ChildAdded:Connect(function(c)
		if c:IsA("Model") and holder:GetAttribute("Mut") then task.defer(build, holder, false) end
	end)
	if holder:GetAttribute("Mut") then task.defer(build, holder, false) end
end

for _, d in ipairs(plots:GetDescendants()) do watch(d) end
plots.DescendantAdded:Connect(watch)

-- ayar dəyişəndə (MyFX / OtherFX) hamısını yenidən qur
task.spawn(function()
	local last = ""
	while true do
		task.wait(2)
		local sig = tostring(VisualSettings.Get("MyFX")) .. tostring(VisualSettings.Get("OtherFX"))
		if sig ~= last then
			last = sig
			for holder in pairs(watched) do
				if holder.Parent then build(holder, false) end
			end
		end
	end
end)
