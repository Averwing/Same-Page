-- Mascots.lua: a map beast for every dungeon and raid, with its name and something to say.
local _, SP = ...
-- key, name, line, then the names the place can be found by (lower case, all or part of its name).
-- They are in the order they are drawn in Textures/Mascots.tga, 7 in a row.
local PETS = {
  { "trail", "Coo-rier", "Map's packed. Where are we off to?" },
  { "host", "Major Trumpet", "Big group today. Everyone stay on the map!" },
  { "ragefire", "Scorch", "Mind the lava. The tail's meant to do that.", "ragefire" },
  { "wailing", "Slowbert", "Zzz... take the left tunnel... zzz.", "wailing" },
  { "deadmines", "Squawkbeard", "There be a whole ship down here!", "deadmines" },
  { "shadowfang", "Baa-rnaby", "Act natural. They think I'm a wolf.", "shadowfang" },
  { "blackfathom", "Lurence", "Follow my light and don't touch the shrine.", "blackfathom" },
  { "stockade", "Zeke", "I'm innocent. The stripes are natural.", "stockade" },
  { "gnomeregan", "Tick-Tock", "Quack. Quack. Please rewind. Quack.", "gnomeregan" },
  { "kraul", "Roly", "Thorns everywhere. I feel right at home.", "razorfen kraul" },
  { "downs", "Bonesby", "Nobody finish that bone. It's mine.", "razorfen downs" },
  { "scarlet", "Cardinal Chirp", "Yes, I'm red. No, I'm not with them.", "scarlet" },
  { "uldaman", "Gruffstone", "I've waited ages for visitors. Actual ages.", "uldaman" },
  { "farrak", "Humphrey", "Bring water. I brought mine.", "farrak" },
  { "maraudon", "Crystabelle", "Look, but don't lick the crystals.", "maraudon" },
  { "sunken", "Snaggletooth", "Lots of stairs. All of them wet.", "sunken", "atal" },
  { "depths", "Tusker", "Meet me at the bar. It's on the way.", "blackrock depths" },
  { "spire", "Clank", "Lower or upper? Decide before we climb.", "blackrock spire" },
  { "diremaul", "Dill and Paul", "Go left! No, go right!", "dire maul" },
  { "scholo", "Inkworth", "Class is in. Try not to join it.", "scholomance" },
  { "stratholme", "Flicker", "So many lovely fires in this town!", "stratholme" },
  { "onyxia", "Mother Cluck", "These eggs? Found them. Finders keepers.", "onyxia" },
  { "molten", "Coregi", "Good boy. Very hot. Do not pet.", "molten core" },
  { "blackwing", "Huey", "Red? Blue? Bronze? Don't make me choose.", "blackwing" },
  { "gurub", "Bongo", "I drum, you dodge the snakes.", "gurub" },
  { "ruins", "Lookout Lou-Anne", "Bugs ahead. And behind. Mostly bugs.", "ruins of ahn" },
  { "ahnqiraj", "Lady Clack", "My cousins live here. We don't talk.", "qiraj" },
  { "naxx", "Flurry", "Wrap up warm. It gets chilly at the end.", "naxxramas" },
  { "thanes", "Hammertooth", "Fine stonework. Needs more dam.", "thanes" },
  { "lordaeron", "Lord Plume", "This place was magnificent. So was I.", "lordaeron" },
  { "excavation", "Digger Bill", "Dig carefully. Something might dig back.", "excavation" },
  { "dalaran", "Hocus", "Nothing up my sleeve. No sleeves.", "dalaran" },
  { "drowned", "Sir Pokes", "Deep breath, everyone. Deeper.", "drowned" },
  { "krolok", "Bonk", "Ogres have clubs. I have club too.", "krol'dok" },
  { "alcaz", "Warden Gulp", "Lost the keys? I may have eaten them.", "alcaz" },
  { "blackmaw", "Maple", "Paint's on. Let's do this.", "blackmaw" },
  { "shaper", "Terrence", "Please don't press the glowing thing.", "shaper" },
  { "barrow", "Glim", "Stay close. It gets dark down here.", "barrow deeps" },
  { "hyjal", "Nutmeg", "One acorn from the World Tree. Worth it.", "hyjal summit" },
}
-- The game's own numbers for the older places, so those work in every language.
local IDS = { [389] = "ragefire", [43] = "wailing", [36] = "deadmines", [33] = "shadowfang", [48] = "blackfathom",
  [34] = "stockade", [90] = "gnomeregan", [47] = "kraul", [129] = "downs", [189] = "scarlet", [1001] = "scarlet", [1004] = "scarlet",
  [70] = "uldaman", [209] = "farrak", [349] = "maraudon", [109] = "sunken", [230] = "depths", [229] = "spire", [429] = "diremaul",
  [289] = "scholo", [1007] = "scholo", [329] = "stratholme", [249] = "onyxia", [409] = "molten", [469] = "blackwing",
  [309] = "gurub", [509] = "ruins", [531] = "ahnqiraj", [533] = "naxx" }
