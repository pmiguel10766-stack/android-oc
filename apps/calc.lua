-- /android/apps/calc.lua
return function(api)
  local ui, theme, util, unicode = api.ui, api.theme, api.util, api.unicode
  local app = {id = "calc", title = "Calculadora", glyph = "=", color = 0xD0BCFF}

  local disp, acc, op, fresh = "0", nil, nil, true

  local GRID = {
    {"C", "DEL", "%", "/"},
    {"7", "8", "9", "*"},
    {"4", "5", "6", "-"},
    {"1", "2", "3", "+"},
    {"0", ".", "", "="},
  }

  local KEYS = {
    [43] = "+", [45] = "-", [42] = "*", [47] = "/", [37] = "%",
    [46] = ".", [44] = ".", [61] = "=", [99] = "C", [67] = "C",
  }

  local function calc(a, o, b)
    if o == "+" then return a + b
    elseif o == "-" then return a - b
    elseif o == "*" then return a * b
    elseif o == "/" then
      if b == 0 then return nil end
      return a / b
    end
    return b
  end

  local function fmt(n)
    if n == math.floor(n) and math.abs(n) < 1e15 then
      return string.format("%d", n)
    end
    return string.format("%.10g", n)
  end

  local function press(k)
    if k == "C" then
      disp, acc, op, fresh = "0", nil, nil, true
    elseif k == "DEL" then
      if not fresh then
        if #disp > 1 then disp = disp:sub(1, -2) else disp = "0" end
      end
    elseif k == "%" then
      local v = tonumber(disp)
      if v then disp = fmt(v / 100) end
      fresh = true
    elseif k == "+" or k == "-" or k == "*" or k == "/" then
      if op and not fresh then
        local r = calc(acc, op, tonumber(disp))
        if not r then
          disp, acc, op, fresh = "Erro", nil, nil, true
          return
        end
        acc = r
        disp = fmt(r)
      elseif not op then
        acc = tonumber(disp)
      end
      op, fresh = k, true
    elseif k == "=" then
      if op then
        local r = calc(acc, op, tonumber(disp))
        disp = r and fmt(r) or "Erro"
        acc, op, fresh = nil, nil, true
      end
    else
      if fresh then
        disp = (k == ".") and "0." or k
        fresh = false
      elseif k == "." then
        if not disp:find("%.") then disp = disp .. "." end
      elseif disp == "0" then
        disp = k
      else
        disp = disp .. k
      end
    end
  end

  function app.key(char, code)
    if code == 1 then return false end
    if code == 28 then
      press("=")
    elseif code == 14 then
      press("DEL")
    elseif char >= 48 and char <= 57 then
      press(string.char(char))
    elseif KEYS[char] then
      press(KEYS[char])
    end
    return true
  end

  function app.draw(x, y, w, h)
    local bg, fg = theme.get("bg"), theme.get("text")
    local surf, acc = theme.get("surface"), theme.accent()
    local surfHi = theme.get("surfaceHi")
    ui.fill(x, y, w, h, bg)

    ui.card(x + 2, y + 1, w - 4, 3, surf, bg)
    local shown = util.clip(disp, w - 8)
    ui.text(x + w - 4 - unicode.len(shown), y + 2, shown, fg, surf)

    local cw = math.min(18, math.floor((w - 6) / 4))
    local gx = x + math.floor((w - (cw * 4 + 3)) / 2)
    for r, row in ipairs(GRID) do
      for c, label in ipairs(row) do
        if label ~= "" then
          local bx = gx + (c - 1) * (cw + 1)
          local by = y + 5 + (r - 1) * 4
          if by + 2 <= y + h - 1 then
            local isOp = label:match("^[%+%-%*/=]$") ~= nil
            local bgc = isOp and acc or surfHi
            local fgc = isOp and theme.get("onAccent") or fg
            ui.buttonBox(bx, by, cw, 3, bgc, fgc, label, function() press(label) end)
          end
        end
      end
    end
  end

  return app
end
