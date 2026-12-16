-- Copyright (C) 2026 Fungusfriend
-- SPDX-License-Identifier: GPL-3.0-or-later

-- Test only, never upload. A chat mod with a bug on purpose, for case 30 in Fungal RP Chat's TESTING.md: it wraps
-- ISChat.addLineInChat and ISChat.onCommandEntered and fails on the word "frpcboom", the way a careless chat filter
-- fails on a message with no author.
--
-- List it before Fungal RP Chat (Mods=FRPCTestWrapper;FungalRPChat). The game loads each mod's Lua in Mods= order
-- (LuaManager.LoadDirBase, build 26486631), so Fungal RP Chat then saves these wrappers as the functions it wraps,
-- and their errors reach its error log line.

require "Chat/ISChat"

local function fail()
    local author = nil
    ---@diagnostic disable-next-line: need-check-nil, undefined-field
    return author:lower() -- indexes nil, like getAuthor():lower() on a message with no author
end

local origAddLine = ISChat.addLineInChat
ISChat.addLineInChat = function(message, tabID)
    local text = message:getTextWithPrefix()
    if text and string.find(text, "frpcboom", 1, true) then fail() end
    return origAddLine(message, tabID)
end

local origCommand = ISChat.onCommandEntered
function ISChat:onCommandEntered()
    if ISChat.instance.textEntry:getText() == "/frpcboom" then fail() end
    return origCommand(self)
end
