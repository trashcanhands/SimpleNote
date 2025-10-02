SimpleNotesData = {}
SimpleNotesSettings = {}

local currentItemLink = nil
local currentTab = "items"
local currentGenericNoteId = nil

function SimpleNotes_OnLoad()
    this:RegisterEvent("VARIABLES_LOADED")
    this:RegisterEvent("PLAYER_ENTERING_WORLD")
    
    SlashCmdList["SIMPLENOTES"] = SimpleNotes_SlashHandler
    SLASH_SIMPLENOTES1 = "/simplenotes"
    SLASH_SIMPLENOTES2 = "/sn"
end

function SimpleNotes_OnEvent()
    if event == "VARIABLES_LOADED" then
        SimpleNotes_InitializeData()
        SimpleNotes_CleanupData()
    elseif event == "PLAYER_ENTERING_WORLD" then
        DEFAULT_CHAT_FRAME:AddMessage("SimpleNotes: Loaded successfully")
    end
end

function SimpleNotes_InitializeData()
    if type(SimpleNotesData) ~= "table" then
        SimpleNotesData = {}
    end
    
    if type(SimpleNotesData.Items) ~= "table" then
        SimpleNotesData.Items = {}
    end
    
    if type(SimpleNotesData.Generic) ~= "table" then
        SimpleNotesData.Generic = {}
    end
    
    -- MIGRATION: Convert old generic notes format to new format
    if SimpleNotesData.Generic.notes and type(SimpleNotesData.Generic.notes) == "string" then
        local oldNotes = SimpleNotesData.Generic.notes
        local oldModified = SimpleNotesData.Generic.lastModified
        SimpleNotesData.Generic = {}
        if oldNotes and oldNotes ~= "" then
            local noteId = "note_" .. string.gsub(date("%Y-%m-%d %H:%M:%S"), "[%s:-]", "")
            SimpleNotesData.Generic[noteId] = {
                title = "Imported Note",
                notes = oldNotes,
                created = oldModified or date("%Y-%m-%d %H:%M:%S"),
                lastModified = oldModified or date("%Y-%m-%d %H:%M:%S")
            }
        end
    end
    
    if type(SimpleNotesSettings) ~= "table" then
        SimpleNotesSettings = {
            maxSavedItems = 50
        }
    else
        if SimpleNotesSettings.maxSavedItems == nil then
            SimpleNotesSettings.maxSavedItems = 50
        end
    end
end

function SimpleNotes_CleanupData()
    local itemCount = 0
    
    for itemLink, data in pairs(SimpleNotesData.Items) do
        if not data or type(data) ~= "table" or not data.name or data.name == "" then
            SimpleNotesData.Items[itemLink] = nil
        else
            itemCount = itemCount + 1
        end
    end
    
    if itemCount > SimpleNotesSettings.maxSavedItems then
        SimpleNotes_TrimOldItems()
    end
end

function SimpleNotes_TrimOldItems()
    local sortedItems = {}
    
    for itemLink, data in pairs(SimpleNotesData.Items) do
        table.insert(sortedItems, {
            link = itemLink, 
            data = data, 
            timestamp = data.lastModified or data.created or "1970-01-01 00:00:00"
        })
    end
    
    table.sort(sortedItems, function(a, b) return a.timestamp > b.timestamp end)
    
    for i = SimpleNotesSettings.maxSavedItems + 1, table.getn(sortedItems) do
        SimpleNotesData.Items[sortedItems[i].link] = nil
    end
end

function SimpleNotes_Frame_OnLoad()
    this:RegisterForDrag("LeftButton")
    SimpleNotes_ShowTab("items")
end

function SimpleNotes_ShowTab(tabName)
    SimpleNotesItemsPanel:Hide()
    SimpleNotesGenericPanel:Hide()
    
    SimpleNotesTabItems:Enable()
    SimpleNotesTabGeneric:Enable()
    
    if tabName == "items" then
        SimpleNotesItemsPanel:Show()
        SimpleNotesTabItems:Disable()
        SimpleNotes_RefreshItemsList()
    elseif tabName == "generic" then
        SimpleNotesGenericPanel:Show()
        SimpleNotesTabGeneric:Disable()
        SimpleNotes_RefreshGenericList()
    end
    
    currentTab = tabName
end

function SimpleNotes_ToggleFrame()
    if SimpleNotesFrame:IsVisible() then
        SimpleNotesFrame:Hide()
    else
        SimpleNotesFrame:Show()
    end
end

-- ============================================================================
-- ITEM FUNCTIONS
-- ============================================================================

function SimpleNotes_OpenAddItemChat()
    for i = 0, 4 do
        OpenBag(i)
    end

    local editBox = DEFAULT_CHAT_FRAME.editBox
    if editBox then
        editBox:Show()
        editBox:SetText("/sn additem ")
        editBox:SetFocus()
    else
        ChatFrame_OpenChat("/sn additem ")
    end
end

function SimpleNotes_ItemSlot_OnClick()
    if CursorHasItem() then
        SimpleNotes_ItemSlot_OnReceiveDrag()
    else
        SimpleNotes_OpenAddItemChat()
    end
end

function SimpleNotes_ItemSlot_OnEnter()
    GameTooltip:SetOwner(this, "ANCHOR_RIGHT")
    
    if CursorHasItem() then
        GameTooltip:SetText("Drop to add item")
        GameTooltip:AddLine("Will open input for item link", 0.0, 1.0, 0.0)
    elseif currentItemLink then
        local startPos = string.find(currentItemLink, "%[")
        local endPos = string.find(currentItemLink, "%]")
        
        if startPos and endPos then
            local itemName = string.sub(currentItemLink, startPos + 1, endPos - 1)
            GameTooltip:SetText(itemName)
            GameTooltip:AddLine("Click to change item", 0.7, 0.7, 0.7)
        else
            GameTooltip:SetText("Unknown Item")
        end
    else
        GameTooltip:SetText("Add item")
        GameTooltip:AddLine("Drag item here or click for input", 0.7, 0.7, 0.7)
    end
    GameTooltip:Show()
