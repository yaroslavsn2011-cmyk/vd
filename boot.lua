if not loadstring then
warn("[VD] executor не поддерживает loadstring — возьми Delta/Xeno/Wave/Solara")
return
end

local ok, body = pcall(function()
return game:HttpGet(URL, true)
end)
if not ok then
warn("[VD] HttpGet упал: " .. tostring(body))
return
end
if type(body) ~= "string" or #body < 32 then
warn(("[VD] получено %d байт — проверь, что репо Public и путь верный"):format(#body or 0))
return
end
if body:find("404: Not Found") or body:find("") then
warn("[VD] по ссылке не Lua-файл, а страница GitHub. Нужна Raw-ссылка")
return
end

local chunk, err = loadstring(body, "vd.lua")
if not chunk then
warn("[VD] синтаксическая ошибка: " .. tostring(err))
return
end

local ok2, err2 = pcall(chunk)
if not ok2 then
warn("[VD] ошибка выполнения: " .. tostring(err2))
end
