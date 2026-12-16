-- Copyright (C) 2026 Fungusfriend
-- SPDX-License-Identifier: GPL-3.0-or-later

-- Offline tests for Fungal RP Chat: LuaJIT with stubs for the game API. Run tests/run-tests.ps1.
-- Covers the game-free parts: command parsing, grammar fixes, colours, who hears what, the action bonus.
local root = arg[1]
package.path = root .. "/shared/?.lua;" .. root .. "/client/?.lua;" .. package.path

-- Stubs ---------------------------------------------------------------------
isDebugEnabled = function() return false end
SandboxVars = { FungalRPChat = {} }
local SV = SandboxVars.FungalRPChat
Keyboard = { KEY_LMENU = 56 }
getFileReader = function(filename, createIfNull) return nil end
getFileWriter = function(filename, createIfNull, append) return nil end
local function option(default)
    local o = { value = default }
    o.getValue = function(self) return self.value end
    o.setValue = function(self, v) self.value = v end
    o.addItem = function(self, name, _isSelected) end
    return o
end
PZAPI = { ModOptions = {
    create = function(self, modOptionsID, name)
        return {
            addKeyBind = function(self, id, name, key, _tooltip) return option(key) end,
            addTickBox = function(self, id, name, value, _tooltip) return option(value) end,
            addSlider = function(self, id, name, min, max, step, value, _tooltip) return option(value) end,
            addComboBox = function(self, id, name, _tooltip) return option(1) end,
            addTextEntry = function(self, id, name, value, _tooltip) return option(value) end,
        }
    end,
    save = function() end,
} }
---@diagnostic disable-next-line: duplicate-set-field
package.preload["PZAPI/ModOptions"] = function() return PZAPI.ModOptions end
-- For BubbleText: two named colours, three item scripts (one without a texture).
local colorTable = { red = {255, 0, 0}, blue = {0, 0, 255} }
local function mkColor(t)
    return { getRed = function() return t[1] end, getGreen = function() return t[2] end,
             getBlue = function() return t[3] end }
