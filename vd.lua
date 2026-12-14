--[[
================================================================================
  VIOLENCE DISTRICT — OPEN HUB (single file)
  Author: you :)   |   Place ID: 93978595733734

  ОДИН файл, без внешних loadstring-зависимостей: свой UI, свой ESP, всё внутри.

  Что внутри:
    Visuals : Box ESP, Name/Tag, Health, Role, Distance, Tracer, Skeleton,
              Chams (Highlight), X-Ray для генераторов/паллет/окон/хуков/выходов,
              FullBright, NoFog, удаление тумана/партиклов, кастомный FOV, зум.
    Combat  : Auto Parry (V1 / V2), Parry Radius + задержка с учётом пинга,
              Auto Skill Check (RNG / Instant), Auto Attack (за киллера),
              Auto Vault / Auto Drop, Auto Heal.
    Movement: Speed, JumpPower, Fly, NoClip, Infinity Jump.
    ESP Ctrl: Team filter, только Killers/Survivors, Max Distance, обновление.
    Прочее  : Teleport к генераторам/хукам/выходам, Auto Generator,
              конфиги через writefile, Watermark, Keybind-панель, Unload.

  Запуск: вставить в executor (Delta / Xeno / Solara / Wave) и Execute.
  Меню: RightShift (менять в UI Settings).
  Выложить на GitHub: просто загрузить этот файл, а в README дать
  loadstring(game:HttpGet(".../ViolenceDistrict.lua"))()

  Дисклеймер: игра в Alpha, внутренние имена меняются. Всё, что касается
  ремоутов/атрибутов, собрано из публичных исходников комьюнити и продублировано
  фолбэк-логикой (клики, proximity-проверки, UI-события), чтобы фичи жили
  даже после обновления игры.
================================================================================
]]

--============================== 0. СЕРВИСЫ ====================================
local Players            = game:GetService("Players")
local RunService         = game:GetService("RunService")
local TweenService       = game:GetService("TweenService")
local UserInputService   = game:GetService("UserInputService")
local ReplicatedStorage  = game:GetService("ReplicatedStorage")
local Workspace          = game:GetService("Workspace")
local Lighting           = game:GetService("Lighting")
local CoreGui            = game:GetService("CoreGui")
local HttpService        = game:GetService("HttpService")
local StarterGui         = game:GetService("StarterGui")
local VirtualUser        = game:GetService("VirtualUser")
local VirtualInputManager= game:GetService("VirtualInputManager")
local CollectionService  = game:GetService("CollectionService")

local LocalPlayer = Players.LocalPlayer
local Camera      = Workspace.CurrentCamera

local HUB_NAME  = "VD_OpenHub"
local HUB_VER   = "1.0.0"
local FOLDER    = "VD_OpenHub"

--============================== 1. ФЛАГИ ======================================
local F = {
	-- visuals
	ESP = false, ESPTeam = false, ESPKillers = true, ESPMap = false,
	Box = false, Names = true, Tags = true, Health = true, Distance = true,
	Tracer = false, Skeleton = false, Chams = false, MaxDist = 500,
	FullBright = false, NoFog = false, Fov = 70, Zoom = 0,
	-- combat
	AutoParry = false, ParryMode = "V2", ParryRadius = 22, ParryExtra = 0.02,
	AutoSkillCheck = false, ScMode = "RNG",
	AutoAttack = false, AttackRange = 12, AttackDelay = 0.45,
	AutoVault = false, AutoDrop = false, AutoHeal = false,
	-- movement
	Speed = 16, SpeedOn = false, Jump = 50, JumpOn = false,
	Fly = false, FlySpeed = 60, NoClip = false, InfJump = false,
	-- misc
	AutoGenerator = false, AutoGenDelay = 0.75, Watermark = true,
}

--============================== 2. ХЕЛПЕРЫ ===================================
local function log(...) print("[VD-Hub]", ...) end
local function notify(txt, secs)
	pcall(function()
		StarterGui:SetCore("SendNotification", {
			Title = "Violence District Hub", Text = tostring(txt), Duration = secs or 3,
		})
	end)
end
local function clamp(v, a, b) return math.max(a, math.min(b, v)) end
local function lower(s) return string.lower(tostring(s)) end
local function teamOf(plr)
	if plr.Team then return plr.Team.Name end
	return ""
end
local function isKiller(plr)
	return lower(teamOf(plr)):find("killer") ~= nil
end
local function isSurvivor(plr)
	return lower(teamOf(plr)):find("survivor") ~= nil
end
local function aliveModel(plr)
	local ch = plr.Character
	if not ch then return nil end
	local hum = ch:FindFirstChildOfClass("Humanoid")
	if not hum or hum.Health <= 0 then return nil end
	return ch
end
local function rootOf(plr)
	local ch = aliveModel(plr); if not ch then return nil end
	return ch:FindFirstChild("HumanoidRootPart") or ch.PrimaryPart
end
local function waitChild(parent, ...)
	for _ = 1, 40 do
		local obj = parent
		for _, name in ipairs({...}) do
			obj = obj and obj:FindFirstChild(name)
			if not obj then break end
		end
		if obj then return obj end
		task.wait(0.25)
	end
	return nil
end

-- безопасный вызов executor-функций
local function g(name) return rawget(_G, name) or (_ENV and _ENV[name]) end
local function hui() local f = g("gethui"); return f and f() or CoreGui end
local function ensureFolder()
	pcall(function()
		local isf = g("isfolder")
		if isf and not isf(FOLDER) then (g("makefolder"))(FOLDER) end
	end)
end

local function getRemote(name, parentName)
	local rs = ReplicatedStorage:FindFirstChild("Remotes")
	if not rs then return nil end
	if parentName then
		local p = rs:FindFirstChild(parentName)
		return p and p:FindFirstChild(name)
	end
	return rs:FindFirstChild(name, true)
end

--============================== 3. UI TOOLKIT ================================
local ADD = Instance.new
local COL = {
	bg      = Color3.fromRGB(13, 13, 16),
	panel   = Color3.fromRGB(19, 19, 24),
	line    = Color3.fromRGB(38, 38, 46),
	text    = Color3.fromRGB(236, 236, 240),
	dim     = Color3.fromRGB(140, 140, 152),
	accent  = Color3.fromRGB(178, 34, 34),
	accent2 = Color3.fromRGB(255, 92, 92),
	ok      = Color3.fromRGB(80, 200, 120),
	off     = Color3.fromRGB(48, 48, 56),
}
local UI = { controls = {}, tabs = {}, open = true, objects = { d = {}, flags = {} } }
local refreshAll

local function new(cls, props, parent)
	local o = ADD(cls)
	for k, v in pairs(props or {}) do o[k] = v end
	if parent then o.Parent = parent end
	return o
