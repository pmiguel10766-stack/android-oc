-- /home/install.lua
-- Instala o Android OC em /android via GitHub (files.txt) ou pasta local.
-- Uso online: lua /home/install.lua
-- Uso local:  lua /home/install.lua /home/android
local fs = require("filesystem")
local component = require("component")
local computer = require("computer")

local BASE_URL = "https://raw.githubusercontent.com/pmiguel10766-stack/android-oc/refs/heads/main/"
local DST = "/android"
local FALLBACK_FILES = {
  "init.lua",
  "lib/theme.lua", "lib/util.lua", "lib/ui.lua", "lib/editor.lua", "lib/wm.lua",
  "apps/config.lua", "apps/files.lua", "apps/notes.lua",
  "apps/terminal.lua", "apps/calc.lua", "apps/monitor.lua",
}

local function trim(s)
  return (s:gsub("^%s+", ""):gsub("%s+$", ""))
end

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
  if dir and dir ~= "" and not fs.isDirectory(dir) then
    fs.makeDirectory(dir)
  end
  local h, err = fs.open(p, "w")
  if not h then return false, err end
  fs.write(h, s)
  fs.close(h)
  return true
end

local function download(url)
  -- 1. Tenta usar a biblioteca padrão do OpenOS se existir
  local hasLib, internet = pcall(require, "internet")
  if hasLib and internet and internet.request then
    local ok, result = pcall(function()
      local handle = internet.request(url)
      local parts = {}
      for chunk in handle do
        if chunk then parts[#parts + 1] = chunk end
      end
      return table.concat(parts)
    end)
    if ok and result and result ~= "" then
      return result
    end
    return nil, tostring(result or "resposta vazia")
  end

  -- 2. Fallback: usa o componente bruto component.internet diretamente
  if not component.isAvailable("internet") then
    return nil, "Internet Card não disponível"
  end
  local inet = component.internet
  local req, err = inet.request(url)
  if not req then
    return nil, tostring(err or "falha ao abrir requisição")
  end

  local start = computer.uptime()
  while req.finishConnect do
    local done, cerr = req.finishConnect()
    if done then break end
    if cerr then
      pcall(req.close)
      return nil, tostring(cerr)
    end
    if computer.uptime() - start > 15 then
      pcall(req.close)
      return nil, "timeout de conexão"
    end
    os.sleep(0.05)
  end

  local parts = {}
  while true do
    local chunk, rerr = req.read(4096)
    if chunk then
      parts[#parts + 1] = chunk
    elseif rerr then
      pcall(req.close)
      return nil, tostring(rerr)
    else
      break
    end
  end
  pcall(req.close)

  local body = table.concat(parts)
  if body == "" then
    return nil, "resposta vazia"
  end
  return body
end

local function parseFilesList(raw)
  local list = {}
  for line in raw:gmatch("[^\r\n]+") do
    local item = trim(line)
    if item ~= "" and item:sub(1, 1) ~= "#" then
      list[#list + 1] = item
    end
  end
  return list
end

print("== Instalador do Android OC ==")

-- 1. Hardware (com proteção contra nil)
if not component.isAvailable("gpu") then
  print("ERRO: nenhuma GPU encontrada.")
  return
end
local gpu = component.gpu
local md = tonumber(gpu.maxDepth and gpu.maxDepth()) or tonumber(gpu.getDepth and gpu.getDepth()) or 1
local mw, mh = 0, 0
if gpu.maxResolution then
  local w, h = gpu.maxResolution()
  mw = tonumber(w) or 0
  mh = tonumber(h) or 0
end
print(string.format("GPU: profundidade máx %d bits, resolução máx %dx%d", md, mw, mh))
if md < 8 then
  print("AVISO: GPU abaixo do Tier 3. O sistema funcionará com paleta reduzida e sem double-buffering.")
end

-- 2. Modo de instalação
local SRC = arg and arg[1] or nil
local online = false
if not SRC then
  if component.isAvailable("internet") then
    online = true
    print("Modo: Online (GitHub)")
  else
    SRC = "/home/android"
    print("AVISO: Internet Card não encontrado. Usando modo local: " .. SRC)
  end
else
  print("Modo: Local (" .. SRC .. ")")
end

-- 3. Lista de arquivos
local FILES
if online then
  print("Buscando files.txt...")
  local raw, err = download(BASE_URL .. "files.txt")
  if not raw then
    print("ERRO ao baixar files.txt: " .. tostring(err))
    return
  end
  FILES = parseFilesList(raw)
  if #FILES == 0 then
    print("ERRO: files.txt está vazio.")
    return
  end
else
  FILES = FALLBACK_FILES
  local missing = {}
  for _, f in ipairs(FILES) do
    if not fs.exists(SRC .. "/" .. f) then missing[#missing + 1] = f end
  end
  if #missing > 0 then
    print("ERRO: arquivos ausentes em " .. SRC .. ":")
    for _, f in ipairs(missing) do print("  - " .. f) end
    return
  end
end

-- 4. Confirmação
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

-- 5. Backup
local backup = nil
if fs.exists(DST) then
  backup = DST .. "_backup_" .. math.floor(computer.uptime())
  local ok, err = fs.rename(DST, backup)
  if not ok then
    print("ERRO ao criar backup: " .. tostring(err))
    return
  end
  print("Backup criado em " .. backup)
end

local function rollback()
  print("Revertendo instalação parcial...")
  pcall(fs.remove, DST)
  if backup and fs.exists(backup) then
    pcall(fs.rename, backup, DST)
    print("Backup restaurado em " .. DST)
  end
  print("Concluído. Verifique a conexão/origem e tente novamente.")
end

-- 6. Download/Cópia com verificação
local copied = {}
for _, f in ipairs(FILES) do
  local data, err
  if online then
    io.write("  Baixando " .. f .. "... ")
    data, err = download(BASE_URL .. f)
  else
    io.write("  Copiando " .. f .. "... ")
    data, err = readFile(SRC .. "/" .. f)
  end

  if not data then
    print("FALHOU")
    print("ERRO em " .. f .. ": " .. tostring(err))
    rollback()
    return
  end

  local ok, werr = writeFile(DST .. "/" .. f, data)
  if not ok then
    print("FALHOU")
    print("ERRO ao gravar " .. f .. ": " .. tostring(werr))
    rollback()
    return
  end

  local check = readFile(DST .. "/" .. f)
  if check ~= data then
    print("FALHOU")
    print("ERRO: verificação falhou em " .. f)
    rollback()
    return
  end

  copied[#copied + 1] = f
  print("OK")
end

fs.makeDirectory(DST .. "/notes")

-- 7. Autorun (não sobrescreve um existente)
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
