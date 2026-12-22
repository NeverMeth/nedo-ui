--!nocheck
--[[
    OrbitUI — Minimal 3-Zone Roblox UI Library
    =========================================================================
    Design:
      - Warm graphite base, translucent lifted blocks, switchable accent themes
      - Integrated top header: Brand left | Sliding pill nav center | Search + Min/Close right
      - Full-window interactive backdrop (Space constellations / Grid spotlight / Clean glow)
      - Optional custom dot+ring cursor inside the window (restores OS cursor on exit/close)
      - Built-in Creator Store font: Inter (id 12187365364) + Rubik (id 12187365977)
        with safe fallback if cloud font fetch is unavailable

    Quick start:
      local OrbitUI = require(path.to.OrbitUI)
      local win = OrbitUI:CreateWindow({
          Title = "OrbitHub",
          Palette = "Mint",      -- "Mint" | "Amber" | "Coral" | "Ice"
          Backdrop = "Space",    -- "Space" | "Grid" | "Clean"
          FontId = 12187365364,  -- Inter (Creator Marketplace)
          ConfigFolder = "OrbitUI",
          ConfirmClose = true,
      })
      local tab = win:AddTab("Functions")
      local sec = tab:AddSection("Movement", "Left")
      sec:AddToggle({ Flag = "Sprint", Title = "Walk Speed", Default = false, Callback = function(v) end })
      sec:AddSlider({ Flag = "Speed", Title = "Speed", Min = 16, Max = 80, Step = 1, Default = 32, Suffix = " st/s" })
      win:AddConfigTab()
]]

local Players = game:GetService("Players")
local TweenService = game:GetService("TweenService")
local UserInputService = game:GetService("UserInputService")
local RunService = game:GetService("RunService")
local HttpService = game:GetService("HttpService")
local GuiService = game:GetService("GuiService")

local OrbitUI = {}
OrbitUI.__index = OrbitUI
OrbitUI.Version = "1.0.0"

-- ============================================================================
-- VERIFIED CREATOR STORE / MARKETPLACE FONTS
-- ============================================================================
OrbitUI.Fonts = {
	Inter = 12187365364, -- Roblox Creator Store: Inter
	Rubik = 12187365977, -- Roblox Creator Store: Rubik
}

local function loadFont(fontId: number?, weight: Enum.FontWeight?, style: Enum.FontStyle?): Font
	local w = weight or Enum.FontWeight.Regular
	local s = style or Enum.FontStyle.Normal
	if fontId then
		local ok, font = pcall(function()
			return Font.fromId(fontId, w, s)
		end)
		if ok and font then
			return font
		end
	end
	return Font.new("rbxasset://fonts/families/Montserrat.json", w, s)
end

local function loadMonoFont(weight: Enum.FontWeight?): Font
	local ok, font = pcall(function()
		return Font.new("rbxasset://fonts/families/RobotoMono.json", weight or Enum.FontWeight.Medium, Enum.FontStyle.Normal)
	end)
	if ok and font then
		return font
	end
	return loadFont(OrbitUI.Fonts.Inter, weight or Enum.FontWeight.Medium)
end

-- ============================================================================
-- PALETTES
-- ============================================================================
OrbitUI.Palettes = {
	Mint = {
		Win = Color3.fromHex("#13161B"),
		Block = Color3.fromHex("#191D24"),
		Surface = Color3.fromHex("#20252E"),
		SurfaceHi = Color3.fromHex("#272D38"),
		Hairline = Color3.fromRGB(255, 255, 255),
		Text = Color3.fromHex("#EAEDF2"),
		Muted = Color3.fromHex("#8F97A6"),
		Dim = Color3.fromHex("#5E6675"),
		Accent = Color3.fromHex("#2DD4BF"),
		AccentInk = Color3.fromHex("#0A1715"),
		Success = Color3.fromHex("#34D399"),
		Warning = Color3.fromHex("#F5B84C"),
		Danger = Color3.fromHex("#F87171"),
	},
	Amber = {
		Win = Color3.fromHex("#161411"),
		Block = Color3.fromHex("#1D1A16"),
		Surface = Color3.fromHex("#25211C"),
		SurfaceHi = Color3.fromHex("#2E2922"),
		Hairline = Color3.fromRGB(255, 255, 255),
		Text = Color3.fromHex("#F0ECE5"),
		Muted = Color3.fromHex("#9E9484"),
		Dim = Color3.fromHex("#6E6557"),
		Accent = Color3.fromHex("#F5B84C"),
		AccentInk = Color3.fromHex("#1A1306"),
		Success = Color3.fromHex("#34D399"),
		Warning = Color3.fromHex("#F5B84C"),
		Danger = Color3.fromHex("#F87171"),
	},
	Coral = {
		Win = Color3.fromHex("#161314"),
		Block = Color3.fromHex("#1E191B"),
		Surface = Color3.fromHex("#262023"),
		SurfaceHi = Color3.fromHex("#30272B"),
		Hairline = Color3.fromRGB(255, 255, 255),
		Text = Color3.fromHex("#F2ECEE"),
		Muted = Color3.fromHex("#9E8D93"),
		Dim = Color3.fromHex("#6E5F64"),
		Accent = Color3.fromHex("#F47B7B"),
		AccentInk = Color3.fromHex("#1D0B0B"),
		Success = Color3.fromHex("#34D399"),
		Warning = Color3.fromHex("#F5B84C"),
		Danger = Color3.fromHex("#F87171"),
	},
	Ice = {
		Win = Color3.fromHex("#12171D"),
		Block = Color3.fromHex("#181F27"),
		Surface = Color3.fromHex("#202933"),
		SurfaceHi = Color3.fromHex("#273340"),
		Hairline = Color3.fromRGB(255, 255, 255),
		Text = Color3.fromHex("#EAF0F6"),
		Muted = Color3.fromHex("#8997A8"),
		Dim = Color3.fromHex("#5A6878"),
		Accent = Color3.fromHex("#7DD3FC"),
		AccentInk = Color3.fromHex("#081822"),
		Success = Color3.fromHex("#34D399"),
		Warning = Color3.fromHex("#F5B84C"),
		Danger = Color3.fromHex("#F87171"),
	},
}

-- ============================================================================
-- SMALL HELPERS
-- ============================================================================
local function new(className: string, props: { [string]: any }?, children: { Instance }?): Instance
	local inst = Instance.new(className)
	if props then
		for k, v in pairs(props) do
			inst[k] = v
		end
	end
	if children then
		for _, child in ipairs(children) do
			child.Parent = inst
		end
	end
	return inst
end

local function corner(radius: number): UICorner
	return new("UICorner", { CornerRadius = UDim.new(0, radius) }) :: UICorner
end

local function stroke(color: Color3, transparency: number?, thickness: number?): UIStroke
	return new("UIStroke", {
		Color = color,
		Transparency = transparency or 0.92,
		Thickness = thickness or 1,
		ApplyStrokeMode = Enum.ApplyStrokeMode.Border,
	}) :: UIStroke
end

local function pad(top: number, right: number?, bottom: number?, left: number?): UIPadding
	local r = right or top
	local b = bottom or top
	local l = left or r
	return new("UIPadding", {
		PaddingTop = UDim.new(0, top),
		PaddingRight = UDim.new(0, r),
		PaddingBottom = UDim.new(0, b),
		PaddingLeft = UDim.new(0, l),
	}) :: UIPadding
end

local function tween(obj: Instance, duration: number, props: { [string]: any }, style: Enum.EasingStyle?, dir: Enum.EasingDirection?): Tween?
	if GuiService.ReducedMotionEnabled or duration <= 0 then
		for k, v in pairs(props) do
			obj[k] = v
		end
		return nil
	end
	local t = TweenService:Create(
		obj,
		TweenInfo.new(duration, style or Enum.EasingStyle.Quint, dir or Enum.EasingDirection.Out),
		props
	)
	t:Play()
	return t
end

local function roundStep(value: number, step: number): number
	local snapped = math.floor(value / step + 0.5) * step
	local decimals = 0
	local s = tostring(step)
	local dot = string.find(s, ".", 1, true)
	if dot then
		decimals = #s - dot
	end
	local mult = 10 ^ decimals
	return math.floor(snapped * mult + 0.5) / mult
end

local function formatNumber(value: number, step: number): string
	local s = tostring(step)
	local dot = string.find(s, ".", 1, true)
	if dot then
		local decimals = #s - dot
		return string.format("%." .. tostring(decimals) .. "f", value)
	end
	return tostring(math.floor(value + 0.5))
end

local function keyCodeToString(kc: any): string
	if typeof(kc) == "EnumItem" then
		if kc == Enum.KeyCode.Unknown then
			return "None"
		end
		return kc.Name
	elseif type(kc) == "string" then
		return kc == "" and "None" or kc
	end
	return "None"
end

local function stringToKeyCode(name: string?): Enum.KeyCode
	if not name or name == "" or name == "None" then
		return Enum.KeyCode.Unknown
	end
	local ok, item = pcall(function()
		return (Enum.KeyCode :: any)[name]
	end)
	if ok and typeof(item) == "EnumItem" then
		return item
	end
	return Enum.KeyCode.Unknown
end

local function colorToHex(c: Color3): string
	return "#" .. string.upper(c:ToHex())
end

local function hexToColor(hex: string): Color3?
	local cleaned = string.gsub(hex, "^%s*(.-)%s*$", "%1")
	cleaned = string.gsub(cleaned, "^#", "")
	if #cleaned ~= 6 then
		return nil
	end
	local ok, col = pcall(function()
		return Color3.fromHex(cleaned)
	end)
	return ok and col or nil
end

-- Safe optional filesystem helpers (works in Studio via in-memory fallback, or custom adapter)
local function getGlobalFn(name: string)
	local env = (getfenv and getfenv(0)) or _G
	local fn = env[name]
	if type(fn) == "function" then
		return fn
	end
	return nil
end

local function createStorage(folderName: string, adapter: any?)
	local memoryStore: { [string]: string } = {}
	local baseDir = folderName .. "/configs"

	if adapter then
		return {
			Write = function(name: string, content: string)
				return pcall(adapter.Write, name, content)
			end,
			Read = function(name: string): string?
				local ok, data = pcall(adapter.Read, name)
				return ok and data or nil
			end,
			List = function(): { string }
				local ok, list = pcall(adapter.List)
				return (ok and type(list) == "table") and list or {}
			end,
			Delete = function(name: string)
				return pcall(adapter.Delete, name)
			end,
			Mode = "Custom",
		}
	end

	local wf = getGlobalFn("writefile")
	local rf = getGlobalFn("readfile")
	local isf = getGlobalFn("isfile")
	local isd = getGlobalFn("isfolder")
	local mkd = getGlobalFn("makefolder")
	local lf = getGlobalFn("listfiles")
	local df = getGlobalFn("delfile")

	if wf and rf and isf and isd and mkd then
		local function ensureFolders()
			if not isd(folderName) then
				pcall(mkd, folderName)
			end
			if not isd(baseDir) then
				pcall(mkd, baseDir)
			end
		end
		ensureFolders()
		return {
			Write = function(name: string, content: string)
				ensureFolders()
				return pcall(wf, baseDir .. "/" .. name .. ".json", content)
			end,
			Read = function(name: string): string?
				local path = baseDir .. "/" .. name .. ".json"
				if not isf(path) then
					return nil
				end
				local ok, data = pcall(rf, path)
				return ok and data or nil
			end,
			List = function(): { string }
				if not lf or not isd(baseDir) then
					return {}
				end
				local ok, files = pcall(lf, baseDir)
				if not ok or type(files) ~= "table" then
					return {}
				end
				local out = {}
				for _, path in ipairs(files) do
					local fname = string.match(tostring(path), "([^/\\]+)%.json$")
					if fname then
						table.insert(out, fname)
					end
				end
				table.sort(out)
				return out
			end,
			Delete = function(name: string)
				local path = baseDir .. "/" .. name .. ".json"
				if df and isf(path) then
					return pcall(df, path)
				end
				return false
			end,
			Mode = "File",
		}
	end

	return {
		Write = function(name: string, content: string)
			memoryStore[name] = content
			return true
		end,
		Read = function(name: string): string?
			return memoryStore[name]
		end,
		List = function(): { string }
			local out = {}
			for name in pairs(memoryStore) do
				table.insert(out, name)
			end
			table.sort(out)
			return out
		end,
		Delete = function(name: string)
			local existed = memoryStore[name] ~= nil
			memoryStore[name] = nil
			return existed
		end,
		Mode = "Memory",
	}
end

local function serializeValue(v: any): any
	local t = typeof(v)
	if t == "Color3" then
		return { __type = "Color3", r = v.R, g = v.G, b = v.B }
	elseif t == "EnumItem" and v.EnumType == Enum.KeyCode then
		return { __type = "KeyCode", name = v.Name }
	elseif type(v) == "table" then
		local out = {}
		for k, val in pairs(v) do
			out[k] = serializeValue(val)
		end
		return out
	end
	return v
end

local function deserializeValue(v: any): any
	if type(v) == "table" then
		if v.__type == "Color3" and type(v.r) == "number" then
			return Color3.new(v.r, v.g, v.b)
		elseif v.__type == "KeyCode" and type(v.name) == "string" then
			return stringToKeyCode(v.name)
		end
		local out = {}
		for k, val in pairs(v) do
			out[k] = deserializeValue(val)
		end
		return out
	end
	return v
end

-- ============================================================================
-- THEME BINDING REGISTRY (so live palette changes recolor every instance)
-- ============================================================================
local function createThemeController(initialPalette: string)
	local currentName = OrbitUI.Palettes[initialPalette] and initialPalette or "Mint"
	local current = OrbitUI.Palettes[currentName]
	local bindings: { { obj: Instance, prop: string, token: string, dynamic: (() -> Color3)? } } = {}
	local listeners: { (palette: any, name: string) -> () } = {}

	local ctrl = {}
	ctrl.Name = currentName
	ctrl.Colors = current

	function ctrl:Bind(obj: Instance, prop: string, tokenOrFn: any)
		if type(tokenOrFn) == "function" then
			table.insert(bindings, { obj = obj, prop = prop, token = "", dynamic = tokenOrFn })
			obj[prop] = tokenOrFn()
		else
			table.insert(bindings, { obj = obj, prop = prop, token = tokenOrFn, dynamic = nil })
			obj[prop] = self.Colors[tokenOrFn]
		end
		return obj
	end

	function ctrl:OnChange(fn: (palette: any, name: string) -> ())
		table.insert(listeners, fn)
	end

	function ctrl:Set(name: string)
		local p = OrbitUI.Palettes[name]
		if not p then
			return
		end
		self.Name = name
		self.Colors = p
		for i = #bindings, 1, -1 do
			local b = bindings[i]
			if not b.obj or not b.obj.Parent then
				-- Keep bindings only while instance is alive
				if b.obj == nil then
					table.remove(bindings, i)
				end
			else
				if b.dynamic then
					tween(b.obj, 0.18, { [b.prop] = b.dynamic() })
				else
					tween(b.obj, 0.18, { [b.prop] = p[b.token] })
				end
			end
		end
		for _, fn in ipairs(listeners) do
			task.spawn(fn, p, name)
		end
	end

	return ctrl
end

-- ============================================================================
-- STANDALONE / SHARED NOTIFICATION SYSTEM
-- ============================================================================
function OrbitUI:_ensureNotifHost(parent: Instance?, theme: any?, fontReg: Font?, fontSemi: Font?)
	if self._notifGui and self._notifGui.Parent then
		return
	end
	local player = Players.LocalPlayer
	local hostParent = parent or (player and player:WaitForChild("PlayerGui")) or game:GetService("CoreGui")

	local gui = new("ScreenGui", {
		Name = "OrbitUI_Notifications",
		ResetOnSpawn = false,
		ZIndexBehavior = Enum.ZIndexBehavior.Sibling,
		DisplayOrder = 150,
		ScreenInsets = Enum.ScreenInsets.CoreUISafeInsets,
		Parent = hostParent,
	}) :: ScreenGui

	local stack = new("Frame", {
		Name = "NotifStack",
		AnchorPoint = Vector2.new(1, 1),
		Position = UDim2.new(1, -18, 1, -18),
		Size = UDim2.new(0, 290, 1, -36),
		BackgroundTransparency = 1,
		Parent = gui,
	}, {
		new("UIListLayout", {
			VerticalAlignment = Enum.VerticalAlignment.Bottom,
			HorizontalAlignment = Enum.HorizontalAlignment.Right,
			Padding = UDim.new(0, 8),
			SortOrder = Enum.SortOrder.LayoutOrder,
		}),
	}) :: Frame

	self._notifGui = gui
	self._notifStack = stack
	self._notifTheme = theme or createThemeController("Mint")
	self._notifFontReg = fontReg or loadFont(OrbitUI.Fonts.Inter, Enum.FontWeight.Regular)
	self._notifFontSemi = fontSemi or loadFont(OrbitUI.Fonts.Inter, Enum.FontWeight.SemiBold)