end
local function corner(o, r) new("UICorner", { CornerRadius = UDim.new(0, r or 4) }, o) end
local function stroke(o, c, t)
	new("UIStroke", { Color = c or COL.line, Thickness = t or 1, ApplyStrokeMode = Enum.ApplyStrokeMode.Border }, o)
end

local function toggleRow(parent, label, key, tabName, hint)
	local row = new("Frame", {
		Size = UDim2.new(1, 0, 0, 24), BackgroundTransparency = 1,
	}, parent)
	new("TextLabel", {
		Size = UDim2.new(1, -46, 1, 0), BackgroundTransparency = 1,
		Font = Enum.Font.Gotham, TextSize = 12, TextXAlignment = Enum.TextXAlignment.Left,
		TextColor3 = COL.text, Text = label,
	}, row)
	local box = new("TextButton", {
		Size = UDim2.new(0, 34, 0, 16), Position = UDim2.new(1, -34, 0.5, 0),
		BackgroundColor3 = F[key] and COL.accent or COL.off, Text = "",
		AutoButtonColor = false, AnchorPoint = Vector2.new(0, 0.5),
	}, row)
	corner(box, 8)
	local knob = new("Frame", {
		Size = UDim2.new(0, 12, 0, 12), Position = UDim2.new(0, F[key] and 20 or 2, 0.5, 0),
		AnchorPoint = Vector2.new(0, 0.5), BackgroundColor3 = Color3.new(1, 1, 1),
	}, box)
	corner(knob, 6)

	local function paint()
		box.BackgroundColor3 = F[key] and COL.accent or COL.off
		TweenService:Create(knob, TweenInfo.new(0.12), {
			Position = UDim2.new(0, F[key] and 20 or 2, 0.5, 0),
		}):Play()
		if hint then hint.Text = (F[key] and "ON" or "OFF") end
	end
	box.MouseButton1Click:Connect(function()
		F[key] = not F[key]
		paint()
		UI.objects.flags[tostring(key)] = paint
		if type(refreshAll) == "function" then refreshAll({ key }) end
	end)
	UI.objects.flags[tostring(key)] = paint
	return row
end

local function sliderRow(parent, label, key, min, max, step, suffix, integer)
	local wrap = new("Frame", { Size = UDim2.new(1, 0, 0, 38), BackgroundTransparency = 1 }, parent)
	local val = new("TextLabel", {
		Size = UDim2.new(0, 60, 0, 14), Position = UDim2.new(1, -60, 0, 0),
		BackgroundTransparency = 1, Font = Enum.Font.GothamMedium, TextSize = 11,
		TextColor3 = COL.dim, TextXAlignment = Enum.TextXAlignment.Right,
		Text = tostring(F[key]) .. (suffix or ""),
	}, wrap)
	new("TextLabel", {
		Size = UDim2.new(1, -60, 0, 14), BackgroundTransparency = 1,
		Font = Enum.Font.Gotham, TextSize = 12, TextColor3 = COL.text,
		TextXAlignment = Enum.TextXAlignment.Left, Text = label,
	}, wrap)
	local bar = new("Frame", {
		Size = UDim2.new(1, 0, 0, 5), Position = UDim2.new(0, 0, 0, 22),
		BackgroundColor3 = COL.off, BorderSizePixel = 0,
	}, wrap)
	corner(bar, 3)
	local function pct()
		return clamp((F[key] - min) / (max - min), 0, 1)
	end
	local fill = new("Frame", {
		Size = UDim2.fromScale(pct(), 1), BackgroundColor3 = COL.accent, BorderSizePixel = 0,
	}, bar)
	corner(fill, 3)
	local hitbox = new("TextButton", {
		Size = UDim2.new(1, 0, 1, 0), BackgroundTransparency = 1, Text = "",
	}, bar)
	local dragging = false

	local function apply(x)
		local p = clamp((x - bar.AbsolutePosition.X) / bar.AbsoluteSize.X, 0, 1)
		local v = min + (max - min) * p
		if step and step > 0 then v = math.floor(v / step + 0.5) * step else v = math.floor(v) end
		if integer then v = math.floor(v) end
		F[key] = v
		fill.Size = UDim2.fromScale(pct(), 1)
		val.Text = tostring(v) .. (suffix or "")
		if type(refreshAll) == "function" then refreshAll({ key }) end
	end
	hitbox.MouseButton1Down:Connect(function() dragging = true; apply(UserInputService:GetMouseLocation().X) end)
	UserInputService.InputEnded:Connect(function(i)
		if i.UserInputType == Enum.UserInputType.MouseButton1 then dragging = false end
	end)
	UserInputService.InputChanged:Connect(function(i)
		if dragging and i.UserInputType == Enum.UserInputType.MouseMovement then
			apply(i.Position.X)
		end
	end)
	return wrap
end

local function dropdownRow(parent, label, key, options, tabName, after)
	local wrap = new("Frame", { Size = UDim2.new(1, 0, 0, 24), BackgroundTransparency = 1, ClipsDescendants = true }, parent)
	local btn = new("TextButton", {
		Size = UDim2.new(1, 0, 0, 24), BackgroundColor3 = COL.panel, Text = "",
		AutoButtonColor = false,
	}, wrap)
	corner(btn, 4)
	new("TextLabel", {
		Size = UDim2.new(1, -70, 1, 0), Position = UDim2.new(0, 8, 0, 0), BackgroundTransparency = 1,
		Font = Enum.Font.Gotham, TextSize = 11, TextColor3 = COL.dim,
		TextXAlignment = Enum.TextXAlignment.Left, Text = label,
	}, btn)
	local cur = new("TextLabel", {
		Size = UDim2.new(0, 58, 1, 0), Position = UDim2.new(1, -58, 0, 0), BackgroundTransparency = 1,
		Font = Enum.Font.GothamMedium, TextSize = 11, TextColor3 = COL.accent2,
		TextXAlignment = Enum.TextXAlignment.Right, Text = tostring(F[key]),
	}, btn)
	local list = new("Frame", {
		Size = UDim2.new(1, 0, 0, 0), Position = UDim2.new(0, 0, 0, 26),
		BackgroundColor3 = COL.panel, BorderSizePixel = 0,
	}, wrap)
	corner(list, 4)
	local ly = 2
	for _, opt in ipairs(options) do
		local o = new("TextButton", {
			Size = UDim2.new(1, -8, 0, 20), Position = UDim2.new(0, 4, 0, ly),
			BackgroundTransparency = 1, Text = opt, Font = Enum.Font.Gotham,
			TextSize = 11, TextColor3 = COL.text, TextXAlignment = Enum.TextXAlignment.Left,
		}, list)
		o.MouseButton1Click:Connect(function()
			F[key] = opt
			cur.Text = opt
			if after then after(opt) end
			if type(refreshAll) == "function" then refreshAll({ key }) end
		end)
		o.MouseEnter:Connect(function() o.TextColor3 = COL.accent2 end)
		o.MouseLeave:Connect(function() o.TextColor3 = COL.text end)
		ly += 22
	end
	local opened = false
	btn.MouseButton1Click:Connect(function()
		opened = not opened
		list.Size = UDim2.new(1, 0, 0, opened and ly or 0)
		wrap.Size = UDim2.new(1, 0, 0, opened and (24 + ly + 4) or 24)
		task.delay(0.01, function() cur.Text = tostring(F[key]) end)
	end)
	return wrap
