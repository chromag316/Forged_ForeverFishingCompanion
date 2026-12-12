local _, ns = ...

-- One key, bound in Options > Keybindings > AddOns, drives a hidden secure
-- button. Each press does the next step that's missing:
--   1. no fishing pole on: equip the best pole from the bags (remembering
--      the weapons it replaces),
--   2. no lure on the pole: apply the best lure the fishing skill allows,
--   3. otherwise cast Fishing.
-- While Fishing channels, the same key is bound to Interact With Target, so
-- the next press reels in the bobber, and the catch is looted even with the
-- game's Auto Loot off. After a break the weapons go back on.

local BUTTON_NAME = "ForgedForeverFishingButton"
local TITLE = "|cfff07d30Forged|r Forever Fishing Companion"

-- The section name on Blizzard's key bindings page (Bindings.xml category).
BINDING_CATEGORY_FORGEDFOREVERFISHING = "Forever Fishing Companion"
_G["BINDING_NAME_CLICK " .. BUTTON_NAME .. ":LeftButton"] = "Cast/Reel in"
ns.BINDING = "CLICK " .. BUTTON_NAME .. ":LeftButton"
ns.TITLE = TITLE
ns.PAGE_TITLE = "Forever Fishing Companion"   -- Options > AddOns list and page header

local MAIN_HAND, OFF_HAND = 16, 17
local WEAPON_CLASS = 2
local POLE_SUBCLASS = 20
local LURE_RETRY = 3          -- seconds before a lure that didn't take is tried again
local REEL_RANGE = "30"       -- soft interact range while fishing, in yards

-- Retail's single Fishing spell first, then the classic ranks, highest first.
local FISHING_SPELLS = { 131474, 18248, 7732, 7731, 7620 }

-- Fishing bonus of the known poles; any other pole counts as +0.
local POLE_BONUS = {
    [6256] = 0,    -- Fishing Pole
    [12225] = 3,   -- Blump Family Fishing Pole
    [6365] = 5,    -- Strong Fishing Pole
    [6366] = 15,   -- Darkwood Fishing Pole
    [6367] = 20,   -- Big Iron Fishing Pole
    [19022] = 25,  -- Nat Pagle's Extreme Angler FC-5000
    [19970] = 35,  -- Arcanite Fishing Pole
}

-- Lures, best first, with the fishing skill each needs.
local LURES = {
    { id = 6533, skill = 100 },  -- Aquadynamic Fish Attractor, +100
    { id = 7307, skill = 100 },  -- Flesh Eating Worm, +75
    { id = 6532, skill = 100 },  -- Bright Baubles, +75
    { id = 6811, skill = 50 },   -- Aquadynamic Fish Lens, +50
    { id = 6530, skill = 50 },   -- Nightcrawlers, +50
    { id = 6529, skill = 1 },    -- Shiny Bauble, +25
}

ns.RESTORE_DELAYS = { 15, 30, 60 }   -- seconds; 0 = never put weapons back
local DEFAULTS = { swap = true, restoreDelay = 15, lure = true, loot = true }

local db, chardb
local fishingName            -- localized name of the Fishing spell
local fishing = false        -- Fishing is channeling
local restoreTimer
local lastLureTry = 0

local function Print(text)
    print(TITLE .. ": " .. text)
end

------------------------------------------------------------------------
-- Items
------------------------------------------------------------------------

local function IsPole(item)
    if not item then return false end
    local _, _, _, _, _, classID, subclassID = C_Item.GetItemInfoInstant(item)
    return classID == WEAPON_CLASS and subclassID == POLE_SUBCLASS
end

local function IsPoleEquipped()
    return IsPole(GetInventoryItemID("player", MAIN_HAND))
end

local function HasLure()
    return (GetWeaponEnchantInfo()) and true or false
end

-- Calls fn(itemID) for every item in the bags; stops at the first true.
local function EachBagItem(fn)
    for bag = 0, NUM_BAG_SLOTS do
        for slot = 1, C_Container.GetContainerNumSlots(bag) do
            local itemID = C_Container.GetContainerItemID(bag, slot)
            if itemID and fn(itemID) then return end
        end
    end
end

local function BestPoleInBags()
    local best, bestBonus
    EachBagItem(function(itemID)
        if IsPole(itemID) then
            local bonus = POLE_BONUS[itemID] or 0
            if not bestBonus or bonus > bestBonus then
                best, bestBonus = itemID, bonus
            end
        end
    end)
    return best
end

-- Base fishing skill, or nil if the game doesn't say.
local function FishingSkill()
    if not GetProfessions then return nil end
    local fish = select(4, GetProfessions())
    if not fish then return nil end
    local _, _, rank = GetProfessionInfo(fish)
    return rank
