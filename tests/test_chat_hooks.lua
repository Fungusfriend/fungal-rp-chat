-- Copyright (C) 2026 Fungusfriend
-- SPDX-License-Identifier: GPL-3.0-or-later

-- Offline tests for ChatHooks.lua: LuaJIT with stubs for the game API. Run tests/run-tests.ps1.
-- Covers what the hooks decide: which input goes to the relay and which to the function a hook replaced, the order a
-- wrap runs in, error handling around the wrapped functions, and the tab blink after /all moves to the OOC tab.
-- The ISChat stub below stands in for vanilla's (build 26486631) only as far as these hooks rely on it. It doesn't
-- follow game updates: diff ISChat.lua against VanillaChat.lua for that.
local root = arg[1]
package.path = root .. "/shared/?.lua;" .. root .. "/client/?.lua;" .. package.path

-- Stubs ---------------------------------------------------------------------
isDebugEnabled = function() return false end
SandboxVars = { FungalRPChat = {} }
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

---@return any
getPlayer = function() return nil end -- no role: no capabilities
getTimestampMs = function() return 1000 end
getServerOptions = function() return { getInteger = function(self, key) return 0 end } end
doKeyPress = function(doIt) end
showWrongChatTabMessage = function(actualTabID, rightTabID, chatCommand) end
getText = function(txt, ...) return txt end

