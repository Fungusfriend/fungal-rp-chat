-- Copyright (C) 2026 Fungusfriend
-- SPDX-License-Identifier: GPL-3.0-or-later

-- Custom shouts: the Shout key (and the emote wheel's shout) says a random line from Options > Mods > Shout lines
-- (or Sneak shout lines while sneaking) instead of vanilla's "Hey!" / "Over here!".
--
-- IsoGameCharacter.Callout is only ever called from Lua, so it's replaced on the player class here. The replacement
-- runs the port of vanilla's Callout in Callout.lua (not GPL; see its header) with the line picked from the list.
-- Vanilla runs instead when the list is empty, in the tutorial, in single player, or when the server turns custom
-- shouts off (sandbox AllowCustomShouts). In multiplayer the server marks the character as having called out
-- from the world sound (animals react); in single player only vanilla can set that flag.

require "FungalRPChat/Core"
require "FungalRPChat/Text"
require "FungalRPChat/Options"
require "FungalRPChat/Callout"

local FRPC = FungalRPChat
local Text = FRPC.Text
local Options = FRPC.Options
local Callout = FRPC.Callout

local Shouts = {}
FRPC.Shouts = Shouts

Shouts.MAX_LENGTH = 100

function Shouts.lines(sneaking)
    local raw = sneaking and Options.sneakShouts:getValue() or Options.shouts:getValue()
    local out = {}
    for _, line in ipairs(Options.splitLines(raw)) do
        line = Text.sanitizeMessage(line, Shouts.MAX_LENGTH)
        if line ~= "" then out[#out + 1] = line end
    end
    return out
end

function Shouts.useCustom(chr)
    if not isClient() or not instanceof(chr, "IsoPlayer") or not chr:isLocalPlayer() then return false end
    if not FRPC.sandbox("AllowCustomShouts", true) then return false end
    if getCore():isTutorial() then return false end
    return #Shouts.lines(chr:isSneaking()) > 0
end

-- A random line from the list (useCustom checked it isn't empty).
function Shouts.pick(sneaking)
    local lines = Shouts.lines(sneaking)
    return lines[ZombRand(#lines) + 1]
end

-- Install -----------------------------------------------------------------------------------------------------------

local patched = {} -- __index tables already patched

local function classes()
    local ok, list = pcall(function()
        return { zombie.characters.IsoPlayer.class, zombie.characters.IsoGameCharacter.class }
    end)
    return ok and list or {}
end

local function install()
    local mts = __classmetatables
    if mts == nil then return false end
    local installed = false
    for _, cls in ipairs(classes()) do
        local mt = mts[cls]
        local index = mt and mt.__index
        if type(index) == "table" and index.Callout ~= nil and not patched[index] then
            local vanilla = index.Callout
            index.Callout = function(self, doAnim)
                local ok, custom = pcall(Shouts.useCustom, self)
                if not (ok and custom) then
                    if doAnim == nil then return vanilla(self) end
                    return vanilla(self, doAnim)
                end
                local done, err = pcall(Callout.run, self, doAnim, Shouts.pick(self:isSneaking()))
                if not done then
                    FRPC.info("custom shout failed, using vanilla: %s", tostring(err))
                    return vanilla(self)
                end
            end
            patched[index] = true
            installed = true
        end
    end
    return installed
end

if not install() then
    FRPC.info("Callout not found on the player class; custom shouts are off")
end

return Shouts
