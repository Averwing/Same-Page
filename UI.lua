-- UI.lua: the window, slash commands and demo mode.
local _, SP = ...
local f
local QROWS = 6

-- A row of words where one is chosen.
local function Choices(parent, y, widths, options, key)
  local set, x = {}, 28
  for i, o in ipairs(options) do
    local b = SP.Option(parent, x, y, widths[i], o.label, function()
      SP.draft[key] = o.value
      SP.Refresh()
    end)
    b.value = o.value
    set[i] = b
    x = x + widths[i] + 2
  end
  set.key = key
  return set
end

-- Your quests, dungeon and raid quests first.
local TAGS = { [81] = "Dungeon", [62] = "Raid", [88] = "Raid", [89] = "Raid" }
function SP.MyQuests()
  local out, header = {}, ""
  if not (C_QuestLog and C_QuestLog.GetInfo) then return out end
  for i = 1, C_QuestLog.GetNumQuestLogEntries() do
    local q = C_QuestLog.GetInfo(i)
    if q and q.isHeader then header = q.title or "" end
    if q and not q.isHeader and not q.isHidden and q.questID and q.title then
      local tag = C_QuestLog.GetQuestTagInfo and C_QuestLog.GetQuestTagInfo(q.questID)
      out[#out + 1] = { id = q.questID, title = q.title, dungeon = tag and TAGS[tag.tagID] or false,
        header = header }
    end
  end
  table.sort(out, function(a, b)
    if not a.dungeon ~= not b.dungeon then return a.dungeon and true or false end
    return a.title < b.title
  end)
  return out
end

-- Remembers the last zone outside, which is where the dungeon entrance is.
function SP.NoteZone()
  if SamePageDB and not SP.InInstance() then
    local z = GetRealZoneText()
    if z and z ~= "" then SamePageDB.zone = z end
  end
end

-- The dungeon you listed your group for, or joined a group for, in Looking for Group.
local function ActivityName(ids)
  local id = ids and ids[1]
  local info = id and C_LFGList.GetActivityInfoTable(id)
  local name = info and info.fullName
  if name and name ~= "" and not (issecretvalue and issecretvalue(name)) then return name end
end

function SP.NoteListing(resultID)
  if not (C_LFGList and C_LFGList.GetActivityInfoTable and SamePageDB and SamePageDB.run) then return end
  local ok, name = pcall(function()
    local info
    if resultID then info = C_LFGList.GetSearchResultInfo(resultID)
    else info = C_LFGList.GetActiveEntryInfo and C_LFGList.GetActiveEntryInfo() end
    return info and ActivityName(info.activityIDs)
  end)
  if ok and name and name ~= SamePageDB.run.lfg then
    -- The newest word on where you're going wins, so forget what was typed or picked before.
    SamePageDB.run.lfg, SamePageDB.run.wing, SamePageDB.run.typed = name, nil, nil
    if SP.round and not SP.demo then SP.round.dungeon = SP.Clean(name, 40) end
    SP.Refresh()
  end
end

local function Listed() return SamePageDB and SamePageDB.run and SamePageDB.run.lfg or "" end

-- Only what you typed yourself, not what the add-on wrote in the box.
local function Typed() return SamePageDB and SamePageDB.run and SamePageDB.run.typed or "" end
local function RoundName() return SP.round and SP.round.dungeon or "" end

function SP.DungeonName()
  if SP.demo then return RoundName() end
  if SP.InInstance() then return (GetInstanceInfo()) end
  return Typed() ~= "" and Typed() or RoundName() ~= "" and RoundName() or Listed()
end

-- Which half of Blackrock Spire: what you typed, else your pick, else the group's check, else your listing.
function SP.Wing()
  return SP.WingIn(Typed()) or SamePageDB.run.wing or SP.WingIn(RoundName()) or SP.WingIn(Listed())
end

-- What the box says. Inside the Spire the game's own name leaves out which half it is.
local function BoxText()
  local name = SP.DungeonName() or ""
  local wing = SP.IsSpire(name) and not SP.WingIn(name) and SP.Wing()
  if wing then name = (wing == "upper" and "Upper " or "Lower ") .. name end
  return SP.Clean(name, 40)
end