end

function SimpleNotes_ItemSlot_OnLeave()
    GameTooltip:Hide()
end

function SimpleNotes_ItemSlot_OnReceiveDrag()
    if CursorHasItem() then
        ClearCursor()
        SimpleNotes_OpenAddItemChat()
        DEFAULT_CHAT_FRAME:AddMessage("SimpleNotes: Now Shift+Left-Click the item to paste its link, then press Enter")
    end
end

function SimpleNotes_SetItemFromLink(itemLink)
    if not itemLink or itemLink == "" then
        DEFAULT_CHAT_FRAME:AddMessage("SimpleNotes: ERROR - No item link provided")
        return
    end
    
    if not string.find(itemLink, "|Hitem:") and not (string.find(itemLink, "%[") and string.find(itemLink, "%]")) then
        DEFAULT_CHAT_FRAME:AddMessage("SimpleNotes: Invalid item format. Use Shift+Click on items.")
        return
    end
    
    local itemName = ""
    local startPos, endPos
    
    if string.find(itemLink, "|Hitem:") then
        startPos = string.find(itemLink, "%[")
        endPos = string.find(itemLink, "%]")
        
        if startPos and endPos then
            itemName = string.sub(itemLink, startPos + 1, endPos - 1)
            currentItemLink = itemLink
        else
            DEFAULT_CHAT_FRAME:AddMessage("SimpleNotes: Could not parse item link")
            return
        end
        
    elseif string.find(itemLink, "%[") and string.find(itemLink, "%]") then
        startPos = string.find(itemLink, "%[")
        endPos = string.find(itemLink, "%]")
        itemName = string.sub(itemLink, startPos + 1, endPos - 1)
        currentItemLink = "|Hitem:0000|h" .. itemLink .. "|h"
        
    else
        DEFAULT_CHAT_FRAME:AddMessage("SimpleNotes: Invalid item format")
        return
    end
    
    SimpleNotesItemNameLabel:SetText(itemName)
    SimpleNotes_SetItemIcon(currentItemLink, itemName)
    
    if SimpleNotesData.Items[currentItemLink] and SimpleNotesData.Items[currentItemLink].notes then
        SimpleNotesItemTextBox:SetText(SimpleNotesData.Items[currentItemLink].notes)
    else
        SimpleNotesItemTextBox:SetText("")
    end
    
    SimpleNotesItemTextBox:SetFocus()
    DEFAULT_CHAT_FRAME:AddMessage("SimpleNotes: Loaded " .. itemName)
end

function SimpleNotes_SetItemIcon(itemLink, itemName)
    local itemTexture = nil
    
    if string.find(itemLink, "|Hitem:") and not string.find(itemLink, "|Hitem:0000|h") then
        local _, _, _, _, _, _, _, _, _, texture = GetItemInfo(itemLink)
        if texture then
            itemTexture = texture
            if not SimpleNotesData.Items[itemLink] then
                SimpleNotesData.Items[itemLink] = {}
            end
            SimpleNotesData.Items[itemLink].texture = texture
        end
    end
    
    if not itemTexture and SimpleNotesData.Items[itemLink] and SimpleNotesData.Items[itemLink].texture then
        itemTexture = SimpleNotesData.Items[itemLink].texture
    end
    
    if not itemTexture then
        itemTexture = SimpleNotes_GetFallbackIcon(itemName)
    end
    
    SimpleNotesItemSlotIcon:SetTexture(itemTexture)
    SimpleNotesItemSlotIcon:Show()
end

