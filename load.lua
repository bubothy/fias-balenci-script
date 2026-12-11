-- Balenci loader for Fight In A School
-- Fetches main.lua with a cache buster and runs it in pcall.

local BASE = "https://raw.githubusercontent.com/bubothy/fias-balenci-script/main/main.lua"

local stamp = tostring(os.time())
local salt = tostring(math.random(100000, 999999))
local cacheBust = "?t=" .. stamp .. "&r=" .. salt

local ok, err = pcall(function()
    local source = game:HttpGet(BASE .. cacheBust, true)
    if type(source) ~= "string" or #source < 200 then
        error("download failed or empty body", 0)
    end
    local chunk, compileError = loadstring(source, "Balenci")
    if not chunk then
        error("compile failed: " .. tostring(compileError), 0)
    end
    chunk()
end)

if not ok then
    warn("[Balenci] loader failed: " .. tostring(err))
end
