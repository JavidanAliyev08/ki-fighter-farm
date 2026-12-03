-- ModuleScript (src/_build/ShrineNoShop.build.lua): edit rejimində bir dəfə işləyir, idempotent.
-- Mərkəzdəki CubeShrine-dakı "Open Cube Shop" prompt-unu (workspace.CubeShrine.ShopPrompt.OpenShop) silir.
-- Shrine-in işığı və görünüşü qalır, sadəcə dekorativ işıqdır. Kapsul mağazası Menu / Capsule Market-dən açılır.
return function()
	local shrine = workspace:FindFirstChild("CubeShrine")
	if not shrine then
		warn("[ShrineNoShop] workspace.CubeShrine tapılmadı")
		return
	end
	local removed = 0
	for _, d in ipairs(shrine:GetDescendants()) do
		if d:IsA("ProximityPrompt") then
			d:Destroy()
			removed += 1
		end
	end
	print(("[ShrineNoShop] CubeShrine-dan %d prompt silindi (işıq qalır)"):format(removed))
end
