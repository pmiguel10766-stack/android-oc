-- /android/lib/wm.lua
-- Gerenciador de atividades, barra de status, navegação e Configurações Rápidas.
local wm = {}
local api, ui, theme, util, computer, component, unicode

wm.apps = {}
wm.order = {}
wm.stack = {}
wm.screen = "lock"
wm.qs = false
wm.search = ""
wm.settings = {beep = true, modem = false}
wm.lastTick = 0

local DOCK = {"terminal", "files", "notes", "config"}
local MODEM_PORT = 1371

function wm.init(a)
  api = a
  ui, theme, util = a.ui, a.theme, a.util
  computer, component, unicode = a.computer, a.component, a.unicode
end

function wm.register(app)
  wm.apps[app.id] = app
  wm.order[#wm.order + 1] = app.id
end

function wm.start()
  wm.screen = "lock"
end

function wm.recover()
  wm.stack = {}
  wm.screen = "home"
  wm.qs = false
  wm.search = ""
  ui.reset()
end

local function indexOf(t, v)
  for i, x in ipairs(t) do
    if x == v then return i end
  end
  return nil
end

function wm.top()
  return wm.stack[#wm.stack]
end

function wm.clock()
  local ok, s = pcall(os.date, "%H:%M", os.time())
  if ok and type(s) == "string" then return s end
  local u = math.floor(computer.uptime())
  return string.format("%02d:%02d", math.floor(u / 3600) % 24, math.floor(u / 60) % 60)
end

local function dateStr()
  local ok, s = pcall(os.date, "%d/%m/%Y", os.time())
  return ok and s or ""
end

local function ramRatio()
  local t = computer.totalMemory()
  if t <= 0 then return 0 end
  return (t - computer.freeMemory()) / t
end

local function pwrRatio()
  local m = computer.maxEnergy()
  if m <= 0 then return 0 end
  return computer.energy() / m
end

function wm.netLabel()
  if component.isAvailable("internet") then return "Internet" end
  if component.isAvailable("modem") then
    return wm.settings.modem and "Modem ON" or "Modem off"
  end
  return "Sem rede"
end

local function toggleModem()
  if not component.isAvailable("modem") then return end
  wm.settings.modem = not wm.settings.modem
  local m = component.modem
  pcall(function()
    if wm.settings.modem then m.open(MODEM_PORT) else m.close(MODEM_PORT) end
  end)
end

function wm.toggleQS()
  wm.qs = not wm.qs
end

function wm.open(id)
  local app = wm.apps[id]
  if not app then return end
  local i = indexOf(wm.stack, id)
  if i then table.remove(wm.stack, i) end
  wm.stack[#wm.stack + 1] = id
  if app.onOpen then pcall(app.onOpen) end
  wm.screen = "app"
  wm.qs = false
end

function wm.switch(id)
  local i = indexOf(wm.stack, id)
  if i then table.remove(wm.stack, i) end
  wm.stack[#wm.stack + 1] = id
  wm.screen = "app"
  wm.qs = false
end

function wm.close(id)
  local i = indexOf(wm.stack, id)
  if not i then return end
  local app = wm.apps[id]
  if app and app.onClose then pcall(app.onClose) end
  table.remove(wm.stack, i)
end

function wm.home()
  wm.screen = "home"
  wm.qs = false
end

-- Voltar: primeiro deixa o app tratar (ex.: sair do editor); senão fecha o app.
function wm.back()
  wm.qs = false
  if wm.screen == "app" then
    local id = wm.top()
    local app = id and wm.apps[id]
    if app and app.onBack and app.onBack() then return end
    if id then wm.close(id) end
  end
  wm.screen = "home"
end

local function filtered()
  local q = string.lower(wm.search)
  local out = {}
  for _, id in ipairs(wm.order) do
    local app = wm.apps[id]
    if q == "" or string.find(string.lower(app.title), q, 1, true) then
      out[#out + 1] = id
    end
  end
  return out
end

function wm.tick()
  local now = computer.uptime()
  if now - wm.lastTick >= 1 then
    wm.lastTick = now
    for _, app in pairs(wm.apps) do
      if app.tick then pcall(app.tick) end
    end
  end
end

function wm.touch(x, y, button)
  if wm.screen == "lock" then
    wm.screen = "home"
    return
  end
  if wm.settings.beep then pcall(computer.beep, 1500, 0.02) end
  local hit = ui.hit(x, y)
  if hit then
    hit.fn()
    return
  end
  if wm.qs then
    wm.qs = false
    return
  end
  if wm.screen == "app" then
    local app = wm.apps[wm.top() or ""]
    if app and app.touch then app.touch(x, y) end
  end
end

function wm.drag(x, y)
  if wm.screen == "app" then
    local app = wm.apps[wm.top() or ""]
    if app and app.drag then app.drag(x, y) end
  end
end

function wm.key(char, code)
  if wm.screen == "lock" then
    wm.screen = "home"
    return
  end
  if code == 1 then
    if wm.qs then
      wm.qs = false
    elseif wm.screen == "app" then
      wm.back()
    else
      wm.home()
    end
    return
  end
  if wm.screen == "home" then
    if code == 14 then
      local n = unicode.len(wm.search)
      wm.search = unicode.sub(wm.search, 1, n - 1)
    elseif code == 28 or char == 13 then
      local l = filtered()
      if l[1] then
        wm.search = ""
        wm.open(l[1])
      end
    elseif char and char >= 32 then
      wm.search = wm.search .. unicode.char(char)
    end
  elseif wm.screen == "app" then
    local app = wm.apps[wm.top() or ""]
    if app and app.key then app.key(char, code) end
  end
end

function wm.event(ev)
  local n = ev[1]
  if n == "touch" then
    wm.touch(ev[3], ev[4], ev[5])
  elseif n == "drag" then
    wm.drag(ev[3], ev[4])
  elseif n == "key_down" then
    wm.key(ev[3], ev[4])
  elseif n == "screen_resized" then
    ui.reset()
  end
end

-- Desenho ------------------------------------------------------------------

function wm.drawStatus()
  local W = ui.W
  local st, tx, dim = theme.get("status"), theme.get("text"), theme.get("textDim")
  ui.fill(1, 1, W, 1, st)
  ui.text(3, 1, wm.clock(), tx, st)
  local right = string.format("%s   RAM %d%%   PWR %d%%", wm.netLabel(),
    math.floor(ramRatio() * 100), math.floor(pwrRatio() * 100))
  ui.text(W - unicode.len(right) - 1, 1, right, dim, st)
  ui.button(1, 1, W, 1, function() wm.toggleQS() end)
end

function wm.drawNav()
  local W, H = ui.W, ui.H
  local st, tx = theme.get("status"), theme.get("text")
  ui.fill(1, H, W, 1, st)
  ui.text(3, H, "< Voltar", tx, st)
  ui.button(1, H, 12, 1, function() wm.back() end)
  local hx = math.floor(W / 2) - 4
  ui.text(hx, H, "[ Início ]", tx, st)
  ui.button(hx - 2, H, 12, 1, function() wm.home() end)
  ui.text(W - 13, H, "[ Recentes ]", tx, st)
  ui.button(W - 14, H, 14, 1, function()
    wm.screen = "recents"
    wm.qs = false
  end)
end

function wm.drawLock()
  local W, H = ui.W, ui.H
  local bg, acc = theme.get("bg"), theme.accent()
  local fg, dim, surf = theme.get("text"), theme.get("textDim"), theme.get("surface")
  ui.fill(1, 1, W, H, bg)
  ui.textCenter(1, 3, W, "Android OC", dim, bg)
  local rows = ui.bigText(wm.clock())
  local bx = math.floor((W - unicode.len(rows[1])) / 2) + 1
  for i, r in ipairs(rows) do ui.text(bx, 7 + i, r, acc, bg) end
  ui.textCenter(1, 14, W, dateStr(), fg, bg)
  local pct = math.floor(pwrRatio() * 100)
  ui.textCenter(1, 17, W, "Energia " .. pct .. "%", dim, bg)
  ui.bar(math.floor((W - 40) / 2) + 1, 18, 40, pwrRatio(), acc, surf)
  local hy = H - 7
  local hw = math.min(46, W - 4)
  local hx = math.floor((W - hw) / 2) + 1
  ui.card(hx, hy, hw, 3, acc, bg)
  ui.textCenter(hx, hy + 1, hw, "Toque ou pressione uma tecla para desbloquear", theme.get("onAccent"), acc)
end

local function dockDraw()
  local W, H = ui.W, ui.H
  local y = H - 6
  local n = #DOCK
  local iw, gap = 14, 4
  local total = n * iw + (n - 1) * gap
  local x0 = math.floor((W - total) / 2) + 1
  ui.card(x0 - 3, y - 1, total + 6, 6, theme.get("surface"), theme.get("bg"))
  for i, id in ipairs(DOCK) do
    local app = wm.apps[id]
    if app then
      local x = x0 + (i - 1) * (iw + gap)
      ui.card(x, y, iw, 4, app.color, theme.get("surface"))
      ui.textCenter(x, y + 1, iw, app.glyph, theme.get("onAccent"), app.color)
      ui.button(x, y, iw, 4, function() wm.open(id) end)
    end
  end
end

function wm.drawHome()
  local W, H = ui.W, ui.H
  local bg, sh = theme.get("bg"), theme.get("surfaceHi")
  local tx, dim = theme.get("text"), theme.get("textDim")
  ui.fill(1, 2, W, H - 2, bg)

  local sw = math.min(60, W - 16)
  local sx = math.floor((W - sw) / 2) + 1
  ui.card(sx, 3, sw, 3, sh, bg)
  local q = wm.search
  ui.text(sx + 3, 4, q == "" and "Pesquisar apps" or (q .. "_"), q == "" and dim or tx, sh)

  local list = filtered()
  local CW, CH, COLW, ROWH = 14, 5, 18, 8
  local cols = math.max(1, math.floor(W / COLW))
  local x0 = math.floor((W - cols * COLW) / 2) + 2
  for i, id in ipairs(list) do
    local r, c = math.floor((i - 1) / cols), (i - 1) % cols
    local x = x0 + c * COLW
    local y = 7 + r * ROWH
    if y + CH + 1 <= H - 8 then
      local app = wm.apps[id]
      ui.card(x, y, CW, CH, app.color, bg)
      ui.textCenter(x, y + 2, CW, app.glyph, theme.get("onAccent"), app.color)
      ui.textCenter(x - 2, y + CH, CW + 4, util.clip(app.title, CW + 4), tx, bg)
      ui.button(x, y, CW, CH, function() wm.open(id) end)
    end
  end
  dockDraw()
end

function wm.drawRecents()
  local W, H = ui.W, ui.H
  local bg, surf, tx = theme.get("bg"), theme.get("surface"), theme.get("text")
  ui.fill(1, 2, W, H - 2, bg)
  if #wm.stack == 0 then
    ui.textCenter(1, math.floor(H / 2), W, "Nenhum app aberto", tx, bg)
    return
  end
  local cw, ch = 34, 14
  local cols = math.max(1, math.floor(W / (cw + 3)))
  local x0 = math.floor((W - cols * (cw + 3) + 3) / 2) + 1
  for i = 1, #wm.stack do
    local id = wm.stack[i]
    local app = wm.apps[id]
    local r, c = math.floor((i - 1) / cols), (i - 1) % cols
    local x = x0 + c * (cw + 3)
    local y = 3 + r * (ch + 2)
    if app and y + ch <= H - 1 then
      ui.card(x, y, cw, ch, surf, bg)
      ui.card(x, y, cw, 3, app.color, surf)
      ui.text(x + 3, y + 1, util.clip(app.title, cw - 9), theme.get("onAccent"), app.color)
      ui.textCenter(x, y + 6, cw, "Toque para abrir", theme.get("textDim"), surf)
      ui.button(x, y, cw, ch, function() wm.switch(id) end)
      ui.button(x + cw - 5, y + 1, 4, 1, function() wm.close(id) end)
      ui.text(x + cw - 5, y + 1, " x ", theme.get("onAccent"), app.color)
    end
  end
end

function wm.drawApp()
  local W, H = ui.W, ui.H
  ui.fill(1, 2, W, H - 2, theme.get("bg"))
  local id = wm.top()
  local app = id and wm.apps[id]
  if not app then
    wm.home()
    return
  end
  local ok, err = pcall(app.draw, 1, 2, W, H - 2)
  if not ok then
    ui.text(3, 3, "Erro no app: " .. tostring(err), 0xFFB4AB, theme.get("bg"))
  end
end

function wm.drawQS()
  local W = ui.W
  local px, py, pw = W - 45, 2, 44
  local surf, surfHi = theme.get("surface"), theme.get("surfaceHi")
  local tx, acc = theme.get("text"), theme.accent()
  ui.card(px, py, pw, 15, surf, theme.get("bg"))
  ui.text(px + 3, py + 1, "Configurações rápidas", tx, surf)
  local items = {
    {label = "Tema", value = theme.state.mode == "dark" and "Escuro" or "Claro",
      fn = function() theme.toggleMode() end},
    {label = "Cor de destaque", value = theme.accentName(),
      fn = function() theme.nextAccent() end},
    {label = "Modem / rede",
      value = component.isAvailable("modem") and (wm.settings.modem and "Ligado" or "Desligado") or "Indisponível",
      fn = toggleModem},
    {label = "Som ao tocar", value = wm.settings.beep and "Ligado" or "Desligado",
      fn = function() wm.settings.beep = not wm.settings.beep end},
    {label = "Contraste alto", value = theme.state.highContrast and "Ligado" or "Desligado",
      fn = function() theme.state.highContrast = not theme.state.highContrast end},
  }
  for i, it in ipairs(items) do
    local ry = py + 2 + (i - 1) * 2
    ui.fill(px + 2, ry, pw - 4, 1, surfHi)
    ui.text(px + 4, ry, it.label, tx, surfHi)
    ui.text(px + pw - 4 - unicode.len(it.value), ry, it.value, acc, surfHi)
    ui.button(px + 2, ry, pw - 4, 1, function() it.fn() end)
  end
end

function wm.render()
  ui.beginFrame()
  if wm.screen == "lock" then
    wm.drawLock()
  else
    if wm.screen == "home" then
      wm.drawHome()
    elseif wm.screen == "recents" then
      wm.drawRecents()
    else
      wm.drawApp()
    end
    wm.drawStatus()
    wm.drawNav()
    if wm.qs then wm.drawQS() end
  end
  ui.endFrame()
end

return wm