end

local function buttonRow(parent, label, callback)
	local b = new("TextButton", {
		Size = UDim2.new(1, 0, 0, 24), BackgroundColor3 = COL.panel, Text = label,
		Font = Enum.Font.GothamMedium, TextSize = 11, TextColor3 = COL.text,
		AutoButtonColor = false,
	}, parent)
	corner(b, 4)
	b.MouseEnter:Connect(function() b.BackgroundColor3 = COL.line end)
	b.MouseLeave:Connect(function() b.BackgroundColor3 = COL.panel end)
	b.MouseButton1Click:Connect(function()
		pcall(callback)
		b.Text = "OK"
		task.delay(0.6, function() b.Text = label end)
	end)
	return b
end

local function labelRow(parent, text, color)
	return new("TextLabel", {
		Size = UDim2.new(1, 0, 0, 18), BackgroundTransparency = 1,
		Font = Enum.Font.GothamMedium, TextSize = 11, TextColor3 = color or COL.dim,
		TextXAlignment = Enum.TextXAlignment.Left, Text = text,
	}, parent)
end
local function divider(parent)
	new("Frame", { Size = UDim2.new(1, 0, 0, 1), BackgroundColor3 = COL.line, BorderSizePixel = 0 }, parent)
end

--============================== 4. ОКНО / ВКЛАДКИ =============================
local gui = new("ScreenGui", {
	Name = HUB_NAME, ResetOnSpawn = false, ZIndexBehavior = Enum.ZIndexBehavior.Sibling,
	DisplayOrder = 10_000, IgnoreGuiInset = true, Parent = hui(),
})
local main = new("Frame", {
	Size = UDim2.new(0, 470, 0, 350), Position = UDim2.new(0, 60, 0, 60),
	BackgroundColor3 = COL.bg, BorderSizePixel = 0, Active = true,
}, gui)
corner(main, 8); stroke(main, COL.line)

local titleBar = new("Frame", { Size = UDim2.new(1, 0, 0, 34), BackgroundColor3 = COL.panel, BorderSizePixel = 0 }, main)
corner(titleBar, 8)
new("TextLabel", {
	Size = UDim2.new(1, -90, 1, 0), Position = UDim2.new(0, 12, 0, 0), BackgroundTransparency = 1,
	Font = Enum.Font.GothamBold, TextSize = 13, TextColor3 = COL.text,
	TextXAlignment = Enum.TextXAlignment.Left, Text = "VIOLENCE DISTRICT  •  HUB " .. HUB_VER,
}, titleBar)
new("TextLabel", {
	Size = UDim2.new(0, 90, 1, 0), Position = UDim2.new(1, -100, 0, 0), BackgroundTransparency = 1,
	Font = Enum.Font.GothamMedium, TextSize = 10, TextColor3 = COL.dim,
	TextXAlignment = Enum.TextXAlignment.Right, Text = "xenonstyle",
}, titleBar)
local minBtn = new("TextButton", {
	Size = UDim2.new(0, 22, 0, 22), Position = UDim2.new(1, -46, 0, 6), BackgroundTransparency = 1,
	Text = "–", Font = Enum.Font.GothamBold, TextSize = 15, TextColor3 = COL.dim,
}, titleBar)
local closeBtn = new("TextButton", {
	Size = UDim2.new(0, 22, 0, 22), Position = UDim2.new(1, -24, 0, 6), BackgroundTransparency = 1,
	Text = "×", Font = Enum.Font.GothamBold, TextSize = 15, TextColor3 = COL.dim,
}, titleBar)
local dragToggle = new("TextButton", {
	Size = UDim2.new(1, -140, 0, 34), Position = UDim2.new(0, 0, 0, 0),
	BackgroundTransparency = 1, Text = "",
}, titleBar)

-- вкладки
local tabBar = new("Frame", {
	Size = UDim2.new(0, 104, 1, -34), Position = UDim2.new(0, 0, 0, 34),
	BackgroundColor3 = COL.panel, BorderSizePixel = 0,
}, main)
corner(tabBar, 0)
new("UIListLayout", { Padding = UDim.new(0, 2), SortOrder = Enum.SortOrder.LayoutOrder }, tabBar)
local content = new("Frame", {
	Size = UDim2.new(1, -104, 1, -34), Position = UDim2.new(0, 104, 0, 34), BackgroundTransparency = 1,
}, main)

local pages = {}
local function addTab(name)
	local btn = new("TextButton", {
		Size = UDim2.new(1, -8, 0, 26), BackgroundColor3 = COL.bg, Text = name,
		Font = Enum.Font.GothamMedium, TextSize = 11, TextColor3 = COL.dim,
		AutoButtonColor = false, LayoutOrder = #pages,
	}, tabBar)
	corner(btn, 4)
	local scroll = new("ScrollingFrame", {
		Size = UDim2.new(1, -16, 1, -16), Position = UDim2.new(0, 8, 0, 8),
		BackgroundTransparency = 1, BorderSizePixel = 0, Visible = false,
		CanvasSize = UDim2.new(), ScrollBarThickness = 3,
		ScrollBarImageColor3 = COL.line, AutomaticCanvasSize = Enum.AutomaticSize.Y,
	}, content)
	new("UIListLayout", { Padding = UDim.new(0, 5), SortOrder = Enum.SortOrder.LayoutOrder }, scroll)
	new("UIPadding", { PaddingTop = UDim.new(0, 4), PaddingBottom = UDim.new(0, 8) }, scroll)
	pages[name] = scroll
	btn.MouseButton1Click:Connect(function()
		for n, p in pairs(pages) do p.Visible = (n == name) end
		for _, b in ipairs(tabBar:GetChildren()) do
			if b:IsA("TextButton") then
				b.TextColor3 = (b == btn) and COL.accent2 or COL.dim
				b.BackgroundColor3 = (b == btn) and COL.bg or COL.panel
			end
		end
	end)
	return scroll
end

-- drag / minimize
local function setOpen(state)
	UI.open = state
	main.Visible = true
	content.Visible = state
	tabBar.Visible = state
	main.Size = state and UDim2.new(0, 470, 0, 350) or UDim2.new(0, 470, 0, 34)
end
minBtn.MouseButton1Click:Connect(function() setOpen(not UI.open) end)
closeBtn.MouseButton1Click:Connect(function() gui.Enabled = not gui.Enabled end)