function SimpleNotes_GetFallbackIcon(itemName)
    local lowerName = string.lower(itemName)
    
    if string.find(lowerName, "sword") and not string.find(lowerName, "two") and not string.find(lowerName, "2h") then
        return "Interface\\Icons\\INV_Sword_04"
    elseif string.find(lowerName, "dagger") or string.find(lowerName, "knife") or string.find(lowerName, "blade") then
        return "Interface\\Icons\\INV_Weapon_ShortBlade_05"
    elseif string.find(lowerName, "mace") and not string.find(lowerName, "two") and not string.find(lowerName, "2h") then
        return "Interface\\Icons\\INV_Mace_01"
    elseif string.find(lowerName, "hammer") and not string.find(lowerName, "two") and not string.find(lowerName, "2h") then
        return "Interface\\Icons\\INV_Hammer_05"
    elseif string.find(lowerName, "axe") and not string.find(lowerName, "two") and not string.find(lowerName, "2h") then
        return "Interface\\Icons\\INV_Axe_09"
    elseif string.find(lowerName, "fist") or string.find(lowerName, "claw") or string.find(lowerName, "knuckle") then
        return "Interface\\Icons\\INV_Gauntlets_04"
    elseif (string.find(lowerName, "sword") and (string.find(lowerName, "two") or string.find(lowerName, "2h"))) or string.find(lowerName, "greatsword") or string.find(lowerName, "claymore") then
        return "Interface\\Icons\\INV_Sword_11"
    elseif (string.find(lowerName, "mace") and (string.find(lowerName, "two") or string.find(lowerName, "2h"))) or string.find(lowerName, "maul") then
        return "Interface\\Icons\\INV_Mace_07"
    elseif (string.find(lowerName, "axe") and (string.find(lowerName, "two") or string.find(lowerName, "2h"))) or string.find(lowerName, "battleaxe") then
        return "Interface\\Icons\\INV_Axe_12"
    elseif string.find(lowerName, "staff") or string.find(lowerName, "rod") then
        return "Interface\\Icons\\INV_Staff_01"
    elseif string.find(lowerName, "polearm") or string.find(lowerName, "spear") or string.find(lowerName, "halberd") then
        return "Interface\\Icons\\INV_Spear_07"
    elseif string.find(lowerName, "bow") then
        return "Interface\\Icons\\INV_Weapon_Bow_08"
    elseif string.find(lowerName, "crossbow") then
        return "Interface\\Icons\\INV_Weapon_Crossbow_02"
    elseif string.find(lowerName, "gun") or string.find(lowerName, "rifle") or string.find(lowerName, "musket") then
        return "Interface\\Icons\\INV_Weapon_Rifle_01"
    elseif string.find(lowerName, "wand") then
        return "Interface\\Icons\\INV_Wand_07"
    elseif string.find(lowerName, "thrown") or string.find(lowerName, "throwing") then
        return "Interface\\Icons\\INV_ThrowingKnife_04"
    elseif string.find(lowerName, "shield") or string.find(lowerName, "buckler") then
        return "Interface\\Icons\\INV_Shield_06"
    elseif string.find(lowerName, "tome") or string.find(lowerName, "grimoire") or string.find(lowerName, "codex") then
        return "Interface\\Icons\\INV_Misc_Book_09"
    elseif string.find(lowerName, "orb") then
        return "Interface\\Icons\\INV_Misc_Orb_01"
    elseif string.find(lowerName, "helm") or string.find(lowerName, "helmet") or string.find(lowerName, "hat") or string.find(lowerName, "cap") or string.find(lowerName, "crown") or string.find(lowerName, "circlet") and not string.find(lowerName, "mushroom") then
        if string.find(lowerName, "cloth") or string.find(lowerName, "silk") or string.find(lowerName, "linen") then
            return "Interface\\Icons\\INV_Helmet_08"
        elseif string.find(lowerName, "leather") then
            return "Interface\\Icons\\INV_Helmet_09"
        elseif string.find(lowerName, "mail") or string.find(lowerName, "chain") then
            return "Interface\\Icons\\INV_Helmet_03"
        elseif string.find(lowerName, "plate") then
            return "Interface\\Icons\\INV_Helmet_01"
        else
            return "Interface\\Icons\\INV_Helmet_03"
        end
    elseif string.find(lowerName, "chest") or string.find(lowerName, "robe") or string.find(lowerName, "tunic") or string.find(lowerName, "vest") or string.find(lowerName, "breastplate") or string.find(lowerName, "hauberk") and not string.find(lowerName, "enchant") then
        if string.find(lowerName, "cloth") or string.find(lowerName, "silk") or string.find(lowerName, "linen") or string.find(lowerName, "robe") then
            return "Interface\\Icons\\INV_Chest_Cloth_07"
        elseif string.find(lowerName, "leather") then
            return "Interface\\Icons\\INV_Chest_Leather_01"
        elseif string.find(lowerName, "mail") or string.find(lowerName, "chain") then
            return "Interface\\Icons\\INV_Chest_Chain_03"
        elseif string.find(lowerName, "plate") then
            return "Interface\\Icons\\INV_Chest_Plate06"
        else
            return "Interface\\Icons\\INV_Chest_Leather_01"
        end
    elseif string.find(lowerName, "legs") or string.find(lowerName, "leggings") or string.find(lowerName, "pants") or string.find(lowerName, "kilt") or string.find(lowerName, "greaves") then
        if string.find(lowerName, "cloth") or string.find(lowerName, "silk") or string.find(lowerName, "linen") then
            return "Interface\\Icons\\INV_Pants_08"
        else
            return "Interface\\Icons\\INV_Pants_03"
        end
    elseif string.find(lowerName, "boot") or string.find(lowerName, "shoe") or string.find(lowerName, "sandal") or string.find(lowerName, "slipper") then
        return "Interface\\Icons\\INV_Boots_05"
    elseif string.find(lowerName, "glove") or string.find(lowerName, "gauntlet") or string.find(lowerName, "hand") then
        return "Interface\\Icons\\INV_Gauntlets_04"
    elseif string.find(lowerName, "shoulder") or string.find(lowerName, "pauldron") or string.find(lowerName, "mantle") then
        return "Interface\\Icons\\INV_Shoulder_02"
    elseif string.find(lowerName, "belt") or string.find(lowerName, "waist") or string.find(lowerName, "girdle") or string.find(lowerName, "cord") then
        return "Interface\\Icons\\INV_Belt_03"
    elseif string.find(lowerName, "bracer") or string.find(lowerName, "wrist") or string.find(lowerName, "armband") then
        return "Interface\\Icons\\INV_Bracer_03"
    elseif string.find(lowerName, "cloak") or string.find(lowerName, "cape") or string.find(lowerName, "mantle") then
        return "Interface\\Icons\\INV_Misc_Cape_02"
    elseif string.find(lowerName, "ring") or string.find(lowerName, "band") then
        return "Interface\\Icons\\INV_Jewelry_Ring_02"
    elseif string.find(lowerName, "necklace") or string.find(lowerName, "amulet") or string.find(lowerName, "pendant") or string.find(lowerName, "choker") then
        return "Interface\\Icons\\INV_Jewelry_Necklace_03"
    elseif string.find(lowerName, "trinket") or string.find(lowerName, "talisman") or string.find(lowerName, "charm") then
        return "Interface\\Icons\\INV_Jewelry_Trinket_01"
    elseif string.find(lowerName, "bread") or string.find(lowerName, "biscuit") then
        return "Interface\\Icons\\INV_Misc_Food_12"
    elseif string.find(lowerName, "cheese") then
        return "Interface\\Icons\\INV_Misc_Food_04"
    elseif string.find(lowerName, "meat") or string.find(lowerName, "steak") or string.find(lowerName, "chop") or string.find(lowerName, "rib") then
        return "Interface\\Icons\\INV_Misc_Food_71"
    elseif string.find(lowerName, "fish") and not string.find(lowerName, "pole") then
        return "Interface\\Icons\\INV_Misc_Fish_20"
    elseif string.find(lowerName, "fruit") or string.find(lowerName, "apple") or string.find(lowerName, "berry") then
        return "Interface\\Icons\\INV_Misc_Food_09"
    elseif string.find(lowerName, "cake") or string.find(lowerName, "pie") then
        return "Interface\\Icons\\INV_Misc_Food_33"
    elseif string.find(lowerName, "food") then
        return "Interface\\Icons\\INV_Misc_Food_15"
    elseif string.find(lowerName, "water") or string.find(lowerName, "spring") then
        return "Interface\\Icons\\INV_Drink_07"
    elseif string.find(lowerName, "ale") or string.find(lowerName, "beer") or string.find(lowerName, "wine") or string.find(lowerName, "rum") then
        return "Interface\\Icons\\INV_Drink_03"
    elseif string.find(lowerName, "milk") then
        return "Interface\\Icons\\INV_Drink_09"
    elseif string.find(lowerName, "juice") then
        return "Interface\\Icons\\INV_Drink_17"
    elseif string.find(lowerName, "potion") then
        if string.find(lowerName, "health") or string.find(lowerName, "healing") then
            return "Interface\\Icons\\INV_Potion_52"
        elseif string.find(lowerName, "mana") then
            return "Interface\\Icons\\INV_Potion_76"
        else
            return "Interface\\Icons\\INV_Potion_01"
        end
    elseif string.find(lowerName, "elixir") then
        return "Interface\\Icons\\INV_Potion_01"
    elseif string.find(lowerName, "flask") then
        return "Interface\\Icons\\INV_Potion_17"
    elseif string.find(lowerName, "scroll") then
        return "Interface\\Icons\\INV_Scroll_03"
    elseif string.find(lowerName, "bandage") then
        return "Interface\\Icons\\INV_Misc_Bandage_01"
    elseif string.find(lowerName, "linen") then
        return "Interface\\Icons\\INV_Fabric_Linen_01"
    elseif string.find(lowerName, "wool") then
        return "Interface\\Icons\\INV_Fabric_Wool_01"
    elseif string.find(lowerName, "silk") then
        return "Interface\\Icons\\INV_Fabric_Silk_02"
    elseif string.find(lowerName, "mageweave") then
        return "Interface\\Icons\\INV_Fabric_Mageweave_01"
    elseif string.find(lowerName, "runecloth") then
        return "Interface\\Icons\\INV_Fabric_Purplefire_02"
    elseif string.find(lowerName, "cloth") then
        return "Interface\\Icons\\INV_Fabric_Linen_01"
    elseif string.find(lowerName, "leather") or string.find(lowerName, "hide") or string.find(lowerName, "skin") then
        if string.find(lowerName, "thick") then
            return "Interface\\Icons\\INV_Misc_LeatherScrap_05"
        elseif string.find(lowerName, "heavy") then
            return "Interface\\Icons\\INV_Misc_LeatherScrap_03"
        else
            return "Interface\\Icons\\INV_Misc_LeatherScrap_02"
        end
    elseif string.find(lowerName, "copper") and string.find(lowerName, "ore") then
        return "Interface\\Icons\\INV_Ore_Copper_01"
    elseif string.find(lowerName, "tin") and string.find(lowerName, "ore") then
        return "Interface\\Icons\\INV_Ore_Tin_01"
    elseif string.find(lowerName, "iron") and string.find(lowerName, "ore") then
        return "Interface\\Icons\\INV_Ore_Iron_01"
    elseif string.find(lowerName, "gold") and string.find(lowerName, "ore") then
        return "Interface\\Icons\\INV_Ore_Gold_01"
    elseif string.find(lowerName, "mithril") and string.find(lowerName, "ore") then
        return "Interface\\Icons\\INV_Ore_Mithril_01"
    elseif string.find(lowerName, "thorium") and string.find(lowerName, "ore") then
        return "Interface\\Icons\\INV_Ore_Thorium_01"
    elseif string.find(lowerName, "ore") then
        return "Interface\\Icons\\INV_Misc_Ore_01"
    elseif string.find(lowerName, "bar") or string.find(lowerName, "ingot") then
        return "Interface\\Icons\\INV_Ingot_03"
    elseif string.find(lowerName, "peacebloom") then
        return "Interface\\Icons\\INV_Misc_Flower_02"
    elseif string.find(lowerName, "silverleaf") then
        return "Interface\\Icons\\INV_Misc_Herb_07"
    elseif string.find(lowerName, "earthroot") then
        return "Interface\\Icons\\INV_Misc_Root_01"
    elseif string.find(lowerName, "mageroyal") then
        return "Interface\\Icons\\INV_Misc_Herb_03"
    elseif string.find(lowerName, "herb") or string.find(lowerName, "petal") or string.find(lowerName, "leaf") then
        return "Interface\\Icons\\INV_Misc_Herb_01"
    elseif string.find(lowerName, "diamond") then
        return "Interface\\Icons\\INV_Misc_Gem_Diamond_01"
    elseif string.find(lowerName, "ruby") then
        return "Interface\\Icons\\INV_Misc_Gem_Ruby_01"
    elseif string.find(lowerName, "sapphire") then
        return "Interface\\Icons\\INV_Misc_Gem_Sapphire_01"
    elseif string.find(lowerName, "emerald") then
        return "Interface\\Icons\\INV_Misc_Gem_Emerald_01"
    elseif string.find(lowerName, "gem") or string.find(lowerName, "stone") or string.find(lowerName, "crystal") then
        return "Interface\\Icons\\INV_Misc_Gem_01"
    elseif string.find(lowerName, "hammer") and string.find(lowerName, "smith") then
        return "Interface\\Icons\\INV_Hammer_05"
    elseif string.find(lowerName, "anvil") then
        return "Interface\\Icons\\INV_Misc_ArmorKit_17"
    elseif string.find(lowerName, "forge") then
        return "Interface\\Icons\\INV_Misc_ArmorKit_17"
    elseif string.find(lowerName, "needle") or string.find(lowerName, "thread") then
        return "Interface\\Icons\\INV_Misc_ArmorKit_08"
    elseif string.find(lowerName, "pick") or string.find(lowerName, "pickaxe") then
        return "Interface\\Icons\\INV_Pick_02"
    elseif string.find(lowerName, "skinning") and string.find(lowerName, "knife") then
        return "Interface\\Icons\\INV_Weapon_ShortBlade_01"
    elseif string.find(lowerName, "fishing") then
        return "Interface\\Icons\\inv_fishingpole_02"
    elseif string.find(lowerName, "book") or string.find(lowerName, "manual") then
        return "Interface\\Icons\\INV_Misc_Book_09"
    elseif string.find(lowerName, "formula: enchant") then
        return "Interface\\Icons\\inv_enchant_formulaepic_01"
    elseif string.find(lowerName, "pattern") or string.find(lowerName, "schematic") or string.find(lowerName, "plan") or string.find(lowerName, "recipe") then
        return "Interface\\Icons\\INV_Scroll_06"
    elseif string.find(lowerName, "key") then
        return "Interface\\Icons\\INV_Misc_Key_03"
    elseif string.find(lowerName, "letter") or string.find(lowerName, "note") or string.find(lowerName, "message") then
        return "Interface\\Icons\\INV_Letter_15"
    elseif string.find(lowerName, "head") and (string.find(lowerName, "orc") or string.find(lowerName, "troll") or string.find(lowerName, "kobold")) then
        return "Interface\\Icons\\INV_Misc_MonsterHead_03"
    elseif string.find(lowerName, "tooth") or string.find(lowerName, "fang") then
        return "Interface\\Icons\\INV_Misc_MonsterFang_01"
    elseif string.find(lowerName, "claw") then
        return "Interface\\Icons\\INV_Misc_MonsterClaw_04"
    elseif string.find(lowerName, "bag") or string.find(lowerName, "pouch") or string.find(lowerName, "pack") then
        return "Interface\\Icons\\INV_Misc_Bag_08"
    elseif string.find(lowerName, "quiver") then
        return "Interface\\Icons\\INV_Misc_Quiver_04"
    elseif string.find(lowerName, "arrow") then
        return "Interface\\Icons\\INV_Ammo_Arrow_02"
    elseif string.find(lowerName, "bullet") or string.find(lowerName, "shot") then
        return "Interface\\Icons\\INV_Ammo_Bullet_01"
    elseif string.find(lowerName, "totem") then
        return "Interface\\Icons\\INV_Relics_Totem_01"
    elseif string.find(lowerName, "libram") then
        return "Interface\\Icons\\INV_Relics_LibramofHope"
    elseif string.find(lowerName, "idol") then
        return "Interface\\Icons\\INV_Relics_IdolofHealth"
    elseif string.find(lowerName, "poison") then
        return "Interface\\Icons\\INV_Potion_32"
    elseif string.find(lowerName, "soul") and string.find(lowerName, "shard") then
        return "Interface\\Icons\\INV_Misc_Gem_Amethyst_02"
    else
        return "Interface\\Icons\\INV_Misc_QuestionMark"
    end
