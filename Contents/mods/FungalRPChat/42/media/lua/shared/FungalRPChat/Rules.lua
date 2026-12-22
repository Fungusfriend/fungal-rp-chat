-- Copyright (C) 2026 Fungusfriend
-- SPDX-License-Identifier: GPL-3.0-or-later

-- Server-side rules kept free of game calls so the offline tests can check them: who hears a relayed message,
-- what typing indicator each player sees, and the action (Moodle) bonus.

require "FungalRPChat/Core"
local FRPC = FungalRPChat

local Rules = {}
FRPC.Rules = Rules

-- What one listener gets for a relayed message: "full", "placeholder", or nil (nothing).
--   stream: entry of FRPC.STREAMS (not vanilla)
--   dist:   FRPC.distance from the speaker
--   who:    { speaker = bool, deaf = bool, hardOfHearing = bool }
function Rules.classify(stream, dist, who)
    who = who or {}
    if who.speaker then return "full" end
    local range = FRPC.streamRange(stream) or 0
    local spoken = stream.kind == "speech"
    if spoken and who.deaf then
        range = -1
    elseif spoken and who.hardOfHearing then
        range = math.max(1, range * 0.5)
    end
    if dist <= range then return "full" end
    if FRPC.sandbox("PlaceholderBubbles", true) and FRPC.PLACEHOLDER_KEYS[stream.id]
            and dist <= FRPC.getRange("Visible") then
        return "placeholder"
    end
    return nil
end

-- Typing indicator one viewer sees: "on" (normal), "hidden" (a channel they can't read), "far" (in a channel they
-- could read, but out of its range), or nil (too far away to see the typist at all).
--   canRead: for vanilla streams, whether the viewer can read that channel (faction member, admin, ...).
function Rules.typingKind(stream, dist, canRead)
    if dist > FRPC.getRange("Visible") then return nil end
    if stream.kind == "vanilla" then
        return canRead and "on" or "hidden"
    end
    local range = FRPC.streamRange(stream) or 0
    if dist <= range then return "on" end
    return "far"
end

-- Action bonus ----------------------------------------------------------------------------------------------------

Rules.ACTION_STREAMS = { me = true, lme = true, wme = true, yme = true }

-- { { stat = "<CharacterStat field>", delta = number }, ... } for one rewarded action. Amounts are sandbox
-- percentages of each stat's full scale (boredom and unhappiness run 0-100; the others 0-1).
function Rules.bonusDeltas()
    local out = {}
    if FRPC.sandbox("MoodBonus", true) then
        local p = FRPC.sandbox("MoodBonusAmount", 5)
        if p > 0 then
            out[#out + 1] = { stat = "BOREDOM", delta = -p }
            out[#out + 1] = { stat = "UNHAPPINESS", delta = -p }
            out[#out + 1] = { stat = "STRESS", delta = -p / 100 }
        end
    end
    if FRPC.sandbox("NeedsBonus", true) then
        local p = FRPC.sandbox("NeedsBonusAmount", 1)
        if p > 0 then
            out[#out + 1] = { stat = "HUNGER", delta = -p / 100 }
            out[#out + 1] = { stat = "THIRST", delta = -p / 100 }
            out[#out + 1] = { stat = "FATIGUE", delta = -p / 100 }
        end
    end
    return out
end

-- Whether an action earns the bonus now. lastMs: when this player last earned it (nil: never).
function Rules.bonusEligible(streamId, text, lastMs, nowMs)
    if not Rules.ACTION_STREAMS[streamId] then return false end
    if #(text or "") < FRPC.sandbox("ActionBonusMinLength", 25) then return false end
    local cooldown = FRPC.sandbox("ActionBonusCooldown", 120) * 1000
    return lastMs == nil or nowMs - lastMs >= cooldown
end

-- Per-character name check: the stored name belongs to the character it was set for. A new character (other name,
-- or fewer hours survived than when the name was set) gets the default name again.
function Rules.nameStillValid(entry, charKey, hoursSurvived)
    if entry == nil or entry.name == nil then return false end
    if entry.charKey ~= charKey then return false end
    if entry.hours ~= nil and hoursSurvived + 0.01 < entry.hours then return false end
    return true
end

return Rules
