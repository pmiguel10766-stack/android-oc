-- /android/lib/ui.lua
-- Framework de UI: double-buffering, cards arredondados, barras e hitbox.
local unicode = require("unicode")
local ui = {}

local gpu, theme, buf
local hits = {}

ui.W, ui.H, ui.tier, ui.depth, ui.buffered = 80, 25, 1, 1, false

local FONT = {
  ["0"] = {"███", "█ █", "█ █", "█ █", "███"},
  ["1"] = {" █ ", "██ ", " █ ", " █ ", "███"},
  ["2"] = {"███", "  █", "███", "█  ", "███"},
  ["3"] = {"███", "  █", "███", "  █", "███"},
  ["4"] = {"█ █", "█ █", "███", "  █", "  █"},
  ["5"] = {"███", "█  ", "███", "  █", "███"},
  ["6"] = {"███", "█  ", "███", "█ █", "███"},
  ["7"] = {"███", "  █", "  █", "  █", "  █"},
  ["8"] = {"███", "█ █", "███", "█ █", "███"},
  ["9"] = {"███", "█ █", "███", "  █", "███"},
  [":"] = {" ", "█", " ", "█", " "},
}

function ui.init(g, th)
  gpu = g
  theme = th
  ui.reset()
end

function ui.reset()
  if ui.buffered and buf then pcall(gpu.freeBuffer, buf) end
  buf, ui.buffered = nil, false
  local mw, mh = 80, 25
  if gpu.maxResolution then
    local w, h = gpu.maxResolution()
    mw, mh = tonumber(w) or 80, tonumber(h) or 25
  end
  pcall(gpu.setResolution, mw, mh)
  local gw, gh = 80, 25
  if gpu.getResolution then
    gw, gh = gpu.getResolution()
  end
  ui.W, ui.H = tonumber(gw) or mw, tonumber(gh) or mh
  local md = tonumber(gpu.maxDepth and gpu.maxDepth()) or tonumber(gpu.getDepth and gpu.getDepth()) or 1
  if md >= 8 then
    pcall(gpu.setDepth, 8)
    ui.tier = 3
  elseif md >= 4 then
    pcall(gpu.setDepth, 4)
    ui.tier = 2
  else
    pcall(gpu.setDepth, 1)
    ui.tier = 1
  end
  ui.depth = tonumber(gpu.getDepth and gpu.getDepth()) or md
  if ui.tier >= 3 then
    local ok, idx = pcall(gpu.allocateBuffer, ui.W, ui.H)
    if ok and idx then
      buf = idx
      ui.buffered = true
    end
  end
end

function ui.beginFrame()
  hits = {}
  if ui.buffered then gpu.setActiveBuffer(buf) end
end

function ui.endFrame()
  if ui.buffered then
    gpu.setActiveBuffer(0)
    gpu.bitblt(0, 1, 1, ui.W, ui.H, buf, 1, 1)
  end
end

function ui.button(x, y, w, h, fn)
  hits[#hits + 1] = {x = x, y = y, w = w, h = h, fn = fn}
end

function ui.hit(x, y)
  for i = #hits, 1, -1 do
    local r = hits[i]
    if x >= r.x and x < r.x + r.w and y >= r.y and y < r.y + r.h then
      return r
    end
  end
  return nil
end

function ui.fill(x, y, w, h, c, ch)
  if w <= 0 or h <= 0 then return end
  if x < 1 then w = w + x - 1; x = 1 end
  if y < 1 then h = h + y - 1; y = 1 end
  if x + w - 1 > ui.W then w = ui.W - x + 1 end
  if y + h - 1 > ui.H then h = ui.H - y + 1 end
  if w <= 0 or h <= 0 then return end
  gpu.setBackground(c)
  gpu.fill(x, y, w, h, ch or " ")
end

function ui.text(x, y, s, fg, bg)
  if s == nil or s == "" or y < 1 or y > ui.H then return end
  if x < 1 then
    s = unicode.sub(s, 2 - x)
    x = 1
  end
  if x > ui.W then return end
  local maxw = ui.W - x + 1
  if unicode.len(s) > maxw then s = unicode.sub(s, 1, maxw) end
  if s == "" then return end
  if bg then gpu.setBackground(bg) end
  if fg then gpu.setForeground(fg) end
  gpu.set(x, y, s)
end

function ui.textCenter(x, y, w, s, fg, bg)
  local l = unicode.len(s)
  local cx = x + math.floor((w - l) / 2)
  if l > w then
    s = unicode.sub(s, 1, w)
    cx = x
  end
  ui.text(cx, y, s, fg, bg)
end

-- Card com cantos arredondados (meio-blocos nos cantos).
function ui.card(x, y, w, h, c, parent)
  parent = parent or theme.get("bg")
  if w < 4 or h < 3 then
    ui.fill(x, y, w, h, c)
    return
  end
  ui.fill(x + 1, y, w - 2, 1, c)
  ui.fill(x, y + 1, w, h - 2, c)
  ui.fill(x + 1, y + h - 1, w - 2, 1, c)
  gpu.setBackground(parent)
  gpu.setForeground(c)
  gpu.set(x, y, "▗")
  gpu.set(x + w - 1, y, "▖")
  gpu.set(x, y + h - 1, "▝")
  gpu.set(x + w - 1, y + h - 1, "▘")
end

function ui.buttonBox(x, y, w, h, bg, fg, label, fn)
  ui.fill(x, y, w, h, bg)
  ui.textCenter(x, y + math.floor((h - 1) / 2), w, label, fg, bg)
  if fn then ui.button(x, y, w, h, fn) end
end

function ui.bar(x, y, w, ratio, fg, bg)
  if ratio < 0 then ratio = 0 elseif ratio > 1 then ratio = 1 end
  local n = math.floor(w * ratio + 0.5)
  ui.fill(x, y, w, 1, bg)
  if n > 0 then ui.fill(x, y, n, 1, fg) end
end

function ui.bigText(s)
  local rows = {"", "", "", "", ""}
  for i = 1, unicode.len(s) do
    local g = FONT[unicode.sub(s, i, i)] or {"   ", "   ", "   ", "   ", "   "}
    for r = 1, 5 do rows[r] = rows[r] .. g[r] .. " " end
  end
  return rows
end

return ui