end

function SimpleNotes_RefreshItemsList()
    -- Safety check: ensure data is initialized
    if not SimpleNotesData or not SimpleNotesData.Items then
        DEFAULT_CHAT_FRAME:AddMessage("SimpleNotes: Data not initialized yet")
        return
    end
    
    -- Hide all buttons first
    for i = 1, 10 do
        local button = getglobal("SimpleNotesSavedItem" .. i)
        if button then
            button:Hide()
            button.itemLink = nil
            button.itemName = nil
        end
    end
    
    -- Populate buttons with saved items
    local count = 0
    for itemLink, data in pairs(SimpleNotesData.Items) do
        count = count + 1
        if count > 10 then break end
        
        local button = getglobal("SimpleNotesSavedItem" .. count)
        if button then
            local displayName = data.name or "Unknown"
            if string.len(displayName) > 20 then
                displayName = string.sub(displayName, 1, 20) .. "..."
            end
            
            button:SetText(displayName)
            button.itemLink = itemLink
            button.itemName = data.name or "Unknown"
            button:Show()
        end
    end
    
    DEFAULT_CHAT_FRAME:AddMessage("SimpleNotes: Showing " .. count .. " saved items")
end

function SimpleNotes_SaveItemNote()
    if not currentItemLink then
        DEFAULT_CHAT_FRAME:AddMessage("SimpleNotes: No item selected")
        return
    end
    
    local noteText = SimpleNotesItemTextBox:GetText()
    local itemName = SimpleNotesItemNameLabel:GetText()
    
    local itemTexture = nil
    if string.find(currentItemLink, "|Hitem:") then
        local _, _, itemRarity, _, _, _, _, _, _, texture = GetItemInfo(currentItemLink)
        itemTexture = texture
    end
    
    if not SimpleNotesData.Items[currentItemLink] then
        SimpleNotesData.Items[currentItemLink] = {
            name = itemName,
            created = date("%Y-%m-%d %H:%M:%S")
        }
    end
    
    if itemTexture then
        SimpleNotesData.Items[currentItemLink].texture = itemTexture
        SimpleNotesItemSlotIcon:SetTexture(itemTexture)
    end
    
    SimpleNotesData.Items[currentItemLink].notes = noteText
    SimpleNotesData.Items[currentItemLink].lastModified = date("%Y-%m-%d %H:%M:%S")
    
    DEFAULT_CHAT_FRAME:AddMessage("SimpleNotes: Saved note for " .. itemName)
    
    SimpleNotes_RefreshItemsList()
