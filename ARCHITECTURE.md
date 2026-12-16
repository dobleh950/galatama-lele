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
- `Workspace.Lapaks` -> Folder berisi `Lapak_1` s/d `Lapak_15` (generated oleh `MapBuilder`).
  - Lapak Pojokan VIP: `Lapak_1`, `Lapak_5`, `Lapak_10`, `Lapak_15` (Attribute `IsCorner = true`).
- `Workspace.DigSpots` -> Folder berisi `Spot_1` s/d `Spot_4` (Part tanah gembur di kebun belakang).
- `Workspace.PondZone` -> Part area kolam untuk validasi posisi jatuhnya kail.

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
