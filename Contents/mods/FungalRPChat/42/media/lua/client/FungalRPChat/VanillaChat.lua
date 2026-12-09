-- NOT licensed under the GPL, unlike the rest of this mod. This file ports Lua code from Project Zomboid
-- (media/lua/client/Chat/ISChat.lua: onCommandEntered, onSwitchStream, addLineInChat), which is
-- Copyright (C) The Indie Stone. Port: 2026 Fungusfriend.
--
-- Additional permission under GNU GPL version 3 section 7: If you modify this mod, or any covered work, by
-- combining it with this file (or a modified version of it), containing parts covered by the terms of Project
-- Zomboid's licence, the licensors of this mod grant you additional permission to convey the resulting work.

-- The parts of vanilla's chat window that ChatHooks.lua and ChatLog.lua replace but must keep behaving as vanilla
-- does. Each helper is one step of a vanilla function, named after what it does there. After a game update, diff
-- ISChat.lua against these.

require "Chat/ISChat"
require "FungalRPChat/Core"

local FRPC = FungalRPChat

local VanillaChat = {}
FRPC.VanillaChat = VanillaChat

-- onCommandEntered ---------------------------------------------------------------------------------------------------

-- The slow-mode guard. True when the message must wait (and the chat shows the slow-mode notice).
function VanillaChat.slowModeBlocks(chat, ignoresSlowMode)
    if not ignoresSlowMode and chat.timerMessageSlowMode > getTimestampMs() then
        chat.showSlowModeFeedback = true
        return true
    end
    return false
end

-- Start the slow-mode timer after a message is sent.
function VanillaChat.startSlowMode(chat, ignoresSlowMode)
    if not ignoresSlowMode then
        chat.timerMessageSlowMode = getTimestampMs() + (getServerOptions():getInteger("ChatMessageSlowModeTime") * 1000)
    end
end

-- Newlines pasted into the entry become spaces, unless the role may post empty lines.
function VanillaChat.stripNewlines(command, allowsEmptyLines)
    if allowsEmptyLines then return command end
    return (string.gsub(command or "", "[\n\r]", " "))
end

-- A slash command that isn't chat goes to the server as a command.
function VanillaChat.sendServerCommand(chat, command)
    SendCommandToServer(command)
    chat:logChatCommand(command)
end

-- The end of every handled entry.
function VanillaChat.finishSend(chat)
    doKeyPress(false)
    chat.timerTextEntry = 20
end

-- onSwitchStream -----------------------------------------------------------------------------------------------------

-- Private-message name completion: "/pm bo" + Tab -> "/pm bob". Vanilla matches the last word anywhere in a name
-- (string.match); this matches the start of the name, so pattern characters in a name can't break it.
function VanillaChat.completeUsername(text)
    local words = luautils.split(text, " ")
    if #words < 2 then return false end
    local online = getOnlinePlayers()
    if online == nil then return false end
    local last = string.lower(words[#words])
    for i = 0, online:size() - 1 do
        local username = online:get(i):getUsername()
        if string.sub(string.lower(username), 1, #last) == last then
            local txt = ""
            for j = 1, #words - 1 do txt = txt .. words[j] .. " " end
            ISChat.instance.textEntry:setText(txt .. username)
            return true
        end
    end
    return false
end

-- addLineInChat ------------------------------------------------------------------------------------------------------

-- A muted author's message is blanked. True when the message was muted.
function VanillaChat.muteIfIgnored(chat, message)
    local author = message:getAuthor()
    if author and chat.mutedUsers[author] then
        message:setText("* * *")
        return true
    end
    return false
end

-- Before the first tab is shown, messages go to the default tab.
function VanillaChat.ensureActiveTab(chat)
    if not chat.chatText then
        chat.chatText = chat.defaultTab
        chat:onActivateView()
    end
end

-- A tab that isn't the one shown blinks until it's opened.
function VanillaChat.blink(panel, tab)
    for _, title in ipairs(panel.blinkTabs) do
        if title == tab.tabTitle then return end
    end
    table.insert(panel.blinkTabs, tab.tabTitle)
end

-- Whether the tab is scrolled to the newest line (so it should stay there after new text).
function VanillaChat.isAtBottom(tab)
    local vscroll = tab.vscroll
    return (tab:getScrollHeight() <= tab:getHeight()) or (vscroll ~= nil and vscroll.pos == 1)
end

-- Lay the new text out, and keep a tab that was at the bottom there.
function VanillaChat.repaint(tab, atBottom)
    tab:paginate()
    if atBottom then tab:setYScroll(-10000) end
end

return VanillaChat
