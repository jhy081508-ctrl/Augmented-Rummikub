-- Logical coordinates in the VFX layer. The table already accounts for
-- safe insets, zoom, the rack and the desktop sidebar. Never inset it twice.
local BoardFrame = {}

function BoardFrame.bounds(view)
	if view.framed then return 0, 0, view.w, view.h end
	local b = view.felt
	if b and b.w > 0 and b.h > 0 then return b.x, b.y, b.w, b.h end
	-- Draft and shop have no felt. Leave seats and bottom actions visible.
	local w, h = view.w, view.h
	local top = math.clamp(view.hudBottom or 0, 0, h * 0.24)
	local bottom = math.min(h * 0.12, 78)
	local aw = math.min(w * 0.89, 936)
	local ah = math.min(h - top - bottom, h * 0.66, if w < h then 548 else 406)
	return (w - aw) * 0.5, top + (h - top - bottom - ah) * 0.5, aw, ah
end

-- The sharp 16:9 layer keeps the entire shot. Use leftover space for
-- the legend, with a minimum readable strip on boards close to 16:9.
function BoardFrame.cinema(w, h, caption)
	local side = caption and w >= h * 1.86 and w >= 454
	local rail, footer = 0, 0
	if side then
		rail = math.clamp(w - h * 16 / 9, math.min(178, w * 0.31), w * 0.39)
	elseif caption then
		footer = math.clamp(h - w * 9 / 16, math.min(94, h * 0.26), h * 0.41)
	end
	local aw, ah = w - rail, h - footer
	local pw = math.min(aw, ah * 16 / 9)
	local ph = pw * 9 / 16
	local px, py = (aw - pw) / 2, (ah - ph) / 2
	return px, py, pw, ph, side, if side then rail else w, if side then h else footer
end

return BoardFrame
