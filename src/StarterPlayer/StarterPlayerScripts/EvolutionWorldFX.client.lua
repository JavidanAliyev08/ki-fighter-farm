-- LocalScript: StarterPlayerScripts/EvolutionWorldFX
-- 1) Başqa oyunçu yaxında evolve edəndə (Remotes.EvolutionWorld { evo, pos, who }): güc yığımı, işıq sütunu, partlayış, ad yazısı.
--    Vaxtı evolve edənin kinematikası ilə eynidir (EvolutionCutscene: 1.4 yığım, 5.6 partlayış).
-- 2) Evolve olmuş pad fighteri (Fighter folder attr EvoId / EvoStars): ayaq altından qalxan yüngül aura, ulduz sayına görə sıx.
-- VisualSettings (MyFX / OtherFX) nəzərə alınır. Hamısı lokaldır.
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local TweenService = game:GetService("TweenService")
local Debris = game:GetService("Debris")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Config = require(Shared:WaitForChild("GameConfig"))
local EvolutionConfig = require(Shared:WaitForChild("EvolutionConfig"))
local VisualSettings = require(Shared:WaitForChild("VisualSettings"))
local Vfx = require(Shared:WaitForChild("Vfx"))
local CameraShake = require(Shared:WaitForChild("CameraShake"))

local V = Vector3.new

local function ghost(name: string): Part
	local p = Instance.new("Part")
	p.Name = name
	p.Anchored, p.CanCollide, p.CanQuery, p.CanTouch, p.CastShadow = true, false, false, false, false
	p.TopSurface, p.BottomSurface = Enum.SurfaceType.Smooth, Enum.SurfaceType.Smooth
	return p
end

---------------------------------------------------------------- 1. yaxındakı oyunçunun evolution-u
local function show(d)
	local evo = EvolutionConfig.ById[d.evo]
	if not evo or typeof(d.pos) ~= "Vector3" or not VisualSettings.Get("OtherFX") then return end
	local color = evo.color
	local params = RaycastParams.new()
	params.FilterType = Enum.RaycastFilterType.Exclude
	params.RespectCanCollide = true
	local hit = workspace:Raycast(d.pos, V(0, -30, 0), params)
	local feet = hit and hit.Position or d.pos - V(0, 3, 0)

	local pillar = ghost("KFF_EvoPillar")
	pillar.Shape = Enum.PartType.Cylinder
	pillar.Material = Enum.Material.Neon
	pillar.Color = color
	pillar.Transparency = 1
	pillar.Size = V(180, 0.4, 0.4)
	pillar.CFrame = CFrame.new(feet + V(0, 90, 0)) * CFrame.Angles(0, 0, math.pi / 2)
	pillar.Parent = workspace
	Debris:AddItem(pillar, 12)

	task.wait(1.4)
	for i = 1, 6 do -- yığım: tezləşən halqalar
		Vfx.groundRing(feet + V(0, 0.2, 0), color, 5 + i, 0.6)
		Vfx.burst("ember", feet + V(0, 0.5, 0), color, 5 + i, 1)
		if i == 4 then
			TweenService:Create(pillar, TweenInfo.new(1.6, Enum.EasingStyle.Quad, Enum.EasingDirection.In), { Transparency = 0.45, Size = V(180, 3.5, 3.5) }):Play()
		end
		task.wait(0.7)
	end

	Vfx.blast(feet + V(0, 0.2, 0), color, 28)
	Vfx.impact(feet + V(0, 4, 0), color, 1)
	Vfx.light(feet + V(0, 6, 0), color, 50, 6, 1)
	CameraShake.near(feet, 90, 1, 0.6)
	TweenService:Create(pillar, TweenInfo.new(1.4), { Transparency = 1, Size = V(180, 9, 9) }):Play()

	local bb = Instance.new("BillboardGui")
	bb.Size = UDim2.fromOffset(280, 46)
	bb.StudsOffsetWorldSpace = V(0, -78, 0) -- sütunun mərkəzi 90 stud yuxarıdadır
	bb.MaxDistance = 260
	bb.LightInfluence = 0
	local l = Instance.new("TextLabel")
	l.BackgroundTransparency = 1
	l.Size = UDim2.fromScale(1, 1)
	l.Font = Enum.Font.FredokaOne
	l.TextScaled = true
	l.TextColor3 = color:Lerp(Color3.new(1, 1, 1), 0.3)
	local def = Config.FighterById[evo.to]
	l.Text = tostring(d.who) .. " evolved\n" .. (def and def.name or evo.to)
	local st = Instance.new("UIStroke")
	st.Thickness = 2
	st.Parent = l
	l.Parent = bb
	bb.Parent = pillar
	task.wait(3.5)
	TweenService:Create(l, TweenInfo.new(0.8), { TextTransparency = 1 }):Play()
	TweenService:Create(st, TweenInfo.new(0.8), { Transparency = 1 }):Play()
