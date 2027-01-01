-- The original per-frame banks (M1/M2) and paged banks (M3/M4) use the same
-- 48 Hz timeline and the same strip decoder. Only one short page stays live.
local Pages = {}
local MAX_BYTES = 384 * 1024
local MAX_FRAMES = 12

function Pages.parse(header, track)
	local words = string.split(header, " ")
	local lean = words[1] == "M4"
	local paged = lean or words[1] == "M3"
	local stride = if lean then 8 else 4
	local maxFrames = if lean then MAX_FRAMES * 2 else MAX_FRAMES
	local shared = paged or words[1] == "M2"
	local offset = if shared then 3 else 2
	local total = if shared then track.ticks else track.ticks * 3 / 2
	assert((shared or words[1] == "M1") and #words == total + offset, "Unexpected film timeline")
	local width = if shared then tonumber(words[2]) else track.width
	assert(width and width >= 320 and width <= track.width and width % 64 == 0, "Unexpected film size")
	local chunks = {}
	local starts, positions, counts = {}, {}, {}
	local head = 0
	for i = 0, total do
		local n = tonumber(words[i + offset])
		assert(n and n % 1 == 0 and n <= 40 and n >= (if paged and i > 0 then -1 else 0))
		if i == 0 or i > track.ticks or i % 2 == 1 then
			assert(n ~= 0, "Missing base exposure")
		end
		if paged and i > 0 and n ~= 0 then
			if n > 0 then
				head = i
				counts[head] = 0
			end
			assert(head > 0 and counts[head] < maxFrames, "Bad film page")
			starts[i], positions[i] = head, counts[head] * stride
			counts[head] += 1
			if n < 0 then n = chunks[head] end
		end
		chunks[i] = n
	end
	return {
		width = width, shared = shared, paged = paged, chunks = chunks,
		lean = lean, stride = stride,
		starts = starts, positions = positions, counts = counts,
	}
end

function Pages.read(bank, frame, load, owner)
	if not bank.paged or frame == 0 then
		local data = load(owner, frame, bank.chunks[frame])
		return data, 0, buffer.len(data)
	end
	local head = assert(bank.starts[frame], "Missing exposure")
	local stride = bank.stride
	local header = (bank.counts[head] + 1) * stride
	if head ~= bank.current then
		-- Seek directly. Never decompress all intervening frames on a slow phone.
		local data = load(owner, head, bank.chunks[head])
		local size = buffer.len(data)
		assert(size <= (if bank.lean then MAX_BYTES * 2 else MAX_BYTES) and size >= header, "Bad film page size")
		assert(buffer.readu32(data, 0) == header and buffer.readu32(data, header - 4) == size, "Bad page bounds")
		if bank.lean then
			assert(buffer.readu32(data, 4) == buffer.readu32(data, header - 8), "Bad literal offset")
		end
		bank.current, bank.buffer = head, data
	end
	local at = bank.positions[frame]
	local data = bank.buffer
	local first, stop = buffer.readu32(data, at), buffer.readu32(data, at + stride)
	assert(first >= header and first < stop and stop <= buffer.len(data), "Bad frame range")
	if bank.lean then
		local literal, last = buffer.readu32(data, at + 4), buffer.readu32(data, at + 12)
		assert(stop <= literal and literal <= last and last <= buffer.len(data), "Bad literal range")
		return data, first, stop, literal, last
	end
	return data, first, stop
end

return Pages
