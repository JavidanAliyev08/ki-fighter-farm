# KI FIGHTER FARM — Boşluq analizi (2026-12-14)

Oyunda nə çoxdur: capsule → fighter → pad Ki dövrəsi, Tower, 2 boss (Broly, Black Goku), Evolution, Trait, Weapon, Aura, Zenkai rebirth, Time Chamber, Shenron, Fusion, ToP, Invasion, Beerus, Sky events, Flight, Offline Ki.
Nə əksikdir: **data təhlükəsizliyi, pul qazanma, geri qaytarma (retention) və sosial hissə.** Kontent çoxdur, amma oyunçunu hər gün geri gətirən sistem azdır.

## 🔴 1. Kritik (əvvəl bunlar)

| # | Boşluq | Sübut | Həll |
|---|---|---|---|
| 1 | **Session lock yoxdur** | `GameServer` `GetAsync`/`SetAsync` (113-298) | Tez başqa serverə keçəndə köhnə data yüklənir: rollback olur. `GiftFighter` ilə **dupe** etmək olur. `UpdateAsync` + session lock lazımdır (`LockedBy`/`LockedAt`, 60s TTL). |
| 2 | **Game Pass id = 0** | `GameConfig.GamePasses` (485) | 5 pass var, amma heç biri qoşulmayıb. Ona görə 0 Robux gəlir. |
| 3 | **Developer Product yoxdur** | `ProcessReceipt` 0 dəfə | Bir dəfəlik alışlar yoxdur: Ki paketi, Luck potion, Senzu, timer skip, Shenron cooldown skip. |

## 🟠 2. Retention (trend standartı, hamısında var)

| # | Sistem | Niyə | Bizim versiya |
|---|---|---|---|
| 4 | **Codes** | Discord/YouTube ilə böyümək | "Capsule Corp Codes" paneli. Config-də kod → mükafat, `data.Codes`. |
| 5 | **Playtime Gifts** | Sessiya uzanır (5→60 dəq) | "Kami's Gifts": 8 qutu, sessiyada vaxt keçdikcə açılır. |
| 6 | **Daily Streak** | Hər gün geri gəlmə | `DailyRewardsServer` yalnız Studio-dadır, `src`-də yoxdur. `src`-ə köçür + 7 günlük streak. |
| 7 | **Potions / Boosts** | Pulsuz və Robux ilə istehlak | Ki x2, Luck x2, XP x2 (15 dəq). Tower və event mükafatı kimi düşür. |
| 8 | **Achievements + Badges** | Uzun məqsəd | `BadgeService` 0 dəfə. 30 nailiyyət: Tower 50/100, ilk Secret, Shenron, ToP qələbəsi... |
| 9 | **Capsule pity** | RNG frustration | "N capsule-da Legendary yoxdursa, zəmanət". Trait-də pity var, capsule-da yoxdur. |

## 🟡 3. Sosial

| # | Sistem | Bizim versiya |
|---|---|---|
| 10 | **Real Trade** | Yalnız tək tərəfli `GiftFighter` var. Lazımdır: 2 tərəfli pəncərə, ikisi də təsdiq edir, 3s geri sayım. **Əvvəl session lock (#1) olmalıdır.** |
| 11 | **Friend boost** | Serverdə hər dost +10% Ki, max +50%. "Z-Fighters Bond". |
| 12 | **Group reward** | Qrupa qoşul: +5% Ki + 1 Senzu. |
| 13 | **Çox leaderboard** | İndi yalnız `TotalEarned` var. Əlavə: Tower Best, Team Power, Zenkai Boost, Index %. |

## 🟢 4. Trend mexanikalar (anime sim janrından)

| # | Mexanika | DB-yə uyğun dizayn |
|---|---|---|
| 14 | **Mutations (hava ilə)** | Sky event vaxtı açılan capsule mutation ala bilər: *Namek Storm* → "Namekian" x1.5, *Full Moon* → "Oozaru" x2 (yalnız Saiyan), *Divine Light* → "God Ki" x3. `item.mut` sahəsi, Index-də ayrıca. |
| 15 | **Auto Open / Auto Place** | Capsule avtomatik açılır və boş pada qoyulur. Game pass və ya Zenkai skill ilə. |
| 16 | **Saga Pass (Season)** | 30 səviyyə, pulsuz + premium yol, həftəlik tapşırıqlar. Hər sezon bir saga: Saiyan → Namek → Android... |
| 17 | **Rotating Banner** | Hər 2 saatda 1 "Featured" fighter, şansı x3. `WeaponConfig` stock seed üsulu ilə. |
| 18 | **Async PvP Arena** | Başqa oyunçunun top-5 komandasının snapshot-u ilə döyüş, ELO rank. Tower döyüş kodundan istifadə edir. |

## 💡 5. Yaradıcı ideyalar (yalnız bizdə olacaq)

- **Full Moon Night** — hər 45 dəqiqədən bir ay çıxır. Saiyan fighterlər Ki x2 verir. Quyruğu olan oyunçu 20s Great Ape boss olur, başqaları onu vurur.
- **Bounty Board (Android Hunt)** — gündə 3 "WANTED" posteri (Android 17/18/Cell Jr.). Xəritədə NPC gəzir, tapıb məğlub edirsən.
- **Dragon Ball Race** — server event: bir Star Ball spawn olur, ilk tapan mükafat alır. Radar bu vaxt pulsuz işləyir.
- **Capsule Corp Lab** — 3 köhnə weapon → 1 yeni. Bulma NPC-si "Upgrade Chip" düzəldir.
- **Potara Earrings** — nadir trade edilə bilən item. Fusion Dance-in cooldown-u olmadan 10 dəqiqəlik fusion.
- **Server Wish Vote** — Shenron çağırılanda serverdəki hamı səs verir. Qalib dilək 10 dəqiqə hamıya işləyir.
- **Senzu Farm** — plot-un küncündə Korin bitkisi. Hər saat 1 Senzu, sulamaqla sürətlənir (Grow-a-Garden hissi).

## ⚙️ 6. Texniki borc

- `GameServer.server.lua` 4089 sətirdir. Yeni sistemlər ayrı `Modules/*Service.lua` faylına getməlidir.
- `ClientUI` 200 local limitinə yaxındır. Yeni UI ayrı client skriptlərdə olmalıdır.
- `EventsServer`, `DailyRewardsServer`, `QuestConfig`... yalnız Studio-dadır, git-də yoxdur. Onları `_ExportSrc` ilə `src`-ə çəkmək lazımdır.

## Tövsiyə olunan sıra
1. Session lock (#1). Sonra Dev Products + pass id-ləri (#2-3).
2. Codes, Playtime Gifts, Daily Streak, Potions (#4-7).
3. Mutations + Full Moon Night (#14). Ən çox "trend" hissi verir və mövcud Sky events üzərində qurulur.
4. Trade + Friend boost (#10-11).
5. Saga Pass və Async PvP (#16, #18).