end

local function BestLureInBags()
    local skill = FishingSkill()
    for _, lure in ipairs(LURES) do
        if (not skill or skill >= lure.skill) and C_Item.GetItemCount(lure.id) > 0 then
            return lure.id
        end
    end
end

local function KnownFishingSpell()
    for _, spellID in ipairs(FISHING_SPELLS) do
        if IsPlayerSpell(spellID) or (C_SpellBook and C_SpellBook.IsSpellKnown and C_SpellBook.IsSpellKnown(spellID)) then
            return spellID
        end
    end
end

------------------------------------------------------------------------
-- Weapons
------------------------------------------------------------------------

local function SaveWeapons()
    local mainHand = GetInventoryItemLink("player", MAIN_HAND)
    if not mainHand then return end   -- nothing to put back
    chardb.weapons = { mainHand = mainHand, offHand = GetInventoryItemLink("player", OFF_HAND) }
end

local function CancelRestore()
    if restoreTimer then
        restoreTimer:Cancel()
        restoreTimer = nil
    end
end

-- force: also while Fishing channels (combat started).
local function RestoreWeapons(force)
    CancelRestore()
    local weapons = chardb.weapons
    if not weapons or (fishing and not force) or not IsPoleEquipped() then return end
    C_Item.EquipItemByName(weapons.mainHand, MAIN_HAND)
    if weapons.offHand then
        -- After the main hand has landed, or a two-hander would take it off again.
        C_Timer.After(0.5, function()
            if not IsPoleEquipped() then
                C_Item.EquipItemByName(weapons.offHand, OFF_HAND)
            end
        end)
    end
end

local function ScheduleRestore()
    CancelRestore()
    local delay = db.restoreDelay
    if not chardb.weapons or not delay or delay <= 0 then return end
    restoreTimer = C_Timer.NewTimer(delay, RestoreWeapons)
end

------------------------------------------------------------------------
-- The button
------------------------------------------------------------------------

local button = CreateFrame("Button", BUTTON_NAME, UIParent, "SecureActionButtonTemplate")
button:RegisterForClicks("AnyDown")
button:SetAttribute("useOnKeyDown", true)

local function ClearAction()
    button:SetAttribute("type", nil)
    button:SetAttribute("spell", nil)
    button:SetAttribute("item", nil)
    button:SetAttribute("target-slot", nil)
end

-- Sets up what this press does. Runs before the secure click, out of combat
-- only (attributes are locked in combat, and the action was cleared when
-- combat started).
button:SetScript("PreClick", function()
    if InCombatLockdown() then return end
    ClearAction()

    local spellID = KnownFishingSpell()
    if not spellID then
        Print("you don't know Fishing.")
        return
    end

    if not IsPoleEquipped() and db.swap then
        local pole = BestPoleInBags()
        if pole then
            SaveWeapons()
            C_Item.EquipItemByName(pole, MAIN_HAND)
            return
        end
    end

    if db.lure and IsPoleEquipped() and not HasLure() and GetTime() - lastLureTry > LURE_RETRY then
        local lure = BestLureInBags()
        if lure then
            lastLureTry = GetTime()
            button:SetAttribute("type", "item")
            button:SetAttribute("item", "item:" .. lure)
            button:SetAttribute("target-slot", MAIN_HAND)
            return
        end
    end

    button:SetAttribute("type", "spell")
    button:SetAttribute("spell", spellID)
end)

------------------------------------------------------------------------
-- Reeling in: while Fishing channels, the key is Interact With Target, and
-- soft targeting reaches the bobber.
------------------------------------------------------------------------

local REEL_CVARS = { softTargetInteract = "3", softTargetInteractRange = REEL_RANGE }

local function RestoreCVars()
    if not chardb.cvars then return end
    for name, value in pairs(chardb.cvars) do
        SetCVar(name, value)
    end
    chardb.cvars = nil
end

local function StartReel()
    if InCombatLockdown() then return end
    if not chardb.cvars then
        chardb.cvars = {}
        for name, value in pairs(REEL_CVARS) do
            chardb.cvars[name] = GetCVar(name)
            SetCVar(name, value)
        end
    end
    for _, key in ipairs({ GetBindingKey(ns.BINDING) }) do
        SetOverrideBinding(button, true, key, "INTERACTTARGET")
    end
end

-- When the cast ends the key goes back to casting at once, so the next cast
-- is one press away. The targeting settings stay until the fish's loot
-- window closes, or REEL_LINGER seconds if none opens (nothing bit, or the
-- cast was cut).
local REEL_LINGER = 2
local stopTimer
local looting = false   -- the loot window after a cast is open

local function CancelStop()
    if stopTimer then
        stopTimer:Cancel()
        stopTimer = nil
    end
