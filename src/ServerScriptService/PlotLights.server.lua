-- Script: ServerScriptService/PlotLights (yalnız server, runtime)
-- workspace.Plots içindəki fənər (LanternLight) işıqlarını azaldır. Xəritə faylı dəyişmir.
local Workspace = game:GetService("Workspace")

local BRIGHTNESS = 0.3
local RANGE = 12
local LANTERN_PREFIX = "Lantern"

local function dim(obj: Instance)
	if not obj:IsA("PointLight") then return end
	local parent = obj.Parent
	if not parent or string.sub(parent.Name, 1, #LANTERN_PREFIX) ~= LANTERN_PREFIX then return end
	obj.Brightness = BRIGHTNESS
	obj.Range = RANGE
end

local plots = Workspace:WaitForChild("Plots")
for _, d in ipairs(plots:GetDescendants()) do
	dim(d)
end
plots.DescendantAdded:Connect(function(d)
	task.defer(dim, d)
end)
