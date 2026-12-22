-- Copyright (C) 2026 Fungusfriend
-- SPDX-License-Identifier: GPL-3.0-or-later

-- Text rules shared by client and server: command parsing, grammar fixes, sanitizing, rich-text escaping, and colours.
-- No game API calls except what's passed in, so the offline tests can run it as is.

require "FungalRPChat/Core"
local FRPC = FungalRPChat

local Text = {}
FRPC.Text = Text

local function trim(s)
    return (s:gsub("^%s+", ""):gsub("%s+$", ""))
end
Text.trim = trim

-- Parses chat input.
-- Returns stream, body, prefix, modCommand:
--   "/me waves"  -> STREAMS.me, "waves", "/me "
--   "hello"      -> nil, "hello", ""           (no prefix: the tab's default stream)
--   "/name Bob"  -> nil, "Bob", "/name ", "name"
--   "/kick bob"  -> nil, "/kick bob", nil      (not chat: a server command)
-- A command needs a space after it (or nothing at all), so "/wme" never matches "/w".
function Text.parseCommand(text)
    if text == nil then return nil, "", "" end
    if string.sub(text, 1, 1) ~= "/" then return nil, text, "" end
    local lower = string.lower(text)
    for _, s in ipairs(FRPC.STREAMS) do
        for _, c in ipairs(s.cmds) do
            if lower == c then return s, "", c .. " " end
            if string.sub(lower, 1, #c + 1) == c .. " " then
                return s, string.sub(text, #c + 2), c .. " "
            end
        end
    end
    for c, id in pairs(FRPC.MOD_COMMANDS) do
        if lower == c then return nil, "", c .. " ", id end
        if string.sub(lower, 1, #c + 1) == c .. " " then
            return nil, string.sub(text, #c + 2), c .. " ", id
        end
    end
    return nil, text, nil
end

-- The stream a piece of input goes to, with the tab's default for unprefixed text. nil for commands.
function Text.streamFor(text, tabKey)
    local stream, body, prefix, modCommand = Text.parseCommand(text)
    if modCommand or prefix == nil then return nil, body end
    if stream == nil then
        stream = FRPC.STREAM_BY_ID[FRPC.TAB_DEFAULT[tabKey or "main"] or "say"]
    end
    return stream, body
end

local function upperAt(s, i)
    return string.sub(s, 1, i - 1) .. string.upper(string.sub(s, i, i)) .. string.sub(s, i + 1)
end

-- Capitalizes the first letter, if nothing but spaces, quotes, and punctuation come before it.
function Text.capitalizeFirst(s)
    local i = string.find(s, "%a")
    if i == nil then return s end
    if string.find(string.sub(s, 1, i - 1), "%w") then return s end
    return upperAt(s, i)
end

-- Capitalizes the first letter after ". ", "! ", or "? " (skipping opening quotes and brackets). An ellipsis
-- ("... ") doesn't start a sentence.
function Text.capitalizeSentences(s)
    local i = 1
    while true do
        local a, b = string.find(s, "[%.!%?]%s+", i)
        if a == nil then break end
        local ellipsis = string.sub(s, a, a) == "." and a > 1 and string.sub(s, a - 1, a - 1) == "."
        local j = b + 1
        while j <= #s and string.find(string.sub(s, j, j), "[\"'%(%[]") do j = j + 1 end
        if not ellipsis and j <= #s and string.find(string.sub(s, j, j), "%l") then
            s = upperAt(s, j)
        end
        i = b + 1
    end
    return s
end

-- " and the curly pair. Written as literal characters: the game reads this file as UTF-8 into Java strings (one
-- char each), and byte escapes such as "\226\128\156" would give three wrong characters there.
local QUOTE_CHARS = { "\"", "“", "”" }

-- Non-breaking space. ISRichTextPanel trims spaces at the edges of each coloured run, so a run that has to start
-- with a space (an action after the name) starts with this instead. "\160" is U+00A0 in the game's Lua.
Text.NBSP = "\160"

function Text.hasQuote(s)
    for _, q in ipairs(QUOTE_CHARS) do
        if string.find(s, q, 1, true) then return true end
    end
    return false
end

-- Wraps dialogue in double quotes when the player left them out.
function Text.autoQuote(s)
    if s == "" or Text.hasQuote(s) then return s end
    return "\"" .. s .. "\""
end

-- Grammar fixes for one message of the given stream kind. OOC and vanilla text is left alone.
function Text.fixGrammar(kind, body)
    body = trim(body or "")
    if body == "" then return body end
    if kind == "speech" then
        body = Text.capitalizeSentences(Text.capitalizeFirst(body))
        return Text.autoQuote(body)
    elseif kind == "action" then
        -- The action follows the character's name ("Bob waves."), so its first letter stays as typed.
        return Text.capitalizeSentences(body)
    end
    return body
end

-- Splits text into { text, quoted } runs. Quote marks stay with the quoted run.
function Text.splitQuoted(s)
    local runs = {}
    local buf = {}
    local inQuote = false
    local i = 1
    local n = #s
    while i <= n do
        local q = nil
        for _, qc in ipairs(QUOTE_CHARS) do
            if string.sub(s, i, i + #qc - 1) == qc then q = qc break end
        end
        if q then
            if inQuote then
                buf[#buf + 1] = q
                runs[#runs + 1] = { text = table.concat(buf), quoted = true }
                buf = {}
                inQuote = false
            else
                if #buf > 0 then runs[#runs + 1] = { text = table.concat(buf), quoted = false } end
                buf = { q }
                inQuote = true
            end
            i = i + #q
        else
            buf[#buf + 1] = string.sub(s, i, i)
            i = i + 1
        end
    end
    if #buf > 0 then runs[#runs + 1] = { text = table.concat(buf), quoted = inQuote } end
    return runs
end

-- A coloured run for ISRichTextPanel with its edge spaces kept (as one NBSP each side).
function Text.padRun(s)
    s = string.gsub(s, "^%s+", Text.NBSP)
    s = string.gsub(s, "%s+$", Text.NBSP)
    return s
end

-- Message text from a client: no control characters or line breaks, trimmed, capped.
function Text.sanitizeMessage(s, maxLen)
    if type(s) ~= "string" then return "" end
    s = trim(string.gsub(s, "%c", " "))
    if maxLen and maxLen > 0 and #s > maxLen then s = string.sub(s, 1, maxLen) end
    return s
end

-- Chat name: no markup or control characters, single spaces, capped.
function Text.sanitizeName(s, maxLen)
    if type(s) ~= "string" then return "" end
    s = string.gsub(s, "[%c<>%[%]%*&\"]", "")
    s = trim(string.gsub(s, "%s+", " "))
    if maxLen and maxLen > 0 and #s > maxLen then s = trim(string.sub(s, 1, maxLen)) end
    return s
end

-- Escapes text for ISRichTextPanel, which reads "<...>" as a tag. The panel turns these back when drawing.
function Text.escapeRich(s)
    return (string.gsub(string.gsub(s or "", "<", "&lt;"), ">", "&gt;"))
end

-- Escapes text for a speech bubble: "[" would start a bubble tag such as [col=...] or [img=...].
function Text.escapeBubble(s)
    return (string.gsub(s or "", "%[", "("))
end

-- Colours -------------------------------------------------------------------------------------------------------

-- Readable on the chat window's dark background. Used for the name palette and the default name colours.
FRPC.PALETTE = {
    { r = 1.00, g = 0.45, b = 0.45 }, { r = 1.00, g = 0.63, b = 0.32 }, { r = 1.00, g = 0.86, b = 0.38 },
    { r = 0.70, g = 0.92, b = 0.38 }, { r = 0.42, g = 0.86, b = 0.52 }, { r = 0.36, g = 0.86, b = 0.78 },
    { r = 0.42, g = 0.78, b = 1.00 }, { r = 0.50, g = 0.62, b = 1.00 }, { r = 0.68, g = 0.55, b = 1.00 },
    { r = 0.90, g = 0.52, b = 1.00 }, { r = 1.00, g = 0.52, b = 0.76 }, { r = 0.86, g = 0.72, b = 0.56 },
    { r = 0.78, g = 0.78, b = 0.78 }, { r = 1.00, g = 1.00, b = 1.00 }, { r = 0.62, g = 0.90, b = 0.95 },
    { r = 0.96, g = 0.80, b = 0.66 },
}

local function clamp01(x)
    x = tonumber(x) or 0
    if x < 0 then return 0 end
    if x > 1 then return 1 end
    return x
end
Text.clamp01 = clamp01

-- A colour table from anything shaped like { r, g, b }, or nil.
function Text.toColor(c)
    if type(c) ~= "table" then return nil end
    if c.r == nil or c.g == nil or c.b == nil then return nil end
    return { r = clamp01(c.r), g = clamp01(c.g), b = clamp01(c.b) }
end

-- Lightens dark colours so they stay readable on the dark chat background and over the world.
Text.MIN_LUMINANCE = 0.35

function Text.readable(c)
    local lum = 0.299 * c.r + 0.587 * c.g + 0.114 * c.b
    if lum >= Text.MIN_LUMINANCE then return c end
    local t = (Text.MIN_LUMINANCE - lum) / (1 - lum)
    return { r = c.r + (1 - c.r) * t, g = c.g + (1 - c.g) * t, b = c.b + (1 - c.b) * t }
end

-- Stable default name colour per username, so everyone sees the same colour before anyone picks one.
function Text.defaultNameColor(username)
    local h = 0
    username = username or ""
    for i = 1, #username do
        h = (h * 31 + string.byte(username, i)) % 2147483647
    end
    local c = FRPC.PALETTE[(h % #FRPC.PALETTE) + 1]
    return { r = c.r, g = c.g, b = c.b }
end

local function num3(x)
    return tostring(math.floor(clamp01(x) * 1000 + 0.5) / 1000)
end

-- " <RGB:r,g,b> " for ISRichTextPanel, scaled by k (0..1) to darken.
function Text.rgbTag(c, k)
    k = k or 1
    return " <RGB:" .. num3(c.r * k) .. "," .. num3(c.g * k) .. "," .. num3(c.b * k) .. "> "
end

return Text