end

--[[
    OrbitUI:Notify({
        Title = "Config saved",
        Message = "Saved profile 'Speedrun'.",
        Type = "success", -- "info" | "success" | "warning" | "error"
        Duration = 3.2,
    })
]]
function OrbitUI:Notify(opts: { Title: string?, Message: string?, Type: string?, Duration: number? })
	opts = opts or {}
	self:_ensureNotifHost(self._defaultParent, self._notifTheme, self._notifFontReg, self._notifFontSemi)
	local colors = self._notifTheme.Colors
	local kind = string.lower(opts.Type or "info")
	local accentColor =
		if kind == "success" then colors.Success
		elseif kind == "warning" then colors.Warning
		elseif kind == "error" then colors.Danger
		else colors.Accent

	local duration = opts.Duration or 3.0
	local hasMsg = opts.Message ~= nil and opts.Message ~= ""
	local cardHeight = if hasMsg then 58 else 40

	local card = new("CanvasGroup", {
		Name = "Notification",
		Size = UDim2.new(1, 0, 0, cardHeight),
		BackgroundColor3 = colors.Win,
		BackgroundTransparency = 0.06,
		GroupTransparency = 1,
		ClipsDescendants = true,
		Parent = self._notifStack,
	}, {
		corner(12),
		stroke(colors.Hairline, 0.9, 1),
	}) :: CanvasGroup

	local slideOffset = new("Frame", {
		Size = UDim2.fromScale(1, 1),
		Position = UDim2.fromOffset(22, 0),
		BackgroundTransparency = 1,
		Parent = card,
	})

	new("Frame", {
		Name = "Dot",
		Size = UDim2.fromOffset(8, 8),
		Position = UDim2.fromOffset(14, if hasMsg then 16 else 16),
		BackgroundColor3 = accentColor,
		BorderSizePixel = 0,
		Parent = slideOffset,
	}, { corner(99) })

	new("TextLabel", {
		Name = "Title",
		BackgroundTransparency = 1,
		Position = UDim2.fromOffset(30, if hasMsg then 9 else 10),
		Size = UDim2.new(1, -58, 0, 18),
		FontFace = self._notifFontSemi,
		Text = opts.Title or "OrbitHub",
		TextColor3 = colors.Text,
		TextSize = 13,
		TextXAlignment = Enum.TextXAlignment.Left,
		TextTruncate = Enum.TextTruncate.AtEnd,
		Parent = slideOffset,
	})

	if hasMsg then
		new("TextLabel", {
			Name = "Message",
			BackgroundTransparency = 1,
			Position = UDim2.fromOffset(30, 28),
			Size = UDim2.new(1, -58, 0, 20),
			FontFace = self._notifFontReg,
			Text = opts.Message or "",
			TextColor3 = colors.Muted,
			TextSize = 12,
			TextXAlignment = Enum.TextXAlignment.Left,
			TextTruncate = Enum.TextTruncate.AtEnd,
			Parent = slideOffset,
		})
	end

	local closeBtn = new("TextButton", {
		Name = "Dismiss",
		BackgroundTransparency = 1,
		AnchorPoint = Vector2.new(1, 0),
		Position = UDim2.new(1, -8, 0, 6),
		Size = UDim2.fromOffset(22, 22),
		FontFace = self._notifFontReg,
		Text = "×",
		TextColor3 = colors.Muted,
		TextSize = 16,
		Parent = slideOffset,
	}) :: TextButton

	local bar = new("Frame", {
		Name = "ProgressBar",
		AnchorPoint = Vector2.new(0, 1),
		Position = UDim2.fromScale(0, 1),
		Size = UDim2.new(1, 0, 0, 2),
		BackgroundColor3 = accentColor,
		BorderSizePixel = 0,
		Parent = card,
	}) :: Frame

	local dismissed = false
	local function dismiss()
		if dismissed then
			return
		end
		dismissed = true
		tween(slideOffset, 0.18, { Position = UDim2.fromOffset(22, 0) })
		local t = tween(card, 0.2, { GroupTransparency = 1 })
		if t then
			t.Completed:Once(function()
				if card.Parent then
					card:Destroy()
				end
			end)
		else
			card:Destroy()
		end
	end

	closeBtn.Activated:Connect(dismiss)
	tween(card, 0.22, { GroupTransparency = 0 })
	tween(slideOffset, 0.24, { Position = UDim2.fromOffset(0, 0) })
	tween(bar, duration, { Size = UDim2.new(0, 0, 0, 2) }, Enum.EasingStyle.Linear)

	task.delay(duration, dismiss)
	return { Dismiss = dismiss }
end

-- ============================================================================
-- STANDALONE / SHARED LOGIN (KEY GATE) WINDOW
-- ============================================================================
--[[
    OrbitUI:CreateLogin({
        Title = "OrbitHub",
        Version = "v1.0",
        Subtitle = "Enter your access key to unlock the hub.",
        Placeholder = "ORBIT-DEMO",
        DemoHint = "Demo key: ORBIT-DEMO",
        Palette = "Mint",
        FontId = 12187365364,
        Validate = function(key) return key == "ORBIT-DEMO", "Invalid access key." end,
        OnGetKey = function(setKey) setKey("ORBIT-DEMO") end,
        OnSuccess = function(key, remembered) ... end,
    })
]]
function OrbitUI:CreateLogin(opts: { [string]: any })
	opts = opts or {}
	local player = Players.LocalPlayer
	local parent = opts.Parent or (player and player:WaitForChild("PlayerGui")) or game:GetService("CoreGui")
	local fontId = opts.FontId or OrbitUI.Fonts.Inter
	local fontReg = loadFont(fontId, Enum.FontWeight.Regular)
	local fontMed = loadFont(fontId, Enum.FontWeight.Medium)
	local fontSemi = loadFont(fontId, Enum.FontWeight.SemiBold)
	local fontMono = loadMonoFont(Enum.FontWeight.Medium)

	local theme = createThemeController(opts.Palette or "Mint")
	self._defaultParent = parent
	self._notifTheme = theme
	self._notifFontReg = fontReg
	self._notifFontSemi = fontSemi

	local storage = createStorage(opts.ConfigFolder or "OrbitUI", opts.SaveAdapter)
	local rememberedKey = storage.Read("__remembered_key") or ""

	local gui = new("ScreenGui", {
		Name = "OrbitUI_Login",
		ResetOnSpawn = false,
		ZIndexBehavior = Enum.ZIndexBehavior.Sibling,
		DisplayOrder = 120,
		ScreenInsets = Enum.ScreenInsets.CoreUISafeInsets,
		Parent = parent,
	}) :: ScreenGui

	local backdrop = new("Frame", {
		Name = "Backdrop",
		Size = UDim2.fromScale(1, 1),
		BackgroundColor3 = Color3.fromRGB(6, 8, 10),
		BackgroundTransparency = 0.35,
		BorderSizePixel = 0,
		Parent = gui,
	}) :: Frame

	local card = new("CanvasGroup", {
		Name = "LoginCard",
		AnchorPoint = Vector2.new(0.5, 0.5),
		Position = UDim2.fromScale(0.5, 0.5),
		Size = UDim2.fromOffset(360, 290),
		BackgroundColor3 = theme.Colors.Win,
		GroupTransparency = 1,
		Parent = backdrop,
	}, {
		corner(16),
		stroke(theme.Colors.Hairline, 0.9, 1),
		pad(22),
	}) :: CanvasGroup

	local cardScale = new("UIScale", { Scale = 0.94, Parent = card }) :: UIScale

	-- Brand Row
	local brandRow = new("Frame", {
		Size = UDim2.new(1, 0, 0, 24),
		BackgroundTransparency = 1,
		Parent = card,
	})
	new("Frame", {
		Size = UDim2.fromOffset(9, 9),
		AnchorPoint = Vector2.new(0, 0.5),
		Position = UDim2.new(0, 0, 0.5, 0),
		BackgroundColor3 = theme.Colors.Accent,
		BorderSizePixel = 0,
		Parent = brandRow,
	}, { corner(99) })
	new("TextLabel", {
		BackgroundTransparency = 1,
		Position = UDim2.fromOffset(18, 0),
		Size = UDim2.new(1, -80, 1, 0),
		FontFace = fontSemi,
		Text = opts.Title or "OrbitHub",
		TextColor3 = theme.Colors.Text,
		TextSize = 14,
		TextXAlignment = Enum.TextXAlignment.Left,
		Parent = brandRow,
	})
	new("TextLabel", {
		BackgroundColor3 = theme.Colors.Surface,
		AnchorPoint = Vector2.new(1, 0.5),
		Position = UDim2.new(1, 0, 0.5, 0),
		Size = UDim2.fromOffset(42, 20),
		FontFace = fontMono,
		Text = opts.Version or "v1.0",
		TextColor3 = theme.Colors.Dim,
		TextSize = 11,
		Parent = brandRow,
	}, { corner(6) })

	-- Heading
	new("TextLabel", {
		BackgroundTransparency = 1,
		Position = UDim2.fromOffset(0, 42),
		Size = UDim2.new(1, 0, 0, 22),
		FontFace = fontSemi,
		Text = opts.Heading or "Sign in to continue",
		TextColor3 = theme.Colors.Text,
		TextSize = 17,
		TextXAlignment = Enum.TextXAlignment.Left,
		Parent = card,
	})
	new("TextLabel", {
		BackgroundTransparency = 1,
		Position = UDim2.fromOffset(0, 66),
		Size = UDim2.new(1, 0, 0, 18),
		FontFace = fontReg,
		Text = opts.Subtitle or "Enter your access key to unlock the hub.",
		TextColor3 = theme.Colors.Dim,
		TextSize = 12,
		TextXAlignment = Enum.TextXAlignment.Left,
		Parent = card,
	})

	-- Key Label & Input
	new("TextLabel", {
		BackgroundTransparency = 1,
		Position = UDim2.fromOffset(0, 102),
		Size = UDim2.new(1, 0, 0, 16),
		FontFace = fontSemi,
		Text = "ACCESS KEY",
		TextColor3 = theme.Colors.Dim,
		TextSize = 11,
		TextXAlignment = Enum.TextXAlignment.Left,
		Parent = card,
	})

	local keyBox = new("TextBox", {
		Name = "KeyInput",
		Position = UDim2.fromOffset(0, 122),
		Size = UDim2.new(1, 0, 0, 38),
		BackgroundColor3 = theme.Colors.Surface,
		FontFace = fontMono,
		PlaceholderText = opts.Placeholder or "ORBIT-DEMO",
		PlaceholderColor3 = theme.Colors.Dim,
		Text = if rememberedKey ~= "" then rememberedKey else (opts.DefaultKey or ""),
		TextColor3 = theme.Colors.Text,
		TextSize = 13,
		TextXAlignment = Enum.TextXAlignment.Left,
		ClearTextOnFocus = false,
		Parent = card,
	}, {
		corner(10),
		stroke(theme.Colors.Hairline, 0.9, 1),
		pad(0, 12, 0, 12),
	}) :: TextBox

	if opts.DemoHint then
		new("TextLabel", {
			BackgroundTransparency = 1,
			Position = UDim2.fromOffset(0, 166),
			Size = UDim2.new(1, 0, 0, 16),
			FontFace = fontReg,
			Text = opts.DemoHint,
			TextColor3 = theme.Colors.Muted,
			TextSize = 11,
			TextXAlignment = Enum.TextXAlignment.Left,
			Parent = card,
		})
	end

	-- Remember Toggle
	local remember = rememberedKey ~= "" or (opts.DefaultRemember ~= false)
	local remRow = new("Frame", {
		Position = UDim2.fromOffset(0, 188),
		Size = UDim2.new(1, 0, 0, 24),
		BackgroundTransparency = 1,
		Parent = card,
	})
	new("TextLabel", {
		BackgroundTransparency = 1,
		Size = UDim2.new(1, -44, 1, 0),
		FontFace = fontReg,
		Text = "Remember key",
		TextColor3 = theme.Colors.Muted,
		TextSize = 12,
		TextXAlignment = Enum.TextXAlignment.Left,
		Parent = remRow,
	})
	local remBtn = new("TextButton", {
		AnchorPoint = Vector2.new(1, 0.5),
		Position = UDim2.new(1, 0, 0.5, 0),
		Size = UDim2.fromOffset(34, 18),
		BackgroundColor3 = if remember then theme.Colors.Accent else theme.Colors.SurfaceHi,
		Text = "",
		AutoButtonColor = false,
		Parent = remRow,
	}, { corner(99) }) :: TextButton
	local remKnob = new("Frame", {
		AnchorPoint = Vector2.new(0, 0.5),
		Position = UDim2.new(0, if remember then 19 else 3, 0.5, 0),
		Size = UDim2.fromOffset(12, 12),
		BackgroundColor3 = if remember then theme.Colors.AccentInk else Color3.fromHex("#6C7483"),
		BorderSizePixel = 0,
		Parent = remBtn,
	}, { corner(99) }) :: Frame

	remBtn.Activated:Connect(function()
		remember = not remember
		tween(remBtn, 0.16, { BackgroundColor3 = if remember then theme.Colors.Accent else theme.Colors.SurfaceHi })
		tween(remKnob, 0.16, {
			Position = UDim2.new(0, if remember then 19 else 3, 0.5, 0),
			BackgroundColor3 = if remember then theme.Colors.AccentInk else Color3.fromHex("#6C7483"),
		})
	end)

	-- Actions Row
	local actions = new("Frame", {
		AnchorPoint = Vector2.new(0, 1),
		Position = UDim2.fromScale(0, 1),
		Size = UDim2.new(1, 0, 0, 38),
		BackgroundTransparency = 1,
		Parent = card,
	})

	local getKeyBtn = new("TextButton", {
		Size = UDim2.new(0.38, -4, 1, 0),
		BackgroundColor3 = theme.Colors.Surface,
		FontFace = fontMed,
		Text = "Get Key",
		TextColor3 = theme.Colors.Muted,
		TextSize = 12,
		AutoButtonColor = false,
		Parent = actions,
	}, { corner(10) }) :: TextButton

	local unlockBtn = new("TextButton", {
		AnchorPoint = Vector2.new(1, 0),
		Position = UDim2.fromScale(1, 0),
		Size = UDim2.new(0.62, -4, 1, 0),
		BackgroundColor3 = theme.Colors.Accent,
		FontFace = fontSemi,
		Text = "Unlock Hub",
		TextColor3 = theme.Colors.AccentInk,
		TextSize = 12,
		AutoButtonColor = false,
		Parent = actions,
	}, { corner(10) }) :: TextButton

	local function shakeCard()
		local base = UDim2.fromScale(0.5, 0.5)
		task.spawn(function()
			for _, ox in ipairs({ -8, 8, -5, 5, -2, 0 }) do
				tween(card, 0.05, { Position = base + UDim2.fromOffset(ox, 0) })
				task.wait(0.045)
			end
		end)
	end

	local busy = false
	local function submit()
		if busy then
			return
		end
		local entered = string.gsub(keyBox.Text, "^%s*(.-)%s*$", "%1")
		local valid, errMsg = true, "Invalid access key."
		if opts.Validate then
			valid, errMsg = opts.Validate(entered)
		elseif entered == "" then
			valid, errMsg = false, "Please enter a key."
		end

		if not valid then
			shakeCard()
			self:Notify({ Title = "Access denied", Message = errMsg or "Invalid access key.", Type = "error" })
			return
		end

		busy = true
		unlockBtn.Text = "Unlocking..."
		if remember then
			storage.Write("__remembered_key", entered)
		else
			storage.Delete("__remembered_key")
		end

		task.delay(0.28, function()
			tween(cardScale, 0.22, { Scale = 0.94 })
			tween(backdrop, 0.22, { BackgroundTransparency = 1 })
			local t = tween(card, 0.22, { GroupTransparency = 1 })
			if t then
				t.Completed:Once(function()
					gui:Destroy()
				end)
			else
				gui:Destroy()
			end
			if opts.OnSuccess then
				opts.OnSuccess(entered, remember)
			end
		end)
	end

	unlockBtn.Activated:Connect(submit)
	keyBox.FocusLost:Connect(function(enterPressed)
		if enterPressed then
			submit()
		end
	end)
	getKeyBtn.Activated:Connect(function()
		if opts.OnGetKey then
			opts.OnGetKey(function(val: string)
				keyBox.Text = val
			end)
		else
			self:Notify({ Title = "Key link", Message = "No OnGetKey callback configured.", Type = "info" })
		end
	end)

	tween(card, 0.24, { GroupTransparency = 0 })
	tween(cardScale, 0.28, { Scale = 1 }, Enum.EasingStyle.Back)

	return {
		Gui = gui,
		Close = function()
			if gui.Parent then
				gui:Destroy()
			end
		end,
	}
