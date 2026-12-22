-- Copyright (C) 2026 Fungusfriend
-- SPDX-License-Identifier: GPL-3.0-or-later

-- Changes to vanilla's chat window (ISChat). This file loads before ISChat.createChat runs (OnGameStart), so the
-- functions createChat and createChildren hand to events and the text entry are already these ones.
--
--   onCommandEntered  RP streams go to the server relay; vanilla streams to the game's chat; mod commands here.
--                     Other slash commands go to the function this replaced (vanilla's, or another mod's wrapper).
--   focus / unfocus   keep an unsent message (draft) when the chat loses focus, and put it back on focus.
--   onPressUp / Down  history only while the history key (Options > Mods, default Left Alt) is held; the message being
--                     typed comes back when you go past the newest history entry.
--   onSwitchStream    Tab cycles the channel prefix and keeps the message.
--   addLineInChat     runs the function it wraps, then vanilla messages go into ChatLog; say/shout bubbles are
--                     redrawn in the name colour.
--   updateChatPrefixSettings / onContextClear
--                     run the functions they wrap, then redraw or clear ChatLog's tab.
--   onTabAdded        adds the OOC tab after the main tab.
--   createChildren    adds the Focus, sound, and guide buttons to the title bar.
-- Steps of the replaced functions that must stay as vanilla wrote them are in VanillaChat.lua (not GPL; see its
-- header).

require "Chat/ISChat"
require "ISUI/ISContextMenu"
require "FungalRPChat/Core"
require "FungalRPChat/Text"
require "FungalRPChat/Options"
require "FungalRPChat/Net"
require "FungalRPChat/ChatLog"
require "FungalRPChat/VanillaChat"

local FRPC = FungalRPChat
local Text = FRPC.Text
local Options = FRPC.Options
local Net = FRPC.Net
local ChatLog = FRPC.ChatLog
local VanillaChat = FRPC.VanillaChat

local Hooks = {}
FRPC.ChatHooks = Hooks

-- The unsent message kept while the chat is unfocused.
Hooks.draft = nil
local sending = false

local function hasCap(capName)
    local p = getPlayer()
    local role = p and p:getRole()
    local cap = Capability and Capability[capName]
    return role ~= nil and cap ~= nil and role:hasCapability(cap)
end

local function canUse(stream)
    if stream.kind ~= "vanilla" then return true end
    local ok, res = pcall(checkPlayerCanUseChat, stream.check)
    return ok and res == true
end

-- Sending ----------------------------------------------------------------------------------------------------------

function Hooks.send(stream, body)
    local fix = Options.grammar:getValue()
    if FRPC.isRelayed(stream) then
        if fix then body = Text.fixGrammar(stream.kind, body) end
        Net.sendMessage(stream.id, body)
        return
    end
    local chat = ISChat.instance
    if stream.id == "faction" or stream.id == "safehouse" then
        if fix then body = Text.capitalizeSentences(Text.capitalizeFirst(body)) end
        if stream.id == "faction" then proceedFactionMessage(body) else processSafehouseMessage(body) end
        local copy = fix and Text.autoQuote(body) or body
        Net.sendMessage("low", copy, stream.id)
    elseif stream.id == "general" then
        processGeneralMessage(body)
    elseif stream.id == "pm" then
        local username = proceedPM(body)
        if username and username ~= "" then
            chat.chatText.lastChatCommand = "/pm " .. username .. " "
        end
    elseif stream.id == "admin" then
        processAdminChatMessage(body)
    end
end

-- /name, /rphelp, /focus
function Hooks.runModCommand(id, body)
    if id == "name" then
        Net.setName(Text.trim(body))
    elseif id == "help" then
        if FRPC.TutorialWindow then FRPC.TutorialWindow.open() end
    elseif id == "focus" then
        if FRPC.Focus then FRPC.Focus.toggle() end
    end
end

local finishSend = VanillaChat.finishSend

-- An error in a function this file wraps comes from vanilla or from another mod's wrapper, not from this mod: say so,
-- so the line isn't read as a Fungal RP Chat bug.
function Hooks.logWrappedError(name, err)
    FRPC.info("%s: error in the function Fungal RP Chat wraps (vanilla's or another mod's): %s", name, tostring(err))
end

-- Vanilla's onCommandEntered, or another mod's wrapper of it if that mod's file loaded first.
local vanillaCommandEntered = ISChat.onCommandEntered

-- A slash command that isn't chat or a mod command, such as /invisible or another mod's command, goes to the function
-- this one replaced, with the entry untouched (unfocus empties it). Vanilla sends it to the server and logs it.
function Hooks.passOnCommand(chat)
    Hooks.draft = nil
    sending = true
    local ok, err = pcall(vanillaCommandEntered, chat)
    sending = false
    if not ok then Hooks.logWrappedError("onCommandEntered", err) end