-- Every call the stubs see, in order.
local calls = {}
local function rec(s) calls[#calls + 1] = s end
local function reset() calls = {} end
local function find(s)
    for i, c in ipairs(calls) do if c == s then return i end end
    return nil
end
local function findPrefix(p)
    for _, c in ipairs(calls) do if string.sub(c, 1, #p) == p then return c end end
    return nil
end

-- ISChat with the vanilla functions the hooks replace or wrap. Each records its call.
ISChat = { allChatStreams = {} }
local commandFails, addLineFails = false, false
function ISChat:onCommandEntered()
    rec("vanilla:onCommandEntered:" .. ISChat.instance.textEntry:getText())
    if commandFails then error("boom") end
    ISChat.instance:unfocus()
end
function ISChat:unfocus()
    self.textEntry:setText("")
    ISChat.focused = false
end
function ISChat:focus() ISChat.focused = true end
function ISChat:isMuted(u) return self.mutedUsers[u] ~= nil end
function ISChat:logChatCommand(c) rec("log:" .. c) end
function ISChat:updateChatPrefixSettings() rec("vanilla:prefix") end
function ISChat:onContextClear() rec("vanilla:clear") end
-- Vanilla blanks a muted author's message and stops; otherwise it blinks the message's tab (here always Main).
ISChat.addLineInChat = function(message, tabID)
    rec("vanilla:addLine")
    local chat = ISChat.instance
    if chat.mutedUsers[message:getAuthor()] then
        message:setText("* * *")
        return
    end
    table.insert(chat.panel.blinkTabs, "Main")
    if addLineFails then error("boom") end
end
-- Both fail on purpose: the tests below check what the hooks do when a wrapped function errors.
function ISChat:onActivateView()
    rec("vanilla:onActivateView")
    error("boom")
end
local menu = { options = {} }
function menu:addOption(name) self.options[#self.options + 1] = name return name end
function menu:setOptionChecked() end
function ISChat:onGearButtonClick()
    ISContextMenu.get(0, 0, 0)
    error("boom")
end
package.preload["Chat/ISChat"] = function() return ISChat end
local realMenuGet = function() return menu end
package.preload["ISUI/ISContextMenu"] = function()
    ISContextMenu = { get = realMenuGet }
    return ISContextMenu
end
focusOnTab = function(id) end
local realFocusOnTab = focusOnTab

local sent = {}
package.preload["FungalRPChat/Net"] = function()
    FungalRPChat.Net = {
        sendMessage = function(streamId, text, origin) sent[#sent + 1] = streamId .. ":" .. text end,
        setName = function(name) end,
    }
    return FungalRPChat.Net
end
local tabs = { [0] = { tabID = 0, tabTitle = "Main" }, [77] = { tabID = 77, tabTitle = "OOC" } }
local toOoc = false -- ChatLog.addVanilla moves the message to the OOC tab (/all with the option on)
package.preload["FungalRPChat/ChatLog"] = function()
    local CL = { MAIN_TAB_ID = 0, ADMIN_TAB_ID = 1, OOC_TAB_ID = 77 }
    function CL.tabKey(id)
        if id == 77 then return "ooc" elseif id == 1 then return "admin" end
        return "main"
    end
    function CL.findTab(id) return tabs[id] end
    function CL.addVanilla(_, id)
        rec("ChatLog.addVanilla")
        return toOoc and 77 or id
    end
    function CL.refreshPrefixes() rec("ChatLog.refreshPrefixes") end
    function CL.clearTab(id) rec("ChatLog.clearTab:" .. id) end
    function CL.hookTab(tab) end
    FungalRPChat.ChatLog = CL
    return CL
end

-- Load ---------------------------------------------------------------------
-- The buggy wrapper mod of TESTING.md case 30 loads first, as with Mods=FRPCTestWrapper;FungalRPChat. It passes
-- everything through except "frpcboom", so the other tests don't see it.
local testsDir = string.match(arg[0], "^(.*)[/\\]") or "."
dofile(testsDir .. "/fixtures/FRPCTestWrapper/Contents/mods/FRPCTestWrapper/42/media/lua/client/FRPCTestWrapper.lua")
require "FungalRPChat/Core"
require "FungalRPChat/ChatHooks"
local FRPC = FungalRPChat
local Hooks = FRPC.ChatHooks
FRPC.info = function(fmt, ...) rec("info:" .. string.format(fmt, ...)) end

local entry = ""
local chat = setmetatable({
    textEntry = {
        getText = function() return entry end,
        setText = function(_, t) entry = t end,
        getInternalText = function() return entry end,
    },
    chatText = { tabID = 0, lastChatCommand = "" },
    timerMessageSlowMode = 0,
    mutedUsers = {},
    panel = { blinkTabs = {} },
}, { __index = ISChat })
ISChat.instance = chat

local fails = 0
local function eq(name, got, want)
    if got ~= want then
        fails = fails + 1
        print(("FAIL %s\n  got:  %q\n  want: %q"):format(name, tostring(got), tostring(want)))
    else
        print("ok   " .. name)
    end
end

local function enter(text)
    reset()
    sent = {}
    entry = text
    ISChat.focused = true
    chat:onCommandEntered()
end

-- onCommandEntered ------------------------------------------------------------
enter("/invisible")
eq("server command goes to the replaced function, entry intact", find("vanilla:onCommandEntered:/invisible") ~= nil, true)
eq("server command not relayed", #sent, 0)

Hooks.draft = "old"
enter("/roll 1d6")
eq("other mod's command goes to the replaced function", find("vanilla:onCommandEntered:/roll 1d6") ~= nil, true)
eq("hand-on clears the draft", Hooks.draft, nil)

enter("/s hi there")
eq("/s not handed on", findPrefix("vanilla:onCommandEntered:"), nil)
eq("/s relayed as say", string.sub(sent[1] or "", 1, 4), "say:")

-- Vanilla would strip the newline and send "/s hi" as vanilla say, past the relay.
enter("/s\nhi")
eq("/s + newline not handed on", findPrefix("vanilla:onCommandEntered:"), nil)
eq("/s + newline relayed", #sent, 1)

enter("hello")
eq("unprefixed text not handed on", findPrefix("vanilla:onCommandEntered:"), nil)
eq("unprefixed text relayed", #sent, 1)

enter("/rphelp")
eq("mod command not handed on", findPrefix("vanilla:onCommandEntered:"), nil)
eq("mod command logged", find("log:/rphelp") ~= nil, true)

commandFails = true
enter("/broken")
commandFails = false
eq("error in the replaced function: logged as not this mod's",
    findPrefix("info:onCommandEntered: error in the function Fungal RP Chat wraps") ~= nil, true)
-- The sending flag must be off again, or unfocus would never keep a draft.
ISChat.focused = true
entry = "half typed"
Hooks.draft = nil
chat:unfocus()
eq("draft kept after an error in the replaced function", Hooks.draft, "half typed")

-- addLineInChat ---------------------------------------------------------------
local function msg(author, text)
    local m = { author = author, text = text }
    function m:getAuthor() return self.author end
    function m:setText(t) self.text = t end
    function m:getChat() return nil end
    function m:getTextWithPrefix() return self.text end
    return m
end
local function addLine(m, tabID)
    reset()
    ISChat.addLineInChat(m, tabID)
end

chat.panel.blinkTabs = {}
toOoc = false
addLine(msg("bob", "hi"), 0)
eq("wrapped addLineInChat runs before ChatLog",
    (find("vanilla:addLine") or 99) < (find("ChatLog.addVanilla") or 0), true)
eq("vanilla's blink kept when its tab shows the message", #chat.panel.blinkTabs, 1)

chat.panel.blinkTabs = {}
toOoc = true
addLine(msg("bob", "hi"), 0)
eq("/all moved to OOC: vanilla's new blink on Main removed", #chat.panel.blinkTabs, 0)

chat.panel.blinkTabs = { "Main" }
addLine(msg("bob", "hi"), 0)
eq("/all moved to OOC: an earlier blink on Main kept", chat.panel.blinkTabs[1], "Main")
toOoc = false

chat.panel.blinkTabs = {}
chat.mutedUsers = { carl = true }
local muted = msg("carl", "rude")
addLine(muted, 0)
eq("muted message blanked by vanilla", muted.text, "* * *")
eq("muted message not added to ChatLog", find("ChatLog.addVanilla"), nil)
chat.mutedUsers = {}

addLineFails = true
addLine(msg("bob", "hi"), 0)
addLineFails = false
eq("error in wrapped addLineInChat: logged as not this mod's",
    findPrefix("info:addLineInChat: error in the function Fungal RP Chat wraps") ~= nil, true)
eq("error in wrapped addLineInChat: message still added to ChatLog", find("ChatLog.addVanilla") ~= nil, true)

ISChat.instance = nil
addLine(msg("bob", "hi"), 0)
eq("no chat window: nothing runs", #calls, 0)
ISChat.instance = chat

-- updateChatPrefixSettings / onContextClear -------------------------------------
reset()
chat:updateChatPrefixSettings()
eq("prefix settings: wrapped function first", find("vanilla:prefix"), 1)
eq("prefix settings: then ChatLog", find("ChatLog.refreshPrefixes"), 2)

reset()
chat:onContextClear()
eq("clear: wrapped function first", find("vanilla:clear"), 1)
eq("clear: then ChatLog's tab", find("ChatLog.clearTab:0"), 2)

reset()
local shown = chat.chatText
chat.chatText = nil
chat:onContextClear()
chat.chatText = shown
eq("clear with no tab shown: nothing runs", #calls, 0)

-- onActivateView / onGearButtonClick: errors in the wrapped functions ------------------
reset()
chat.tabCnt = 2
chat.panel.activeView = { view = { tabID = 77 } }
chat:onActivateView()
chat.tabCnt, chat.panel.activeView = nil, nil
eq("OOC tab: wrapped onActivateView ran", find("vanilla:onActivateView") ~= nil, true)
eq("OOC tab: error logged as not this mod's",
    findPrefix("info:onActivateView: error in the function Fungal RP Chat wraps") ~= nil, true)
eq("OOC tab: focusOnTab put back after the error", focusOnTab, realFocusOnTab)

reset()
FRPC.Focus = { on = false }
menu.options = {}
chat:onGearButtonClick()
eq("gear menu: error logged as not this mod's",
    findPrefix("info:onGearButtonClick: error in the function Fungal RP Chat wraps") ~= nil, true)
eq("gear menu: ISContextMenu.get put back after the error", ISContextMenu.get, realMenuGet)
eq("gear menu: the mod's options still added to vanilla's menu", menu.options[1], "UI_FRPC_Menu_Focus")

-- The case 30 wrapper mod (tests/fixtures/FRPCTestWrapper) --------------------------
enter("/frpcboom")
eq("case 30 wrapper: /frpcboom fails in the wrapper, logged as not this mod's",
    findPrefix("info:onCommandEntered: error in the function Fungal RP Chat wraps") ~= nil, true)
eq("case 30 wrapper: /frpcboom never reaches vanilla", findPrefix("vanilla:onCommandEntered:"), nil)
eq("case 30 wrapper: /frpcboom stays in the entry", entry, "/frpcboom")

chat.panel.blinkTabs = {}
addLine(msg("bob", "frpcboom"), 0)
eq("case 30 wrapper: frpcboom message fails in the wrapper, logged as not this mod's",
    findPrefix("info:addLineInChat: error in the function Fungal RP Chat wraps") ~= nil, true)
eq("case 30 wrapper: frpcboom message still added to ChatLog", find("ChatLog.addVanilla") ~= nil, true)

print(fails == 0 and "ALL PASS" or (fails .. " FAILED"))
os.exit(fails == 0 and 0 or 1)
