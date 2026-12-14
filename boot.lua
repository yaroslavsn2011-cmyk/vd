-- Универсальный загрузчик: нормализует ответ HttpGet при любом поведении executor'а local URL = "https://raw.githubusercontent.com/yaroslavsn2011-cmyk/vd/main/vd.lua"
-- 1. executor вообще умеет loadstring?
if not loadstring then
warn("[VD] нет loadstring — нужен Delta/Xeno/Wave/Solara")
return
end

-- 2. HttpGet с несколькими стратегиями
local function try(name, fn)
local ok, res = pcall(fn)
if not ok then
warn(("[VD] %s ошибка: %s"):format(name, tostring(res)))
return nil
end
-- нормализация: строка / Instance / таблица
if type(res) == "string" then return res end
if type(res) == "userdata" or type(res) == "Instance" then
pcall(function()
if res.Text then res = res.Text end
if res.Value then res = res.Value end
res = res:GetChildren and res or res
end)
if type(res) == "string" then return res end
return tostring(res)
end
if type(res) == "table" then
for _, k in ipairs({ "Body", "body", "Text", "text", "Content", "content" }) do
if type(res[k]) == "string" then return res[k] end
end
return tostring(res)
end
return tostring(res)
end

local body = try("HttpGet(url)", function() return game:HttpGet(URL) end)
or try("HttpGet(url, true)", function() return game:HttpGet(URL, true) end)
or try("request", function()
local r = request or http_request or syn_request
if not r then error("нет функции request") end
local res = r({ Url = URL, Method = "GET" })
return res.Body
end)

if not body then
warn("[VD] не удалось получить файл ни одним способом")
return
end

-- 3. ответ нормальный?
if #body < 64 then
warn(("[VD] слишком короткий ответ (%d байт): %s"):format(#body, body:sub(1, 120)))
return
end
if body:sub(1, 1) == "<" then
warn("[VD] пришёл HTML, а не Lua. Нужна Raw-ссылка, репо должно быть Public")
return
end

-- 4. компиляция и запуск
local chunk, err = loadstring(body, "vd.lua")
if not chunk then
warn("[VD] синтаксис: " .. tostring(err))
return
end
print(("[VD] загружено %d байт, запускаю"):format(#body))
local ok2, err2 = pcall(chunk)
if not ok2 then
warn("[VD] при выполнении: " .. tostring(err2))
end
