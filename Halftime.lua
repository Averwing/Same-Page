-- Halftime.lua: one player suggests a break, everyone says yes, and the group shares one countdown and sees who's back.
local _, SP = ...
local ASK_FOR, OVER_FOR = 180, 600 -- seconds a question waits, and how long the card waits for people after the break
local card
SP.brk = nil -- { id, by, mins, phase = "ask"/"on"/"over", votes, back, addon, at, ends }
local mins, setup, lastId = 5, false, nil

local function Me() return UnitGUID("player") end
local function Player(guid) for _, p in ipairs(SP.Roster()) do if p.guid == guid then return p end end end
local function NameOf(guid) local p = Player(guid); return p and p.name or "Someone" end
local function Left() return math.max(0, math.ceil(SP.brk.ends - GetTime())) end
local function Clock(s) return ("%d:%02d"):format(math.floor(s / 60), s % 60) end
local function Sound() if PlaySound then PlaySound(SOUNDKIT and SOUNDKIT.READY_CHECK or 8960, "Master") end end
local function Send(...) if not SP.demo then SP.Send("B", SP.brk.id, Me(), ...) end end
-- The end is sent as the server's own time, which is the same for everyone.
local function SendState()
  local b = SP.brk
  Send("s", b.by, b.mins, b.phase, b.phase == "ask" and 0 or GetServerTime() + math.floor(b.ends - GetTime() + 0.5))
end

-- yes, no, waiting, back, away: names of the players in each
local function Lists()
  local b, l = SP.brk, { yes = {}, no = {}, waiting = {}, back = {}, away = {} }
  for _, p in ipairs(SP.Roster()) do
    local v = b.votes[p.guid]
    table.insert(v == nil and l.waiting or v and l.yes or l.no, p.name)
    table.insert(b.back[p.guid] and l.back or l.away, p.name)
  end
  return l
end

-- Someone in the group doesn't have this version, so they need to read it in chat.
local function NeedsChat()
  if SP.demo then return false end
  for _, p in ipairs(SP.Roster()) do
    if p.guid ~= Me() and not SP.brk.addon[p.guid] then return true end
  end
  return false
end
-- short: what to say in a raid that is keeping chat short. Without it, nothing is said there.
local function Tell(text, short)
  if SP.Quiet() then text = short end
  if text and NeedsChat() and SP.CanChat() then SP.GroupChat(SP.Clean(SP.ASK_TAG .. " " .. text, 250)) end
end

local Draw
local function Clear() if SP.brk then lastId = SP.brk.id end; SP.brk, setup = nil, false; Draw(); SP.Refresh() end
local function Open(note)
  if not SamePageDB.popup then SP.Say(note .. " Type /samepage break to see it."); return end
  if InCombatLockdown() then SP.brk.pending = true; return end
  SP.ShowBreak()
end

local function AllBack() return #Lists().away == 0 end
local function CheckBack()
  local b = SP.brk
  if not b or b.phase == "ask" or b.done or not AllBack() then return end
  b.done = true
  C_Timer.After(8, function() if SP.brk == b then Clear() end end)
end

local Begin
local function Tick(b)
  if SP.brk ~= b then return end
  if b.phase == "ask" and GetTime() - b.at > ASK_FOR then
    SP.Say("nobody settled on a break, so it was dropped.")
    Clear(); return
  elseif b.phase == "on" and Left() == 0 then
    b.phase, b.at = "over", GetTime()
    local away = Lists().away
    Sound()
    if #away > 0 then
      if b.by == Me() then Tell("Break's over! Still waiting for " .. SP.Names(away) .. '. Type "back" when you\'re here.') end
      Open("break's over. Still away: " .. SP.Names(away) .. ".")
    end
    CheckBack()
    SP.Refresh()
  elseif b.phase == "over" and GetTime() - b.at > OVER_FOR then Clear(); return end
  Draw()
  C_Timer.After(b.phase == "on" and 0.5 or 1, function() Tick(b) end)
end

