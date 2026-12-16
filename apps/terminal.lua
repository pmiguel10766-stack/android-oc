-- /android/apps/terminal.lua
return function(api)
  local ui, theme, util = api.ui, api.theme, api.util
  local fs, computer, unicode = api.fs, api.computer, api.unicode
  local app = {id = "terminal", title = "Terminal", glyph = ">_", color = 0xFFB68C}

  local out = {"Terminal do Android OC. Digite 'help'."}
  local input = ""
  local cwd = "/"
  local hist, hidx = {}, 0

  local function say(s)
    out[#out + 1] = tostring(s)
    while #out > 300 do table.remove(out, 1) end
  end

  local function abs(p)
    if not p or p == "" then return cwd end
    if p:sub(1, 1) == "/" then return util.normalize(p) end
    return util.normalize(util.join(cwd, p))
  end

  local cmds = {}

  cmds.help = function()
    say("ls [dir]   cd <dir>   pwd   cat <arquivo>   echo <texto>")
    say("mem   energia   uptime   lua <código>   clear")
  end

  cmds.pwd = function() say(cwd) end

  cmds.ls = function(a)
    local p = abs(a)
    if not fs.isDirectory(p) then
      say("ls: diretório inexistente")
      return
    end
    for _, e in ipairs(util.entries(p)) do
      say((e.dir and "[D] " or "    ") .. e.name)
    end
  end

  cmds.cd = function(a)
    local p = abs(a or "/")
    if fs.isDirectory(p) then
      cwd = p
    else
      say("cd: não é um diretório")
    end
  end

  cmds.cat = function(a)
    if not a then
      say("uso: cat <arquivo>")
      return
    end
    local s, err = util.readAll(abs(a))
    if not s then
      say("cat: " .. tostring(err))
      return
    end
    for _, l in ipairs(util.splitLines(s)) do say(l) end
  end

  cmds.echo = function(a) say(a or "") end

  cmds.clear = function() out = {} end

  cmds.mem = function()
    say(string.format("RAM: %d KB livres de %d KB",
      math.floor(computer.freeMemory() / 1024), math.floor(computer.totalMemory() / 1024)))
  end

  cmds.energia = function()
    say(string.format("Energia: %d de %d", math.floor(computer.energy()), math.floor(computer.maxEnergy())))
  end

  cmds.uptime = function()
    say(string.format("Ligado há %d s", math.floor(computer.uptime())))
  end

  cmds.lua = function(code)
    if not code then
      say("uso: lua <código>")
      return
    end
    local env = setmetatable({
      print = function(...)
        local t = {}
        for i = 1, select("#", ...) do t[#t + 1] = tostring((select(i, ...))) end
        say(table.concat(t, "\t"))
      end,
    }, {__index = _G})
    local f, err = load(code, "=lua", "t", env)
    if not f then
      say("erro: " .. tostring(err))
      return
    end
    local ok, res = pcall(f)
    if not ok then
      say("erro: " .. tostring(res))
    elseif res ~= nil then
      say(tostring(res))
    end
  end

  local function run(line)
    say("$ " .. line)
    local cmd, rest = line:match("^%s*(%S+)%s*(.-)%s*$")
    if not cmd then return end
    local f = cmds[cmd]
    if not f then
      say(cmd .. ": comando não encontrado")
      return
    end
    local ok, err = pcall(f, rest ~= "" and rest or nil)
    if not ok then say("erro: " .. tostring(err)) end
  end

  function app.key(char, code)
    if code == 1 then return false end
    if code == 28 or char == 13 then
      if input ~= "" then
        hist[#hist + 1] = input
        hidx = #hist + 1
        run(input)
      end
      input = ""
    elseif code == 14 then
      input = unicode.sub(input, 1, unicode.len(input) - 1)
    elseif code == 200 then
      if hidx > 1 then
        hidx = hidx - 1
        input = hist[hidx] or ""
      end
    elseif code == 208 then
      if hidx < #hist then
        hidx = hidx + 1
        input = hist[hidx]
      else
        hidx = #hist + 1
        input = ""
      end
    elseif char and char >= 32 then
      input = input .. unicode.char(char)
    end
    return true
  end

  function app.draw(x, y, w, h)
    local bg, fg = theme.get("bg"), theme.get("text")
    local surf, acc = theme.get("surfaceHi"), theme.accent()
    ui.fill(x, y, w, h, bg)
    ui.fill(x, y, w, 1, surf)
    ui.text(x + 2, y, util.clip("Terminal  " .. cwd, w - 4), fg, surf)

    local areaH = h - 3
    local start = math.max(1, #out - areaH + 1)
    local row = y + 1
    for i = start, #out do
      ui.text(x + 2, row, util.clip(out[i], w - 4), fg, bg)
      row = row + 1
    end

    ui.fill(x, y + h - 1, w, 1, surf)
    ui.text(x + 2, y + h - 1, util.clip("$ " .. input .. "_", w - 4), acc, surf)
  end

  return app
end