end

---@diagnostic disable-next-line: duplicate-set-field
function ISChat:onCommandEntered()
    local chat = ISChat.instance
    local command = VanillaChat.stripNewlines(chat.textEntry:getText(), hasCap("EmptyLinesInChat"))
    local stream, body, prefix, modCommand = Text.parseCommand(command)
    if prefix == nil and not modCommand then
        Hooks.passOnCommand(chat)
        return
    end

    local ignoresSlowMode = hasCap("IgnoreChatSlowMode")
    if VanillaChat.slowModeBlocks(chat, ignoresSlowMode) then return end

    Hooks.draft = nil
    sending = true
    chat:unfocus()
    sending = false

    if command == nil or Text.trim(command) == "" then return end

    if modCommand then
        chat:logChatCommand(command)
        Hooks.runModCommand(modCommand, body)
        finishSend(chat)
        return
    end

    local tabKey = ChatLog.tabKey(chat.chatText.tabID)
    if stream == nil then
        stream = FRPC.STREAM_BY_ID[FRPC.TAB_DEFAULT[tabKey] or "say"]
    end
    -- Vanilla's tab rule: admin chat only in the admin tab, and only admin chat there.
    if (stream.id == "admin") ~= (tabKey == "admin") then
        local right = stream.id == "admin" and ChatLog.ADMIN_TAB_ID or ChatLog.MAIN_TAB_ID
        local actual = chat.chatText.tabID == ChatLog.OOC_TAB_ID and ChatLog.MAIN_TAB_ID or chat.chatText.tabID
        showWrongChatTabMessage(actual, right, prefix ~= "" and prefix or stream.cmds[1] .. " ")
        finishSend(chat)
        return
    end

    body = Text.trim(body)
    if body == "" then return end
    if prefix ~= "" then chat.chatText.lastChatCommand = prefix end
    chat:logChatCommand(command)
    VanillaChat.startSlowMode(chat, ignoresSlowMode)
    Hooks.send(stream, body)
    finishSend(chat)
end

-- Drafts --------------------------------------------------------------------------------------------------------

local vanillaFocus = ISChat.focus
local vanillaUnfocus = ISChat.unfocus

---@diagnostic disable-next-line: duplicate-set-field
function ISChat:focus()
    vanillaFocus(self)
    if Hooks.draft ~= nil and Hooks.draft ~= "" then
        self.textEntry:setText(Hooks.draft)
    end
end

---@diagnostic disable-next-line: duplicate-set-field
function ISChat:unfocus()
    -- unfocus also runs on every click in the world (ISChat.unfocusEvent), when the entry is already empty: only a
    -- focused chat has a message to keep.
    if ISChat.focused and not sending and self.textEntry ~= nil then
        local t = self.textEntry:getText() or ""
        local last = (self.chatText and self.chatText.lastChatCommand) or ""
        if Text.trim(t) ~= "" and Text.trim(t) ~= Text.trim(last) then
            Hooks.draft = t
        else
            Hooks.draft = nil
        end
    end
    vanillaUnfocus(self)
end

-- History --------------------------------------------------------------------------------------------------------

local vanillaPressUp = ISChat.onPressUp
local vanillaPressDown = ISChat.onPressDown

function Hooks.historyAllowed()
    local key = Options.historyKeyCode()
    if key == 0 then return true end -- unbound: vanilla behaviour
    return isKeyDown(key)
end

function ISChat:onPressUp()
    local chat = ISChat.instance
    if chat == nil or not Hooks.historyAllowed() then return end
    local ct = chat.chatText
    if (ct.logIndex or 0) == 0 then ct.frpcStash = chat.textEntry:getText() end
    vanillaPressUp(self)
end

function ISChat:onPressDown()
    local chat = ISChat.instance
    if chat == nil or not Hooks.historyAllowed() then return end
    local ct = chat.chatText
    if (ct.logIndex or 0) <= 1 then
        ct.logIndex = 0
        chat.textEntry:setText(ct.frpcStash or "")
        return
    end
    vanillaPressDown(self)
end

-- Tab key: next channel ------------------------------------------------------------------------------------------

local CYCLE = {
    main = { "say", "low", "whisper", "yell", "me", "lme", "wme", "yme", "looc", "faction", "safehouse", "general", "pm" },
    ooc = { "looc", "general" },
    admin = { "admin" },
}

