-- Skin.lua: the look. Artwork, fonts, buttons and tick boxes in one place.
local _, SP = ...
local PATH = "Interface\\AddOns\\SamePage\\"
-- name = x, y, width, height in Textures/Page.tga (1024 x 1024), then size on screen
local R = {
  box = { 654, 853, 60, 60, 30, 30 },
  dots = { 846, 853, 60, 60, 30, 30 },
  ink = { 822, 721, 200, 96, 100, 48 },
  loop = { 410, 853, 240, 96, 120, 48 },
  mini = { 2, 721, 128, 128, 64, 64 },
  off = { 206, 853, 200, 96, 100, 48 },
  pages = { 0, 0, 1024, 717, 800, 560 },
  plain = { 2, 853, 200, 96, 100, 48 },
  st_clash = { 478, 721, 340, 120, 170, 60 },
  st_ok = { 134, 721, 340, 120, 170, 60 },
  tick = { 718, 853, 60, 60, 30, 30 },
  x = { 910, 853, 60, 60, 30, 30 },
  yes = { 782, 853, 60, 60, 30, 30 },
}
SP.INK, SP.RED, SP.GREEN = { 0.16, 0.08, 0.03 }, { 0.56, 0.1, 0.04 }, { 0.13, 0.32, 0.13 }
SP.SEPIA, SP.FADED, SP.CREAM = { 0.27, 0.14, 0.05 }, { 0.38, 0.26, 0.13 }, { 0.97, 0.91, 0.76 }
-- Everyone in the party writes in their own ink.
SP.INKS = { { 0.08, 0.2, 0.36 }, SP.RED, SP.GREEN, { 0.45, 0.25, 0.01 }, { 0.32, 0.11, 0.36 } }

local function Smooth(t)
  if t.SetSnapToPixelGrid then t:SetSnapToPixelGrid(false); t:SetTexelSnappingBias(0) end
  return t
end
function SP.Art(t, key)
  local r = R[key]
  t:SetTexture(PATH .. "Textures\\Page")
  t:SetTexCoord(r[1] / 1024, (r[1] + r[3]) / 1024, r[2] / 1024, (r[2] + r[4]) / 1024)
  return Smooth(t)
end
function SP.Put(parent, key, layer, w, h)
  local t = SP.Art(parent:CreateTexture(nil, layer or "ARTWORK"), key)
  t:SetSize(w or R[key][5], h or w or R[key][6])
  return t
end

