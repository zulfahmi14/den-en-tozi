# den-en-tozi: Rencana Pengembangan

> Kumpulan mini games bertema kereta. Mini game pertama: **Tsurikawa!** (吊り革, pegangan tangan di kereta Jepang).
> Kamu berdiri di dalam kereta yang terus bergoyang. Miringkan HP untuk menjaga keseimbangan supaya tidak jatuh.

---

## 0. Ringkasan Keputusan

| Hal | Keputusan | Alasan |
|---|---|---|
| Engine | **Godot 4.3+**, bahasa **GDScript** | Gratis dan open source (MIT), export ke Android/iOS, punya akses sensor (`Input.get_gravity()` / `get_accelerometer()`), bisa dijalankan headless untuk CI dan testing otomatis |
| Renderer | **Mobile** (fallback ke **Compatibility** untuk HP low-end) | Performa di HP |
| Gaya visual | **3D low-poly** dengan kamera tetap dari belakang dan agak di atas pemain = "2.5D" | Aset CC0 3D low-poly sangat banyak, dan goyangan kereta jauh lebih meyakinkan dalam 3D asli |
| Orientasi layar | **Landscape** dikunci | Lebar gerbong lebih enak dilihat, dan pegangan HP lebih stabil saat dimiringkan |
| Platform awal | **Android** (APK/AAB), iOS menyusul | Testing dan rilis Android lebih murah dan cepat |
| Login | **Fase 1: profil lokal** (nickname + avatar, disimpan di HP). **Fase 2: Google Play Games / Firebase Auth** (opsional) | Login online butuh backend dan kebijakan privasi. Mulai dengan yang sederhana dulu, struktur kode tetap disiapkan |
| Aset | CC0 dulu (Kenney, Quaternius, Poly Haven), CC-BY kalau terpaksa (dengan kredit) | Aman untuk komersial |
| Suara | Disintesis sendiri (Python/sfxr), plus CC0 dari Freesound | Tidak ada masalah lisensi |

---

## 1. Struktur Aplikasi (Bundle Mini Games)

```
Boot/Splash ──► Login (profil lokal) ──► HUB: grid "kotak" mini games
                                            │
                                            ├─► [📦 Tsurikawa!] ──► Pilih Level (1–5) ──► Main ──► Hasil (⭐)
                                            ├─► [📦 ???  (terkunci)]
                                            └─► [⚙️ Settings]  [📜 Credits]
```

### 1.1 Layar HUB (menu mini games)
- Grid kotak (2×N di landscape) yang tampil seperti **kotak kardus / loker stasiun**. Tiap kotak punya ikon, nama, dan jumlah bintang yang sudah didapat.
- Kotak mini game yang belum ada ditampilkan "terkunci" (gembok + "Coming soon"). Ini memberi kesan bundle-nya akan terus bertambah.
- Tema: papan LED stasiun (font dot-matrix), warna hijau Den-en-toshi **yang terinspirasi**, bukan logo atau livery resmi (lihat §8 Legal).
- Data-driven: tiap mini game didaftarkan lewat file `MiniGameInfo.tres`, jadi menambah mini game baru tidak perlu mengubah kode HUB.

### 1.2 Struktur folder proyek Godot
```
den-en-tozi/
├── project.godot
├── autoload/
│   ├── GameState.gd        # profil, progress, bintang → user://save.cfg
│   ├── SceneRouter.gd      # pindah scene + transisi (efek pintu kereta menutup)
│   ├── AudioManager.gd     # BGM/SFX bus, volume
│   ├── Settings.gd         # sensitivitas tilt, invert, kalibrasi, getar on/off
│   └── TiltInput.gd        # baca sensor + filter + kalibrasi + fallback keyboard/touch
├── core/
│   ├── MiniGameInfo.gd     # Resource: id, judul, ikon, scene, locked
│   └── ui/                 # tombol, panel, font, theme.tres
├── scenes/
│   ├── boot/  login/  hub/  settings/  credits/
├── minigames/
│   └── tsurikawa/
│       ├── TsurikawaGame.tscn / .gd     # game loop
│       ├── BalanceModel.gd              # fisika keseimbangan (murni matematika, bisa di-unit-test)
│       ├── TrainMotion.gd               # generator goyangan kereta
│       ├── levels/level_01..05.tres     # LevelData resource
│       ├── train_interior.tscn          # gerbong 3D
│       └── passenger.tscn               # karakter pemain + NPC
├── assets/
│   ├── models/ textures/ fonts/ audio/sfx audio/bgm
│   └── LICENSES.md          # daftar SEMUA aset + sumber + lisensi
├── tools/                   # script Python: generate suara, ikon, dsb
├── tests/                   # GUT (Godot Unit Test)
└── .github/workflows/       # CI: test + export APK otomatis
```