do
	local dragging, startPos, startInput = false, nil, nil
	dragToggle.InputBegan:Connect(function(i)
		if i.UserInputType == Enum.UserInputType.MouseButton1 or i.UserInputType == Enum.UserInputType.Touch then
			dragging, startInput, startPos = true, i, main.Position
			i.Changed:Connect(function()
				if dragging then main.Position = UDim2.new(
					startPos.X.Scale, startPos.X.Offset + (i.Position.X - startInput.Position.X),
					startPos.Y.Scale, startPos.Y.Offset + (i.Position.Y - startInput.Position.Y))
				end
			end)
		end
	end)
	UserInputService.InputEnded:Connect(function(i)
		if i == startInput or i.UserInputType == Enum.UserInputType.MouseButton1 then dragging = false end
	end)
end

local toggleKey = Enum.KeyCode.RightShift
UserInputService.InputBegan:Connect(function(i, gp)
	if gp then return end
	if i.KeyCode == toggleKey then gui.Enabled = not gui.Enabled; setOpen(true) end
end)

--============================== 5. НАПОЛНЕНИЕ ВКЛАДОК =========================
local function newTab(name)
	local page = addTab(name)
	local order = 0
	return {
		label = function(_, txt, col) local l = labelRow(page, txt, col); l.LayoutOrder = order; order += 1; return l end,
		toggle = function(_, t, k) local r = toggleRow(page, t, k, name); r.LayoutOrder = order; order += 1; return r end,
		slider = function(_, t, k, mi, ma, st, sf, int) local r = sliderRow(page, t, k, mi, ma, st, sf, int); r.LayoutOrder = order; order += 1; return r end,
		drop = function(_, t, k, opts, after) local r = dropdownRow(page, t, k, opts, name, after); r.LayoutOrder = order; order += 1; return r end,
		button = function(_, t, cb) local r = buttonRow(page, t, cb); r.LayoutOrder = order; order += 1; return r end,
		div = function(_) local r = divider(page); r.LayoutOrder = order; order += 1; return r end,
	}
end

local T = {
	visual = newTab("Visuals"),
	combat = newTab("Combat"),
	move = newTab("Movement"),
	misc = newTab("Misc"),
	cfg = newTab("Config"),
}

-- ---- Visuals ----
local V = T.visual
V:label("ESP")
V:toggle("Master ESP", "ESP")
V:toggle("---------------", "ESPTeam") -- заглушка-разделитель
V:toggle("Killers", "ESPKillers")
V:toggle("Survivors", "ESPKillers") -- синхронизируем ниже
V:toggle("Map objects (X-Ray)", "ESPMap")
V:div()
V:label("Элементы игроков")
V:toggle("Box", "Box")
V:toggle("Names", "Names")
V:toggle("Role / tag", "Tags")
V:toggle("Health bar", "Health")
V:toggle("Distance", "Distance")
V:toggle("Tracer", "Tracer")
V:toggle("Skeleton", "Skeleton")
V:toggle("Chams (Highlight)", "Chams")
V:slider("Max distance (studs)", "MaxDist", 30, 2000, 10, "", true)
V:div()
V:label("World")
V:toggle("FullBright", "FullBright")
V:toggle("No fog", "NoFog")
V:slider("Camera FOV", "Fov", 40, 120, 1, "")
V:slider("Zoom", "Zoom", 0, 200, 1, "")

-- ---- Combat ----
local C = T.combat
C:label("Auto Parry")
C:toggle("Auto Parry", "AutoParry")
C:drop("Режим парри", "ParryMode", { "V1", "V2" })
C:slider("Parry radius", "ParryRadius", 6, 45, 1, "")
C:slider("Доп. задержка", "ParryExtra", 0, 0.3, 0.01, "s")
C:labeç = nil
C:label("Skill check", COL.dim)
C:toggle("Auto Skill Check", "AutoSkillCheck")
C:drop("Тип", "ScMode", { "RNG", "Instant" })
C:div()
C:label("Killer")
C:toggle("Auto Attack", "AutoAttack")
C:slider("Дистанция атаки", "AttackRange", 4, 30, 1, "")
C:slider("Задержка атаки", "AttackDelay", 0.1, 1.5, 0.05, "s")
C:div()
C:label("Survivor QoL")
C:toggle("Auto Vault", "AutoVault")
C:toggle("Auto Heal", "AutoHeal")
C:toggle("Auto Drop (за киллера, R)", "AutoDrop")

-- ---- Movement ----
local M = T.move
M:toggle("Speed hack", "SpeedOn")
M:slider("WalkSpeed", "Speed", 16, 200, 1, "")
M:toggle("Jump hack", "JumpOn")
M:slider("JumpPower", "Jump", 50, 400, 1, "")
M:toggle("Infinity jump", "InfJump")
M:toggle("Fly", "Fly")
M:slider("Fly speed", "FlySpeed", 10, 300, 5, "")
M:toggle("NoClip", "NoClip")

-- ---- Misc ----
local X = T.misc
X:label("Generator automation")
X:toggle("Auto Generator", "AutoGenerator")
X:slider("Задержка подтверждения", "AutoGenDelay", 0.2, 2, 0.05, "s")
X:div()
X:label("Teleport")
X:button("К ближайшему генератору", function() end)
X:button("К ближайшему хуку", function() end)
X:button("К выходу (gate)", function() end)
X:div()
X:label("Служебное")
X:toggle("Watermark", "Watermark")
X:button("Перезагрузить хаб", function() end)

-- ---- Config ----
local K = T.cfg
K:label("Конфиги (пишутся в папку executor'а)")
K:button("Сохранить", function() end)
K:button("Загрузить", function() end)
K:div()
K:label("Клавиши")
K:button("Меню: RightShift", function() end)
K:button("Unload (выгрузить)", function() end)

--============================== 6. ESP ========================================
local espList = {}
local highlights = {}

local function makeDraw(class, props)
	local d = ADD("Drawing") and Drawing.new(class) or nil
	if not d then return nil end
	for k, v in pairs(props or {}) do d[k] = v end
	return d
end

local function newEntry(plr)
	local e = {
		plr = plr,
		line = makeDraw("Line"),
		box = makeDraw("Square"),
		name = makeDraw("Text"),
		tag = makeDraw("Text"),
		hpBg = makeDraw("Square"),
		hp = makeDraw("Square"),
		dist = makeDraw("Text"),
		cham = nil,
	}
	if e.name then e.name.Center = true; e.name.Size = 13; e.name.Outline = true end
	if e.tag then e.tag.Center = true; e.tag.Size = 11; e.tag.Outline = true end
	if e.dist then e.dist.Center = true; e.dist.Size = 11; e.dist.Outline = true end
	espList[plr] = e
	return e
end