ISChat.onSwitchStream = function()
    if not ISChat.focused or ISChat.instance == nil then return end
    local chat = ISChat.instance
    local text = chat.textEntry:getInternalText() or ""
    local tabKey = ChatLog.tabKey(chat.chatText.tabID)
    local stream, body = Text.parseCommand(text)
    if stream and stream.id == "pm" and VanillaChat.completeUsername(text) then return end
    if stream == nil then stream = FRPC.STREAM_BY_ID[FRPC.TAB_DEFAULT[tabKey] or "say"] end

    local list = CYCLE[tabKey] or CYCLE.main
    local start = 0
    for i, id in ipairs(list) do
        if id == stream.id then start = i break end
    end
    for step = 1, #list do
        local nextStream = FRPC.STREAM_BY_ID[list[((start + step - 1) % #list) + 1]]
        if canUse(nextStream) then
            chat.textEntry:setText(nextStream.cmds[1] .. " " .. Text.trim(body or ""))
            return
        end
    end
end

-- Messages from vanilla chat -------------------------------------------------------------------------------------

local function blinkIndex(chat, tabID)
    local tab = ChatLog.findTab(tabID)
    local blinking = chat.panel and chat.panel.blinkTabs
    if tab == nil or blinking == nil then return nil end
    for i, title in ipairs(blinking) do
        if title == tab.tabTitle then return i end
    end
    return nil
end

-- Vanilla's addLineInChat, or another mod's wrapper of it if that mod's file loaded first. It runs first: vanilla
-- blanks a muted author's message, shows the default tab if none is shown yet, blinks the message's tab, and adds the
-- line to the tab's text, which ChatLog.render then replaces with its own.
local vanillaAddLine = ISChat.addLineInChat
---@diagnostic disable-next-line: duplicate-set-field
ISChat.addLineInChat = function(message, tabID)
    local chat = ISChat.instance
    if chat == nil then return end
    local wasBlinking = blinkIndex(chat, tabID) ~= nil
    local ok, err = pcall(vanillaAddLine, message, tabID)
    if not ok then Hooks.logWrappedError("addLineInChat", err) end

    if FRPC.Bubbles then FRPC.Bubbles.redrawVanilla(message) end
    local author = message:getAuthor()
    if author and chat:isMuted(author) then return end
    local shownIn = ChatLog.addVanilla(message, tabID)
    -- /all moved to the OOC tab: the tab vanilla blinked doesn't show the message.
    if shownIn ~= tabID and not wasBlinking then
        local i = blinkIndex(chat, tabID)
        if i then table.remove(chat.panel.blinkTabs, i) end
    end
    if FRPC.Notify then FRPC.Notify.onVanilla(message) end
end

-- Vanilla saves the settings and rebuilds its tab text; ChatLog then redraws from its entries.
local vanillaPrefixSettings = ISChat.updateChatPrefixSettings
---@diagnostic disable-next-line: duplicate-set-field
function ISChat:updateChatPrefixSettings()
    vanillaPrefixSettings(self)
    ChatLog.refreshPrefixes()
end

local vanillaContextClear = ISChat.onContextClear
---@diagnostic disable-next-line: duplicate-set-field
function ISChat:onContextClear()
    if self.chatText == nil then return end
    vanillaContextClear(self)
    ChatLog.clearTab(self.chatText.tabID)
end

-- Tabs -----------------------------------------------------------------------------------------------------------

local vanillaCreateTab = ISChat.createTab
function ISChat:createTab()
    local tab = vanillaCreateTab(self)
    ChatLog.hookTab(tab)
    return tab
end

local oocStreamAdded = false
local vanillaTabAdded = ISChat.onTabAdded
ISChat.onTabAdded = function(tabTitle, tabID)
    vanillaTabAdded(tabTitle, tabID)
    if tabID == ChatLog.MAIN_TAB_ID and ChatLog.findTab(ChatLog.OOC_TAB_ID) == nil then
        if not oocStreamAdded then
            -- onTabAdded takes a tab's streams from allChatStreams (tabID is one-based there).
            table.insert(ISChat.allChatStreams,
                { name = "looc", command = "/looc ", shortCommand = "/lo ", tabID = ChatLog.OOC_TAB_ID + 1 })
            oocStreamAdded = true
        end
        vanillaTabAdded(getText("UI_FRPC_OocTab"), ChatLog.OOC_TAB_ID)
        ChatLog.render(ChatLog.MAIN_TAB_ID)
    end
end

-- The OOC tab isn't a Java tab, so don't tell the game it has focus.
local vanillaActivateView = ISChat.onActivateView
---@diagnostic disable-next-line: duplicate-set-field
function ISChat:onActivateView()
    local view = self.tabCnt > 1 and self.panel.activeView and self.panel.activeView.view or self.chatText
    if view ~= nil and view.tabID == ChatLog.OOC_TAB_ID then
        local realFocus = focusOnTab
        focusOnTab = function() end
        local ok, err = pcall(vanillaActivateView, self)
        focusOnTab = realFocus
        if not ok then Hooks.logWrappedError("onActivateView", err) end
        return
    end
    vanillaActivateView(self)
end

local vanillaInitChat = ISChat.initChat
ISChat.initChat = function()
    vanillaInitChat()
    ChatLog.reset()
end

-- Title bar buttons and the gear menu -------------------------------------------------------------------------------

local ICONS = {
    focus = "media/ui/FungalRPChat/Icon_Focus.png",
    sound = "media/ui/FungalRPChat/Icon_Sound.png",
    help = "media/ui/FungalRPChat/Icon_Help.png",
}

local function makeButton(self, icon, tooltipKey, onClick)
    local th = self:titleBarHeight()
    local bh = th - 2
    local b = ISButton:new(0, 1, bh, bh, "", self, onClick)
    b.anchorRight = true
    b.anchorLeft = false
    b:initialise()
    b.borderColor.a = 0.0
    b.backgroundColor.a = 0
    b.backgroundColorMouseOver.a = 0
    b:setImage(getTexture(icon))
    b:forceImageSize(bh - 4, bh - 4)
    b:setTooltip(getText(tooltipKey))
    self:addChild(b)
    return b
end

local vanillaCreateChildren = ISChat.createChildren
function ISChat:createChildren()
    vanillaCreateChildren(self)
    local bh = self:titleBarHeight() - 2
    self.frpcFocusButton = makeButton(self, ICONS.focus, "UI_FRPC_Btn_Focus", function() FRPC.Focus.toggle() end)
    self.frpcSoundButton = makeButton(self, ICONS.sound, "UI_FRPC_Btn_Sound", function()
        Options.setNotify(not Options.notify:getValue())
    end)
    self.frpcHelpButton = makeButton(self, ICONS.help, "UI_FRPC_Btn_Help", function() FRPC.TutorialWindow.open() end)
    -- Right to left, starting left of the gear button.
    local x = self.gearButton:getX()
    for _, b in ipairs({ self.frpcHelpButton, self.frpcSoundButton, self.frpcFocusButton }) do
        x = x - bh - 2
        b:setX(x)
    end
end

-- Fade the new buttons with the others; a feature that's off is drawn faint.
local vanillaMakeFade = ISChat.makeFade
function ISChat:makeFade(fraction)
    vanillaMakeFade(self, fraction)
    local alpha = self:calcAlpha(ISChat.minControlOpaque, ISChat.maxGeneralOpaque, fraction)
    local focusOn = FRPC.Focus and (FRPC.Focus.on or FRPC.Focus.focal ~= nil)
    if self.frpcFocusButton then
        self.frpcFocusButton.textureColor.a = alpha * (focusOn and 1 or 0.4)
    end
    if self.frpcSoundButton then
        self.frpcSoundButton.textureColor.a = alpha * (Options.notify:getValue() and 1 or 0.4)
    end
    if self.frpcHelpButton then self.frpcHelpButton.textureColor.a = alpha end
end

local vanillaGear = ISChat.onGearButtonClick
---@diagnostic disable-next-line: duplicate-set-field
function ISChat:onGearButtonClick()
    -- Catch the menu vanilla builds (ISContextMenu.get clears the menu, so it can't be fetched again afterwards).
    local context = nil
    local realGet = ISContextMenu.get
    ISContextMenu.get = function(...)
        context = realGet(...)
        return context
    end
    local ok, err = pcall(vanillaGear, self)
    ISContextMenu.get = realGet
    if not ok then Hooks.logWrappedError("onGearButtonClick", err) end
    if context == nil then return end
    local Focus = FRPC.Focus
    local opt = context:addOption(getText("UI_FRPC_Menu_Focus"), nil, function() Focus.toggle() end)
    context:setOptionChecked(opt, Focus.on)
    if Focus.focal then
        context:addOption(getText("UI_FRPC_Menu_StopListening", FRPC.Profiles.name(Focus.focal)), nil,
            function() Focus.setFocal(nil) end)
    end
    opt = context:addOption(getText("UI_FRPC_Menu_Sound"), nil, function()
        Options.setNotify(not Options.notify:getValue())
    end)
    context:setOptionChecked(opt, Options.notify:getValue())
    context:addOption(getText("UI_FRPC_Menu_Settings"), nil, function() FRPC.SettingsWindow.open() end)
    context:addOption(getText("UI_FRPC_Menu_Guide"), nil, function() FRPC.TutorialWindow.open() end)
end

return Hooks
