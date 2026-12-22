-- Copyright (C) 2026 Fungusfriend
-- SPDX-License-Identifier: GPL-3.0-or-later

-- The chat window's contents. Vanilla rebuilds a tab's text from its last 50 lines as messages arrive; this keeps a
-- list of entries per tab instead (relayed RP messages, vanilla messages, mod notices), and rebuilds the text from
-- the entries that pass the current filters. That's what lets Focus Mode and the Focal Speaker hide messages and
-- bring them back when turned off, and lets the hover highlight find which message is under the mouse.
--
-- Each entry starts with a <FRPCM:id> tag. The tab's processCommand records the y where each one starts while the
-- rich text panel lays the text out (ISRichTextPanel.paginate).

require "Chat/ISChat"
require "ISUI/ISRichTextPanel"
require "FungalRPChat/Core"
require "FungalRPChat/Text"
require "FungalRPChat/Options"
require "FungalRPChat/Profiles"
require "FungalRPChat/VanillaChat"

local FRPC = FungalRPChat
local Text = FRPC.Text
local Options = FRPC.Options
local VanillaChat = FRPC.VanillaChat

local ChatLog = {}
FRPC.ChatLog = ChatLog

ChatLog.MAIN_TAB_ID = 0
ChatLog.ADMIN_TAB_ID = 1
ChatLog.OOC_TAB_ID = 77     -- not a Java tab: the mod adds it after the main tab
ChatLog.MAX_ENTRIES = 300   -- kept per tab, hidden ones included
ChatLog.RENDER_ENTRIES = 60 -- drawn per tab (vanilla draws 50 lines)
ChatLog.DIM = 0.55

ChatLog.GREY = { r = 0.62, g = 0.62, b = 0.62 }
ChatLog.SYSTEM = { r = 0.55, g = 0.75, b = 1.00 }

-- tabID -> { entry, ... }
ChatLog.entries = {}
local nextId = 0

local function chat()
    return ISChat.instance
end

function ChatLog.reset()
    ChatLog.entries = {}
end

function ChatLog.tabKey(tabID)
    if tabID == ChatLog.OOC_TAB_ID then return "ooc" end
    if tabID == ChatLog.ADMIN_TAB_ID then return "admin" end
    return "main"
end

function ChatLog.findTab(tabID)
    local c = chat()
    if c == nil or c.tabs == nil then return nil end
    for _, t in ipairs(c.tabs) do
        if t.tabID == tabID then return t end
    end
    return nil
end

