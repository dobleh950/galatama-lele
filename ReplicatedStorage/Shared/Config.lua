-- Config.lua — GALATAMA: LELE
-- Semua angka dari ARCHITECTURE.md Section 5 & 6. Harga dalam unit integer x10.
-- Client boleh membaca file ini untuk UI; kalkulasi tetap wajib di server.

local Config = {}

-- Mata uang: variabel DataStore tetap `Coins`, tampilan UI/leaderstats "Perak".
Config.CurrencyName = "Perak"
Config.CurrencyScale = 10 -- 10 unit = 1.0 Perak
Config.StartingCoins = 100 -- unit (10.0 Perak modal awal)

function Config.FormatPerak(coins: number): string
	return string.format("%.1f Perak", coins / Config.CurrencyScale)
end

-- Sesi (detik) & tiket (unit)
Config.Session = {
	WAITING = 300,
	ACTIVE = 480,
	RESULTS = 15,
}
Config.Tickets = {
	Galatama = 10, -- unit (1.0 Perak), pendaftaran lomba saat WAITING
	MancingHarian = 5, -- unit (0.5 Perak), mancing bebas saat WAITING
}

-- Lapak: 15 total, 2 deret berhadapan (Utara 1-8, Selatan 9-15), pojokan VIP ujung deret
Config.Lapaks = {
	Total = 15,
	NorthRow = { 1, 8 },
	SouthRow = { 9, 15 },
	CornerIds = { 1, 8, 9, 15 },
	CornerRentPerSession = 150, -- unit (15.0 Perak)
	CornerOwnPermanent = 2500, -- unit (250.0 Perak)
}

-- Joran: harga unit; patis terbatas sesi, pinjaman fallback gratis, fiber+ permanen.
-- Stats = pengali peluang/difficulty relatif (patis terendah berbayar).
Config.Rods = {
	patis = { Name = "Joran Patis", Price = 50, SessionLimit = 15, Power = 1.0, Permanent = false },
	pinjaman = { Name = "Joran Pinjaman Panitia", Price = 0, SessionLimit = nil, Power = 0.8, Permanent = false },
	fiber = { Name = "Joran Fiber", Price = 350, SessionLimit = nil, Power = 1.2, Permanent = true },
	karbon = { Name = "Joran Karbon", Price = 1200, SessionLimit = nil, Power = 1.5, Permanent = true },
	keramat = { Name = "Joran Keramat", Price = 3500, SessionLimit = nil, Power = 2.0, Permanent = true },
}

Config.Lines = {
	standar = { Name = "Senar Standar", Price = 20, Strength = 1.0, SnapAt = 5 },
	pe = { Name = "Senar PE", Price = 150, Strength = 1.5, SnapAt = 20 }, -- 15.0 Perak, sinkron label UIController
}

Config.Baits = {
	cacing = { Name = "Umpan Cacing 5x", Price = 10, PackSize = 5, MaxBag = 5 },
	pelet = { Name = "Umpan Pelet 10x", Price = 10, PackSize = 10, MaxBag = nil },
}

Config.Essens = {
	oplosan = { Name = "Essen Oplosan", Price = 20 },
	kopi = { Name = "Kopi Hitam", Price = 10 },
}

-- Nyangkul cacing gratis di DigSpots
Config.Digging = {
	Range = 6, -- kebun utara: harus turun dari lapak untuk nyangkul
	MinPerDig = 1,
	MaxPerDig = 2,
	MaxBag = 5, -- ditolak jika Baits.cacing >= 5
	HoldDuration = 5, -- validasi server: cacing baru masuk setelah 5 detik penuh
}

Config.Sounds = {
	DiggingSoundId = "rbxassetid://9114084427",
	SplashSoundId = "rbxassetid://9117823374",
}

