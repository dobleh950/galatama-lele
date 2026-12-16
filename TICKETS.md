# Instruksi & Prompt Urut untuk Muse

Gunakan pola **1 Sesi Chat Muse = 1 Tiket**, supaya Muse tidak kehabisan konteks dan tidak ngarang kode di luar spesifikasi.

* **Tiket 0 — Setup Repo & Simpan Blueprint**
  > *"Buat repository GitHub baru bernama `galatama-lele-roblox` dan commit file `ARCHITECTURE.md` di root dengan isi persis seperti yang saya kirim ini."* *(Tempel isi `ARCHITECTURE.md` di atas).*

* **Tiket 1 — Struktur Rojo & Config Angka** *(Chat Baru)*
  > *"Baca `ARCHITECTURE.md` di repo `galatama-lele-roblox`. Buatkan dan commit dua file: `default.project.json` (struktur Rojo lengkap beserta folder `ReplicatedStorage.Remotes` berisi semua Remote di Section 4) dan `ReplicatedStorage/Shared/Config.lua` berisi seluruh konstanta harga, durasi, tabel ikan fase WAITING vs ACTIVE, dan placeholder DevProduct ID sesuai Section 5 & 6."*

* **Tiket 2 — Pabrik UI & Generator Map Empang** *(Chat Baru)*
  > *"Baca `ARCHITECTURE.md` dan `Config.lua` di repo `galatama-lele-roblox`. Buatkan dan commit dua file: `ReplicatedStorage/Shared/UIComponents.lua` (helper UI mobile-friendly dengan UICorner, UIStroke, Scale, dan layout otomatis) serta `ServerScriptService/Core/MapBuilder.server.lua` (membuat empang persegi panjang, `Workspace.Lapaks` 1–15 dengan atribut `IsCorner`, `Workspace.DigSpots` 1–4, `Workspace.PondZone`, dan pencahayaan malam `ClockTime = 20`)."*

* **Tiket 3 — DataStore & Top-Up Koin Robux** *(Chat Baru)*
  > *"Baca `ARCHITECTURE.md` dan `Config.lua` di repo `galatama-lele-roblox`. Buatkan dan commit `ServerScriptService/Core/DataManager.server.lua` yang menangani load/save DataStore `GalatamaLele_v1`, leaderstats format desimal `%.1f`, fungsi helper tambah/kurang koin aman, serta `MarketplaceService.ProcessReceipt` anti-duplikat untuk 4 paket top-up koin."*

* **Tiket 4 — Sistem Ronde Lomba & Mancing Harian** *(Chat Baru)*
  > *"Baca `ARCHITECTURE.md`, `Config.lua`, dan `DataManager.server.lua` di repo `galatama-lele-roblox`. Buatkan dan commit `ServerScriptService/Core/SessionManager.server.lua` untuk mengatur siklus state `WAITING` (300s), `ACTIVE` (480s), dan `RESULTS` (15s), pendaftaran tiket Galatama (10 unit) vs tiket Mancing Harian (5 unit), pemotongan jatah `FreeRodSessionsLeft`, skala hadiah dinamis 1–15 pemain, dan spawn Ikan Pita jika peserta >= 4."*

* **Tiket 5 — Nyangkul Cacing & Toko Warung** *(Chat Baru)*
  > *"Baca `ARCHITECTURE.md`, `Config.lua`, dan `DataManager.server.lua` di repo `galatama-lele-roblox`. Buatkan dan commit dua file: `ServerScriptService/Systems/DiggingSystem.server.lua` (nyangkul cacing gratis maksimal tas 5 dan rotasi posisi `DigSpots`) serta `ServerScriptService/Systems/ShopSystem.server.lua` (transaksi beli joran, umpan, essen, dan sewa/beli hak milik lapak pojokan)."*

* **Tiket 6 — Mekanik Mancing Server** *(Chat Baru)*
  > *"Baca `ARCHITECTURE.md`, `Config.lua`, `DataManager.server.lua`, dan `SessionManager.server.lua` di repo `galatama-lele-roblox`. Buatkan dan commit `ServerScriptService/Systems/FishingSystem.server.lua` untuk validasi lempar kail ke `PondZone`, konsumsi umpan/essen, tabel RNG pelit untuk Mancing Harian (`WAITING`) vs RNG normal untuk Galatama (`ACTIVE`), serta perhitungan skor Juara Induk & Prestasi."*

* **Tiket 7 — Controller Client & UI** *(Chat Baru)*
  > *"Baca `ARCHITECTURE.md`, `Config.lua`, dan `UIComponents.lua` di repo `galatama-lele-roblox`. Buatkan dan commit dua file: `StarterPlayer/StarterPlayerScripts/Client/FishingController.client.lua` (visual tali pancing, pelampung neon, dan minigame bar tarikan jempol) serta `StarterPlayer/StarterPlayerScripts/Client/UIController.client.lua` (HUD koin format `%.1f`, timer ronde, menu warung/top-up, dan papan leaderboard)."*

* **Prompt Mandor / Audit (Pakai Akun Muse Kedua Setelah Tiap 2 Tiket Selesai):**
  > *"Baca `ARCHITECTURE.md` dan commit terbaru di repo `galatama-lele-roblox`. Audit apakah ada nama RemoteEvent, path Workspace, key DataStore, atau perhitungan unit koin x10 yang tidak konsisten atau berpotensi menyebabkan error `Infinite yield` / eksploit client. Perbaiki langsung jika ada yang melenceng."*
