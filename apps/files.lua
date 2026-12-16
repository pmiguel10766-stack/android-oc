-- /android/apps/files.lua
return function(api)
  local ui, theme, util, editor, fs = api.ui, api.theme, api.util, api.editor, api.fs
  local app = {id = "files", title = "Arquivos", glyph = "ARQ", color = 0x81C995}

  local path = "/"
  local items = {}
  local scroll = 0
  local sel = nil
  local view = "dir"
  local confirmDel = false
  local rect = {x = 1, y = 2, w = 80, h = 23}

  local function refresh()
    items = {}
    if path ~= "/" then items[1] = {name = "..", dir = true} end
    for _, e in ipairs(util.entries(path)) do items[#items + 1] = e end
    sel = nil
    confirmDel = false
  end

  local function navigate(p)
    path = util.normalize(p)
    scroll = 0
    refresh()
  end

  local function openFile(e)
    editor.open(util.join(path, e.name))
    view = "edit"
  end

  local function activate(idx)
    local e = items[idx]
    if not e then return end
    if e.dir then
      navigate(util.join(path, e.name))
    else
      sel = idx
      confirmDel = false
    end
  end

  local function deleteSel()
    local e = items[sel or 0]
    if not e or e.dir then return end
    if not confirmDel then
      confirmDel = true
      return
    end
    fs.remove(util.join(path, e.name))
    refresh()
  end

  app.onOpen = function()
    if view == "dir" then refresh() end
  end

  app.onBack = function()
    if view == "edit" then
      view = "dir"
      refresh()
      return true
    end
    return false
  end

  function app.key(char, code)
    if code == 1 then return false end
    if view == "edit" then
      editor.key(char, code)
      return true
    end
    if code == 208 then
      scroll = math.min(math.max(0, #items - 1), scroll + 1)
    elseif code == 200 then
      scroll = math.max(0, scroll - 1)
    end
    return true
  end

  function app.touch(x, y)
    if view == "edit" then
      editor.touch(x, y, rect.x, rect.y)
    end
  end

  function app.draw(x, y, w, h)
    rect = {x = x, y = y, w = w, h = h}
    if view == "edit" then
      editor.draw(x, y, w, h, function()
        view = "dir"
        refresh()
      end)
      return
    end

    local bg, fg = theme.get("bg"), theme.get("text")
    local surf, dim, acc = theme.get("surfaceHi"), theme.get("textDim"), theme.accent()
    ui.fill(x, y, w, h, bg)
    ui.fill(x, y, w, 1, surf)
    ui.text(x + 2, y, util.clip(path, w - 4), fg, surf)

    local listTop = y + 2
    local rows = h - 4
    for i = 1, rows do
      local idx = scroll + i
      local e = items[idx]
      if not e then break end
      local ry = listTop + i - 1
      local rowBg = (sel == idx) and surf or bg
      ui.fill(x + 1, ry, w - 2, 1, rowBg)
      local label = (e.dir and "> " or "  ") .. e.name
      ui.text(x + 3, ry, util.clip(label, w - 6), e.dir and acc or fg, rowBg)
      ui.button(x + 1, ry, w - 2, 1, function() activate(idx) end)
    end

    local fy = y + h - 1
    ui.fill(x, fy, w, 1, surf)
    local e = items[sel or 0]
    if e and not e.dir then
      ui.buttonBox(x + 2, fy, 12, 1, acc, theme.get("onAccent"), " Editar ", function()
        openFile(e)
      end)
      ui.buttonBox(x + 16, fy, 16, 1, confirmDel and 0xB3261E or theme.get("outline"), fg,
        confirmDel and " Confirmar? " or " Apagar ", deleteSel)
    end
    ui.text(x + w - 14, fy, string.format("%d itens", #items), dim, surf)
  end

  return app
end
