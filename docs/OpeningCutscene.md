# Opening Cutscene — "The Prince's Sacrifice"

Bu, DB-dən ilhamlanmış tribute səhnəsidir. Bütün adlar və replikalar orijinaldır:
- **Kaizar**: şahzadə
- **Rion**: oğlu
- **Selia**: arvadı
- **Gorrum**: canavar

Səhnə 16 plandan ibarətdir, ~57 san çəkir. Köhnə `ReplicatedFirst.LoadingCutscene` silinib, yerinə bu gəlib.

## 1. Fayllar (src → Studio)

| Fayl | Studio | Növ |
|---|---|---|
| `ReplicatedFirst/OpeningCutscene.client.lua` | ReplicatedFirst | LocalScript (girişdə oynadır) |
| `ReplicatedStorage/Shared/OpeningCutsceneConfig.lua` | Shared | ModuleScript (altyazı, event, səs, animasiya id-ləri) |
| `ReplicatedStorage/Shared/Cutscene/OpeningCutscene.lua` | Shared.Cutscene | ModuleScript (rejissor, `play(opts)`) |
| `…/Cutscene/CutsceneCamera.lua` | 〃 | Kamera: Shot Part-ları + TweenService + titrəmə |
| `…/Cutscene/CutsceneFx.lua` | 〃 | VFX event-ləri + ColorCorrection + Bloom |
| `…/Cutscene/CutsceneActors.lua` | 〃 | R15 aktyorlar, animasiya, marker → FX |
| `…/Cutscene/CutsceneAudio.lua` | 〃 | AudioPlayer → Wire → AudioDeviceOutput |
| `…/Cutscene/CutsceneSubtitles.lua` | 〃 | Altyazı |
| `_build/OpeningCutscene.build.lua` | (edit build) | Səhnəni, aktyorları və 16 kamera Part-ını qurur |

Test üçün iki yol var:
- **Admin Panel**: "Opening cutscene" bölməsində "▶ Play opening (only you)" düyməsi.
- **Konsol**: `require(game.ReplicatedStorage.Shared.Cutscene.OpeningCutscene).play({ startShot = 10 })`

## 2. Studio-da qovluq strukturu

```
Workspace
├─ OpeningSet (Model, Y=2500, oyunçular görmür)
│  ├─ Origin          (görünməz Part, bütün yerlər buna nisbətən)
│  ├─ Crater          (hər build-də yenidən qurulur)
│  └─ Actors
│     ├─ Kaizar  (R15, HumanoidRootPart Anchored, alında "Mark" Neon Part)
│     ├─ Rion    (R15, scale 0.72)
│     └─ Gorrum  (R15, scale 1.9)
└─ CutsceneShots (Folder)
   ├─ Shot01 … Shot16 (narıncı Part = kameranın başlanğıcı, öndəki üz = baxış istiqaməti)
   │  ├─ End   (göy Part, istəyə bağlı: hərəkətin sonu, yəni push-in / pan / crane)
   │  └─ Focus (çəhrayı top, istəyə bağlı: Orbit mərkəzi)
```

**Shot attribute-ları:**

| Attribute | Mənası |
|---|---|
| `Duration` | Hərəkət müddəti |
| `Hold` | Hərəkətdən sonra dayanma müddəti |
| `FOV` / `FOVEnd` | Başlanğıc və son FOV |
| `Ease` | Sine, Quad, Back və s. |
| `EaseDir` | In, Out, InOut |
| `Cut` | `false` olsa, əvvəlki kameradan tween edir |
| `Orbit` | Focus ətrafında fırlanma bucağı (dərəcə) |

**Kameranı dəyişmək:**
1. Studio-da Shot və ya End Part-ını seç.
2. View → "Camera to part" ilə bax, ya da Part-ı əllə hərəkət etdir və fırlat.
3. Build sənin dəyişikliyini silmir: yalnız olmayan Shot-ları yaradır.
4. Orijinal vəziyyətə qaytarmaq üçün həmin Shot-u sil və build faylını yenidən saxla.

**Aktyorlar:** öz modelini (geyim, aksesuar) eyni adla `Actors`-a qoya bilərsən. Şərtlər:
- R15 rig olmalıdır.
- `HumanoidRootPart` Anchored olmalıdır.
- Kaizar-ın başında `Mark` adlı Part olmalıdır.

## 3. Animator təlimatı (R15, Animation Editor / Moon Animator)

**Ümumi qaydalar:**
- 30 fps.
- Priority = Action.
- Looped = false, yalnız Stand loop ola bilər.
- Rig `HumanoidRootPart`-dan hərəkət etmir: yeri kod dəyişir.

