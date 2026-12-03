-- GameConfig-də maksimum fighter səviyyəsini 50-dən 60-a qaldırır (GameConfig Studio-dadır, bir dəfəlik yamaq).
return function()
	local gc = game:GetService("ReplicatedStorage"):WaitForChild("Shared"):FindFirstChild("GameConfig")
	if not gc then
		warn("[MaxLevel60] GameConfig tapılmadı")
		return
	end
	local src, n = gc.Source:gsub("Config%.MaxLevel = 50", "Config.MaxLevel = 60", 1)
	if n > 0 then
		gc.Source = src
		print("[MaxLevel60] Config.MaxLevel = 60")
	end
end
