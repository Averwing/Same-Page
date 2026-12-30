-- Core.lua: answers, clash checks and chat parsing. No frames, no networking.
local _, SP = ...

SP.MAX_QUESTS = 5
SP.TIMES = { 30, 60, 90, 120, 0 } -- minutes; 0 = no limit
SP.ASK_TAG = "Same Page add-on:"
SP.OLD_TAG = "Same Page:" -- used up to v1.0.8
SP.round = nil    -- { id, dungeon, asked }
SP.answers = {}   -- [guid] = { time, style, first, quests = { {id,title} }, at, viaChat }
SP.draft = { quests = {} }
SP.shared = {}    -- [questID] = true once offered to this group

function SP.Clean(s, max)
  s = tostring(s or ""):gsub("[%c|]", " "):gsub("%s+", " "):gsub("^ ", ""):gsub(" $", "")
  if #s > max then
    s = s:sub(1, max)
    -- do not leave half of a multi-byte character at the end
    s = s:gsub("[\194-\244][\128-\191]*$", "")
  end
  return s
end

function SP.TimeText(t)
  if not t then return "?" end
  if t == 0 then return "No limit" end
  return t .. " min"
end

function SP.StyleText(s)
  return s == "full" and "Full clear" or s == "quick" and "Quick run" or s == "any" and "Either" or "?"
end