end

task.spawn(function()
	local ev = ReplicatedStorage:WaitForChild("Remotes"):WaitForChild("EvolutionWorld", 60)
	if ev then
		ev.OnClientEvent:Connect(function(d)
			if type(d) == "table" then show(d) end
		end)
	end
end)

---------------------------------------------------------------- 2. pad aurası
local plots = workspace:WaitForChild("Plots", 60)
if not plots then return end

local NAME = "KFF_EvoAura"

local function build(holder: Instance)
	local old = holder:FindFirstChild(NAME)
	if old then old:Destroy() end
	local stars = tonumber(holder:GetAttribute("EvoStars")) or 0
	local evo = EvolutionConfig.ByTo[holder:GetAttribute("EvoId") or ""]
	local model = holder:FindFirstChildWhichIsA("Model")
	if stars < 1 or not evo or not model or not VisualSettings.FxAllowed(holder) then return end
	local cf, size = model:GetBoundingBox()
	local p = ghost(NAME)
	p.Transparency = 1
	p.Size = V(4.5, 0.2, 4.5)
	p.CFrame = CFrame.new(cf.Position - V(0, size.Y / 2 - 0.2, 0))
	local e = Instance.new("ParticleEmitter")
	e.Texture = "rbxasset://textures/particles/sparkles_main.dds"
	e.Color = ColorSequence.new(evo.color, Color3.new(1, 1, 1))
	e.LightEmission = 0.8
	e.Size = NumberSequence.new({ NumberSequenceKeypoint.new(0, 0), NumberSequenceKeypoint.new(0.2, 0.3), NumberSequenceKeypoint.new(1, 0) })
	e.Transparency = NumberSequence.new(0.25, 1)
	e.Lifetime = NumberRange.new(1.1, 1.8)
	e.Speed = NumberRange.new(1.5, 3)
	e.Rate = (Vfx.low() and 2 or 4) * stars
	e.EmissionDirection = Enum.NormalId.Top
	e.Shape = Enum.ParticleEmitterShape.Cylinder
	e.ShapeStyle = Enum.ParticleEmitterShapeStyle.Surface
	e.Parent = p
	p.Parent = holder
end

local watched = setmetatable({}, { __mode = "k" })
local function watch(holder: Instance)
	if watched[holder] or holder.Name ~= "Fighter" or not holder:IsA("Folder") then return end
	watched[holder] = true
	holder:GetAttributeChangedSignal("EvoStars"):Connect(function() build(holder) end)
	holder.ChildAdded:Connect(function(c)
		if c:IsA("Model") and holder:GetAttribute("EvoStars") then task.defer(build, holder) end
	end)
	if holder:GetAttribute("EvoStars") then task.defer(build, holder) end
end
for _, d in ipairs(plots:GetDescendants()) do watch(d) end
plots.DescendantAdded:Connect(watch)

VisualSettings.Changed:Connect(function(key: string)
	if key ~= "MyFX" and key ~= "OtherFX" and key ~= "OtherFighters" then return end
	for holder in pairs(watched) do
		if holder.Parent then build(holder) end
	end
end)
