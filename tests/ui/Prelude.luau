-- Concatenated with the shipped LocalScript by scripts/ui.cjs.
local requireFile = require
local modules = {
	Catalog = requireFile("./src/shared/Catalog"),
	Rules = requireFile("./src/shared/Rules"),
	Wardrobe = requireFile("./src/shared/Wardrobe"),
}
local TestEngine = requireFile("./src/server/Engine")(modules.Catalog, modules.Rules)
local TestLab = requireFile("./src/server/Lab")
local function require(name)
	return (assert(modules[name], tostring(name)))
end
local viewport
local device, safe
local Enum = setmetatable({}, {
	__index = function(self, key)
		local enum = setmetatable({}, {
			__index = function(_, v)
				return v
			end,
		})
		self[key] = enum
		return enum
	end,
})
local Vector2 = {}
local vector = {
	__add = function(a, b)
		return Vector2.new(a.X + b.X, a.Y + b.Y)
	end,
	__sub = function(a, b)
		return Vector2.new(a.X - b.X, a.Y - b.Y)
	end,
	__mul = function(a, b)
		return Vector2.new(a.X * b, a.Y * b)
	end,
}
function Vector2.new(x, y)
	return setmetatable({ X = x, Y = y, Magnitude = math.sqrt(x * x + y * y) }, vector)
end
Vector2.zero = Vector2.new(0, 0)
local Rect = {
	new = function(l, t, r, b)
		return { Min = Vector2.new(l, t), Max = Vector2.new(r, b) }
	end,
}
local UDim = {
	new = function(s, o)
		return { Scale = s, Offset = o }
	end,
}
local UDim2 = {}
function UDim2.new(x, y, w, h)
	return { X = UDim.new(x, y), Y = UDim.new(w, h) }
end
function UDim2.fromOffset(x, y)
	return UDim2.new(0, x, 0, y)
end
function UDim2.fromScale(x, y)
	return UDim2.new(x, 0, y, 0)
end
local Color3 = {}
function Color3.new(r, g, b)
	local c = { R = r, G = g, B = b }
	function c:Lerp(other, t)
		return Color3.new(r + (other.R - r) * t, g + (other.G - g) * t, b + (other.B - b) * t)
	end
	return c
end
function Color3.fromHex(s)
	return Color3.new(tonumber(s:sub(1, 2), 16) / 255, tonumber(s:sub(3, 4), 16) / 255, tonumber(s:sub(5, 6), 16) / 255)
end
local ColorSequenceKeypoint = {
	new = function(t, c)
		return { Time = t, Value = c }
	end,
}
local NumberSequenceKeypoint = ColorSequenceKeypoint
local ColorSequence = {
	new = function(a, b)
		return if b then { { Time = 0, Value = a }, { Time = 1, Value = b } } else a
	end,
}
local NumberSequence = ColorSequence
local TweenInfo = {
	new = function(...)
		return { ... }
	end,
}
local function signal()
	local sig = {}
	function sig:Connect(fn)
		self.fn = fn
		return { Disconnect = function() if self.fn == fn then self.fn = nil end end }
	end
	return sig
end
local events = {}
local recording, motionTime, tracks = false, 0, {}
local task = {}
function task.delay(dt, fn, ...)
	table.insert(events, { time = (if recording then motionTime else 0) + dt, fn = fn, args = { ... } })
end
function task.spawn(fn, ...)
	task.delay(0, fn, ...)
end
task.defer = task.spawn
function task.wait(dt)
	if recording and dt then
		local suspended = coroutine.running()
		task.delay(dt, function()
			assert(coroutine.resume(suspended))
		end)
	end
	coroutine.yield()
end
local function advance(t)
	local queue = events
	events = {}
	for _, e in ipairs(queue) do
		if e.time <= t then
			coroutine.wrap(e.fn)(table.unpack(e.args))
		else
			table.insert(events, e)
		end
	end
end
-- Small, deterministic tween sampler for the optional animation preview. Only
-- the subset used by Vfx.finale is animated. Other tests use the end points.
local function playTween(obj, info, props)
	if info[4] == -1 then
		return
	end
	for k, v in pairs(props) do
		if recording then
			table.insert(
				tracks,
				{ target = obj, prop = k, from = obj[k] or (if k == "Scale" then 1 else 0), to = v, info = info, at = motionTime }
			)
		else
			obj[k] = v
		end
	end
