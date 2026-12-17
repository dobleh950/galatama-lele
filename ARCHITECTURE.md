# ARCHITECTURE.md — GALATAMA: LELE (Roblox)

## 1. ATURAN KERAS AGENT (WAJIB PATUH)
- **Server-Authoritative:** Semua kalkulasi koin, berat ikan, RNG tangkapan, stok umpan, dan status sesi WAJIB diproses di Server. Client hanya menangani animasi, UI, dan input minigame.
- **Dilarang Mengarang Path:** Gunakan HANYA nama folder, Part Workspace, dan Remote yang terdaftar di dokumen ini.
- **Standar Visual & UI Wajib:**
  - Dilarang membuat `Frame` atau `TextButton` polosan. Semua UI wajib memanggil fungsi dari `ReplicatedStorage.Shared.UIComponents`, memakai ukuran `Scale` (ramah layar HP), serta `UIListLayout`/`UIGridLayout`.
  - Dilarang merakit model kursi, ember, atau ikan dari balok `Part` mentah. Gunakan `AssetId` yang terdaftar di `Config.lua` dan terapkan pencahayaan sesi malam (`Lighting.ClockTime = 20`).
- **Anti-Bloat:** Edit/buat HANYA file yang diminta pada tiket tugas. Jangan menyentuh file lain di luar tiket.

## 2. STRUKTUR FOLDER (Rojo / GitHub Sync)
- `default.project.json` (Mapping struktur Rojo ke Roblox Studio)
- `ReplicatedStorage/`
  - `Shared/`
    - `Config.lua` (Harga gear, tabel ikan, resep essen, AssetId prop, ID DevProduct koin)
    - `UIComponents.lua` (Modul pabrik UI: panel, tombol ber-stroke, bar tarikan)
  - `Remotes/` (Folder berisi semua RemoteEvent & RemoteFunction)
- `ServerScriptService/`
  - `Core/`
    - `DataManager.server.lua` (DataStore, leaderstats, & MarketplaceService ProcessReceipt)
    - `SessionManager.server.lua` (Timer ronde, 15 lapak, skala hadiah dinamis, jatah sesi joran gratis)
    - `MapBuilder.server.lua` (Generate empang, 15 lapak, lighting malam, & spawn prop dari AssetId)
  - `Systems/`
    - `FishingSystem.server.lua` (Validasi lempar kail, RNG ikan mode Harian vs Galatama, konsumsi umpan/essen)
    - `DiggingSystem.server.lua` (Nyangkul cacing gratis & rotasi titik galian acak)
    - `ShopSystem.server.lua` (Beli gear, umpan, essen, sewa/beli hak milik lapak pojokan)
- `StarterPlayer/StarterPlayerScripts/`
  - `Client/`
    - `FishingController.client.lua` (Visual tali/pelampung starlight & UI minigame tarikan jempol)
    - `UIController.client.lua` (HUD koin, timer sesi, toko warung, & papan juara)

## 3. MANIFEST WORKSPACE (`Workspace`)
- `Workspace.Lapaks` -> Folder berisi `Lapak_1` s/d `Lapak_15` yang disusun **2 deret saling berhadapan (seberang-seberangan)** di sisi panjang kolam (bukan memutar 4 sisi agar arah lemparan tidak bersilangan):
  - Deret Utara (menghadap Selatan): `Lapak_1` s/d `Lapak_8`
  - Deret Selatan (menghadap Utara): `Lapak_9` s/d `Lapak_15`
  - 4 Lapak Pojokan VIP (ujung tiap deret): `Lapak_1`, `Lapak_8`, `Lapak_9`, `Lapak_15` (Attribute `IsCorner = true`).
- `Workspace.DigSpots` -> Folder berisi `Spot_1` s/d `Spot_4` (Part tanah gembur di kebun utara, `Z = -34..-22`).
- `Workspace.PondGalatama` -> Part permukaan air 64 × 26 di `Z = 0`; zona kolam utama, validasi lempar Galatama.
- `Workspace.PondHarian` -> Part permukaan air 48 × 20 di `Z = 51`; zona kolam pendidikan, validasi lempar Harian.
- `Workspace.EmpangDecor` -> Semua properti dekor:
  - `KebunCacing`: permukaan tanah 64 × 12 di `Z = -28`.
  - `WarungEmpang`: bangku/tiang/atap + `Meja` yang membawa prompt `BukaWarung`.
  - `PapanKlasemen`: papan 12 × 4 dengan `SurfaceGui.Skor` yang ditulis `SessionManager`.
  - `BangkuHarian`: bangku kayu panjang tanpa atribut lapak/undian (`Z = 38` dan `64`).
  - `KanopiUtara` / `KanopiSelatan`: atap seng, balok, dan tiang di sela lapak.
- `Workspace.KuliSerokSpot` -> Part 4.8 × 4 dengan prompt `Serok Sampah` di tepi plaza timur.
- Tidak ada lagi `Workspace.PondZone`; sistem server memilih `PondGalatama` atau `PondHarian` berdasarkan `SessionManager`.

## 4. DAFTAR REMOTES (`ReplicatedStorage.Remotes`)
- `CastRod` (RemoteEvent) | Client -> Server: `(targetPosition: Vector3, baitId: string, essenId: string?)`
- `HookFish` (RemoteEvent) | Server -> Client: `(fishWeight: number, difficulty: number, isIkanPita: boolean)`
- `ReelResult` (RemoteEvent) | Client -> Server: `(success: boolean)`
- `DigWorm` (RemoteEvent) | Client -> Server: `(spotName: string)`
- `ShopAction` (RemoteFunction) | Client -> Server: `(actionType: string, itemId: string)` -> Return: `(ok: boolean, msg: string)`
- `SessionUpdate` (RemoteEvent) | Server -> Client: `(state: string, timeLeft: number, leaderboardData: table)`