---

## 2. Mini Game #1: **Tsurikawa!** (Desain Detail)

### 2.1 Kamera & Visual (2.5D)
- Kamera 3D **di belakang-atas** karakter (±1.2 m di belakang, ±0.6 m di atas kepala, menunduk ±15°). Pemain melihat punggung si "salaryman", lorong gerbong, kursi panjang di kiri-kanan, tiang, dan pegangan tangan (tsurikawa) yang berayun.
- Jendela: pemandangan luar dibuat dari **plane bertekstur yang di-scroll** (parallax 2–3 lapis: tiang listrik, gedung, langit). Lebih murah daripada membuat kota 3D sungguhan.
- **Seluruh gerbong** dirotasi/digeser sedikit (roll ±2–4°, offset lateral) dan **kamera ikut gerbong** dengan sedikit lag. Hasilnya dunia terasa "bergoyang".
- **Tsurikawa yang bergelantungan** dianimasikan sebagai pendulum kecil. Ini petunjuk visual yang sangat jelas ke arah mana kereta akan mendorong. Ini juga kunci keterbacaan game.
- Karakter memiringkan badan memakai rotasi tulang pinggang/tulang belakang (atau rotasi seluruh model di sekitar titik kaki kalau model tidak punya rig).

### 2.2 Inti Gameplay: Model Keseimbangan
Si pemain dimodelkan sebagai **pendulum terbalik** di sumbu kiri-kanan (roll), dan nanti juga maju-mundur (pitch) mulai Level 4.

```
θ   = sudut miring badan (0 = tegak)
ω   = kecepatan sudut
a_k = percepatan lateral kereta (goyangan, tikungan, sambungan rel)
u   = input pemain dari kemiringan HP (−1..1)

α = G·sin(θ)            # gravitasi bikin makin miring (tidak stabil)
  − D·ω                 # redaman (otot/lutut)
  − K·u                 # koreksi pemain
  + C·a_k               # dorongan kereta
  + noise(t)·S          # goyangan kecil acak badan

ω += α·dt ;  θ += ω·dt
|θ| > θ_jatuh  →  JATUH (game over)
|θ| > 0.7·θ_jatuh → zona bahaya (vignette merah, detak jantung, getar HP)
```
Konstanta awal untuk tuning (dalam radian dan detik): `G=3.0, D=1.8, K=6.0, C=1.0, S=0.15, θ_jatuh=0.6 (~35°)`. Semua angka ini ada di `LevelData` supaya mudah diatur per level.

**Mengapa pakai model sendiri, bukan RigidBody?** Hasilnya deterministik, mudah di-tuning, bisa di-unit-test, dan tidak ada "ragdoll chaos" saat sedang bermain. Ragdoll atau animasi jatuh hanya dipakai **setelah** pemain gagal.