end

-- ============================================================================
-- WINDOW CONSTRUCTOR
-- ============================================================================
function OrbitUI:CreateWindow(opts: { [string]: any })
	opts = opts or {}
	local player = Players.LocalPlayer
	local parent = opts.Parent or (player and player:WaitForChild("PlayerGui")) or game:GetService("CoreGui")

	local titleText = opts.Title or "OrbitHub"
	local fontId = opts.FontId or OrbitUI.Fonts.Inter
	local fontReg = loadFont(fontId, Enum.FontWeight.Regular)
	local fontMed = loadFont(fontId, Enum.FontWeight.Medium)
	local fontSemi = loadFont(fontId, Enum.FontWeight.SemiBold)
	local fontMono = loadMonoFont(Enum.FontWeight.Medium)

	local theme = createThemeController(opts.Palette or "Mint")
	local storage = createStorage(opts.ConfigFolder or "OrbitUI", opts.SaveAdapter)

	self._defaultParent = parent
	self._notifTheme = theme
	self._notifFontReg = fontReg
	self._notifFontSemi = fontSemi
	self:_ensureNotifHost(parent, theme, fontReg, fontSemi)

	local winObj = {
		Title = titleText,
		Flags = {},
		_elements = {}, -- flag -> { Get, Set, Default, Element }
		_tabs = {},
		_searchIndex = {}, -- { Tab, Section, Title, Kind }
		_activeTab = nil,
		_connections = {},
		_theme = theme,
		_storage = storage,
		_backdropMode = opts.Backdrop or "Space", -- "Space" | "Grid" | "Clean"
		_customCursor = if opts.CustomCursor ~= nil then opts.CustomCursor else true,
		_toggleKey = opts.ToggleKey or Enum.KeyCode.RightShift,
		_confirmClose = if opts.ConfirmClose ~= nil then opts.ConfirmClose else true,
		_minimized = false,
		_hidden = false,
		_destroyed = false,
		_keybinds = {}, -- { { GetKey, Mode, Trigger } }
		_activeKeybindCapture = nil,
		_fontReg = fontReg,
		_fontMed = fontMed,
		_fontSemi = fontSemi,
		_fontMono = fontMono,
		_activeCountListeners = {},
	}

	local function track(conn: RBXScriptConnection)
		table.insert(winObj._connections, conn)
		return conn
	end

	-- Root ScreenGui
	local gui = new("ScreenGui", {
		Name = "OrbitUI_" .. string.gsub(titleText, "%s+", ""),
		ResetOnSpawn = false,
		ZIndexBehavior = Enum.ZIndexBehavior.Sibling,
		DisplayOrder = opts.DisplayOrder or 100,
		ScreenInsets = Enum.ScreenInsets.CoreUISafeInsets,
		Parent = parent,
	}) :: ScreenGui
	winObj.Gui = gui

	-- Responsive Main Window Frame
	local winSize = opts.Size or UDim2.fromOffset(820, 510)
	local main = new("CanvasGroup", {
		Name = "MainWindow",
		AnchorPoint = Vector2.new(0.5, 0.5),
		Position = UDim2.fromScale(0.5, 0.5),
		Size = winSize,
		BackgroundColor3 = theme.Colors.Win,
		ClipsDescendants = true,
		GroupTransparency = 1,
		Parent = gui,
	}, {
		corner(16),
		stroke(theme.Colors.Hairline, 0.91, 1),
		new("UISizeConstraint", {
			MinSize = Vector2.new(340, 320),
			MaxSize = Vector2.new(1040, 720),
		}),
	}) :: CanvasGroup
	theme:Bind(main, "BackgroundColor3", "Win")
	local mainScale = new("UIScale", { Scale = 0.95, Parent = main }) :: UIScale
	winObj.Main = main

	-- Ensure window fits viewport nicely on smaller screens / phones
	local function clampToViewport()
		local cam = workspace.CurrentCamera
		if not cam then
			return
		end
		local vp = cam.ViewportSize
		local targetW = math.min(winSize.X.Offset, math.max(330, vp.X - 28))
		local targetH = math.min(winSize.Y.Offset, math.max(300, vp.Y - 40))
		main.Size = UDim2.fromOffset(targetW, targetH)
	end
	clampToViewport()
	if workspace.CurrentCamera then
		track(workspace.CurrentCamera:GetPropertyChangedSignal("ViewportSize"):Connect(clampToViewport))
	end

	-- ========================================================================
	-- FULL-WINDOW INTERACTIVE BACKDROP (Space / Grid / Clean)
	-- ========================================================================
	local bgLayer = new("Frame", {
		Name = "InteractiveBackdrop",
		Size = UDim2.fromScale(1, 1),
		BackgroundTransparency = 1,
		ClipsDescendants = true,
		ZIndex = 0,
		Parent = main,
	}) :: Frame

	-- Soft procedural accent spotlight following cursor (no external image ID needed)
	local glow = new("Frame", {
		Name = "CursorGlow",
		AnchorPoint = Vector2.new(0.5, 0.5),
		Position = UDim2.fromScale(0.5, 0.35),
		Size = UDim2.fromOffset(360, 360),
		BackgroundTransparency = 1,
		ZIndex = 0,
		Parent = bgLayer,
	}) :: Frame

	local glowRings = {}
	for i, cfg in ipairs({
		{ scale = 1.0, transp = 0.96 },
		{ scale = 0.72, transp = 0.95 },
		{ scale = 0.46, transp = 0.93 },
		{ scale = 0.24, transp = 0.91 },
	}) do
		local ring = new("Frame", {
			AnchorPoint = Vector2.new(0.5, 0.5),
			Position = UDim2.fromScale(0.5, 0.5),
			Size = UDim2.fromScale(cfg.scale, cfg.scale),
			BackgroundColor3 = theme.Colors.Accent,
			BackgroundTransparency = cfg.transp,
			BorderSizePixel = 0,
			ZIndex = 0,
			Parent = glow,
		}, { corner(999) }) :: Frame
		theme:Bind(ring, "BackgroundColor3", "Accent")
		table.insert(glowRings, { frame = ring, base = cfg.transp })
	end

	-- Pooled Space Stars + Constellation Lines
	local spaceContainer = new("Frame", {
		Name = "SpaceLayer",
		Size = UDim2.fromScale(1, 1),
		BackgroundTransparency = 1,
		Parent = bgLayer,
	}) :: Frame

	local STAR_COUNT = 26
	local MAX_LINES = 44
	local stars = {}
	local linePool = {}

	for i = 1, STAR_COUNT do
		local sz = if i % 3 == 0 then 3 else 2
		local dot = new("Frame", {
			AnchorPoint = Vector2.new(0.5, 0.5),
			Size = UDim2.fromOffset(sz, sz),
			BackgroundColor3 = Color3.new(1, 1, 1),
			BackgroundTransparency = 0.45 + (i % 4) * 0.1,
			BorderSizePixel = 0,
			Parent = spaceContainer,
		}, { corner(99) }) :: Frame
		table.insert(stars, {
			frame = dot,
			x = math.random(),
			y = math.random(),
			vx = (math.random() - 0.5) * 0.024,
			vy = (math.random() - 0.5) * 0.024,
		})
	end

	for i = 1, MAX_LINES do
		local ln = new("Frame", {
			AnchorPoint = Vector2.new(0.5, 0.5),
			Size = UDim2.fromOffset(0, 1),
			BackgroundColor3 = Color3.new(1, 1, 1),
			BackgroundTransparency = 1,
			BorderSizePixel = 0,
			Visible = false,
			Parent = spaceContainer,
		}) :: Frame
		table.insert(linePool, ln)
	end

	-- Grid Layer
	local gridContainer = new("Frame", {
		Name = "GridLayer",
		Size = UDim2.fromScale(1, 1),
		BackgroundTransparency = 1,
		Visible = false,
		Parent = bgLayer,
	}) :: Frame

	for i = 1, 26 do
		new("Frame", {
			Position = UDim2.fromOffset(i * 38, 0),
			Size = UDim2.new(0, 1, 1, 0),
			BackgroundColor3 = Color3.new(1, 1, 1),
			BackgroundTransparency = 0.96,
			BorderSizePixel = 0,
			Parent = gridContainer,
		})
	end
	for i = 1, 18 do
		new("Frame", {
			Position = UDim2.fromOffset(0, i * 38),
			Size = UDim2.new(1, 0, 0, 1),
			BackgroundColor3 = Color3.new(1, 1, 1),
			BackgroundTransparency = 0.96,
			BorderSizePixel = 0,
			Parent = gridContainer,
		})
	end

	local function refreshBackdropMode()
		spaceContainer.Visible = (winObj._backdropMode == "Space")
		gridContainer.Visible = (winObj._backdropMode == "Grid")
		local boost = if winObj._backdropMode == "Clean" then -0.04 else 0
		for _, rg in ipairs(glowRings) do
			rg.frame.BackgroundTransparency = math.clamp(rg.base + boost, 0.82, 0.98)
		end
	end
	refreshBackdropMode()

	function winObj:SetBackdrop(mode: string)
		self._backdropMode = mode
		refreshBackdropMode()
	end

	-- ========================================================================
	-- INTEGRATED HEADER (Transparent glass so interactive bg flows through)
	-- ========================================================================
	local header = new("Frame", {
		Name = "Header",
		Size = UDim2.new(1, 0, 0, 52),
		BackgroundColor3 = theme.Colors.Win,
		BackgroundTransparency = 0.72,
		BorderSizePixel = 0,
		ZIndex = 3,
		Parent = main,
	}) :: Frame
	theme:Bind(header, "BackgroundColor3", "Win")

	new("Frame", {
		Name = "HeaderDivider",
		AnchorPoint = Vector2.new(0, 1),
		Position = UDim2.fromScale(0, 1),
		Size = UDim2.new(1, 0, 0, 1),
		BackgroundColor3 = Color3.new(1, 1, 1),
		BackgroundTransparency = 0.94,
		BorderSizePixel = 0,
		Parent = header,
	})

	-- Brand (left)
	local brand = new("Frame", {
		Name = "Brand",
		Position = UDim2.fromOffset(18, 0),
		Size = UDim2.new(0, 175, 1, 0),
		BackgroundTransparency = 1,
		Parent = header,
	})
	local statusDot = new("Frame", {
		AnchorPoint = Vector2.new(0, 0.5),
		Position = UDim2.new(0, 0, 0.5, 0),
		Size = UDim2.fromOffset(9, 9),
		BackgroundColor3 = theme.Colors.Accent,
		BorderSizePixel = 0,
		Parent = brand,
	}, { corner(99) }) :: Frame
	theme:Bind(statusDot, "BackgroundColor3", "Accent")

	local titleLbl = new("TextLabel", {
		BackgroundTransparency = 1,
		Position = UDim2.fromOffset(17, 0),
		Size = UDim2.new(0, 100, 1, 0),
		AutomaticSize = Enum.AutomaticSize.X,
		FontFace = fontSemi,
		Text = titleText,
		TextColor3 = theme.Colors.Text,
		TextSize = 14,
		TextXAlignment = Enum.TextXAlignment.Left,
		Parent = brand,
	}) :: TextLabel
	theme:Bind(titleLbl, "TextColor3", "Text")

	local activeBadge = new("TextLabel", {
		Name = "ActiveBadge",
		AnchorPoint = Vector2.new(0, 0.5),
		Position = UDim2.new(0, 96, 0.5, 0),
		Size = UDim2.fromOffset(44, 20),
		BackgroundColor3 = theme.Colors.Surface,
		FontFace = fontMono,
		Text = "0 on",
		TextColor3 = theme.Colors.Muted,
		TextSize = 11,
		Parent = brand,
	}, { corner(6) }) :: TextLabel
	theme:Bind(activeBadge, "BackgroundColor3", "Surface")
	theme:Bind(activeBadge, "TextColor3", "Muted")

	task.defer(function()
		activeBadge.Position = UDim2.new(0, 17 + titleLbl.TextBounds.X + 8, 0.5, 0)
	end)

	-- Center Sliding Pill Nav
	local navWrap = new("Frame", {
		Name = "NavPills",
		AnchorPoint = Vector2.new(0.5, 0.5),
		Position = UDim2.fromScale(0.5, 0.5),
		Size = UDim2.fromOffset(0, 32),
		AutomaticSize = Enum.AutomaticSize.X,
		BackgroundColor3 = theme.Colors.Surface,
		BorderSizePixel = 0,
		Parent = header,
	}, {
		corner(10),
	}) :: Frame
	theme:Bind(navWrap, "BackgroundColor3", "Surface")

	local navIndicator = new("Frame", {
		Name = "SlidingIndicator",
		Position = UDim2.fromOffset(3, 3),
		Size = UDim2.fromOffset(0, 26),
		BackgroundColor3 = theme.Colors.Accent,
		BorderSizePixel = 0,
		ZIndex = 1,
		Parent = navWrap,
	}, { corner(8) }) :: Frame
	theme:Bind(navIndicator, "BackgroundColor3", "Accent")

	local navBtnRow = new("Frame", {
		Name = "Buttons",
		Size = UDim2.fromOffset(0, 32),
		AutomaticSize = Enum.AutomaticSize.X,
		BackgroundTransparency = 1,
		ZIndex = 2,
		Parent = navWrap,
	}, {
		pad(3, 3, 3, 3),
		new("UIListLayout", {
			FillDirection = Enum.FillDirection.Horizontal,
			VerticalAlignment = Enum.VerticalAlignment.Center,
			Padding = UDim.new(0, 2),
			SortOrder = Enum.SortOrder.LayoutOrder,
		}),
	}) :: Frame

	-- Right controls: Search (Ctrl+K), Minimize (−), Close (×)
	local rightControls = new("Frame", {
		Name = "RightControls",
		AnchorPoint = Vector2.new(1, 0.5),
		Position = UDim2.new(1, -14, 0.5, 0),
		Size = UDim2.fromOffset(0, 30),
		AutomaticSize = Enum.AutomaticSize.X,
		BackgroundTransparency = 1,
		Parent = header,
	}, {
		new("UIListLayout", {
			FillDirection = Enum.FillDirection.Horizontal,
			VerticalAlignment = Enum.VerticalAlignment.Center,
			Padding = UDim.new(0, 6),
			SortOrder = Enum.SortOrder.LayoutOrder,
		}),
	}) :: Frame

	local searchBtn = new("TextButton", {
		Name = "SearchButton",
		Size = UDim2.fromOffset(108, 28),
		BackgroundColor3 = theme.Colors.Surface,
		FontFace = fontReg,
		Text = "",
		AutoButtonColor = false,
		LayoutOrder = 1,
		Parent = rightControls,
	}, { corner(8) }) :: TextButton
	theme:Bind(searchBtn, "BackgroundColor3", "Surface")

	local searchLbl = new("TextLabel", {
		BackgroundTransparency = 1,
		Position = UDim2.fromOffset(10, 0),
		Size = UDim2.new(0, 50, 1, 0),
		FontFace = fontReg,
		Text = "Search",
		TextColor3 = theme.Colors.Muted,
		TextSize = 12,
		TextXAlignment = Enum.TextXAlignment.Left,
		Parent = searchBtn,
	})
	theme:Bind(searchLbl, "TextColor3", "Muted")

	local searchHint = new("TextLabel", {
		AnchorPoint = Vector2.new(1, 0.5),
		Position = UDim2.new(1, -6, 0.5, 0),
		Size = UDim2.fromOffset(42, 18),
		BackgroundColor3 = theme.Colors.SurfaceHi,
		FontFace = fontMono,
		Text = "Ctrl+K",
		TextColor3 = theme.Colors.Dim,
		TextSize = 10,
		Parent = searchBtn,
	}, { corner(5) })
	theme:Bind(searchHint, "BackgroundColor3", "SurfaceHi")
	theme:Bind(searchHint, "TextColor3", "Dim")

	local minBtn = new("TextButton", {
		Name = "MinimizeButton",
		Size = UDim2.fromOffset(26, 26),
		BackgroundColor3 = theme.Colors.Surface,
		BackgroundTransparency = 1,
		FontFace = fontMed,
		Text = "−",
		TextColor3 = theme.Colors.Muted,
		TextSize = 16,
		AutoButtonColor = false,
		LayoutOrder = 2,
		Parent = rightControls,
	}, { corner(7) }) :: TextButton
	theme:Bind(minBtn, "TextColor3", "Muted")

	local closeBtn = new("TextButton", {
		Name = "CloseButton",
		Size = UDim2.fromOffset(26, 26),
		BackgroundColor3 = theme.Colors.Danger,
		BackgroundTransparency = 1,
		FontFace = fontMed,
		Text = "×",
		TextColor3 = theme.Colors.Muted,
		TextSize = 17,
		AutoButtonColor = false,
		LayoutOrder = 3,
		Parent = rightControls,
	}, { corner(7) }) :: TextButton
	theme:Bind(closeBtn, "TextColor3", "Muted")

	minBtn.MouseEnter:Connect(function()
		tween(minBtn, 0.14, { BackgroundTransparency = 0, BackgroundColor3 = theme.Colors.SurfaceHi, TextColor3 = theme.Colors.Text })
	end)
	minBtn.MouseLeave:Connect(function()
		tween(minBtn, 0.14, { BackgroundTransparency = 1, TextColor3 = theme.Colors.Muted })
	end)
	closeBtn.MouseEnter:Connect(function()
		tween(closeBtn, 0.14, { BackgroundTransparency = 0.82, BackgroundColor3 = theme.Colors.Danger, TextColor3 = theme.Colors.Danger })
	end)
	closeBtn.MouseLeave:Connect(function()
		tween(closeBtn, 0.14, { BackgroundTransparency = 1, TextColor3 = theme.Colors.Muted })
	end)

	-- Hide search pill cleanly on ultra-narrow mobile screens
	local function applyHeaderResponsive()
		local narrow = main.AbsoluteSize.X < 560
		searchBtn.Visible = not narrow
		brand.Size = UDim2.new(0, if narrow then 110 else 175, 1, 0)
		activeBadge.Visible = not narrow
		if winObj._activeTab then
			local btn = winObj._activeTab.Button
			local relX = btn.AbsolutePosition.X - navWrap.AbsolutePosition.X
			if btn.AbsoluteSize.X > 0 then
				navIndicator.Position = UDim2.fromOffset(relX, 3)
				navIndicator.Size = UDim2.fromOffset(btn.AbsoluteSize.X, 26)
			end
		end
	end
	track(main:GetPropertyChangedSignal("AbsoluteSize"):Connect(applyHeaderResponsive))
	task.defer(applyHeaderResponsive)

	-- Dragging the Window by the Header
	local dragging = false
	local dragStart = Vector2.zero
	local startPos = main.Position

	track(header.InputBegan:Connect(function(input)
		if input.UserInputType == Enum.UserInputType.MouseButton1 or input.UserInputType == Enum.UserInputType.Touch then
			dragging = true
			dragStart = input.Position
			startPos = main.Position
		end
	end))
	track(UserInputService.InputChanged:Connect(function(input)
		if dragging and (input.UserInputType == Enum.UserInputType.MouseMovement or input.UserInputType == Enum.UserInputType.Touch) then
			local delta = input.Position - dragStart
			main.Position = UDim2.new(
				startPos.X.Scale,
				startPos.X.Offset + delta.X,
				startPos.Y.Scale,
				startPos.Y.Offset + delta.Y
			)
		end
	end))
	track(UserInputService.InputEnded:Connect(function(input)
		if input.UserInputType == Enum.UserInputType.MouseButton1 or input.UserInputType == Enum.UserInputType.Touch then
			dragging = false
		end
	end))

	-- Body Container (holds tab pages)
	local body = new("Frame", {
		Name = "Body",
		Position = UDim2.fromOffset(0, 52),
		Size = UDim2.new(1, 0, 1, -52),
		BackgroundTransparency = 1,
		ZIndex = 2,
		Parent = main,
	}) :: Frame

	-- ========================================================================
	-- MINIMIZED FLOATING PILL
	-- ========================================================================
	local minPill = new("TextButton", {
		Name = "MinimizedPill",
		AnchorPoint = Vector2.new(0.5, 1),
		Position = UDim2.new(0.5, 0, 1, -22),
		Size = UDim2.fromOffset(192, 36),
		BackgroundColor3 = theme.Colors.Win,
		Text = "",
		Visible = false,
		AutoButtonColor = false,
		Parent = gui,
	}, {
		corner(99),
		stroke(theme.Colors.Hairline, 0.88, 1),
	}) :: TextButton
	theme:Bind(minPill, "BackgroundColor3", "Win")

	local minDot = new("Frame", {
		AnchorPoint = Vector2.new(0, 0.5),
		Position = UDim2.new(0, 14, 0.5, 0),
		Size = UDim2.fromOffset(8, 8),
		BackgroundColor3 = theme.Colors.Accent,
		BorderSizePixel = 0,
		Parent = minPill,
	}, { corner(99) })
	theme:Bind(minDot, "BackgroundColor3", "Accent")

	local minTitle = new("TextLabel", {
		BackgroundTransparency = 1,
		Position = UDim2.fromOffset(29, 0),
		Size = UDim2.new(0, 82, 1, 0),
		FontFace = fontSemi,
		Text = titleText,
		TextColor3 = theme.Colors.Text,
		TextSize = 12,
		TextXAlignment = Enum.TextXAlignment.Left,
		TextTruncate = Enum.TextTruncate.AtEnd,
		Parent = minPill,
	})
	theme:Bind(minTitle, "TextColor3", "Text")

	local minRestore = new("TextLabel", {
		BackgroundTransparency = 1,
		AnchorPoint = Vector2.new(1, 0.5),
		Position = UDim2.new(1, -14, 0.5, 0),
		Size = UDim2.fromOffset(60, 20),
		FontFace = fontMed,
		Text = "Restore",
		TextColor3 = theme.Colors.Accent,
		TextSize = 11,
		TextXAlignment = Enum.TextXAlignment.Right,
		Parent = minPill,
	})
	theme:Bind(minRestore, "TextColor3", "Accent")

	-- ========================================================================
	-- CUSTOM CURSOR (Dot + Lagging Ring strictly inside the window)
	-- ========================================================================
	local curDot = new("Frame", {
		Name = "CustomCursorDot",
		AnchorPoint = Vector2.new(0.5, 0.5),
		Size = UDim2.fromOffset(5, 5),
		BackgroundColor3 = theme.Colors.Accent,
		BorderSizePixel = 0,
		Visible = false,
		ZIndex = 300,
		Parent = gui,
	}, { corner(99) }) :: Frame
	theme:Bind(curDot, "BackgroundColor3", "Accent")

	local curRing = new("Frame", {
		Name = "CustomCursorRing",
		AnchorPoint = Vector2.new(0.5, 0.5),
		Size = UDim2.fromOffset(22, 22),
		BackgroundTransparency = 1,
		BorderSizePixel = 0,
		Visible = false,
		ZIndex = 299,
		Parent = gui,
	}, { corner(99), stroke(theme.Colors.Accent, 0.25, 1.5) }) :: Frame
	local curRingStroke = curRing:FindFirstChildOfClass("UIStroke") :: UIStroke
	theme:Bind(curRingStroke, "Color", "Accent")

	local pointerInWindow = false
	local ringPos = Vector2.zero
	local originalMouseIcon = UserInputService.MouseIconEnabled

	local function restoreSystemCursor()
		curDot.Visible = false
		curRing.Visible = false
		UserInputService.MouseIconEnabled = originalMouseIcon
	end

	-- ========================================================================
	-- ACTIVE COUNT UPDATER
	-- ========================================================================
	local function updateActiveCount()
		local count = 0
		for _, entry in pairs(winObj._elements) do
			if entry.Kind == "Toggle" and entry.Get() == true then
				count += 1
			end
		end
		activeBadge.Text = tostring(count) .. " on"
		for _, fn in ipairs(winObj._activeCountListeners) do
			task.spawn(fn, count)
		end
	end

	-- ========================================================================
	-- MODAL: REUSABLE CONFIRM POP-UP
	-- ========================================================================
	local modalOverlay = new("Frame", {
		Name = "ConfirmOverlay",
		Size = UDim2.fromScale(1, 1),
		BackgroundColor3 = Color3.fromRGB(6, 8, 10),
		BackgroundTransparency = 1,
		Visible = false,
		ZIndex = 80,
		Active = true,
		Parent = gui,
	}) :: Frame

	local modalCard = new("CanvasGroup", {
		Name = "ConfirmCard",
		AnchorPoint = Vector2.new(0.5, 0.5),
		Position = UDim2.fromScale(0.5, 0.5),
		Size = UDim2.fromOffset(360, 162),
		BackgroundColor3 = theme.Colors.Win,
		GroupTransparency = 1,
		ZIndex = 81,
		Parent = modalOverlay,
	}, {
		corner(16),
		stroke(theme.Colors.Hairline, 0.88, 1),
		pad(20),
	}) :: CanvasGroup
	theme:Bind(modalCard, "BackgroundColor3", "Win")
	local modalScale = new("UIScale", { Scale = 0.94, Parent = modalCard }) :: UIScale

	local modalTitle = new("TextLabel", {
		BackgroundTransparency = 1,
		Size = UDim2.new(1, 0, 0, 22),
		FontFace = fontSemi,
		Text = "Are you sure?",
		TextColor3 = theme.Colors.Text,
		TextSize = 15,
		TextXAlignment = Enum.TextXAlignment.Left,
		Parent = modalCard,
	}) :: TextLabel
	theme:Bind(modalTitle, "TextColor3", "Text")

	local modalMsg = new("TextLabel", {
		BackgroundTransparency = 1,
		Position = UDim2.fromOffset(0, 28),
		Size = UDim2.new(1, 0, 0, 44),
		FontFace = fontReg,
		Text = "This action cannot be undone.",
		TextColor3 = theme.Colors.Muted,
		TextSize = 12,
		TextWrapped = true,
		TextXAlignment = Enum.TextXAlignment.Left,
		TextYAlignment = Enum.TextYAlignment.Top,
		Parent = modalCard,
	}) :: TextLabel
	theme:Bind(modalMsg, "TextColor3", "Muted")

	local modalActions = new("Frame", {
		AnchorPoint = Vector2.new(1, 1),
		Position = UDim2.fromScale(1, 1),
		Size = UDim2.new(1, 0, 0, 34),
		BackgroundTransparency = 1,
		Parent = modalCard,
	}, {
		new("UIListLayout", {
			FillDirection = Enum.FillDirection.Horizontal,
			HorizontalAlignment = Enum.HorizontalAlignment.Right,
			VerticalAlignment = Enum.VerticalAlignment.Center,
			Padding = UDim.new(0, 8),
		}),
	}) :: Frame

	local cancelBtn = new("TextButton", {
		Size = UDim2.fromOffset(82, 32),
		BackgroundColor3 = theme.Colors.Surface,
		FontFace = fontMed,
		Text = "Cancel",
		TextColor3 = theme.Colors.Muted,
		TextSize = 12,
		AutoButtonColor = false,
		LayoutOrder = 1,
		Parent = modalActions,
	}, { corner(9) }) :: TextButton
	theme:Bind(cancelBtn, "BackgroundColor3", "Surface")
	theme:Bind(cancelBtn, "TextColor3", "Muted")

	local okBtn = new("TextButton", {
		Size = UDim2.fromOffset(102, 32),
		BackgroundColor3 = theme.Colors.Danger,
		FontFace = fontSemi,
		Text = "Confirm",
		TextColor3 = Color3.fromHex("#1C0909"),
		TextSize = 12,
		AutoButtonColor = false,
		LayoutOrder = 2,
		Parent = modalActions,
	}, { corner(9) }) :: TextButton

	local activeConfirm: { OnConfirm: (() -> ())?, OnCancel: (() -> ())? }? = nil

	local function closeConfirm(didConfirm: boolean)
		local cb = activeConfirm
		activeConfirm = nil
		tween(modalScale, 0.16, { Scale = 0.94 })
		tween(modalOverlay, 0.18, { BackgroundTransparency = 1 })
		local t = tween(modalCard, 0.16, { GroupTransparency = 1 })
		if t then
			t.Completed:Once(function()
				modalOverlay.Visible = false
			end)
		else
			modalOverlay.Visible = false
		end
		if cb then
			if didConfirm and cb.OnConfirm then
				task.spawn(cb.OnConfirm)
			elseif not didConfirm and cb.OnCancel then
				task.spawn(cb.OnCancel)
			end
		end
	end

	cancelBtn.Activated:Connect(function()
		closeConfirm(false)
	end)
	okBtn.Activated:Connect(function()
		closeConfirm(true)
	end)

	--[[
        Window:Confirm({
            Title = "Reset all?",
            Message = "Every setting returns to default. This cannot be undone.",
            ConfirmText = "Reset All",
            CancelText = "Cancel",
            Danger = true,
            OnConfirm = function() ... end,
            OnCancel = function() ... end,
        })
    ]]
	function winObj:Confirm(cOpts: { [string]: any })
		cOpts = cOpts or {}
		local isDanger = if cOpts.Danger ~= nil then cOpts.Danger else true
		modalTitle.Text = cOpts.Title or "Are you sure?"
		modalMsg.Text = cOpts.Message or "This action cannot be undone."
		cancelBtn.Text = cOpts.CancelText or "Cancel"
		okBtn.Text = cOpts.ConfirmText or "Confirm"
		okBtn.BackgroundColor3 = if isDanger then theme.Colors.Danger else theme.Colors.Accent
		okBtn.TextColor3 = if isDanger then Color3.fromHex("#1C0909") else theme.Colors.AccentInk
		activeConfirm = { OnConfirm = cOpts.OnConfirm, OnCancel = cOpts.OnCancel }
		modalOverlay.Visible = true
		tween(modalOverlay, 0.18, { BackgroundTransparency = 0.35 })
		tween(modalCard, 0.2, { GroupTransparency = 0 })
		tween(modalScale, 0.22, { Scale = 1 }, Enum.EasingStyle.Back)
	end

	-- ========================================================================
	-- QUICK SEARCH PALETTE (Ctrl+K)
	-- ========================================================================
	local searchOverlay = new("Frame", {
		Name = "SearchOverlay",
		Size = UDim2.fromScale(1, 1),
		BackgroundColor3 = Color3.fromRGB(6, 8, 10),
		BackgroundTransparency = 1,
		Visible = false,
		ZIndex = 70,
		Active = true,
		Parent = gui,
	}) :: Frame

	local searchCard = new("CanvasGroup", {
		AnchorPoint = Vector2.new(0.5, 0),
		Position = UDim2.new(0.5, 0, 0.18, 0),
		Size = UDim2.fromOffset(420, 300),
		BackgroundColor3 = theme.Colors.Win,
		GroupTransparency = 1,
		ZIndex = 71,
		Parent = searchOverlay,
	}, {
		corner(16),
		stroke(theme.Colors.Hairline, 0.88, 1),
	}) :: CanvasGroup
	theme:Bind(searchCard, "BackgroundColor3", "Win")

	local searchInput = new("TextBox", {
		Size = UDim2.new(1, -56, 0, 44),
		Position = UDim2.fromOffset(16, 0),
		BackgroundTransparency = 1,
		FontFace = fontReg,
		PlaceholderText = "Jump to any function or setting...",
		PlaceholderColor3 = theme.Colors.Dim,
		Text = "",
		TextColor3 = theme.Colors.Text,
		TextSize = 13,
		TextXAlignment = Enum.TextXAlignment.Left,
		ClearTextOnFocus = false,
		Parent = searchCard,
	}) :: TextBox
	theme:Bind(searchInput, "TextColor3", "Text")

	local searchEsc = new("TextButton", {
		AnchorPoint = Vector2.new(1, 0),
		Position = UDim2.new(1, -12, 0, 11),
		Size = UDim2.fromOffset(36, 22),
		BackgroundColor3 = theme.Colors.Surface,
		FontFace = fontMono,
		Text = "ESC",
		TextColor3 = theme.Colors.Muted,
		TextSize = 10,
		AutoButtonColor = false,
		Parent = searchCard,
	}, { corner(6) }) :: TextButton
	theme:Bind(searchEsc, "BackgroundColor3", "Surface")
	theme:Bind(searchEsc, "TextColor3", "Muted")

	new("Frame", {
		Position = UDim2.fromOffset(0, 44),
		Size = UDim2.new(1, 0, 0, 1),
		BackgroundColor3 = Color3.new(1, 1, 1),
		BackgroundTransparency = 0.94,
		BorderSizePixel = 0,
		Parent = searchCard,
	})

	local searchResults = new("ScrollingFrame", {
		Position = UDim2.fromOffset(0, 46),
		Size = UDim2.new(1, 0, 1, -50),
		BackgroundTransparency = 1,
		ScrollBarThickness = 3,
		ScrollBarImageColor3 = theme.Colors.SurfaceHi,
		CanvasSize = UDim2.fromOffset(0, 0),
		AutomaticCanvasSize = Enum.AutomaticSize.Y,
		BorderSizePixel = 0,
		Parent = searchCard,
	}, {
		pad(8, 8, 8, 8),
		new("UIListLayout", { Padding = UDim.new(0, 3), SortOrder = Enum.SortOrder.LayoutOrder }),
	}) :: ScrollingFrame

	local function closeSearch()
		tween(searchOverlay, 0.14, { BackgroundTransparency = 1 })
		local t = tween(searchCard, 0.14, { GroupTransparency = 1 })
		if t then
			t.Completed:Once(function()
				searchOverlay.Visible = false
			end)
		else
			searchOverlay.Visible = false
		end
	end

	local function populateSearch(query: string)
		for _, ch in ipairs(searchResults:GetChildren()) do
			if ch:IsA("TextButton") then
				ch:Destroy()
			end
		end
		local q = string.lower(query)
		for _, entry in ipairs(winObj._searchIndex) do
			if q == "" or string.find(string.lower(entry.Title), q, 1, true) or string.find(string.lower(entry.Section), q, 1, true) then
				local row = new("TextButton", {
					Size = UDim2.new(1, 0, 0, 34),
					BackgroundColor3 = theme.Colors.Surface,
					BackgroundTransparency = 1,
					Text = "",
					AutoButtonColor = false,
					Parent = searchResults,
				}, { corner(8) }) :: TextButton
				new("TextLabel", {
					BackgroundTransparency = 1,
					Position = UDim2.fromOffset(10, 0),
					Size = UDim2.new(0.66, 0, 1, 0),
					FontFace = fontReg,
					Text = entry.Title,
					TextColor3 = theme.Colors.Text,
					TextSize = 13,
					TextXAlignment = Enum.TextXAlignment.Left,
					TextTruncate = Enum.TextTruncate.AtEnd,
					Parent = row,
				})
				new("TextLabel", {
					BackgroundTransparency = 1,
					AnchorPoint = Vector2.new(1, 0),
					Position = UDim2.new(1, -10, 0, 0),
					Size = UDim2.new(0.32, 0, 1, 0),
					FontFace = fontMono,
					Text = entry.Tab .. " · " .. entry.Section,
					TextColor3 = theme.Colors.Dim,
					TextSize = 10,
					TextXAlignment = Enum.TextXAlignment.Right,
					TextTruncate = Enum.TextTruncate.AtEnd,
					Parent = row,
				})
				row.MouseEnter:Connect(function()
					tween(row, 0.1, { BackgroundTransparency = 0.2 })
				end)
				row.MouseLeave:Connect(function()
					tween(row, 0.1, { BackgroundTransparency = 1 })
				end)
				row.Activated:Connect(function()
					closeSearch()
					winObj:SelectTab(entry.Tab)
				end)
			end
		end
	end

	local function openSearch()
		searchInput.Text = ""
		populateSearch("")
		searchOverlay.Visible = true
		tween(searchOverlay, 0.16, { BackgroundTransparency = 0.35 })
		tween(searchCard, 0.18, { GroupTransparency = 0 })
		task.defer(function()
			searchInput:CaptureFocus()
		end)
	end

	searchBtn.Activated:Connect(openSearch)
	searchEsc.Activated:Connect(closeSearch)
	searchInput:GetPropertyChangedSignal("Text"):Connect(function()
		populateSearch(searchInput.Text)
	end)

	-- ========================================================================
	-- WINDOW STATE CONTROLS (Minimize / Restore / Close / Destroy)
	-- ========================================================================
	function winObj:SetMinimized(state: boolean)
		self._minimized = state
		if state then
			restoreSystemCursor()
			tween(mainScale, 0.2, { Scale = 0.92 })
			local t = tween(main, 0.2, { GroupTransparency = 1 })
			if t then
				t.Completed:Once(function()
					if self._minimized then
						main.Visible = false
						minPill.Visible = true
					end
				end)
			else
				main.Visible = false
				minPill.Visible = true
			end
		else
			minPill.Visible = false
			main.Visible = true
			tween(main, 0.22, { GroupTransparency = 0 })
			tween(mainScale, 0.24, { Scale = 1 }, Enum.EasingStyle.Back)
		end
	end

	function winObj:SetVisible(state: boolean)
		self._hidden = not state
		if state then
			self._minimized = false
			minPill.Visible = false
			main.Visible = true
			tween(main, 0.22, { GroupTransparency = 0 })
			tween(mainScale, 0.24, { Scale = 1 }, Enum.EasingStyle.Back)
		else
			restoreSystemCursor()
			tween(mainScale, 0.18, { Scale = 0.94 })
			local t = tween(main, 0.18, { GroupTransparency = 1 })
			if t then
				t.Completed:Once(function()
					if self._hidden then
						main.Visible = false
					end
				end)
			else
				main.Visible = false
			end
		end
	end

	function winObj:Destroy()
		if self._destroyed then
			return
		end
		self._destroyed = true
		restoreSystemCursor()
		for _, conn in ipairs(self._connections) do
			conn:Disconnect()
		end
		table.clear(self._connections)
		if gui.Parent then
			gui:Destroy()
		end
	end

	minBtn.Activated:Connect(function()
		winObj:SetMinimized(true)
		OrbitUI:Notify({ Title = titleText .. " minimized", Message = "Click the bottom pill to restore.", Type = "info", Duration = 2.2 })
	end)
	minPill.Activated:Connect(function()
		winObj:SetMinimized(false)
	end)
	closeBtn.Activated:Connect(function()
		if winObj._confirmClose then
			winObj:Confirm({
				Title = "Close " .. titleText .. "?",
				Message = "Unsaved changes may be lost. Press " .. keyCodeToString(winObj._toggleKey) .. " to toggle back.",
				ConfirmText = "Close Hub",
				Danger = true,
				OnConfirm = function()
					winObj:SetVisible(false)
					OrbitUI:Notify({
						Title = titleText .. " closed",
						Message = "Press " .. keyCodeToString(winObj._toggleKey) .. " to reopen.",
						Type = "warning",
						Duration = 2.6,
					})
				end,
			})
		else
			winObj:SetVisible(false)
		end
	end)

	-- ========================================================================
	-- RENDER LOOP: BACKDROP + CUSTOM CURSOR
	-- ========================================================================
	local currentGlowPos: Vector2? = nil
	track(RunService.RenderStepped:Connect(function(dt)
		if winObj._destroyed then
			return
		end

		local guiInset = GuiService:GetGuiInset()
		local rawMouse = UserInputService:GetMouseLocation()
		local mp = rawMouse - guiInset -- aligns cleanly with CoreUISafeInsets ScreenGui
		local absPos = main.AbsolutePosition
		local absSize = main.AbsoluteSize
		local relX = mp.X - absPos.X
		local relY = mp.Y - absPos.Y
		local inside = main.Visible and relX >= 0 and relX <= absSize.X and relY >= 0 and relY <= absSize.Y and not modalOverlay.Visible and not searchOverlay.Visible

		-- Custom cursor update
		local useMouse = UserInputService.PreferredInput == Enum.PreferredInput.KeyboardAndMouse
		if winObj._customCursor and inside and useMouse then
			if not pointerInWindow then
				pointerInWindow = true
				originalMouseIcon = UserInputService.MouseIconEnabled
				UserInputService.MouseIconEnabled = false
				ringPos = mp
			end
			curDot.Visible = true
			curRing.Visible = true
			curDot.Position = UDim2.fromOffset(mp.X, mp.Y)
			ringPos = ringPos:Lerp(mp, math.clamp(dt * 14, 0, 1))
			curRing.Position = UDim2.fromOffset(ringPos.X, ringPos.Y)
		elseif pointerInWindow then
			pointerInWindow = false
			restoreSystemCursor()
		end

		-- Stop backdrop animation when hidden or reduced motion enabled
		if not main.Visible or GuiService.ReducedMotionEnabled then
			return
		end

		-- Smooth cursor spotlight inside window
		local targetGlow = Vector2.new(
			if inside then relX else absSize.X * 0.5,
			if inside then relY else absSize.Y * 0.35
		)
		if not currentGlowPos then
			currentGlowPos = targetGlow
		else
			currentGlowPos = currentGlowPos:Lerp(targetGlow, math.clamp(dt * 6, 0, 1))
		end
		glow.Position = UDim2.fromOffset(currentGlowPos.X, currentGlowPos.Y)

		-- Animate constellation stars & pooled lines
		if winObj._backdropMode == "Space" and absSize.X > 10 and absSize.Y > 10 then
			for _, st in ipairs(stars) do
				st.x += st.vx * dt
				st.y += st.vy * dt
				if st.x < 0 then st.x = 1 elseif st.x > 1 then st.x = 0 end
				if st.y < 0 then st.y = 1 elseif st.y > 1 then st.y = 0 end
				st.frame.Position = UDim2.fromOffset(st.x * absSize.X, st.y * absSize.Y)
			end

			local lineIdx = 0
			local maxDist = 110
			for i = 1, STAR_COUNT do
				local a = stars[i]
				local ax, ay = a.x * absSize.X, a.y * absSize.Y
				-- Link to cursor
				if inside and lineIdx < MAX_LINES then
					local dx, dy = relX - ax, relY - ay
					local d = math.sqrt(dx * dx + dy * dy)
					if d < 130 then
						lineIdx += 1
						local ln = linePool[lineIdx]
						ln.Visible = true
						ln.Position = UDim2.fromOffset((ax + relX) * 0.5, (ay + relY) * 0.5)
						ln.Size = UDim2.fromOffset(d, 1)
						ln.Rotation = math.deg(math.atan2(dy, dx))
						ln.BackgroundColor3 = theme.Colors.Accent
						ln.BackgroundTransparency = 1 - ((1 - d / 130) * 0.35)
					end
				end
				-- Link nearby stars
				for j = i + 1, STAR_COUNT do
					if lineIdx >= MAX_LINES then
						break
					end
					local b = stars[j]
					local bx, by = b.x * absSize.X, b.y * absSize.Y
					local dx, dy = bx - ax, by - ay
					local d = math.sqrt(dx * dx + dy * dy)
					if d < maxDist then
						lineIdx += 1
						local ln = linePool[lineIdx]
						ln.Visible = true
						ln.Position = UDim2.fromOffset((ax + bx) * 0.5, (ay + by) * 0.5)
						ln.Size = UDim2.fromOffset(d, 1)
						ln.Rotation = math.deg(math.atan2(dy, dx))
						ln.BackgroundColor3 = Color3.new(1, 1, 1)
						ln.BackgroundTransparency = 1 - ((1 - d / maxDist) * 0.14)
					end
				end
			end
			for k = lineIdx + 1, MAX_LINES do
				linePool[k].Visible = false
			end
		end
	end))

	-- ========================================================================
	-- GLOBAL KEYBOARD SHORTCUTS (Toggle UI, Ctrl+K, Escape, Keybind Elements)
	-- ========================================================================
	track(UserInputService.InputBegan:Connect(function(input, gp)
		if winObj._destroyed then
			return
		end
		-- Active keybind capture takes top priority
		if winObj._activeKeybindCapture then
			if input.UserInputType == Enum.UserInputType.Keyboard then
				local cap = winObj._activeKeybindCapture
				winObj._activeKeybindCapture = nil
				if input.KeyCode == Enum.KeyCode.Escape then
					cap(Enum.KeyCode.Unknown)
				else
					cap(input.KeyCode)
				end
			end
			return
		end

		if gp then
			return
		end

		if input.UserInputType == Enum.UserInputType.Keyboard then
			if input.KeyCode == Enum.KeyCode.Escape then
				if modalOverlay.Visible then
					closeConfirm(false)
					return
				elseif searchOverlay.Visible then
					closeSearch()
					return
				end
			end

			local ctrlHeld = UserInputService:IsKeyDown(Enum.KeyCode.LeftControl) or UserInputService:IsKeyDown(Enum.KeyCode.RightControl)
			if ctrlHeld and input.KeyCode == Enum.KeyCode.K then
				if searchOverlay.Visible then
					closeSearch()
				else
					openSearch()
				end
				return
			end

			if winObj._toggleKey ~= Enum.KeyCode.Unknown and input.KeyCode == winObj._toggleKey then
				winObj:SetVisible(not main.Visible or winObj._hidden)
				return
			end

			for _, kb in ipairs(winObj._keybinds) do
				local k = kb.GetKey()
				if typeof(k) == "EnumItem" and k ~= Enum.KeyCode.Unknown and input.KeyCode == k then
					kb.TriggerDown()
				end
			end
		end
	end))

	track(UserInputService.InputEnded:Connect(function(input)
		if input.UserInputType == Enum.UserInputType.Keyboard then
			for _, kb in ipairs(winObj._keybinds) do
				local k = kb.GetKey()
				if typeof(k) == "EnumItem" and k ~= Enum.KeyCode.Unknown and input.KeyCode == k then
					kb.TriggerUp()
				end
			end
		end
	end))

	-- ========================================================================
	-- SAVING / CONFIG API
	-- ========================================================================
	function winObj:Serialize(): { [string]: any }
		local flagData = {}
		for flag, entry in pairs(self._elements) do
			flagData[flag] = serializeValue(entry.Get())
		end
		return {
			palette = self._theme.Name,
			backdrop = self._backdropMode,
			customCursor = self._customCursor,
			toggleKey = keyCodeToString(self._toggleKey),
			flags = flagData,
		}
	end

	function winObj:ExportJSON(): string
		return HttpService:JSONEncode(self:Serialize())
	end

	function winObj:ApplyData(data: { [string]: any }, silent: boolean?)
		if type(data) ~= "table" then
			return false
		end
		if data.palette and OrbitUI.Palettes[data.palette] then
			self._theme:Set(data.palette)
		end
		if data.backdrop then
			self:SetBackdrop(data.backdrop)
		end
		if type(data.customCursor) == "boolean" then
			self._customCursor = data.customCursor
		end
		if type(data.toggleKey) == "string" then
			self._toggleKey = stringToKeyCode(data.toggleKey)
		end
		if type(data.flags) == "table" then
			for flag, raw in pairs(data.flags) do
				local entry = self._elements[flag]
				if entry then
					entry.Set(deserializeValue(raw), silent)
				end
			end
		end
		updateActiveCount()
		return true
	end

	function winObj:ImportJSON(jsonStr: string): boolean
		local ok, decoded = pcall(function()
			return HttpService:JSONDecode(jsonStr)
		end)
		if not ok or type(decoded) ~= "table" then
			return false
		end
		return self:ApplyData(decoded, false)
	end

	function winObj:SaveConfig(name: string): boolean
		local clean = string.gsub(name or "", "[^%w_%- ]", "")
		if clean == "" then
			return false
		end
		return self._storage.Write(clean, self:ExportJSON())
	end

	function winObj:LoadConfig(name: string): boolean
		local raw = self._storage.Read(name)
		if not raw then
			return false
		end
		return self:ImportJSON(raw)
	end

	function winObj:DeleteConfig(name: string): boolean
		return self._storage.Delete(name)
	end

	function winObj:ListConfigs(): { string }
		return self._storage.List()
	end

	function winObj:ResetAll()
		for _, entry in pairs(self._elements) do
			entry.Set(entry.Default, false)
		end
		self._theme:Set("Mint")
		self:SetBackdrop("Space")
		self._customCursor = true
		self._toggleKey = Enum.KeyCode.RightShift
		updateActiveCount()
	end

	-- ========================================================================
	-- TAB & ELEMENT BUILDER API
	-- ========================================================================
	local function updateNavIndicator()
		local active = winObj._activeTab
		if not active then
			return
		end
		local btn = active.Button
		local relX = btn.AbsolutePosition.X - navWrap.AbsolutePosition.X
		if navWrap.AbsoluteSize.X > 0 and btn.AbsoluteSize.X > 0 then
			tween(navIndicator, 0.24, {
				Position = UDim2.fromOffset(relX, 3),
				Size = UDim2.fromOffset(btn.AbsoluteSize.X, 26),
			})
		end
		for _, t in ipairs(winObj._tabs) do
			local isAct = (t == active)
			tween(t.Button, 0.18, {
				TextColor3 = if isAct then theme.Colors.AccentInk else theme.Colors.Muted,
			})
		end
	end
	theme:OnChange(function()
		updateNavIndicator()
	end)

	function winObj:SelectTab(tabName: string)
		for _, t in ipairs(self._tabs) do
			if t.Name == tabName then
				self._activeTab = t
				for _, other in ipairs(self._tabs) do
					local isAct = (other == t)
					if isAct then
						other.Page.Visible = true
						other.Page.GroupTransparency = 1
						tween(other.Page, 0.18, { GroupTransparency = 0 })
					else
						other.Page.Visible = false
					end
				end
				updateNavIndicator()
				task.defer(updateNavIndicator)
				return
			end
		end
	end

	function winObj:AddTab(tabName: string)
		local btn = new("TextButton", {
			Name = "Tab_" .. tabName,
			Size = UDim2.fromOffset(0, 26),
			AutomaticSize = Enum.AutomaticSize.X,
			BackgroundTransparency = 1,
			FontFace = fontMed,
			Text = tabName,
			TextColor3 = theme.Colors.Muted,
			TextSize = 12,
			AutoButtonColor = false,
			LayoutOrder = #self._tabs + 1,
			Parent = navBtnRow,
		}, { pad(0, 14, 0, 14) }) :: TextButton

		local page = new("CanvasGroup", {
			Name = "Page_" .. tabName,
			Size = UDim2.fromScale(1, 1),
			BackgroundTransparency = 1,
			Visible = false,
			GroupTransparency = 1,
			Parent = body,
		}) :: CanvasGroup

		-- Responsive 2-column scrollable page
		local scroll = new("ScrollingFrame", {
			Size = UDim2.fromScale(1, 1),
			BackgroundTransparency = 1,
			BorderSizePixel = 0,
			ScrollBarThickness = 3,
			ScrollBarImageColor3 = theme.Colors.SurfaceHi,
			CanvasSize = UDim2.fromOffset(0, 0),
			AutomaticCanvasSize = Enum.AutomaticSize.Y,
			Parent = page,
		}, { pad(18, 18, 18, 18) }) :: ScrollingFrame

		local colsFrame = new("Frame", {
			Size = UDim2.new(1, 0, 0, 0),
			AutomaticSize = Enum.AutomaticSize.Y,
			BackgroundTransparency = 1,
			Parent = scroll,
		}) :: Frame

		local leftCol = new("Frame", {
			Name = "LeftColumn",
			Size = UDim2.new(0.5, -8, 0, 0),
			AutomaticSize = Enum.AutomaticSize.Y,
			BackgroundTransparency = 1,
			Parent = colsFrame,
		}, {
			new("UIListLayout", { Padding = UDim.new(0, 14), SortOrder = Enum.SortOrder.LayoutOrder }),
		}) :: Frame

		local rightCol = new("Frame", {
			Name = "RightColumn",
			AnchorPoint = Vector2.new(1, 0),
			Position = UDim2.fromScale(1, 0),
			Size = UDim2.new(0.5, -8, 0, 0),
			AutomaticSize = Enum.AutomaticSize.Y,
			BackgroundTransparency = 1,
			Parent = colsFrame,
		}, {
			new("UIListLayout", { Padding = UDim.new(0, 14), SortOrder = Enum.SortOrder.LayoutOrder }),
		}) :: Frame

		-- Stack cleanly into 1 column on narrow screens
		local singleCol = new("UIListLayout", { Padding = UDim.new(0, 14), SortOrder = Enum.SortOrder.LayoutOrder })
		local function updateCols()
			local narrow = main.AbsoluteSize.X < 620
			if narrow then
				leftCol.Size = UDim2.new(1, 0, 0, 0)
				rightCol.Size = UDim2.new(1, 0, 0, 0)
				rightCol.AnchorPoint = Vector2.zero
				rightCol.Position = UDim2.fromOffset(0, 0)
				singleCol.Parent = colsFrame
			else
				singleCol.Parent = nil
				leftCol.Size = UDim2.new(0.5, -8, 0, 0)
				leftCol.Position = UDim2.fromOffset(0, 0)
				rightCol.Size = UDim2.new(0.5, -8, 0, 0)
				rightCol.AnchorPoint = Vector2.new(1, 0)
				rightCol.Position = UDim2.fromScale(1, 0)
			end
		end
		track(main:GetPropertyChangedSignal("AbsoluteSize"):Connect(updateCols))
		task.defer(updateCols)

		local tabObj = {
			Name = tabName,
			Button = btn,
			Page = page,
			_left = leftCol,
			_right = rightCol,
			_secCount = 0,
		}
		table.insert(self._tabs, tabObj)

		btn.Activated:Connect(function()
			self:SelectTab(tabName)
		end)

		if #self._tabs == 1 then
			task.defer(function()
				self:SelectTab(tabName)
			end)
		end

		-- ====================================================================
		-- SECTION (Translucent slightly brighter lifted block)
		-- ====================================================================
		function tabObj:AddSection(sectionTitle: string, side: string?)
			self._secCount += 1
			local targetCol =
				if side == "Right" then self._right
				elseif side == "Left" then self._left
				elseif self._secCount % 2 == 1 then self._left
				else self._right

			local block = new("Frame", {
				Name = "Section_" .. sectionTitle,
				Size = UDim2.new(1, 0, 0, 0),
				AutomaticSize = Enum.AutomaticSize.Y,
				BackgroundColor3 = theme.Colors.Block,
				BackgroundTransparency = 0.14,
				LayoutOrder = self._secCount,
				Parent = targetCol,
			}, {
				corner(14),
				stroke(theme.Colors.Hairline, 0.93, 1),
				pad(14, 16, 14, 16),
				new("UIListLayout", { Padding = UDim.new(0, 6), SortOrder = Enum.SortOrder.LayoutOrder }),
			}) :: Frame
			theme:Bind(block, "BackgroundColor3", "Block")

			local heading = new("TextLabel", {
				Name = "Heading",
				Size = UDim2.new(1, 0, 0, 18),
				BackgroundTransparency = 1,
				FontFace = fontSemi,
				Text = string.upper(sectionTitle),
				TextColor3 = theme.Colors.Dim,
				TextSize = 11,
				TextXAlignment = Enum.TextXAlignment.Left,
				LayoutOrder = 0,
				Parent = block,
			}) :: TextLabel
			theme:Bind(heading, "TextColor3", "Dim")

			local secObj = { _block = block, _order = 0 }

			local function nextOrder(): number
				secObj._order += 1
				return secObj._order
			end

			local function registerSearch(elTitle: string, kind: string)
				table.insert(winObj._searchIndex, {
					Tab = tabName,
					Section = sectionTitle,
					Title = elTitle,
					Kind = kind,
				})
			end

			-- ----------------------------------------------------------------
			-- LABEL
			-- ----------------------------------------------------------------
			function secObj:AddLabel(text: string)
				local lbl = new("TextLabel", {
					Size = UDim2.new(1, 0, 0, 0),
					AutomaticSize = Enum.AutomaticSize.Y,
					BackgroundTransparency = 1,
					FontFace = fontReg,
					Text = text,
					TextColor3 = theme.Colors.Muted,
					TextSize = 12,
					TextWrapped = true,
					TextXAlignment = Enum.TextXAlignment.Left,
					LayoutOrder = nextOrder(),
					Parent = block,
				}) :: TextLabel
				theme:Bind(lbl, "TextColor3", "Muted")
				return {
					Set = function(_, newText: string)
						lbl.Text = newText
					end,
				}
			end

			-- ----------------------------------------------------------------
			-- BUTTON
			-- ----------------------------------------------------------------
			function secObj:AddButton(bOpts: { Title: string, Style: string?, Callback: (() -> ())? })
				local styleName = bOpts.Style or "Secondary" -- "Primary" | "Secondary" | "Danger"
				local btnEl = new("TextButton", {
					Size = UDim2.new(1, 0, 0, 34),
					BackgroundColor3 =
						if styleName == "Primary" then theme.Colors.Accent
						elseif styleName == "Danger" then theme.Colors.Danger
						else theme.Colors.Surface,
					BackgroundTransparency = if styleName == "Danger" then 0.85 else 0,
					FontFace = if styleName == "Primary" then fontSemi else fontMed,
					Text = bOpts.Title or "Button",
					TextColor3 =
						if styleName == "Primary" then theme.Colors.AccentInk
						elseif styleName == "Danger" then theme.Colors.Danger
						else theme.Colors.Text,
					TextSize = 12,
					AutoButtonColor = false,
					LayoutOrder = nextOrder(),
					Parent = block,
				}, { corner(9) }) :: TextButton

				if styleName == "Primary" then
					theme:Bind(btnEl, "BackgroundColor3", "Accent")
					theme:Bind(btnEl, "TextColor3", "AccentInk")
				elseif styleName == "Secondary" then
					theme:Bind(btnEl, "BackgroundColor3", "Surface")
					theme:Bind(btnEl, "TextColor3", "Text")
				end

				btnEl.MouseEnter:Connect(function()
					if styleName == "Secondary" then
						tween(btnEl, 0.12, { BackgroundColor3 = theme.Colors.SurfaceHi })
					end
				end)
				btnEl.MouseLeave:Connect(function()
					if styleName == "Secondary" then
						tween(btnEl, 0.12, { BackgroundColor3 = theme.Colors.Surface })
					end
				end)
				btnEl.Activated:Connect(function()
					if bOpts.Callback then
						task.spawn(bOpts.Callback)
					end
				end)

				registerSearch(bOpts.Title or "Button", "Button")
				return { Instance = btnEl }
			end

			-- ----------------------------------------------------------------
			-- TOGGLE
			-- ----------------------------------------------------------------
			function secObj:AddToggle(tOpts: { Flag: string?, Title: string, Default: boolean?, Callback: ((boolean) -> ())? })
				local state = tOpts.Default == true
				local flag = tOpts.Flag

				local row = new("TextButton", {
					Size = UDim2.new(1, 0, 0, 30),
					BackgroundTransparency = 1,
					Text = "",
					AutoButtonColor = false,
					LayoutOrder = nextOrder(),
					Parent = block,
				}) :: TextButton

				local lbl = new("TextLabel", {
					Size = UDim2.new(1, -44, 1, 0),
					BackgroundTransparency = 1,
					FontFace = fontReg,
					Text = tOpts.Title or "Toggle",
					TextColor3 = if state then theme.Colors.Text else theme.Colors.Muted,
					TextSize = 13,
					TextXAlignment = Enum.TextXAlignment.Left,
					TextTruncate = Enum.TextTruncate.AtEnd,
					Parent = row,
				}) :: TextLabel
				theme:Bind(lbl, "TextColor3", function()
					return if state then theme.Colors.Text else theme.Colors.Muted
				end)

				local trackFrame = new("Frame", {
					AnchorPoint = Vector2.new(1, 0.5),
					Position = UDim2.new(1, 0, 0.5, 0),
					Size = UDim2.fromOffset(34, 18),
					BackgroundColor3 = if state then theme.Colors.Accent else theme.Colors.SurfaceHi,
					BorderSizePixel = 0,
					Parent = row,
				}, { corner(99) }) :: Frame
				theme:Bind(trackFrame, "BackgroundColor3", function()
					return if state then theme.Colors.Accent else theme.Colors.SurfaceHi
				end)

				local knob = new("Frame", {
					AnchorPoint = Vector2.new(0, 0.5),
					Position = UDim2.new(0, if state then 19 else 3, 0.5, 0),
					Size = UDim2.fromOffset(12, 12),
					BackgroundColor3 = if state then theme.Colors.AccentInk else Color3.fromHex("#6C7483"),
					BorderSizePixel = 0,
					Parent = trackFrame,
				}, { corner(99) }) :: Frame
				theme:Bind(knob, "BackgroundColor3", function()
					return if state then theme.Colors.AccentInk else Color3.fromHex("#6C7483")
				end)

				local function apply(val: boolean, silent: boolean?)
					state = val == true
					if flag then
						winObj.Flags[flag] = state
					end
					tween(trackFrame, 0.16, { BackgroundColor3 = if state then theme.Colors.Accent else theme.Colors.SurfaceHi })
					tween(lbl, 0.16, { TextColor3 = if state then theme.Colors.Text else theme.Colors.Muted })
					tween(knob, 0.16, {
						Position = UDim2.new(0, if state then 19 else 3, 0.5, 0),
						BackgroundColor3 = if state then theme.Colors.AccentInk else Color3.fromHex("#6C7483"),
					})
					updateActiveCount()
					if not silent and tOpts.Callback then
						task.spawn(tOpts.Callback, state)
					end
				end

				row.Activated:Connect(function()
					apply(not state, false)
				end)

				local api = {
					Get = function()
						return state
					end,
					Set = function(_, v: boolean, silent: boolean?)
						apply(v, silent)
					end,
				}
				if flag then
					winObj.Flags[flag] = state
					winObj._elements[flag] = {
						Kind = "Toggle",
						Default = tOpts.Default == true,
						Get = api.Get,
						Set = function(v: any, silent: boolean?)
							apply(v == true, silent)
						end,
					}
				end
				registerSearch(tOpts.Title or "Toggle", "Toggle")
				updateActiveCount()
				return api
			end

			-- ----------------------------------------------------------------
			-- SLIDER
			-- ----------------------------------------------------------------
			function secObj:AddSlider(sOpts: { Flag: string?, Title: string, Min: number?, Max: number?, Step: number?, Default: number?, Suffix: string?, Callback: ((number) -> ())? })
				local minV = sOpts.Min or 0
				local maxV = sOpts.Max or 100
				local step = sOpts.Step or 1
				local suffix = sOpts.Suffix or ""
				local value = math.clamp(roundStep(sOpts.Default or minV, step), minV, maxV)
				local flag = sOpts.Flag

				local container = new("Frame", {
					Size = UDim2.new(1, 0, 0, 44),
					BackgroundTransparency = 1,
					LayoutOrder = nextOrder(),
					Parent = block,
				}) :: Frame

				local lbl = new("TextLabel", {
					Size = UDim2.new(1, -68, 0, 20),
					BackgroundTransparency = 1,
					FontFace = fontReg,
					Text = sOpts.Title or "Slider",
					TextColor3 = theme.Colors.Muted,
					TextSize = 13,
					TextXAlignment = Enum.TextXAlignment.Left,
					Parent = container,
				}) :: TextLabel
				theme:Bind(lbl, "TextColor3", "Muted")

				local badge = new("TextLabel", {
					AnchorPoint = Vector2.new(1, 0),
					Position = UDim2.fromScale(1, 0),
					Size = UDim2.fromOffset(0, 20),
					AutomaticSize = Enum.AutomaticSize.X,
					BackgroundColor3 = theme.Colors.Surface,
					FontFace = fontMono,
					Text = formatNumber(value, step) .. suffix,
					TextColor3 = theme.Colors.Text,
					TextSize = 11,
					Parent = container,
				}, { corner(6), pad(0, 7, 0, 7) }) :: TextLabel
				theme:Bind(badge, "BackgroundColor3", "Surface")
				theme:Bind(badge, "TextColor3", "Text")

				local hit = new("TextButton", {
					Position = UDim2.fromOffset(0, 24),
					Size = UDim2.new(1, 0, 0, 18),
					BackgroundTransparency = 1,
					Text = "",
					AutoButtonColor = false,
					Parent = container,
				}) :: TextButton

				local barBg = new("Frame", {
					AnchorPoint = Vector2.new(0, 0.5),
					Position = UDim2.fromScale(0, 0.5),
					Size = UDim2.new(1, 0, 0, 4),
					BackgroundColor3 = theme.Colors.SurfaceHi,
					BorderSizePixel = 0,
					Parent = hit,
				}, { corner(99) }) :: Frame
				theme:Bind(barBg, "BackgroundColor3", "SurfaceHi")

				local rel = (value - minV) / math.max(0.0001, maxV - minV)
				local fill = new("Frame", {
					Size = UDim2.new(rel, 0, 1, 0),
					BackgroundColor3 = theme.Colors.Accent,
					BorderSizePixel = 0,
					Parent = barBg,
				}, { corner(99) }) :: Frame
				theme:Bind(fill, "BackgroundColor3", "Accent")

				local thumb = new("Frame", {
					AnchorPoint = Vector2.new(0.5, 0.5),
					Position = UDim2.new(rel, 0, 0.5, 0),
					Size = UDim2.fromOffset(13, 13),
					BackgroundColor3 = theme.Colors.Text,
					BorderSizePixel = 0,
					Parent = barBg,
				}, { corner(99), stroke(theme.Colors.Accent, 0, 2) }) :: Frame
				theme:Bind(thumb:FindFirstChildOfClass("UIStroke") :: UIStroke, "Color", "Accent")

				local function apply(v: number, silent: boolean?)
					value = math.clamp(roundStep(v, step), minV, maxV)
					if flag then
						winObj.Flags[flag] = value
					end
					local r = (value - minV) / math.max(0.0001, maxV - minV)
					fill.Size = UDim2.new(r, 0, 1, 0)
					thumb.Position = UDim2.new(r, 0, 0.5, 0)
					badge.Text = formatNumber(value, step) .. suffix
					if not silent and sOpts.Callback then
						task.spawn(sOpts.Callback, value)
					end
				end

				local sliding = false
				local function setFromX(absX: number)
					local pct = math.clamp((absX - barBg.AbsolutePosition.X) / math.max(1, barBg.AbsoluteSize.X), 0, 1)
					apply(minV + (maxV - minV) * pct, false)
				end

				hit.InputBegan:Connect(function(input)
					if input.UserInputType == Enum.UserInputType.MouseButton1 or input.UserInputType == Enum.UserInputType.Touch then
						sliding = true
						setFromX(input.Position.X)
					end
				end)
				track(UserInputService.InputChanged:Connect(function(input)
					if sliding and (input.UserInputType == Enum.UserInputType.MouseMovement or input.UserInputType == Enum.UserInputType.Touch) then
						setFromX(input.Position.X)
					end
				end))
				track(UserInputService.InputEnded:Connect(function(input)
					if input.UserInputType == Enum.UserInputType.MouseButton1 or input.UserInputType == Enum.UserInputType.Touch then
						sliding = false
					end
				end))

				local api = {
					Get = function()
						return value
					end,
					Set = function(_, v: number, silent: boolean?)
						apply(v, silent)
					end,
				}
				if flag then
					winObj.Flags[flag] = value
					winObj._elements[flag] = {
						Kind = "Slider",
						Default = value,
						Get = api.Get,
						Set = function(v: any, silent: boolean?)
							if type(v) == "number" then
								apply(v, silent)
							end
						end,
					}
				end
				registerSearch(sOpts.Title or "Slider", "Slider")
				return api
			end

			-- ----------------------------------------------------------------
			-- DROPDOWN (single or multi-select, inline expandable)
			-- ----------------------------------------------------------------
			function secObj:AddDropdown(dOpts: { Flag: string?, Title: string, Options: { string }, Default: any?, Multi: boolean?, Callback: ((any) -> ())? })
				local options = dOpts.Options or {}
				local isMulti = dOpts.Multi == true
				local flag = dOpts.Flag
				local open = false

				local selected: any
				if isMulti then
					selected = {}
					if type(dOpts.Default) == "table" then
						for _, item in ipairs(dOpts.Default) do
							table.insert(selected, item)
						end
					end
				else
					selected = dOpts.Default or options[1] or ""
				end

				local wrap = new("Frame", {
					Size = UDim2.new(1, 0, 0, 0),
					AutomaticSize = Enum.AutomaticSize.Y,
					BackgroundTransparency = 1,
					LayoutOrder = nextOrder(),
					Parent = block,
				}, {
					new("UIListLayout", { Padding = UDim.new(0, 4), SortOrder = Enum.SortOrder.LayoutOrder }),
				}) :: Frame

				local headerRow = new("Frame", {
					Size = UDim2.new(1, 0, 0, 30),
					BackgroundTransparency = 1,
					LayoutOrder = 1,
					Parent = wrap,
				}) :: Frame

				local lbl = new("TextLabel", {
					Size = UDim2.new(0.45, 0, 1, 0),
					BackgroundTransparency = 1,
					FontFace = fontReg,
					Text = dOpts.Title or "Dropdown",
					TextColor3 = theme.Colors.Muted,
					TextSize = 13,
					TextXAlignment = Enum.TextXAlignment.Left,
					TextTruncate = Enum.TextTruncate.AtEnd,
					Parent = headerRow,
				}) :: TextLabel
				theme:Bind(lbl, "TextColor3", "Muted")

				local pill = new("TextButton", {
					AnchorPoint = Vector2.new(1, 0.5),
					Position = UDim2.new(1, 0, 0.5, 0),
					Size = UDim2.new(0.54, 0, 0, 26),
					BackgroundColor3 = theme.Colors.Surface,
					Text = "",
					AutoButtonColor = false,
					Parent = headerRow,
				}, { corner(8) }) :: TextButton
				theme:Bind(pill, "BackgroundColor3", "Surface")

				local valLbl = new("TextLabel", {
					BackgroundTransparency = 1,
					Position = UDim2.fromOffset(10, 0),
					Size = UDim2.new(1, -26, 1, 0),
					FontFace = fontReg,
					Text = "",
					TextColor3 = theme.Colors.Text,
					TextSize = 12,
					TextXAlignment = Enum.TextXAlignment.Left,
					TextTruncate = Enum.TextTruncate.AtEnd,
					Parent = pill,
				}) :: TextLabel
				theme:Bind(valLbl, "TextColor3", "Text")

				local chev = new("TextLabel", {
					AnchorPoint = Vector2.new(1, 0.5),
					Position = UDim2.new(1, -8, 0.5, 0),
					Size = UDim2.fromOffset(12, 12),
					BackgroundTransparency = 1,
					FontFace = fontMed,
					Text = "⌄",
					TextColor3 = theme.Colors.Muted,
					TextSize = 13,
					Parent = pill,
				}) :: TextLabel

				local listFrame = new("Frame", {
					Size = UDim2.new(1, 0, 0, 0),
					AutomaticSize = Enum.AutomaticSize.Y,
					BackgroundColor3 = theme.Colors.Surface,
					Visible = false,
					LayoutOrder = 2,
					Parent = wrap,
				}, {
					corner(10),
					pad(6, 6, 6, 6),
					new("UIListLayout", { Padding = UDim.new(0, 2), SortOrder = Enum.SortOrder.LayoutOrder }),
				}) :: Frame
				theme:Bind(listFrame, "BackgroundColor3", "Surface")

				local function displayText(): string
					if isMulti then
						if #selected == 0 then
							return "None"
						elseif #selected <= 2 then
							return table.concat(selected, ", ")
						end
						return tostring(#selected) .. " selected"
					end
					return tostring(selected ~= "" and selected or "Select...")
				end

				local function isPicked(opt: string): boolean
					if isMulti then
						for _, v in ipairs(selected) do
							if v == opt then
								return true
							end
						end
						return false
					end
					return selected == opt
				end

				local rebuildOptions
				local function apply(val: any, silent: boolean?)
					if isMulti then
						selected = {}
						if type(val) == "table" then
							for _, item in ipairs(val) do
								table.insert(selected, item)
							end
						end
					else
						selected = val
					end
					if flag then
						winObj.Flags[flag] = selected
					end
					valLbl.Text = displayText()
					if rebuildOptions then
						rebuildOptions()
					end
					if not silent and dOpts.Callback then
						task.spawn(dOpts.Callback, selected)
					end
				end

				rebuildOptions = function()
					for _, ch in ipairs(listFrame:GetChildren()) do
						if ch:IsA("TextButton") then
							ch:Destroy()
						end
					end
					for i, opt in ipairs(options) do
						local active = isPicked(opt)
						local itemBtn = new("TextButton", {
							Size = UDim2.new(1, 0, 0, 26),
							BackgroundColor3 = if active then theme.Colors.Accent else theme.Colors.SurfaceHi,
							BackgroundTransparency = if active then 0.82 else 1,
							FontFace = if active then fontMed else fontReg,
							Text = opt,
							TextColor3 = if active then theme.Colors.Accent else theme.Colors.Muted,
							TextSize = 12,
							TextXAlignment = Enum.TextXAlignment.Left,
							AutoButtonColor = false,
							LayoutOrder = i,
							Parent = listFrame,
						}, { corner(7), pad(0, 8, 0, 8) }) :: TextButton

						itemBtn.Activated:Connect(function()
							if isMulti then
								local nextList = table.clone(selected)
								local foundIdx = table.find(nextList, opt)
								if foundIdx then
									table.remove(nextList, foundIdx)
								else
									table.insert(nextList, opt)
								end
								apply(nextList, false)
							else
								apply(opt, false)
								open = false
								listFrame.Visible = false
								chev.Text = "⌄"
							end
						end)
					end
				end

				pill.Activated:Connect(function()
					open = not open
					listFrame.Visible = open
					chev.Text = if open then "⌃" else "⌄"
				end)

				valLbl.Text = displayText()
				rebuildOptions()

				local api = {
					Get = function()
						return selected
					end,
					Set = function(_, v: any, silent: boolean?)
						apply(v, silent)
					end,
					Refresh = function(_, newOpts: { string }, resetVal: any?)
						options = newOpts
						if resetVal ~= nil then
							apply(resetVal, true)
						else
							rebuildOptions()
						end
					end,
				}
				if flag then
					winObj.Flags[flag] = selected
					winObj._elements[flag] = {
						Kind = "Dropdown",
						Default = if isMulti then table.clone(selected) else selected,
						Get = api.Get,
						Set = function(v: any, silent: boolean?)
							apply(v, silent)
						end,
					}
				end
				registerSearch(dOpts.Title or "Dropdown", "Dropdown")
				return api
			end

			-- ----------------------------------------------------------------
			-- INPUT (TextBox)
			-- ----------------------------------------------------------------
			function secObj:AddInput(iOpts: { Flag: string?, Title: string, Placeholder: string?, Default: string?, Numeric: boolean?, FinishedOnly: boolean?, Callback: ((string) -> ())? })
				local value = tostring(iOpts.Default or "")
				local flag = iOpts.Flag

				local row = new("Frame", {
					Size = UDim2.new(1, 0, 0, 30),
					BackgroundTransparency = 1,
					LayoutOrder = nextOrder(),
					Parent = block,
				}) :: Frame

				local lbl = new("TextLabel", {
					Size = UDim2.new(0.45, 0, 1, 0),
					BackgroundTransparency = 1,
					FontFace = fontReg,
					Text = iOpts.Title or "Input",
					TextColor3 = theme.Colors.Muted,
					TextSize = 13,
					TextXAlignment = Enum.TextXAlignment.Left,
					TextTruncate = Enum.TextTruncate.AtEnd,
					Parent = row,
				}) :: TextLabel
				theme:Bind(lbl, "TextColor3", "Muted")

				local box = new("TextBox", {
					AnchorPoint = Vector2.new(1, 0.5),
					Position = UDim2.new(1, 0, 0.5, 0),
					Size = UDim2.new(0.54, 0, 0, 26),
					BackgroundColor3 = theme.Colors.Surface,
					FontFace = if iOpts.Numeric then fontMono else fontReg,
					PlaceholderText = iOpts.Placeholder or "Type here...",
					PlaceholderColor3 = theme.Colors.Dim,
					Text = value,
					TextColor3 = theme.Colors.Text,
					TextSize = 12,
					TextXAlignment = Enum.TextXAlignment.Left,
					ClearTextOnFocus = false,
					Parent = row,
				}, { corner(8), pad(0, 9, 0, 9) }) :: TextBox
				theme:Bind(box, "BackgroundColor3", "Surface")
				theme:Bind(box, "TextColor3", "Text")

				local function apply(raw: string, silent: boolean?)
					local clean = tostring(raw or "")
					if iOpts.Numeric then
						local n = tonumber(clean)
						clean = if n then tostring(n) else ""
					end
					value = clean
					box.Text = clean
					if flag then
						winObj.Flags[flag] = value
					end
					if not silent and iOpts.Callback then
						task.spawn(iOpts.Callback, value)
					end
				end

				if iOpts.FinishedOnly == false then
					box:GetPropertyChangedSignal("Text"):Connect(function()
						value = box.Text
						if flag then
							winObj.Flags[flag] = value
						end
						if iOpts.Callback then
							task.spawn(iOpts.Callback, value)
						end
					end)
				else
					box.FocusLost:Connect(function()
						apply(box.Text, false)
					end)
				end

				local api = {
					Get = function()
						return value
					end,
					Set = function(_, v: string, silent: boolean?)
						apply(v, silent)
					end,
				}
				if flag then
					winObj.Flags[flag] = value
					winObj._elements[flag] = {
						Kind = "Input",
						Default = value,
						Get = api.Get,
						Set = function(v: any, silent: boolean?)
							apply(tostring(v or ""), silent)
						end,
					}
				end
				registerSearch(iOpts.Title or "Input", "Input")
				return api
			end

			-- ----------------------------------------------------------------
			-- KEYBIND
			-- ----------------------------------------------------------------
			function secObj:AddKeybind(kOpts: { Flag: string?, Title: string, Default: any?, Mode: string?, Callback: ((any) -> ())?, OnChanged: ((Enum.KeyCode) -> ())? })
				local keyCode = if typeof(kOpts.Default) == "EnumItem"
					then kOpts.Default
					else stringToKeyCode(kOpts.Default)
				local flag = kOpts.Flag
				local mode = kOpts.Mode or "Toggle" -- "Toggle" | "Hold"
				local toggled = false

				local row = new("Frame", {
					Size = UDim2.new(1, 0, 0, 30),
					BackgroundTransparency = 1,
					LayoutOrder = nextOrder(),
					Parent = block,
				}) :: Frame

				local lbl = new("TextLabel", {
					Size = UDim2.new(1, -96, 1, 0),
					BackgroundTransparency = 1,
					FontFace = fontReg,
					Text = kOpts.Title or "Keybind",
					TextColor3 = theme.Colors.Muted,
					TextSize = 13,
					TextXAlignment = Enum.TextXAlignment.Left,
					Parent = row,
				}) :: TextLabel
				theme:Bind(lbl, "TextColor3", "Muted")

				local chip = new("TextButton", {
					AnchorPoint = Vector2.new(1, 0.5),
					Position = UDim2.new(1, 0, 0.5, 0),
					Size = UDim2.fromOffset(0, 24),
					AutomaticSize = Enum.AutomaticSize.X,
					BackgroundColor3 = theme.Colors.Surface,
					FontFace = fontMono,
					Text = keyCodeToString(keyCode),
					TextColor3 = theme.Colors.Text,
					TextSize = 11,
					AutoButtonColor = false,
					Parent = row,
				}, { corner(7), pad(0, 10, 0, 10) }) :: TextButton
				theme:Bind(chip, "BackgroundColor3", "Surface")
				theme:Bind(chip, "TextColor3", "Text")

				local function apply(kc: Enum.KeyCode, silent: boolean?)
					keyCode = kc
					chip.Text = keyCodeToString(keyCode)
					chip.TextColor3 = theme.Colors.Text
					if flag then
						winObj.Flags[flag] = keyCode
					end
					if not silent and kOpts.OnChanged then
						task.spawn(kOpts.OnChanged, keyCode)
					end
				end

				chip.Activated:Connect(function()
					chip.Text = "Press key..."
					chip.TextColor3 = theme.Colors.Accent
					winObj._activeKeybindCapture = function(newKey: Enum.KeyCode)
						apply(newKey, false)
					end
				end)

				table.insert(winObj._keybinds, {
					GetKey = function()
						return keyCode
					end,
					TriggerDown = function()
						if mode == "Hold" then
							if kOpts.Callback then
								task.spawn(kOpts.Callback, true)
							end
						else
							toggled = not toggled
							if kOpts.Callback then
								task.spawn(kOpts.Callback, toggled)
							end
						end
					end,
					TriggerUp = function()
						if mode == "Hold" and kOpts.Callback then
							task.spawn(kOpts.Callback, false)
						end
					end,
				})

				local api = {
					Get = function()
						return keyCode
					end,
					Set = function(_, kc: any, silent: boolean?)
						local resolved = if typeof(kc) == "EnumItem" then kc else stringToKeyCode(kc)
						apply(resolved, silent)
					end,
				}
				if flag then
					winObj.Flags[flag] = keyCode
					winObj._elements[flag] = {
						Kind = "Keybind",
						Default = keyCode,
						Get = api.Get,
						Set = function(v: any, silent: boolean?)
							local resolved = if typeof(v) == "EnumItem" then v else stringToKeyCode(v)
							apply(resolved, silent)
						end,
					}
				end
				registerSearch(kOpts.Title or "Keybind", "Keybind")
				return api
			end

			-- ----------------------------------------------------------------
			-- COLOR PICKER (Inline HSV SV-square + Hue bar + Hex + Presets)
			-- ----------------------------------------------------------------
			function secObj:AddColorPicker(cOpts: { Flag: string?, Title: string, Default: Color3?, Presets: { Color3 }?, Callback: ((Color3) -> ())? })
				local color = cOpts.Default or theme.Colors.Accent
				local h, s, v = color:ToHSV()
				local flag = cOpts.Flag
				local open = false
				local presets = cOpts.Presets or {
					Color3.fromHex("#FFFFFF"),
					Color3.fromHex("#2DD4BF"),
					Color3.fromHex("#F5B84C"),
					Color3.fromHex("#F47B7B"),
					Color3.fromHex("#7DD3FC"),
					Color3.fromHex("#A3E635"),
				}

				local wrap = new("Frame", {
					Size = UDim2.new(1, 0, 0, 0),
					AutomaticSize = Enum.AutomaticSize.Y,
					BackgroundTransparency = 1,
					LayoutOrder = nextOrder(),
					Parent = block,
				}, {
					new("UIListLayout", { Padding = UDim.new(0, 6), SortOrder = Enum.SortOrder.LayoutOrder }),
				}) :: Frame

				local headerRow = new("Frame", {
					Size = UDim2.new(1, 0, 0, 30),
					BackgroundTransparency = 1,
					LayoutOrder = 1,
					Parent = wrap,
				}) :: Frame

				local lbl = new("TextLabel", {
					Size = UDim2.new(1, -108, 1, 0),
					BackgroundTransparency = 1,
					FontFace = fontReg,
					Text = cOpts.Title or "Color",
					TextColor3 = theme.Colors.Muted,
					TextSize = 13,
					TextXAlignment = Enum.TextXAlignment.Left,
					Parent = headerRow,
				}) :: TextLabel
				theme:Bind(lbl, "TextColor3", "Muted")

				local chip = new("TextButton", {
					AnchorPoint = Vector2.new(1, 0.5),
					Position = UDim2.new(1, 0, 0.5, 0),
					Size = UDim2.fromOffset(96, 26),
					BackgroundColor3 = theme.Colors.Surface,
					Text = "",
					AutoButtonColor = false,
					Parent = headerRow,
				}, { corner(99) }) :: TextButton
				theme:Bind(chip, "BackgroundColor3", "Surface")

				local hexLbl = new("TextLabel", {
					BackgroundTransparency = 1,
					Position = UDim2.fromOffset(10, 0),
					Size = UDim2.new(1, -34, 1, 0),
					FontFace = fontMono,
					Text = colorToHex(color),
					TextColor3 = theme.Colors.Text,
					TextSize = 11,
					TextXAlignment = Enum.TextXAlignment.Left,
					Parent = chip,
				}) :: TextLabel
				theme:Bind(hexLbl, "TextColor3", "Text")

				local swatch = new("Frame", {
					AnchorPoint = Vector2.new(1, 0.5),
					Position = UDim2.new(1, -5, 0.5, 0),
					Size = UDim2.fromOffset(16, 16),
					BackgroundColor3 = color,
					BorderSizePixel = 0,
					Parent = chip,
				}, { corner(99), stroke(Color3.new(1, 1, 1), 0.72, 1) }) :: Frame

				-- Inline drawer
				local drawer = new("Frame", {
					Size = UDim2.new(1, 0, 0, 174),
					BackgroundColor3 = theme.Colors.Surface,
					Visible = false,
					LayoutOrder = 2,
					Parent = wrap,
				}, { corner(10), pad(10) }) :: Frame
				theme:Bind(drawer, "BackgroundColor3", "Surface")

				-- SV Canvas
				local svBox = new("TextButton", {
					Size = UDim2.new(1, 0, 0, 88),
					BackgroundColor3 = Color3.fromHSV(h, 1, 1),
					Text = "",
					AutoButtonColor = false,
					ClipsDescendants = true,
					Parent = drawer,
				}, { corner(7) }) :: TextButton

				local whiteOverlay = new("Frame", {
					Size = UDim2.fromScale(1, 1),
					BackgroundColor3 = Color3.new(1, 1, 1),
					BorderSizePixel = 0,
					Parent = svBox,
				}, {
					new("UIGradient", {
						Transparency = NumberSequence.new({
							NumberSequenceKeypoint.new(0, 0),
							NumberSequenceKeypoint.new(1, 1),
						}),
					}),
				})
				local blackOverlay = new("Frame", {
					Size = UDim2.fromScale(1, 1),
					BackgroundColor3 = Color3.new(0, 0, 0),
					BorderSizePixel = 0,
					Parent = svBox,
				}, {
					new("UIGradient", {
						Rotation = 90,
						Transparency = NumberSequence.new({
							NumberSequenceKeypoint.new(0, 1),
							NumberSequenceKeypoint.new(1, 0),
						}),
					}),
				})
				local svCursor = new("Frame", {
					AnchorPoint = Vector2.new(0.5, 0.5),
					Position = UDim2.new(s, 0, 1 - v, 0),
					Size = UDim2.fromOffset(10, 10),
					BackgroundTransparency = 1,
					Parent = svBox,
				}, { corner(99), stroke(Color3.new(1, 1, 1), 0, 1.5) }) :: Frame

				-- Hue Bar
				local hueBar = new("TextButton", {
					Position = UDim2.fromOffset(0, 96),
					Size = UDim2.new(1, 0, 0, 12),
					BackgroundColor3 = Color3.new(1, 1, 1),
					Text = "",
					AutoButtonColor = false,
					Parent = drawer,
				}, {
					corner(99),
					new("UIGradient", {
						Color = ColorSequence.new({
							ColorSequenceKeypoint.new(0.00, Color3.fromRGB(255, 0, 0)),
							ColorSequenceKeypoint.new(0.17, Color3.fromRGB(255, 255, 0)),
							ColorSequenceKeypoint.new(0.33, Color3.fromRGB(0, 255, 0)),
							ColorSequenceKeypoint.new(0.50, Color3.fromRGB(0, 255, 255)),
							ColorSequenceKeypoint.new(0.67, Color3.fromRGB(0, 0, 255)),
							ColorSequenceKeypoint.new(0.83, Color3.fromRGB(255, 0, 255)),
							ColorSequenceKeypoint.new(1.00, Color3.fromRGB(255, 0, 0)),
						}),
					}),
				}) :: TextButton

				local hueKnob = new("Frame", {
					AnchorPoint = Vector2.new(0.5, 0.5),
					Position = UDim2.new(h, 0, 0.5, 0),
					Size = UDim2.fromOffset(6, 14),
					BackgroundColor3 = Color3.new(1, 1, 1),
					BorderSizePixel = 0,
					Parent = hueBar,
				}, { corner(99) }) :: Frame

				-- Bottom row: Hex Input + Presets
				local bottom = new("Frame", {
					Position = UDim2.fromOffset(0, 118),
					Size = UDim2.new(1, 0, 0, 28),
					BackgroundTransparency = 1,
					Parent = drawer,
				})
				local hexInput = new("TextBox", {
					Size = UDim2.fromOffset(82, 26),
					BackgroundColor3 = theme.Colors.SurfaceHi,
					FontFace = fontMono,
					Text = colorToHex(color),
					TextColor3 = theme.Colors.Text,
					TextSize = 11,
					ClearTextOnFocus = false,
					Parent = bottom,
				}, { corner(7) }) :: TextBox
				theme:Bind(hexInput, "BackgroundColor3", "SurfaceHi")
				theme:Bind(hexInput, "TextColor3", "Text")

				local presetRow = new("Frame", {
					AnchorPoint = Vector2.new(1, 0.5),
					Position = UDim2.new(1, 0, 0.5, 0),
					Size = UDim2.new(1, -90, 0, 20),
					BackgroundTransparency = 1,
					Parent = bottom,
				}, {
					new("UIListLayout", {
						FillDirection = Enum.FillDirection.Horizontal,
						HorizontalAlignment = Enum.HorizontalAlignment.Right,
						VerticalAlignment = Enum.VerticalAlignment.Center,
						Padding = UDim.new(0, 6),
					}),
				})

				local function renderColor(silent: boolean?)
					color = Color3.fromHSV(h, s, v)
					svBox.BackgroundColor3 = Color3.fromHSV(h, 1, 1)
					svCursor.Position = UDim2.new(s, 0, 1 - v, 0)
					hueKnob.Position = UDim2.new(h, 0, 0.5, 0)
					swatch.BackgroundColor3 = color
					local hex = colorToHex(color)
					hexLbl.Text = hex
					hexInput.Text = hex
					if flag then
						winObj.Flags[flag] = color
					end
					if not silent and cOpts.Callback then
						task.spawn(cOpts.Callback, color)
					end
				end

				for _, pCol in ipairs(presets) do
					local dot = new("TextButton", {
						Size = UDim2.fromOffset(16, 16),
						BackgroundColor3 = pCol,
						Text = "",
						AutoButtonColor = false,
						Parent = presetRow,
					}, { corner(99), stroke(Color3.new(1, 1, 1), 0.78, 1) }) :: TextButton
					dot.Activated:Connect(function()
						h, s, v = pCol:ToHSV()
						renderColor(false)
					end)
				end

				local draggingSV, draggingHue = false, false
				local function updateSV(pos: Vector2)
					s = math.clamp((pos.X - svBox.AbsolutePosition.X) / math.max(1, svBox.AbsoluteSize.X), 0, 1)
					v = 1 - math.clamp((pos.Y - svBox.AbsolutePosition.Y) / math.max(1, svBox.AbsoluteSize.Y), 0, 1)
					renderColor(false)
				end
				local function updateHue(posX: number)
					h = math.clamp((posX - hueBar.AbsolutePosition.X) / math.max(1, hueBar.AbsoluteSize.X), 0, 1)
					renderColor(false)
				end

				svBox.InputBegan:Connect(function(inp)
					if inp.UserInputType == Enum.UserInputType.MouseButton1 or inp.UserInputType == Enum.UserInputType.Touch then
						draggingSV = true
						updateSV(Vector2.new(inp.Position.X, inp.Position.Y))
					end
				end)
				hueBar.InputBegan:Connect(function(inp)
					if inp.UserInputType == Enum.UserInputType.MouseButton1 or inp.UserInputType == Enum.UserInputType.Touch then
						draggingHue = true
						updateHue(inp.Position.X)
					end
				end)
				track(UserInputService.InputChanged:Connect(function(inp)
					if inp.UserInputType == Enum.UserInputType.MouseMovement or inp.UserInputType == Enum.UserInputType.Touch then
						if draggingSV then
							updateSV(Vector2.new(inp.Position.X, inp.Position.Y))
						elseif draggingHue then
							updateHue(inp.Position.X)
						end
					end
				end))
				track(UserInputService.InputEnded:Connect(function(inp)
					if inp.UserInputType == Enum.UserInputType.MouseButton1 or inp.UserInputType == Enum.UserInputType.Touch then
						draggingSV = false
						draggingHue = false
					end
				end))

				hexInput.FocusLost:Connect(function()
					local parsed = hexToColor(hexInput.Text)
					if parsed then
						h, s, v = parsed:ToHSV()
						renderColor(false)
					else
						hexInput.Text = colorToHex(color)
					end
				end)

				chip.Activated:Connect(function()
					open = not open
					drawer.Visible = open
				end)

				local api = {
					Get = function()
						return color
					end,
					Set = function(_, newCol: Color3, silent: boolean?)
						h, s, v = newCol:ToHSV()
						renderColor(silent)
					end,
				}
				if flag then
					winObj.Flags[flag] = color
					winObj._elements[flag] = {
						Kind = "ColorPicker",
						Default = color,
						Get = api.Get,
						Set = function(val: any, silent: boolean?)
							if typeof(val) == "Color3" then
								h, s, v = val:ToHSV()
								renderColor(silent)
							end
						end,
					}
				end
				registerSearch(cOpts.Title or "Color", "ColorPicker")
				return api
			end

			return secObj
		end

		return tabObj
	end

	-- ========================================================================
	-- READY-MADE CONFIG TAB (Profiles, Palette, Backdrop, Cursor, Save/Load)
	-- ========================================================================
	function winObj:AddConfigTab(cOpts: { Name: string?, OnShowLogin: (() -> ())? }?)
		cOpts = cOpts or {}
		local tab = self:AddTab(cOpts.Name or "Config")

		-- Left: General appearance & controls
		local general = tab:AddSection("General", "Left")
		general:AddKeybind({
			Title = "Toggle UI Key",
			Default = self._toggleKey,
			OnChanged = function(newKey)
				self._toggleKey = newKey
				OrbitUI:Notify({ Title = "Toggle key updated", Message = keyCodeToString(newKey), Type = "info" })
			end,
		})
		general:AddDropdown({
			Title = "Theme Palette",
			Options = { "Mint", "Amber", "Coral", "Ice" },
			Default = self._theme.Name,
			Callback = function(palName)
				self._theme:Set(palName)
			end,
		})
		general:AddDropdown({
			Title = "Backdrop Texture",
			Options = { "Space", "Grid", "Clean" },
			Default = self._backdropMode,
			Callback = function(mode)
				self:SetBackdrop(mode)
			end,
		})
		general:AddToggle({
			Title = "Custom Cursor",
			Default = self._customCursor,
			Callback = function(on)
				self._customCursor = on
				if not on then
					restoreSystemCursor()
				end
			end,
		})
		general:AddToggle({
			Title = "Confirm on Close",
			Default = self._confirmClose,
			Callback = function(on)
				self._confirmClose = on
			end,
		})

		-- Right: Saving & Profiles
		local profiles = tab:AddSection("Configs & Saving", "Right")
		local storageLabel = profiles:AddLabel("Storage mode: " .. self._storage.Mode)
		local profileNameInput = profiles:AddInput({
			Title = "Profile Name",
			Placeholder = "e.g. Speedrun",
			Default = "Default",
		})
		local existing = self:ListConfigs()
		local profileDropdown = profiles:AddDropdown({
			Title = "Saved Profiles",
			Options = if #existing > 0 then existing else { "Default" },
			Default = if #existing > 0 then existing[1] else "Default",
		})

		local function refreshProfiles()
			local list = self:ListConfigs()
			if #list == 0 then
				list = { "Default" }
			end
			profileDropdown:Refresh(list, list[1])
		end

		profiles:AddButton({
			Title = "Save Profile",
			Style = "Primary",
			Callback = function()
				local name = profileNameInput:Get()
				if name == "" then
					OrbitUI:Notify({ Title = "Enter a name", Message = "Type a profile name first.", Type = "warning" })
					return
				end
				if self:SaveConfig(name) then
					refreshProfiles()
					OrbitUI:Notify({ Title = "Profile saved", Message = "Saved '" .. name .. "' (" .. self._storage.Mode .. ").", Type = "success" })
				else
					OrbitUI:Notify({ Title = "Save failed", Message = "Check profile name.", Type = "error" })
				end
			end,
		})
		profiles:AddButton({
			Title = "Load Selected",
			Style = "Secondary",
			Callback = function()
				local name = profileDropdown:Get()
				if self:LoadConfig(name) then
					OrbitUI:Notify({ Title = "Profile loaded", Message = "Loaded '" .. tostring(name) .. "'.", Type = "success" })
				else
					OrbitUI:Notify({ Title = "Not found", Message = "Save '" .. tostring(name) .. "' first.", Type = "warning" })
				end
			end,
		})
		profiles:AddButton({
			Title = "Delete Selected",
			Style = "Danger",
			Callback = function()
				local name = profileDropdown:Get()
				self:Confirm({
					Title = "Delete '" .. tostring(name) .. "'?",
					Message = "This removes the saved profile permanently.",
					ConfirmText = "Delete",
					Danger = true,
					OnConfirm = function()
						if self:DeleteConfig(name) then
							refreshProfiles()
							OrbitUI:Notify({ Title = "Profile deleted", Message = tostring(name), Type = "warning" })
						else
							OrbitUI:Notify({ Title = "Nothing to delete", Message = "'" .. tostring(name) .. "' was not saved.", Type = "info" })
						end
					end,
				})
			end,
		})
		profiles:AddButton({
			Title = "Copy Config JSON",
			Style = "Secondary",
			Callback = function()
				local json = self:ExportJSON()
				local setclip = getGlobalFn("setclipboard")
				if setclip then
					pcall(setclip, json)
					OrbitUI:Notify({ Title = "JSON copied", Message = "Config copied to clipboard.", Type = "success" })
				else
					print("[OrbitUI Config JSON]\n" .. json)
					OrbitUI:Notify({ Title = "Printed to Output", Message = "JSON exported to Studio Output.", Type = "info" })
				end
			end,
		})
		if cOpts.OnShowLogin then
			profiles:AddButton({
				Title = "Show Login Window",
				Style = "Secondary",
				Callback = cOpts.OnShowLogin,
			})
		end
		profiles:AddButton({
			Title = "Reset All Settings",
			Style = "Danger",
			Callback = function()
				self:Confirm({
					Title = "Reset all settings?",
					Message = "Every toggle, slider, color, and keybind will return to default. This cannot be undone.",
					ConfirmText = "Reset All",
					Danger = true,
					OnConfirm = function()
						self:ResetAll()
						OrbitUI:Notify({ Title = "Defaults restored", Message = "All settings have been reset.", Type = "warning" })
					end,
				})
			end,
		})

		return tab
	end

	-- Smooth open entrance
	tween(main, 0.24, { GroupTransparency = 0 })
	tween(mainScale, 0.28, { Scale = 1 }, Enum.EasingStyle.Back)

	return winObj
end

return OrbitUI
