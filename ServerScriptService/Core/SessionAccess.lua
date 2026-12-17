-- SessionAccess.lua — keputusan mode mancing berdasarkan fase sesi & posisi kolam.
-- Status Galatama hanya mengunci pemain di PondGalatama; PondHarian selalu HARIAN.
local SessionAccess = {}

function SessionAccess.decide(state: string, inGalatama: boolean, isParticipant: boolean, hasDailyTicket: boolean): (boolean, string?, string)
	if state == "ACTIVE" and isParticipant then
		return true, "GALATAMA", "Peserta lomba"
	end
	if inGalatama then
		if state == "ACTIVE" then
			return false, nil, "Bukan peserta ronde ini"
		end
		if state == "WAITING" and isParticipant then
			return false, nil, "Menunggu undian lapak"
		end
		if state == "RESULTS" then
			return false, nil, "Sesi sedang pengumuman hasil"
		end
		if state == "WAITING" then
			return false, nil, "Tinggal di Pond Galatama"
		end
	end
	if state == "ACTIVE" or state == "WAITING" or state == "RESULTS" then
		if hasDailyTicket then
			return true, "HARIAN", "Tiket harian aktif"
		end
		return false, nil, "Beli tiket Mancing Harian dulu"
	end
	return false, nil, "Sesi sedang pengumuman hasil"
end

return SessionAccess