### 2.3 Input Sensor (TiltInput.gd)
1. Baca `Input.get_gravity()` (Android/iOS). Untuk landscape, roll = `atan2(g.y, −g.z)` atau rumus sejenis. Sumbunya akan diverifikasi di HP asli karena tiap orientasi berbeda.
2. **Kalibrasi**: hitung rata-rata 1 detik di layar "Siap?". Posisi HP saat itu menjadi titik netral, jadi pemain bisa main sambil rebahan.
3. **Low-pass filter** (`lerp` 0.15–0.25 per frame) untuk menghilangkan getaran tangan.
4. **Deadzone** ±2° dan **kurva respons** (sedikit eksponensial) supaya kontrol terasa halus di tengah dan kuat di pinggir.
5. Settings: sensitivitas (0.5×–2×), invert, tombol kalibrasi ulang.
6. **Fallback**: keyboard (←/→, A/D) untuk testing di PC, dan **mode sentuh** (geser jari / tombol kiri-kanan) untuk HP tanpa gyro/aksel atau untuk aksesibilitas.

### 2.4 Mekanik Tambahan (supaya tidak monoton)
| Mekanik | Deskripsi | Mulai Level |
|---|---|---|
| **Goyangan dasar** | Gabungan 2–3 gelombang sinus + noise | 1 |
| **Sambungan rel "katan-koton"** | Hentakan kecil berirama (ada suaranya, jadi bisa diantisipasi lewat suara!) | 1 |
| **Tikungan** | Dorongan lateral panjang. Diberi peringatan ikon ↰/↱ di papan LED 1.5 detik sebelumnya | 2 |
| **Tsurikawa (pegangan)** | Tahan jari di layar = berpegangan. Badan jauh lebih stabil, tapi **stamina** terkuras. Lepas = stamina pulih | 2 |
| **Penumpang dorong** | NPC menyenggol dari samping (impuls mendadak) | 3 |
| **Berangkat / ngerem** | Sumbu maju-mundur (pitch) aktif: miringkan HP ke depan/belakang | 4 |
| **Kereta ekspres lewat** | Hembusan angin + goyang keras | 4 |
| **Rem darurat (緊急停止)** | Event besar di akhir level 5, peringatan 2 detik | 5 |

### 2.5 Alur Satu Level
1. Layar intro: papan LED **"渋谷 → 池尻大橋  各駅停車"** + tujuan level.
2. Kalibrasi tilt (1 detik) → "出発進行!" (berangkat!)
3. Main selama durasi tertentu. Progress bar berbentuk **peta jalur** dengan ikon kereta bergerak ke stasiun berikutnya.
4. Sampai stasiun: kereta mengerem pelan (masih harus seimbang!), lalu pintu terbuka → **CLEAR**.
5. Hasil: bintang, skor stabilitas, tombol ulang / lanjut.

**Skor & Bintang**
- ⭐ Sampai tanpa jatuh
- ⭐⭐ + rata-rata stabilitas ≥ 70% (stabilitas = 1 − |θ|/θ_jatuh)
- ⭐⭐⭐ + tidak pernah masuk zona bahaya **atau** stamina pegangan tidak pernah habis

**Saat Jatuh**: slow-motion 0.3 detik, karakter jatuh (animasi atau ragdoll sederhana), NPC kaget, teks "すみません!" muncul, tombol Retry.

### 2.6 Lima Level Awal (rute fiktif yang terinspirasi Den-en-toshi)
Nama stasiun adalah nama tempat umum, jadi boleh dipakai. Logo dan livery resmi **tidak** dipakai.

| Lv | Rute | Durasi | Jenis | Yang baru | θ_jatuh | Kesulitan |
|---|---|---|---|---|---|---|
| 1 | Shibuya → Ikejiri-Ōhashi | 40 dtk | Lokal | Tutorial: goyangan dasar, sambungan rel. Teks panduan "Miringkan HP!" | 40° | ★☆☆☆☆ |
| 2 | Sangen-jaya → Komazawa-daigaku | 55 dtk | Lokal | Tikungan + peringatan LED, **pegangan tsurikawa** | 37° | ★★☆☆☆ |
| 3 | Futako-tamagawa → Futako-shinchi | 65 dtk | Lokal | Di atas **jembatan Sungai Tama** (pemandangan cantik!), angin samping, penumpang menyenggol | 35° | ★★★☆☆ |
| 4 | Mizonokuchi → Saginuma | 80 dtk | **Ekspres (急行)** | Sumbu **maju-mundur** aktif (akselerasi/rem), kereta lain lewat | 33° | ★★★★☆ |
| 5 | Tama-plaza → Shibuya, **jam sibuk pagi** | 100 dtk | Semi-ekspres | Semua mekanik, gerbong penuh, **rem darurat**. "Perjalanan ke kantor" | 30° | ★★★★★ |

