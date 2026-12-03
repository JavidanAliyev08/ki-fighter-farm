-- ModuleScript: ReplicatedStorage/Shared/BlackGokuConfig
-- "SOS from the future" (Black Goku) boss event-i. Arena: _build/BlackGokuArena.build.lua,
-- server: Modules/BlackGokuService, client: BlackGokuAltar.client.lua + BlackGokuEventButton.client.lua.
local C = {}

C.ArenaName = "BlackGokuArena"
C.BallsRequired = 7         -- ritual üçün lazım olan Dragon Ball sayı (bir oyunçu qoyur, hamı üçün keçərlidir)
C.EnterCooldown = 3         -- GO düyməsi (saniyə)
C.AltarRange = 26           -- server yoxlaması: oyunçu qurbangahın bu məsafəsində olmalıdır
C.BallInterval = 0.35       -- toplar postamentlərə bir-bir qoyulur (saniyə)
C.SummonReset = 180         -- ehtiyat: çağırışdan bu qədər sonra döyüş başlamayıbsa qurbangah sıfırlanır (0 = sıfırlanmır)
C.ArenaRadius = 420        -- bu radiusda kosmos atmosferi (client) / ritualdan sonra krater-ə aparılan oyunçular (server)
C.FightRadius = 330         -- döyüş kraterinin radiusu (kosmos atmosferi + reset-də geri qaytarma); krater ~290 radiusludur
C.CutsceneTime = 50        -- "Zamasu's Wish" cutscene-inin uzunluğu (ZamasuWishCutscene.client.lua); sonra hamı krater-ə

C.Cooldown = 3600          -- çağırışdan sonra növbəti ritual üçün gözləmə (1 saat); boss özü 15 dəq yaşayır (BlackGokuBossConfig.TimeLimit)

C.ConfirmText = "Are you sure you want to summon the Calamity?\n(7 Dragon Balls will be used)"

return C
