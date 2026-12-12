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
local binder        -- the key binding field
local y            -- next row's offset from the panel's top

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
    BindingButtonTemplate_SetupBindingButton((GetBindingKey(ns.BINDING)), binder)
end
Page.Refresh = Refresh

------------------------------------------------------------------------
-- Key binding field, like the ones in Options > Keybindings: click it and
-- press a key (with Shift, Ctrl or Alt if you like) or a mouse button;
-- Escape cancels, right-click unbinds.
------------------------------------------------------------------------

local listening = false

-- The line at the bottom of the Options window, left of Close, where
-- Blizzard's key bindings page shows its prompt and results.
local function Output(text)
    if SettingsPanel and SettingsPanel.OutputText then
        SettingsPanel.OutputText:SetText(text)
    end
end

local function SetListening(on)
    listening = on
    binder:SetSelected(on)
    binder:EnableKeyboard(on)
    if on then
        binder:SetPropagateKeyboardInput(false)
        Output(SETTINGS_BIND_KEY_TO_COMMAND_OR_CANCEL:format(GetBindingName(ns.BINDING),
            GetBindingText("ESCAPE")))
    else
        Output(nil)
    end
end

-- Blizzard's message for binding `chord`, which is bound to `previous`.
local function ResultText(chord, previous)
    if previous == "" or previous == ns.BINDING then return KEY_BOUND end
    local key1, key2 = GetBindingKey(previous)
    if key1 == chord and key2 then
        return PRIMARY_KEY_UNBOUND_ERROR:format(GetBindingName(previous))
    elseif (not key1 or key1 == chord) and (not key2 or key2 == chord) then
        return KEY_UNBOUND_ERROR:format(GetBindingName(previous))
    end
    return KEY_BOUND
end

local function SaveKeys()
    SaveBindings(GetCurrentBindingSet())
    Refresh()
end

local function ClearKeys()
    for _, key in ipairs({ GetBindingKey(ns.BINDING) }) do
        SetBinding(key, nil)
    end
end

local function BindInput(input)
    if input == "ESCAPE" then
        SetListening(false)
        return
    end
    local key = GetConvertedKeyOrButton(input)
    if IsKeyPressIgnoredForBinding(key) then return end   -- Shift etc. on their own
    SetListening(false)
    if InCombatLockdown() then
        Output(ERR_NOT_IN_COMBAT)
        return
    end
    local chord = CreateKeyChordStringUsingMetaKeyState(key)
    local result = ResultText(chord, GetBindingAction(chord))
    ClearKeys()
    SetBinding(chord, ns.BINDING)
    SaveKeys()
    Output(result)
end

local function BuildBinder(parent)
    binder = CreateFrame("Button", nil, parent, "KeyBindingFrameBindingButtonTemplate")
    binder:SetSize(160, 22)
    binder:SetScript("OnClick", function(_, mouseButton)
        if mouseButton == "LeftButton" then
            SetListening(not listening)
        elseif mouseButton == "RightButton" then
            SetListening(false)
            if InCombatLockdown() then return end
            ClearKeys()
            SaveKeys()
        elseif listening then
            BindInput(mouseButton)   -- middle and side mouse buttons
        end
    end)
    binder:SetScript("OnKeyDown", function(_, key) BindInput(key) end)
    binder:SetScript("OnMouseWheel", function(_, delta)
        if listening then BindInput(delta > 0 and "MOUSEWHEELUP" or "MOUSEWHEELDOWN") end
    end)
    binder:SetScript("OnHide", function() SetListening(false) end)
    binder:RegisterForClicks("AnyUp")
    -- Changed in Options > Keybindings while this page is open.
    binder:RegisterEvent("UPDATE_BINDINGS")
    binder:SetScript("OnEvent", Refresh)
    return binder
end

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

------------------------------------------------------------------------
-- Page
------------------------------------------------------------------------

local function IsSwapOn() return ns.db.swap end

local function BuildPanel()
    panel = CreateFrame("Frame")
    panel.name = ns.PAGE_TITLE

    local title = panel:CreateFontString(nil, "ARTWORK", "GameFontNormalLarge")
    title:SetPoint("TOPLEFT", LEFT, -16)
    title:SetText(ns.PAGE_TITLE)
    local intro = panel:CreateFontString(nil, "ARTWORK", "GameFontHighlightSmall")
    intro:SetPoint("TOPLEFT", title, "BOTTOMLEFT", 0, -8)
    intro:SetText("One key casts Fishing; pressed again while fishing, it reels in the bobber.")
    y = -56

    AddHeader("Key")
    local caption = panel:CreateFontString(nil, "ARTWORK", "GameFontHighlight")
    caption:SetPoint("TOPLEFT", LEFT + 4, y - 5)
    caption:SetText("Cast/Reel in")
    BuildBinder(panel):SetPoint("LEFT", caption, "RIGHT", 16, 0)
    y = y - ROW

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

    AddHeader("Lures")
    AddCheck("Apply the best lure from your bags when the pole has none", 0,
        function() return ns.db.lure end,
        function(on) ns.db.lure = on end)

    AddHeader("Loot")
    AddCheck("Loot fish automatically", 0,
        function() return ns.db.loot end,
        function(on) ns.db.loot = on end)

    -- The Options window calls OnRefresh each time it shows the page. OnShow
    -- alone can be missed: a frame made without a parent counts as shown, so
    -- moving it onto a canvas that is already visible fires no OnShow.
    panel.OnRefresh = Refresh
    panel:SetScript("OnShow", Refresh)
    panel:Hide()
end

------------------------------------------------------------------------
-- Registration
------------------------------------------------------------------------

local category

function Page.Setup()
    if panel then return end
    BuildPanel()
    if Settings and Settings.RegisterCanvasLayoutCategory and Settings.RegisterAddOnCategory then
        category = Settings.RegisterCanvasLayoutCategory(panel, ns.PAGE_TITLE)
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