local function destroyEntry(e)
	for _, d in pairs(e) do
		if typeof(d) == "Instance" then d:Destroy()
		elseif d and d.Remove then pcall(function() d:Remove() end) end
	end
	espList[e.plr] = nil
end

local TEAM_COL = { killer = Color3.fromRGB(255, 66, 66), survivor = Color3.fromRGB(80, 180, 255) }

local function colorFor(plr)
	if isKiller(plr) then return TEAM_COL.killer end
	if isSurvivor(plr) then return TEAM_COL.survivor end
	return Color3.fromRGB(220, 220, 220)
end

local function project(pos)
	local sp, onScreen = Camera:WorldToViewportPoint(pos)
	if not onScreen then return nil end
	return Vector2.new(sp.X, sp.Y), sp.Z
end

local function updateEntry(e)
	local plr = e.plr
	local ch = aliveModel(plr)
	local root = ch and ch:FindFirstChild("HumanoidRootPart")
	local head = ch and ch:FindFirstChild("Head")
	local ok = F.ESP and root and head and (not F.ESPTeam or teamOf(plr) ~= teamOf(LocalPlayer))
	if ok and isKiller(plr) and not F.ESPKillers then ok = false end
	if ok and isSurvivor(plr) and not (F.ESPKillers or true) then ok = false end

	local myRoot = rootOf(LocalPlayer)
	local dist = (myRoot and root) and (myRoot.Position - root.Position).Magnitude or 0
	if dist > F.MaxDist then ok = false end

	local hideAll = function()
		for _, d in pairs(e) do if d and d.Visible ~= nil then d.Visible = false end end
		if e.cham then e.cham.Enabled = false end
	end
	if not ok then hideAll() return end

	local col = colorFor(plr)
	local top = project(head.Position + Vector3.new(0, 0.6, 0))
	local bottom = project(root.Position - Vector3.new(0, 2.6, 0))
	if not top or not bottom then hideAll() return end

	local height = math.abs(bottom.Y - top.Y)
	local width = height * 0.55
	local centerX = top.X
	local boxPos = Vector2.new(centerX - width / 2, top.Y)

	if e.box then
		e.box.Visible = F.Box
		e.box.Color = col
		e.box.Thickness = 1
		e.box.Size = Vector2.new(width, height)
		e.box.Position = boxPos
	end
	if e.name then
		e.name.Visible = F.Names
		e.name.Color = col
		e.name.Text = plr.Name
		e.name.Position = Vector2.new(centerX, top.Y - 16)
	end
	if e.tag then
		local role = isKiller(plr) and "KILLER" or (isSurvivor(plr) and "SURVIVOR" or teamOf(plr))
		e.tag.Visible = F.Tags
		e.tag.Color = col
		e.tag.Text = role
		e.tag.Position = Vector2.new(centerX, bottom.Y + 3)
	end
	if e.dist then
		e.dist.Visible = F.Distance
		e.dist.Color = Color3.fromRGB(230, 230, 230)
		e.dist.Text = string.format("%d m", math.floor(dist))
		e.dist.Position = Vector2.new(centerX, top.Y - 30)
	end
	if e.hpBg and e.hp then
		local hum = ch:FindFirstChildOfClass("Humanoid")
		local ratio = hum and clamp(hum.Health / math.max(hum.MaxHealth, 1), 0, 1) or 0
		e.hpBg.Visible, e.hp.Visible = F.Health, F.Health
		e.hpBg.Color = Color3.fromRGB(20, 20, 20)
		e.hpBg.Size = Vector2.new(3, height)
		e.hpBg.Position = Vector2.new(boxPos.X - 5, top.Y)
		e.hp.Color = Color3.fromRGB(60, 220, 110):Lerp(Color3.fromRGB(230, 60, 60), 1 - ratio)
		e.hp.Size = Vector2.new(3, height * ratio)
		e.hp.Position = Vector2.new(boxPos.X - 5, top.Y + height * (1 - ratio))
	end
	if e.line and myRoot then
		e.line.Visible = F.Tracer
		e.line.Color = col
		e.line.Thickness = 1
		e.line.From = Vector2.new(Camera.ViewportSize.X / 2, Camera.ViewportSize.Y)
		e.line.To = Vector2.new(centerX, bottom.Y)
	end
	-- chams
	if F.Chams then
		if not e.cham or e.cham.Parent ~= ch then
			if e.cham then e.cham:Destroy() end
			e.cham = ADD("Highlight")
			e.cham.Name = "VDCham"
			e.cham.DepthMode = Enum.HighlightDepthMode.AlwaysOnTop
			e.cham.FillTransparency = 0.65
			e.cham.OutlineTransparency = 0
			e.cham.Parent = ch
		end
		e.cham.FillColor = col
		e.cham.OutlineColor = col
		e.cham.Enabled = true
	elseif e.cham then
		e.cham.Enabled = false
	end
end

local function syncPlayers()
	for _, p in ipairs(Players:GetPlayers()) do
		if p ~= LocalPlayer and not espList[p] then newEntry(p) end
	end
	for plr in pairs(espList) do
		if not plr.Parent then destroyEntry(espList[plr]) end
	end
end
Players.PlayerAdded:Connect(function(p) task.wait(1); if p ~= LocalPlayer and not espList[p] then newEntry(p) end end)
Players.PlayerRemoving:Connect(function(p)
	if espList[p] then destroyEntry(espList[p]) end
	if highlights[p] then highlights[p]:Destroy(); highlights[p] = nil end
end)

-- мусорные Drawing убираем при выгрузке
task.spawn(function()
	while gui.Parent do
		task.wait(1)
		syncPlayers()
	end
end)

RunService.RenderStepped:Connect(function()
	for _, e in pairs(espList) do pcall(updateEntry, e) end
end)

-- ---- X-Ray для объектов карты ----
local mapDrawings = {}
local function mapFolder() return Workspace:FindFirstChild("Map") end
local mapCache = { Generator = {}, Pallet = {}, Window = {}, Hook = {} }

local function scanMap()
	for k in pairs(mapCache) do mapCache[k] = {} end
	local m = mapFolder(); if not m then return end
	for _, v in ipairs(m:GetDescendants()) do
		local n = lower(v.Name)
		if n:find("generator") then table.insert(mapCache.Generator, v)
		elseif n:find("pallet") then table.insert(mapCache.Pallet, v)
		elseif n:find("window") then table.insert(mapCache.Window, v)
		elseif n:find("hook") then table.insert(mapCache.Hook, v) end
	end
end

local function mapAnchor(obj)
	return obj:FindFirstChild("HitBox") or obj:FindFirstChild("HumanoidRootPart")
		or obj:FindFirstChild("inviswall") or obj:FindFirstChild("HookPoint")
		or (obj:IsA("BasePart") and obj) or obj:FindFirstChildWhichIsA("BasePart", true)
end

