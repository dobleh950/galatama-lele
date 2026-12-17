-- KopiBuff.lua — buff +5% kecepatan strike selama 15 menit, tidak di-stack (reset durasi).
local KopiBuff = {}
local DURATION = 900

local function notify(player, message)
	local remotes = game:GetService("ReplicatedStorage"):FindFirstChild("Remotes")
	local ev = remotes and remotes:FindFirstChild("SocialNotify")
	if ev then ev:FireClient(player, { kind = "toast", message = message }) end
end

function KopiBuff.apply(player)
	player:SetAttribute("KopiExpire", os.time() + DURATION)
	player:SetAttribute("KopiActive", true)
	notify(player, "Kopi Hitam aktif: +5% strike selama 15 menit")
end

function KopiBuff.factor(player)
	return (player:GetAttribute("KopiExpire") or 0) > os.time() and 0.95 or 1
end

function KopiBuff.startExpiryLoop()
	task.spawn(function()
		while true do
			task.wait(30)
			local now = os.time()
			for _, player in ipairs(game:GetService("Players"):GetPlayers()) do
				if player:GetAttribute("KopiActive") and (player:GetAttribute("KopiExpire") or 0) <= now then
					player:SetAttribute("KopiActive", false)
					notify(player, "Kopi Hitam habis")
				end
			end
		end
	end)
end

return KopiBuff
