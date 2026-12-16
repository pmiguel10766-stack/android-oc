-- /android/apps/monitor.lua
return function(api)
  local ui, theme, computer = api.ui, api.theme, api.computer
  local app = {id = "monitor", title = "Monitor", glyph = "~", color = 0x78D9EC}

  local N = 90
  local ram, pwr = {}, {}

  local function push(t, v)
    t[#t + 1] = v
    if #t > N then table.remove(t, 1) end
  end

  local function sample()
    local tot = computer.totalMemory()
    push(ram, tot > 0 and (tot - computer.freeMemory()) / tot or 0)
    local mx = computer.maxEnergy()
    push(pwr, mx > 0 and computer.energy() / mx or 0)
  end

  app.tick = sample
  sample()

  local function chart(x, y, w, h, data, col, track)
    ui.fill(x, y, w, h, track)
    local n = #data
    local cols = math.min(w, n)
    local start = n - cols + 1
    for i = 0, cols - 1 do
      local v = data[start + i] or 0
      local hgt = math.floor(v * h + 0.5)
      if hgt > 0 then
        ui.fill(x + w - cols + i, y + h - hgt, 1, hgt, col)
      end
    end
  end

  function app.draw(x, y, w, h)
    local bg, fg = theme.get("bg"), theme.get("text")
    local surfHi, acc = theme.get("surfaceHi"), theme.accent()
    local green = 0x81C995
    ui.fill(x, y, w, h, bg)

    local rv = ram[#ram] or 0
    local pv = pwr[#pwr] or 0
    ui.text(x + 2, y + 1, string.format("RAM      %3d%%", math.floor(rv * 100)), fg, bg)
    ui.text(x + 2, y + 2, string.format("Energia  %3d%%", math.floor(pv * 100)), fg, bg)
    ui.text(x + 24, y + 1, string.format("Tempo ligado: %d s", math.floor(computer.uptime())), theme.get("textDim"), bg)

    local ch = math.max(2, math.floor((h - 9) / 2))
    local cw = math.max(4, w - 4)
    ui.text(x + 2, y + 4, "RAM", acc, bg)
    chart(x + 2, y + 5, cw, ch, ram, acc, surfHi)
    ui.text(x + 2, y + 6 + ch, "Energia", green, bg)
    chart(x + 2, y + 7 + ch, cw, ch, pwr, green, surfHi)
  end

  return app
end
