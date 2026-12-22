-- Copyright (C) 2026 Fungusfriend
-- SPDX-License-Identifier: GPL-3.0-or-later

-- RP Chat guide (chat window "?" button, gear menu, or /rphelp). Two pages:
--   Commands: every chat command with its shortcuts and range, built from FRPC.STREAMS and the server's sandbox
--             ranges so the numbers are the ones in effect.
--   Features: what the mod does and where its settings are.

require "ISUI/ISCollapsableWindow"
require "ISUI/ISRichTextPanel"
require "ISUI/ISButton"
require "FungalRPChat/Core"
require "FungalRPChat/Text"
require "FungalRPChat/Options"

local FRPC = FungalRPChat
local esc = function(s) return FRPC.Text.escapeRich(s) end

local TutorialWindow = ISCollapsableWindow:derive("FRPCTutorialWindow")
FRPC.TutorialWindow = TutorialWindow

local FONT_HGT_SMALL = getTextManager():getFontHeight(UIFont.Small)
local PAD = 10
local BTN_H = FONT_HGT_SMALL + 6
local CMD_COLUMN = 190 -- x where the description starts

local function keyName(code)
    if code == nil or code == 0 then return getText("UI_FRPC_Guide_Unbound") end
    return Keyboard.getKeyName(code) or tostring(code)
end

local function cmdList(stream)
    return table.concat(stream.cmds, ", ")
end

local function row(cmds, desc)
    return " <RGB:0.95,0.85,0.55> " .. esc(cmds) .. " <SETX:" .. CMD_COLUMN .. "> <RGB:0.9,0.9,0.9> " .. esc(desc) .. " <LINE> "
end

