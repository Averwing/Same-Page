-- UI.lua: the window, slash commands and demo mode.
local _, SP = ...
local f
local COLORS = { ok = { 0.4, 1, 0.4 }, wait = { 1, 0.82, 0 }, clash = { 1, 0.45, 0.35 } }
local QROWS = 6

local function Text(parent, font, x, y, w, str)
  local t = parent:CreateFontString(nil, "OVERLAY", font)
  t:SetPoint("TOPLEFT", x, y)
  t:SetWidth(w)
  t:SetJustifyH("LEFT")
  t:SetJustifyV("TOP")
  t:SetText(str or "")
  return t
end

local function Button(parent, x, y, w, label, click)
  local b = CreateFrame("Button", nil, parent, "UIPanelButtonTemplate")
  b:SetSize(w, 22)
  b:SetPoint("TOPLEFT", x, y)
  b:SetText(label)
  b:SetScript("OnClick", click)
  return b
end

-- A row of buttons where one is chosen.
local function Choices(parent, y, widths, options, key)
  local set, x = {}, 16
  for i, o in ipairs(options) do
    local b = Button(parent, x, y, widths[i], o.label, function()
      SP.draft[key] = o.value
      SP.Refresh()
    end)
    b.value = o.value
    set[i] = b
    x = x + widths[i] + 3
  end
  set.key = key
  return set
end