function Begin(ends, mine) -- mine: started from here, so tell the others
  local b = SP.brk
  b.phase, b.ends = "on", ends
  for guid, v in pairs(b.votes) do if v == false then b.back[guid] = true end end -- they stayed
  if mine then
    Send("s", b.by, b.mins, "on", GetServerTime() + math.floor(ends - GetTime() + 0.5))
    Tell(("Break time! %d min. Type \"back\" when you're back."):format(b.mins), ("Break time! %d min."):format(b.mins))
  end
  Sound()
  Draw()
  SP.Refresh()
  if SP.demo then
    for i, p in ipairs(SP.demo) do
      if i > 1 then C_Timer.After(3 + i % 6 * 3, function() if SP.brk == b then b.back[p.guid] = true; CheckBack(); Draw() end end) end
    end
  end
end

-- The one who asked starts the countdown when everyone has said yes.
function SP.CheckBreak()
  local b = SP.brk
  if not b then return end
  if b.phase ~= "ask" then CheckBack()
  elseif b.by == Me() then
    local l = Lists()
    if #l.waiting == 0 and #l.no == 0 then Begin(GetTime() + b.mins * 60, true) end
  end
  Draw()
end

local function New(id, by, m)
  SP.brk = { id = id, by = by, mins = m, phase = "ask", votes = { [by] = true }, back = {}, addon = {}, at = GetTime() }
  setup = false
  local b = SP.brk
  C_Timer.After(1, function() Tick(b) end)
end