Setiap level = 1 file `LevelData.tres`:
```gdscript
class_name LevelData extends Resource
@export var title: String
@export var from_station: String
@export var to_station: String
@export var duration: float
@export var fall_angle_deg: float
@export var sway_waves: Array[Vector3]   # (amplitude, frequency, phase)
@export var noise_strength: float
@export var pitch_enabled: bool
@export var strap_enabled: bool
@export var events: Array[TrainEvent]    # time, type(CURVE/PUSH/BRAKE/EXPRESS/EMERGENCY), strength, duration
@export var bgm: AudioStream
```

### 2.7 Juice (yang bikin game ini terasa enak)
- Getar HP (`Input.vibrate_handheld(ms)`) di sambungan rel dan zona bahaya
- Screen shake kecil, vignette merah, suara detak jantung saat hampir jatuh
- Pengumuman stasiun ala Jepang (teks + chime buatan sendiri)
- Pemandangan luar yang berubah per level: kota, sungai, perumahan, pagi hari

---

## 3. Aset Visual (Open Source)

| Kebutuhan | Sumber | Lisensi |
|---|---|---|
| Karakter low-poly + animasi (idle, berdiri, jatuh) | **Quaternius**: Ultimate Animated Characters / Modular Men | CC0 |
| Karakter alternatif / NPC | **Kenney**: Mini Characters / Animated Characters | CC0 |
| Interior kereta (kursi, tiang, pegangan, jendela) | **Dibuat sendiri** di Blender dari primitif (mudah, bisa di-script Python oleh Claude). Kenney Train Kit untuk bagian luar | CC0 / milik sendiri |
| Gedung & kota untuk pemandangan | Kenney City Kit, Quaternius buildings | CC0 |
| Tekstur (lantai, logam, kain kursi), HDRI langit | **Poly Haven**, ambientCG | CC0 |
| UI (tombol, panel, ikon) | Kenney UI Pack, Kenney Game Icons | CC0 |
| Font Jepang + Latin | **M PLUS Rounded 1c**, **Noto Sans JP**, **DotGothic16** (papan LED) dari Google Fonts | SIL OFL |
| Ikon aplikasi & ikon kotak mini game | Dibuat sendiri (SVG oleh Claude) | Milik sendiri |

> ⚠️ **Jangan** pakai Mixamo (gratis tapi bukan open source; lisensinya milik Adobe) atau model dari Sketchfab tanpa mengecek lisensinya. Setiap aset yang masuk **wajib** dicatat di `assets/LICENSES.md`.

## 4. Suara (Open Source / Buatan Sendiri)

| Suara | Cara |
|---|---|
| Ambience kereta (dengung motor, angin) | Disintesis: brown noise + filter + LFO (Python/numpy → .ogg) |
| "Katan-koton" sambungan rel | Disintesis: impuls + resonansi logam, atau Freesound CC0 |
| Chime pintu & chime stasiun | **Dikomposisi sendiri** (melodi pendek 2–4 detik). Melodi stasiun asli Jepang punya hak cipta, jadi jangan disalin |
| UI klik, bintang, jatuh, "whoosh" | **jsfxr / sfxr** (generator retro), Kenney Interface Sounds (CC0) |
| Detak jantung (zona bahaya) | Disintesis (sine + envelope) |
| BGM menu & hasil | Dikomposisi di **LMMS** atau **BeepBox**, atau CC0 dari OpenGameArt |
| Pengumuman suara (opsional) | Teks saja dulu. Kalau mau suara: rekam sendiri, atau VOICEVOX (gratis, **wajib kredit** sesuai syarat karakter) |

Format: **.ogg** (Vorbis) untuk BGM dan ambience loop, **.wav** pendek untuk SFX.

