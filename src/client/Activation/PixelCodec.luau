-- Inverse of scripts/pixel-codec.cjs. Restore packed 32-bit RGBA words in
-- the buffer returned by EncodingService. D2 also uses the previous scanline.
-- Optional yielding is for background image loads, never a film draw call.
local PixelCodec = {}
local SLICE = 16 * 1024 * 4
local BUDGET = 0.002

function PixelCodec.restore(data, stride, pause)
	local size = buffer.len(data)
	assert(size % 4 == 0 and stride >= 0 and stride <= size and stride % 4 == 0)
	local sum = 0
	local deadline = if pause then os.clock() + BUDGET else 0
	for first = 0, size - 1, SLICE do
		local limit = math.min(size, first + SLICE)
		local top = if stride == 0 then limit else math.clamp(stride, first, limit)
		-- The low 16 bits of the original delta are (v * 257) mod 65536.
		-- At most 16384 words accumulate before we reduce to 32 bits.
		-- All intermediates remain exact integers below 2^53.
		for i = first, top - 1, 4 do
			local v = buffer.readu32(data, i)
			sum += v + bit32.band(v * 257, 65535) * 256
			buffer.writeu32(data, i, sum)
		end
		for i = top, limit - 1, 4 do
			local v = buffer.readu32(data, i)
			sum += v + bit32.band(v * 257, 65535) * 256
			buffer.writeu32(data, i, sum + buffer.readu32(data, i - stride))
		end
		sum = bit32.band(sum, 0xFFFFFFFF)
		if pause and limit < size and os.clock() >= deadline then
			pause()
			deadline = os.clock() + BUDGET
		end
	end
	return data
end

return PixelCodec
