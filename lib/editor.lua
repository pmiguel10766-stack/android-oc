-- /android/lib/editor.lua
-- Editor de texto reutilizável (arquivos e notas).
-- Atalhos: Ctrl+S salva, Esc volta, setas navegam, Enter quebra linha.
local editor = {}
local ui, theme, util, unicode

local ed = {path = "", lines = {""}, row = 1, col = 1, left = 1, top = 1, msg = ""}

function editor.init(api)
  ui, theme, util, unicode = api.ui, api.theme, api.util, api.unicode
end

function editor.open(path)
  ed.path = path
  ed.lines = util.splitLines(util.readAll(path) or "")
  ed.row, ed.col, ed.left, ed.top, ed.msg = 1, 1, 1, 1, ""
end

function editor.save()
  local ok, err = util.writeAll(ed.path, table.concat(ed.lines, "\n"))
  ed.msg = ok and "Salvo" or ("Erro: " .. tostring(err))
  return ok
end

function editor.key(char, code)
  local L = ed.lines
  local line = L[ed.row]
  if code == 28 or char == 13 then
    L[ed.row] = unicode.sub(line, 1, ed.col - 1)
    table.insert(L, ed.row + 1, unicode.sub(line, ed.col))
    ed.row, ed.col = ed.row + 1, 1
  elseif code == 14 then
    if ed.col > 1 then
      L[ed.row] = unicode.sub(line, 1, ed.col - 2) .. unicode.sub(line, ed.col)
      ed.col = ed.col - 1
    elseif ed.row > 1 then
      local prev = L[ed.row - 1]
      ed.col = unicode.len(prev) + 1
      L[ed.row - 1] = prev .. line
      table.remove(L, ed.row)
      ed.row = ed.row - 1
    end
  elseif code == 211 then
    if ed.col <= unicode.len(line) then
      L[ed.row] = unicode.sub(line, 1, ed.col - 1) .. unicode.sub(line, ed.col + 1)
    elseif L[ed.row + 1] then
      L[ed.row] = line .. L[ed.row + 1]
      table.remove(L, ed.row + 1)
    end
  elseif code == 200 then
    ed.row = math.max(1, ed.row - 1)
  elseif code == 208 then
    ed.row = math.min(#L, ed.row + 1)
  elseif code == 203 then
    if ed.col > 1 then
      ed.col = ed.col - 1
    elseif ed.row > 1 then
      ed.row = ed.row - 1
      ed.col = unicode.len(L[ed.row]) + 1
    end
  elseif code == 205 then
    if ed.col <= unicode.len(line) then
      ed.col = ed.col + 1
    elseif L[ed.row + 1] then
      ed.row = ed.row + 1
      ed.col = 1
    end
  elseif code == 199 then
    ed.col = 1
  elseif code == 207 then
    ed.col = unicode.len(line) + 1
  elseif char == 19 then
    editor.save()
  elseif char and char >= 32 then
    local c = unicode.char(char)
    L[ed.row] = unicode.sub(line, 1, ed.col - 1) .. c .. unicode.sub(line, ed.col)
    ed.col = ed.col + 1
  end
  local len = unicode.len(L[ed.row])
  if ed.col > len + 1 then ed.col = len + 1 end
  if ed.col < 1 then ed.col = 1 end
end

-- bx, by: canto superior esquerdo do editor (cabeçalho).
function editor.touch(x, y, bx, by)
  if y <= by then return end
  local r = ed.top + (y - by - 1)
  if r < 1 then r = 1 end
  if r > #ed.lines then r = #ed.lines end
  ed.row = r
  local c = ed.left + (x - bx - 1)
  if c < 1 then c = 1 end
  local len = unicode.len(ed.lines[r])
  if c > len + 1 then c = len + 1 end
  ed.col = c
end

function editor.draw(x, y, w, h, onClose)
  local bg, fg = theme.get("bg"), theme.get("text")
  local surf, dim, acc = theme.get("surfaceHi"), theme.get("textDim"), theme.accent()
  ui.fill(x, y, w, h, bg)
  ui.fill(x, y, w, 1, surf)
  ui.text(x + 1, y, util.clip(ed.path, w - 28), fg, surf)
  local bx = x + w - 24
  ui.buttonBox(bx, y, 10, 1, acc, theme.get("onAccent"), " Salvar ", function() editor.save() end)
  ui.buttonBox(bx + 11, y, 10, 1, theme.get("outline"), fg, " Fechar ", function()
    if onClose then onClose() end
  end)

  local bodyH, bodyW = h - 2, w - 2
  if bodyH < 1 or bodyW < 1 then return end
  if ed.row < ed.top then ed.top = ed.row end
  if ed.row >= ed.top + bodyH then ed.top = ed.row - bodyH + 1 end
  if ed.col < ed.left then ed.left = ed.col end
  if ed.col > ed.left + bodyW - 1 then ed.left = ed.col - bodyW + 1 end

  for i = 0, bodyH - 1 do
    local idx = ed.top + i
    local ly = y + 1 + i
    ui.fill(x, ly, w, 1, bg)
    local line = ed.lines[idx]
    if line then
      ui.text(x + 1, ly, unicode.sub(line, ed.left, ed.left + bodyW - 1), fg, bg)
      if idx == ed.row then
        local cx = ed.col - ed.left + 1
        if cx >= 1 and cx <= bodyW then
          local ch = unicode.sub(line, ed.col, ed.col)
          if ch == "" then ch = " " end
          ui.text(x + cx, ly, ch, bg, acc)
        end
      end
    end
  end

  ui.fill(x, y + h - 1, w, 1, surf)
  ui.text(x + 1, y + h - 1, string.format("Ln %d, Col %d   Ctrl+S salva   Esc volta   %s", ed.row, ed.col, ed.msg), dim, surf)
end

return editor
