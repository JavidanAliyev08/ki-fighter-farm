-- Studio-dakı EventsUI-dən "My Base / Market / Sell" aşağı düymələrini (QuickTravel bölməsi) çıxarır.
-- Event paneli və STRIKE düyməsi qalır. Yalnız bir dəfə işləyir (bölmə artıq yoxdursa heç nə etmir).
return function()
	local sp = game:GetService("StarterPlayer"):FindFirstChild("StarterPlayerScripts")
	local ev = sp and sp:FindFirstChild("EventsUI")
	if not ev then
		warn("[RemoveQuickTravel] EventsUI tapılmadı")
		return
	end
	local src = ev.Source
	local a = src:find("-- quick travel", 1, true)
	local b = src:find("-- big STRIKE button", 1, true)
	if a and b and a < b then
		ev.Source = src:sub(1, a - 1) .. src:sub(b)
		print("[RemoveQuickTravel] My Base / Market / Sell aşağı düymələri çıxarıldı")
	end
end
