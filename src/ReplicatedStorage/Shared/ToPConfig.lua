-- ModuleScript: ReplicatedStorage/Shared/ToPConfig
-- Tournament of Power (ring-out): Tenkaichi Budokai meydançasındakı prompt ilə qeydiyyat, sonra hamı göydəki dağılmış
-- səhnəyə (workspace.TournamentOfPower, _build/TournamentOfPower.build.lua) aparılır. Klik = zərbə (itələmə).
-- Səhnədən düşən (Y < stage - FallDepth) çıxır. Sonda qalanlar qalibdir. Pride Trooper botları boş yerləri doldurur.
-- Server: ToPServer.server.lua, client: ToP.client.lua. Uçuş burada işləmir (FlightConfig zonası yoxdur).
local C = {}

C.Origin = Vector3.new(-2600, 900, -2600) -- səhnə mərkəzi (digər arenalardan uzaq)
C.StageRadius = 64
C.FallDepth = 25

C.Interval = 600      -- hər 10 dəqiqədən bir turnir
C.FirstDelay = 120
C.SignupTime = 45     -- qeydiyyat açıq qalır
C.MatchTime = 120     -- döyüş müddəti
C.MinFighters = 6     -- oyunçu az olsa botlar bu sayı tamamlayır
C.MaxBots = 7

C.Hit = { range = 9, cooldown = 0.45, knock = 78, lift = 28, arc = 0.35 } -- arc = baxış istiqaməti ilə cos həddi
C.Bot = { speed = 18, hitEvery = 1.3, range = 7, knock = 60, lift = 24, hp = 1 }

C.Reward = {
	winSeconds = 180,   -- qalib (sona qədər qalan): gəlirin 3 dəqiqəsi
	koSeconds = 15,     -- hər yıxdığın rəqib üçün əlavə
	joinSeconds = 30,   -- iştirak
	minKi = 1000,
	winShards = 3,      -- Trait Shard (qaliblərə)
}

C.PromptText = "Tournament of Power"

return C