function SP.ProposeBreak(m)
  if SP.brk then SP.ShowBreak(); return end
  if not SP.demo then
    if InCombatLockdown() then SP.Say("finish the fight first, then ask for a break."); return end
    local ok, why = SP.CanChat()
    if not ok then SP.Say(why); return end
  end
  New(("b%d%03d"):format(GetServerTime(), math.random(0, 999)), Me(), m)
  SendState()
  Tell(("%d min break? Type yes or no."):format(m))
  SP.ShowBreak()
  SP.Refresh()
  if SP.demo then
    local b = SP.brk
    for i, p in ipairs(SP.demo) do
      if i > 1 then C_Timer.After(i * (#SP.demo > 5 and 0.3 or 1), function() if SP.brk == b then b.votes[p.guid] = true; SP.CheckBreak() end end) end
    end
  end
end

local function Vote(yes)
  local b = SP.brk
  if not b or b.phase ~= "ask" then return end
  b.votes[Me()] = yes
  Send("v", yes and 1 or 0)
  SP.CheckBreak()
end
function SP.ImBack(on)
  local b = SP.brk
  if not b or b.phase == "ask" then SP.Say("there's no break right now."); return end
  b.back[Me()] = on or nil
  Send("k", on and 1 or 0)
  SP.CheckBreak()
end
local function MayEnd()
  return SP.brk.by == Me() or UnitIsGroupLeader and UnitIsGroupLeader("player") and not SP.demo or false
end
local function End() Send("x"); Clear() end

function SP.BreakHello() -- for someone who joined late or did a /reload
  local b = SP.brk
  if not b then return end
  SendState()
  if b.votes[Me()] ~= nil then Send("v", b.votes[Me()] and 1 or 0) end
  if b.phase ~= "ask" and b.back[Me()] then Send("k", 1) end
end

-- f: "B", id, sender, what, ...
function SP.OnBreak(f)
  local id, guid, what, b = f[2], f[3], f[4], SP.brk
  if not id:match("^b%d+$") or #id ~= 14 or id == lastId then return end
  if what == "s" then
    local by, m, phase, ends = f[5], tonumber(f[6]), f[7], tonumber(f[8])
    if not by or not m or not (m >= 1 and m <= 60) or phase ~= "ask" and not ends then return end
    m = math.floor(m)
    local left = phase ~= "ask" and math.min(m * 60, ends - GetServerTime()) or 0
    if left ~= left or left < -OVER_FOR then return end
    if not b or b.id ~= id then
      -- Two people asked at once: everyone keeps the first one.
      if b and not (b.phase == "ask" and phase == "ask" and id < b.id) then return end
      if not Player(by) then return end
      New(id, by, m)
      b = SP.brk
      local note = ("%s suggests a %d min break."):format(NameOf(by), m)
      if phase ~= "ask" then note = "your group is on a break." else Sound() end
      Open(note)
    end
    b.addon[guid] = true
    if phase ~= "ask" and b.phase == "ask" then Begin(GetTime() + left) end
    SP.Refresh()
  elseif b and b.id == id then
    b.addon[guid] = true
    if what == "v" then b.votes[guid] = f[5] == "1"
    elseif what == "k" then b.back[guid] = f[5] == "1" or nil
    elseif what == "x" then
      local p = Player(guid)
      if guid ~= b.by and not (p and p.unit and UnitIsGroupLeader and UnitIsGroupLeader(p.unit)) then return end
      SP.Say(NameOf(guid) .. " called the break off.")
      Clear(); return
    end
  end
  SP.CheckBreak()
end

-- Chat answers. Every word has to fit, so "ok pulling now" is not a yes.
local function Set(s) local t = {}; for w in s:gmatch("%S+") do t[w] = true end; return t end
local YES, NO = Set("yes y yep yeah yea ya yup sure ok okay k kk please pls +1"), Set("no n nah nope")
local BACK = Set("back bk here ready rdy r")
local FILL = Set("i im i'm a the it that with me by for to good fine sounds lets let's do break need one now all ty thanks thx lol hey and am")
local function Reads(text, set)
  local hit = false
  for w in text:lower():gsub("\226\128\153", "'"):gsub("[%.,!%)]", " "):gmatch("%S+") do
    if set[w] then hit = true elseif not FILL[w] then return false end
  end
  return hit
end
function SP.BreakChat(text, guid)
  local b = SP.brk
  if not b or not guid or #text > 40 or not Player(guid) then return end
  if b.phase == "ask" then
    if Reads(text, YES) then b.votes[guid] = true
    elseif Reads(text, NO) or text:lower():find("^keep going") then b.votes[guid] = false
    else return end
  elseif Reads(text, BACK) then b.back[guid] = true
  else return end
  SP.CheckBreak()
end

-- The card
local SHEET = "Interface\\AddOns\\SamePage\\Textures\\Halftime"
local function Pic(f, layer, x, y, w, h, px, py)
  local t = f:CreateTexture(nil, layer)
  t:SetTexture(SHEET)
  t:SetTexCoord(px / 1024, (px + w * 2) / 1024, py / 512, (py + h * 2) / 512)
  if t.SetSnapToPixelGrid then t:SetSnapToPixelGrid(false); t:SetTexelSnappingBias(0) end
  t:SetSize(w, h)
  t:SetPoint("TOPLEFT", x, y)
end

local function Build()
  local f = CreateFrame("Frame", "SamePageBreakFrame", UIParent)
  card = f
  f:SetSize(340, 216)
  f:SetPoint("CENTER", 0, 200)
  f:SetFrameStrata("HIGH")
  f:SetClampedToScreen(true)
  f:SetMovable(true)
  f:EnableMouse(true)
  f:RegisterForDrag("LeftButton")
  f:SetScript("OnDragStart", f.StartMoving)
  f:SetScript("OnDragStop", f.StopMovingOrSizing)
  Pic(f, "BACKGROUND", 0, 0, 340, 216, 0, 0)
  Pic(f, "ARTWORK", 14, -12, 76, 90, 700, 0)
  f.title = SP.Text(f, 98, -18, 210, 30, SP.RED, "", true)
  f.title:SetWordWrap(false)
  f.sub = SP.Text(f, 98, -54, 222, 15, SP.INK)
  f.who = SP.Text(f, 24, -106, 294, 14, SP.INK)
  f.faces = {}
  for i = 1, 5 do
    local p = { icon = SP.Put(f, "dots", "ARTWORK", 26) }
    p.icon:SetPoint("TOPLEFT", 37 + (i - 1) * 60, -106)
    p.name = SP.Text(f, 21 + (i - 1) * 60, -134, 58, 13, SP.INKS[i])
    p.name:SetJustifyH("CENTER")
    p.name:SetWordWrap(false)
    f.faces[i] = p
  end
  f.times = {}
  for i, m in ipairs({ 3, 5, 10, 15 }) do
    local b = SP.Option(f, 26 + (i - 1) * 74, -112, 66, m .. " min", function() mins = m; Draw() end)
    b.value = m
    f.times[i] = b
  end
  f.a = SP.Button(f, 20, -162, 146, 32, "", function() f.a.run() end, "ink", 16)
  f.b = SP.Button(f, 174, -162, 146, 32, "", function() f.b.run() end)
  local close = CreateFrame("Button", nil, f)
  close:SetSize(24, 24)
  close:SetPoint("TOPLEFT", 304, -12)
  SP.Put(close, "x", "ARTWORK", 16):SetPoint("CENTER", 0, 0)
  SP.Put(close, "x", "HIGHLIGHT", 20):SetPoint("CENTER", 0, 0)
  close:SetScript("OnClick", function() setup = false; f:Hide() end)
end

local function Press(b, text, run) b:SetText(text); b.run = run; b.Enable2(run ~= nil) end
local function Hide() card:Hide() end

function Draw()
  local f, b = card, SP.brk
  if not f or not f:IsShown() then return end
  if not b and not setup then f:Hide(); return end
  for _, t in ipairs(f.times) do t:SetShown(not b); t.Circle(t.value == mins) end
  local roster = SP.Roster()
  local small = #roster <= 5
  for i, p in ipairs(f.faces) do
    local r = b and small and roster[i]
    p.icon:SetShown(r and true or false)
    p.name:SetText(r and r.name or "")
    if r then
      local v = b.votes[r.guid]
      local here = b.phase ~= "ask" and b.back[r.guid]
      SP.Art(p.icon, (here or b.phase == "ask" and v) and "yes" or b.phase == "ask" and v == false and "x" or "dots")
    end
  end
  f.who:SetText("")
  if not b then
    f.title:SetText("Halftime")
    f.sub:SetText("How long a break? Your group gets asked first.")
    Press(f.a, "Ask the group", function() SP.ProposeBreak(mins) end)
    Press(f.b, "Never mind", function() setup = false; f:Hide() end)
    return
  end
  local l, mine = Lists(), b.by == Me()
  if b.phase == "ask" then
    f.title:SetText("Halftime?")
    f.sub:SetText(#l.no > 0 and SP.Names(l.no) .. " would rather keep going."
      or (mine and "You suggested" or NameOf(b.by) .. " suggests") .. (" a %d min break."):format(b.mins))
    if not small then
      f.who:SetText(("|cff215221Yes: %d of %d|r"):format(#l.yes, #roster) .. (#l.waiting > 0 and "\nWaiting for " .. SP.Names(l.waiting) or ""))
    end
    local v = b.votes[Me()]
    if mine then
      Press(f.a, "Start now", function() Begin(GetTime() + b.mins * 60, true) end)
      Press(f.b, "Call it off", End)
    else
      Press(f.a, v and "You said yes" or "Yes, break", not v and function() Vote(true) end or nil)
      Press(f.b, v == false and "You said no" or "Keep going", v ~= false and function() Vote(false) end or nil)
    end
    return
  end
  local here = b.back[Me()]
  if #l.away == 0 then
    f.title:SetText("Everyone's back!")
    f.sub:SetText(b.phase == "on" and "With " .. Clock(Left()) .. " to spare." or "Ready when you are.")
  else
    f.title:SetText(b.phase == "on" and Clock(Left()) or "Break's over")
    f.sub:SetText("Still away: " .. SP.Names(l.away))
  end
  if not small then
    f.who:SetText(("|cff215221Back: %d of %d|r"):format(#l.back, #roster))
  end
  Press(f.a, here and "Away again" or "I'm back", function() SP.ImBack(not here) end)
  if MayEnd() then Press(f.b, "End the break", End) else Press(f.b, "Hide", Hide) end
end

function SP.ShowBreak(m)
  if m and not SP.brk then SP.ProposeBreak(m); return end
  if not SP.brk then
    if not SP.demo and not IsInGroup() then SP.Say("join a party or raid to suggest a break."); return end
    setup = true
  end
  if not card then Build() end
  card:Show()
  Draw()
end
function SP.BreakAfterCombat()
  if SP.brk and SP.brk.pending then SP.brk.pending = nil; SP.ShowBreak() end
end
function SP.ResetBreak()
  if SP.brk or setup then Clear() end
end
