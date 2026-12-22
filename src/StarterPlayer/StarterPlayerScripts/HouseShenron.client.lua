-- LocalScript: StarterPlayerScripts/HouseShenron
-- King Kai evinin (Plot8, "Theme 8") arxasında qıvrılan canlı yaşıl Shenron. Köhnə ilanı əvəz edir.
-- Yalnız client: kameraya yaxın bazalarda qurulur (PC 3, zəif cihaz 1), ən yaxındakı tərpənir
-- (VisualSettings "WorldFX" sönülüdürsə, ağaclar kimi yerində hərəkətsiz qalır).
-- İlan yalnız Studio-dadır (src-də yoxdur): adında "snake" / "serpent" olan hissə / model bazanın evinə yaxındırsa,
-- silinmir, sadəcə bu client-də gizlədilir.
local RunService = game:GetService("RunService")
local Shared = game:GetService("ReplicatedStorage"):WaitForChild("Shared")
local Models = require(Shared:WaitForChild("CalamityModels"))
local VisualSettings = require(Shared:WaitForChild("VisualSettings"))
local Vfx = require(Shared:WaitForChild("Vfx"))

-- Köhnə ilan yalnız Plot8-də idi. Plot1-in damında öz əjdahası var, Plot3-də bədən qayaya girir.
local PLOTS = { Plot8 = true }
-- Yer (Plot.Base lokalı: evin tərəfi +Z, evin mərkəzi Z ~112; Studio-da ölçülüb).
local OFFSET = Vector3.new(0, 2, 139)
local SCALE = 0.44
local RANGE = 380 -- kameradan bu qədər uzaqdakı bazada qurulmur
local SNAKE_RANGE = 120 -- ilan evin bu qədər yaxınlığında axtarılır

local plots = workspace:WaitForChild("Plots")
local folder = Instance.new("Folder")
folder.Name = "KFF_HouseShenron"
folder.Parent = workspace

local spots: { [Instance]: CFrame } = {}
local dragons: { [Instance]: any } = {}

local function spotOf(plot: Instance): CFrame?
	if not PLOTS[plot.Name] then return nil end
	if spots[plot] then return spots[plot] end
	local base = plot:FindFirstChild("Base")
	if not (base and base:IsA("BasePart")) then return nil end
	-- modelin +Z tərəfi həyətə (bazanın -Z tərəfinə) baxır
	spots[plot] = base.CFrame * CFrame.new(OFFSET) * CFrame.Angles(0, math.pi, 0)
	return spots[plot]
end

------------------------------------------------------------------ köhnə ilan
local function isSnake(inst: Instance): boolean
	local n = string.lower(inst.Name)
	return string.find(n, "snake", 1, true) ~= nil or string.find(n, "serpent", 1, true) ~= nil
end

local function hide(d: Instance)
	if d:IsA("BasePart") then
		d.LocalTransparencyModifier = 1
		d.CanCollide = false
		d.CastShadow = false
	elseif d:IsA("Decal") then
		d.LocalTransparencyModifier = 1
	end
end

local function hideSnake(inst: Instance)
	if not (inst:IsA("BasePart") or inst:IsA("Model")) or not isSnake(inst) then return end
	local pos = (inst :: any):GetPivot().Position
	for _, plot in ipairs(plots:GetChildren()) do
		local spot = spotOf(plot)
		if spot and (spot.Position - pos).Magnitude < SNAKE_RANGE then
			hide(inst)
			for _, d in ipairs(inst:GetDescendants()) do hide(d) end
			return
		end
	end
end

for _, d in ipairs(workspace:GetDescendants()) do hideSnake(d) end
workspace.DescendantAdded:Connect(function(d)
	if (d:IsA("BasePart") or d:IsA("Model")) and isSnake(d) then
		task.delay(1, function()
			if d.Parent then hideSnake(d) end
		end)
	end
end)

------------------------------------------------------------------ Shenron
local nearest: any = nil

local function refresh()
	local cam = workspace.CurrentCamera
	if not cam then return end
	local eye = cam.CFrame.Position
	local near = {}
	for _, plot in ipairs(plots:GetChildren()) do
		local spot = spotOf(plot)
		local dist = spot and (spot.Position - eye).Magnitude
		if dist and dist < RANGE then table.insert(near, { plot = plot, spot = spot, dist = dist }) end
	end
	table.sort(near, function(a, b) return a.dist < b.dist end)
	local keep = {}
	for i = 1, math.min(#near, Vfx.low() and 1 or 3) do keep[near[i].plot] = true end
	for plot, d in pairs(dragons) do
		if not keep[plot] then
			d.model:Destroy()
			dragons[plot] = nil
		end
	end
	for _, e in ipairs(near) do
		if keep[e.plot] and not dragons[e.plot] then
			dragons[e.plot] = Models.FarmShenron(e.spot, SCALE, folder)
			break -- bir yoxlamada bir model: kadr donmasın
		end
	end
	nearest = near[1] and dragons[near[1].plot] and { dragon = dragons[near[1].plot], pos = near[1].spot.Position + Vector3.new(0, 36, 0) } or nil
end

task.spawn(function()
	while true do
		refresh()
		task.wait(0.5)
	end
end)

local acc = 0
RunService.Heartbeat:Connect(function(dt)
	acc += dt
	if acc < 1 / 30 then return end
	acc = 0
	if not nearest or not nearest.dragon.model.Parent or not VisualSettings.Get("WorldFX") then return end
	local cam = workspace.CurrentCamera
	-- kameranın arxasındadırsa hesablamırıq
	local to = nearest.pos - cam.CFrame.Position
	if to.Magnitude > 90 and to:Dot(cam.CFrame.LookVector) < 0 then return end
	local t = os.clock()
	nearest.dragon.jaw = 0.12 + 0.1 * math.max(0, math.sin(t * 0.5))
	nearest.dragon.Update(t)
end)