-- Short names people type for them.
local SHORT = { rfc = "ragefire", wc = "wailing", vc = "deadmines", sfk = "shadowfang", bfd = "blackfathom", stocks = "stockade",
  gnomer = "gnomeregan", rfk = "kraul", rfd = "downs", sm = "scarlet", ulda = "uldaman", zf = "farrak", mara = "maraudon",
  st = "sunken", brd = "depths", brs = "spire", lbrs = "spire", ubrs = "spire", scholo = "scholo", strat = "stratholme",
  ony = "onyxia", mc = "molten", bwl = "blackwing", zg = "gurub", aq20 = "ruins", aq40 = "ahnqiraj", naxx = "naxx", hyjal = "hyjal" }

local INDEX = {}
for i, p in ipairs(PETS) do INDEX[p[1]] = i end

-- Which mascot fits. name: the place, as the game or a player writes it. id: the game's number for it.
function SP.MascotFor(name, id, raid)
  local key = id and IDS[id]
  name = tostring(name or ""):lower():gsub("\226\128\153", "'"):gsub("^%s+", ""):gsub("%s+$", "")
  key = key or SHORT[name]
  for i = 3, #PETS do
    for n = 4, key and 0 or #PETS[i] do
      if name:find(PETS[i][n], 1, true) then key = PETS[i][1]; break end
    end
  end
  key = key or (raid and "host" or "trail")
  return key, PETS[INDEX[key]][2], PETS[INDEX[key]][3], INDEX[key]
end

local SHEET, CELL = "Interface\\AddOns\\SamePage\\Textures\\Mascots", 146
local function Crop(t, x, y, w, h)
  t:SetTexture(SHEET)
  t:SetTexCoord(x / 1024, (x + w) / 1024, y / 1024, (y + h) / 1024)
  if t.SetSnapToPixelGrid then t:SetSnapToPixelGrid(false); t:SetTexelSnappingBias(0) end
end

-- It stands below your note, with a scrap of paper for what it says.
function SP.BuildMascot(f)
  local m = {}
  m.scrap = f:CreateTexture(nil, "ARTWORK")
  m.scrap:SetSize(222, 65)
  m.scrap:SetPoint("TOPLEFT", 86, -497)
  Crop(m.scrap, 586, 736, 436, 128)
  m.art = f:CreateTexture(nil, "OVERLAY")
  m.art:SetSize(96, 96)
  m.art:SetPoint("TOPLEFT", 2, -482)
  m.name = SP.Text(f, 106, -501, 188, 18, SP.RED, "", true)
  m.name:SetWordWrap(false)
  m.line = SP.Text(f, 106, -519, 188, 14, SP.INK)
  f:SetClampRectInsets(0, 0, 0, -18) -- its feet stay on the screen too
  f.mascot = m
end

function SP.ShowMascot(f)
  local name, id, raid, _ = SP.DungeonName(), nil, SP.InRaid(), nil
  if SP.InInstance() and not SP.demo then
    local kind
    name, kind, _, _, _, _, _, id = GetInstanceInfo()
    raid = kind == "raid"
  end
  local _, who, line, i = SP.MascotFor(name, id, raid)
  -- Clank stops asking once it knows which half of the Spire you're doing.
  local wing = SP.IsSpire(name) and (SP.WingIn(name) or SP.Wing())
  if wing then line = wing == "upper" and "Upper it is. Up we climb!" or "Lower it is. Mind the ledges." end
  if f.mascot.i == i and f.mascot.said == line then return end
  f.mascot.i, f.mascot.said = i, line
  Crop(f.mascot.art, (i - 1) % 7 * CELL, math.floor((i - 1) / 7) * CELL, CELL, CELL)
  f.mascot.name:SetText(who)
  f.mascot.line:SetText(line)
end
