-- ModuleScript: ReplicatedStorage/Shared/SpiritBombConfig
-- Spirit Bomb (Genki Dama): boss döyüşündəki oyunçu (Broly / Goku Black) G ilə başladır, SERVERDƏKİ HƏR KƏS
-- 🙌 düyməsi (və ya G) ilə enerji verir. Metr `window` saniyədə dolsa boss maxHP × damage zərər alır, verənlər Ki alır.
-- Server: SpiritBomb.server.lua, client: SpiritBombUI.client.lua. Vəziyyət: workspace atributları SB_*.
local C = {}

C.Key = Enum.KeyCode.G
C.Window = 40            -- enerji yığmaq üçün vaxt (saniyə)
C.Cooldown = 240         -- uğurlu / uğursuz Spirit Bomb-dan sonra (saniyə)
C.NeedBase = 25          -- lazım olan enerji = NeedBase + NeedPerPlayer × onlayn oyunçu sayı
C.NeedPerPlayer = 8
C.FighterGive = 2        -- boss döyüşündəki oyunçunun hər "🙌" verdiyi enerji
C.OutsiderGive = 1       -- döyüşdə olmayan oyunçunun verdiyi enerji
C.GiveCooldown = 0.35    -- iki "🙌" arası (spam yox)
C.DamageBase = 0.04      -- bossun maxHP-sinin 4%-i ...
C.DamagePerDonor = 0.01  -- ... + hər fərqli kömək edən oyunçu üçün 1%
C.DamageMax = 0.15       -- ən çox 15%
C.RewardSeconds = 30     -- hər kömək edənə: gəlirin bu qədər saniyəsi (Ki)
C.MinReward = 500
C.FallTime = 2.2         -- kürənin boss-a düşmə müddəti (client görüntüsü, zərər bundan sonra)

function C.Need(online: number): number
	return C.NeedBase + C.NeedPerPlayer * math.max(1, online)
end

function C.Damage(donors: number): number
	return math.min(C.DamageMax, C.DamageBase + C.DamagePerDonor * donors)
end

return C