end
Colors = {
    ColorExists = function(s) return colorTable[string.lower(s)] ~= nil end,
    GetColorByName = function(s) return mkColor(colorTable[string.lower(s)]) end,
}
local function list(t) return { size = function() return #t end, get = function(_, i) return t[i + 1] end } end
local function item(icon) return { getIcon = function() return icon end } end
getScriptManager = function()
    return { getAllItems = function() return list({ item("Axe"), item("Item_Hammer"), item("NoTex") }) end }
end
getTexture = function(n) if n == "Item_NoTex" then return nil end return {} end
UIFont = { Dialogue = "Dialogue", Medium = "Medium" }

-- Load ---------------------------------------------------------------------
require "FungalRPChat/Core"
require "FungalRPChat/Text"
require "FungalRPChat/Rules"
require "FungalRPChat/Options"
require "FungalRPChat/BubbleText"
local FRPC = FungalRPChat
local T, R, O = FRPC.Text, FRPC.Rules, FRPC.Options
local BT = FRPC.BubbleText

local fails = 0
local function eq(name, got, want)
    if got ~= want then
        fails = fails + 1
        print(("FAIL %s\n  got:  %q\n  want: %q"):format(name, tostring(got), tostring(want)))
    else
        print("ok   " .. name)
    end
end

-- Command parsing -----------------------------------------------------------
local function parsed(text)
    local s, body, prefix, mod = T.parseCommand(text)
    return table.concat({ s and s.id or "-", body or "-", prefix or "-", mod or "-" }, "|")
end
eq("plain text", parsed("hello"), "-|hello||-")
eq("/s", parsed("/s hi there"), "say|hi there|/s |-")
eq("/say", parsed("/say hi"), "say|hi|/say |-")
eq("case insensitive", parsed("/S Hi"), "say|Hi|/s |-")
eq("/sh is safehouse, not /s", parsed("/sh hi"), "safehouse|hi|/sh |-")
eq("/shout is yell", parsed("/shout hey"), "yell|hey|/shout |-")
eq("/l is low", parsed("/l psst"), "low|psst|/l |-")
eq("/lo is looc", parsed("/lo brb"), "looc|brb|/lo |-")
eq("/lm is lme", parsed("/lm nods"), "lme|nods|/lm |-")
eq("/w is whisper", parsed("/w psst"), "whisper|psst|/w |-")
eq("/pm", parsed("/pm bob hi"), "pm|bob hi|/pm |-")
eq("/me alone", parsed("/me"), "me||/me |-")
eq("/m", parsed("/m waves"), "me|waves|/m |-")
eq("/wm", parsed("/wm winks"), "wme|winks|/wm |-")
eq("/a", parsed("/a hello admins"), "admin|hello admins|/a |-")
eq("/all", parsed("/all hi"), "general|hi|/all |-")
eq("/name", parsed("/name Bob Smith"), "-|Bob Smith|/name |name")
eq("/name alone", parsed("/name"), "-||/name |name")
eq("/focus", parsed("/focus"), "-||/focus |focus")
eq("unknown command", parsed("/invisible"), "-|/invisible|-|-")
eq("command needs a space", parsed("/sdfg"), "-|/sdfg|-|-")
local s = T.streamFor("hi", "ooc")
eq("ooc tab default", s and s.id, "looc")
s = T.streamFor("hi", "main")
eq("main tab default", s and s.id, "say")
s = T.streamFor("/name x", "main")
eq("mod command has no stream", s, nil)

-- Grammar --------------------------------------------------------------------
eq("cap first", T.capitalizeFirst("hello"), "Hello")
eq("cap first after quote", T.capitalizeFirst("\"hi\""), "\"Hi\"")
eq("cap first not after digit", T.capitalizeFirst("1st place"), "1st place")
eq("sentences", T.capitalizeSentences("hi. there! ok? yes"), "hi. There! Ok? Yes")
eq("ellipsis no cap", T.capitalizeSentences("well... maybe"), "well... maybe")
eq("sentence after quote", T.capitalizeSentences("ok. \"fine\""), "ok. \"Fine\"")
eq("speech fix", T.fixGrammar("speech", "hello there. how are you"), "\"Hello there. How are you\"")
eq("speech keeps quotes", T.fixGrammar("speech", "he said \"run\""), "He said \"run\"")
eq("speech curly quotes", T.fixGrammar("speech", "“hi”"), "“Hi”")
eq("action fix", T.fixGrammar("action", "waves. then leaves"), "waves. Then leaves")
eq("ooc untouched", T.fixGrammar("ooc", "brb. lol"), "brb. lol")
eq("trimmed", T.fixGrammar("speech", "  hi  "), "\"Hi\"")
eq("empty", T.fixGrammar("speech", "   "), "")
eq("autoQuote", T.autoQuote("hi"), "\"hi\"")

-- Text runs and escaping ----------------------------------------------------------
local runs = T.splitQuoted("waves. \"Hi!\" and smiles")
eq("runs count", #runs, 3)
eq("run 1", runs[1].text .. "|" .. tostring(runs[1].quoted), "waves. |false")
eq("run 2", runs[2].text .. "|" .. tostring(runs[2].quoted), "\"Hi!\"|true")
eq("run 3", runs[3].text .. "|" .. tostring(runs[3].quoted), " and smiles|false")
runs = T.splitQuoted("says \"unclosed")
eq("unclosed quote run", runs[2].text .. "|" .. tostring(runs[2].quoted), "\"unclosed|true")
eq("padRun", T.padRun("  x "), T.NBSP .. "x" .. T.NBSP)
eq("padRun inner", T.padRun("a b"), "a b")
eq("sanitizeName", T.sanitizeName("<b>Bob  [the] *great*\"", 32), "bBob the great")
eq("sanitizeName cap", T.sanitizeName("abcdefghij", 4), "abcd")
eq("sanitizeMessage", T.sanitizeMessage("a\nb\tc ", 0), "a b c")
eq("sanitizeMessage cap", T.sanitizeMessage("abcdef", 3), "abc")
eq("sanitize non-string", T.sanitizeMessage(nil), "")
eq("escapeRich", T.escapeRich("<LINE> x"), "&lt;LINE&gt; x")
eq("escapeBubble", T.escapeBubble("[img=x]"), "(img=x]")

-- Colours ------------------------------------------------------------------------
eq("toColor clamps", T.toColor({ r = 2, g = -1, b = 0.5 }).r, 1)
eq("toColor nil", T.toColor({ r = 1 }), nil)
local dark = T.readable({ r = 0, g = 0, b = 0.1 })
local lum = 0.299 * dark.r + 0.587 * dark.g + 0.114 * dark.b
eq("readable lifts dark", lum >= T.MIN_LUMINANCE - 1e-9, true)
local light = { r = 1, g = 1, b = 1 }
eq("readable keeps light", T.readable(light), light)
local c1, c2 = T.defaultNameColor("alice"), T.defaultNameColor("alice")
eq("default colour stable", c1.r == c2.r and c1.g == c2.g and c1.b == c2.b, true)
eq("rgbTag", T.rgbTag({ r = 1, g = 0.5, b = 0 }), " <RGB:1,0.5,0> ")
eq("rgbTag dim", T.rgbTag({ r = 1, g = 1, b = 1 }, 0.5), " <RGB:0.5,0.5,0.5> ")

-- Distance and ranges --------------------------------------------------------------
eq("flat distance", FRPC.distance(0, 0, 0, 3, 4, 0), 5)
eq("floor penalty", FRPC.distance(0, 0, 0, 3, 4, 1), 8)
eq("range default", FRPC.getRange("Whisper"), 2)
SV.WhisperRange = 3
eq("range from sandbox", FRPC.getRange("Whisper"), 3)
SV.WhisperRange = nil
eq("isLoud yme", FRPC.isLoud("yme"), true)
eq("isRelayed faction", FRPC.isRelayed("faction"), false)
eq("isRelayed looc", FRPC.isRelayed("looc"), true)

-- Who hears what -------------------------------------------------------------------
local S = FRPC.STREAM_BY_ID
eq("say near", R.classify(S.say, 10, {}), "full")
eq("say edge", R.classify(S.say, 20, {}), "full")
eq("say far, visible", R.classify(S.say, 30, {}), "placeholder")
eq("say out of sight", R.classify(S.say, 50, {}), nil)
eq("speaker always", R.classify(S.whisper, 99, { speaker = true }), "full")
eq("whisper 3 tiles", R.classify(S.whisper, 3, {}), "placeholder")
eq("me has no placeholder", R.classify(S.me, 30, {}), nil)
eq("looc has no placeholder", R.classify(S.looc, 30, {}), nil)
eq("deaf: speech", R.classify(S.say, 1, { deaf = true }), "placeholder")
eq("deaf: actions seen", R.classify(S.me, 5, { deaf = true }), "full")
eq("hard of hearing: half", R.classify(S.say, 15, { hardOfHearing = true }), "placeholder")
eq("hard of hearing: near", R.classify(S.say, 9, { hardOfHearing = true }), "full")
SV.PlaceholderBubbles = false
eq("placeholders off", R.classify(S.say, 30, {}), nil)
SV.PlaceholderBubbles = nil

eq("typing on", R.typingKind(S.whisper, 1, false), "on")
eq("typing far", R.typingKind(S.whisper, 5, false), "far")
eq("typing out of sight", R.typingKind(S.say, 50, true), nil)
eq("typing vanilla readable", R.typingKind(S.faction, 10, true), "on")
eq("typing vanilla hidden", R.typingKind(S.admin, 10, false), "hidden")

-- Action bonus ------------------------------------------------------------------
local d = R.bonusDeltas()
eq("bonus entries", #d, 6)
eq("boredom delta", d[1].stat .. d[1].delta, "BOREDOM-5")
eq("stress delta", d[3].delta, -0.05)
eq("hunger delta", d[4].delta, -0.01)
SV.MoodBonus = false
eq("mood off", #R.bonusDeltas(), 3)
SV.NeedsBonus = false
eq("both off", #R.bonusDeltas(), 0)
SV.MoodBonus, SV.NeedsBonus = nil, nil
local long = string.rep("x", 30)
eq("say no bonus", R.bonusEligible("say", long, nil, 0), false)
eq("short action", R.bonusEligible("me", "waves", nil, 0), false)
eq("first action", R.bonusEligible("me", long, nil, 0), true)
eq("cooldown", R.bonusEligible("lme", long, 0, 119000), false)
eq("after cooldown", R.bonusEligible("wme", long, 0, 120000), true)

eq("name valid", R.nameStillValid({ name = "X", charKey = "a|b", hours = 10 }, "a|b", 12), true)
eq("name other char", R.nameStillValid({ name = "X", charKey = "a|b", hours = 10 }, "c|d", 12), false)
eq("name new life", R.nameStillValid({ name = "X", charKey = "a|b", hours = 10 }, "a|b", 2), false)
eq("no name", R.nameStillValid(nil, "a|b", 2), false)

-- Options -------------------------------------------------------------------------
local lines = O.splitLines(" Over here! ; Anyone out there?;;|Help ")
eq("shout lines", table.concat(lines, "/"), "Over here!/Anyone out there?/Help")
eq("shout lines empty", #O.splitLines(""), 0)

-- Bubble markup (BubbleText): expected values traced by hand from the Java bytecode ------------------------------
eq("bubble plain", BT.parseForBubble("hello there"), "hello there")
eq("bubble nil", BT.parseForBubble(nil), "")
eq("bubble br and cdt stripped", BT.parseForBubble("a[br/]b[cdt=c"), "abc")
eq("bubble named color", BT.parseForBubble("*red*hot"), "[col=255,0,0]hot")
eq("bubble color switch", BT.parseForBubble("*red*a*blue*b"), "[col=255,0,0]a[/][col=0,0,255]b")
eq("bubble rgb color", BT.parseForBubble("*10,20,30*x"), "[col=10,20,30]x")
eq("bubble rgb out of range", BT.parseForBubble("*10,20,300*x"), "*10,20,300*x")
eq("bubble rgb trailing empty", BT.parseForBubble("*1,2,*x"), "*1,2,*x")
eq("bubble icon", BT.parseForBubble("an *axe* here"), "an [img=Axe] here")
eq("bubble icon with Item_ prefix in script", BT.parseForBubble("*hammer*"), "[img=Hammer]")
eq("bubble icon closes color", BT.parseForBubble("*red*a*axe*b"), "[col=255,0,0]a[/][img=Axe]b")
eq("bubble missing texture is text", BT.parseForBubble("*notex*"), "*notex*")
eq("bubble music", BT.parseForBubble("*MUSIC*"), "[img=music]")
eq("bubble emote asterisks kept", BT.parseForBubble("*waves* hi"), "*waves* hi")
eq("bubble unclosed", BT.parseForBubble("hi *there"), "hi *there")
eq("bubble lone star at end", BT.parseForBubble("hi*"), "hi*")
eq("bubble open color closed only at unclosed end", BT.parseForBubble("*red*a*b"), "[col=255,0,0]a*b[/]")
eq("bubble open color not closed when balanced", BT.parseForBubble("*red*a"), "[col=255,0,0]a")
eq("bubble image cap 10", BT.parseForBubble(string.rep("*axe*", 11)), string.rep("[img=Axe]", 10) .. "*axe*")
eq("bubble font ascii", BT.selectFont("hello"), "Dialogue")

print(fails == 0 and "ALL PASS" or (fails .. " FAILED"))
os.exit(fails == 0 and 0 or 1)