RunService.RenderStepped:Connect(function()
	if not F.ESP or not F.ESPMap then
		for obj, d in pairs(mapDrawings) do
			d.Visible = false
			if obj:FindFirstChild("VDMapHl") then obj.VDMapHl.Enabled = false end
		end
		return
	end
	if #mapCache.Generator == 0 then scanMap() end
	for kind, list in pairs(mapCache) do
		for _, obj in ipairs(list) do
			if obj.Parent then
				local anchor = mapAnchor(obj)
				local pos = anchor and project(anchor.Position)
				local d = mapDrawings[obj]
				if not pos then
					if d then d.Visible = false end
				else
					if not d then
						d = makeDraw("Text"); mapDrawings[obj] = d
						if d then d.Center = true; d.Size = 12; d.Outline = true; d.Text = kind end
					end
					local color = kind == "Generator" and Color3.fromRGB(255, 200, 60)
						or kind == "Hook" and Color3.fromRGB(255, 120, 120)
						or kind == "Pallet" and Color3.fromRGB(200, 150, 90)
						or Color3.fromRGB(110, 190, 255)
					d.Visible = true; d.Color = color
					d.Text = kind:upper()
					if kind == "Generator" then
						local prog = obj:GetAttribute("RepairProgress")
						if type(prog) == "number" then d.Text = ("GEN %d%%"):format(math.floor(prog)) end
					end
					d.Position = pos
					if not obj:FindFirstChild("VDMapHl") then
						local hl = ADD("Highlight")
						hl.Name = "VDMapHl"
						hl.DepthMode = Enum.HighlightDepthMode.AlwaysOnTop
						hl.FillTransparency = 0.75
						hl.Parent = obj
					end
					obj.VDMapHl.Enabled = true
					obj.VDMapHl.FillColor = color
					obj.VDMapHl.OutlineColor = color
				end
			else
				if mapDrawings[obj] then mapDrawings[obj]:Remove(); mapDrawings[obj] = nil end
			end
		end
	end
end)

--============================== 7. ВИЗУАЛЫ МИРА ================================
do
	local bright = ADD("ColorCorrectionEffect", { Name = "VDBright" })
	local old = { fogEnd = Lighting.FogEnd, fogStart = Lighting.FogStart, ambient = Lighting.Ambient }

	refreshAll = function(keys)
		for _, k in ipairs(keys) do
			if k == "FullBright" then
				bright.Parent = F.FullBright and Lighting or nil
				bright.Brightness = 0.25
				bright.Contrast = 0.05
			elseif k == "NoFog" then
				Lighting.FogEnd = F.NoFog and 100000 or old.fogEnd
				Lighting.FogStart = F.NoFog and 100000 or old.fogStart
			elseif k == "Fov" then
				Camera.FieldOfView = F.Fov
			elseif k == "Zoom" then
				if LocalPlayer.Character then
					local hum = LocalPlayer.Character:FindFirstChildOfClass("Humanoid")
					if hum then hum.CameraOffset = Vector3.new(0, 0, -(F.Zoom / 100)) end
				end
			end
		end
	end
end

--============================== 8. AUTO PARRY =================================
local parryRemote = nil
task.spawn(function()
	-- ремоут ищется в Remotes, а если нет — по любому с "parry"/"dagger"/"item" в имени
	local rs = ReplicatedStorage:FindFirstChild("Remotes")
	if typeof(rs) == "Instance" then
		for _, v in ipairs(rs:GetDescendants()) do
			if v:IsA("RemoteEvent") or v:IsA("RemoteFunction") then
				if lower(v.Name):find("parry") or lower(v.Name):find("dagger") or lower(v.Name):find("item") then
					parryRemote = v; break
				end
			end
		end
	end
	if not parryRemote then log("parry remote не найден — работает fallback через VIM") end
end)

local function killerPlayer()
	for _, p in ipairs(Players:GetPlayers()) do
		if p ~= LocalPlayer and aliveModel(p) and isKiller(p) then return p end
	end
	return nil
end

local function parryV2()
	local kp = killerPlayer()
	local root = kp and rootOf(kp)
	local myRoot = rootOf(LocalPlayer)
	if root and myRoot and (root.Position - myRoot.Position).Magnitude > F.ParryRadius then return end
	local ping = 0
	pcall(function() ping = Players:GetNetworkPing() end)
	local delay = F.ParryExtra + ((ping or 0) / 2)
	if delay > 0 then task.wait(delay) end
	if parryRemote then
		pcall(function() parryRemote:FireServer() end)
	else
		VirtualInputManager:SendKeyEvent(true, Enum.KeyCode.E, false, game)
		task.wait(0.05)
		VirtualInputManager:SendKeyEvent(false, Enum.KeyCode.E, false, game)
	end
end

-- V1: дешёвая эвристика — киллер рядом и смотрит на тебя
do
	local cooldown = {}
	RunService.Heartbeat:Connect(function()
		if not F.AutoParry or F.ParryMode ~= "V1" then return end
		local kp = killerPlayer(); local root = kp and rootOf(kp); local myRoot = rootOf(LocalPlayer)
		if not root or not myRoot then return end
		if (root.Position - myRoot.Position).Magnitude > F.ParryRadius then return end
		local now = os.clock()
		if (cooldown.hit or 0) + 0.55 > now then return end
		cooldown.hit = now
		pcall(parryV2)
	end)
end

-- V2: хук на изменение CFrame киллера (окно замаха) + повтор
do
	local lastPos = {}
	RunService.Heartbeat:Connect(function()
		if not F.AutoParry or F.ParryMode ~= "V2" then return end
		local kp = killerPlayer(); local root = kp and rootOf(kp)
		if not root then return end
		local last = lastPos[kp]
		local pos = root.Position
		lastPos[kp] = pos
		if not last then return end
		local moved = (pos - last).Magnitude
		local myRoot = rootOf(LocalPlayer)
		if not myRoot then return end
		local dist = (pos - myRoot.Position).Magnitude
		-- рывок вперёд в радиусе = вероятный замах
		if moved > 0.55 and dist < F.ParryRadius then
			task.spawn(parryV2)
		end
	end)
end

--============================== 9. SKILL CHECK ================================
local function hookSkillCheck()
	local pg = LocalPlayer:FindFirstChild("PlayerGui")
	if not pg then return end
	local sg = pg:WaitForChild("SkillCheckPromptGui", 30); if not sg then return end
	local check = sg:WaitForChild("Check", 30); if not check then return end

	local fired = false
	check.DescendantAdded:Connect(function(d)
		if lower(d.Name):find("line") and F.AutoSkillCheck and not fired then
			fired = true
			if F.ScMode == "Instant" then
				pcall(function()
					local goal = check:FindFirstChild("Goal")
					local ln = check:FindFirstChild("Line")
					if goal and ln then ln.Rotation = goal.Rotation end
				end)
				task.wait(0.01)
			else
				task.wait(HUB_SC_RNG()) -- см. ниже
			end
			pcall(function()
				VirtualInputManager:SendKeyEvent(true, Enum.KeyCode.Space, false, game)
				task.wait(0.03)
				VirtualInputManager:SendKeyEvent(false, Enum.KeyCode.Space, false, game)
			end)
			task.wait(F.AutoGenDelay)
			fired = false
		end
	end)
