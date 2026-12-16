-- /android/lib/theme.lua
-- Paleta Material You adaptada para cores 0xRRGGBB (GPU Tier 3, 24 bits).
local theme = {}

theme.modes = {
  dark = {
    bg = 0x0F1115, surface = 0x1C2026, surfaceHi = 0x2A3038,
    text = 0xE2E6EC, textDim = 0x8D96A3, status = 0x080A0D,
    outline = 0x3A424D, onAccent = 0x0F1115,
  },
  light = {
    bg = 0xF3F5F8, surface = 0xFFFFFF, surfaceHi = 0xE3E8EF,
    text = 0x1B2026, textDim = 0x5C6673, status = 0xDDE2E9,
    outline = 0xC9D0D9, onAccent = 0xFFFFFF,
  },
}

theme.accents = {
  {name = "Azul", color = 0x8AB4F8},
  {name = "Verde", color = 0x81C995},
  {name = "Roxo", color = 0xD0BCFF},
  {name = "Laranja", color = 0xFFB68C},
  {name = "Rosa", color = 0xF2B8C6},
  {name = "Ciano", color = 0x7FD8E6},
}

theme.state = {mode = "dark", accent = 1, highContrast = false}

function theme.get(k)
  if k == "text" and theme.state.highContrast then
    return theme.state.mode == "dark" and 0xFFFFFF or 0x000000
  end
  return theme.modes[theme.state.mode][k]
end

function theme.accent()
  return theme.accents[theme.state.accent].color
end

function theme.accentName()
  return theme.accents[theme.state.accent].name
end

function theme.toggleMode()
  theme.state.mode = (theme.state.mode == "dark") and "light" or "dark"
end

function theme.nextAccent()
  theme.state.accent = theme.state.accent % #theme.accents + 1
end

return theme
