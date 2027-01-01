-- Minimal Roblox stand-ins for ART-02 construction checks. Not a Studio runtime.
local function vec(x: number, y: number, z: number): any
	local v: any = { X = x, Y = y, Z = z }
	setmetatable(v, {
		__add = function(a, b)
			return vec(a.X + b.X, a.Y + b.Y, a.Z + b.Z)
		end,
		__sub = function(a, b)
			return vec(a.X - b.X, a.Y - b.Y, a.Z - b.Z)
		end,
		__unm = function(a)
			return vec(-a.X, -a.Y, -a.Z)
		end,
		__mul = function(a, b)
			if type(a) == "number" then
				return vec(b.X * a, b.Y * a, b.Z * a)
			end
			if type(b) == "number" then
				return vec(a.X * b, a.Y * b, a.Z * b)
			end
			return vec(a.X * b.X, a.Y * b.Y, a.Z * b.Z)
		end,
	})
	return v
end

Vector3 = {
	new = vec,
	xAxis = vec(1, 0, 0),
	yAxis = vec(0, 1, 0),
	zAxis = vec(0, 0, 1),
}

function cf(position: any, look: any?): any
	local frame: any = { Position = position, LookVector = look or Vector3.zAxis }
	function frame:Inverse()
		return cf(Vector3.new(-(position.X or 0), -(position.Y or 0), -(position.Z or 0)), frame.LookVector)
	end
	function frame:Angles()
		return frame
	end
	setmetatable(frame, {
		__mul = function(a, b)
			if b.X ~= nil and b.Position == nil then
				return a.Position + b
			end
			return cf(a.Position + (b.Position or Vector3.new(0, 0, 0)), a.LookVector)
		end,
	})
	return frame
end

CFrame = {
	new = function(x: any, y: number?, z: number?)
		if type(x) == "number" then
			return cf(Vector3.new(x, y or 0, z or 0))
		end
		return cf(x)
	end,
	lookAt = function(from: any, to: any)
		return cf(from, to - from)
	end,
	Angles = function()
		return cf(Vector3.new(0, 0, 0))
	end,
}

Color3 = {
	fromRGB = function(r: number, g: number, b: number)
		return { R = r / 255, G = g / 255, r = r, g = g, b = b }
	end,
}

local function enumGroup(names: { string }): any
	local group = {}
	for _, name in names do
		group[name] = name
	end
	return group
end

Enum = {
	Material = setmetatable(enumGroup({
		"Slate",
		"Basalt",
		"Cobblestone",
		"Rock",
		"Metal",
		"Neon",
		"CrackedLava",
		"SmoothPlastic",
		"Plastic",
		"CorrodedMetal",
	}), {
		__index = function(_, key)
			return key
		end,
	}),
	PartType = { Cylinder = "Cylinder" },
	SurfaceType = { Smooth = "Smooth" },
	Technology = { Future = "Future", ShadowMap = "ShadowMap" },
	HighlightDepthMode = { Occluded = "Occluded" },
	EasingStyle = { Sine = "Sine" },
	EasingDirection = { InOut = "InOut" },
}

local function signal()
	local listeners: { () -> () } = {}
	return {
		Connect = function(_self, fn)
			table.insert(listeners, fn)
			return { Disconnect = function() end }
		end,
		Fire = function()
			for _, fn in listeners do
				fn()
			end
		end,
	}
end

Instance = {}
function Instance.new(className: string): any
	local children: { any } = {}
	local attributes: { [string]: any } = {}
	local destroying = signal()
	local object: any = {
		ClassName = className,
		Name = className,
		Anchored = false,
		CanCollide = true,
		CanQuery = true,
		CanTouch = true,
		CastShadow = true,
		Transparency = 0,
		Parent = nil,
		Destroying = destroying,
	}
	function object:IsA(name: string): boolean
		if name == "BasePart" then
			return className == "Part" or className == "SpawnLocation"
		end
		return className == name
	end
	function object:GetChildren()
		return children
	end
	function object:GetDescendants()
		local list = {}
		local function walk(node)
			for _, child in node:GetChildren() do
				table.insert(list, child)
				walk(child)
			end
		end
		walk(object)
		return list
	end
	function object:FindFirstChild(name: string)
		for _, child in children do
			if child.Name == name then
				return child
			end
		end
		return nil
	end
	function object:SetAttribute(name: string, value: any)
		attributes[name] = value
	end
	function object:GetAttribute(name: string)
		return attributes[name]
	end
	function object:Destroy()
		destroying.Fire()
		if object.Parent then
			local siblings = object.Parent:GetChildren()
			for index, child in siblings do
				if child == object then
					table.remove(siblings, index)
					break
				end
			end
		end
		object.Parent = nil
	end
	return setmetatable(object, {
		__newindex = function(self, key, value)
			if key == "Parent" then
				rawset(self, "Parent", value)
				if value then
					table.insert(value:GetChildren(), self)
				end
				return
			end
			if key == "CFrame" then
				rawset(self, "CFrame", value)
				if value and value.Position then
					rawset(self, "Position", value.Position)
				end
				return
			end
			if key == "Position" then
				rawset(self, "Position", value)
				rawset(self, "CFrame", cf(value))
				return
			end
			rawset(self, key, value)
		end,
	})
end

local lightingService = Instance.new("Folder")
lightingService.Name = "Lighting"
lightingService.Technology = "Future"
lightingService.GlobalShadows = true

game = {
	GetService = function(_self, name: string)
		if name == "Lighting" then
			return lightingService
		end
		if name == "TweenService" then
			return TweenService
		end
		error("unexpected service " .. name)
	end,
}

Vector2 = {
	new = function(x: number, y: number)
		return { X = x, Y = y }
	end,
}

NumberRange = {
	new = function(a: number, b: number?)
		return { Min = a, Max = b or a }
	end,
}

NumberSequence = {
	new = function(...)
		return { ... }
	end,
}

ColorSequence = {
	new = function(...)
		return { ... }
	end,
}

TweenInfo = {
	new = function(...)
		return { ... }
	end,
}

TweenService = {
	Create = function(_self, instance, _info, props)
		local cancelled = false
		return {
			Play = function()
				-- Leave the instance at its current value so a live fade can be cancelled.
			end,
			Cancel = function()
				cancelled = true
			end,
			IsCancelled = function()
				return cancelled
			end,
		}
	end,
}

local delayed: { () -> () } = {}

function flushDelayed()
	local pending = delayed
	delayed = {}
	for _, fn in pending do
		fn()
	end
end

task = {
	delay = function(_seconds: number, fn: () -> ())
		table.insert(delayed, fn)
	end,
	wait = function() end,
	spawn = function(_fn: () -> ()) end,
}