-- A frame drawn from nine pieces, so its corners keep their shape at any size.
function SP.Nine(f, key, cap)
  local p = {}
  for row = 1, 3 do for col = 1, 3 do
    local t = Smooth(f:CreateTexture(nil, "BACKGROUND"))
    t:SetTexture(PATH .. "Textures\\Page")
    local x1, x2 = col == 3 and -cap or col == 2 and cap or 0, col == 1 and cap or col == 2 and -cap or 0
    local y1, y2 = row == 3 and cap or row == 2 and -cap or 0, row == 1 and -cap or row == 2 and cap or 0
    t:SetPoint("TOPLEFT", f, (row == 3 and "BOTTOM" or "TOP") .. (col == 3 and "RIGHT" or "LEFT"), x1, y1)
    t:SetPoint("BOTTOMRIGHT", f, (row == 1 and "TOP" or "BOTTOM") .. (col == 1 and "LEFT" or "RIGHT"), x2, y2)
    p[#p + 1] = t
  end end
  function f.Look(k)
    local q = R[k]
    local c = cap * q[3] / q[5]
    local xs = { q[1], q[1] + c, q[1] + q[3] - c, q[1] + q[3] }
    local ys = { q[2], q[2] + c, q[2] + q[4] - c, q[2] + q[4] }
    for i, t in ipairs(p) do
      local col, row = (i - 1) % 3 + 1, math.floor((i - 1) / 3) + 1
      t:SetTexCoord(xs[col] / 1024, xs[col + 1] / 1024, ys[row] / 1024, ys[row + 1] / 1024)
    end
  end
  f.Look(key)
end

-- Old map lettering for the alphabets these fonts have, and the game's own font for the rest.
local HAND = not ({ ruRU = true, koKR = true, zhCN = true, zhTW = true })[GetLocale()]
function SP.SetFont(o, size, heading)
  local file = PATH .. (heading and "Fonts\\PirataOne.ttf" or "Fonts\\MapText.ttf")
  if HAND then o:SetFont(file, size, "") end
  -- Ask afterwards, because setting a font on a button's font object does not say if it worked.
  if not HAND or not o:GetFont() then o:SetFont(STANDARD_TEXT_FONT, size - 2, "") end
end
function SP.Text(parent, x, y, w, size, color, str, heading)
  local t = parent:CreateFontString(nil, "OVERLAY")
  SP.SetFont(t, size, heading)
  t:SetPoint("TOPLEFT", x, y)
  t:SetWidth(w)
  t:SetJustifyH("LEFT")
  t:SetJustifyV("TOP")
  t:SetTextColor(color[1], color[2], color[3])
  t:SetText(str or "")
  return t
end
local fonts, count = {}, 0
function SP.Font(size, color)
  local id = size .. ":" .. table.concat(color, ":")
  if not fonts[id] then
    count = count + 1
    local o = CreateFont("SamePageFont" .. count)
    SP.SetFont(o, size)
    o:SetTextColor(color[1], color[2], color[3])
    fonts[id] = o
  end
  return fonts[id]
end

local function Base(parent, x, y, w, h, label, click, size, color)
  local b = CreateFrame("Button", nil, parent)
  b:SetSize(w, h)
  b:SetPoint("TOPLEFT", x, y)
  b:SetNormalFontObject(SP.Font(size, color))
  b:SetHighlightFontObject(SP.Font(size, color))
  b:SetDisabledFontObject(SP.Font(size, SP.FADED))
  local hl = b:CreateTexture(nil, "HIGHLIGHT")
  hl:SetPoint("TOPLEFT", 3, -3)
  hl:SetPoint("BOTTOMRIGHT", -3, 3)
  hl:SetColorTexture(1, 0.8, 0.4, 0.2)
  b:SetText(label)
  b:SetScript("OnClick", click)
  return b
end

-- kind: "ink" (main action) or "plain". When it can't be used it is only a dashed outline.
function SP.Button(parent, x, y, w, h, label, click, kind, size)
  kind = kind or "plain"
  local b = Base(parent, x, y, w, h, label, click, size or 15, kind == "ink" and SP.CREAM or SP.INK)
  SP.Nine(b, kind, math.min(10, math.floor(h / 4)))
  function b.Enable2(on)
    b:SetEnabled(on)
    b.Look(on and kind or "off")
  end
  return b
end

-- A word you can choose. The chosen one gets circled.
function SP.Option(parent, x, y, w, label, click)
  local b = Base(parent, x, y, w, 26, label, click, 16, SP.INK)
  b.loop = SP.Put(b, "loop", "ARTWORK", w + 4, 32)
  b.loop:SetPoint("CENTER", 0, 0)
  function b.Circle(on) b.loop:SetShown(on) end
  return b
end

-- A tick box with a line of text. The whole line can be clicked.
function SP.Check(parent, x, y, w, size, click)
  local b = CreateFrame("Button", nil, parent)
  b:SetSize(w, 21)
  b:SetPoint("TOPLEFT", x, y)
  b.box = SP.Put(b, "box", "ARTWORK", 20)
  b.box:SetPoint("TOPLEFT", 0, 0)
  b.text = SP.Text(b, 26, -(20 - size) / 2, w - 26, size, SP.INK)
  b.text:SetWordWrap(false)
  local hl = b:CreateTexture(nil, "HIGHLIGHT")
  hl:SetAllPoints()
  hl:SetColorTexture(1, 0.95, 0.7, 0.3)
  b:SetScript("OnClick", click)
  function b.Tick(on) SP.Art(b.box, on and "tick" or "box") end
  return b
end