---

## 5. Roadmap / Milestone

| # | Milestone | Isi | Hasil yang bisa dicek |
|---|---|---|---|
| **M0** | Setup | Proyek Godot, struktur folder, autoload, GUT test, GitHub Actions (test + export APK debug) | APK kosong ter-build otomatis di setiap push |
| **M1** | Kerangka App | Boot → Login profil lokal → HUB grid kotak → masuk mini game placeholder → kembali. Save/load progress | Bisa navigasi semua layar di HP |
| **M2** | **Prototipe Keseimbangan** (paling penting!) | `BalanceModel` + `TrainMotion` + `TiltInput`, visual "grey box" (kotak + garis), debug overlay angka θ/input | **Kamu tes di HP**: apakah seru? Tuning konstanta |
| **M3** | Dunia 2.5D | Gerbong 3D, karakter, kamera, tsurikawa berayun, jendela parallax | Terlihat seperti game sungguhan |
| **M4** | Sistem Level | `LevelData`, 5 level, event (tikungan/dorong/rem), pegangan + stamina, layar intro/hasil/bintang, buka level berikutnya | 5 level bisa dimainkan sampai tamat |
| **M5** | Audio & Juice | Semua suara, BGM, getar, shake, slow-mo jatuh, pengumuman stasiun | Terasa "hidup" |
| **M6** | Polish & Rilis Uji | Settings (sensitivitas, kalibrasi, volume), credits & lisensi, ikon app, optimasi performa, AAB untuk Google Play **Internal Testing** | Teman bisa install dari Play Store (internal) |
| M7+ | Berikutnya | Login online (opsional), mini game #2, leaderboard | — |

**Prinsip:** M2 harus dibuat **seru dulu dalam bentuk kotak-kotak abu-abu** sebelum menghabiskan waktu untuk grafis. Kalau balancing-nya tidak enak, grafis secantik apa pun tidak akan menolong.

### Pembagian Peran
| Tugas | Claude | Kamu |
|---|---|---|
| Menulis semua kode GDScript, scene, resource | ✅ | review |
| Unit test fisika & logika level | ✅ | — |
| Generate suara (Python), ikon (SVG), model interior (Blender script) | ✅ | kasih feedback rasa/estetika |
| Download & integrasi aset CC0 + catat lisensi | ✅ | — |
| Build APK via CI | ✅ | — |
| **Tes sensor tilt di HP asli & tuning rasa** | ❌ (tidak bisa memegang HP) | ✅ **sangat penting** |
| Akun Google Play Console, keystore rilis | — | ✅ |

---

## 6. Tools yang Dibutuhkan (mohon disiapkan 🙏)

### 6.A Di environment cloud Claude (session ini)
Agar Claude bisa build, test, dan export sendiri:

| Tool | Untuk apa | Catatan setup |
|---|---|---|
| **Godot 4.3+ (Linux, headless)** + **export templates** | Import proyek, jalankan test, export APK | Unduh dari GitHub releases godotengine. Butuh akses host `github.com` dan `objects.githubusercontent.com` |
| **OpenJDK 17** + **Android SDK** (cmdline-tools, platform-tools, build-tools 34, platform android-34) | Export APK/AAB | Butuh host `dl.google.com` |
| **Blender 4.x** (headless) | Membuat interior kereta lewat Python, konversi model ke .glb | apt / download blender.org |
| **Python 3 + numpy + scipy + soundfile** | Sintesis semua efek suara dan ambience | pip (biasanya sudah diizinkan) |
| **ffmpeg**, **sox** | Konversi ke .ogg, normalisasi volume | apt |
| **ImageMagick / Inkscape (CLI)** | SVG → PNG untuk ikon app & ikon kotak | apt |
| **GUT** (Godot Unit Test) addon | Unit test GDScript | Dari Asset Library / GitHub |
| Akses download aset | Kenney, Quaternius, Poly Haven, ambientCG, Google Fonts | Host: `kenney.nl`, `quaternius.com`, `polyhaven.com`, `ambientcg.com`, `fonts.google.com`, `github.com` |
| (opsional) **API key Freesound** | Mengambil SFX CC0 | Bisa lewat form kredensial yang aman, **jangan** tempel di chat |