**Klipi qoşmaq:**
1. Hazır klipi Upload et.
2. ID-ni `OpeningCutsceneConfig.Animations.<Aktyor>.<Klip>`-ə yaz.
3. Klipdə Marker (Animation Event) olsa, həmin FX event-i animasiyadan gəlir. Config-dəki vaxtı olan event bu halda ötürülür.

| Aktyor.Klip | Plan | Uzunluq | Keyframe-lər (kadr @30fps → poza, easing) | Marker (ad = param) |
|---|---|---|---|---|
| Kaizar.Stand | 3 | 105 | 0: düz dayanış, çiyinlər geri, yumruqlar yanda · 30: baş azca qalxır (Cubic InOut) · 60–105: nəfəs (sinə ±2°, Sine loop) | `Mark` = `1` @ 15 |
| Kaizar.Regret | 4 | 105 | 0: baş düz · 20: gözlər yumulur, baş 10° aşağı (Cubic Out) · 60: çənə sıxılır, yumruq titrəyir (Bounce, ±1°) · 100: baş yenə qalxır | `Mark` = `0` @ 36 |
| Kaizar.Kneel | 5 | 105 | 0: dayanır · 24: Rionun yanına addım (Linear, 2 addım) · 48: bir dizə çökür, sağ diz yerdə (Cubic Out) · 60–105: Riona baxır | — |
| Kaizar.Touch | 7 | 105 | 0: diz üstə · 18: sağ əl qalxır, şəhadət və orta barmaq düz (Quad Out) · 30: barmaqlar Rionun alnında · 45: əl dayanır · 70: əl geri | `Sleep` @ 30 |
| Kaizar.LookUp | 9 | 105 | 0: ayağa qalxır (Cubic Out) · 30: baş 35° yuxarı, Rionun uçduğu səmaya · 54: kiçik təbəssüm (üz decal yoxdursa baş 3° yana) · 90: gözlər yumulur | `Tear` @ 54 |
| Kaizar.Turn | 10 | 105 | 0: arxası kameraya · 15: Gorruma tərəf 180° dönür (Back Out) · 30: qollar aşağı-yana açılır, yumruqlar sıxılır (Quad Out) · 60–105: əyilib güc yığır | `Charge` = `1` @ 12 |
| Kaizar.Charge | 11 | 105 | 0: güc pozası, dizlər bükük · 15–90: bədən titrəyir (Elastic, ±1.5°) · 54: baş geri atılır, qışqırıq · 90: qollar yana açılır | `Charge` = `2` @ 0, `Shake` = `0.6` @ 54 |
| Kaizar.Release | 13 | 75 | 0: qollar sinədə çarpaz · 45: tam gərginlik · 66: qollar sürətlə yana açılır (Expo Out) | `Charge` = `3` @ 0, `Explosion` @ 72 |
| Rion.Plead | 5 | 105 | 0: dayanır · 15: atasına tərəf addım · 30: əllər yumruqda, döyüş pozası (Back Out) · 60–105: başını yuxarı qaldırıb atasına baxır | — |
| Rion.Sleep | 7 | 105 | 0: təəccüb, baş geri · 30: toxunuş → gözlər yumulur · 45: bədən boşalır, baş yana (Sine Out) · 60–105: havada asılı qalır, qollar aşağı | — |
| Gorrum.Laugh | 2 | 105 | 0: qollar yuxarıda · 10–90: qarnından gülür, çiyinlər yuxarı-aşağı (Sine, 6 dövr) · 100: barmaqla Kaizara işarə edir | — |
| Gorrum.Fear | 12 | 75 | 0: rahat · 6: geri dartılır (Expo Out) · 15: qollar üzünü qoruyur · 30–75: titrəyir | — |

**Marker param-ları:**
- `Charge`: 1, 2 və ya 3 (aura səviyyəsi)
- `Shake`: amplitud (stud)
- `Explosion`, `Sleep`, `Tear`: param lazım deyil
- `Mark`: 1 = yanır, 0 = sönür

## 4. VFX siyahısı (`CutsceneFx.lua`)

