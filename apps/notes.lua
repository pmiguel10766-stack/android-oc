-- /android/apps/notes.lua
return function(api)
  local ui, theme, util, editor, fs = api.ui, api.theme, api.util, api.editor, api.fs
  local app = {id = "notes", title = "Notas", glyph = "NOT", color = 0xFFD27A}
  local DIR = api.ROOT .. "/notes"
  local items = {}
  local scroll = 0
  local view = "list"
  local rect = {x = 1, y = 2, w = 80, h = 23}

  local function refresh()
    if not fs.isDirectory(DIR) then fs.makeDirectory(DIR) end
    items = {}
    for _, e in ipairs(util.entries(DIR)) do
      if not e.dir and e.name:match("%.txt$") then items[#items + 1] = e.name end
    end
  end

  local function newNote()
    local n = 1
    while fs.exists(util.join(DIR, "nota_" .. n .. ".txt")) do n = n + 1 end
    local p = util.join(DIR, "nota_" .. n .. ".txt")
    util.writeAll(p, "")
    editor.open(p)
    view = "edit"
  end

  app.onOpen = function()
    if view == "list" then refresh() end
  end

  app.onBack = function()
    if view == "edit" then
      view = "list"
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
    if view == "edit" then editor.touch(x, y, rect.x, rect.y) end
  end

  function app.draw(x, y, w, h)
    rect = {x = x, y = y, w = w, h = h}
    if view == "edit" then
      editor.draw(x, y, w, h, function()
        view = "list"
        refresh()
      end)
      return
    end

    local bg, fg = theme.get("bg"), theme.get("text")
    local surf, dim, acc = theme.get("surfaceHi"), theme.get("textDim"), theme.accent()
    ui.fill(x, y, w, h, bg)
    ui.fill(x, y, w, 1, surf)
    ui.text(x + 2, y, "Notas", fg, surf)
    ui.buttonBox(x + w - 15, y, 13, 1, acc, theme.get("onAccent"), " + Nova ", newNote)

    if #items == 0 then
      ui.textCenter(x, y + 4, w, "Nenhuma nota. Toque em + Nova.", dim, bg)
      return
    end

    local rows = h - 3
    for i = 1, rows do
      local idx = scroll + i
      local name = items[idx]
      if not name then break end
      local ry = y + 1 + i
      ui.fill(x + 1, ry, w - 2, 1, surf)
      ui.text(x + 3, ry, util.clip(name, w - 6), fg, surf)
      ui.button(x + 1, ry, w - 2, 1, function()
        editor.open(util.join(DIR, name))
        view = "edit"
      end)
    end
  end

  return app
end