> Tip: semua ini bisa disimpan sebagai **setup script environment**, jadi setiap sesi baru langsung siap. Claude bisa menyusunnya setelah kamu setuju.

### 6.B Di sisi kamu (PC & HP)
| Tool | Untuk apa |
|---|---|
| **HP Android** dengan accelerometer, **USB debugging** aktif | Wajib, untuk tes rasa tilt |
| **Godot 4.3+ Editor** di PC/Mac | Membuka proyek, melihat scene, one-click deploy ke HP |
| **Android SDK Platform-Tools (adb)** | Install APK dan lihat log (`adb logcat`) |
| **Git** + clone repo ini | Sinkron dengan kode Claude |
| (opsional) **Claude Desktop + Remote Control** | Supaya Claude bisa langsung `adb install` ke HP yang terhubung ke PC-mu dan membaca log |
| (opsional) **Godot MCP server** (komunitas) di Claude Desktop | Claude bisa menjalankan editor/scene di PC-mu. Belum wajib |
| **Akun Google Play Console** (US$25 sekali bayar) | Di M6, untuk rilis internal testing |
| (nanti) Mac + Xcode + Apple Developer (US$99/tahun) | Kalau mau iOS |
| (nanti) Proyek Firebase | Kalau mau login online |

---

## 7. Testing & Kualitas
- **Unit test** (GUT): `BalanceModel` (tanpa input harus jatuh; dengan input ideal harus bertahan), `TrainMotion` (deterministik dengan seed), parser level, save/load.
- **Bot test otomatis**: "pemain AI" PD-controller memainkan tiap level secara headless di CI. Level harus **bisa dimenangkan** oleh bot yang bagus, dan **kalah** oleh bot yang diam saja. Ini menjaga tingkat kesulitan tetap masuk akal.
- **Playtest manual** (kamu): checklist per level: seru? terlalu sulit? mual? 😅
- Target performa: 60 FPS di HP Android kelas menengah, ukuran APK < 80 MB.

## 8. Legal & Penamaan
- "Den-en-toshi Line" adalah nama jalur milik Tokyu Corporation. Nama **den-en-tozi** sebagai plesetan cukup aman untuk proyek pribadi, tapi **jangan** pakai logo Tokyu, desain livery yang identik, atau desain kereta resmi. Pakai desain kereta **orisinal yang terinspirasi**. Sebelum rilis komersial, pertimbangkan cek merek dagang.
- Nama stasiun (nama tempat) aman dipakai.
- Semua aset dan suara tercatat di `assets/LICENSES.md` dan tampil di layar **Credits**.
- Kebijakan privasi sederhana diperlukan di Play Store (bahkan untuk profil lokal). Claude bisa menyiapkan draft-nya.

## 9. Pertanyaan Terbuka (jawab kapan saja)
1. **Login**: profil lokal dulu sudah cukup? Atau langsung mau Google login?
2. **Karakter**: salaryman berjas (sesuai kisahmu ke kantor 👔)? Mau bisa ganti kostum?
3. **Bahasa UI**: Inggris + Jepang (gaya papan stasiun)? Perlu bahasa Indonesia juga?
4. **HP tes**: merek/model apa? (untuk mengecek orientasi sensor dan performa)
5. **Monetisasi**: gratis tanpa iklan, atau nanti ada iklan / IAP?

---

## 10. Langkah Berikutnya (sesi depan)
1. Kamu siapkan tools di §6.A (atau izinkan Claude mengusulkan setup environment).
2. Claude mengerjakan **M0 + M1**: proyek Godot, HUB kotak-kotak, profil lokal, CI APK.
3. Claude mengerjakan **M2**: prototipe keseimbangan grey-box, lalu kirim APK.
4. **Kamu tes di HP** → feedback → tuning → lanjut ke grafis 3D.