local function NeedsWing() return SP.IsSpire(SP.DungeonName()) and not SP.Wing() end

-- True when everyone else in the group already has the quest.
local function EveryoneHas(id)
  if not C_QuestLog.IsUnitOnQuest then return false end
  local others = false
  for _, u in ipairs(SP.Units()) do
    others = true
    local on = C_QuestLog.IsUnitOnQuest(u, id)
    if issecretvalue and issecretvalue(on) or not on then return false end
  end
  return others
end

-- Your quests for this dungeon or raid, and any others you ticked.
-- Outside, with no name typed or one that fits no quest, it is all your dungeon and raid quests.
local function RunQuests()
  local ticked, mine, all = {}, SP.MyQuests(), {}
  for _, q in ipairs(SP.draft.quests) do ticked[q.id] = true end
  local name, wing = SP.DungeonName(), SP.Wing()
  if SP.InInstance() then return SP.ForDungeon(mine, name, SamePageDB.zone, ticked, wing) end
  if name ~= "" then
    for _, q in ipairs(SP.ForDungeon(mine, name, "", {}, wing)) do all[#all + 1] = q end
    if #all > 0 or SP.IsSpire(name) then return SP.ForDungeon(mine, name, SamePageDB.zone, ticked, wing) end
  end
  for _, q in ipairs(mine) do
    if q.dungeon or ticked[q.id] then all[#all + 1] = q end
  end
  return all
end

-- [guid] = which of those quests each player has too. The game can't list a player's quests,
-- but it answers "is this player on this quest?" even when they don't have the add-on.
function SP.SeenQuests()
  local out = {}
  if SP.demo or not IsInGroup() or not C_QuestLog.IsUnitOnQuest then return out end
  local mine = RunQuests()
  if #mine == 0 then return out end
  for _, p in ipairs(SP.Roster()) do
    local a = SP.answers[p.guid]
    if p.unit and (not a or a.viaChat) then
      local list = {}
      for _, q in ipairs(mine) do
        local on = C_QuestLog.IsUnitOnQuest(p.unit, q.id)
        if not (issecretvalue and issecretvalue(on)) and on then list[#list + 1] = { id = q.id, title = q.title } end
      end
      out[p.guid] = list
    end
  end
  return out
end

-- Quests for this dungeon that can still be offered to someone in the group.
function SP.QuestsToShare()
  local out = {}
  if SP.demo or not IsInGroup() or NeedsWing() then return out end
  for _, q in ipairs(RunQuests()) do
    if not SP.shared[q.id] and C_QuestLog.IsPushableQuest(q.id) and not EveryoneHas(q.id) then
      out[#out + 1] = q
    end
  end
  return out
end

local function SharedCount()
  local n = 0
  for _ in pairs(SP.shared) do n = n + 1 end
  return n
end

-- The game allows one shared quest per click or typed command, so each press offers the next one.
function SP.ShareNextQuest()
  -- The game blocks sharing during a fight, so don't try.
  if InCombatLockdown and InCombatLockdown() then SP.Say("you can't share quests during a fight. Click again after it."); return end
  if not IsInGroup() then SP.Say("join a party or raid to share quests."); return end
  if NeedsWing() then SP.Say("Lower or Upper Blackrock Spire? Open /samepage and pick one first."); return end
  local list = SP.QuestsToShare()
  if #list == 0 and next(SP.shared) then
    wipe(SP.shared) -- pressed again after the last one: start over
    list = SP.QuestsToShare()
  end
  local q = list[1]
  if not q then SP.Say("no quests to share right now."); return end
  local index = C_QuestLog.GetLogIndexForQuestID(q.id)
  if not index then return end
  SP.shared[q.id] = true
  SP.Handled()
  QuestLogPushQuest(index)
  local n = SharedCount()
  local total = n + #list - 1
  SP.Say(("shared quest %d of %d: %s. %s"):format(n, total, q.title, n < total
    and "Once it's accepted, click again for the next one." or "That was the last one."))
  SP.Refresh()
end

local function ToggleQuest(q)
  for i, d in ipairs(SP.draft.quests) do
    if d.id == q.id then table.remove(SP.draft.quests, i); return end
  end
  if #SP.draft.quests >= SP.MAX_QUESTS then SP.Say("pick up to " .. SP.MAX_QUESTS .. " quests."); return end
  table.insert(SP.draft.quests, { id = q.id, title = q.title })
end

-- Grab either sheet of paper to move the window. The gaps around them let clicks through.
local function Handle(x, y, w, h)
  local s = CreateFrame("Frame", nil, f)
  s:SetFrameLevel(f:GetFrameLevel())
  s:SetPoint("TOPLEFT", x, y)
  s:SetSize(w, h)
  s:EnableMouse(true)
  s:RegisterForDrag("LeftButton")
  s:SetScript("OnDragStart", function() f:StartMoving() end)
  s:SetScript("OnDragStop", function() f:StopMovingOrSizing() end)
  return s
end

local function Build()
  f = CreateFrame("Frame", "SamePageFrame", UIParent)
  f:SetSize(800, 560)
  f:SetPoint("CENTER")
  f:SetFrameStrata("HIGH")
  f:SetFrameLevel(10)
  f:SetClampedToScreen(true)
  f:SetMovable(true)
  f:Hide()
  tinsert(UISpecialFrames, "SamePageFrame") -- Escape closes it
  SP.Put(f, "pages", "BACKGROUND"):SetPoint("TOPLEFT", 0, 0)
  Handle(12, -48, 306, 436)
  local map = Handle(318, -10, 472, 538)
  map:EnableMouseWheel(true) -- scrolls through the players in a raid
  map:SetScript("OnMouseWheel", function(_, delta) f.whoPage = f.whoPage - delta; SP.Refresh() end)

  -- Your scrap of the map on the left: your answers
  SP.Text(f, 34, -56, 200, 27, SP.RED, "My note", true)
  SP.Text(f, 28, -98, 290, 16, SP.INK, "1. How long can you play?")
  f.time = Choices(f, -118, { 48, 48, 48, 54, 76 }, {
    { label = "30m", value = 30 }, { label = "60m", value = 60 }, { label = "90m", value = 90 },
    { label = "120m", value = 120 }, { label = "No limit", value = 0 } }, "time")
  SP.Text(f, 28, -152, 290, 16, SP.INK, "2. What kind of run?")
  f.style = Choices(f, -172, { 96, 96, 84 }, {
    { label = "Full clear", value = "full" }, { label = "Quick run", value = "quick" },
    { label = "Either", value = "any" } }, "style")
  f.first = SP.Check(f, 28, -207, 286, 16, function()
    SP.draft.first = not SP.draft.first
    SP.Refresh()
  end)
  f.first.text:SetText("It's my first time here")

  f.questHead = SP.Text(f, 28, -240, 220, 16, SP.INK, "")
  f.prev = SP.Button(f, 254, -236, 28, 24, "<", function() f.page = f.page - 1; SP.Refresh() end)
  f.next = SP.Button(f, 286, -236, 28, 24, ">", function() f.page = f.page + 1; SP.Refresh() end)
  f.page, f.rows = 1, {}
  for i = 1, QROWS do
    local c = SP.Check(f, 28, -264 - (i - 1) * 21, 286, 14)
    c:SetScript("OnClick", function() ToggleQuest(c.quest); SP.Refresh() end)
    f.rows[i] = c
  end
  f.noQuests = SP.Text(f, 28, -270, 286, 15, SP.FADED, "Your quest log is empty.")

  f.send = SP.Button(f, 26, -398, 290, 36, "", function()
    f.dungeon:ClearFocus()
    SP.Submit(f.dungeon:GetText())
  end, "ink", 18)
  f.ask = SP.Button(f, 26, -438, 143, 30, "Ask in chat", function() SP.AskInChat(f.dungeon:GetText()) end)
  f.ask:SetScript("OnEnter", function(b)
    GameTooltip:SetOwner(b, "ANCHOR_TOP")
    local again = SP.round and SP.round.asked
    GameTooltip:SetText(again and "Ask again" or "Ask in chat")
    GameTooltip:AddLine(again and "Asks again in " .. SP.ChatName() .. ", by name, but only the players who haven't answered."
      or "For players without the addon. It asks the question in " .. SP.ChatName() .. ". They just type 1, 2 or 3, and it's written on the page.", 1, 1, 1, true)
    GameTooltip:Show()
  end)
  f.ask:SetScript("OnLeave", function() GameTooltip:Hide() end)
  f.new = SP.Button(f, 173, -438, 143, 30, "New check", function()
    if SP.demo then SP.Reset(); return end
    wipe(SP.draft.quests)
    SP.draft.first = nil
    SP.NewRound(f.dungeon:GetText())
  end)

  local function Tip(b, title, line)
    b:SetScript("OnEnter", function()
      GameTooltip:SetOwner(b, "ANCHOR_TOP")
      GameTooltip:SetText(title)
      GameTooltip:AddLine(line, 1, 1, 1, true)
      GameTooltip:Show()
    end)
    b:SetScript("OnLeave", function() GameTooltip:Hide() end)
  end
  Tip(f.new, "New check", "Clears everyone's answers and starts again.")
  f.quiet = SP.Check(f, 344, -446, 240, 14, function()
    SamePageDB.quiet = not SamePageDB.quiet
    SP.Refresh()
  end)
  f.quiet.text:SetText("Keep raid chat short")
  Tip(f.quiet, "Keep raid chat short", "In raids, questions and results are one short line, and a break is only announced when it starts.")

  -- The page everyone shares
  SP.Text(f, 380, -20, 200, 40, SP.SEPIA, "Same Page", true)
  local close = CreateFrame("Button", nil, f)
  close:SetSize(26, 26)
  close:SetPoint("TOPLEFT", 756, -18)
  SP.Put(close, "x", "ARTWORK", 20):SetPoint("CENTER", 0, 0)
  local hl = SP.Put(close, "x", "HIGHLIGHT", 24)
  hl:SetPoint("CENTER", 0, 0)
  close:SetScript("OnClick", function() f:Hide() end)
  f.stamp = SP.Put(f, "st_ok", "OVERLAY")
  f.stamp:SetPoint("TOPLEFT", 578, -14)

  f.place = SP.Text(f, 380, -73, 72, 17, SP.INK, "")
  f.dungeon = CreateFrame("EditBox", nil, f)
  f.dungeon:SetSize(308, 24)
  f.dungeon:SetPoint("TOPLEFT", 452, -69)
  f.dungeon:SetFontObject(SP.Font(18, SP.SEPIA))
  f.dungeon:SetTextInsets(4, 4, 0, 0)
  f.dungeon:SetAutoFocus(false)
  f.dungeon:SetMaxLetters(40)
  f.dungeon:SetScript("OnEnterPressed", f.dungeon.ClearFocus)
  f.dungeon:SetScript("OnEscapePressed", f.dungeon.ClearFocus)

  Handle(4, -486, 304, 88)
  SP.BuildMascot(f)
  f.dungeon:SetScript("OnTextChanged", function(box, byYou) -- the page follows as you type
    if byYou and not SP.demo then
      local text = box:GetText()
      SamePageDB.run.typed = text ~= "" and text or nil
      SP.Refresh()
    end
    SP.ShowMascot(f)
  end)
  f.dungeon:SetScript("OnEditFocusLost", function() SP.Refresh() end)

  -- Each player is a stop on the trail
  f.people, f.whoPage = {}, 1
  for i = 1, 5 do
    local y = -105 - (i - 1) * 36
    local p = { icon = SP.Put(f, "dots", "ARTWORK", 24) }
    p.icon:SetPoint("TOPLEFT", 344, y - 4)
    p.name = SP.Text(f, 380, y + 1, 396, 17, SP.INKS[i])
    p.info = SP.Text(f, 380, y - 19, 396, 15, SP.INK)
    p.name:SetWordWrap(false)
    p.info:SetWordWrap(false)
    f.people[i] = p
  end
  -- A raid does not fit on one page, so these turn to the next five players.
  f.whoText = SP.Text(f, 560, -106, 152, 14, SP.FADED, "")
  f.whoText:SetJustifyH("RIGHT")
  f.whoPrev = SP.Button(f, 720, -102, 26, 22, "<", function() f.whoPage = f.whoPage - 1; SP.Refresh() end)
  f.whoNext = SP.Button(f, 750, -102, 26, 22, ">", function() f.whoPage = f.whoPage + 1; SP.Refresh() end)
  f.verdict = SP.Text(f, 380, -283, 396, 24, SP.FADED, "", true)
  f.verdict:SetWordWrap(false)
  f.detail = SP.Text(f, 380, -308, 396, 14, SP.INK)
  f.detail:SetSpacing(4)
  f.shareQuests = SP.Button(f, 340, -470, 436, 32, "", SP.ShareNextQuest, "ink", 17)
  f.share = SP.Button(f, 340, -504, 290, 28, "", SP.ShareResult)
  -- These take the share button's place until it is known which half of the Spire you mean.
  local function PickWing(x, text, wing)
    return SP.Button(f, x, -470, 216, 32, text, function() SamePageDB.run.wing = wing; SP.Refresh() end, "ink", 16)
  end
  f.lower = PickWing(340, "Lower Spire quests", "lower")
  f.upper = PickWing(560, "Upper Spire quests", "upper")
  f.rest = SP.Button(f, 636, -504, 140, 28, "Take a break", function() SP.ShowBreak() end)
end

local function Short(s) return #s > 32 and SP.Clean(s, 30) .. "..." or s end
local function QuestCount(n) return (n == 0 and "no" or n) .. (n == 1 and " quest" or " quests") end

local TITLES = { ok = "GREEN", wait = "FADED", clash = "RED" }
local function Verdict(text, kind)
  f.verdict:SetText(text)
  f.verdict:SetTextColor(unpack(SP[TITLES[kind]]))
  f.stamp:SetShown(kind ~= "wait")
  if kind ~= "wait" then SP.Art(f.stamp, "st_" .. kind) end
end

function SP.Refresh()
  if not f or not f:IsShown() then return end
  for _, set in ipairs({ f.time, f.style }) do
    for _, b in ipairs(set) do b.Circle(SP.draft[set.key] == b.value) end
  end
  f.first.Tick(SP.draft.first)
  f.quiet.Tick(SamePageDB.quiet)
  if not f.dungeon:HasFocus() and f.dungeon:GetText() ~= BoxText() then f.dungeon:SetText(BoxText()) end

  SP.ShowMascot(f)
  f.ask:SetText(SP.round and SP.round.asked and "Ask again" or "Ask in chat")

  -- With a dungeon known, the list holds only its quests (and any you ticked).
  local named = SP.DungeonName() ~= ""
  local quests = named and RunQuests() or SP.MyQuests()
  f.noQuests:SetText(named and "No quests for this dungeon." or "Your quest log is empty.")
  local pages = math.max(1, math.ceil(#quests / QROWS))
  f.page = math.max(1, math.min(f.page, pages))
  f.prev:SetShown(f.page > 1)
  f.next:SetShown(f.page < pages)
  f.questHead:SetText(("3. Quests you need (%d/%d)"):format(#SP.draft.quests, SP.MAX_QUESTS))
  f.noQuests:SetShown(#quests == 0)
  for i, row in ipairs(f.rows) do
    local q = quests[(f.page - 1) * QROWS + i]
    row.quest = q
    row:SetShown(q ~= nil)
    row.text:SetText(q and ((q.dungeon and "|cff8f1a0a[" .. q.dungeon .. "]|r " or "")
      .. (SP.shared[q.id] and "|cff215221(shared)|r " or "") .. q.title) or "")
    local on = false
    if q then for _, d in ipairs(SP.draft.quests) do on = on or d.id == q.id end end
    row.Tick(on)
  end

  f.send.Enable2(SP.draft.time ~= nil and SP.draft.style ~= nil)
  local mine = SP.round and SP.answers[UnitGUID("player")]
  f.send:SetText(SP.draft.time == nil and "First pick a time (step 1)"
    or SP.draft.style == nil and "Now pick a run (step 2)"
    or mine and "Update my answers" or "4. Send my answers")

  local roster = SP.Roster()
  local seen = SP.SeenQuests()
  local r = SP.Compare(roster, SP.answers, seen)
  if not SP.round then
    Verdict("Fill in your note to begin", "wait")
  else
    local text, kind = SP.Verdict(r)
    if kind == "wait" then text = ("Waiting for %d answer%s"):format(#r.waiting, #r.waiting == 1 and "" or "s") end
    Verdict(text, kind)
  end
  -- In a raid, players who have answered come first.
  local show, later = {}, {}
  for _, p in ipairs(roster) do
    local list = (#roster <= #f.people or SP.answers[p.guid]) and show or later
    list[#list + 1] = p
  end
  for _, p in ipairs(later) do show[#show + 1] = p end
  local whoPages = math.max(1, math.ceil(#show / #f.people))
  f.whoPage = math.max(1, math.min(f.whoPage, whoPages))
  local from = (f.whoPage - 1) * #f.people
  f.whoText:SetText(whoPages > 1 and ("%d-%d of %d"):format(from + 1, math.min(from + #f.people, #show), #show) or "")
  f.whoPrev:SetShown(f.whoPage > 1)
  f.whoNext:SetShown(f.whoPage < whoPages)
  for i, row in ipairs(f.people) do
    local p = show[from + i]
    local a = p and SP.answers[p.guid]
    row.icon:SetShown(p ~= nil)
    row.name:SetText(p and p.name or "")
    if not p then row.info:SetText("")
    elseif not a then
      SP.Art(row.icon, "dots")
      local n = #SP.QuestsOf(nil, seen[p.guid])
      row.info:SetText("|cff614221hasn't written anything yet" .. (n > 0 and "  -  " .. QuestCount(n) or "") .. "|r")
    else
      SP.Art(row.icon, "yes")
      local n = #SP.QuestsOf(a, seen[p.guid])
      -- someone who only typed 1, 2 or 3 gave no time, so leave it out
      row.info:SetText((a.time and SP.TimeText(a.time) or "") .. (a.time and a.style and "  -  " or "") .. (a.style and SP.StyleText(a.style) or "")
        -- no quests found for someone who answered in chat only means we don't know
        .. ((n > 0 or not a.viaChat) and "  -  " .. QuestCount(n) or "")
        .. (a.first and (a.time or a.style) and "  -  " or "") .. (a.first and "|cff14335cFirst time|r" or "") .. (a.viaChat and "  (chat)" or ""))
    end
  end
  local lines = {}
  for _, c in ipairs(r.clashes) do lines[#lines + 1] = "|cff8f1a0a" .. c .. "|r" end
  for _, n in ipairs(r.notes) do lines[#lines + 1] = "|cff14335c" .. n .. "|r" end
  -- List as many quests as the page has room for.
  local top = #lines
  for most = math.min(#r.quests, 6), 0, -1 do
    for i = #lines, top + 1, -1 do lines[i] = nil end
    if #r.quests > 0 then
      lines[#lines + 1] = most == 0 and ("|cff215221Quests needed: %d|r"):format(#r.quests) or "|cff215221Quests needed|r"
      for i = 1, most do lines[#lines + 1] = r.quests[i].title .. ": " .. SP.Names(r.quests[i].who) end
      if most > 0 and #r.quests > most then lines[#lines + 1] = "and " .. (#r.quests - most) .. " more" end
    end
    f.detail:SetText(table.concat(lines, "\n"))
    if (f.detail:GetStringHeight() or 0) <= 134 then break end
  end
  local place = SP.InRaid() and "raid" or "dungeon"
  f.place:SetText(place == "raid" and "Raid:" or "Dungeon:")
  local some = #r.quests > 0 or #r.waiting < #roster
  f.share:SetText(not IsInGroup() and not SP.demo and "Join a group to share the result"
    or some and "Post result in " .. SP.ChatName() or "No answers to share yet")
  f.share.Enable2(some and (IsInGroup() or SP.demo ~= nil))
  f.rest:SetText(SP.brk and "Show the break" or "Take a break")
  f.rest.Enable2(IsInGroup() or SP.demo ~= nil)
  local pick = IsInGroup() and not SP.demo and NeedsWing() or false
  f.lower:SetShown(pick)
  f.upper:SetShown(pick)
  f.shareQuests:SetShown(not pick)
  local toShare, n = SP.QuestsToShare(), SharedCount()
  local left = #toShare
  local fighting = InCombatLockdown and InCombatLockdown()
  f.shareQuests.Enable2(not fighting and (left > 0 or next(SP.shared) ~= nil))
  f.shareQuests:SetText(fighting and "Share quests after the fight" or not IsInGroup() and "Join a group to share quests" or left > 0
    and ("Share quest %d of %d: %s"):format(n + 1, n + left, Short(toShare[1].title))
    or n > 0 and ("All %d shared. Click to go again"):format(n) or ("No %s quests to share"):format(place))
end

function SP.Show()
  if not f then Build() end
  if not f:IsShown() or SP.demo then f.whoPage = 1 end
  f:Show()
  SP.Refresh()
end

function SamePage_Toggle()
  if f and f:IsShown() then f:Hide() else SP.Show() end
end

function SP.Popup(note)
  if not SamePageDB.popup then SP.Say(note or "your group started a check. Type /samepage to answer."); return end
  if InCombatLockdown() then SP.popupPending = true; return end
  SP.Show()
end

function SP.TogglePopup()
  SamePageDB.popup = not SamePageDB.popup
  SP.Say("opening by itself is now " .. (SamePageDB.popup and "on." or "off."))
end

function SP.InRaid() return SP.demo and #SP.demo > 5 or not SP.demo and IsInRaid() end

function SP.Demo(raid)
  if IsInGroup() then SP.Say("leave your group to try the demo."); return end
  SP.Reset()
  local me = UnitGUID("player")
  SP.demo = { { guid = me, name = UnitName("player") }, { guid = "d1", name = "Tank Example" },
    { guid = "d2", name = "Healer Example" }, { guid = "d3", name = "Mage Example" }, { guid = "d4", name = "Rogue Example" } }
  SP.round = { id = "0000000000000", dungeon = "The Deadmines" }
  local now = GetTime()
  local vc = { id = 1, title = "The Defias Brotherhood" }
  SP.answers.d1 = { time = 60, style = "quick", first = false, quests = {}, at = now }
  SP.answers.d2 = { time = 0, style = "any", first = true, quests = { vc }, at = now }
  SP.answers.d3 = { time = 120, style = "full", first = false, quests = { vc, { id = 2, title = "Red Silk Bandanas" } }, at = now }
  SP.answers.d4 = { time = 30, style = "any", first = false, quests = {}, at = now, viaChat = true }
  if raid then
    SP.round.dungeon = "Molten Core"
    for i = 6, 25 do
      SP.demo[i] = { guid = "d" .. i, name = "Raider " .. i }
      if i % 3 > 0 then
        SP.answers["d" .. i] = { time = i % 4 == 0 and 90 or 120, style = i % 5 == 0 and "any" or "full", first = i % 7 == 0,
          quests = {}, at = now, viaChat = i % 2 == 0 }
      end
    end
  end
  SP.Show()
  SP.Say("demo group loaded. Nothing is sent. Press New check to leave the demo.")
end

SLASH_SAMEPAGE1, SLASH_SAMEPAGE2 = "/samepage", "/spg"
SlashCmdList.SAMEPAGE = function(msg)
  msg = (msg or ""):lower():match("^%s*(.-)%s*$")
  if msg == "demo" then SP.Demo()
  elseif msg == "demo raid" then SP.Demo(true)
  elseif msg == "quests" then SP.ShareNextQuest()
  elseif msg == "back" then SP.ImBack(true)
  elseif msg:find("^break") then
    local m = tonumber(msg:match("^break%s+(%d+)$"))
    SP.ShowBreak(m and math.max(1, math.min(60, m)))
  elseif msg == "popup" then
    SP.TogglePopup()
  elseif msg == "quiet" then
    SamePageDB.quiet = not SamePageDB.quiet
    SP.Say("short raid chat is now " .. (SamePageDB.quiet and "on." or "off."))
    SP.Refresh()
  elseif msg == "minimap" then SP.ToggleMinimap()
  elseif msg == "help" then SP.Say("/samepage opens the window. /samepage quests shares your next quest for this dungeon. /samepage break suggests a break. /samepage demo or /samepage demo raid shows an example. /samepage popup turns auto-open on or off. /samepage quiet turns short raid chat on or off. /samepage minimap hides or shows the minimap button.")
  else SamePage_Toggle() end
end
