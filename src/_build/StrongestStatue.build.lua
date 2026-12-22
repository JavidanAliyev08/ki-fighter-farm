-- Köhnə "Strongest statue" (Shrine arxası) ləğv edildi: yerinə ChampionStatue (_build/ChampionStatue.build.lua) işləyir.
-- Bu build yalnız Studio-da qalmış köhnə modeli və StatueSpot marker-ini silir. İdempotent.
return function()
	for _, name in ipairs({ "StrongestStatue", "StatueSpot" }) do
		local old = workspace:FindFirstChild(name)
		if old then
			old:Destroy()
			print("[StrongestStatue] köhnə " .. name .. " silindi")
		end
	end
end
