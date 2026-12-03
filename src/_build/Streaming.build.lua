-- Map chunk / render bug-ları: StreamingEnabled açıq idi (MinRadius 64, PauseOutsideLoadedArea),
-- uzaq hissələr (plotlar, arena, yard, 2-ci mərtəbə) yüklənmir / itib-görünür, bəzi client skriptlər obyekt tapmırdı.
-- Map kiçikdir (~3-4k part) -> streaming söndürülür, hamısı girişdə tam yüklənir.
-- Söndürmək mümkün olmasa: radius böyüdülür və oyunçu dondurulmur.
-- İdempotent: yalnız fərqli olan dəyərləri dəyişir.
return function()
	local ws = workspace
	local ok, err = pcall(function()
		if ws.StreamingEnabled then
			ws.StreamingEnabled = false
			print("[Streaming] StreamingEnabled = false (bütün map girişdə yüklənir)")
		end
	end)
	if ok and not ws.StreamingEnabled then return end

	warn("[Streaming] StreamingEnabled söndürülə bilmədi (" .. tostring(err) .. ") - radius artırılır")
	pcall(function()
		ws.StreamingIntegrityMode = Enum.StreamingIntegrityMode.Disabled
		ws.StreamingMinRadius = 512
		ws.StreamingTargetRadius = 2048
		ws.StreamingAdaptiveRadius = false
	end)
	-- vacib zonalar həmişə yüklü qalsın
	for _, name in ipairs({ "Plots", "LegendaryArena", "BlackGokuArena", "Expansion", "Cutscenes" }) do
		local m = ws:FindFirstChild(name)
		if m and m:IsA("Model") then
			pcall(function() m.ModelStreamingMode = Enum.ModelStreamingMode.Persistent end)
		end
	end
end
