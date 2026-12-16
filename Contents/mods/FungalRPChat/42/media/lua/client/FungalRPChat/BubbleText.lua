-- NOT licensed under the GPL, unlike the rest of this mod. This file ports Java code from Project Zomboid
-- (zombie.chat.ChatUtility.parseStringForChatBubble and RangeBasedChat.selectFont), which is
-- Copyright (C) The Indie Stone. Lua port: 2026 Fungusfriend.
--
-- Additional permission under GNU GPL version 3 section 7: If you modify this mod, or any covered work, by
-- combining it with this file (or a modified version of it), containing parts covered by the terms of Project
-- Zomboid's licence, the licensors of this mod grant you additional permission to convey the resulting work.

-- Copied from Chat Bubble Fix's Text.lua (the same port), so this mod doesn't need that one. Keep the two in step:
-- after a game update, diff the Java and update both.
--
-- Lua port of zombie.chat.ChatUtility.parseStringForChatBubble (build 42), which isn't exposed to Lua.
-- It turns chat text into the markup a speech bubble draws:
--   *red*text      -> [col=255,0,0]text[/]   (named colour or *r,g,b*)
--   *axe*          -> [img=Axe]               (item icon, at most 10 per message)
--   [br/] and [cdt= are removed.
-- Quirks of the Java version are kept on purpose, so a redrawn bubble matches the one vanilla draws.

require "FungalRPChat/Core"

local Text = {}
FungalRPChat.BubbleText = Text

local MAX_IMAGES = 10

-- Java's parseColorInt: Integer.parseInt, accepted only in 0..255.
local function parseColorInt(s)
    if not s:match("^[+-]?%d+$") then return -1 end
    local n = tonumber(s)
    if n == nil or n < 0 or n > 255 then return -1 end
    return n
end

-- Java String.split(","): keeps empty strings, but drops trailing empty ones.
local function splitComma(s)
    local parts = {}
    local start = 1
    while true do
        local i = string.find(s, ",", start, true)
        if not i then
            parts[#parts + 1] = string.sub(s, start)
            break
        end
        parts[#parts + 1] = string.sub(s, start, i - 1)
        start = i + 1
    end
    while #parts > 0 and parts[#parts] == "" do
        parts[#parts] = nil
    end
    return parts
end

-- Java's getColorString(input, false): "r,g,b" with 0-255 ints, or nil.
local function getColorString(input)
    if Colors.ColorExists(input) then
        local c = Colors.GetColorByName(input)
        return string.format("%d,%d,%d", c:getRed(), c:getGreen(), c:getBlue())
    end
    if #input <= 11 and string.find(input, ",", 1, true) then
        local parts = splitComma(input)
        if #parts == 3 then
            local r, g, b = parseColorInt(parts[1]), parseColorInt(parts[2]), parseColorInt(parts[3])
            if r ~= -1 and g ~= -1 and b ~= -1 then
                return string.format("%d,%d,%d", r, g, b)
            end
        end
    end
    return nil
end

-- Vanilla's icon table (Texture.collectAllIcons) maps lower-case names to every loaded "Item_*" and
-- "media/ui/Container_*" texture, stored without that prefix: "*axe*" becomes [img=Axe], and
-- TextDrawObject adds "Item_" (or "media/ui/Container_") back when it loads the texture. Lua can't list
-- textures, so this rebuilds the item part from item scripts. Container icons aren't covered: "*name*" for
-- one of those stays as text.
local iconMap = nil

local function buildIconMap()
    iconMap = {}
    local items = getScriptManager():getAllItems()
    for i = 0, items:size() - 1 do
        local icon = items:get(i):getIcon()
        if icon and icon ~= "" then
            icon = icon:gsub("^Item_", "")
            local key = string.lower(icon)
            if iconMap[key] == nil then
                if getTexture("Item_" .. icon) then
                    iconMap[key] = icon
                else
                    iconMap[key] = false
                end
            end
        end
    end
end

function Text.getIcon(name)
    if iconMap == nil then buildIconMap() end
    ---@diagnostic disable-next-line: need-check-nil -- buildIconMap sets it
    return iconMap[string.lower(name)] or nil
end

local function parseInner(str)
    str = str:gsub("%[br/%]", "")
    str = str:gsub("%[cdt=", "")

    local out = {}
    local test = {}
    local hasOpened = false
    local hasOpenedColor = false
    local imgCount = 0

    for i = 1, #str do
        local c = string.sub(str, i, i)
        if c == "*" then
            if not hasOpened then
                hasOpened = true
            else
                local s = table.concat(test)
                test = {}
                local colorStr = getColorString(s)
                if colorStr then
                    if hasOpenedColor then out[#out + 1] = "[/]" end
                    out[#out + 1] = "[col=" .. colorStr .. "]"
                    hasOpened = false
                    hasOpenedColor = true
                else
                    local isMusic = string.lower(s) == "music"
                    local icon = (imgCount < MAX_IMAGES) and (isMusic and "music" or Text.getIcon(s)) or nil
                    if icon then
                        if hasOpenedColor then
                            out[#out + 1] = "[/]"
                            hasOpenedColor = false
                        end
                        out[#out + 1] = "[img=" .. icon .. "]"
                        hasOpened = false
                        imgCount = imgCount + 1
                    else
                        -- Not a colour or icon: keep "*word" and treat this '*' as a new opener.
                        out[#out + 1] = "*"
                        out[#out + 1] = s
                    end
                end
            end
        elseif hasOpened then
            test[#test + 1] = c
        else
            out[#out + 1] = c
        end
    end

    if hasOpened then
        out[#out + 1] = "*"
        local s = table.concat(test)
        if s ~= "" then out[#out + 1] = s end
        -- Java closes an open colour only on this path.
        if hasOpenedColor then out[#out + 1] = "[/]" end
    end

    return table.concat(out)
end

-- Same as vanilla: on any error, return the text unchanged.
function Text.parseForBubble(str)
    if str == nil then return "" end
    local ok, result = pcall(parseInner, str)
    if ok then return result end
    FungalRPChat.log("parseForBubble failed: %s", tostring(result))
    return str
end

-- RangeBasedChat.selectFont: Dialogue, or Medium if any character is past the end of the Dialogue
-- font's character table. The table size depends on the language's font; 956 is the highest char id
-- in the default zomboidDialogue.fnt (build 42). Lua can't read the loaded font, so this is approximate
-- for languages with their own Dialogue font.
local DIALOGUE_CHAR_COUNT = 957

function Text.selectFont(str)
    for i = 1, #str do
        if string.byte(str, i) > DIALOGUE_CHAR_COUNT then
            return UIFont.Medium
        end
    end
    return UIFont.Dialogue
end

return Text