end

function SimpleNotes_DeleteItemNote()
    if not currentItemLink then
        DEFAULT_CHAT_FRAME:AddMessage("SimpleNotes: No item selected")
        return
    end
    
    local itemName = SimpleNotesItemNameLabel:GetText()
    
    if SimpleNotesData.Items[currentItemLink] then
        SimpleNotesData.Items[currentItemLink] = nil
        DEFAULT_CHAT_FRAME:AddMessage("SimpleNotes: Deleted note for " .. itemName)
        
        SimpleNotes_ClearItemSlot()
        SimpleNotes_RefreshItemsList()
    else
        DEFAULT_CHAT_FRAME:AddMessage("SimpleNotes: No saved note to delete")
    end
end

function SimpleNotes_ClearItemSlot()
    currentItemLink = nil
    SimpleNotesItemSlotIcon:Hide()
    SimpleNotesItemNameLabel:SetText("None selected")
    SimpleNotesItemTextBox:SetText("")
end

-- ============================================================================
-- GENERIC NOTES FUNCTIONS
-- ============================================================================

function SimpleNotes_CreateNewGenericNote()
    local timestamp = date("%Y-%m-%d %H:%M:%S")
    local noteId = "note_" .. string.gsub(timestamp, "[%s:-]", "")
    local title = "New Note " .. date("%H:%M")
    
    if not SimpleNotesData.Generic then
        SimpleNotesData.Generic = {}
    end
    
    SimpleNotesData.Generic[noteId] = {
        title = title,
        notes = "",
        created = timestamp,
        lastModified = timestamp
    }
    
    currentGenericNoteId = noteId
    SimpleNotes_LoadSelectedGenericNote()
    SimpleNotes_RefreshGenericList()
    
    DEFAULT_CHAT_FRAME:AddMessage("SimpleNotes: Created new note - " .. title)