function TutorialWindow.commandsText()
    local out = { " <H1> " .. esc(getText("UI_FRPC_Guide_CommandsTitle")) .. " <LINE> <TEXT> " }
    out[#out + 1] = " <RGB:0.8,0.8,0.8> " .. esc(getText("UI_FRPC_Guide_CommandsIntro")) .. " <LINE> <LINE> "

    out[#out + 1] = " <H2> " .. esc(getText("UI_FRPC_Guide_RpHeader")) .. " <LINE> <TEXT> "
    for _, s in ipairs(FRPC.STREAMS) do
        if s.kind ~= "vanilla" then
            out[#out + 1] = row(cmdList(s), getText("UI_FRPC_Guide_Cmd_" .. s.id, tostring(FRPC.streamRange(s))))
        end
    end
    out[#out + 1] = " <LINE> <H2> " .. esc(getText("UI_FRPC_Guide_ChannelsHeader")) .. " <LINE> <TEXT> "
    for _, s in ipairs(FRPC.STREAMS) do
        if s.kind == "vanilla" then
            out[#out + 1] = row(cmdList(s), getText("UI_FRPC_Guide_Cmd_" .. s.id, tostring(FRPC.getRange("Low"))))
        end
    end
    out[#out + 1] = " <LINE> <H2> " .. esc(getText("UI_FRPC_Guide_ModHeader")) .. " <LINE> <TEXT> "
    out[#out + 1] = row("/name " .. getText("UI_FRPC_Guide_NameArg"), getText("UI_FRPC_Guide_Cmd_name"))
    out[#out + 1] = row("/name", getText("UI_FRPC_Guide_Cmd_nameReset"))
    out[#out + 1] = row("/focus", getText("UI_FRPC_Guide_Cmd_focus"))
    out[#out + 1] = row("/rphelp", getText("UI_FRPC_Guide_Cmd_rphelp"))

    out[#out + 1] = " <LINE> <H2> " .. esc(getText("UI_FRPC_Guide_KeysHeader")) .. " <LINE> <TEXT> "
    out[#out + 1] = row(getText("UI_FRPC_Guide_Key_Tab"), getText("UI_FRPC_Guide_Key_TabDesc"))
    out[#out + 1] = row(keyName(FRPC.Options.historyKeyCode()) .. " + " .. getText("UI_FRPC_Guide_Key_UpDown"),
        getText("UI_FRPC_Guide_Key_HistoryDesc"))
    out[#out + 1] = " <LINE> <RGB:0.8,0.8,0.8> " .. esc(getText("UI_FRPC_Guide_FormatTips")) .. " <LINE> "
    return table.concat(out)
end

TutorialWindow.FEATURE_KEYS = {
    "Ranges", "Placeholders", "Grammar", "Names", "Colors", "Drafts", "Ooc", "Focus", "Focal", "Typing",
    "Notify", "Shouts", "Hover", "Bonus", "Faction",
}

function TutorialWindow.featuresText()
    local out = { " <H1> " .. esc(getText("UI_FRPC_Guide_FeaturesTitle")) .. " <LINE> <TEXT> " }
    for _, k in ipairs(TutorialWindow.FEATURE_KEYS) do
        out[#out + 1] = " <RGB:0.95,0.85,0.55> " .. esc(getText("UI_FRPC_Guide_F_" .. k)) .. " <LINE> "
        out[#out + 1] = " <RGB:0.9,0.9,0.9> " .. esc(getText("UI_FRPC_Guide_F_" .. k .. "_desc")) .. " <LINE> <LINE> "
    end
    return table.concat(out)
end

function TutorialWindow:createChildren()
    ISCollapsableWindow.createChildren(self)
    local th = self:titleBarHeight()
    local y = th + PAD
    local bw = 120
    self.commandsButton = ISButton:new(PAD, y, bw, BTN_H, getText("UI_FRPC_Guide_TabCommands"), self,
        function() self:showPage(1) end)
    self.commandsButton:initialise()
    self:addChild(self.commandsButton)
    self.featuresButton = ISButton:new(PAD + bw + 6, y, bw, BTN_H, getText("UI_FRPC_Guide_TabFeatures"), self,
        function() self:showPage(2) end)
    self.featuresButton:initialise()
    self:addChild(self.featuresButton)

    y = y + BTN_H + PAD
    local rh = self.resizable and self:resizeWidgetHeight() or 0
    self.richText = ISRichTextPanel:new(0, y, self.width, self.height - y - rh)
    self.richText:initialise()
    self.richText.background = false
    self.richText.autosetheight = false
    self.richText.clip = true
    self.richText.marginLeft = PAD
    self.richText.marginRight = PAD
    self.richText.anchorRight = true
    self.richText.anchorBottom = true
    self:addChild(self.richText)
    self.richText:addScrollBars()
    self:showPage(1)
end

function TutorialWindow:showPage(n)
    self.page = n
    self.richText.text = n == 1 and TutorialWindow.commandsText() or TutorialWindow.featuresText()
    self.richText:paginate()
    self.richText:setYScroll(0)
    local on, off = { r = 0.3, g = 0.5, b = 0.3, a = 1 }, { r = 0, g = 0, b = 0, a = 1 }
    self.commandsButton.backgroundColor = n == 1 and on or off
    self.featuresButton.backgroundColor = n == 2 and on or off
end

function TutorialWindow:onMouseWheel(del)
    if self.richText and self.richText:isMouseOver() then return self.richText:onMouseWheel(del) end
    return false
end

function TutorialWindow:close()
    ISCollapsableWindow.close(self)
    self:removeFromUIManager()
    if TutorialWindow.instance == self then TutorialWindow.instance = nil end
end

function TutorialWindow:new(x, y, w, h)
    local o = ISCollapsableWindow.new(self, x, y, w, h)
    o.title = getText("UI_FRPC_Guide_Title")
    o.resizable = true
    o.minimumWidth = 420
    o.minimumHeight = 260
    return o
end

function TutorialWindow.open(page)
    if TutorialWindow.instance then
        TutorialWindow.instance:showPage(page or TutorialWindow.instance.page or 1)
        TutorialWindow.instance:bringToTop()
        return TutorialWindow.instance
    end
    local w = math.min(640, getCore():getScreenWidth() - 40)
    local h = math.min(560, getCore():getScreenHeight() - 80)
    local win = TutorialWindow:new((getCore():getScreenWidth() - w) / 2, (getCore():getScreenHeight() - h) / 2, w, h)
    win:initialise()
    win:addToUIManager()
    TutorialWindow.instance = win
    if page then win:showPage(page) end
    return win
end

return TutorialWindow
