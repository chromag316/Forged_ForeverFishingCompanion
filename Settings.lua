local _, ns = ...

-- Our page in the game's Options window (Esc > Options > AddOns): the key,
-- pole swap and its restore delay, lures and fish loot. Blizzard templates only.

local LEFT = 16     -- page margin
local INDENT = 24   -- rows that depend on the switch above them
local ROW = 26      -- checkbox row height
local SECTION_GAP = 14

local Page = {}
ns.SettingsPage = Page

local panel
local rows = {}     -- checkboxes and radio buttons, for refreshing
local keyText
local y             -- next row's offset from the panel's top

------------------------------------------------------------------------
-- Row builders
------------------------------------------------------------------------

local function Refresh()
    for _, row in ipairs(rows) do
        row:SetChecked(row.get() and true or false)
        local enabled = not row.enabledIf or row.enabledIf()
        row:SetEnabled(enabled)
        local shade = enabled and 1 or 0.5
        row.label:SetTextColor(shade, shade, shade)
    end
    local keys = {}
    for _, key in ipairs({ GetBindingKey(ns.BINDING) }) do
        keys[#keys + 1] = GetBindingText(key)
    end
    keyText:SetText(#keys > 0 and table.concat(keys, ", ") or (NOT_BOUND or "Not bound"))
end
Page.Refresh = Refresh

local function AddHeader(text)
    y = y - SECTION_GAP
    local header = panel:CreateFontString(nil, "ARTWORK", "GameFontNormal")
    header:SetPoint("TOPLEFT", LEFT, y)
    header:SetText(text)
    y = y - 22
end

local function Label(button, text)
    local label = button.Text or button.text
    if not label then
        label = button:CreateFontString(nil, "ARTWORK")
        label:SetPoint("LEFT", button, "RIGHT", 2, 1)
    end
    label:SetFontObject("GameFontHighlight")
    label:SetText(text)
    button.label = label
end

-- get() returns the setting, set(checked) stores it; enabledIf() greys the
-- row out while the switch above it is off.
local function AddCheck(text, x, get, set, enabledIf)
    local check = CreateFrame("CheckButton", nil, panel, "UICheckButtonTemplate")
    check:SetSize(26, 26)
    check:SetPoint("TOPLEFT", LEFT + x, y)
    Label(check, text)
    check.get, check.enabledIf = get, enabledIf
    check:SetScript("OnClick", function(self)
        set(self:GetChecked() and true or false)
        Refresh()
    end)
    rows[#rows + 1] = check
    y = y - ROW
    return check
end

-- A row of radio buttons after `text`: choices = { { label, value } },
-- get() returns the current value, set(value) stores one.
local function AddRadios(text, x, choices, get, set, enabledIf)
    local caption = panel:CreateFontString(nil, "ARTWORK", "GameFontHighlight")
    caption:SetPoint("TOPLEFT", LEFT + x + 4, y - 5)
    caption:SetText(text)
    local anchor, gap = caption, 12
    for _, choice in ipairs(choices) do
        local radio = CreateFrame("CheckButton", nil, panel, "UIRadioButtonTemplate")
        radio:SetPoint("LEFT", anchor, "RIGHT", gap, 0)
        Label(radio, choice[1])
        local value = choice[2]
        radio.get = function() return get() == value end
        radio.enabledIf = enabledIf
        radio:SetScript("OnClick", function()
            set(value)
            Refresh()
        end)
        rows[#rows + 1] = radio
        anchor, gap = radio.label, 10
    end
    -- The caption greys out with its radios.
    rows[#rows + 1] = {
        SetChecked = function() end, SetEnabled = function() end, get = function() end,
        label = caption, enabledIf = enabledIf,
    }
    y = y - ROW
end

local function AddNote(text, x)
    local note = panel:CreateFontString(nil, "ARTWORK", "GameFontDisableSmall")
    note:SetPoint("TOPLEFT", LEFT + x + 4, y - 2)
    note:SetPoint("RIGHT", panel, "RIGHT", -LEFT, 0)
    note:SetJustifyH("LEFT")
    note:SetText(text)
    y = y - 18
end

------------------------------------------------------------------------
-- Page
------------------------------------------------------------------------

local function IsSwapOn() return ns.db.swap end

local function BuildPanel()
    panel = CreateFrame("Frame")
    panel.name = ns.TITLE

    local title = panel:CreateFontString(nil, "ARTWORK", "GameFontNormalLarge")
    title:SetPoint("TOPLEFT", LEFT, -16)
    title:SetText(ns.TITLE)
    local intro = panel:CreateFontString(nil, "ARTWORK", "GameFontHighlightSmall")
    intro:SetPoint("TOPLEFT", title, "BOTTOMLEFT", 0, -8)
    intro:SetText("One key casts Fishing; pressed again while fishing, it reels in the bobber.")
    y = -56

    AddHeader("Key")
    local caption = panel:CreateFontString(nil, "ARTWORK", "GameFontHighlight")
    caption:SetPoint("TOPLEFT", LEFT + 4, y - 5)
    caption:SetText("Cast / reel in:")
    keyText = panel:CreateFontString(nil, "ARTWORK", "GameFontNormal")
    keyText:SetPoint("LEFT", caption, "RIGHT", 8, 0)
    y = y - ROW
    AddNote("Set it in Options > Keybindings > AddOns.", 0)

    AddHeader("Fishing pole")
    AddCheck("Equip the best fishing pole from your bags", 0, IsSwapOn,
        function(on) ns.db.swap = on end)
    local choices = { { "Never", 0 } }
    for _, seconds in ipairs(ns.RESTORE_DELAYS) do
        choices[#choices + 1] = { seconds .. " s", seconds }
    end
    AddRadios("Put your weapons back after", INDENT, choices,
        function() return ns.db.restoreDelay end,
        function(seconds) ns.db.restoreDelay = seconds end,
        IsSwapOn)
    AddNote("Counted from the end of the last cast. Entering combat puts them back at once.", INDENT)

    AddHeader("Lures")
    AddCheck("Apply the best lure from your bags when the pole has none", 0,
        function() return ns.db.lure end,
        function(on) ns.db.lure = on end)
    AddNote("Only lures your fishing skill allows.", INDENT)

    AddHeader("Loot")
    AddCheck("Loot fish automatically", 0,
        function() return ns.db.loot end,
        function(on) ns.db.loot = on end)
    AddNote("Even with the game's Auto Loot off. Other loot opens the loot window as usual.", INDENT)

    panel:SetScript("OnShow", Refresh)
end

------------------------------------------------------------------------
-- Registration
------------------------------------------------------------------------

local category

function Page.Setup()
    if panel then return end
    BuildPanel()
    if Settings and Settings.RegisterCanvasLayoutCategory and Settings.RegisterAddOnCategory then
        category = Settings.RegisterCanvasLayoutCategory(panel, ns.TITLE)
        Settings.RegisterAddOnCategory(category)
    elseif InterfaceOptions_AddCategory then
        InterfaceOptions_AddCategory(panel)
    end
end

function Page.Open()
    if category and Settings and Settings.OpenToCategory then
        Settings.OpenToCategory(category.GetID and category:GetID() or category.ID)
    elseif panel and InterfaceOptionsFrame_OpenToCategory then
        InterfaceOptionsFrame_OpenToCategory(panel)
    end
end
