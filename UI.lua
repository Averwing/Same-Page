-- UI.lua: the window, slash commands and demo mode.
local _, SP = ...
local f
local QROWS = 6

-- A row of buttons where one is chosen.
local function Choices(parent, y, widths, options, key)
  local set, x = {}, 42
  for i, o in ipairs(options) do
    local b = SP.Button(parent, x, y, widths[i], 28, o.label, function()
      SP.draft[key] = o.value
      SP.Refresh()
    end, "lite")
    b.value = o.value
    set[i] = b
    x = x + widths[i] + 4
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
  f = CreateFrame("Frame", "SamePageFrame", UIParent)
  f:SetSize(820, 560)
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
  SP.Put(f, "Book", "BACKGROUND"):SetPoint("TOPLEFT", 0, 0)
  local title = SP.Text(f, 270, -11, 280, 22, SP.GOLD, "Same Page", true)
  title:SetJustifyH("CENTER")
  title:SetShadowColor(0, 0, 0, 1)
  title:SetShadowOffset(1, -1)
  SP.Button(f, 782, -8, 30, 30, "X", function() f:Hide() end, "btn", 14)

  -- Left page: your answers
  SP.Text(f, 42, -57, 344, 22, SP.RED, "Your answers", true):SetJustifyH("CENTER")
  SP.Text(f, 42, -113, 74, 14, SP.INK, "Dungeon")
  f.dungeon = CreateFrame("EditBox", nil, f)
  SP.Nine(f.dungeon, "input", 8)
  f.dungeon:SetSize(268, 28)
  f.dungeon:SetPoint("TOPLEFT", 118, -106)
  f.dungeon:SetFontObject(SP.Font(14, SP.INK))
  f.dungeon:SetTextInsets(9, 9, 0, 0)
  f.dungeon:SetAutoFocus(false)
  f.dungeon:SetMaxLetters(40)
  f.dungeon:SetScript("OnEnterPressed", f.dungeon.ClearFocus)
  f.dungeon:SetScript("OnEscapePressed", f.dungeon.ClearFocus)

  SP.Text(f, 42, -144, 344, 14, SP.INK, "How long do you have?")
  f.time = Choices(f, -162, { 60, 60, 60, 64, 84 }, {
    { label = "30m", value = 30 }, { label = "60m", value = 60 }, { label = "90m", value = 90 },
    { label = "120m", value = 120 }, { label = "No limit", value = 0 } }, "time")
  SP.Text(f, 42, -200, 344, 14, SP.INK, "What kind of run?")
  f.style = Choices(f, -218, { 112, 112, 112 }, {
    { label = "Full clear", value = "full" }, { label = "Quick run", value = "quick" },
    { label = "Either", value = "any" } }, "style")
  f.first = SP.Check(f, 42, -254, 344, 14, function()
    SP.draft.first = not SP.draft.first
    SP.Refresh()
  end)
  f.first.text:SetText("It's my first time here")

  f.questHead = SP.Text(f, 42, -288, 270, 14, SP.INK, "")
  f.prev = SP.Button(f, 326, -283, 28, 24, "<", function() f.page = f.page - 1; SP.Refresh() end)
  f.next = SP.Button(f, 358, -283, 28, 24, ">", function() f.page = f.page + 1; SP.Refresh() end)
  f.page, f.rows = 1, {}
  for i = 1, QROWS do
    local c = SP.Check(f, 42, -310 - (i - 1) * 22, 344, 12)
    c:SetScript("OnClick", function() ToggleQuest(c.quest); SP.Refresh() end)
    f.rows[i] = c
  end
  f.noQuests = SP.Text(f, 42, -316, 344, 13, SP.BROWN, "Your quest log is empty.")

  f.send = SP.Button(f, 42, -447, 344, 32, "", function()
    if IsInRaid() then SP.Say("this works in parties of five, not raids."); return end
    f.dungeon:ClearFocus()
    SP.Submit(f.dungeon:GetText())
  end, "green", 15)
  f.ask = SP.Button(f, 42, -482, 170, 28, "Ask in chat", function() SP.AskInChat(f.dungeon:GetText()) end)
  f.ask:SetScript("OnEnter", function(b)
    GameTooltip:SetOwner(b, "ANCHOR_TOP")
    GameTooltip:SetText("Ask in chat")
    GameTooltip:AddLine("For players without the addon. It asks the question in party chat, and their replies show up on the right page.", 1, 1, 1, true)
    GameTooltip:Show()
  end)
  f.ask:SetScript("OnLeave", function() GameTooltip:Hide() end)
  f.new = SP.Button(f, 216, -482, 170, 28, "Start over", function()
    if SP.demo then SP.Reset(); return end
    wipe(SP.draft.quests)
    SP.draft.first = nil
    SP.NewRound(f.dungeon:GetText())
  end)

  -- Right page: the party
  f.verdict = SP.Text(f, 434, -58, 344, 20, SP.RED, "", true)
  f.verdict:SetJustifyH("CENTER")
  f.verdict:SetWordWrap(false)
  f.people = {}
  for i = 1, 5 do
    local y = -104 - (i - 1) * 35
    local p = { icon = SP.Put(f, "wait", "ARTWORK", 26) }
    p.icon:SetPoint("TOPLEFT", 434, y - 2)
    p.name = SP.Text(f, 468, y, 310, 15, SP.INK)
    p.info = SP.Text(f, 468, y - 17, 310, 12, SP.BROWN)
    p.name:SetWordWrap(false)
    p.info:SetWordWrap(false)
    f.people[i] = p
  end
  f.detail = SP.Text(f, 434, -284, 344, 12, SP.INK)
  f.detail:SetSpacing(3)
  f.shareQuests = SP.Button(f, 434, -447, 344, 32, "", SP.ShareNextQuest, "green", 14)
  f.share = SP.Button(f, 434, -482, 344, 28, "Share result in party chat", SP.ShareResult)