-- Your quests, dungeon quests first.
function SP.MyQuests()
  local out, header = {}, ""
  if not (C_QuestLog and C_QuestLog.GetInfo) then return out end
  for i = 1, C_QuestLog.GetNumQuestLogEntries() do
    local q = C_QuestLog.GetInfo(i)
    if q and q.isHeader then header = q.title or "" end
    if q and not q.isHeader and not q.isHidden and q.questID and q.title then
      local tag = C_QuestLog.GetQuestTagInfo and C_QuestLog.GetQuestTagInfo(q.questID)
      out[#out + 1] = { id = q.questID, title = q.title, dungeon = tag and tag.tagID == 81 or false,
        header = header }
    end
  end
  table.sort(out, function(a, b)
    if a.dungeon ~= b.dungeon then return a.dungeon end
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

function SP.DungeonName()
  if SP.InInstance() then return (GetInstanceInfo()) end
  local typed = f and f.dungeon:GetText() or ""
  return typed ~= "" and typed or SP.round and SP.round.dungeon or ""
end

-- True when everyone else in the party already has the quest.
local function EveryoneHas(id)
  if not C_QuestLog.IsUnitOnQuest then return false end
  local others = false
  for i = 1, 4 do
    local u = "party" .. i
    if UnitExists(u) then
      others = true
      local on = C_QuestLog.IsUnitOnQuest(u, id)
      if issecretvalue and issecretvalue(on) or not on then return false end
    end
  end
  return others
end

-- Quests for this dungeon that can still be offered to someone in the party.
function SP.QuestsToShare()
  local out, ticked, name = {}, {}, SP.DungeonName()
  if SP.demo or not IsInGroup() or IsInRaid() or name == "" then return out end
  for _, q in ipairs(SP.draft.quests) do ticked[q.id] = true end
  for _, q in ipairs(SP.ForDungeon(SP.MyQuests(), name, SamePageDB.zone, ticked)) do
    if not SP.shared[q.id] and C_QuestLog.IsPushableQuest(q.id) and not EveryoneHas(q.id) then
      out[#out + 1] = q
    end
  end
  return out
end

-- The game allows one shared quest per click or typed command, so each press offers the next one.
function SP.ShareNextQuest()
  if not IsInGroup() or IsInRaid() then SP.Say("join a party to share quests."); return end
  if SP.DungeonName() == "" then SP.Say("type the dungeon name first, or go inside."); return end
  local list = SP.QuestsToShare()
  if #list == 0 and next(SP.shared) then
    wipe(SP.shared) -- pressed again after the last one: start over
    list = SP.QuestsToShare()
  end
  local q = list[1]
  if not q then SP.Say("no quests to share for " .. SP.DungeonName() .. "."); return end
  local index = C_QuestLog.GetLogIndexForQuestID(q.id)
  if not index then return end
  SP.shared[q.id] = true
  QuestLogPushQuest(index)
  SP.Say(("shared %s. %s"):format(q.title, #list > 1 and (#list - 1) .. " left, press again for the next one." or "That was the last one."))
  SP.Refresh()
end

local function ToggleQuest(q)
  for i, d in ipairs(SP.draft.quests) do
    if d.id == q.id then table.remove(SP.draft.quests, i); return end
  end
  if #SP.draft.quests >= SP.MAX_QUESTS then SP.Say("pick up to " .. SP.MAX_QUESTS .. " quests."); return end
  table.insert(SP.draft.quests, { id = q.id, title = q.title })
end

local function Build()
  f = CreateFrame("Frame", "SamePageFrame", UIParent, "BasicFrameTemplateWithInset")
  f:SetSize(680, 496)
  f:SetPoint("CENTER")
  f:SetFrameStrata("HIGH")
  f:SetClampedToScreen(true)
  f:SetMovable(true)
  f:EnableMouse(true)
  f:RegisterForDrag("LeftButton")
  f:SetScript("OnDragStart", f.StartMoving)
  f:SetScript("OnDragStop", f.StopMovingOrSizing)
  f:Hide()
  tinsert(UISpecialFrames, "SamePageFrame") -- Escape closes it
  local title = f:CreateFontString(nil, "OVERLAY", "GameFontHighlight")
  title:SetPoint("TOP", 0, -5)
  title:SetText("Same Page")

  -- Left: your answers
  Text(f, "GameFontNormal", 16, -34, 90, "Dungeon")
  f.dungeon = CreateFrame("EditBox", nil, f, "InputBoxTemplate")
  f.dungeon:SetSize(218, 20)
  f.dungeon:SetPoint("TOPLEFT", 90, -30)
  f.dungeon:SetAutoFocus(false)
  f.dungeon:SetMaxLetters(40)
  f.dungeon:SetScript("OnEnterPressed", f.dungeon.ClearFocus)
  f.dungeon:SetScript("OnEscapePressed", f.dungeon.ClearFocus)

  Text(f, "GameFontNormal", 16, -62, 290, "How long do you have?")
  f.time = Choices(f, -78, { 50, 50, 50, 54, 76 }, {
    { label = "30m", value = 30 }, { label = "60m", value = 60 }, { label = "90m", value = 90 },
    { label = "120m", value = 120 }, { label = "No limit", value = 0 } }, "time")
  Text(f, "GameFontNormal", 16, -110, 290, "What kind of run?")
  f.style = Choices(f, -126, { 96, 96, 94 }, {
    { label = "Full clear", value = "full" }, { label = "Quick run", value = "quick" },
    { label = "Either", value = "any" } }, "style")

  f.first = CreateFrame("CheckButton", nil, f, "UICheckButtonTemplate")
  f.first:SetSize(24, 24)
  f.first:SetPoint("TOPLEFT", 14, -156)
  f.first:SetScript("OnClick", function(b) SP.draft.first = b:GetChecked() and true or false end)
  Text(f, "GameFontHighlight", 42, -161, 260, "It's my first time here")

  f.questHead = Text(f, "GameFontNormal", 16, -190, 200, "")
  f.prev = Button(f, 244, -185, 30, "<", function() f.page = f.page - 1; SP.Refresh() end)
  f.next = Button(f, 276, -185, 30, ">", function() f.page = f.page + 1; SP.Refresh() end)
  f.page, f.rows = 1, {}
  for i = 1, QROWS do
    local c = CreateFrame("CheckButton", nil, f, "UICheckButtonTemplate")
    c:SetSize(22, 22)
    c:SetPoint("TOPLEFT", 14, -208 - (i - 1) * 24)
    c.text = Text(f, "GameFontHighlightSmall", 40, -213 - (i - 1) * 24, 268, "")
    c.text:SetWordWrap(false)
    c:SetScript("OnClick", function(b) ToggleQuest(b.quest); SP.Refresh() end)
    f.rows[i] = c
  end
  f.noQuests = Text(f, "GameFontDisable", 18, -214, 280, "Your quest log is empty.")

  f.send = Button(f, 16, -364, 292, "Send my answers", function()
    if IsInRaid() then SP.Say("this works in parties of five, not raids."); return end
    f.dungeon:ClearFocus()
    SP.Submit(f.dungeon:GetText())
  end)
  f.ask = Button(f, 16, -390, 144, "Ask in chat", function() SP.AskInChat(f.dungeon:GetText()) end)
  f.new = Button(f, 164, -390, 144, "Start over", function()
    if SP.demo then SP.Reset(); return end
    wipe(SP.draft.quests)
    SP.draft.first = nil
    SP.NewRound(f.dungeon:GetText())
  end)
  Text(f, "GameFontDisableSmall", 16, -420, 292,
    "Someone doesn't have the addon? Press Ask in chat. Their party chat replies show up here.")

  -- Right: the group
  f.verdict = Text(f, "GameFontNormalLarge", 330, -34, 330, "")
  f.people = {}
  for i = 1, 5 do
    local y = -66 - (i - 1) * 34
    f.people[i] = { name = Text(f, "GameFontNormal", 330, y, 330, ""),
      info = Text(f, "GameFontHighlightSmall", 330, y - 15, 330, "") }
    f.people[i].name:SetWordWrap(false)
    f.people[i].info:SetWordWrap(false)
  end
  f.detail = Text(f, "GameFontHighlightSmall", 330, -242, 330, "")
  f.detail:SetHeight(176)
  f.detail:SetSpacing(3)
  f.shareQuests = Button(f, 330, -430, 330, "Share dungeon quests", SP.ShareNextQuest)
  f.share = Button(f, 330, -456, 330, "Share result in party chat", SP.ShareResult)
end

function SP.Refresh()
  if not f or not f:IsShown() then return end
  for _, set in ipairs({ f.time, f.style }) do
    for _, b in ipairs(set) do
      if SP.draft[set.key] == b.value then b:LockHighlight() else b:UnlockHighlight() end
    end
  end
  f.first:SetChecked(SP.draft.first and true or false)
  if SP.round and SP.round.dungeon ~= "" and not f.dungeon:HasFocus() then
    f.dungeon:SetText(SP.round.dungeon)
  elseif f.dungeon:GetText() == "" and SP.InInstance() and not f.dungeon:HasFocus() then
    f.dungeon:SetText(SP.Clean((GetInstanceInfo()), 40))
  end

  local quests = SP.MyQuests()
  local pages = math.max(1, math.ceil(#quests / QROWS))
  f.page = math.max(1, math.min(f.page, pages))
  f.prev:SetEnabled(f.page > 1)
  f.next:SetEnabled(f.page < pages)
  f.questHead:SetText(("Quests you need (%d/%d)"):format(#SP.draft.quests, SP.MAX_QUESTS))
  f.noQuests:SetShown(#quests == 0)
  for i, row in ipairs(f.rows) do
    local q = quests[(f.page - 1) * QROWS + i]
    row.quest = q
    row:SetShown(q ~= nil)
    row.text:SetText(q and ((q.dungeon and "|cffffd100[Dungeon]|r " or "") .. q.title) or "")
    local on = false
    if q then for _, d in ipairs(SP.draft.quests) do on = on or d.id == q.id end end
    row:SetChecked(on)
  end

  f.send:SetEnabled(SP.draft.time ~= nil and SP.draft.style ~= nil)
  local mine = SP.round and SP.answers[UnitGUID("player")]
  f.send:SetText(SP.draft.time == nil and "Pick how long you have first"
    or SP.draft.style == nil and "Pick a kind of run first"
    or mine and "Update my answers" or "Send my answers")

  local roster = SP.Roster()
  local r = SP.Compare(roster, SP.answers)
  if not SP.round then
    f.verdict:SetText("Fill in your side to begin")
    f.verdict:SetTextColor(1, 0.82, 0)
  else
    local text, kind = SP.Verdict(r)
    -- a long list of names would run into the rows below
    if kind == "wait" and #r.waiting > 2 then text = "Waiting for " .. #r.waiting .. " answers" end
    f.verdict:SetText(text)
    f.verdict:SetTextColor(unpack(COLORS[kind]))
  end
  for i, row in ipairs(f.people) do
    local p = roster[i]
    local a = p and SP.answers[p.guid]
    row.name:SetText(p and p.name or "")
    if not p then row.info:SetText("")
    elseif not a then row.info:SetText("|cff888888No answer yet|r")
    else
      row.info:SetText(table.concat({ SP.TimeText(a.time), SP.StyleText(a.style),
        #a.quests .. (#a.quests == 1 and " quest" or " quests") }, "  -  ")
        .. (a.first and "  -  |cff66ccffFirst time|r" or "") .. (a.viaChat and "  |cff888888(chat)|r" or ""))
    end
  end
  local lines = {}
  for _, c in ipairs(r.clashes) do lines[#lines + 1] = "|cffff7359" .. c .. "|r" end
  for _, n in ipairs(r.notes) do lines[#lines + 1] = "|cff66ccff" .. n .. "|r" end
  if #r.quests > 0 then
    lines[#lines + 1] = "|cffffd100Quests needed|r"
    for i = 1, math.min(5, #r.quests) do
      lines[#lines + 1] = r.quests[i].title .. ": " .. SP.Names(r.quests[i].who)
    end
    if #r.quests > 5 then lines[#lines + 1] = "and " .. (#r.quests - 5) .. " more" end
  end
  f.detail:SetText(table.concat(lines, "\n"))
  f.share:SetEnabled(SP.round ~= nil)
  local left = #SP.QuestsToShare()
  f.shareQuests:SetEnabled(left > 0 or next(SP.shared) ~= nil)
  f.shareQuests:SetText(left > 0 and ("Share next dungeon quest (%d left)"):format(left)
    or next(SP.shared) and "Share dungeon quests again" or "No dungeon quests to share")
end

function SP.Show()
  if not f then Build() end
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

function SP.Demo()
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
  SP.Show()
  SP.Say("demo group loaded. Nothing is sent. Press Start over to leave the demo.")
end

SLASH_SAMEPAGE1, SLASH_SAMEPAGE2 = "/samepage", "/spg"
SlashCmdList.SAMEPAGE = function(msg)
  msg = (msg or ""):lower():match("^%s*(.-)%s*$")
  if msg == "demo" then SP.Demo()
  elseif msg == "quests" then SP.ShareNextQuest()
  elseif msg == "popup" then
    SamePageDB.popup = not SamePageDB.popup
    SP.Say("opening by itself is now " .. (SamePageDB.popup and "on." or "off."))
  elseif msg == "help" then SP.Say("/samepage opens the window. /samepage quests shares your next quest for this dungeon. /samepage demo shows an example. /samepage popup turns auto-open on or off.")
  else SamePage_Toggle() end
end
