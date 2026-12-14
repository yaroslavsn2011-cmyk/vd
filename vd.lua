--============================== 0. СЕРВИСЫ / ОКРУЖЕНИЕ ========================
local Players = game:GetService("Players")
local RunService = game:GetService("RunService")
local TweenService = game:GetService("TweenService")
local UserInputService = game:GetService("UserInputService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Workspace = game:GetService("Workspace")
local Lighting = game:GetService("Lighting")
local CoreGui = game:GetService("CoreGui")
local HttpService = game:GetService("HttpService")
local StarterGui = game:GetService("StarterGui")
local VirtualInputManager = game:GetService("VirtualInputManager")

local LocalPlayer = Players.LocalPlayer
local Camera = Workspace.CurrentCamera

local HUB_VER = "2.0.0"
local FOLDER = "VD_Hub"
local PLACE_ID = 93978595733734

-- injector-safe: повторный запуск выгружает прошлый экземпляр
if rawget(_G, "__VD_HUB_KILL") then pcall(_G.__VD_HUB_KILL) end
local unloaded = false

--============================== 1. ФЛАГИ ======================================
local F = {
ESP = false, ESPTeam = false, ESPKillers = true, ESPSurvivors = true, ESPMap = false,
Box = false, Names = true, Tags = true, Health = true, Distance = true,
Tracer = false, Skeleton = false, Chams = false, MaxDist = 500,
FullBright = false, NoFog = false, Fov = 70, Zoom = 0,
AutoParry = false, ParryMode = "V2", ParryRadius = 22, ParryExtra = 0.02,
AutoSkillCheck = false, ScMode = "RNG",
AutoAttack = false, AttackRange = 12, AttackDelay = 0.45,
AutoVault = false, AutoDrop = false, AutoHeal = false,
Speed = 16, SpeedOn = false, Jump = 50, JumpOn = false,
Fly = false, FlySpeed = 60, NoClip = false, InfJump = false,
AutoGenerator = false, AutoGenDelay = 0.75, Watermark = true,
}

--============================== 2. ХЕЛПЕРЫ ====================================
local function log(...) print("[VD-Hub]", ...) end
local function notify(txt, secs)
pcall(function()
StarterGui:SetCore("SendNotification", {
Title = "VD Hub", Text = tostring(txt), Duration = secs or 3,
})
end)
end
local function clamp(v, a, b) return math.max(a, math.min(b, v)) end
local function lower(s) return string.lower(tostring(s)) end
local function teamOf(p) return p.Team and p.Team.Name or "" end
local function isKiller(p) return lower(teamOf(p)):find("killer") ~= nil end
local function isSurvivor(p) return lower(teamOf(p)):find("survivor") ~= nil end
local function aliveModel(p)
local ch = p.Character
if not ch then return nil end
local hum = ch:FindFirstChildOfClass("Humanoid")
if not hum or hum.Health <= 0 then return nil end
return ch
end
local function rootOf(p)
local ch = aliveModel(p); if not ch then return nil end
return ch:FindFirstChild("HumanoidRootPart") or ch.PrimaryPart
end
local function g(name) return rawget(_G, name) end
local function hui() local f = g("gethui"); return f and f() or CoreGui end
local function ensureFolder()
pcall(function()
local isf, mk = g("isfolder"), g("makefolder")
if isf and mk and not isf(FOLDER) then mk(FOLDER) end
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

--============================== 3. UI TOOLKIT =================================
local ADD = Instance.new
local COL = {
bg = Color3.fromRGB(13, 13, 16), panel = Color3.fromRGB(19, 19, 24),
line = Color3.fromRGB(38, 38, 46), text = Color3.fromRGB(236, 236, 240),
dim = Color3.fromRGB(140, 140, 152), accent = Color3.fromRGB(178, 34, 34),
accent2 = Color3.fromRGB(255, 92, 92), ok = Color3.fromRGB(80, 200, 120),
off = Color3.fromRGB(48, 48, 56),
}
local UI = { open = true, flags = {} }
local refreshAll

local function new(cls, props, parent)
local o = ADD(cls)
for k, v in pairs(props or {}) do o[k] = v end
if parent then o.Parent = parent end
return o
end
local function corner(o, r) new("UICorner", { CornerRadius = UDim.new(0, r or 4) }, o) end
local function stroke(o, c, t) new("UIStroke", { Color = c or COL.line, Thickness = t or 1 }, o) end

local function toggleRow(parent, label, key)
local row = new("Frame", { Size = UDim2.new(1, 0, 0, 24), BackgroundTransparency = 1 }, parent)
new("TextLabel", {
Size = UDim2.new(1, -46, 1, 0), BackgroundTransparency = 1, Font = Enum.Font.Gotham,
TextSize = 12, TextXAlignment = Enum.TextXAlignment.Left, TextColor3 = COL.text, Text = label,
}, row)
local box = new("TextButton", {
Size = UDim2.new(0, 34, 0, 16), Position = UDim2.new(1, -34, 0.5, 0),
AnchorPoint = Vector2.new(0, 0.5), BackgroundColor3 = F[key] and COL.accent or COL.off,
Text = "", AutoButtonColor = false,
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
end
box.MouseButton1Click:Connect(function()
F[key] = not F[key]; paint()
if refreshAll then refreshAll({ key }) end
end)
UI.flags[key] = paint
return row
end

local function sliderRow(parent, label, key, min, max, step, suffix, integer)
local wrap = new("Frame", { Size = UDim2.new(1, 0, 0, 38), BackgroundTransparency = 1 }, parent)
local val = new("TextLabel", {
Size = UDim2.new(0, 60, 0, 14), Position = UDim2.new(1, -60, 0, 0), BackgroundTransparency = 1,
Font = Enum.Font.GothamMedium, TextSize = 11, TextColor3 = COL.dim,
TextXAlignment = Enum.TextXAlignment.Right, Text = tostring(F[key]) .. (suffix or ""),
}, wrap)
new("TextLabel", {
Size = UDim2.new(1, -60, 0, 14), BackgroundTransparency = 1, Font = Enum.Font.Gotham,
TextSize = 12, TextColor3 = COL.text, TextXAlignment = Enum.TextXAlignment.Left, Text = label,
}, wrap)
local bar = new("Frame", {
Size = UDim2.new(1, 0, 0, 5), Position = UDim2.new(0, 0, 0, 22),
BackgroundColor3 = COL.off, BorderSizePixel = 0,
}, wrap)
corner(bar, 3)
local function pct() return clamp((F[key] - min) / (max - min), 0, 1) end
local fill = new("Frame", { Size = UDim2.fromScale(pct(), 1), BackgroundColor3 = COL.accent, BorderSizePixel = 0 }, bar)
corner(fill, 3)
local hitbox = new("TextButton", { Size = UDim2.new(1, 0, 1, 0), BackgroundTransparency = 1, Text = "" }, bar)
local dragging = false
local function apply(x)
local p = clamp((x - bar.AbsolutePosition.X) / bar.AbsoluteSize.X, 0, 1)
local v = min + (max - min) * p
v = (step and step > 0) and math.floor(v / step + 0.5) * step or math.floor(v)
if integer then v = math.floor(v) end
F[key] = v
fill.Size = UDim2.fromScale(pct(), 1)
val.Text = tostring(v) .. (suffix or "")
if refreshAll then refreshAll({ key }) end
end
hitbox.MouseButton1Down:Connect(function() dragging = true; apply(UserInputService:GetMouseLocation().X) end)
UserInputService.InputEnded:Connect(function(i)
if i.UserInputType == Enum.UserInputType.MouseButton1 then dragging = false end
end)
UserInputService.InputChanged:Connect(function(i)
if dragging and i.UserInputType == Enum.UserInputType.MouseMovement then apply(i.Position.X) end
end)
return wrap
end

local function dropdownRow(parent, label, key, options, after)
local wrap = new("Frame", {
Size = UDim2.new(1, 0, 0, 24), BackgroundTransparency = 1, ClipsDescendants = true,
}, parent)
local btn = new("TextButton", {
Size = UDim2.new(1, 0, 0, 24), BackgroundColor3 = COL.panel, Text = "", AutoButtonColor = false,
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
Size = UDim2.new(1, -8, 0, 18), Position = UDim2.new(0, 4, 0, ly), BackgroundTransparency = 1,
Text = opt, Font = Enum.Font.Gotham, TextSize = 11, TextColor3 = COL.text,
TextXAlignment = Enum.TextXAlignment.Left,
}, list)
o.MouseButton1Click:Connect(function()
F[key] = opt; cur.Text = opt
if after then after(opt) end
end)
ly += 20
end
local opened = false
btn.MouseButton1Click:Connect(function()
opened = not opened
list.Size = UDim2.new(1, 0, 0, opened and ly or 0)
wrap.Size = UDim2.new(1, 0, 0, opened and (24 + ly + 4) or 24)
end)
return wrap
end

local function buttonRow(parent, label, callback)
local b = new("TextButton", {
Size = UDim2.new(1, 0, 0, 24), BackgroundColor3 = COL.panel, Text = label,
Font = Enum.Font.GothamMedium, TextSize = 11, TextColor3 = COL.text, AutoButtonColor = false,
}, parent)
corner(b, 4)
b.MouseEnter:Connect(function() b.BackgroundColor3 = COL.line end)
b.MouseLeave:Connect(function() b.BackgroundColor3 = COL.panel end)
b.MouseButton1Click:Connect(function()
pcall(callback)
b.Text = "OK"
task.delay(0.6, function() if b.Parent then b.Text = label end end)
end)
return b
end

local function labelRow(parent, text, color)
return new("TextLabel", {
Size = UDim2.new(1, 0, 0, 18), BackgroundTransparency = 1, Font = Enum.Font.GothamMedium,
TextSize = 11, TextColor3 = color or COL.dim, TextXAlignment = Enum.TextXAlignment.Left, Text = text,
}, parent)
end
local function divider(parent)
return new("Frame", { Size = UDim2.new(1, 0, 0, 1), BackgroundColor3 = COL.line, BorderSizePixel = 0 }, parent)
end

--============================== 4. СТАРТОВЫЙ ЭКРАН ============================
local splash = new("ScreenGui", {
Name = "VD_Splash", ResetOnSpawn = false, IgnoreGuiInset = true,
DisplayOrder = 20_000, Parent = hui(),
})
local sFrame = new("Frame", {
Size = UDim2.new(0, 340, 0, 190), Position = UDim2.new(0.5, 0, 0.5, 0), AnchorPoint = Vector2.new(0.5, 0.5),
BackgroundColor3 = COL.bg, BorderSizePixel = 0, ClipsDescendants = true,
}, splash)
corner(sFrame, 10); stroke(sFrame, COL.accent, 1)
new("TextLabel", {
Size = UDim2.new(1, -24, 0, 24), Position = UDim2.new(0, 12, 0, 12), BackgroundTransparency = 1,
Font = Enum.Font.GothamBold, TextSize = 16, TextColor3 = COL.accent2,
TextXAlignment = Enum.TextXAlignment.Left, Text = "VIOLENCE DISTRICT • VD HUB",
}, sFrame)
new("TextLabel", {
Size = UDim2.new(1, -24, 0, 16), Position = UDim2.new(0, 12, 0, 38), BackgroundTransparency = 1,
Font = Enum.Font.GothamMedium, TextSize = 11, TextColor3 = COL.dim,
TextXAlignment = Enum.TextXAlignment.Left, Text = "v" .. HUB_VER .. " | injector-ready",
}, sFrame)
local sLog = new("TextLabel", {
Size = UDim2.new(1, -24, 0, 16), Position = UDim2.new(0, 12, 0, 62), BackgroundTransparency = 1,
Font = Enum.Font.Code, TextSize = 11, TextColor3 = COL.dim,
TextXAlignment = Enum.TextXAlignment.Left, Text = "проверка окружения...",
}, sFrame)
local sBarBg = new("Frame", {
Size = UDim2.new(1, -24, 0, 4), Position = UDim2.new(0, 12, 0, 84), BackgroundColor3 = COL.off,
}, sFrame)
corner(sBarBg, 2)
local sBar = new("Frame", { Size = UDim2.fromScale(0, 1), BackgroundColor3 = COL.accent }, sBarBg)
corner(sBar, 2)
local function splashStep(txt, pct, color)
sLog.Text = txt
sLog.TextColor3 = color or COL.dim
TweenService:Create(sBar, TweenInfo.new(0.25), { Size = UDim2.fromScale(pct, 1) }):Play()
end
local sButtons = new("Frame", {
Size = UDim2.new(1, -24, 0, 30), Position = UDim2.new(0, 12, 1, -44),
BackgroundTransparency = 1, Visible = false,
}, sFrame)
new("UIListLayout", { FillDirection = Enum.FillDirection.Horizontal, Padding = UDim.new(0, 8) }, sButtons)
local function splashButton(txt, color, cb)
local b = new("TextButton", {
Size = UDim2.new(0.5, -4, 1, 0), BackgroundColor3 = color, Text = txt,
Font = Enum.Font.GothamBold, TextSize = 12, TextColor3 = Color3.new(1, 1, 1), AutoButtonColor = false,
}, sButtons)
corner(b, 5)
b.MouseButton1Click:Connect(cb)
return b
end
local attachBtn = splashButton("ATTACH", COL.accent, function() end)
local closeBtn = splashButton("ПОЗЖЕ (RightShift)", COL.off, function() end)

task.spawn(function()
local issues = {}
if not g("gethui") then issues[#issues + 1] = "нет gethui" end
if not g("writefile") then issues[#issues + 1] = "нет writefile (конфиги offline)" end
if game.PlaceId ~= PLACE_ID then issues[#issues + 1] = "другое место" end
for i = 1, 4 do splashStep("проверка окружения...", i * 0.2, nil); task.wait(0.06) end
if #issues > 0 then
splashStep("внимание: " .. table.concat(issues, ", "), 1, Color3.fromRGB(255, 200, 80))
else
splashStep("окружение OK", 1, COL.ok)
end
task.wait(0.25)
sButtons.Visible = true
end)

--============================== 5. ОКНО / ВКЛАДКИ =============================
local gui = new("ScreenGui", {
Name = "VD_Hub", ResetOnSpawn = false, ZIndexBehavior = Enum.ZIndexBehavior.Sibling,
DisplayOrder = 10_000, IgnoreGuiInset = true, Parent = hui(),
})
gui.Enabled = false
local main = new("Frame", {
Size = UDim2.new(0, 470, 0, 350), Position = UDim2.new(0, 60, 0, 60),
BackgroundColor3 = COL.bg, BorderSizePixel = 0, Active = true,
}, gui)
corner(main, 8); stroke(main, COL.line)
local titleBar = new("Frame", { Size = UDim2.new(1, 0, 0, 34), BackgroundColor3 = COL.panel, BorderSizePixel = 0 }, main)
corner(titleBar, 8)
new("TextLabel", {
Size = UDim2.new(1, -110, 1, 0), Position = UDim2.new(0, 12, 0, 0), BackgroundTransparency = 1,
Font = Enum.Font.GothamBold, TextSize = 13, TextColor3 = COL.text,
TextXAlignment = Enum.TextXAlignment.Left, Text = "VIOLENCE DISTRICT • VD HUB " .. HUB_VER,
}, titleBar)
local minBtn = new("TextButton", {
Size = UDim2.new(0, 22, 0, 22), Position = UDim2.new(1, -46, 0, 6), BackgroundTransparency = 1,
Text = "–", Font = Enum.Font.GothamBold, TextSize = 15, TextColor3 = COL.dim,
}, titleBar)
local hideBtn = new("TextButton", {
Size = UDim2.new(0, 22, 0, 22), Position = UDim2.new(1, -24, 0, 6), BackgroundTransparency = 1,
Text = "×", Font = Enum.Font.GothamBold, TextSize = 15, TextColor3 = COL.dim,
}, titleBar)
local dragToggle = new("TextButton", {
Size = UDim2.new(1, -140, 0, 34), BackgroundTransparency = 1, Text = "",
}, titleBar)

local tabBar = new("Frame", {
Size = UDim2.new(0, 104, 1, -34), Position = UDim2.new(0, 0, 0, 34),
BackgroundColor3 = COL.panel, BorderSizePixel = 0,
}, main)
new("UIListLayout", { Padding = UDim.new(0, 2) }, tabBar)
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
ScrollBarThickness = 3, ScrollBarImageColor3 = COL.line,
AutomaticCanvasSize = Enum.AutomaticSize.Y, CanvasSize = UDim2.new(),
}, content)
new("UIListLayout", { Padding = UDim.new(0, 5) }, scroll)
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
do
local dragging, startPos, startInput = false, nil, nil
dragToggle.InputBegan:Connect(function(i)
if i.UserInputType == Enum.UserInputType.MouseButton1 or i.UserInputType == Enum.UserInputType.Touch then
dragging, startInput, startPos = true, i, main.Position
i.Changed:Connect(function()
if dragging then
main.Position = UDim2.new(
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
local function toggleMenu(state)
main.Visible = state; content.Visible = state; tabBar.Visible = state
main.Size = state and UDim2.new(0, 470, 0, 350) or UDim2.new(0, 470, 0, 34)
UI.open = state
if not state then gui.Enabled = false end
end
minBtn.MouseButton1Click:Connect(function() toggleMenu(false); gui.Enabled = false end)
hideBtn.MouseButton1Click:Connect(function() gui.Enabled = false end)
UserInputService.InputBegan:Connect(function(i, gp)
if gp or unloaded then return end
if i.KeyCode == Enum.KeyCode.RightShift then
if gui.Enabled and main.Visible then
gui.Enabled = false
else
gui.Enabled = true; toggleMenu(true)
end
end
end)

--============================== 6. ПОСТРОЕНИЕ ВКЛАДОК =========================
local order = 0
local function buildTab(name)
local page = addTab(name)
local function push(o) o.LayoutOrder = order; order += 1; return o end
return {
raw = page,
label = function(, t, c) return push(labelRow(page, t, c)) end,
toggle = function(, t, k) return push(toggleRow(page, t, k)) end,
slider = function(, t, k, mi, ma, st, sf, i) return push(sliderRow(page, t, k, mi, ma, st, sf, i)) end,
drop = function(, t, k, o, a) return push(dropdownRow(page, t, k, o, a)) end,
button = function(, t, cb) return push(buttonRow(page, t, cb)) end,
div = function() return push(divider(page)) end,
}
end

local V = buildTab("Visuals")
V:label("ESP")
V:toggle("Master ESP", "ESP")
V:toggle("Показывать свою команду", "ESPTeam")
V:toggle("Killers", "ESPKillers")
V:toggle("Survivors", "ESPSurvivors")
V:toggle("X-Ray карты", "ESPMap")
V:div()
V:label("Элементы игроков")
V:toggle("Box", "Box"); V:toggle("Names", "Names"); V:toggle("Role / tag", "Tags")
V:toggle("Health bar", "Health"); V:toggle("Distance", "Distance")
V:toggle("Tracer", "Tracer"); V:toggle("Skeleton", "Skeleton"); V:toggle("Chams", "Chams")
V:slider("Max distance (studs)", "MaxDist", 30, 2000, 10, "", true)
V:div()
V:label("World")
V:toggle("FullBright", "FullBright"); V:toggle("No fog", "NoFog")
V:slider("Camera FOV", "Fov", 40, 120, 1, ""); V:slider("Zoom", "Zoom", 0, 200, 1, "")

local C = buildTab("Combat")
C:label("Auto Parry")
C:toggle("Auto Parry", "AutoParry")
C:drop("Режим парри", "ParryMode", { "V1", "V2" })
C:slider("Parry radius", "ParryRadius", 6, 45, 1, "")
C:slider("Доп. задержка", "ParryExtra", 0, 0.3, 0.01, "s")
C:div()
C:label("Skill check")
C:toggle("Auto Skill Check", "AutoSkillCheck")
C:drop("Тип", "ScMode", { "RNG", "Instant" })
C:div()
C:label("Killer")
C:toggle("Auto Attack", "AutoAttack")
C:slider("Дистанция атаки", "AttackRange", 4, 30, 1, "")
C:slider("Задержка атаки", "AttackDelay", 0.1, 1.5, 0.05, "s")
C:div()
C:label("Survivor QoL")
C:toggle("Auto Vault", "AutoVault"); C:toggle("Auto Heal", "AutoHeal")
C:toggle("Auto Drop (R)", "AutoDrop")

local M = buildTab("Movement")
M:toggle("Speed hack", "SpeedOn"); M:slider("WalkSpeed", "Speed", 16, 200, 1, "")
M:toggle("Jump hack", "JumpOn"); M:slider("JumpPower", "Jump", 50, 400, 1, "")
M:toggle("Infinity jump", "InfJump"); M:toggle("Fly", "Fly")
M:slider("Fly speed", "FlySpeed", 10, 300, 5, ""); M:toggle("NoClip", "NoClip")

local X2 = buildTab("Misc")
X2:label("Generator automation")
X2:toggle("Auto Generator", "AutoGenerator")
X2:slider("Задержка подтверждения", "AutoGenDelay", 0.2, 2, 0.05, "s")
X2:div()
X2:label("Teleport")
local tpGenBtn = X2:button("К ближайшему генератору", function() end)
local tpHookBtn = X2:button("К ближайшему хуку", function() end)
local tpGateBtn = X2:button("К выходу (gate)", function() end)
X2:div()
X2:toggle("Watermark", "Watermark")
local unloadBtn = X2:button("Unload", function() end)

local K = buildTab("Config")
K:label("Конфиги")
local saveBtn = K:button("Сохранить", function() end)
local loadBtn = K:button("Загрузить", function() end)
local resetBtn = K:button("Сбросить флаги", function() end)
K:div()
K:label("Клавиша меню: RightShift")
local copyBtn = K:button("Скопировать loadstring", function() end)

--============================== 7. ESP ========================================
local espList = {}
local TEAM_COL = { killer = Color3.fromRGB(255, 66, 66), survivor = Color3.fromRGB(80, 180, 255) }
local function makeDraw(class, props)
if not Drawing then return nil end
local d = Drawing.new(class)
for k, v in pairs(props or {}) do d[k] = v end
return d
end
local function colorFor(p)
if isKiller(p) then return TEAM_COL.killer end
if isSurvivor(p) then return TEAM_COL.survivor end
return Color3.fromRGB(220, 220, 220)
end
local function project(pos)
local sp, on = Camera:WorldToViewportPoint(pos)
if not on then return nil end
return Vector2.new(sp.X, sp.Y), sp.Z
end

local function newEntry(plr)
local e = { plr = plr, line = makeDraw("Line"), box = makeDraw("Square"),
name = makeDraw("Text"), tag = makeDraw("Text"), hpBg = makeDraw("Square"),
hp = makeDraw("Square"), dist = makeDraw("Text"), skel = {} }
if e.name then e.name.Center = true; e.name.Size = 13; e.name.Outline = true end
if e.tag then e.tag.Center = true; e.tag.Size = 11; e.tag.Outline = true end
if e.dist then e.dist.Center = true; e.dist.Size = 11; e.dist.Outline = true end
for _ = 1, 6 do
local l = makeDraw("Line")
if l then l.Thickness = 1; l.Transparency = 0.35; table.insert(e.skel, l) end
end
espList[plr] = e
end
local function destroyEntry(e)
for _, d in pairs(e) do
if typeof(d) == "Instance" then d:Destroy()
elseif type(d) == "table" then
for _, x in ipairs(d) do pcall(x.Remove, x) end
elseif d and d.Remove then pcall(d.Remove, d) end
end
espList[e.plr] = nil
end

local SKEL_PAIRS = { { "Head", "UpperTorso" }, { "UpperTorso", "LowerTorso" },
{ "UpperTorso", "LeftUpperArm" }, { "UpperTorso", "RightUpperArm" },
{ "LowerTorso", "LeftUpperLeg" }, { "LowerTorso", "RightUpperLeg" } }

local function updateEntry(e)
local plr, ch = e.plr, aliveModel(e.plr)
local root = ch and ch:FindFirstChild("HumanoidRootPart")
local head = ch and ch:FindFirstChild("Head")
local ok = F.ESP and root and head
if ok and isKiller(plr) and not F.ESPKillers then ok = false end
if ok and isSurvivor(plr) and not F.ESPSurvivors then ok = false end
if ok and not F.ESPTeam and teamOf(plr) == teamOf(LocalPlayer) then ok = false end
local myRoot = rootOf(LocalPlayer)
local dist = (myRoot and root) and (myRoot.Position - root.Position).Magnitude or 0
if dist > F.MaxDist then ok = false end

Копировать
local function hide()
	for _, d in pairs(e) do
		if d and d.Visible ~= nil then d.Visible = false end
		if type(d) == "table" then for _, x in ipairs(d) do x.Visible = false end end
	end
	if e.cham and e.cham.Parent then e.cham.Enabled = false end
end
if not ok then hide() return end

local col = colorFor(plr)
local top = project(head.Position + Vector3.new(0, 0.6, 0))
local bottom = project(root.Position - Vector3.new(0, 2.6, 0))
if not top or not bottom then hide() return end

local h = math.abs(bottom.Y - top.Y)
local w = h * 0.55
local cx = top.X
local bp = Vector2.new(cx - w / 2, top.Y)

if e.box then
	e.box.Visible = F.Box; e.box.Color = col; e.box.Thickness = 1
	e.box.Size = Vector2.new(w, h); e.box.Position = bp
end
if e.name then
	e.name.Visible = F.Names; e.name.Color = col; e.name.Text = plr.Name
	e.name.Position = Vector2.new(cx, top.Y - 16)
end
if e.tag then
	local role = isKiller(plr) and "KILLER" or (isSurvivor(plr) and "SURVIVOR" or teamOf(plr))
	e.tag.Visible = F.Tags; e.tag.Color = col; e.tag.Text = role
	e.tag.Position = Vector2.new(cx, bottom.Y + 3)
end
if e.dist then
	e.dist.Visible = F.Distance; e.dist.Color = Color3.fromRGB(230, 230, 230)
	e.dist.Text = ("%d m"):format(math.floor(dist)); e.dist.Position = Vector2.new(cx, top.Y - 30)
end
if e.hpBg and e.hp then
	local hum = ch:FindFirstChildOfClass("Humanoid")
	local r = hum and clamp(hum.Health / math.max(hum.MaxHealth, 1), 0, 1) or 0
	e.hpBg.Visible, e.hp.Visible = F.Health, F.Health
	e.hpBg.Color = Color3.fromRGB(20, 20, 20)
	e.hpBg.Size = Vector2.new(3, h); e.hpBg.Position = Vector2.new(bp.X - 5, top.Y)
	e.hp.Color = Color3.fromRGB(60, 220, 110):Lerp(Color3.fromRGB(230, 60, 60), 1 - r)
	e.hp.Size = Vector2.new(3, h * r); e.hp.Position = Vector2.new(bp.X - 5, top.Y + h * (1 - r))
end
if e.line and myRoot then
	e.line.Visible = F.Tracer; e.line.Color = col; e.line.Thickness = 1
	e.line.From = Vector2.new(Camera.ViewportSize.X / 2, Camera.ViewportSize.Y)
	e.line.To = Vector2.new(cx, bottom.Y)
end
if e.skel then
	for i, pair in ipairs(SKEL_PAIRS) do
		local line = e.skel[i]
		if line then
			local a, b = ch:FindFirstChild(pair[1]), ch:FindFirstChild(pair[2])
			local pa = a and project(a.Position)
			local pb = b and project(b.Position)
			if F.Skeleton and pa and pb then
				line.Visible = true; line.Color = col
				line.From = pa; line.To = pb
			else
				line.Visible = false
			end
		end
	end
end
if F.Chams then
	if not e.cham or e.cham.Parent ~= ch then
		if e.cham then e.cham:Destroy() end
		e.cham = ADD("Highlight")
		e.cham.Name = "VDCham"; e.cham.DepthMode = Enum.HighlightDepthMode.AlwaysOnTop
		e.cham.FillTransparency = 0.65; e.cham.OutlineTransparency = 0
		e.cham.Parent = ch
	end
	e.cham.FillColor = col; e.cham.OutlineColor = col; e.cham.Enabled = true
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
Players.PlayerRemoving:Connect(function(p) if espList[p] then destroyEntry(espList[p]) end end)
task.spawn(function() while not unloaded do task.wait(1); syncPlayers() end end)
RunService.RenderStepped:Connect(function()
for _, e in pairs(espList) do pcall(updateEntry, e) end
end)

--============================== 8. X-RAY КАРТЫ =================================
local mapDrawings = {}
local mapCache = { Generator = {}, Pallet = {}, Window = {}, Hook = {}, Gate = {} }
local function mapFolder() return Workspace:FindFirstChild("Map") end
local function mapAnchor(o)
return o:FindFirstChild("HitBox") or o:FindFirstChild("HumanoidRootPart")
or o:FindFirstChild("inviswall") or o:FindFirstChild("HookPoint")
or (o:IsA("BasePart") and o) or o:FindFirstChildWhichIsA("BasePart", true)
end
local function scanMap()
for k in pairs(mapCache) do mapCache[k] = {} end
local m = mapFolder(); if not m then return end
for _, v in ipairs(m:GetDescendants()) do
local n = lower(v.Name)
if n:find("generator") then table.insert(mapCache.Generator, v)
elseif n:find("pallet") then table.insert(mapCache.Pallet, v)
elseif n:find("window") then table.insert(mapCache.Window, v)
elseif n:find("hook") then table.insert(mapCache.Hook, v)
elseif n:find("gate") or n:find("exit") then table.insert(mapCache.Gate, v) end
end
end
local MAPCOL = {
Generator = Color3.fromRGB(255, 200, 60), Hook = Color3.fromRGB(255, 120, 120),
Pallet = Color3.fromRGB(200, 150, 90), Window = Color3.fromRGB(110, 190, 255),
Gate = Color3.fromRGB(140, 240, 140),
}
RunService.RenderStepped:Connect(function()
if not (F.ESP and F.ESPMap) then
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
if d then d.Center = true; d.Size = 12; d.Outline = true end
end
local color = MAPCOL[kind] or Color3.new(1, 1, 1)
d.Visible = true; d.Color = color; d.Text = kind:upper()
if kind == "Generator" then
local prog = obj:GetAttribute("RepairProgress")
if type(prog) == "number" then d.Text = ("GEN %d%%"):format(math.floor(prog)) end
end
d.Position = pos
if not obj:FindFirstChild("VDMapHl") then
local hl = ADD("Highlight")
hl.Name = "VDMapHl"; hl.DepthMode = Enum.HighlightDepthMode.AlwaysOnTop
hl.FillTransparency = 0.75; hl.Parent = obj
end
obj.VDMapHl.Enabled = true
obj.VDMapHl.FillColor = color; obj.VDMapHl.OutlineColor = color
end
elseif mapDrawings[obj] then
pcall(mapDrawings[obj].Remove, mapDrawings[obj]); mapDrawings[obj] = nil
end
end
end
end)

--============================== 9. МИРОВЫЕ ВИЗУАЛЫ ============================
do
local bright = ADD("ColorCorrectionEffect", { Name = "VDBright", Brightness = 0.25, Contrast = 0.05 })
local old = { fogEnd = Lighting.FogEnd, fogStart = Lighting.FogStart }
local base = refreshAll
refreshAll = function(keys)
if base then base(keys) end
for _, k in ipairs(keys) do
if k == "FullBright" then bright.Parent = F.FullBright and Lighting or nil
elseif k == "NoFog" then
Lighting.FogEnd = F.NoFog and 1e5 or old.fogEnd
Lighting.FogStart = F.NoFog and 1e5 or old.fogStart
elseif k == "Fov" then Camera.FieldOfView = F.Fov
elseif k == "Zoom" then
local hum = LocalPlayer.Character and LocalPlayer.Character:FindFirstChildOfClass("Humanoid")
if hum then hum.CameraOffset = Vector3.new(0, 0, -(F.Zoom / 100)) end
end
end
end
end

--============================== 10. AUTO PARRY / SKILL CHECK ==================
local parryRemote
task.spawn(function()
local rs = ReplicatedStorage:FindFirstChild("Remotes")
if rs then
for _, v in ipairs(rs:GetDescendants()) do
if (v:IsA("RemoteEvent") or v:IsA("RemoteFunction"))
and (lower(v.Name):find("parry") or lower(v.Name):find("dagger") or lower(v.Name):find("item")) then
parryRemote = v; break
end
end
end
end)
local function killerPlayer()
for _, p in ipairs(Players:GetPlayers()) do
if p ~= LocalPlayer and aliveModel(p) and isKiller(p) then return p end
end
return nil
end
local function doParry()
local kp = killerPlayer(); local root = kp and rootOf(kp); local myRoot = rootOf(LocalPlayer)
if root and myRoot and (root.Position - myRoot.Position).Magnitude > F.ParryRadius then return end
local ping = 0; pcall(function() ping = Players:GetNetworkPing() end)
local delay = F.ParryExtra + ((ping or 0) / 2)
if delay > 0 then task.wait(delay) end
if parryRemote then pcall(function() parryRemote:FireServer() end); return end
VirtualInputManager:SendKeyEvent(true, Enum.KeyCode.E, false, game)
task.wait(0.04)
VirtualInputManager:SendKeyEvent(false, Enum.KeyCode.E, false, game)
end
do
local lastPos, cd = {}, 0
RunService.Heartbeat:Connect(function()
if not F.AutoParry then return end
local kp = killerPlayer(); local root = kp and rootOf(kp); local myRoot = rootOf(LocalPlayer)
if not root or not myRoot then return end
if (root.Position - myRoot.Position).Magnitude > F.ParryRadius then return end
local now = os.clock()
if now < cd then return end
if F.ParryMode == "V1" then
cd = now + 0.55; task.spawn(doParry)
else
local last = lastPos[kp]; lastPos[kp] = root.Position
if last and (root.Position - last).Magnitude > 0.55 then
cd = now + 0.45; task.spawn(doParry)
end
end
end)
end
local function pressSpace()
VirtualInputManager:SendKeyEvent(true, Enum.KeyCode.Space, false, game)
task.wait(0.03)
VirtualInputManager:SendKeyEvent(false, Enum.KeyCode.Space, false, game)
end
do
local sg = LocalPlayer:WaitForChild("PlayerGui", 20)
local prompt = sg and sg:WaitForChild("SkillCheckPromptGui", 20)
local check = prompt and prompt:WaitForChild("Check", 20)
if check then
local busy = false
check.DescendantAdded:Connect(function(d)
if not (F.AutoSkillCheck and lower(d.Name):find("line") and not busy) then return end
busy = true
if F.ScMode == "Instant" then
pcall(function()
local goal, ln = check:FindFirstChild("Goal"), check:FindFirstChild("Line")
if goal and ln then ln.Rotation = goal.Rotation end
end)
task.wait(0.01)
else
task.wait(math.random(60, 130) / 1000)
end
pcall(pressSpace)
task.wait(F.AutoGenDelay); busy = false
end)
end
end

-- Auto Generator: повторное нажатие по серверному событию (если ремоут известен)
do
local ev = getRemote("SkillCheckEvent", "Generator")
if ev then
ev.OnClientEvent:Connect(function()
if not F.AutoSkillCheck then return end
task.wait(F.ScMode == "Instant" and 0.01 or math.random(60, 130) / 1000)
pcall(pressSpace)
end)
end
end

--============================== 11. COMBAT AUTOMATION =========================
do
local cd = 0
RunService.Heartbeat:Connect(function()
if not F.AutoAttack or os.clock() < cd then return end
if not isKiller(LocalPlayer) then return end
local myRoot = rootOf(LocalPlayer); if not myRoot then return end
local best, bd = nil, F.AttackRange
for _, p in ipairs(Players:GetPlayers()) do
if p ~= LocalPlayer and isSurvivor(p) then
local r = rootOf(p)
if r then
local d = (r.Position - myRoot.Position).Magnitude
if d < bd then best, bd = r, d end
end
end
end
if best then
Camera.CFrame = CFrame.lookAt(Camera.CFrame.Position, best.Position)
VirtualInputManager:SendMouseButtonEvent(0, 0, 0, true, game, 0)
VirtualInputManager:SendMouseButtonEvent(0, 0, 0, false, game, 0)
cd = os.clock() + F.AttackDelay
end
end)
local vaultTag = {}
RunService.Heartbeat:Connect(function()
if F.AutoVault then
local root = rootOf(LocalPlayer)
if root and not vaultTag[root] then
local rp = RaycastParams.new()
rp.FilterType = Enum.RaycastFilterType.Exclude
rp.FilterDescendantsInstances = { LocalPlayer.Character }
local res = Workspace:Raycast(root.Position, root.CFrame.LookVector * 8, rp)
local hit = res and res.Instance
if hit then
local n = lower(hit.Name) .. lower(hit.Parent and hit.Parent.Name or "")
if n:find("window") or n:find("pallet") then
vaultTag[root] = true
pcall(pressSpace)
task.delay(0.6, function() vaultTag[root] = nil end)
end
end
end
end
if F.AutoDrop and isKiller(LocalPlayer) then
local ch = LocalPlayer.Character
if ch and (ch:FindFirstChild("Carrying") or ch:GetAttribute("Carrying")) then
VirtualInputManager:SendKeyEvent(true, Enum.KeyCode.R, false, game)
task.wait(0.05)
VirtualInputManager:SendKeyEvent(false, Enum.KeyCode.R, false, game)
end
end
if F.AutoHeal then
local hum = LocalPlayer.Character and LocalPlayer.Character:FindFirstChildOfClass("Humanoid")
if hum and hum.Health < hum.MaxHealth * 0.99 then
local pg = LocalPlayer:FindFirstChild("PlayerGui")
if pg and pg:FindFirstChild("PromptGui") then pcall(pressSpace) end
end
end
end)
end

--============================== 12. ДВИЖЕНИЕ ==================================
local flyBody
function stopFly()
if flyBody then flyBody:Destroy(); flyBody = nil end
end
local function startFly()
local ch = LocalPlayer.Character; if not ch then return end
local root = ch:FindFirstChild("HumanoidRootPart"); if not root then return end
stopFly()
flyBody = ADD("BodyVelocity", { Name = "VDFly", MaxForce = Vector3.new(1e5, 1e5, 1e5) })
flyBody.Parent = root
end
RunService.Heartbeat:Connect(function()
if not flyBody or not flyBody.Parent then return end
local dir = Vector3.zero
if UserInputService:IsKeyDown(Enum.KeyCode.W) then dir += Camera.CFrame.LookVector end
if UserInputService:IsKeyDown(Enum.KeyCode.S) then dir -= Camera.CFrame.LookVector end
if UserInputService:IsKeyDown(Enum.KeyCode.D) then dir += Camera.CFrame.RightVector end
if UserInputService:IsKeyDown(Enum.KeyCode.A) then dir -= Camera.CFrame.RightVector end
if UserInputService:IsKeyDown(Enum.KeyCode.Space) then dir += Vector3.yAxis end
if UserInputService:IsKeyDown(Enum.KeyCode.LeftControl) then dir -= Vector3.yAxis end
flyBody.Velocity = dir.Magnitude > 0 and dir.Unit * F.FlySpeed or Vector3.zero
end)
do
local base = refreshAll
refreshAll = function(keys)
if base then base(keys) end
for _, k in ipairs(keys) do
if k == "Fly" then
if F.Fly then startFly() else stopFly() end
elseif k == "Speed" or k == "SpeedOn" or k == "Jump" or k == "JumpOn" then
local hum = LocalPlayer.Character and LocalPlayer.Character:FindFirstChildOfClass("Humanoid")
if hum then
hum.WalkSpeed = F.SpeedOn and F.Speed or 16
if F.JumpOn then hum.UseJumpPower = true; hum.JumpPower = F.Jump end
end
end
end
end
end
RunService.Stepped:Connect(function()
if not F.NoClip then return end
local ch = LocalPlayer.Character
if ch then
for _, p in ipairs(ch:GetDescendants()) do
if p:IsA("BasePart") and p.CanCollide then p.CanCollide = false end
end
end
end)
UserInputService.JumpRequest:Connect(function()
if F.InfJump then
local hum = LocalPlayer.Character and LocalPlayer.Character:FindFirstChildOfClass("Humanoid")
if hum then hum:ChangeState(Enum.HumanoidStateType.Jumping) end
end
end)

--============================== 13. ТЕЛЕПОРТЫ =================================
local function tweenTo(pos)
local root = rootOf(LocalPlayer); if not root then return end
TweenService:Create(root, TweenInfo.new(0.5, Enum.EasingStyle.Quad), {
CFrame = CFrame.new(pos + Vector3.new(0, 3, 0)),
}):Play()
end
local function nearest(list)
local myRoot = rootOf(LocalPlayer); if not myRoot then return end
local best, bd = nil, math.huge
for _, obj in ipairs(list) do
if obj.Parent then
local a = mapAnchor(obj)
if a then
local d = (a.Position - myRoot.Position).Magnitude
if d < bd then best, bd = a, d end
end
end
end
return best and best.Position
end
local function tpTo(kind)
if #mapCache.Generator == 0 then scanMap() end
local p = nearest(mapCache[kind])
if p then tweenTo(p) else notify("Объект не найден") end
end

--============================== 14. КОНФИГИ / UNLOAD ==========================
local function saveConfig()
ensureFolder()
local wf = g("writefile"); if not wf then return notify("Нет writefile") end
local d = {}; for k, v in pairs(F) do d[k] = v end
pcall(wf, FOLDER .. "/config.json", HttpService:JSONEncode(d))
notify("Сохранено")
end
local function loadConfig()
local rf, isf = g("readfile"), g("isfile")
if not rf or (isf and not isf(FOLDER .. "/config.json")) then return notify("Конфига нет") end
local ok, data = pcall(function() return HttpService:JSONDecode(rf(FOLDER .. "/config.json")) end)
if not ok then return notify("Битый конфиг") end
for k, v in pairs(data) do
if F[k] ~= nil then
F[k] = v
if UI.flags[k] then UI.flagsk end
end
end
notify("Загружено")
end
local function resetAll()
for k, paint in pairs(UI.flags) do
if F[k] ~= nil then F[k] = false; paint() end
end
for _, k in ipairs({ "Speed", "Jump", "Fly", "Fov", "Zoom" }) do F[k] = 0 end
F.Speed, F.Jump, F.Fly, F.Fov = 16, 50, 60, 70
notify("Флаги сброшены")
end

local function unload()
unloaded = true
for _, d in pairs(espList) do destroyEntry(d) end
for obj, d in pairs(mapDrawings) do pcall(d.Remove, d) end
for _, p in ipairs(Players:GetPlayers()) do
local ch = p.Character
if ch and ch:FindFirstChild("VDCham") then ch.VDCham:Destroy() end
end
stopFly()
local b = Lighting:FindFirstChild("VDBright"); if b then b:Destroy() end
splash:Destroy(); gui:Destroy()
rawset(_G, "__VD_HUB_KILL", nil)
notify("Хаб выгружен")
log("unloaded")
end
rawset(_G, "__VD_HUB_KILL", unload)
_G.__VD_HUB_FLAGS = F

tpGenBtn.MouseButton1Click:Connect(function() tpTo("Generator") end)
tpHookBtn.MouseButton1Click:Connect(function() tpTo("Hook") end)
tpGateBtn.MouseButton1Click:Connect(function() tpTo("Gate") end)
unloadBtn.MouseButton1Click:Connect(unload)
saveBtn.MouseButton1Click:Connect(saveConfig)
loadBtn.MouseButton1Click:Connect(loadConfig)
resetBtn.MouseButton1Click:Connect(resetAll)
copyBtn.MouseButton1Click:Connect(function()
local url = "https://raw.githubusercontent.com/yaroslavsn2011-cmyk/vd/main/vd.lua"
local cmd = ('loadstring(game:HttpGet("%s"))()'):format(url)
local sc = g("setclipboard")
if sc then sc(cmd); notify("Скопировано") else notify("Нет clipboard") end
end)

--============================== 15. WATERMARK =================================
local wm = new("TextLabel", {
Size = UDim2.new(0, 300, 0, 20), Position = UDim2.new(0, 12, 0, 12), BackgroundTransparency = 1,
Font = Enum.Font.GothamBold, TextSize = 12, TextColor3 = COL.accent2,
TextXAlignment = Enum.TextXAlignment.Left, TextStrokeTransparency = 0.6, Parent = gui,
Text = "VD HUB " .. HUB_VER,
})
local fpsTick, lastDt = 0, 1 / 60
RunService.Heartbeat:Connect(function(dt)
lastDt = dt
fpsTick += dt
wm.Visible = F.Watermark
if fpsTick < 0.5 then return end
fpsTick = 0
local n = 0; for _ in pairs(espList) do n += 1 end
wm.Text = ("VD HUB %s | players: %d | fps: %d"):format(HUB_VER, n, math.floor(1 / math.max(lastDt, 1e-3)))
end)

--============================== 16. СТАРТ =====================================
local function onChar(ch)
local hum = ch:WaitForChild("Humanoid", 10)
if hum then
hum.WalkSpeed = F.SpeedOn and F.Speed or 16
if F.JumpOn then hum.UseJumpPower = true; hum.JumpPower = F.Jump end
end
if F.Fly then task.wait(0.5); if F.Fly then startFly() end end
end
if LocalPlayer.Character then task.spawn(onChar, LocalPlayer.Character) end
LocalPlayer.CharacterAdded:Connect(onChar)

attachBtn.MouseButton1Click:Connect(function()
splash:Destroy(); gui.Enabled = true; toggleMenu(true)
notify("Подключено. RightShift — меню.", 4)
log("attached", HUB_VER)
end)
closeBtn.MouseButton1Click:Connect(function()
splash:Destroy()
notify("Панель скрыта. RightShift — открыть.", 4)
end)

notify("VD Hub " .. HUB_VER .. " загружен", 4)
log("loaded", HUB_VER)