end

function SimpleNotes_LoadSelectedGenericNote()
    -- Debug info
    DEFAULT_CHAT_FRAME:AddMessage("SimpleNotes DEBUG: Loading note ID: " .. tostring(currentGenericNoteId))
    
    if not currentGenericNoteId then
        DEFAULT_CHAT_FRAME:AddMessage("SimpleNotes DEBUG: No currentGenericNoteId")
        SimpleNotesGenericTextBox:SetText("")
        return
    end
    
    if not SimpleNotesData.Generic then
        DEFAULT_CHAT_FRAME:AddMessage("SimpleNotes DEBUG: No Generic data")
        SimpleNotesGenericTextBox:SetText("")
        return
    end
    
    if not SimpleNotesData.Generic[currentGenericNoteId] then
        DEFAULT_CHAT_FRAME:AddMessage("SimpleNotes DEBUG: Note ID not found in data")
        SimpleNotesGenericTextBox:SetText("")
        return
    end
    
    local noteData = SimpleNotesData.Generic[currentGenericNoteId]
    DEFAULT_CHAT_FRAME:AddMessage("SimpleNotes DEBUG: Found note data, title: " .. tostring(noteData.title))
    DEFAULT_CHAT_FRAME:AddMessage("SimpleNotes DEBUG: Note text length: " .. string.len(noteData.notes or ""))
    
    if noteData and noteData.notes then
        SimpleNotesGenericTextBox:SetText(noteData.notes)
        DEFAULT_CHAT_FRAME:AddMessage("SimpleNotes DEBUG: Set text box content")
    else
        SimpleNotesGenericTextBox:SetText("")
        DEFAULT_CHAT_FRAME:AddMessage("SimpleNotes DEBUG: No notes found, cleared text box")
    end
    
    SimpleNotesGenericTextBox:SetFocus()
end

function SimpleNotes_SelectGenericNote(noteId)
    if not noteId or not SimpleNotesData.Generic or not SimpleNotesData.Generic[noteId] then
        return
    end
    
    currentGenericNoteId = noteId
    SimpleNotes_LoadSelectedGenericNote()
    DEFAULT_CHAT_FRAME:AddMessage("SimpleNotes: Selected note - " .. SimpleNotesData.Generic[noteId].title)
end

function SimpleNotes_SaveGenericNote()
    if not currentGenericNoteId then
        SimpleNotes_CreateNewGenericNote()
        return
    end
    
    local noteText = SimpleNotesGenericTextBox:GetText()
    
    if not SimpleNotesData.Generic or not SimpleNotesData.Generic[currentGenericNoteId] then
        SimpleNotes_CreateNewGenericNote()
        return
    end
    
    -- Simple input dialog for note title
    local currentTitle = SimpleNotesData.Generic[currentGenericNoteId].title or "Untitled"
    
    -- For now, just save and let user rename later with /sn notename
    SimpleNotesData.Generic[currentGenericNoteId].notes = noteText
    SimpleNotesData.Generic[currentGenericNoteId].lastModified = date("%Y-%m-%d %H:%M:%S")
    
    -- Auto-generate title from first line if it's still default
    if string.find(currentTitle, "New Note") then
        local firstLine = string.gsub(noteText, "\n.*", "")
        if firstLine and string.len(firstLine) > 0 then
            firstLine = string.sub(firstLine, 1, 25)
            SimpleNotesData.Generic[currentGenericNoteId].title = firstLine
        end
    end
    
    DEFAULT_CHAT_FRAME:AddMessage("SimpleNotes: Saved note - " .. SimpleNotesData.Generic[currentGenericNoteId].title)
    DEFAULT_CHAT_FRAME:AddMessage("SimpleNotes: Use '/sn notename [new title]' to rename")
    SimpleNotes_RefreshGenericList()
end

function SimpleNotes_QuickSaveNote()
    if not currentGenericNoteId then
        SimpleNotes_CreateNewGenericNote()
        -- Don't return, continue with save
    end
    
    local noteText = SimpleNotesGenericTextBox:GetText()
    
    -- Ensure we have a note to save to
    if not SimpleNotesData.Generic or not SimpleNotesData.Generic[currentGenericNoteId] then
        SimpleNotes_CreateNewGenericNote()
    end
    
    SimpleNotesData.Generic[currentGenericNoteId].notes = noteText
    SimpleNotesData.Generic[currentGenericNoteId].lastModified = date("%Y-%m-%d %H:%M:%S")
    
    -- Auto-generate title from first line if it's still default
    if string.find(SimpleNotesData.Generic[currentGenericNoteId].title, "New Note") then
        local firstLine = string.gsub(noteText, "\n.*", "")
        if firstLine and string.len(firstLine) > 0 then
            firstLine = string.sub(firstLine, 1, 25)
            SimpleNotesData.Generic[currentGenericNoteId].title = firstLine
        end
    end
    
    DEFAULT_CHAT_FRAME:AddMessage("SimpleNotes: Quick saved - " .. SimpleNotesData.Generic[currentGenericNoteId].title)
    SimpleNotes_RefreshGenericList()
end

