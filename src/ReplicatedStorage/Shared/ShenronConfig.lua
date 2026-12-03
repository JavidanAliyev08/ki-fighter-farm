-- ModuleScript: ReplicatedStorage/Shared/ShenronConfig
-- 7 Dragon Ball yığılanda Shenron çağırılır və 1 arzu edilir (GameServer Actions.ShenronWish, ShenronUI.client.lua).
-- Black Goku ritualı da 7 top istəyir: oyunçu topları hansına xərcləyəcəyini özü seçir.
local C = {}

C.BallCost = 7
C.Cooldown = 3 * 60 * 60 -- oyunçu başına iki arzu arası (saniyə): 3 saatda 1 arzu

-- id = server açarı (dəyişməyin), qalanı UI üçün
C.Wishes = {
	{ id = "Riches", icon = "💰", name = "Endless Riches", desc = "Ki = 30 minutes of your income", incomeSeconds = 1800, minKi = 50_000,
	  color = Color3.fromRGB(255, 210, 70) },
	{ id = "Capsule", icon = "💊", name = "A Legendary Capsule", desc = "Your best unlocked capsule, free", color = Color3.fromRGB(120, 200, 255) },
	{ id = "Potential", icon = "🔮", name = "Unlock My Potential", desc = "+15 Trait Shards", shards = 15, color = Color3.fromRGB(190, 120, 255) },
	{ id = "Revive", icon = "🫘", name = "Revive My Warriors", desc = "Heal every KO fighter + 5 Senzu Beans", senzu = 5,
	  color = Color3.fromRGB(110, 230, 110) },
}
C.ById = {}
for _, w in ipairs(C.Wishes) do C.ById[w.id] = w end

C.EffectTime = 9 -- client: Shenron görünüşünün müddəti

return C