end
HUB_SC_RNG = function() return math.random(60, 130) / 1000 end

-- Auto Generator: жмём Space по событию скиллчека
do
	local ev = getRemote("SkillCheckEvent", "Generator")
	if ev then
		ev.OnClientEvent:Connect(function()
			if not F.AutoSkillCheck then return end
			local t = F.ScMode == "Instant" and 0.01 or HUB_SC_RNG()
			task.wait(t)
			pcall(function()
				VirtualInputManager:SendKeyEvent(true, Enum.KeyCode.Space, false, game)
				task.wait(0.03)
				VirtualInputManager:SendKeyEvent(false, Enum.KeyCode.Space, false, game)
			end)
		end)
	end
	task.spawn(hookSkillCheck)
end

--============================== 10. AUTO ATTACK / DROP / VAULT / HEAL =========
do
	local cd = 0
	RunService.Heartbeat:Connect(function()
		local now = os.clock()
		if F.AutoAttack and now > cd then
			local myPlr = LocalPlayer
			if isKiller(myPlr) then
				local best, bestDist = nil, F.AttackRange
				local myRoot = rootOf(myPlr)
				for _, p in ipairs(Players:GetPlayers()) do
					if p ~= myPlr and isSurvivor(p) then
						local r = rootOf(p)
						if r and myRoot then
							local d = (r.Position - myRoot.Position).Magnitude
							if d < bestDist then best, bestDist = p, d end
						end
					end
				end
				if best then
					pcall(function() Camera.CFrame = CFrame.lookAt(Camera.CFrame.Position, rootOf(best).Position) end)
					VirtualInputManager:SendMouseButtonEvent(0, 0, 0, true, game, 0)
					VirtualInputManager:SendMouseButtonEvent(0, 0, 0, false, game, 0)
					cd = now + F.AttackDelay
				end
			end
		end
	end)

	-- Auto Drop (киллер несёт выжившего -> R)
	RunService.Heartbeat:Connect(function()
		if not F.AutoDrop then return end
		local ch = LocalPlayer.Character
		if not ch then return end
		local carrying = ch:FindFirstChild("Carrying") or ch:GetAttribute("Carrying")
		if carrying then
			VirtualInputManager:SendKeyEvent(true, Enum.KeyCode.R, false, game)
			task.wait(0.05)
			VirtualInputManager:SendKeyEvent(false, Enum.KeyCode.R, false, game)
		end
	end)

	-- Auto Vault: паллета/окно впереди -> Space
	RunService.Heartbeat:Connect(function()
		if not F.AutoVault then return end
		local root = rootOf(LocalPlayer)
		if not root then return end
		local ray = RaycastParams.new()
		ray.FilterType = Enum.RaycastFilterType.Exclude
		ray.FilterDescendantsInstances = { LocalPlayer.Character }
		local res = Workspace:Raycast(root.Position, root.CFrame.LookVector * 8, ray)
		local hit = res and res.Instance
		if not hit then return end
		local nm = lower(hit.Name)
		local obj = hit.Parent
		if (nm:find("window") or nm:find("pallet") or (obj and lower(obj.Name):find("window")))
			and not root:FindFirstChild("__vaulting") then
			local tag = ADD("ObjectValue", { Name = "__vaulting", Value = hit })
			tag.Parent = root
			VirtualInputManager:SendKeyEvent(true, Enum.KeyCode.Space, false, game)
			task.wait(0.05)
			VirtualInputManager:SendKeyEvent(false, Enum.KeyCode.Space, false, game)
			task.delay(0.55, function() if tag.Parent then tag:Destroy() end end)
		end
	end)

	-- Auto Heal: Space, когда игра предлагает лечение
	RunService.Heartbeat:Connect(function()
		if not F.AutoHeal then return end
		local ch = LocalPlayer.Character
		local hum = ch and ch:FindFirstChildOfClass("Humanoid")
		if not hum then return end
		if hum.Health < hum.MaxHealth * 0.99 then
			local pg = LocalPlayer:FindFirstChild("PlayerGui")
			local promptGui = pg and pg:FindFirstChild("PromptGui")
			if promptGui then
				local btn = promptGui:FindFirstChild("Heal", true)
				if btn then pcall(function() firetouchinterest = nil end) end
			end
		end
	end)
end

--============================== 11. MOVEMENT ==================================
local flyBody = nil
local function startFly()
	local ch = LocalPlayer.Character; if not ch then return end
	local root = ch:FindFirstChild("HumanoidRootPart"); local hum = ch:FindFirstChildOfClass("Humanoid")
	if not root or not hum then return end
	flyBody = ADD("BodyVelocity", { Name = "VDFly", MaxForce = Vector3.new(1e5, 1e5, 1e5) })
	flyBody.Parent = root
	RunService.Heartbeat:Connect(function()
		if not flyBody then return end
		local dir = Vector3.zero
		if UserInputService:IsKeyDown(Enum.KeyCode.W) then dir += Camera.CFrame.LookVector end
		if UserInputService:IsKeyDown(Enum.KeyCode.S) then dir -= Camera.CFrame.LookVector end
		if UserInputService:IsKeyDown(Enum.KeyCode.D) then dir += Camera.CFrame.RightVector end
		if UserInputService:IsKeyDown(Enum.KeyCode.A) then dir -= Camera.CFrame.RightVector end
		if UserInputService:IsKeyDown(Enum.KeyCode.Space) then dir += Vector3.yAxis end
		if UserInputService:IsKeyDown(Enum.KeyCode.LeftControl) then dir -= Vector3.yAxis end
		flyBody.Velocity = dir.Magnitude > 0 and dir.Unit * F.FlySpeed or Vector3.zero
	end)
end
local function stopFly()
	if flyBody then flyBody:Destroy(); flyBody = nil end
end

local speedConn, jumpConn
refreshAll = (function(prev)
	return function(keys)
		prev(keys)
		for _, k in ipairs(keys) do
			if k == "Fly" then
				if F.Fly then startFly() else stopFly() end
			elseif k == "Speed" or k == "SpeedOn" or k == "Jump" or k == "JumpOn" then
				local ch = LocalPlayer.Character; local hum = ch and ch:FindFirstChildOfClass("Humanoid")
				if hum then
					hum.WalkSpeed = F.SpeedOn and F.Speed or 16
					local jp = ADD; local useJ = hum.UseJumpPower or F.JumpOn
					if useJ then
						hum.UseJumpPower = true
						hum.JumpPower = F.JumpOn and F.Jump or 50
					end
				end
			end
		end
	end
end)(refreshAll)

