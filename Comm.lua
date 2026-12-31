-- Comm.lua: party and raid messages, chat replies, roster and the time reminder.
local ADDON, SP = ...
local PREFIX, SEP = "SamePage", "\t"
local queue, sending, warned = {}, false, false
local held, lastRoster = false, nil
local lastReply, replyPending, lastRound = -100, false, -100

local function Say(msg) print("|cff66ccffSame Page|r: " .. msg) end
SP.Say = Say

function SP.InInstance() return (IsInInstance()) and true or false end

local function Secret(v) return issecretvalue and issecretvalue(v) or false end

-- Groups the game puts together itself talk in instance chat.
local function Channel()
  if LE_PARTY_CATEGORY_INSTANCE and IsInGroup(LE_PARTY_CATEGORY_INSTANCE) then return "INSTANCE_CHAT" end
  return IsInRaid() and "RAID" or "PARTY"
end
function SP.ChatName()
  local c = Channel()
  return c == "RAID" and "raid chat" or c == "INSTANCE_CHAT" and "instance chat" or "party chat"
end

function SP.Units() -- everyone else in the group; in a raid this includes you
  local out, raid = {}, IsInRaid()
  for i = 1, raid and GetNumGroupMembers() or 4 do
    local u = (raid and "raid" or "party") .. i
    if UnitExists(u) then out[#out + 1] = u end
  end
  return out
end

function SP.Roster() -- you come first
  if SP.demo then return SP.demo end
  local me = UnitGUID("player")
  local out = { { guid = me, name = UnitName("player") } }
  for _, u in ipairs(SP.Units()) do
    local g, n = UnitGUID(u), UnitName(u)
    -- The game can hide who is who for a moment, so use the last list we could read.
    if Secret(g) or Secret(n) then return lastRoster or out end
    if g and g ~= me then out[#out + 1] = { guid = g, name = n or "?", unit = u } end
  end
  lastRoster = out
  return out
end

local function InRoster(guid)
  for _, p in ipairs(SP.Roster()) do if p.guid == guid then return true end end
  return false
end

function SP.CanSend() return not SP.demo and IsInGroup() end
local function Locked() return C_ChatInfo.InChatMessagingLockdown and C_ChatInfo.InChatMessagingLockdown() or false end
-- Group chat works inside dungeons and raids too, except while the game locks chat (boss fights).
function SP.CanChat()
  if not SP.CanSend() then return false, "join a party or raid first." end
  if Locked() then return false, "the game blocks addon chat during this fight. Press it again afterwards." end
  return true
end

-- One message every 0.2s, retrying when the game says to slow down or is holding messages (boss fights).
local function Pump()
  local msg = queue[1]
  if not msg then sending = false; return end
  if not SP.CanSend() then wipe(queue); sending = false; return end
  sending = true
  local res = Locked() and 11 or C_ChatInfo.SendAddonMessage(PREFIX, msg, Channel())
  if res == 11 then
    if not held then
      held = true
      Say("the game is holding addon messages right now. Yours will go out as soon as it allows them.")
    end
    C_Timer.After(5, Pump)
    return
  end
  if res == 3 or res == 8 then C_Timer.After(1.5, Pump); return end
  if type(res) == "number" and res ~= 0 or res == false then
    wipe(queue); sending = false
    if not warned then
      warned = true
      Say("the game blocked addon messages here (code " .. tostring(res) .. "). Use Ask in chat instead.")
    end
    return
  end
  held = false
  table.remove(queue, 1)
  C_Timer.After(0.2, Pump)
end

local function Send(...)
  if not SP.CanSend() then return end
  -- Newer answers replace older ones still waiting to go out.
  local kind = ...
  if kind ~= "Q" and kind ~= "B" then
    for i = #queue, 1, -1 do
      local k = queue[i]:sub(1, 1)
      if k == kind or (kind == "A" and k == "Q") then table.remove(queue, i) end
    end
  end
  queue[#queue + 1] = table.concat({ ... }, SEP)
  if not sending then Pump() end
end
SP.Send = Send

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

-- You used the window yourself before going in, so it need not open at the next portal.
function SP.Handled()
  if not SP.demo and IsInGroup() and not SP.InInstance() then SamePageDB.run.handled = true end
end

function SP.NewRound(dungeon)
  SP.round = {
    id = ("%d%03d"):format(GetServerTime(), math.random(0, 999)),
    dungeon = SP.Clean(dungeon, 40),
  }
  SamePageDB.run.round = SP.round.id
  wipe(SP.answers)
  SP.reminded = nil
  SendRound()
  SP.Refresh()
end

function SP.Submit(dungeon)
  if not SP.round then SP.NewRound(dungeon) end
  local d, quests = SP.draft, {}
  for i, q in ipairs(d.quests) do quests[i] = { id = q.id, title = SP.Clean(q.title, 60) } end
  SP.Handled()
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
  SP.reminded = nil
  -- After a /reload the group sends the same check again, so keep your note and do not open for it twice.
  if SamePageDB.run.round ~= id then
    wipe(SP.draft.quests)
    SP.draft.first = nil
    SamePageDB.run.round = id
    SP.Popup()
  end
  return true
end

-- Answers can arrive in bursts in a raid, so redraw once for all of them.
local refreshing = false
local function RefreshSoon()
  if refreshing then return end
  refreshing = true
  C_Timer.After(0.2, function() refreshing = false; SP.Refresh() end)
end

local STYLES = { full = true, quick = true, any = true }
function SP.OnMessage(msg)
  local f = {}
  for part in (msg .. SEP):gmatch("(.-)" .. SEP) do f[#f + 1] = part end
  local kind = f[1]
  local guid = kind == "H" and f[2] or f[3]
  if not guid or guid == UnitGUID("player") or not InRoster(guid) then return end

  if kind == "B" then SP.OnBreak(f); return end
  if kind == "H" then
    -- One reply covers everyone who asked before it goes out. Later askers get their own.
    if (SP.round or SP.brk) and not replyPending then
      replyPending = true
      -- In a raid, spread the replies out and let one player announce the check for everyone.
      local raid, asked = IsInRaid(), GetTime()
      local wait = math.max(0.5 + math.random() * (raid and 8 or 2), lastReply + (raid and 15 or 5) - asked)
      C_Timer.After(wait, function()
        replyPending, lastReply = false, GetTime()
        SP.BreakHello()
        if not SP.round then return end
        if not raid or lastRound < asked then SendRound() end
        SendMine()
      end)
    end
    return
  end
  if not UseRound(f[2]) then return end
  if kind == "S" then
    lastRound = GetTime()
    local name = SP.Clean(f[4] or "", 40)
    if name ~= "" and name ~= SP.round.dungeon then
      SP.round.dungeon, SamePageDB.run.typed = name, nil
    end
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
  RefreshSoon()
end

local function GroupChat(text)
  if C_ChatInfo and C_ChatInfo.SendChatMessage then C_ChatInfo.SendChatMessage(text, Channel())
  else SendChatMessage(text, Channel()) end
end
SP.GroupChat = GroupChat

local PICK = " full clear or quick run? Just type 1 = full, 2 = quick, 3 = either."
-- Raids are busy, so by default the add-on says as little there as it can.
function SP.Quiet() return not SP.demo and IsInRaid() and SamePageDB.quiet ~= false end

local function PicksOpen() SP.round.asked, SP.round.picksUntil = true, GetTime() + 600 end

-- Everyone else who hasn't answered yet.
function SP.Unanswered()
  local out, me = {}, UnitGUID("player")
  for _, p in ipairs(SP.Roster()) do
    if p.guid ~= me and not SP.answers[p.guid] then out[#out + 1] = p.name end
  end
  return out
end

function SP.AskInChat(dungeon)
  local ok, why = SP.CanChat()
  if not ok then Say(why); return end
  if not SP.round then SP.NewRound(dungeon) end
  local again, left = SP.round.asked, SP.Unanswered()
  if again and #left == 0 then Say("everyone has answered."); return end
  PicksOpen()
  SP.Handled()
  if SP.Quiet() then -- one short line, and a count instead of a list of names
    GroupChat(SP.ASK_TAG .. " " .. (again and (#left .. " still to answer. ") or "") .. "1 = full, 2 = quick, 3 = either?")
  elseif again then GroupChat(SP.Clean(SP.ASK_TAG .. " " .. SP.Names(left) .. "," .. PICK, 250)) -- by name this time
  else GroupChat(SP.ASK_TAG .. PICK:gsub("^ f", " F") .. ' Short on time or new here? Add that too, like "1, 45 min, new".') end
  SP.Refresh()
end

function SP.SummaryLines()
  local r = SP.Compare(SP.Roster(), SP.answers, SP.SeenQuests())
  local lines = { "Same Page add-on result: " .. SP.Verdict(r) }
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
  local ok, why = SP.CanChat()
  if not ok then Say(why); return end
  SP.Handled()
  local lines = SP.SummaryLines()
  if SP.Quiet() then lines = { SP.Clean(lines[1] .. " " .. (lines[2] or ""), 250) } end
  for i, l in ipairs(lines) do
    C_Timer.After((i - 1) * 0.4, function() if SP.CanChat() then GroupChat(l) end end)
  end
end

local function OnGroupChat(text, guid)
  if Secret(text) or Secret(guid) then return end -- the game hides chat during boss fights
  SP.BreakChat(text, guid)
  if not SP.round then return end
  if text:sub(1, #SP.ASK_TAG) == SP.ASK_TAG or text:sub(1, #SP.OLD_TAG) == SP.OLD_TAG then
    SP.round.asked = true
    if text:find("1 = full", 1, true) then PicksOpen() end
    return
  end
  if not SP.round.asked or not guid or guid == UnitGUID("player") or not InRoster(guid) then return end
  local old = SP.answers[guid]
  if old and not old.viaChat then return end
  local a = SP.ParseChat(text, GetTime() < (SP.round.picksUntil or 0))
  if not a then return end
  if old then
    if not a.time then a.time, a.at = old.time, old.at end
    a.style = a.style or old.style
    if a.first == nil then a.first = old.first end
    if #a.quests == 0 then a.quests = old.quests end
  end
  a.viaChat, a.at = true, a.at or GetTime()
  SP.answers[guid] = a
  RefreshSoon()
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
  SP.ResetBreak()
  SP.round, SP.reminded, SP.demo = nil, nil, nil
  SamePageDB.run = { places = {} }
  wipe(SP.shared)
  wipe(SP.answers); wipe(SP.draft.quests); wipe(queue)
  SP.draft.first = nil
  SP.Refresh()
end

-- Opens the window the first time your group goes into a dungeon or raid, and not again for that dungeon
-- while you stay in the group. SamePageDB.run remembers this through deaths, relogs and /reload.
local function OnEnterDungeon()
  local name, kind = GetInstanceInfo()
  if kind ~= "party" and kind ~= "raid" or not name or name == "" or not SP.CanSend() then return end
  if SamePageDB.run.places[name] then return end
  SamePageDB.run.places[name] = true
  if not SP.IsSpire(name) then SamePageDB.run.typed = nil end -- you're there now
  wipe(SP.shared)
  if SP.round and SP.round.dungeon == "" then SP.round.dungeon = SP.Clean(name, 40) end
  local handled = SamePageDB.run.handled
  SamePageDB.run.handled = nil -- only counts for this portal, not the next dungeon
  if handled then return end
  local answered = SP.round and SP.answers[UnitGUID("player")]
  local toShare = #SP.QuestsToShare()
  if answered and toShare == 0 then return end
  SP.Popup(toShare > 0 and ("you have %d quest%s to share for %s. Type /samepage to open the window.")
    :format(toShare, toShare == 1 and "" or "s", name) or ("type /samepage to do the group check for " .. name .. "."))
end

local wasGrouped, groupSize, questTimer = false, 0, false

-- Your note, the check and the quests already shared are kept through a /reload or a quick relog.
-- Times are kept as ages, because GetTime starts over with the computer.
local function Keep()
  local run, now = SamePageDB.run, GetTime()
  run.at, run.keep = GetServerTime(), nil
  if SP.demo then return end
  local k = { who = UnitGUID("player"), size = GetNumGroupMembers(), grouped = IsInGroup() and true or false,
    draft = SP.draft, shared = SP.shared, answers = {}, reminded = SP.reminded }
  if SP.round then
    k.round = { id = SP.round.id, dungeon = SP.round.dungeon, asked = SP.round.asked,
      picks = SP.round.picksUntil and SP.round.picksUntil - now }
  end
  for guid, a in pairs(SP.answers) do
    k.answers[guid] = { time = a.time, style = a.style, first = a.first, quests = a.quests,
      viaChat = a.viaChat, age = now - (a.at or now) }
  end
  run.keep = k
end

local function Restore()
  local run = SamePageDB.run
  local k = run.keep
  run.keep = nil
  if not k then return end
  if k.who ~= UnitGUID("player") then SamePageDB.run = { places = {} }; return end -- another character
  local away, now = math.max(0, GetServerTime() - (run.at or 0)), GetTime()
  SP.draft = k.draft or SP.draft
  SP.draft.quests = SP.draft.quests or {}
  if not k.grouped then return end
  if not IsInGroup() then SP.Reset(); return end -- the group is gone
  groupSize = k.size or 0
  SP.shared, SP.reminded = k.shared or {}, k.reminded
  if not k.round or SP.round then return end
  SP.round = { id = k.round.id, dungeon = k.round.dungeon or "", asked = k.round.asked,
    picksUntil = k.round.picks and now + k.round.picks - away }
  for guid, a in pairs(k.answers or {}) do
    a.at, a.age = now - (a.age or 0) - away, nil
    a.quests = a.quests or {}
    SP.answers[guid] = a
  end
end
local ev = CreateFrame("Frame")
for _, e in ipairs({ "ADDON_LOADED", "PLAYER_ENTERING_WORLD", "GROUP_ROSTER_UPDATE",
  "CHAT_MSG_ADDON", "CHAT_MSG_PARTY", "CHAT_MSG_PARTY_LEADER", "CHAT_MSG_RAID", "CHAT_MSG_RAID_LEADER",
  "CHAT_MSG_INSTANCE_CHAT", "CHAT_MSG_INSTANCE_CHAT_LEADER", "PLAYER_REGEN_ENABLED",
  "PLAYER_REGEN_DISABLED", "ZONE_CHANGED_NEW_AREA", "QUEST_LOG_UPDATE", "UNIT_QUEST_LOG_CHANGED",
  "PLAYER_LOGOUT" }) do
  ev:RegisterEvent(e)
end
-- Looking for Group events; not every client has them.
for _, e in ipairs({ "LFG_LIST_ACTIVE_ENTRY_UPDATE", "LFG_LIST_APPLICATION_STATUS_UPDATED" }) do
  pcall(ev.RegisterEvent, ev, e)
end
ev:SetScript("OnEvent", function(_, e, ...)
  if e == "ADDON_LOADED" then
    if ... == ADDON then
      SamePageDB = SamePageDB or {}
      if SamePageDB.popup == nil then SamePageDB.popup = true end
      if SamePageDB.quiet == nil then SamePageDB.quiet = true end
      -- Forget the last group if you have been logged out for an hour.
      SP.InitMinimap()
      local run = SamePageDB.run
      if not run or not run.places or GetServerTime() - (run.at or 0) > 3600 then
        SamePageDB.run = { places = {} }
      end
      C_ChatInfo.RegisterAddonMessagePrefix(PREFIX)
      C_Timer.NewTicker(20, SP.CheckReminder)
    end
  elseif e == "CHAT_MSG_ADDON" then
    if SP.demo then return end
    local prefix, msg, channel = ...
    if Secret(prefix) or Secret(msg) or Secret(channel) then return end
    if prefix == PREFIX and (channel == "PARTY" or channel == "RAID" or channel == "INSTANCE_CHAT") then
      SP.OnMessage(msg)
    end
  elseif e:find("^CHAT_MSG_") then
    if not SP.demo then OnGroupChat((...), (select(12, ...))) end
  elseif e == "LFG_LIST_ACTIVE_ENTRY_UPDATE" then
    SP.NoteListing()
  elseif e == "LFG_LIST_APPLICATION_STATUS_UPDATED" then
    local resultID, status = ...
    if status == "inviteaccepted" then SP.NoteListing(resultID) end
  elseif e == "PLAYER_REGEN_ENABLED" then
    if SP.popupPending then SP.popupPending = nil; SP.Popup() end
    SP.BreakAfterCombat()
    SP.Refresh()
  elseif e == "PLAYER_REGEN_DISABLED" then
    SP.Refresh() -- the share button waits out the fight
  elseif e == "PLAYER_LOGOUT" then -- also fires on /reload
    Keep()
  elseif e == "ZONE_CHANGED_NEW_AREA" then
    SP.NoteZone()
  elseif e == "QUEST_LOG_UPDATE" or e == "UNIT_QUEST_LOG_CHANGED" then -- fires in bursts
    if not questTimer then
      questTimer = true
      C_Timer.After(0.5, function() questTimer = false; SP.Refresh() end)
    end
  else -- entering the world or a roster change
    if e == "PLAYER_ENTERING_WORLD" then
      SP.NoteZone()
      local login, reload = ...
      if login or reload then Restore() end
      if SP.InInstance() and not login and not reload then C_Timer.After(3, OnEnterDungeon) end
    end
    local size = GetNumGroupMembers()
    if size > groupSize then wipe(SP.shared) end -- someone new may need the quests
    groupSize = size
    local grouped = IsInGroup()
    if grouped and (not wasGrouped or e == "PLAYER_ENTERING_WORLD") then
      if SP.demo then SP.Reset() end
      Send("H", UnitGUID("player")) -- ask for any check already under way
    elseif wasGrouped and not IsInGroup() then
      SP.Reset()
    end
    wasGrouped = grouped
    SP.CheckBreak() -- the one we were waiting for may have left
    SP.Refresh()
  end
end)
