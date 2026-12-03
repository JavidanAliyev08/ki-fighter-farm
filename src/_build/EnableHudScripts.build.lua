-- TravelHud və Notify LocalScript-lərinin Disabled bayrağını söndürür (boz görünüb işə düşmürdülər).
-- İdempotent: artıq aktivdirsə heç nə etmir.
return function()
	local sps = game:GetService("StarterPlayer"):FindFirstChild("StarterPlayerScripts")
	if not sps then
		warn("[EnableHud] StarterPlayerScripts tapılmadı")
		return
	end
	for _, name in ipairs({ "TravelHud", "Notify" }) do
		local s = sps:FindFirstChild(name)
		if s and s:IsA("LocalScript") and s.Disabled then
			s.Disabled = false
			print("[EnableHud] " .. name .. " aktivləşdirildi")
		end
	end
end