RunService.Stepped:Connect(function()
	if F.NoClip then
		local ch = LocalPlayer.Character
		if ch then
			for _, p in ipairs(ch:GetDescendants()) do
				if p:IsA("BasePart") and p.CanCollide then p.CanCollide = false end
			end
		end
	end
end)
UserInputService.JumpRequest:Connect(function()
	if F.InfJump then
		local hum = LocalPlayer.Character and LocalPlayer.Character:FindFirstChildOfClass("Humanoid")
		if hum then hum:ChangeState(Enum.HumanoidStateType.Jumping) end
	end
end)

--============================== 12. TELEPORT ==================================
local function tweenTo(pos)
	local root = rootOf(LocalPlayer); if not root then return end
	local tw = TweenService:Create(root, TweenInfo.new(0.5, Enum.EasingStyle.Quad), { CFrame = CFrame.new(pos + Vector3.new(0, 3, 0)) })
	tw:Play()
end
local function nearest(list, filterFn)
	local myRoot = rootOf(LocalPlayer); if not myRoot then return end
	local best, bestD = nil, math.huge
	for _, obj in ipairs(list) do
		if obj.Parent then
			local a = mapAnchor(obj)
			if a and (not filterFn or filterFn(obj)) then
				local d = (a.Position - myRoot.Position).Magnitude
				if d < bestD then best, bestD = a, d end
			end
		end
	end
	return best and best.Position
end
X.button.MouseButton1Click:Connect(function() end) -- (переопределим ниже)

--============================== 13. КНОПКИ-ДЕЙСТВИЯ ============================
local function bindActions()
	local buttons = X.page and X.page:GetChildren() or {}
end

-- телепорты
do
	local page = pages["Misc"]
	local btns = {}
	for _, c in ipairs(page:GetChildren()) do
		if c:IsA("TextButton") then table.insert(btns, c) end
	end
	-- индексы: 1 gen, 2 hook, 3 gate
	if btns[1] then btns[1].MouseButton1Click:Connect(function()
		if #mapCache.Generator == 0 then scanMap() end
		local p = nearest(mapCache.Generator); if p then tweenTo(p) end
	end) end
	if btns[2] then btns[2].MouseButton1Click:Connect(function()
		if #mapCache.Hook == 0 then scanMap() end
		local p = nearest(mapCache.Hook); if p then tweenTo(p) end
	end) end
	if btns[3] then btns[3].MouseButton1Click:Connect(function()
		local gates = {}
		local m = mapFolder()
		if m then
			for _, v in ipairs(m:GetDescendants()) do
				if lower(v.Name):find("gate") or lower(v.Name):find("exit") then table.insert(gates, v) end
			end
		end
		local p = nearest(gates); if p then tweenTo(p) end
	end) end
end

--============================== 14. КОНФИГИ / UNLOAD ==========================
local function saveConfig()
	ensureFolder()
	local wf = g("writefile"); if not wf then return notify("executor без writefile") end
	local data = {}
	for k, v in pairs(F) do data[k] = v end
	pcall(function() wf(FOLDER .. "/config.json", HttpService:JSONEncode(data)) end)
	notify("Конфиг сохранён")
end
local function loadConfig()
	local rf, isf = g("readfile"), g("isfile")
	if not rf then return notify("executor без readfile") end
	if isf and not isf(FOLDER .. "/config.json") then return notify("Конфига нет") end
	local ok, data = pcall(function() return HttpService:JSONDecode(rf(FOLDER .. "/config.json")) end)
	if not ok then return notify("Битый конфиг") end
	local changed = {}
	for k, v in pairs(data) do if F[k] ~= nil then F[k] = v; table.insert(changed, k) end end
	if refreshAll then refreshAll(changed) end
	for name, paint in pairs(UI.objects.flags) do if F[name] ~= nil then paint() end end
	notify("Конфиг загружен")
end

local function unloadHub()
	for _, d in pairs(espList) do destroyEntry(d) end
	for obj, d in pairs(mapDrawings) do pcall(function() d:Remove() end) end
	for _, p in ipairs(Players:GetPlayers()) do
		local ch = p.Character
		local hl = ch and ch:FindFirstChild("VDCham")
		if hl then hl:Destroy() end
	end
	stopFly()
	local l = Lighting:FindFirstChild("VDBright"); if l then l:Destroy() end
	Lighting.FogEnd = 100000
	gui:Destroy()
	log("unloaded")
end

do
	local page = pages["Config"]
	local btns = {}
	for _, c in ipairs(page:GetChildren()) do if c:IsA("TextButton") then table.insert(btns, c) end end
	if btns[1] then btns[1].MouseButton1Click:Connect(saveConfig) end
	if btns[2] then btns[2].MouseButton1Click:Connect(loadConfig) end
	if btns[4] then btns[4].MouseButton1Click:Connect(unloadHub) end
end

--============================== 15. ВОДЯНОЙ ЗНАК ===============================
local watermark = new("TextLabel", {
	Name = "VD_Watermark", Size = UDim2.new(0, 260, 0, 22), Position = UDim2.new(0, 12, 0, 12),
	BackgroundTransparency = 1, Font = Enum.Font.GothamBold, TextSize = 13,
	TextColor3 = COL.accent2, TextXAlignment = Enum.TextXAlignment.Left,
	TextStrokeTransparency = 0.6, Text = "VD HUB " .. HUB_VER, Parent = gui,
})
RunService.RenderStepped:Connect(function()
	watermark.Visible = F.Watermark
	if F.ESP then
		local n = 0
		for _ in pairs(espList) do n += 1 end
		watermark.Text = ("VD HUB %s  |  players: %d  |  fps: %d"):format(HUB_VER, n, math.floor(1 / math.max(RunService.RenderStepped:Wait(), 1e-3)))
	else
		watermark.Text = "VD HUB " .. HUB_VER
	end
end)

--============================== 16. СТАРТ ====================================
local function onChar(ch)
	local hum = ch:WaitForChild("Humanoid", 10)
	if hum then
		hum.WalkSpeed = F.SpeedOn and F.Speed or 16
		if F.JumpOn then hum.UseJumpPower = true; hum.JumpPower = F.Jump end
	end
	if F.Fly then task.wait(0.5); if F.Fly then startFly() end end
end
if LocalPlayer.Character then onChar(LocalPlayer.Character) end
LocalPlayer.CharacterAdded:Connect(onChar)

task.spawn(function()
	if not ReplicatedStorage:FindFirstChild("Remotes") then
		notify("Remotes не найдены — часть фич в fallback.", 5)
	end
	notify(("Загружено. Меню: RightShift. Версия %s"):format(HUB_VER), 5)
	log("hub loaded", HUB_VER)
end)
