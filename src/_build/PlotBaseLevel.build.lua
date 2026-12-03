-- workspace.Plots.Plot1..8 Base-lərinin üst səthini eyni hündürlüyə gətirir (ən yüksək Base-ə görə).
-- Plot modelinin bütün uşaqları birlikdə köçürülür (PivotTo), beləliklə plot daxili hissələr (Pads, Conveyor, Sign, Floor2...) yerində qalır.
-- ModuleScript (src/_build/PlotBaseLevel.build.lua), plugin tərəfindən bir dəfə edit modunda işə düşür. Idempotent: artıq düzdürsə heç nə etmir.

local EPS = 0.05 -- bu fərqdən kiçik sapmalar nəzərə alınmır

local function buildPlots()
	local plots = workspace:FindFirstChild("Plots")
	if not plots then
		warn("[PlotBaseLevel] workspace.Plots tapılmadı")
		return
	end

	local entries = {}
	local target = -math.huge
	for _, plot in ipairs(plots:GetChildren()) do
		if plot:IsA("Model") then
			local base = plot:FindFirstChild("Base")
			if base and base:IsA("BasePart") then
				-- Base Y ətrafında fırlanır, ona görə üst səth = Position.Y + Size.Y/2
				local top = base.Position.Y + base.Size.Y / 2
				table.insert(entries, { plot = plot, top = top })
				target = math.max(target, top)
			end
		end
	end

	local moved = 0
	for _, e in ipairs(entries) do
		local dy = target - e.top
		if math.abs(dy) > EPS then
			e.plot:PivotTo(e.plot:GetPivot() + Vector3.new(0, dy, 0))
			moved += 1
		end
	end
	print(("[PlotBaseLevel] %d plot Base-i Y=%.2f səviyyəsinə gətirildi (%d plot köçürüldü)"):format(#entries, target, moved))
end

return buildPlots
