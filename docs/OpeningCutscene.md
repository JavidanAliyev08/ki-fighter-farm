# Opening Cutscene — "The Prince's Sacrifice"

DB-dən ilhamlanmış tribute səhnəsidir. Adlar və replikalar orijinaldır:
- **Kaizar**: Majin şahzadə, alnında "M"
- **Rion**: oğlu
- **Selia**: arvadı
- **Gorrum**: çəhrayı canavar

Səhnə ~52 san çəkir, sonra loqo gəlir. Boss cutscene-ləri (Rose / Zamasu) ilə eyni üsulla qurulub:
- modellər hissə-hissə yığılır (FighterRig v2);
- pozalar hər kadr hesablanır;
- kamera personaja bağlıdır;
- FX zaman xəttində işə düşür.

Animasiya Editor və ya animasiya ID lazım **deyil**.

## Fayllar

| Fayl | Nə edir |
|---|---|
| `ReplicatedFirst/OpeningCutscene.client.lua` | Girişdə qara ekran göstərir, sonra cutscene-i oynadır (köhnə LoadingCutscene-in yerinə) |
| `Shared/Cutscene/OpeningCutscene.lua` | Rejissor: zaman xətti, pozalar, kamera, altyazı, FX, işıq, loqo |
| `Shared/Cutscene/SacrificeModels.lua` | Modellər: `Kaizar` / `Rion` / `Gorrum` (`CalamityModels.Poser` ilə pozalanır) |
| `Shared/Cutscene/CutsceneAudio.lua` | Səs: AudioPlayer → Wire → AudioDeviceOutput |
| `Shared/OpeningCutsceneConfig.lua` | Başlıq, danışan rəngləri, səs ID-ləri, mobil əmsalı |
| `_build/OpeningCutscene.build.lua` | Köhnə qalıqları silir (LoadingCutscene, OpeningSet, CutsceneShots, köhnə modullar) |

Səhnə, modellər, Lighting dəyişiklikləri (alaqaranlıq, Atmosphere) və post effektlər (CC, Bloom, DOF, SunRays) yalnız client-də qurulur, sonda tam bərpa olunur. Səhnə Y=2500-də yerləşir. Workspace-də heç nə saxlanmır.

**Test:**
- **Admin Panel**: "▶ Play opening (only you)" düyməsi.
- **Konsol**: `require(game.ReplicatedStorage.Shared.Cutscene.OpeningCutscene).play({ startAt = 32 })`

## Zaman xətti

| San | Plan | Kamera | Nə olur |
|---|---|---|---|
| 0–4 | Gərginlik | Yuxarıdan geniş dolly | Alaqaranlıq krater, külək tozu |
| 4–7.5 | Gorrum | Aşağı bucaq, push-in | Gülür, başından buxar çıxır |
| 7.5–11 | Qarşıdurma | Kaizarın çiyni üstündən (OTS) | Alındakı "M" qırmızı parlayır |
| 11–14.5 | Qərar | Üz close-up | Başını əyir, gözlərini yumur, "M" sönür |
| 14.5–18 | Yaxınlaşma | Yan geniş plan | Riona yeriyir, diz çökür, Rion yalvarır |
| 18–22.5 | Vida | OTS, Riona baxır | "Look after your mother." |
| 22.5–26 | Toxunuş | Yandan insert | İki barmaq alına toxunur, mavi parıltı, Rion yuxuya gedir |
| 26–29 | Göndərmə | Aşağıdan geniş plan | Rion ki-kürəsində (trail ilə) göyə uçur |
| 29–32.5 | Son baxış | Profil | Göy üzünə baxır, göz yaşı |
| 32.5–36 | Dönüş | Aşağı bucaq push-in | Gorrumun qarşısına qayıdır, aura yanır |
| 36–39.5 | Toplanma | 200° orbit | Qızılı çatlar, daşlar havaya qalxır, ildırım, enerji axını, qışqırıq |
| 39.5–42 | Qorxu | Gorrum, snap zoom | Gorrum qorxur |
| 42–44.5 | Son an | Telefoto ECU | "M" qırmızıdan ağa keçir, bədən ağarır: "Ending this." |
| 44.5–48.5 | Partlayış | Uzaq geniş plan | Xaç işıq, günbəz, sütun, halqalar, Gorrum parçalanır, ekran ağarır |
| 48.5–52.5 | Sükut | Kran aşağı | Yanmış krater, tüstü, qızılı ruh zərrəsi göyə qalxır |
| 52.5+ | Loqo | — | `KI FIGHTER FARM` loqosu |

## Səslər (`OpeningCutsceneConfig.Audio`, hamısı `id = 0`)

| Açar | Səs |
|---|---|
| MusicTension | Drone |
| MusicPiano | Kədərli piano |
| MusicEpic | Baraban / xor |
| MusicSting | Loqo səsi |
| Wind | Külək |
| Laugh | Gorrumun gülüşü |
| Ting | Toxunuş |
| Whoosh | Uçuş |
| ChargeHum | Enerji uğultusu |
| Thunder | Göy gurultusu |
| Boom | Partlayış |

ID-ni yazmaq kifayətdir.

> ⚠️ **Lisenziya:**
> - DBZ OST-si, səs effektləri və aktyor səsləri olmaz, bunlara görə DMCA gələ bilər.
> - Yalnız Creator Store-dakı lisenziyalı audio, ya da sənə məxsus səslər istifadə et.

> ⚠️ **IP:** Majin "M", saç forması və geyim tanınan bir personaja çox yaxındır. Roblox-da IP şikayəti riski var. Adları, replikaları və rəngləri orijinal saxla.

## Optimallaşdırma

- **Mobil:** touch cihazda və ya qrafika ≤ 3 olanda `LowQualityScale = 0.45`. Partikl, ildırım, enerji axını, daş, çat və toz sayı azalır.
- **Preload:** `ContentProvider:PreloadAsync` audio və partikl teksturlarını LOADING zolağı dövründə yükləyir.
- **Səhnə ölçüsü:** ~330 model hissəsi və ~150 mühit hissəsi var. Hamısı anchored, toqquşmasızdır. Səhnə bir dəfə qurulur və parent edilir.
- **Dayanıqlıq:**
  - 120 san sonra məcburi bağlanma.
  - Kadr xətası olsa, birbaşa loqoya keçir.
  - SKIP 0.8 san sonra görünür. Basanda birbaşa loqoya keçir.
- **Uyğunluq:** ScreenGui adı `KFF_LoadingCutscene` saxlanılıb. StarterTutorial və OfflineEarningsUI hələ də onun bitməsini gözləyir.