-- Tabel tangkapan. Chance dalam persen (total 100). Sell dalam unit.
-- WAITING = Mancing Harian (pelit): tanpa babon/pita, gigitan lambat 15-25 detik.
Config.CatchTables = {
	WAITING = {
		BiteDelayMin = 15,
		BiteDelayMax = 25,
		Entries = {
			{ Id = "sampah", Name = "Sampah", Chance = 45, Sell = 1, Weight = 0.1 },
			{ Id = "lele_kecil", Name = "Lele Kecil", Chance = 45, Sell = 5 },
			{ Id = "lele_sedang", Name = "Lele Sedang", Chance = 10, Sell = 10 },
			{ Id = "lele_babon", Name = "Lele Babon", Chance = 0, SellMin = 20, SellMax = 30, MinWeightKg = 8 },
			{ Id = "ikan_pita", Name = "Ikan Pita", Chance = 0, Sell = 100 },
		},
	},
	-- ACTIVE = lomba Galatama. Peluang babon/pita belum diatur di ARCHITECTURE.md:
	-- nilai di bawah placeholder awal, wajib dikonfirmasi sebelum Tiket 6.
	ACTIVE = {
		BiteDelayMin = 5,
		BiteDelayMax = 12,
		IkanPitaMinParticipants = 4, -- pita muncul pertengahan waktu jika peserta >= 4
		Entries = {
			{ Id = "sampah", Name = "Sampah", Chance = 20, Sell = 1, Weight = 0.1 },
			{ Id = "lele_kecil", Name = "Lele Kecil", Chance = 40, Sell = 5 },
			{ Id = "lele_sedang", Name = "Lele Sedang", Chance = 30, Sell = 10 },
			{ Id = "lele_babon", Name = "Lele Babon", Chance = 9, SellMin = 20, SellMax = 30, MinWeightKg = 8 },
			{ Id = "ikan_pita", Name = "Ikan Pita", Chance = 1, Sell = 100 },
		},
	},
}

-- Skala hadiah dinamis per jumlah peserta (unit), dibagi Juara Induk & Prestasi.
Config.PrizeScale = {
	{ MinParticipants = 1, MaxParticipants = 2, MinPrize = 10, MaxPrize = 20 },
	{ MinParticipants = 3, MaxParticipants = 6, MinPrize = 30, MaxPrize = 40 },
	{ MinParticipants = 7, MaxParticipants = 15, MinPrize = 50, MaxPrize = 80 },
}

-- Placeholder AssetId prop (0 = belum diisi; dilarang rakit Part mentah, ARCHITECTURE.md S1)
-- Model resmi Roblox (CreatorId 1, AssetTypeId 10) terverifikasi via economy API 17 Des 2026.
-- Bucket/Catfish: toolbox creatorTargetId=1 hasil 0 untuk bucket/catfish/fish, tetap 0 (jangan tebak).
Config.AssetIds = {
	Chair = 56449487, -- "Dining Chair" oleh Roblox
	Bucket = 0,
	Catfish = 0,
	KursiPlastik = 56449487,
	Ember = 0,
	ModelLele = 0,
}

-- Developer Products Top-Up Perak (dibuat via Open Cloud 17 Des 2026), Coins dalam unit.
Config.DevProducts = {
	{ ProductId = 3746891897, Coins = 200 }, -- 20 Perak
	{ ProductId = 3746891901, Coins = 750 }, -- 75 Perak
	{ ProductId = 3746891906, Coins = 2600 }, -- 260 Perak
	{ ProductId = 3746891910, Coins = 8000 }, -- 800 Perak
}

-- Fitur sosial lapak: kasih/minta cacing & pinjam joran (session-only).
Config.Social = {
	WormTransferDefaultAmount = 2,
	WormTransferMaxAmount = 3,
	MaxDailyWormReceived = 10, -- anti akun tuyul, reset harian UTC
	RodLoanDurationSec = 900, -- 15 menit
	RequestTimeoutSec = 15,
	MaxInteractionDistance = 15,
	WormCooldownSec = 10,
	RodLoanCooldownSec = 30,
	LockOwnerRodWhileLent = true,
	NonLoanableRods = {}, -- isi rodId yang tidak boleh dipinjamkan
}

-- Anti-softlock & kasbon (unit x10).
Config.Kasbon = { MaxDebt = 200, MaxWithdrawPerClick = 50, RepaymentRate = 0.5 }
Config.Repair = { LakbanCost = 10, PatisBonusSessions = 5 }
Config.Leaderboard = { Version = 2 } -- suffix v2: papan reset bersih dari data tes v1
-- Kode promo: nilai unit x10 (1000 = 100 Perak); 1 klaim per pemain via DataStore.
Config.RedeemCodes = {
	MANCINGRILIS = 1000,
	LELEBABON = 1500,
	WARKOPSANTUY = 500,
}
Config.KuliSerok = { RewardPerTask = 5, CooldownSec = 45 } -- 45 detik/pemain: cegah spam 0.5 Perak

return Config