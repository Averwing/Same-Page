-- Minimap.lua: the button on the edge of the minimap.
local _, SP = ...
local mini = CreateFrame("Button", "SamePageMinimapButton", Minimap)
mini:SetSize(32, 32)
mini:SetFrameStrata("MEDIUM")
mini:SetFrameLevel(8)
SP.Put(mini, "mini", "ARTWORK", 36):SetPoint("CENTER")
local glow = SP.Put(mini, "mini", "HIGHLIGHT", 34)
glow:SetPoint("CENTER")
glow:SetBlendMode("ADD")
glow:SetAlpha(0.35)
mini:RegisterForClicks("LeftButtonUp", "RightButtonUp")
mini:RegisterForDrag("LeftButton")

local function Place()
  local a, r = math.rad(SamePageDB.angle), Minimap:GetWidth() / 2 + 6
  mini:ClearAllPoints()
  mini:SetPoint("CENTER", Minimap, "CENTER", math.cos(a) * r, math.sin(a) * r)
end

function SP.InitMinimap()
  SamePageDB.angle = SamePageDB.angle or 225
  mini:SetShown(not SamePageDB.hideMinimap)
  Place()
end

function SP.ToggleMinimap()
  SamePageDB.hideMinimap = not SamePageDB.hideMinimap
  mini:SetShown(not SamePageDB.hideMinimap)
  SP.Say("the minimap button is now " .. (SamePageDB.hideMinimap and "hidden. Type /samepage minimap to bring it back." or "showing."))
end

local function Tip()
  GameTooltip:SetOwner(mini, "ANCHOR_LEFT")
  GameTooltip:SetText("Same Page")
  GameTooltip:AddLine("Left-click: open or close", 1, 1, 1)
  GameTooltip:AddLine("Right-click: opening by itself is " .. (SamePageDB.popup and "on" or "off"), 1, 1, 1)
  GameTooltip:AddLine("Drag: move this button", 1, 1, 1)
  GameTooltip:Show()
end
mini:SetScript("OnEnter", Tip)
mini:SetScript("OnLeave", function() GameTooltip:Hide() end)
mini:SetScript("OnClick", function(_, button)
  if button == "RightButton" then SP.TogglePopup(); Tip() else SamePage_Toggle() end
end)
mini:SetScript("OnDragStart", function()
  GameTooltip:Hide()
  mini:SetScript("OnUpdate", function()
    local mx, my = Minimap:GetCenter()
    local cx, cy = GetCursorPosition()
    local scale = Minimap:GetEffectiveScale()
    SamePageDB.angle = math.deg(math.atan2(cy / scale - my, cx / scale - mx))
    Place()
  end)
end)
mini:SetScript("OnDragStop", function() mini:SetScript("OnUpdate", nil) end)
