-- /home/install.lua
-- Instala o Android OC em /android com verificação, backup e confirmação.
-- Uso: lua /home/install.lua [pasta_origem]
local fs = require("filesystem")
local component = require("component")
local computer = require("computer")

local SRC = (arg and arg[1]) or "/home/android"
local DST = "/android"
local FILES = {
  "init.lua",
  "lib/theme.lua", "lib/util.lua", "lib/ui.lua", "lib/editor.lua", "lib/wm.lua",
  "apps/config.lua", "apps/files.lua", "apps/notes.lua",
  "apps/terminal.lua", "apps/calc.lua", "apps/monitor.lua",
}

local function readFile(p)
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

local function writeFile(p, s)
  local dir = p:match("^(.*)/[^/]*$")
  if dir and dir ~= "" and not fs.isDirectory(dir) then fs.makeDirectory(dir) end
  local h, err = fs.open(p, "w")
  if not h then return false, err end
  fs.write(h, s)
  fs.close(h)
  return true
end

print("== Instalador do Android OC ==")

-- 1. Hardware
if not component.isAvailable("gpu") then
  print("ERRO: nenhuma GPU encontrada.")
  return
end
local gpu = component.gpu
local md = gpu.maxDepth()
local mw, mh = gpu.maxResolution()
print(string.format("GPU: profundidade máx %d bits, resolução máx %dx%d", md, mw, mh))
if md < 8 then
  print("AVISO: GPU abaixo do Tier 3. O sistema funcionará com paleta reduzida e sem double-buffering.")
end

-- 2. Origem
local missing = {}
for _, f in ipairs(FILES) do
  if not fs.exists(SRC .. "/" .. f) then missing[#missing + 1] = f end
end
if #missing > 0 then
  print("ERRO: arquivos ausentes em " .. SRC .. ":")
  for _, f in ipairs(missing) do print("  - " .. f) end
  return
end

-- 3. Confirmação
print("Destino: " .. DST)
print("Arquivos: " .. #FILES)
if fs.exists(DST) then
  print("Uma instalação existente será movida para um backup.")
end
io.write("Continuar? (s/N): ")
local resp = io.read()
if not resp or resp:lower() ~= "s" then
  print("Cancelado. Nada foi alterado.")
  return
end

-- 4. Backup
if fs.exists(DST) then
  local backup = DST .. "_backup_" .. math.floor(computer.uptime())
  local ok, err = fs.rename(DST, backup)
  if not ok then
    print("ERRO ao criar backup: " .. tostring(err))
    return
  end
  print("Backup criado em " .. backup)
end

-- 5. Cópia com verificação
local copied = {}
local function rollback()
  print("Revertendo instalação parcial...")
  pcall(fs.remove, DST)
  print("Concluído. Verifique a origem e tente novamente.")
end

for _, f in ipairs(FILES) do
  local data, err = readFile(SRC .. "/" .. f)
  if not data then
    print("ERRO ao ler " .. f .. ": " .. tostring(err))
    rollback()
    return
  end
  local ok, werr = writeFile(DST .. "/" .. f, data)
  if not ok then
    print("ERRO ao gravar " .. f .. ": " .. tostring(werr))
    rollback()
    return
  end
  local check = readFile(DST .. "/" .. f)
  if check ~= data then
    print("ERRO: verificação falhou em " .. f)
    rollback()
    return
  end
  copied[#copied + 1] = f
  print("  OK " .. f)
end

fs.makeDirectory(DST .. "/notes")

-- 6. Autorun (não sobrescreve um existente)
local AUTORUN = "/autorun.lua"
if fs.exists(AUTORUN) then
  print("Aviso: " .. AUTORUN .. " já existe e não foi alterado.")
  print("Para iniciar automaticamente, adicione a linha: dofile(\"/android/init.lua\")")
else
  io.write("Criar " .. AUTORUN .. " para iniciar o Android no boot? (s/N): ")
  local a = io.read()
  if a and a:lower() == "s" then
    writeFile(AUTORUN, 'dofile("/android/init.lua")\n')
    print("Autorun criado.")
  else
    print("Autorun não criado. Para testar: lua /android/init.lua")
  end
end

print("Instalação concluída: " .. #copied .. " arquivos.")
