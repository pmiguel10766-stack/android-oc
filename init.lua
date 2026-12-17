-- /android/init.lua
-- Bootloader e loop principal do Android OC.
local ROOT = "/android"

local component = require("component")
local computer = require("computer")
local event = require("event")
local unicode = require("unicode")
local fs = require("filesystem")

local api = {
  component = component,
  computer = computer,
  event = event,
  unicode = unicode,
  fs = fs,
  ROOT = ROOT,
}

local function load(rel)
  local f, err = loadfile(ROOT .. "/" .. rel .. ".lua")
  if not f then error("falha ao carregar " .. rel .. ": " .. tostring(err), 0) end
  return f()
end

local function logCrash(msg)
  pcall(function()
    local line = "[" .. tostring(computer.uptime()) .. "] " .. tostring(msg) .. "\n"
    if io and io.open then
      local h = io.open(ROOT .. "/crash.log", "a")
      if h then
        h:write(line)
        h:close()
      end
    elseif fs.open then
      local h = fs.open(ROOT .. "/crash.log", "a")
      if h then
        fs.write(h, line)
        fs.close(h)
      end
    end
  end)
end

local function crashScreen(msg)
  if not (component.isAvailable("gpu")) then
    print("Android OC: " .. tostring(msg))
    event.pull("touch")
    return
  end
  local gpu = component.gpu
  pcall(gpu.setActiveBuffer, 0)
  local md = tonumber(gpu.maxDepth and gpu.maxDepth()) or tonumber(gpu.getDepth and gpu.getDepth()) or 1
  pcall(gpu.setDepth, math.min(8, md))
  local W, H = 80, 25
  if gpu.getResolution then
    local gw, gh = gpu.getResolution()
    W, H = tonumber(gw) or 80, tonumber(gh) or 25
  end
  gpu.setBackground(0x2B0F0F)
  gpu.fill(1, 1, W, H, " ")
  gpu.setForeground(0xFFB4AB)
  gpu.set(3, 2, "O Android OC encontrou um erro e foi interrompido.")
  gpu.set(3, 3, "O detalhe foi salvo em " .. ROOT .. "/crash.log")
  local row = 5
  for line in (tostring(msg) .. "\n"):gmatch("(.-)\n") do
    if row >= H - 3 then break end
    gpu.set(3, row, unicode.sub(line, 1, math.max(1, W - 6)))
    row = row + 1
  end
  gpu.setForeground(0xFFFFFF)
  gpu.set(3, H - 1, "Toque na tela ou pressione uma tecla para reiniciar a interface.")
  while true do
    local name = event.pull()
    if name == "touch" or name == "key_down" then break end
  end
end

local function boot()
  api.theme = load("lib/theme")
  api.util = load("lib/util")
  api.ui = load("lib/ui")
  api.ui.init(component.gpu, api.theme)
  api.wm = load("lib/wm")
  api.wm.init(api)
  api.editor = load("lib/editor")
  api.editor.init(api)

  api.wm.register(load("apps/config")(api))
  api.wm.register(load("apps/files")(api))
  api.wm.register(load("apps/notes")(api))
  api.wm.register(load("apps/terminal")(api))
  api.wm.register(load("apps/calc")(api))
  api.wm.register(load("apps/monitor")(api))

  api.wm.start()
end

local function mainLoop()
  local lastGc = computer.uptime()
  while true do
    local ev = {event.pull(1)}
    api.wm.event(ev)
    api.wm.tick()
    api.wm.render()
    if computer.uptime() - lastGc > 30 then
      collectgarbage("collect")
      lastGc = computer.uptime()
    end
  end
end

local okBoot, bootErr = pcall(boot)
if not okBoot then
  logCrash(bootErr)
  crashScreen(bootErr)
  return
end

while true do
  local ok, err = xpcall(mainLoop, debug.traceback)
  if ok then return end
  logCrash(err)
  crashScreen(err)
  api.wm.recover()
end
