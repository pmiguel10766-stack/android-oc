-- /android/apps/config.lua
return function(api)
  local ui, theme, computer, component = api.ui, api.theme, api.computer, api.component
  local app = {id = "config", title = "Configurações", glyph = "CFG", color = 0x8AB4F8}

  local function specs()
    local s = {}
    local ok, mw, mh = pcall(function() return component.gpu.maxResolution() end)
    if not ok then mw, mh = 0, 0 end
    local fsCount = 0
    for _ in component.list("filesystem") do fsCount = fsCount + 1 end
    s[#s + 1] = "Lua: " .. _VERSION
    s[#s + 1] = string.format("Memória: %d KB livres de %d KB",
      math.floor(computer.freeMemory() / 1024), math.floor(computer.totalMemory() / 1024))
    s[#s + 1] = string.format("Energia: %d de %d",
      math.floor(computer.energy()), math.floor(computer.maxEnergy()))
    s[#s + 1] = string.format("GPU: Tier %d  |  Cor: %d bits  |  Máximo: %dx%d",
      ui.tier, ui.depth, mw, mh)
    s[#s + 1] = string.format("Tela: %dx%d", ui.W, ui.H)
    s[#s + 1] = "Armazenamento: " .. fsCount .. " dispositivo(s)"
    s[#s + 1] = string.format("Tempo ligado: %d s", math.floor(computer.uptime()))
    s[#s + 1] = "Internet: " .. (component.isAvailable("internet") and "sim" or "não")
      .. "   Modem: " .. (component.isAvailable("modem") and "sim" or "não")
    return s
  end

  function app.draw(x, y, w, h)
    local bg, fg, dim = theme.get("bg"), theme.get("text"), theme.get("textDim")
    local surf, acc = theme.get("surface"), theme.accent()
    ui.fill(x, y, w, h, bg)
    ui.text(x + 2, y + 1, "Material You", fg, bg)
    ui.text(x + 2, y + 2, "APARÊNCIA", dim, bg)

    local bw = math.min(40, w - 20)
    ui.buttonBox(x + 2, y + 4, bw, 3, surf, fg,
      "Tema: " .. (theme.state.mode == "dark" and "Escuro" or "Claro"),
      function() theme.toggleMode() end)

    ui.buttonBox(x + 2, y + 8, bw, 3, surf, fg,
      "Cor de destaque: " .. theme.accentName(),
      function() theme.nextAccent() end)
    ui.fill(x + 3 + bw, y + 9, 6, 1, acc)

    ui.buttonBox(x + 2, y + 12, bw, 3, surf, fg,
      "Contraste alto: " .. (theme.state.highContrast and "ligado" or "desligado"),
      function() theme.state.highContrast = not theme.state.highContrast end)

    ui.text(x + 2, y + 16, "SISTEMA", dim, bg)
    local lines = specs()
    for i, l in ipairs(lines) do
      ui.text(x + 2, y + 16 + i, l, fg, bg)
    end
  end

  return app
end
