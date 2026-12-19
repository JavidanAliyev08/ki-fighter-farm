-- Script: ServerScriptService/RemoveKiosks
-- Capsule Market-in 8 kapsul kiosku (Workspace...CapsuleMarket.Kiosks) oyundan çıxarılıb.
-- _build/RetireKiosks.build.lua onları edit rejimində xəritədən silir; bu skript eyni şeyi oyun başlayanda edir ki,
-- build Studio-da işləməyibsə də kiosklar oyunda görünməsin. ServerStorage-dəki köhnə nüsxə də silinir.
local market = workspace:FindFirstChild("CapsuleMarket", true)
local kiosks = market and market:FindFirstChild("Kiosks")
if kiosks then
	kiosks:Destroy()
end
local retired = game:GetService("ServerStorage"):FindFirstChild("RetiredCapsuleKiosks")
if retired then
	retired:Destroy()
end
