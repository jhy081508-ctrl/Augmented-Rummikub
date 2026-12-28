-- Fixture only. Reconstruct the same logical coordinates used by the offline renderer.
-- The stub's AbsolutePosition is always zero, so a button could move without an input test noticing.
local function traceInputs(scene)
	local clicks = { "Activated", "InputBegan", "InputChanged", "InputEnded", "MouseButton1Click",
		"MouseButton2Click", "MouseButton1Down", "MouseButton2Down", "MouseButton1Up", "MouseButton2Up",
		"MouseEnter", "MouseLeave", "FocusLost" }
	local count, connections, controls = 0, 0, 0
	local function visit(node, ox, oy, pw, ph, clip)
		if not node.Visible or not node:IsA("GuiObject") then return end
		count += 1
		local z = node.Size
		local w, h = z.X.Offset + pw*z.X.Scale, z.Y.Offset + ph*z.Y.Scale
		local pt, anchor = node.Position, node.AnchorPoint or Vector2.zero
		local x = ox + pt.X.Offset + pw*pt.X.Scale - anchor.X*w
		local y = oy + pt.Y.Offset + ph*pt.Y.Scale - anchor.Y*h
		local scroll = node.ClassName == "ScrollingFrame"
		local area = scroll or node.ClipsDescendants
		local bounds = string.format("%.2f,%.2f,%.2f,%.2f", x, y, w, h)
		if area then clip ..= "/" .. bounds end
		local bound = {}
		for _, name in ipairs(clicks) do
			local listener = rawget(node, name)
			if listener and listener.fn then table.insert(bound, name) end
		end
		connections += #bound
		if node:IsA("TextButton") or node:IsA("ImageButton") or node:IsA("TextBox") or scroll
			or node.Active or #bound > 0 or node.Name == "FreeTable" or node.Name == "FixedRack" then
			controls += 1
			local extra = ""
			if scroll then
				local size = node.CanvasSize
				if size then extra = string.format("%.2f,%.2f,%.2f,%.2f", size.X.Scale,size.X.Offset,size.Y.Scale,size.Y.Offset) end
				extra ..= "/" .. tostring(node.ScrollingDirection) .. "/" .. tostring(node.ScrollingEnabled)
			end
			print("KEY", device[1], scene, controls, node.Name, node.ClassName, bounds, node.ZIndex, not not node.Active,
				not not node.Selectable, table.concat(bound, ","), clip, extra)
		end
		local offset = if scroll then node.CanvasPosition else nil
		for _, obj in ipairs(node:GetChildren()) do
			visit(obj, x - (offset and offset.X or 0), y - (offset and offset.Y or 0), w, h, clip)
		end
	end
	for _, obj in ipairs(root:GetChildren()) do
		if obj ~= vfxLayer then visit(obj, 0, 0, W, H, "") end
	end
	print("TREE", device[1], scene, count, connections, controls)
end