## 5. SKEMA DATASTORE PLAYER (`GalatamaLele_v1`)
```lua
DefaultData = {
    Coins = 100,               -- Disimpan dalam unit x10 (100 unit = 10.0 Koin modal awal)
    EquippedRod = "none",      -- "none" | "patis" | "fiber" | "karbon" | "keramat" | "pinjaman"
    OwnedRods = {},            -- Daftar ID joran permanen yang dimiliki
    FreeRodSessionsLeft = 15,  -- Joran Patis patah setelah ikut 15 sesi lomba Galatama
    EquippedLine = "none",     -- "none" | "standar" | "pe"
    Baits = {                  -- Stok umpan habis pakai
        cacing = 0,            -- Maksimal hasil nyangkul di tas = 5
        pelet = 0
    },
    Essens = {},               -- Stok botol essen { [essenId] = count }
    CornerSpotOwned = false    -- True jika sudah beli hak milik lapak pojokan (2500 unit / 250.0 Koin)
}
```

## 6. ATURAN INTI EKONOMI, SESI & GAMEPLAY
1. **Mata Uang & Penyimpanan Integer (Anti-Bug Desimal):** Nama mata uang resmi game adalah **Perak**. Variabel DataStore tetap `Coins` dan disimpan dalam satuan integer `x10` (`5` unit = `0.5 Perak`, `10` unit = `1.0 Perak`, modal awal `100` unit = `10.0 Perak`). Leaderstats dan seluruh UI wajib menampilkan label `Perak` dengan format `string.format("%.1f Perak", coins / 10)`.
2. **Harga Item & Jual Ikan (dalam unit):**
   - Gear Awal: `Joran Patis` (`50` unit / `5.0 Perak`), `Senar Standar` (`20` unit / `2.0 Perak`), `Umpan Cacing 5x` (`20` unit / `2.0 Perak`).
   - Gear Lanjutan: `Umpan Pelet 10x` (`20` unit / `2.0 Perak`), `Essen Oplosan` (`50` unit / `5.0 Perak`), `Joran Fiber` (`350` unit / `35.0 Perak`), `Joran Karbon` (`1200` unit / `120.0 Perak`), `Joran Keramat` (`3500` unit / `350.0 Perak`).
   - Lapak Pojokan: Sewa per sesi `150` unit (`15.0 Perak`), Hak Milik Permanen `2500` unit (`250.0 Perak`).
   - Hasil Jual: Sampah `0` unit, Lele Kecil `5` unit (`0.5 Perak`), Lele Sedang `10` unit (`1.0 Perak`), Lele Babon (>8kg) `20–30` unit (`2.0–3.0 Perak`), `Ikan Pita` `100` unit (`10.0 Perak`).
3. **Siklus Waktu Sesi (`SessionManager`):**
   - `WAITING` (300 detik / 5 menit): Pendaftaran tiket Galatama (`10` unit / `1.0 Perak`) & sewa `Lapak Pojokan` (`150` unit / `15.0 Perak`). Pemain yang ingin memancing di fase ini wajib membayar tiket **Mancing Harian** (`5` unit / `0.5 Perak`) dengan tingkat kesulitan tinggi: peluang tangkapan `45%` sampah (`0` unit), `45%` lele kecil (`5` unit), `10%` lele sedang (`10` unit), `0%` Lele Babon/Ikan Pita, dan jeda gigitan lambat (`15–25` detik).
   - `ACTIVE` (480 detik / 8 menit): Lomba Galatama resmi berjalan, papan skor Juara Induk & Prestasi aktif, `Ikan Pita` muncul di pertengahan waktu (jika peserta >= 4), dan `FreeRodSessionsLeft` berkurang 1 bagi peserta terdaftar.
   - `RESULTS` (15 detik): Tampilkan papan pemenang, distribusi hadiah Perak dinamis, lalu reset ke `WAITING`.
4. **Skala Hadiah Dinamis (1–15 Pemain):** Sesi lomba otomatis berjalan meski hanya ada 1 peserta. Hadiah juara berskala sesuai jumlah peserta aktif ronde tersebut:
   - `1–2 peserta`: Juara dapat `10–20` unit (`1.0–2.0 Perak`).
   - `3–6 peserta`: Juara dapat `30–40` unit (`3.0–4.0 Perak`).
   - `7–15 peserta`: Juara penuh `50–80` unit (`5.0–8.0 Perak`) dibagi Juara Induk & Juara Prestasi.
5. **Durability Joran Gratis:** `Joran Patis` hanya bertahan `15 sesi` lomba Galatama. Setelah habis dan pemain belum memiliki `Joran Fiber`, pemain otomatis mendapat `Joran Pinjaman Panitia` (stats terendah, anti soft-lock). `Joran Fiber` ke atas bersifat permanen.
6. **Nyangkul Cacing:** Gratis di `DigSpots`, dapat `1–2` cacing per gali, ditolak jika `Baits.cacing >= 5`. Titik galian langsung berpindah posisi acak setelah digali.
7. **Monetisasi Robux:** Hanya Developer Products untuk Top-Up Perak (`200`, `750`, `2600`, `8000` unit / setara `20`, `75`, `260`, `800` Perak).
