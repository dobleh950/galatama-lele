-- SoundFX.lua — helper sound 3D aman (pcall) untuk galian & cipratan.
local SoundFX = {}

function SoundFX.play(part, soundId, volume, maxDistance)
	if not part or not soundId or not part:IsA("BasePart") then
		return nil
	end
	local ok, sound = pcall(function()
		local s = Instance.new("Sound")
		s.SoundId = soundId
		s.Volume = volume or 0.5
		s.RollOffMaxDistance = maxDistance or 60
		s.Parent = part
		s:Play()
		return s
	end)
	if ok and sound then
		return sound
	end
	warn("[SoundFX] Gagal memutar", soundId)
	return nil
end

function SoundFX.stop(sound)
	if sound and sound.Parent then
		sound:Stop()
		sound:Destroy()
	end
end

return SoundFX
