-- /android/lib/util.lua
-- Helpers de texto e sistema de arquivos.
local fs = require("filesystem")
local unicode = require("unicode")
local util = {}

function util.clip(s, n)
  if n <= 0 then return "" end
  if unicode.len(s) <= n then return s end
  return unicode.sub(s, 1, n)
end

function util.join(a, b)
  if a == "/" then return "/" .. b end
  return a .. "/" .. b
end

function util.normalize(p)
  local parts = {}
  for seg in p:gmatch("[^/]+") do
    if seg == ".." then
      parts[#parts] = nil
    elseif seg ~= "." then
      parts[#parts + 1] = seg
    end
  end
  return "/" .. table.concat(parts, "/")
end

function util.readAll(p)
  local h, err = fs.open(p, "r")
  if not h then return nil, err end
  local parts = {}
  while true do
    local d = fs.read(h, 4096)
    if not d then break end
    parts[#parts + 1] = d
  end
  fs.close(h)
  return table.concat(parts)
end

function util.writeAll(p, s)
  local dir = p:match("^(.*)/[^/]*$")
  if dir and dir ~= "" and not fs.isDirectory(dir) then
    fs.makeDirectory(dir)
  end
  local h, err = fs.open(p, "w")
  if not h then return false, err end
  fs.write(h, s)
  fs.close(h)
  return true
end

local function names(p)
  local out = {}
  local ok, it = pcall(fs.list, p)
  if not ok or not it then return out end
  if type(it) == "table" then
    for _, n in pairs(it) do out[#out + 1] = n end
  else
    for n in it do out[#out + 1] = n end
  end
  table.sort(out)
  return out
end

-- Retorna lista de {name, dir}, pastas primeiro.
function util.entries(p)
  local res = {}
  for _, raw in ipairs(names(p)) do
    local name = raw:gsub("/$", "")
    local full = util.join(p, name)
    res[#res + 1] = {name = name, dir = fs.isDirectory(full) and true or false}
  end
  table.sort(res, function(a, b)
    if a.dir ~= b.dir then return a.dir end
    return a.name:lower() < b.name:lower()
  end)
  return res
end

function util.splitLines(s)
  local t = {}
  for line in (s .. "\n"):gmatch("(.-)\n") do t[#t + 1] = line end
  return t
end

return util
