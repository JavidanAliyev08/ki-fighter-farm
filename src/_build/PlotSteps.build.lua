-- Hər plotun girişinə (Base-in -Z tərəfi, yolun X -6..6 hissəsi) pilləkən əlavə edir.
-- workspace.Plots.Plot1..8 -> Plot.EntranceSteps (idempotent: köhnəsini silir).
-- ModuleScript (src/_build/PlotSteps.build.lua), plugin tərəfindən bir dəfə edit modunda işə düşür.

local STEP_W = 12          -- yolun eni (X -6..6)
local STEP_DEPTH = 1.5     -- hər pilləkənin dərinliyi (Z)
local MAX_RISER = 1        -- pillə hündürlüyü (humanoid rahat çıxsın)
local COLOR = Color3.fromRGB(150, 150, 158)

local function buildPlot(plot: Model)
	local base = plot:FindFirstChild("Base") :: BasePart?
	if not base then return end

	local old = plot:FindFirstChild("EntranceSteps")
	if old then old:Destroy() end

	local bcf = base.CFrame
	local frontZ = -base.Size.Z / 2 -- giriş tərəfi (lokal -Z)
	local topL = base.Size.Y / 2 -- Base üstü (lokal Y)

	-- giriş qarşısında yerin səviyyəsi (Base üstündən aşağı raycast)
	local probe = bcf:PointToWorldSpace(Vector3.new(0, topL + 0.5, frontZ - 4))
	local params = RaycastParams.new()
	params.FilterType = Enum.RaycastFilterType.Exclude
	params.FilterDescendantsInstances = { base }
	local hit = workspace:Raycast(probe, Vector3.new(0, -40, 0), params)
	local groundL = hit and bcf:PointToObjectSpace(hit.Position).Y or (-base.Size.Y / 2)

	local rise = topL - groundL
	if rise <= 0.2 then return end

	local n = math.max(2, math.ceil(rise / MAX_RISER))
	local riser = rise / n
	local bottomL = groundL - 2 -- yerin altına batırılır (boşluq qalmasın)

	local model = Instance.new("Model")
	model.Name = "EntranceSteps"
	for k = 1, n do
		local topK = topL - k * riser
		local h = topK - bottomL
		local zc = frontZ - (k - 0.5) * STEP_DEPTH
		local p = Instance.new("Part")
		p.Name = "Step" .. k
		p.Anchored = true
		p.Size = Vector3.new(STEP_W, h, STEP_DEPTH)
		p.CFrame = bcf * CFrame.new(0, (topK + bottomL) / 2, zc)
		p.Color = COLOR
		p.Material = Enum.Material.Slate
		p.TopSurface = Enum.SurfaceType.Smooth
		p.BottomSurface = Enum.SurfaceType.Smooth
		p.Parent = model
	end
	model.Parent = plot
end

return function()
	local plots = workspace:FindFirstChild("Plots")
	if not plots then
		warn("[PlotSteps] workspace.Plots tapılmadı")
		return
	end
	for _, plot in ipairs(plots:GetChildren()) do
		if plot:IsA("Model") then buildPlot(plot) end
	end
	print("[PlotSteps] Plotların girişinə pilləkən əlavə olundu")
end