function SimpleNotes_DeleteGenericNote()
    if not currentGenericNoteId then
        DEFAULT_CHAT_FRAME:AddMessage("SimpleNotes: No note selected")
        return
    end
    
    if SimpleNotesData.Generic and SimpleNotesData.Generic[currentGenericNoteId] then
        local title = SimpleNotesData.Generic[currentGenericNoteId].title
        SimpleNotesData.Generic[currentGenericNoteId] = nil
        
        currentGenericNoteId = nil
        SimpleNotesGenericTextBox:SetText("")
        
        SimpleNotes_RefreshGenericList()
        DEFAULT_CHAT_FRAME:AddMessage("SimpleNotes: Deleted note - " .. title)
    else
        DEFAULT_CHAT_FRAME:AddMessage("SimpleNotes: No note to delete")
    end
end

function SimpleNotes_ClearGenericNotes()
    currentGenericNoteId = nil
    SimpleNotesGenericTextBox:SetText("")
    DEFAULT_CHAT_FRAME:AddMessage("SimpleNotes: Cleared current note")
end

function SimpleNotes_RefreshGenericList()
    for i = 1, 50 do
        local button = getglobal("SimpleNotesSavedGeneric" .. i)
        if button then
            button:Hide()
            button.noteId = nil
            button.noteTitle = nil
        end
    end
    
    if not SimpleNotesData.Generic then
        SimpleNotesData.Generic = {}
        return
    end
    
    local noteCount = 0
    local sortedNotes = {}
    
    for noteId, data in pairs(SimpleNotesData.Generic) do
        if data and data.title then
            noteCount = noteCount + 1
            table.insert(sortedNotes, {id = noteId, data = data})
        end
    end
    
    table.sort(sortedNotes, function(a, b) 
        local aTime = a.data.lastModified or a.data.created or "1970-01-01 00:00:00"
        local bTime = b.data.lastModified or b.data.created or "1970-01-01 00:00:00"
        return aTime > bTime
    end)
    
    for i = 1, noteCount do
        local button = getglobal("SimpleNotesSavedGeneric" .. i)
        if not button then
            button = CreateFrame("Button", "SimpleNotesSavedGeneric" .. i, SimpleNotesSavedGenericContent, "SimpleNotesSavedGenericTemplate")
            button:SetPoint("TOPLEFT", 4, -(i-1) * 20 - 5)
        end
        
        if sortedNotes[i] then
            local displayTitle = sortedNotes[i].data.title or "Untitled"
            if string.len(displayTitle) > 25 then
                displayTitle = string.sub(displayTitle, 1, 25) .. "..."
            end
            
            button:SetText(displayTitle)
            button.noteId = sortedNotes[i].id
            button.noteTitle = sortedNotes[i].data.title or "Untitled"
            button:Show()
        end
    end
    
    local contentHeight = math.max(200, noteCount * 20 + 10)
    SimpleNotesSavedGenericContent:SetHeight(contentHeight)
    SimpleNotes_UpdateSavedGenericScrollBar()
    
    DEFAULT_CHAT_FRAME:AddMessage("SimpleNotes: Showing " .. noteCount .. " saved notes")
end

function SimpleNotes_RenameCurrentNote(newTitle)
    if not currentGenericNoteId then
        DEFAULT_CHAT_FRAME:AddMessage("SimpleNotes: No note selected")
        return
    end
    
    if not newTitle or newTitle == "" then
        DEFAULT_CHAT_FRAME:AddMessage("SimpleNotes: Please provide a title")
        return
    end
    
    if SimpleNotesData.Generic and SimpleNotesData.Generic[currentGenericNoteId] then
        SimpleNotesData.Generic[currentGenericNoteId].title = newTitle
        SimpleNotesData.Generic[currentGenericNoteId].lastModified = date("%Y-%m-%d %H:%M:%S")
        
        DEFAULT_CHAT_FRAME:AddMessage("SimpleNotes: Renamed note to '" .. newTitle .. "'")
        SimpleNotes_RefreshGenericList()
    else
        DEFAULT_CHAT_FRAME:AddMessage("SimpleNotes: No note to rename")
    end
end

-- ============================================================================
-- SCROLL FUNCTIONS
-- ============================================================================

function SimpleNotes_SavedItemsScroll_OnMouseWheel()
    local scrollBar = SimpleNotesSavedItemsScrollBar
    local scrollStep = 3
    
    if arg1 > 0 then
        scrollBar:SetValue(scrollBar:GetValue() - scrollStep)
    else
        scrollBar:SetValue(scrollBar:GetValue() + scrollStep)
    end
end

function SimpleNotes_SavedItemsScrollBar_OnValueChanged()
    local scrollFrame = SimpleNotesSavedItemsScrollFrame
    local scrollBar = SimpleNotesSavedItemsScrollBar
    
    scrollFrame:SetVerticalScroll(scrollBar:GetValue())
end

function SimpleNotes_UpdateSavedItemsScrollBar()
    local scrollFrame = SimpleNotesSavedItemsScrollFrame
    local scrollBar = SimpleNotesSavedItemsScrollBar
    local scrollChild = SimpleNotesSavedItemsContent
    
    local scrollChildHeight = scrollChild:GetHeight()
    local scrollFrameHeight = scrollFrame:GetHeight()
    
    if scrollChildHeight > scrollFrameHeight then
        local maxScroll = scrollChildHeight - scrollFrameHeight
        scrollBar:SetMinMaxValues(0, maxScroll)
        scrollBar:SetValueStep(1)
        scrollBar:Show()
    else
        scrollBar:Hide()
    end
end

function SimpleNotes_ItemTextScroll_OnMouseWheel()
    local scrollBar = SimpleNotesItemTextScrollBar
    local scrollStep = 20
    
    if arg1 > 0 then
        scrollBar:SetValue(scrollBar:GetValue() - scrollStep)
    else
        scrollBar:SetValue(scrollBar:GetValue() + scrollStep)
    end
end