end
local function step(t)
	motionTime = t
	local pending = {}
	for _, tr in ipairs(tracks) do
		local f = math.clamp((t - tr.at) / tr.info[1], 0, 1)
		local style, reverse = tr.info[2], tr.info[3] == "Out"
		local v = if reverse then 1 - f else f
		if style == "Quart" then
			v = v ^ 4
		elseif style == "Sine" then
			v = 1 - math.cos(v * math.pi / 2)
		elseif style == "Quad" then
			v = v * v
		elseif style == "Back" then
			v = v ^ 2 * (2.70158 * v - 1.70158)
		end
		local mix = if reverse then 1 - v else v
		local a, b = tr.from, tr.to
		if type(b) == "number" then
			tr.target[tr.prop] = a + (b - a) * mix
		elseif b.R then
			tr.target[tr.prop] = a:Lerp(b, mix)
		elseif type(b.X) == "number" then
			tr.target[tr.prop] = a + (b - a) * mix
		else
			tr.target[tr.prop] = UDim2.fromOffset(
				a.X.Offset + (b.X.Offset - a.X.Offset) * mix,
				a.Y.Offset + (b.Y.Offset - a.Y.Offset) * mix
			)
		end
		if f < 1 then
			table.insert(pending, tr)
		end
	end
	tracks = pending
end
local function sample(t)
	while true do
		local nextTime = math.huge
		for _, e in ipairs(events) do
			nextTime = math.min(e.time, nextTime)
		end
		if nextTime > t then
			break
		end
		step(nextTime)
		advance(nextTime)
	end
	step(t)
end
local signals = {
	FocusLost = true,
	Focused = true,
	SelectionGained = true,
	SelectionLost = true,
	MouseEnter = true,
	MouseLeave = true,
	Activated = true,
	MouseButton1Down = true,
	MouseButton1Up = true,
	WindowFocusReleased = true,
	MouseMoved = true,
	InputBegan = true,
	InputEnded = true,
	InputChanged = true,
	MouseButton2Click = true,
	MouseButton1Click = true,
	MouseButton2Down = true,
	MouseButton2Up = true,
	Heartbeat = true,
	Destroying = true,
	Loaded = true,
	Ended = true,
	OnClientEvent = true,
}
local common = {}
function common:Play()
	self.IsPlaying, self.IsLoaded, self.TimeLength = true, true, 3
	if self.Loaded.fn then self.Loaded.fn() end
end
function common:IsA(key)
	return self.ClassName == key or (key == "GuiObject" and not self.ClassName:match("^UI"))
end
function common:GetChildren()
	local list = {}
	for _, kid in ipairs(self.children) do
		if kid.Parent == self then
			table.insert(list, kid)
		end
	end
	return list
end
function common:GetDescendants()
	local out = {}
	local function walk(root)
		for _, ch in ipairs(root:GetChildren()) do
			table.insert(out, ch)
			walk(ch)
		end
	end
	walk(self)
	return out
end
function common:GetPropertyChangedSignal(key)
	return signal()
end
function common:FindFirstChildOfClass(k)
	for _, ch in ipairs(self:GetChildren()) do
		if ch.ClassName == k then
			return ch
		end
	end
end
function common:ClearAllChildren()
	for _, ch in ipairs(self:GetChildren()) do
		ch:Destroy()
	end
	self.children = {}
end
function common:Destroy()
	self:ClearAllChildren()
	self.Parent = nil
end
local Instance = {}
function Instance.new(kind)
	return setmetatable(
		{
			ClassName = kind,
			children = {},
			AbsoluteSize = viewport,
			AbsolutePosition = Vector2.zero,
			Size = UDim2.fromOffset(0, 0),
			Position = UDim2.fromOffset(0, 0),
			Visible = true,
			ZIndex = 1,
			BackgroundTransparency = 0,
		},
		{
			__index = function(self, k)
				if signals[k] then
					self[k] = signal()
					return self[k]
				end
				if k == "Name" then
					return rawget(self, "ClassName")
				end
				return common[k]
			end,
			__newindex = function(self, k, value)
				if k == "Parent" and value then
					table.insert(value.children, self)
					if value.Name == "ChaosBackground" then
						-- The drawing extends outside DeviceSafeInsets. The mock uses
						-- the safe corner as its origin so full glass begins above it.
						rawset(self, "AbsolutePosition", Vector2.new(-safe.l, -safe.t))
						rawset(self, "AbsoluteSize", Vector2.new(device[2], device[3]))
					end
				end
				rawset(self, k, value)
				if k == "Name" and value == "TopbarProbe" then
					rawset(self, "AbsolutePosition", Vector2.new(device[8], 0))
					rawset(self, "AbsoluteSize", Vector2.new(viewport.X - device[8], 58))
				end
			end,
		}
	)