local function push(tabID, e)
    nextId = nextId + 1
    e.id = nextId
    e.tabID = tabID
    local list = ChatLog.entries[tabID]
    if list == nil then
        list = {}
        ChatLog.entries[tabID] = list
    end
    list[#list + 1] = e
    while #list > ChatLog.MAX_ENTRIES do table.remove(list, 1) end
    return e
end

-- Filters -----------------------------------------------------------------------------------------------------------

-- Whether Focus Mode or the Focal Speaker filters out this relayed message. Shouts and your own messages pass.
function ChatLog.focusFiltered(e)
    if e.kind ~= "rp" or e.mine then return false end
    local stream = FRPC.STREAM_BY_ID[e.s]
    if stream == nil or FRPC.isLoud(stream) then return false end
    local Focus = FRPC.Focus
    if Focus == nil then return false end
    if Focus.focal ~= nil and Focus.focal ~= e.u then return true end
    return Focus.on and e.dist > Options.focusRange:getValue()
end

-- "show", "dim" (smaller and darker), or "hide". Only relayed messages from others are filtered; shouts always pass.
function ChatLog.visibility(e)
    if e.kind ~= "rp" or e.mine then return "show" end
    if ChatLog.focusFiltered(e) then
        return Options.isDimStyle() and "dim" or "hide"
    end
    local stream = FRPC.STREAM_BY_ID[e.s]
    if stream == nil or FRPC.isLoud(stream) then return "show" end
    if Options.dimAlways:getValue() and e.dist > Options.dimRange:getValue() then return "dim" end
    return "show"
end

-- Formatting --------------------------------------------------------------------------------------------------------

local function fontSize(dim)
    local c = chat()
    local size = (c and c.chatFont) or "medium"
    if dim then
        if size == "large" then return "medium" end
        return "small"
    end
    return size
end

local function marker(e)
    return " <FRPCM:" .. tostring(e.id) .. "> "
end

-- Appends coloured text runs: quoted runs in `quotedColor`, the rest in `plainColor`. The first run gets a leading
-- space unless the text starts with punctuation that sticks to the name ("Bob's", "Bob, ...").
local function addRuns(out, text, quotedColor, plainColor, k, leadingSpace)
    local runs = Text.splitQuoted(text)
    for i, run in ipairs(runs) do
        local s = run.text
        if i == 1 and leadingSpace and not string.find(s, "^[',:;%.]") then s = " " .. s end
        out[#out + 1] = Text.rgbTag(run.quoted and quotedColor or plainColor, k)
        out[#out + 1] = Text.padRun(Text.escapeRich(s))
    end
end

local VERB = {
    low = "IGUI_FRPC_Verb_low", whisper = "IGUI_FRPC_Verb_whisper", yell = "IGUI_FRPC_Verb_yell",
    lme = "IGUI_FRPC_Verb_lme", wme = "IGUI_FRPC_Verb_wme", yme = "IGUI_FRPC_Verb_yme",
}
local ORIGIN_VERB = { faction = "IGUI_FRPC_Verb_faction", safehouse = "IGUI_FRPC_Verb_safehouse" }

function ChatLog.formatRelayed(e, dim)
    local k = dim and ChatLog.DIM or 1
    local c = chat()
    local colors = Options.colors
    local stream = FRPC.STREAM_BY_ID[e.s]
    local out = { marker(e), " <SIZE:" .. fontSize(dim) .. "> " }

    local prefix = ""
    if c and c.showTimestamp then prefix = prefix .. "[" .. tostring(e.time) .. "]" end
    if c and c.showTitle then prefix = prefix .. "[" .. getText("IGUI_FRPC_Title_" .. e.s) .. "]" end
    if prefix ~= "" then
        out[#out + 1] = Text.rgbTag(ChatLog.GREY, k)
        out[#out + 1] = Text.padRun(Text.escapeRich(prefix) .. " ")
    end

    local nameColor = FRPC.Profiles.color(e.u, e.c)
    local name = Text.escapeRich(e.n or FRPC.Profiles.name(e.u))

    if stream.kind == "ooc" then
        out[#out + 1] = Text.rgbTag(colors.ooc, k)
        out[#out + 1] = "((" .. Text.NBSP
        out[#out + 1] = Text.rgbTag(nameColor, k)
        out[#out + 1] = name
        out[#out + 1] = Text.rgbTag(colors.ooc, k)
        out[#out + 1] = Text.padRun(": " .. Text.escapeRich(e.t) .. " ))")
    elseif stream.kind == "action" then
        out[#out + 1] = Text.rgbTag(colors.action, k)
        out[#out + 1] = "*" .. Text.NBSP
        out[#out + 1] = Text.rgbTag(nameColor, k)
        out[#out + 1] = name
        addRuns(out, e.t, colors.dialogue, colors.action, k, true)
        if VERB[e.s] then
            out[#out + 1] = Text.rgbTag(ChatLog.GREY, k)
            out[#out + 1] = Text.padRun(" " .. getText(VERB[e.s]))
        end
    else
        out[#out + 1] = Text.rgbTag(nameColor, k)
        out[#out + 1] = name
        local verb = (e.o and ORIGIN_VERB[e.o]) or VERB[e.s]
        out[#out + 1] = Text.rgbTag(ChatLog.GREY, k)
        out[#out + 1] = verb and Text.padRun(" " .. getText(verb) .. ":") or ":"
        local quiet = (e.s == "low" or e.s == "whisper")
        addRuns(out, e.t, quiet and colors.quiet or colors.dialogue, colors.action, k, true)
    end
    return table.concat(out)
end

function ChatLog.format(e, dim)
    if e.kind == "rp" then return ChatLog.formatRelayed(e, dim) end
    if e.kind == "system" then
        return marker(e) .. " <SIZE:" .. fontSize(false) .. "> " .. Text.rgbTag(ChatLog.SYSTEM) .. Text.escapeRich(e.t)
    end
    return marker(e) .. (e.line or "")
end

-- Rendering ---------------------------------------------------------------------------------------------------------

-- Installs the marker-recording hooks on a chat tab (an ISRichTextPanel made by ISChat:createTab).
function ChatLog.hookTab(tab)
    if tab.frpcHooked then return end
    tab.frpcHooked = true
    tab.frpcMarks = {}
    tab.processCommand = function(self, command, x, y, lineImageHeight, lineHeight)
        local id = string.match(command, "^FRPCM:(%d+)$")
        if id then
            self.frpcMarks[#self.frpcMarks + 1] = { id = tonumber(id), y = y }
            return x, y, lineImageHeight
        end
        return ISRichTextPanel.processCommand(self, command, x, y, lineImageHeight, lineHeight)
    end
    tab.paginate = function(self)
        self.frpcMarks = {}
        ISRichTextPanel.paginate(self)
    end
    -- Same as ISChat.render_chatText, plus the hover band under the text.
    tab.render = function(self)
        self:setStencilRect(0, 0, self.width, self.height)
        if FRPC.Hover then FRPC.Hover.drawBand(self) end
        ISRichTextPanel.render(self)
        self:clearStencilRect()
    end
end

function ChatLog.render(tabID)
    local tab = ChatLog.findTab(tabID)
    if tab == nil then return end
    ChatLog.hookTab(tab)
    local list = ChatLog.entries[tabID] or {}
    local lines, byId = {}, {}
    local n = 0
    for i = #list, 1, -1 do
        local e = list[i]
        local vis = ChatLog.visibility(e)
        if vis ~= "hide" then
            local ok, line = pcall(ChatLog.format, e, vis == "dim")
            if ok and line then
                table.insert(lines, 1, line)
                byId[e.id] = e
                n = n + 1
                if n >= ChatLog.RENDER_ENTRIES then break end
            elseif not ok then
                FRPC.info("format failed: %s", tostring(line))
            end
        end
    end
    local atBottom = VanillaChat.isAtBottom(tab)
    tab.frpcById = byId
    tab.chatTextLines = lines
    tab.text = table.concat(lines, " <LINE> ")
    VanillaChat.repaint(tab, atBottom)
end

function ChatLog.renderAll()
    local c = chat()
    if c == nil or c.tabs == nil then return end
    for _, t in ipairs(c.tabs) do ChatLog.render(t.tabID) end
end

-- The entry under panel-relative y, with the y range its lines take (content coordinates), or nil.
function ChatLog.entryAt(tab, mouseY)
    local marks = tab.frpcMarks
    if marks == nil or #marks == 0 or tab.frpcById == nil then return nil end
    local cy = mouseY - tab.marginTop - tab:getYScroll()
    if cy < 0 then return nil end
    local contentEnd = tab:getScrollHeight() - tab.marginTop - tab.marginBottom
    if cy > contentEnd then return nil end
    local hit = nil
    for i = 1, #marks do
        if marks[i].y <= cy then hit = i else break end
    end
    if hit == nil then return nil end
    local y2 = marks[hit + 1] and marks[hit + 1].y or contentEnd
    return tab.frpcById[marks[hit].id], marks[hit].y, y2
end

-- Adding ------------------------------------------------------------------------------------------------------------

function ChatLog.blink(tabID)
    local c = chat()
    if c == nil or c.panel == nil or c.chatText == nil then return end
    local tab = ChatLog.findTab(tabID)
    if tab == nil or tab == c.chatText then return end
    VanillaChat.blink(c.panel, tab)
end

-- A relayed message from the server. Returns the entry and its visibility, or nil if the author is muted.
function ChatLog.addRelayed(args)
    local c = chat()
    if c ~= nil and c.mutedUsers ~= nil and c.mutedUsers[args.u] then return nil end
    local me = getPlayer()
    local mine = me ~= nil and me:getUsername() == args.u
    local dist = 0
    if me ~= nil and not mine and args.x ~= nil then
        dist = FRPC.distance(me:getX(), me:getY(), me:getZ(), args.x, args.y, args.z)
    end
    local stream = FRPC.STREAM_BY_ID[args.s]
    local tabID = ChatLog.MAIN_TAB_ID
    if stream.tab == "ooc" and ChatLog.findTab(ChatLog.OOC_TAB_ID) then tabID = ChatLog.OOC_TAB_ID end
    local e = push(tabID, {
        kind = "rp", s = args.s, u = args.u, n = args.n, c = Text.toColor(args.c), t = args.t, o = args.o,
        x = args.x, y = args.y, z = args.z, dist = dist, mine = mine, time = getHourMinute(),
    })
    local vis = ChatLog.visibility(e)
    if vis ~= "hide" then ChatLog.blink(tabID) end
    ChatLog.render(tabID)
    return e, vis
end

-- A vanilla chat message (OnAddMessage). /all goes to the OOC tab when that option is on. Returns the tab it went to.
function ChatLog.addVanilla(message, tabID)
    local chatObj = message:getChat()
    local chatType = chatObj and tostring(chatObj:getType()) or nil
    if chatType == "general" and Options.oocAll:getValue() and ChatLog.findTab(ChatLog.OOC_TAB_ID) then
        tabID = ChatLog.OOC_TAB_ID
    end
    if ChatLog.findTab(tabID) == nil then tabID = ChatLog.MAIN_TAB_ID end
    push(tabID, { kind = "vanilla", msg = message, line = message:getTextWithPrefix(), u = message:getAuthor(),
                  chatType = chatType })
    ChatLog.blink(tabID)
    ChatLog.render(tabID)
    return tabID
end

-- A notice from the mod, in the tab the player is looking at.
function ChatLog.addSystem(text)
    local c = chat()
    local tabID = (c and c.chatText and c.chatText.tabID) or ChatLog.MAIN_TAB_ID
    push(tabID, { kind = "system", t = text })
    ChatLog.render(tabID)
end

-- Vanilla re-reads every message's prefix when the timestamp/tag/font settings change.
function ChatLog.refreshPrefixes()
    for _, list in pairs(ChatLog.entries) do
        for _, e in ipairs(list) do
            if e.kind == "vanilla" and e.msg then
                local ok, line = pcall(function() return e.msg:getTextWithPrefix() end)
                if ok and line then e.line = line end
            end
        end
    end
    ChatLog.renderAll()
end

function ChatLog.clearTab(tabID)
    ChatLog.entries[tabID] = {}
    ChatLog.render(tabID)
end

return ChatLog
