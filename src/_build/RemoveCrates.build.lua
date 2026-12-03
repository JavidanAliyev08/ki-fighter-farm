-- Crate sistemindən qalan obyektləri təmizləyir (idempotent, edit rejimdə bir dəfə işləyir).
-- Plot.Pads-ı orijinal map dəyərlərinə qaytarır (FighterStands.build onları gizlətmişdi):
--   Pad: Transparency 0, CanCollide/CanQuery/CanTouch true; Edge: Transparency 0, CanCollide false; SurfaceGui Enabled.
return function()
	local plots = workspace:FindFirstChild("Plots")
	for _, plot in ipairs(plots and plots:GetChildren() or {}) do
		local stand = plot:FindFirstChild("FighterStand")
		if stand then
			stand:Destroy()
		end
		local pads = plot:FindFirstChild("Pads")
		for _, d in ipairs(pads and pads:GetDescendants() or {}) do
			if d:IsA("BasePart") then
				d.Transparency = 0
				d.CanCollide = d.Name ~= "Edge"
				d.CanQuery = true
				d.CanTouch = true
			elseif d:IsA("SurfaceGui") then
				d.Enabled = true
			end
		end
	end
	local fighters = game:GetService("ReplicatedStorage"):FindFirstChild("Fighters")
	if fighters then
		fighters:Destroy()
	end
	print("[RemoveCrates] crate qalıqları təmizləndi, Pads bərpa olundu")
end