end
local Content = {
	fromObject = function(pic)
		return pic
	end,
}
local workspace = {
	GetServerTimeNow = function()
		return 2
	end,
}
local services, script, child, requests, atlas
local function warn(...)
	print("WARN", ...)
end
local game = {
	GetService = function(_, key)
		return assert(services[key], key)
	end,
}
local function setSize(spec)
	device = spec
	safe = { l = spec[4], t = spec[5], r = spec[6], b = spec[7] }
	local w, h = spec[2] - safe.l - safe.r, spec[3] - safe.t - safe.b
	viewport = Vector2.new(w, h)
	requests = {}
	events = {}
	local decodedLength
	atlas = {
		FindFirstChild = function(self, name)
			local key = name:match("^(%a+)_1$") or name
			if bundledPortraits and bundledPortraits[key] then return self:WaitForChild(name) end
			return nil
		end,
		WaitForChild = function(_, name)
			if name:find("_") then
				return { Value = "pixels" }
			end
			local size = if bundledPortraits and bundledPortraits[name] then bundledPortraits[name]
				elseif name == "medals" or name == "tokens" then { 1000, 900 }
				elseif name == "crests" then { 1008, 840 }
				elseif name == "salon" then { 768, 1024 }
				elseif name == "rooftop"
				then { 1024, 576 }
				elseif name == "reactions" then { 640, 640 }
				elseif name == "inlay" or name == "gilding" then { 384, 384 }
				elseif name == "chrome" or name == "stage" or name == "letters" or name == "activation" or name == "signatures" or name == "cutins" or name == "finale" then { 1024, 1024 }
				elseif name == "wordmark" then { 512, 252 }
				else { 512, 512 }
			decodedLength = size[1] * size[2] * 4
			return { Value = table.concat(size, " ") .. " 1" }
		end,
	}
	script = {
		WaitForChild = function(_, name)
			return if name == "Activation" then script else name
		end,
	}
	child = {
		Parent = script,
		FindFirstChild = function(_, name)
			return if name == "Atlas" then atlas else nil
		end,
		WaitForChild = function(_, name)
			return if name == "Atlas" then atlas else name
		end,
	}
	local remote = Instance.new("RemoteEvent")
	function remote:FireServer(data)
		table.insert(requests, data)
	end
	local signalsRemote = Instance.new("RemoteEvent")
	local folder = {
		FindFirstChild = function() return nil end,
		WaitForChild = function(_, key)
			return if key == "Match" then remote elseif key == "Reactions" then signalsRemote else key
		end,
	}
	local function noop() end
	local pg = Instance.new("PlayerGui")
	services = {
		SoundService = Instance.new("Folder"),
		ReplicatedStorage = {
			FindFirstChild = noop,
			WaitForChild = function()
				return folder
			end,
		},
		Players = { LocalPlayer = {
			UserId = 77,
			CharacterAdded = signal(),
			WaitForChild = function()
				return pg
			end,
		} },
		GuiService = { ReducedMotionEnabled = false },
		StarterGui = { SetCoreGuiEnabled = function(_, kind, on)
			services.hidden = services.hidden or {}
			services.hidden[kind] = not on
		end },
		UserInputService = Instance.new("Input"),
		RunService = Instance.new("Run"),
		MarketplaceService = {
			PromptProductPurchaseFinished = signal(), prompts = {}, quotes = {},
			GetProductInfoAsync = function(self, id, kind)
				assert(kind == Enum.InfoType.Product)
				return assert(self.quotes[id], "product unavailable")
			end,
			PromptProductPurchase = function(self, player, id)
				assert(player == services.Players.LocalPlayer and not services.RunService:IsStudio())
				table.insert(self.prompts, id)
			end,
		},
		TweenService = {
			Create = function(_, obj, info, props)
				return {
					Play = function()
						playTween(obj, info, props)
					end,
					Completed = { Wait = noop },
				}
			end,
		},
		EncodingService = {
			Base64Decode = function(_, v)
				return v
			end,
			DecompressBuffer = function()
				return buffer.create(decodedLength)
			end,
		},
		AssetService = {
			CreateEditableImage = function(_, opts)
				if texturesDisabled then
					return nil
				end
				return { Size = opts.Size, WritePixelsBuffer = noop }
			end,
		},
	}
	services.RunService.IsStudio = function() return true end
	services.UserInputService.GetFocusedTextBox = noop
	services.UserInputService.TouchEnabled = not device[9]
	modules.Audio = setmetatable({
		isBgmEnabled = function()
			return true
		end,
		isSfxEnabled = function()
			return true
		end,
	}, {
		__index = function()
			return noop
		end,
	})
end
setSize({ "pc", 1280, 720, 0, 0, 0, 0, 164, true })