end

local function ReleaseKey()
    if InCombatLockdown() then return end
    ClearOverrideBindings(button)
end

local function StopReel()
    CancelStop()
    looting = false
    if InCombatLockdown() then return end
    ReleaseKey()
    RestoreCVars()
end

local function StopReelLater()
    ReleaseKey()
    CancelStop()
    stopTimer = C_Timer.NewTimer(REEL_LINGER, function()
        stopTimer = nil
        if not looting then StopReel() end
    end)
end

local function IsFishing(spellID)
    if not spellID then return false end
    for _, id in ipairs(FISHING_SPELLS) do
        if id == spellID then return true end
    end
    return fishingName ~= nil and C_Spell.GetSpellName(spellID) == fishingName
end

------------------------------------------------------------------------
-- Events
------------------------------------------------------------------------

local events = CreateFrame("Frame")
events:RegisterEvent("PLAYER_LOGIN")
events:RegisterEvent("PLAYER_REGEN_DISABLED")
events:RegisterEvent("PLAYER_REGEN_ENABLED")
events:RegisterEvent("PLAYER_EQUIPMENT_CHANGED")
events:RegisterUnitEvent("UNIT_SPELLCAST_CHANNEL_START", "player")
events:RegisterUnitEvent("UNIT_SPELLCAST_CHANNEL_STOP", "player")
events:RegisterEvent("LOOT_READY")
events:RegisterEvent("LOOT_OPENED")
events:RegisterEvent("LOOT_CLOSED")

local handlers = {}

function handlers.PLAYER_LOGIN()
    ForgedForeverFishingCompanionDB = ForgedForeverFishingCompanionDB or {}
    ForgedForeverFishingCompanionCharDB = ForgedForeverFishingCompanionCharDB or {}
    db, chardb = ForgedForeverFishingCompanionDB, ForgedForeverFishingCompanionCharDB
    for key, value in pairs(DEFAULTS) do
        if db[key] == nil then db[key] = value end
    end
    -- A delay that's no longer offered (0.1.0 had 5, 10 and 20 s).
    if db.restoreDelay ~= 0 and not tContains(ns.RESTORE_DELAYS, db.restoreDelay) then
        db.restoreDelay = DEFAULTS.restoreDelay
    end
    ns.db = db
    fishingName = C_Spell.GetSpellName(KnownFishingSpell() or FISHING_SPELLS[#FISHING_SPELLS])
    -- Left over if the game closed mid-cast.
    RestoreCVars()
    if not IsPoleEquipped() then chardb.weapons = nil end
    ns.SettingsPage.Setup()
end

function handlers.PLAYER_REGEN_DISABLED()
    -- Last chance to touch the button before combat locks it.
    ClearAction()
    StopReel()
    if db.restoreDelay and db.restoreDelay > 0 then
        RestoreWeapons(true)
    end
end

function handlers.PLAYER_REGEN_ENABLED()
    -- A swap that failed in combat, or a timer that ran out during it.
    if not fishing and not restoreTimer and db.restoreDelay and db.restoreDelay > 0 then
        RestoreWeapons()
    end
end

function handlers.PLAYER_EQUIPMENT_CHANGED(slot)
    if slot == MAIN_HAND and not IsPoleEquipped() then
        -- Weapons are back on, or the pole came off by hand: nothing to restore.
        chardb.weapons = nil
        CancelRestore()
    end
end

function handlers.UNIT_SPELLCAST_CHANNEL_START(_, _, spellID)
    if not IsFishing(spellID) then return end
    fishing = true
    CancelStop()
    CancelRestore()
    StartReel()
end

function handlers.UNIT_SPELLCAST_CHANNEL_STOP()
    if not fishing then return end
    fishing = false
    StopReelLater()
    ScheduleRestore()
end

-- Fishing loot is taken even with the game's Auto Loot off. autoLoot is
-- true when the game loots by itself (Auto Loot, or its modifier key).
function handlers.LOOT_READY(autoLoot)
    if autoLoot or not db.loot or not IsFishingLoot() then return end
    for slot = GetNumLootItems(), 1, -1 do
        LootSlot(slot)
    end
end

function handlers.LOOT_OPENED()
    if stopTimer then
        CancelStop()
        looting = true
    end
end

function handlers.LOOT_CLOSED()
    if looting then StopReel() end
end

events:SetScript("OnEvent", function(_, event, ...)
    handlers[event](...)
end)

------------------------------------------------------------------------
-- Slash command
------------------------------------------------------------------------

SLASH_FORGEDFOREVERFISHING1 = "/ffish"
SlashCmdList.FORGEDFOREVERFISHING = function()
    ns.SettingsPage.Open()
end
