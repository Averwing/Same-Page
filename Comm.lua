-- Comm.lua: party messages, chat replies, roster and the time reminder.
local ADDON, SP = ...
local PREFIX, SEP = "SamePage", "\t"
local queue, sending, warned = {}, false, false
local lastReply, replyPending = -100, false

local function Say(msg) print("|cff66ccffSame Page|r: " .. msg) end
SP.Say = Say

function SP.InInstance() return (IsInInstance()) and true or false end

function SP.Roster()
  if SP.demo then return SP.demo end
  local out = { { guid = UnitGUID("player"), name = UnitName("player") } }
  if not IsInRaid() then
    for i = 1, 4 do
      local u = "party" .. i
      if UnitExists(u) then
        local g = UnitGUID(u)
        if g then out[#out + 1] = { guid = g, name = UnitName(u) or "?" } end
      end
    end
  end
  return out
end

local function InRoster(guid)
  for _, p in ipairs(SP.Roster()) do if p.guid == guid then return true end end
  return false
end

function SP.CanSend()
  return not SP.demo and IsInGroup() and not IsInRaid() and not SP.InInstance()
end

-- One message every 0.2s, retrying when the game says to slow down.
local function Pump()
  local msg = queue[1]
  if not msg then sending = false; return end
  if not SP.CanSend() then wipe(queue); sending = false; return end
  sending = true
  local res = C_ChatInfo.SendAddonMessage(PREFIX, msg, "PARTY")
  if res == 3 or res == 8 then C_Timer.After(1.5, Pump); return end
  if type(res) == "number" and res ~= 0 or res == false then
    wipe(queue); sending = false
    if not warned then
      warned = true
      Say("the game blocked addon messages here (code " .. tostring(res) .. "). Use Ask in chat instead.")
    end
    return
  end
  table.remove(queue, 1)
  C_Timer.After(0.2, Pump)
end

local function Send(...)
  if not SP.CanSend() then return end
  queue[#queue + 1] = table.concat({ ... }, SEP)
  if not sending then Pump() end
end

local function SendRound()
  Send("S", SP.round.id, UnitGUID("player"), SP.round.dungeon)
end

local function SendMine()
  local me = UnitGUID("player")
  local a = SP.round and SP.answers[me]
  if not a then return end
  Send("A", SP.round.id, me, a.time or "", a.style or "", a.first and 1 or 0,
    math.max(0, math.floor(GetTime() - a.at))) -- seconds since answering, so a re-send keeps the clock
  for i, q in ipairs(a.quests) do Send("Q", SP.round.id, me, i, q.id, q.title) end
end

function SP.NewRound(dungeon)
  SP.round = {
    id = ("%d%03d"):format(GetServerTime(), math.random(0, 999)),
    dungeon = SP.Clean(dungeon, 40),
  }
  wipe(SP.answers)
  SP.reminded = nil
  SendRound()
  SP.Refresh()
end

function SP.Submit(dungeon)
  if not SP.round then SP.NewRound(dungeon) end
  local d, quests = SP.draft, {}
  for i, q in ipairs(d.quests) do quests[i] = { id = q.id, title = SP.Clean(q.title, 60) } end
  SP.answers[UnitGUID("player")] =
    { time = d.time, style = d.style, first = d.first or false, quests = quests, at = GetTime() }
  SendMine()
  SP.Refresh()
end

-- Returns true when the round is the current one. A newer round replaces an older one.
local function UseRound(id)
  if not id or not id:match("^%d+$") or #id ~= 13 then return false end
  if SP.round and SP.round.id == id then return true end
  if tonumber(id:sub(1, 10)) > GetServerTime() + 120 then return false end
  if SP.round and id < SP.round.id then return false end
  SP.round = { id = id, dungeon = "" }
  wipe(SP.answers)
  wipe(SP.draft.quests)
  SP.draft.first = nil
  SP.reminded = nil
  SP.Popup()
  return true
end

local STYLES = { full = true, quick = true, any = true }
function SP.OnMessage(msg)
  local f = {}
  for part in (msg .. SEP):gmatch("(.-)" .. SEP) do f[#f + 1] = part end
  local kind = f[1]
  local guid = kind == "H" and f[2] or f[3]
  if not guid or guid == UnitGUID("player") or not InRoster(guid) then return end

  if kind == "H" then
    -- One reply covers everyone who asked before it goes out. Later askers get their own.
    if SP.round and not replyPending then
      replyPending = true
      local wait = math.max(0.5 + math.random() * 2, lastReply + 5 - GetTime())
      C_Timer.After(wait, function()
        replyPending, lastReply = false, GetTime()
        if SP.round then SendRound(); SendMine() end
      end)
    end
    return
  end
  if not UseRound(f[2]) then return end
  if kind == "S" then
    if f[4] and f[4] ~= "" then SP.round.dungeon = SP.Clean(f[4], 40) end
  elseif kind == "A" then
    local t = tonumber(f[4])
    if t and (t ~= t or t < 0 or t > 720) then t = nil end
    t = t and math.floor(t)
    local old, age, at = SP.answers[guid], tonumber(f[7]), GetTime()
    if age and age >= 0 and age <= 86400 then at = at - age
    elseif old and not old.viaChat and old.time == t then at = old.at end -- v1.0.0 sends no age
    SP.answers[guid] = {
      time = t, style = STYLES[f[5]] and f[5] or nil,
      first = f[6] == "1", quests = {}, at = at,
    }
  elseif kind == "Q" then
    local a, i = SP.answers[guid], tonumber(f[4])
    local title = SP.Clean(f[6], 60)
    if a and i == #a.quests + 1 and i <= SP.MAX_QUESTS and title ~= "" then
      a.quests[i] = { id = tonumber(f[5]) or 0, title = title }
    end
  end
  SP.Refresh()
end

local function PartyChat(text)
  if C_ChatInfo and C_ChatInfo.SendChatMessage then C_ChatInfo.SendChatMessage(text, "PARTY")
  else SendChatMessage(text, "PARTY") end
end

function SP.AskInChat(dungeon)
  if not SP.CanSend() then Say("join a party first, and do this before you go inside."); return end
  if not SP.round then SP.NewRound(dungeon) end
  SP.round.asked = true
  PartyChat(SP.ASK_TAG .. ' how long do you have, and full or quick run? Reply like "45 full" or "60 quick new" (new = first time). Add "need <quest>" for a quest.')
end

function SP.SummaryLines()
  local r = SP.Compare(SP.Roster(), SP.answers)
  local lines = { "Same Page result: " .. SP.Verdict(r) }
  for _, c in ipairs(r.clashes) do lines[#lines + 1] = "- " .. c end
  for _, n in ipairs(r.notes) do lines[#lines + 1] = "- " .. n end
  if #r.quests > 0 then
    local q = {}
    for i = 1, math.min(3, #r.quests) do q[i] = r.quests[i].title .. " (" .. #r.quests[i].who .. ")" end
    lines[#lines + 1] = "- Quests: " .. table.concat(q, ", ") .. (#r.quests > 3 and (" +" .. #r.quests - 3 .. " more") or "")
  end
  for i, l in ipairs(lines) do lines[i] = SP.Clean(l, 250) end
  return lines
end

function SP.ShareResult()
  if SP.demo then for _, l in ipairs(SP.SummaryLines()) do Say(l) end; return end
  if not SP.CanSend() then Say("results can only be shared in a party, outside the dungeon."); return end
  if not SP.round then Say("nobody has answered yet."); return end
  for i, l in ipairs(SP.SummaryLines()) do
    C_Timer.After((i - 1) * 0.4, function() if SP.CanSend() then PartyChat(l) end end)
  end
end

local function OnPartyChat(text, guid)
  -- Inside instances chat is hidden from addons, so leave it alone.
  if SP.InInstance() or IsInRaid() or not SP.round then return end
  if issecretvalue and (issecretvalue(text) or issecretvalue(guid)) then return end
  if text:sub(1, #SP.ASK_TAG) == SP.ASK_TAG then SP.round.asked = true; return end
  if not SP.round.asked or not guid or guid == UnitGUID("player") or not InRoster(guid) then return end
  local old = SP.answers[guid]
  if old and not old.viaChat then return end
  local a = SP.ParseChat(text)
  if not a then return end
  if old then
    if not a.time then a.time, a.at = old.time, old.at end
    a.style = a.style or old.style
    if a.first == nil then a.first = old.first end
    if #a.quests == 0 then a.quests = old.quests end
  end
  a.viaChat, a.at = true, a.at or GetTime()
  SP.answers[guid] = a
  SP.Refresh()
end

-- Runs only on this computer, so it still works inside the dungeon.
function SP.CheckReminder()
  if SP.demo or SP.reminded or not SP.round or not SP.InInstance() then return end
  local who, left
  for _, p in ipairs(SP.Roster()) do
    local a = SP.answers[p.guid]
    if a and a.time and a.time > 0 then
      local l = a.time - (GetTime() - a.at) / 60
      if not left or l < left then who, left = p.name, l end
    end
  end
  if left and left <= 10 then
    SP.reminded = true
    Say(left > 0 and ("about %d min left before %s needs to go."):format(math.ceil(left), who)
      or ("%s is past the time they had."):format(who))
  end
end

function SP.Reset()
  SP.round, SP.reminded, SP.demo = nil, nil, nil
  wipe(SP.answers); wipe(SP.draft.quests); wipe(queue)
  SP.draft.first = nil
  SP.Refresh()
end

local wasGrouped = false
local ev = CreateFrame("Frame")
for _, e in ipairs({ "ADDON_LOADED", "PLAYER_ENTERING_WORLD", "GROUP_ROSTER_UPDATE",
  "CHAT_MSG_ADDON", "CHAT_MSG_PARTY", "CHAT_MSG_PARTY_LEADER", "PLAYER_REGEN_ENABLED" }) do
  ev:RegisterEvent(e)
end
ev:SetScript("OnEvent", function(_, e, ...)
  if e == "ADDON_LOADED" then
    if ... == ADDON then
      SamePageDB = SamePageDB or {}
      if SamePageDB.popup == nil then SamePageDB.popup = true end
      C_ChatInfo.RegisterAddonMessagePrefix(PREFIX)
      C_Timer.NewTicker(20, SP.CheckReminder)
    end
  elseif e == "CHAT_MSG_ADDON" then
    if SP.demo or SP.InInstance() then return end
    local prefix, msg, channel = ...
    if issecretvalue and (issecretvalue(prefix) or issecretvalue(msg)) then return end
    if prefix == PREFIX and channel == "PARTY" then SP.OnMessage(msg) end
  elseif e == "CHAT_MSG_PARTY" or e == "CHAT_MSG_PARTY_LEADER" then
    if not SP.demo then OnPartyChat((...), (select(12, ...))) end
  elseif e == "PLAYER_REGEN_ENABLED" then
    if SP.popupPending then SP.popupPending = nil; SP.Popup() end
  else -- entering the world or a roster change
    local grouped = IsInGroup() and not IsInRaid()
    if grouped and (not wasGrouped or e == "PLAYER_ENTERING_WORLD") then
      if SP.demo then SP.Reset() end
      Send("H", UnitGUID("player")) -- ask for any check already under way
    elseif wasGrouped and not IsInGroup() then
      SP.Reset()
    end
    wasGrouped = grouped
    SP.Refresh()
  end
end)
