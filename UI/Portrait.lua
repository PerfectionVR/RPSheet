-- "RPSheetPortrait": an AceGUI widget for one combatant of a fight: a picture, the
-- name, a line of notes and a health bar, framed in a colour that says whether it is
-- their turn or they are picked. Clicked as a whole: fires OnClick(button), OnEnter,
-- OnLeave. The picture is a player's own portrait where the game can draw it
-- (Core/Game.lua), an icon otherwise.
local _, ns = ...
local AceGUI = LibStub("AceGUI-3.0")
local Type, Version = "RPSheetPortrait", 1

local GAP = 6   -- kept free to the right and below, so neighbours don't touch
local EDGE = 2  -- the frame around the tile
local PAD = 4
local FACE = 36 -- the picture's side

local RED = { 0.80, 0.20, 0.20, 1 }

local methods = {
    OnAcquire = function(self)
        self:SetWidth(90)
        self:SetHeight(100)
        self:SetValue(0, 1, RED)
        self.text:SetText("")
        self.note:SetText("")
        self.hover:Hide()
    end,

    SetName = function(self, text) self.text:SetText(text) end,
    SetNote = function(self, text) self.note:SetText(text) end,

    SetValue = function(self, value, max, color)
        self.bar:SetMinMaxValues(0, math.max(1, max))
        self.bar:SetValue(math.max(0, math.min(value, max)))
        self.bar:SetStatusBarColor(color[1], color[2], color[3], color[4] or 1)
        self.amount:SetText(("%d/%d"):format(value, max))
    end,

    -- The picture: the portrait of the player with that key, or the icon. `faded`:
    -- greyed, for someone who is down.
    SetPicture = function(self, key, icon, faded)
        local face = self.face
        if key and ns.Game.Portrait(face, key) then
            face:SetTexCoord(0, 1, 0, 1)
        else
            face:SetTexture(icon)
            face:SetTexCoord(0.08, 0.92, 0.08, 0.92) -- without the icon's own border
        end
        if face.SetDesaturated then face:SetDesaturated(faded and true or false) end
        if face.SetAlpha then face:SetAlpha(faded and 0.5 or 1) end
    end,

    -- `state`: "turn", "target" or nil.
    SetStyle = function(self, theme, state)
        local tokens = ns.Tokens(theme)
        local font, size = ns.ThemeFont(theme), theme.fontSize
        local edge = state == "target" and RED or state == "turn" and tokens.accent or tokens.track
        self.edge:SetColorTexture(edge[1], edge[2], edge[3], 1)
        self.back:SetColorTexture(unpack(tokens.track))
        self.hover:SetColorTexture(unpack(tokens.hover))
        self.bar:SetStatusBarTexture(ns.ThemeBarTexture(theme))
        for _, line in ipairs({ self.text, self.note, self.amount }) do
            line:SetFont(font, line == self.text and size or size - 1, "")
            line:SetShadowOffset(1, -1)
            line:SetShadowColor(0, 0, 0, (theme.shadow or line == self.amount) and 1 or 0)
        end
        self.text:SetTextColor(tokens.text[1], tokens.text[2], tokens.text[3])
        self.note:SetTextColor(tokens.muted[1], tokens.muted[2], tokens.muted[3])
        self.amount:SetTextColor(tokens.text[1], tokens.text[2], tokens.text[3])
        self.text:SetHeight(size + 2)
        self.note:SetHeight(size + 1)
        self.bar:SetHeight(size + 4)
        self:SetHeight(EDGE + PAD + FACE + 2 + (size + 2) + (size + 1) + 2 + (size + 4) + PAD + EDGE + GAP)
    end,
}

local function Constructor()
    local frame = CreateFrame("Button", nil, UIParent)
    frame:RegisterForClicks("LeftButtonUp", "RightButtonUp")
    frame:Hide()

    local edge = frame:CreateTexture(nil, "BACKGROUND")
    edge:SetPoint("TOPLEFT")
    edge:SetPoint("BOTTOMRIGHT", -GAP, GAP)
    local back = frame:CreateTexture(nil, "BORDER")
    back:SetPoint("TOPLEFT", edge, "TOPLEFT", EDGE, -EDGE)
    back:SetPoint("BOTTOMRIGHT", edge, "BOTTOMRIGHT", -EDGE, EDGE)

    local face = frame:CreateTexture(nil, "ARTWORK")
    face:SetSize(FACE, FACE)
    face:SetPoint("TOP", back, "TOP", 0, -PAD)

    local text = frame:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
    text:SetPoint("TOPLEFT", back, "TOPLEFT", PAD, -(PAD + FACE + 2))
    text:SetPoint("TOPRIGHT", back, "TOPRIGHT", -PAD, -(PAD + FACE + 2))
    text:SetWordWrap(false)
    text:SetJustifyH("CENTER")
    local note = frame:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
    note:SetPoint("TOPLEFT", text, "BOTTOMLEFT")
    note:SetPoint("TOPRIGHT", text, "BOTTOMRIGHT")
    note:SetWordWrap(false)
    note:SetJustifyH("CENTER")

    local bar = CreateFrame("StatusBar", nil, frame)
    bar:SetPoint("BOTTOMLEFT", back, "BOTTOMLEFT", PAD, PAD)
    bar:SetPoint("BOTTOMRIGHT", back, "BOTTOMRIGHT", -PAD, PAD)
    bar:SetStatusBarTexture("Interface\\Buttons\\WHITE8x8")
    local amount = bar:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
    amount:SetPoint("LEFT", 2, 0)
    amount:SetPoint("RIGHT", -2, 0)
    amount:SetWordWrap(false)
    amount:SetJustifyH("CENTER")

    -- (of the bar's frame, which is drawn over this one's textures)
    local hover = bar:CreateTexture(nil, "ARTWORK")
    hover:SetPoint("TOPLEFT", edge, "TOPLEFT")
    hover:SetPoint("BOTTOMRIGHT", edge, "BOTTOMRIGHT")

    local widget = { type = Type, frame = frame, edge = edge, back = back, face = face, text = text, note = note, bar = bar, amount = amount, hover = hover }
    for name, method in pairs(methods) do widget[name] = method end

    frame:SetScript("OnClick", function(_, button) widget:Fire("OnClick", button) end)
    frame:SetScript("OnEnter", function()
        hover:Show()
        widget:Fire("OnEnter")
    end)
    frame:SetScript("OnLeave", function()
        hover:Hide()
        widget:Fire("OnLeave")
    end)

    return AceGUI:RegisterAsWidget(widget)
end

AceGUI:RegisterWidgetType(Type, Constructor, Version)
