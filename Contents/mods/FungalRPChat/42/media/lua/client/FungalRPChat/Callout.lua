-- NOT licensed under the GPL, unlike the rest of this mod. This file ports Java code from Project Zomboid
-- (IsoGameCharacter.Callout() and Callout(boolean)), which is Copyright (C) The Indie Stone.
-- Lua port: 2026 Fungusfriend.
--
-- Additional permission under GNU GPL version 3 section 7: If you modify this mod, or any covered work, by
-- combining it with this file (or a modified version of it), containing parts covered by the terms of Project
-- Zomboid's licence, the licensors of this mod grant you additional permission to convey the resulting work.

-- Vanilla's shout (bytecode, build 26486631), with the line said passed in by Shouts.lua:
--   radius 30 (90 with a megaphone in the main hand); sneaking: 6 (18), whisper voice
--   a shout item (whistle...) plays its sound and multiplies the radius, and replaces the voice
--   the voice is transmitted, a world sound draws zombies, and the line is said as a shout
-- Callout(doAnim) checks isCanShout first and plays the shout emote after.
-- After a game update, diff IsoGameCharacter.Callout in the bytecode dump.

require "FungalRPChat/Core"

local FRPC = FungalRPChat

local Callout = {}
FRPC.Callout = Callout

local function hasMegaphone(chr)
    local item = chr:getPrimaryHandItem()
    if item == nil or ItemTag == nil or ItemTag.MEGAPHONE == nil then return false end
    return item:hasTag(ItemTag.MEGAPHONE)
end

local function shoutItem(chr)
    local item = chr:getPrimaryHandItem()
    if item and item:getShoutType() then return item end
    item = chr:getSecondaryHandItem()
    if item and item:getShoutType() then return item end
    local worn = chr:getWornItems()
    if worn then
        for i = 0, worn:size() - 1 do
            local w = worn:get(i):getItem()
            if w and w:getShoutType() then return w end
        end
    end
    return nil
end

-- Callout(): shout `text`.
function Callout.shout(chr, text)
    local sneaking = chr:isSneaking()
    local mega = hasMegaphone(chr)
    local radius = mega and 90 or 30
    if sneaking then
        radius = mega and 18 or 6
        local psst = ZombRand(3) < 2 -- two of vanilla's three sneak lines are a "psst"
        chr:transmitPlayerVoiceSound((mega and "WhisperMegaphone" or "Whisper") .. (psst and "Psst" or "Hey"))
    else
        local item = shoutItem(chr)
        if item then
            chr:playSound(item:getShoutType())
            radius = math.floor(radius * item:getShoutMultiplier())
        else
            chr:transmitPlayerVoiceSound(mega and "ShoutMegaphoneHey" or "ShoutHey")
        end
    end
    getWorldSoundManager():addSound(chr, math.floor(chr:getX()), math.floor(chr:getY()), math.floor(chr:getZ()),
        radius, radius, false, 0, 1, false, true, false, false, true)
    chr:SayShout(text)
end

-- Callout(doAnim) when doAnim is given, Callout() when it's nil.
function Callout.run(chr, doAnim, text)
    if doAnim ~= nil and not chr:isCanShout() then return end
    Callout.shout(chr, text)
    if doAnim then chr:playEmote("shout") end
end

return Callout