function SP.Names(list)
  if #list <= 1 then return list[1] or "" end
  if #list > 5 then return ("%s, %s, %s and %d more"):format(list[1], list[2], list[3], #list - 3) end -- raids
  return table.concat(list, ", ", 1, #list - 1) .. " and " .. list[#list]
end

-- The quests to show for a player. a: their answer or nil. seen: quests of yours the game says they have.
-- Players with the add-on tick their own, so only the others are filled in.
function SP.QuestsOf(a, seen)
  if a and not a.viaChat then return a.quests end
  local out, have = {}, {}
  for _, q in ipairs(seen or {}) do
    out[#out + 1] = q
    have[#have + 1] = q.title:lower()
  end
  for _, q in ipairs(a and a.quests or {}) do -- typed in chat, maybe shortened
    local t, known = q.title:lower(), false
    for _, h in ipairs(have) do known = known or h:find(t, 1, true) ~= nil end
    if not known then out[#out + 1] = q end
  end
  return out
end

-- roster: array of { guid, name }. seen: [guid] = quests, from SP.SeenQuests. Returns { clashes, notes, waiting, quests, done }
function SP.Compare(roster, answers, seen)
  local r = { clashes = {}, notes = {}, waiting = {}, quests = {} }
  local full, quick, first, questers = {}, {}, {}, {}
  local limited, minTime, longest = {}, nil, nil
  local byTitle = {}
  for _, p in ipairs(roster) do
    local a = answers[p.guid]
    local quests = SP.QuestsOf(a, seen and seen[p.guid])
    if #quests > 0 then questers[#questers + 1] = p.name end
    for _, q in ipairs(quests) do
      local key = q.title:lower()
      if not byTitle[key] then
        byTitle[key] = { title = q.title, who = {} }
        r.quests[#r.quests + 1] = byTitle[key]
      end
      table.insert(byTitle[key].who, p.name)
    end
    if not a then
      r.waiting[#r.waiting + 1] = p.name
    else
      if a.style == "full" then full[#full + 1] = p.name end
      if a.style == "quick" then quick[#quick + 1] = p.name end
      if a.first then first[#first + 1] = p.name end
      if a.time then
        local eff = a.time == 0 and math.huge or a.time
        if not minTime or eff < minTime then minTime = eff end
        if not longest or eff > longest then longest = eff end
        limited[#limited + 1] = { name = p.name, t = eff }
      end
    end
  end
  table.sort(r.quests, function(a, b)
    if #a.who ~= #b.who then return #a.who > #b.who end
    return a.title < b.title
  end)

  local short = {}
  if minTime and minTime < math.huge then
    for _, l in ipairs(limited) do
      if l.t == minTime then short[#short + 1] = l.name end
    end
    if longest - minTime >= 30 then
      r.clashes[#r.clashes + 1] = ("Time: %s only %s %d min. Others have longer.")
        :format(SP.Names(short), #short == 1 and "has" or "have", minTime)
    end
    if minTime <= 30 and #full > 0 then
      r.clashes[#r.clashes + 1] = ("%d min may not fit the full clear %s wanted."):format(minTime, SP.Names(full))
    end
  end
  if #full > 0 and #quick > 0 then
    r.clashes[#r.clashes + 1] = ("Pace: %s want%s a full clear, %s want%s a quick run.")
      :format(SP.Names(full), #full == 1 and "s" or "", SP.Names(quick), #quick == 1 and "s" or "")
  end
  if #quick > 0 and #questers > 0 then
    r.notes[#r.notes + 1] = ("Check the quick route still covers quests for %s."):format(SP.Names(questers))
  end
  if #first > 0 then
    r.notes[#r.notes + 1] = ("First time here: %s. Explain bosses as you go."):format(SP.Names(first))
  end
  r.minTime = minTime
  r.done = #r.waiting == 0
  return r
end

function SP.Verdict(r)
  if #r.clashes > 0 then
    return ("%d thing%s to settle first"):format(#r.clashes, #r.clashes == 1 and "" or "s"), "clash"
  elseif not r.done then
    return "Waiting for " .. SP.Names(r.waiting), "wait"
  end
  return "You're all on the same page!", "ok"
end

-- Reads replies such as "1", "2 45 min", "full pls", "45 full", "1h 30m quick new", "no limit, either, need The Defias Brotherhood".
-- Every word must be recognised, so ordinary chat is ignored.
local WORDS = {
  full = "full", clear = "skip", quick = "quick", fast = "quick", run = "skip",
  any = "any", either = "any", new = "first", first = "first", time = "skip",
  min = "skip", mins = "skip", minutes = "skip", m = "skip",
  no = "no", ["not"] = "no", limit = "limit",
  -- everyday words around an answer
  i = "skip", im = "skip", ["i'm"] = "skip", ive = "skip", ["i've"] = "skip", have = "skip", got = "skip",
  about = "skip", around = "skip", only = "skip", like = "skip", its = "skip", ["it's"] = "skip", my = "skip",
  me = "skip", ["for"] = "skip", here = "skip", ok = "skip", sure = "skip", please = "skip", ["and"] = "skip",
  fullclear = "full", quickrun = "quick", whatever = "any", anything = "any", idc = "any", idm = "any",
  ["first-timer"] = "first", firsttimer = "first", timer = "skip", this = "skip", it = "skip", before = "skip",
  pls = "skip", plz = "skip", lets = "skip", ["let's"] = "skip", go = "skip", going = "skip", ["do"] = "skip", doing = "skip",
  want = "skip", wanna = "skip", would = "skip", prefer = "skip", vote = "skip", id = "skip", ["i'd"] = "skip", ill = "skip", ["i'll"] = "skip",
  to = "skip", a = "skip", the = "skip", we = "skip", can = "skip", is = "skip", am = "skip", fine = "skip", good = "skip", with = "skip",
  works = "skip", just = "skip", think = "skip", yes = "skip", yeah = "skip", yep = "skip", ya = "skip", hi = "skip", hey = "skip", lol = "skip",
  thanks = "skip", ty = "skip", dungeon = "skip", raid = "skip",
  h = "hour", hr = "hour", hrs = "hour", hour = "hour", hours = "hour",
}
-- Whole phrases, swapped for one plain word first.
local PHRASES = { { "do[n']*t care", "any" }, { "do[n']*t mind", "any" }, { "does[n']*t matter", "any" }, { "up to you", "any" }, { "you pick", "any" },
  { "never been", "new" }, { "never done", "new" }, { "never ran", "new" }, { "down for", "for" }, { "down with", "for" },
  { "no rush", "no limit" }, { "no hurry", "no limit" }, { "all day", "no limit" }, { "all night", "no limit" } }
local COUNTING = { left = true, down = true, more = true, to = true, go = true } -- "2 to go" isn't an answer
local PICKS = { ["1"] = "full", ["2"] = "quick", ["3"] = "any" }
-- picks: the numbered question was just asked, so a lone 1, 2 or 3 is an answer to it.
function SP.ParseChat(text, picks)
  text = text:gsub("\226\128\153", "'")
  local head, need = text, nil
  local s, e = text:lower():find("%f[%a]need%f[%A]")
  if s then head, need = text:sub(1, s - 1), SP.Clean(text:sub(e + 1), 60) end
  head = head:lower()
    -- "1.5h" becomes "90m"
    :gsub("(%d+)[%.,](%d+)%s*(%a+)", function(whole, part, unit)
      if WORDS[unit] == "hour" then
        return ("%dm"):format(math.floor(tonumber(whole .. "." .. part) * 60 + 0.5))
      end
    end)
    :gsub("(%d+h)(%d+)", "%1 %2") -- "1h30" becomes "1h 30"
    :gsub("[,;%.!%)]", " , ")     -- punctuation ends a "no"
  for _, p in ipairs(PHRASES) do head = head:gsub(p[1], p[2]) end
  local a, no, hours, mins, noLimit = { quests = {} }, false, nil, nil, false
  local words, picked = {}, false
  for w in head:gmatch("[^%s%+/]+") do words[#words + 1] = w end
  for i, w in ipairs(words) do
    local after = words[i + 1] or ""
    if picks and not picked and PICKS[w] and WORDS[after] ~= "hour" and not COUNTING[after] and not after:find("^mi?n?u?t?e?s?$") then
      picked, w = true, PICKS[w] -- but "1 hour" is a time
    end
    local n = w:match("^(%d+)m?$") or w:match("^(%d+)mins?$")
    local h = w:match("^(%d+)h$") or w:match("^(%d+)hrs?$")
    local k = WORDS[w]
    if w == "," then no = false
    elseif w == "an" then mins, no = 1, false -- "an hour"
    elseif h then hours, no = tonumber(h), false
    elseif n then mins, no = tonumber(n), false
    elseif k == "hour" then
      if not mins or mins > 12 then return nil end
      hours, mins = mins, nil
    elseif k == "full" or k == "quick" or k == "any" then
      if no then return nil end -- "no quick" does not say what they do want
      a.style = k
    elseif k == "first" then a.first, no = not no, false
    elseif k == "no" then no = true
    elseif k == "limit" then
      if not no then return nil end
      noLimit, no = true, false
    elseif k ~= "skip" then return nil end
  end
  if noLimit then a.time = 0
  elseif hours or mins then
    a.time = (hours or 0) * 60 + (mins or 0)
    if a.time < 5 or a.time > 720 then return nil end
  end
  -- "need heals" on its own is normal party talk, not a reply
  if not a.time and not a.style and a.first == nil then return nil end
  if need and need ~= "" then a.quests[1] = { id = 0, title = need } end
  return a
end

local function Plain(s)
  return (tostring(s or ""):lower():gsub("[^%w\128-\255 ]", ""):gsub("^the ", ""):gsub("%s+", " "):gsub("^ ", ""):gsub(" $", ""))
end

-- The quest log files both halves of Blackrock Spire under one name, so they are told apart by title.
local WINGS = {
  lower = { "Put Her Down", "Bijou's Belongings", "Message to Maxwell", "Maxwell's Mission", "Warlord's Command",
    "Operative Bijou", "The Pack Mistress", "Kibler's Exotic Pets", "En-Ay-Es-Tee-Why", "Mother's Milk",
    "Urok Doomhowl", "Seal of Ascension", "The Final Tablets" },
  upper = { "General Drakkisath's Command", "General Drakkisath's Demise", "Doomrigger's Clasp", "For The Horde!",
    "The Darkstone Tablet", "Pip Quickwit, At Your Service!", "Finkle Einhorn, At Your Service!",
    "The Matron Protectorate", "The Demon Forge", "Eye of the Emberseer", "Blackhand's Command", "Egg Freezing",
    "Egg Collection" },
}
local wingOf = {}
for wing, list in pairs(WINGS) do
  for _, title in ipairs(list) do wingOf[Plain(title)] = wing end
end

function SP.IsSpire(name)
  local n = Plain(name)
  return n:find("blackrock spire", 1, true) ~= nil or n == "lbrs" or n == "ubrs"
end

-- "lower", "upper" or nil, from a dungeon name such as "Upper Blackrock Spire" or "LBRS".
function SP.WingIn(name)
  local n = Plain(name)
  if n:find("lower", 1, true) or n:find("lbrs", 1, true) then return "lower" end
  if n:find("upper", 1, true) or n:find("ubrs", 1, true) then return "upper" end
end

-- quests: from SP.MyQuests. Keeps the ones for this dungeon: listed under its name in the quest log,
-- ticked by you, or marked as a dungeon quest in the zone the entrance is in.
function SP.ForDungeon(quests, dungeon, zone, ticked, wing)
  local want, out = Plain(dungeon), {}
  local spire = SP.IsSpire(dungeon)
  if spire then want, zone = "blackrock spire", "" end -- its entrance zone holds other dungeons' quests
  zone = Plain(zone)
  for _, q in ipairs(quests) do
    local head = Plain(q.header)
    local match = #want >= 4 and #head >= 4 and (head:find(want, 1, true) or want:find(head, 1, true))
    local other = spire and wing and wingOf[Plain(q.title)] and wingOf[Plain(q.title)] ~= wing
    local mine = spire and wing and wingOf[Plain(q.title)] == wing -- wherever the log files it
    if ticked[q.id] or not other and (mine or match or (q.dungeon and zone ~= "" and head == zone)) then out[#out + 1] = q end
  end
  return out
end
