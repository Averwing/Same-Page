-- Skin.lua: the look. Artwork, fonts, buttons and tick boxes in one place.
local _, SP = ...
local PATH = "Interface\\AddOns\\SamePage\\"
-- name = x, y, width, height in Textures/Journal.tga (1024 x 1024), then size on screen
local R = {
  Book = { 0, 0, 1024, 699, 820, 560 },
  btn = { 134, 703, 200, 96, 100, 48 },
  check_off = { 126, 835, 60, 60, 30, 30 },
  check_on = { 190, 835, 60, 60, 30, 30 },
  clash = { 382, 835, 60, 60, 30, 30 },
  green = { 338, 703, 200, 96, 100, 48 },
  input = { 2, 835, 120, 88, 60, 44 },
  lite = { 542, 703, 200, 96, 100, 48 },
  lite_on = { 746, 703, 200, 96, 100, 48 },
  mini = { 2, 703, 128, 128, 64, 64 },
  ok = { 254, 835, 60, 60, 30, 30 },
  wait = { 318, 835, 60, 60, 30, 30 },
}
SP.INK, SP.RED, SP.GREEN, SP.BLUE = { 0.17, 0.09, 0.03 }, { 0.55, 0.07, 0.04 }, { 0.08, 0.34, 0.2 }, { 0.05, 0.26, 0.45 }
SP.BROWN, SP.GOLD = { 0.36, 0.23, 0.1 }, { 1, 0.86, 0.5 }

local function Smooth(t)
  if t.SetSnapToPixelGrid then t:SetSnapToPixelGrid(false); t:SetTexelSnappingBias(0) end
  return t
end
function SP.Art(t, key)
  local r = R[key]
  t:SetTexture(PATH .. "Textures\\Journal")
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
    t:SetTexture(PATH .. "Textures\\Journal")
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

function SP.SetFont(o, size, heading)
  if not (heading and o:SetFont(PATH .. "Fonts\\Heading.ttf", size, "")) then o:SetFont(STANDARD_TEXT_FONT, size, "") end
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
function SP.Font(size, color, alpha)
  local id = size .. ":" .. table.concat(color, ":") .. ":" .. (alpha or 1)
  if not fonts[id] then
    count = count + 1
    local o = CreateFont("SamePageFont" .. count)
    SP.SetFont(o, size)
    o:SetTextColor(color[1], color[2], color[3], alpha or 1)
    if color == SP.GOLD then o:SetShadowColor(0, 0, 0, 1); o:SetShadowOffset(1, -1) end
    fonts[id] = o
  end
  return fonts[id]
end

-- kind: "green" (main action), "btn" (red) or "lite" (parchment choice)
function SP.Button(parent, x, y, w, h, label, click, kind, size)
  local b = CreateFrame("Button", nil, parent)
  kind, size = kind or "btn", size or 13
  local color = kind == "lite" and SP.INK or SP.GOLD
  SP.Nine(b, kind, 8)
  b:SetSize(w, h)
  b:SetPoint("TOPLEFT", x, y)
  b:SetNormalFontObject(SP.Font(size, color))
  b:SetHighlightFontObject(SP.Font(size, color))
  b:SetDisabledFontObject(SP.Font(size, SP.INK, 0.7))
  local hl = b:CreateTexture(nil, "HIGHLIGHT")
  hl:SetPoint("TOPLEFT", 4, -4)
  hl:SetPoint("BOTTOMRIGHT", -4, 4)
  hl:SetColorTexture(1, 0.9, 0.6, 0.18)
  b:SetText(label)
  b:SetScript("OnClick", click)
  -- A button that can't be used turns to plain parchment.
  function b.Enable2(on)
    b:SetEnabled(on)
    b.Look(on and kind or "lite")
  end
  return b
end

-- A tick box with a line of text. The whole line can be clicked.
function SP.Check(parent, x, y, w, size, click)
  local b = CreateFrame("Button", nil, parent)
  b:SetSize(w, 22)
  b:SetPoint("TOPLEFT", x, y)
  b.box = SP.Put(b, "check_off", "ARTWORK", 22)
  b.box:SetPoint("TOPLEFT", 0, 0)
  b.text = SP.Text(b, 28, -(22 - size) / 2, w - 28, size, SP.INK)
  b.text:SetWordWrap(false)
  local hl = b:CreateTexture(nil, "HIGHLIGHT")
  hl:SetAllPoints()
  hl:SetColorTexture(0.55, 0.35, 0.1, 0.14)
  b:SetScript("OnClick", click)
  function b.Tick(on) SP.Art(b.box, on and "check_on" or "check_off") end
  return b
end