end

local TITLES = { ok = "GREEN", wait = "BROWN", clash = "RED" }
local function Verdict(text, kind)
  f.verdict:SetText(text)
  f.verdict:SetTextColor(unpack(SP[TITLES[kind]]))
end

function SP.Refresh()
  if not f or not f:IsShown() then return end
  for _, set in ipairs({ f.time, f.style }) do
    for _, b in ipairs(set) do b.Look(SP.draft[set.key] == b.value and "lite_on" or "lite") end
  end
  f.first.Tick(SP.draft.first)
  if SP.round and SP.round.dungeon ~= "" and not f.dungeon:HasFocus() then
    f.dungeon:SetText(SP.round.dungeon)
  elseif f.dungeon:GetText() == "" and SP.InInstance() and not f.dungeon:HasFocus() then
    f.dungeon:SetText(SP.Clean((GetInstanceInfo()), 40))
  end

  local quests = SP.MyQuests()
  local pages = math.max(1, math.ceil(#quests / QROWS))
  f.page = math.max(1, math.min(f.page, pages))
  f.prev.Enable2(f.page > 1)
  f.next.Enable2(f.page < pages)
  f.questHead:SetText(("Quests you need (%d/%d)"):format(#SP.draft.quests, SP.MAX_QUESTS))
  f.noQuests:SetShown(#quests == 0)
  for i, row in ipairs(f.rows) do
    local q = quests[(f.page - 1) * QROWS + i]
    row.quest = q
    row:SetShown(q ~= nil)
    row.text:SetText(q and ((q.dungeon and "|cff8c1208[Dungeon]|r " or "") .. q.title) or "")
    local on = false
    if q then for _, d in ipairs(SP.draft.quests) do on = on or d.id == q.id end end
    row.Tick(on)
  end

  f.send.Enable2(SP.draft.time ~= nil and SP.draft.style ~= nil)
  local mine = SP.round and SP.answers[UnitGUID("player")]
  f.send:SetText(SP.draft.time == nil and "Pick how long you have first"
    or SP.draft.style == nil and "Pick a kind of run first"
    or mine and "Update my answers" or "Send my answers")

  local roster = SP.Roster()
  local r = SP.Compare(roster, SP.answers)
  if not SP.round then
    Verdict("Fill in your page to begin", "wait")
  else
    local text, kind = SP.Verdict(r)
    if kind == "wait" then text = ("Waiting for %d answer%s"):format(#r.waiting, #r.waiting == 1 and "" or "s") end
    Verdict(text, kind)
  end
  for i, row in ipairs(f.people) do
    local p = roster[i]
    local a = p and SP.answers[p.guid]
    row.icon:SetShown(p ~= nil)
    row.name:SetText(p and p.name or "")
    if not p then row.info:SetText("")
    elseif not a then
      SP.Art(row.icon, "wait")
      row.info:SetText("No answer yet")
    else
      SP.Art(row.icon, "ok")
      row.info:SetText(table.concat({ SP.TimeText(a.time), SP.StyleText(a.style),
        #a.quests .. (#a.quests == 1 and " quest" or " quests") }, "  -  ")
        .. (a.first and "  -  |cff0d4273First time|r" or "") .. (a.viaChat and "  (chat)" or ""))
    end
  end
  local lines = {}
  for _, c in ipairs(r.clashes) do lines[#lines + 1] = "|cff8c1208" .. c .. "|r" end
  for _, n in ipairs(r.notes) do lines[#lines + 1] = "|cff0d4273" .. n .. "|r" end
  -- List as many quests as the page has room for.
  local top = #lines
  for most = math.min(#r.quests, 6), 0, -1 do
    for i = #lines, top + 1, -1 do lines[i] = nil end
    if #r.quests > 0 then
      lines[#lines + 1] = most == 0 and ("|cff14572fQuests needed: %d|r"):format(#r.quests) or "|cff14572fQuests needed|r"
      for i = 1, most do lines[#lines + 1] = r.quests[i].title .. ": " .. SP.Names(r.quests[i].who) end
      if most > 0 and #r.quests > most then lines[#lines + 1] = "and " .. (#r.quests - most) .. " more" end
    end
    f.detail:SetText(table.concat(lines, "\n"))
    if (f.detail:GetStringHeight() or 0) <= 158 then break end
  end
  f.share.Enable2(SP.round ~= nil)
  local left = #SP.QuestsToShare()
  f.shareQuests.Enable2(left > 0 or next(SP.shared) ~= nil)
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

function SP.TogglePopup()
  SamePageDB.popup = not SamePageDB.popup
  SP.Say("opening by itself is now " .. (SamePageDB.popup and "on." or "off."))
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
    SP.TogglePopup()
  elseif msg == "minimap" then SP.ToggleMinimap()
  elseif msg == "help" then SP.Say("/samepage opens the window. /samepage quests shares your next quest for this dungeon. /samepage demo shows an example. /samepage popup turns auto-open on or off. /samepage minimap hides or shows the minimap button.")
  else SamePage_Toggle() end
end