| Event | Obyektlər | Əsas parametrlər |
|---|---|---|
| Dust | ParticleEmitter (`smoke_main`) | Rate 14, Lifetime 4–7, Size 6→14, Accel (6,0.4,0), qəhvəyi |
| Mark | Neon Part + PointLight | Qırmızı (255,40,60), Range 6, Brightness 0↔3 |
| Sleep | Neon Ball + PointLight | Göy, Size 0.3→1.6, 1.1 san fade |
| Bubble | ForceField Ball + Trail + PointLight | Size 7 (Back easing), Trail Lifetime 0.6, Range 14 |
| Tear | ParticleEmitter (`sparkles`) | Emit 4, Accel −3 Y, Size 0.18→0 |
| Charge 1 | Aura emitter (`fire_main`, LockedToPart), PointLight, Neon ring, Highlight | Rate 85, Size 2.5→0.4, LightEmission 1, ağ→qızılı. Light Range 18, Bloom 1.3 |
| Charge 2 | + 10 Beam ildırım (0.07 san flicker, CurveSize random) + 12 daş havaya qalxır + sparks | Beam Width 0.25→0.05, Segments 6, göy-ağ |
| Charge 3 | Aura ağ olur, Highlight Fill 0.45, CC Brightness 0.12 | — |
| Explosion | Neon Ball 2→380, ForceField shell 4→440 (3.2 san Quart Out), şok dalğası (Cylinder 600), flash | Bloom Intensity 3 / Size 56 / Threshold 0.5. CC Brightness 0.55, Contrast 0.3. Aktyorlar gizlənir, sonda ekran tam ağ olur |
| Aftermath | Smoke emitter, qızılı "ruh" zərrəsi | CC Saturation −0.55, flash 1.8 san fade |
| Shake | Kamera titrəməsi | Perlin noise, amp × exp(−3.5·t) |

ColorCorrection və Bloom yalnız `workspace.CurrentCamera` altında yaranır, sonda silinir. Lighting-ə toxunulmur.

## 5. Səs siyahısı (`OpeningCutsceneConfig.Audio`, hamısı `id = 0`)

| Açar | Plan | Nə lazımdır |
|---|---|---|
| MusicTension | 1–3 | Alçaq, qaranlıq drone (loop) |
| MusicPiano | 4–9 | Kədərli piano və simlər (loop) |
| MusicEpic | 10–13 | Baraban, xor, gərginlik (loop) |
| MusicSting | 16 | Qısa epik loqo akkordu |
| Wind | 1, 15 | Külək (loop) |
| Laugh | 2 | Canavar gülüşü |
| Ting | 7 | Yumşaq sehr "ting" |
| Whoosh | 8 | Uçuş səsi |
| ChargeHum | 10–13 | Enerji uğultusu (loop) |
| Thunder | 11 | İldırım çatlaması |
| Boom | 14 | Böyük partlayış (bass) |

> ⚠️ **Lisenziya riski:**
> - DBZ-nin orijinal OST-ni, səs effektlərini və aktyor səslərini **istifadə etmə**. Bu, müəllif hüququ pozuntusudur və DMCA ilə oyun bağlana bilər.
> - Yalnız Roblox Creator Store-dakı "Roblox" / lisenziyalı audio-nu, ya da hüququ sənə məxsus səsləri yüklə.
> - Hər səsin Asset səhifəsində istifadə icazəsini yoxla. Private audio başqa oyunda səslənmir.

## 6. Optimallaşdırma

- **StreamingEnabled söndürülüb** (`_build/Streaming.build.lua`). OpeningSet girişdə tam yüklənir. Streaming yenidən açılsa, `OpeningSet`-i Model kimi saxla və `ModelStreamingMode = Persistent` et.
- **Preload:** `ContentProvider:PreloadAsync` bütün animasiya, audio və partikl teksturlarını LOADING zolağı dövründə yükləyir.
- **Mobil:** touch cihazda və ya qrafika ≤ 3 olanda `LowQualityScale = 0.45` tətbiq olunur. Partikl Rate, ildırım və daş sayı azalır.
- **Hamısı lokaldır:** FX, kamera, səs və aktyor hərəkəti yalnız client-də işləyir. Server yükü sıfırdır. Sonda hər şey silinir, aktyorlar yerinə qayıdır.
- **Dayanıqlıq:**
  - 120 san sonra məcburi bağlanma.
  - Shot-lar tapılmasa, yalnız loqo göstərilir.
  - SKIP 0.8 san sonra görünür. Basanda birbaşa loqoya keçir.
- **Gizlətmə:** Shot Part-ları cutscene-də `LocalTransparencyModifier = 1` alır, ona görə kadrda görünmür.
- **Uyğunluq:** ScreenGui adı `KFF_LoadingCutscene` saxlanılıb. StarterTutorial və OfflineEarningsUI hələ də intronun bitməsini gözləyir.
