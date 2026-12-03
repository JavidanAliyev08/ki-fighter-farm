-- GameConfig.Upgrades-ə "Walk Speed" upgrade-ini əlavə edir (GameConfig yalnız Studio-dadır, src-də deyil).
-- Upgrades pəncərəsi (ClientUI) və alış (GameServer Actions.BuyUpgrade) Config.Upgrades-dən avtomatik işləyir.
-- Sürəti SpeedService (ServerScriptService/Modules) tətbiq edir. İdempotent: artıq varsa heç nə etmir.
return function()
	local gc = game:GetService("ReplicatedStorage"):WaitForChild("Shared"):FindFirstChild("GameConfig")
	if not gc then
		warn("[WalkSpeedUpgrade] ReplicatedStorage.Shared.GameConfig tapılmadı")
		return
	end
	local src = gc.Source
	if src:find('key = "Speed"', 1, true) then
		print("[WalkSpeedUpgrade] artıq var, dəyişiklik yoxdur")
		return
	end
	local anchor = 'desc = "-2% capsule prices each level" },'
	local _, e = src:find(anchor, 1, true)
	if not e then
		warn("[WalkSpeedUpgrade] Capsule Discount sətri tapılmadı, GameConfig dəyişdirilmədi")
		return
	end
	local entry = "\n\t{ key = \"Speed\",    name = \"Walk Speed\",       icon = \"👟\", color = Color3.fromRGB(255, 120, 200), per = 0.10, max = 15, base = 800,  growth = 1.6,"
		.. "\n\t  desc = \"+10% walk speed each level\" },"
	gc.Source = src:sub(1, e) .. entry .. src:sub(e + 1)
	print("[WalkSpeedUpgrade] GameConfig-ə Walk Speed əlavə olundu")
end