function SimpleNotes_ItemTextScrollBar_OnValueChanged()
    local scrollFrame = SimpleNotesItemTextScrollFrame
    local scrollBar = SimpleNotesItemTextScrollBar
    
    scrollFrame:SetVerticalScroll(scrollBar:GetValue())
end

function SimpleNotes_ItemTextBox_OnTextChanged()
    SimpleNotes_UpdateItemTextScrollBar()
end

function SimpleNotes_UpdateItemTextScrollBar()
    local scrollFrame = SimpleNotesItemTextScrollFrame
    local scrollBar = SimpleNotesItemTextScrollBar
    local editBox = SimpleNotesItemTextBox
    
    local textHeight = editBox:GetHeight()
    local scrollFrameHeight = scrollFrame:GetHeight()
    
    if textHeight > scrollFrameHeight then
        local maxScroll = textHeight - scrollFrameHeight
        scrollBar:SetMinMaxValues(0, maxScroll)
        scrollBar:SetValueStep(1)
        scrollBar:Show()
    else
        scrollBar:Hide()
    end
end

function SimpleNotes_GenericTextScroll_OnMouseWheel()
    local scrollBar = SimpleNotesGenericTextScrollBar
    local scrollStep = 20
    
    if arg1 > 0 then
        scrollBar:SetValue(scrollBar:GetValue() - scrollStep)
    else
        scrollBar:SetValue(scrollBar:GetValue() + scrollStep)
    end
end

function SimpleNotes_GenericTextScrollBar_OnValueChanged()
    local scrollFrame = SimpleNotesGenericTextScrollFrame
    local scrollBar = SimpleNotesGenericTextScrollBar
    
    scrollFrame:SetVerticalScroll(scrollBar:GetValue())
end

function SimpleNotes_GenericTextBox_OnTextChanged()
    SimpleNotes_UpdateGenericTextScrollBar()
end

function SimpleNotes_UpdateGenericTextScrollBar()
    local scrollFrame = SimpleNotesGenericTextScrollFrame
    local scrollBar = SimpleNotesGenericTextScrollBar
    local editBox = SimpleNotesGenericTextBox
    
    local textHeight = editBox:GetHeight()
    local scrollFrameHeight = scrollFrame:GetHeight()
    
    if textHeight > scrollFrameHeight then
        local maxScroll = textHeight - scrollFrameHeight
        scrollBar:SetMinMaxValues(0, maxScroll)
        scrollBar:SetValueStep(1)
        scrollBar:Show()
    else
        scrollBar:Hide()
    end
end

function SimpleNotes_SavedGenericScroll_OnMouseWheel()
    local scrollBar = SimpleNotesSavedGenericScrollBar
    local scrollStep = 3
    
    if arg1 > 0 then
        scrollBar:SetValue(scrollBar:GetValue() - scrollStep)
    else
        scrollBar:SetValue(scrollBar:GetValue() + scrollStep)
    end
end

function SimpleNotes_SavedGenericScrollBar_OnValueChanged()
    local scrollFrame = SimpleNotesSavedGenericScrollFrame
    local scrollBar = SimpleNotesSavedGenericScrollBar
    
    scrollFrame:SetVerticalScroll(scrollBar:GetValue())
end

function SimpleNotes_UpdateSavedGenericScrollBar()
    local scrollFrame = SimpleNotesSavedGenericScrollFrame
    local scrollBar = SimpleNotesSavedGenericScrollBar
    local scrollChild = SimpleNotesSavedGenericContent
    
    local scrollChildHeight = scrollChild:GetHeight()
    local scrollFrameHeight = scrollFrame:GetHeight()
    
    if scrollChildHeight > scrollFrameHeight then
        local maxScroll = scrollChildHeight - scrollFrameHeight
        scrollBar:SetMinMaxValues(0, maxScroll)
        scrollBar:SetValueStep(1)
        scrollBar:Show()
    else
        scrollBar:Hide()
    end
end

function SimpleNotes_Frame_OnKeyDown()
    if arg1 == "ESCAPE" then
        SimpleNotesFrame:Hide()
    end
end

-- ============================================================================
-- SLASH COMMAND HANDLER
-- ============================================================================

function SimpleNotes_SlashHandler(msg)
    msg = msg or ""
    msg = string.gsub(msg, "^%s+", "")
    
    local command = ""
    local rest = ""
    
    local spacePos = string.find(msg, " ")
    if spacePos then
        command = string.sub(msg, 1, spacePos - 1)
        rest = string.sub(msg, spacePos + 1)
        rest = string.gsub(rest, "^%s+", "")
    else
        command = msg
    end
    
    command = string.lower(command)
    
    if command == "" or command == "help" then
        DEFAULT_CHAT_FRAME:AddMessage("=== SimpleNotes Commands ===")
        DEFAULT_CHAT_FRAME:AddMessage("/sn ui - Open/close interface")
        DEFAULT_CHAT_FRAME:AddMessage("/sn additem [link] - Add item by link")
        DEFAULT_CHAT_FRAME:AddMessage("/sn notename [title] - Rename current note")
        DEFAULT_CHAT_FRAME:AddMessage("/sn cleanup - Clean up old data")
        
    elseif command == "ui" or command == "interface" then
        SimpleNotes_ToggleFrame()
        
    elseif command == "additem" then
        if rest and rest ~= "" then
            SimpleNotes_SetItemFromLink(rest)
        else
            DEFAULT_CHAT_FRAME:AddMessage("Usage: /sn additem [item link]")
            DEFAULT_CHAT_FRAME:AddMessage("Shift+Left-click items to get links")
        end
        
    elseif command == "notename" then
        if rest and rest ~= "" then
            SimpleNotes_RenameCurrentNote(rest)
        else
            DEFAULT_CHAT_FRAME:AddMessage("Usage: /sn notename [new title]")
        end
        
    elseif command == "cleanup" then
        SimpleNotes_CleanupData()
        DEFAULT_CHAT_FRAME:AddMessage("SimpleNotes: Data cleanup completed")
        
    else
        DEFAULT_CHAT_FRAME:AddMessage("Unknown command. Type /sn help for commands")
    end
end