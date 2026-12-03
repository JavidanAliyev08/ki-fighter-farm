-- Studio-da qalmış KÖHNƏ GameServer və ClientUI-ni silir (src-managed versiyaları ilə əvəz olunacaq).
-- "src-managed" işarəsi olan skriptlərə toxunmur. İdempotentdir.
return function()
	local targets = {
		{ game:GetService("ServerScriptService"), "GameServer" },
		{ game:GetService("StarterPlayer").StarterPlayerScripts, "ClientUI" },
	}
	for _, t in ipairs(targets) do
		local s = t[1]:FindFirstChild(t[2])
		if s and s:IsA("LuaSourceContainer") and not s.Source:find("src-managed", 1, true) then
			s:Destroy()
			print("[RetireCapsule] köhnə " .. t[2] .. " silindi")
		end
	end
end
