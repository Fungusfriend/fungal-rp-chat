-- Copyright (C) 2026 Fungusfriend
-- SPDX-License-Identifier: GPL-3.0-or-later

-- RP Chat settings window (chat gear menu > RP Chat settings). Everything else is in Options > Mods.
--   Chat name: set or reset (same as /name).
--   Colours: pick a row (your name, dialogue, actions, quiet speech, OOC), then a palette colour or Custom (colour
--            wheel). Your name colour is stored on the server so everyone sees it; text colours are yours only.

require "ISUI/ISCollapsableWindow"
require "ISUI/ISButton"
require "ISUI/ISTextEntryBox"
require "ISUI/ISColorPickerHSB"
require "FungalRPChat/Core"
require "FungalRPChat/Text"
require "FungalRPChat/Options"
require "FungalRPChat/Profiles"
require "FungalRPChat/Net"

local FRPC = FungalRPChat
local Text = FRPC.Text
local Options = FRPC.Options

local SettingsWindow = ISCollapsableWindow:derive("FRPCSettingsWindow")
FRPC.SettingsWindow = SettingsWindow

local FONT_HGT_SMALL = getTextManager():getFontHeight(UIFont.Small)
local FONT_HGT_MEDIUM = getTextManager():getFontHeight(UIFont.Medium)
local PAD = 10
local GAP = 6
local BTN_H = FONT_HGT_SMALL + 6
local WIDTH = 440
local PALETTE_COLS = 8

SettingsWindow.TARGETS = {
    { key = "name", label = "UI_FRPC_Set_NameColor" },
    { key = "dialogue", label = "UI_FRPC_Set_Dialogue" },
    { key = "action", label = "UI_FRPC_Set_Action" },
    { key = "quiet", label = "UI_FRPC_Set_Quiet" },
    { key = "ooc", label = "UI_FRPC_Set_Ooc" },
}

local function myUsername()
    local me = getPlayer()
    return me and me:getUsername() or nil
end

local function button(self, x, y, w, title, onClick)
    local b = ISButton:new(x, y, w, BTN_H, title, self, onClick)
    b:initialise()
    b:instantiate()
    self:addChild(b)
    return b
end

-- Colours ---------------------------------------------------------------------------------------------------------

function SettingsWindow:colorOf(key)
    if self.preview and self.preview.key == key then return self.preview.c end
    if key == "name" then
        return Text.readable(self.pendingName or FRPC.Profiles.color(myUsername()))
    end
    return Options.colors[key]
end

function SettingsWindow:apply(key, c)
    c = Text.toColor(c)
    if c == nil then return end
    if key == "name" then
        FRPC.Net.setColor(c)
        self.pendingName = c
    else
        Options.setColor(key, c)
    end
end

function SettingsWindow:reset(key)
    if key == "name" then
        FRPC.Net.setColor(nil)
        self.pendingName = Text.defaultNameColor(myUsername())
    else
        Options.resetColor(key)
    end
end

function SettingsWindow:select(key)
    self.selected = key
end

function SettingsWindow:openPicker()
    self:closePicker()
    local key = self.selected
    local c = self:colorOf(key)
    local picker = ISColorPickerHSB:new(0, 0, ColorInfo.new(c.r, c.g, c.b, 1))
    picker:initialise()
    picker.keepOnScreen = true
    picker.pickedTarget = self
    -- Live preview while dragging; only Accept applies (and, for the name colour, sends it to the server).
    picker.pickedFunc = function(win, rgb)
        win.preview = { key = key, c = { r = rgb.r, g = rgb.g, b = rgb.b } }
    end
    picker.onSave = function(p)
        self:apply(key, p.pickedRGB)
        p:removeSelf()
        return true
    end
    picker.removeSelf = function(p)
        ISColorPickerHSB.removeSelf(p)
        if self.picker == p then
            self.picker = nil
            self.preview = nil
        end
    end
    picker:setX(self.customButton:getAbsoluteX())
    picker:setY(self.customButton:getAbsoluteY() + BTN_H + 2)
    picker:addToUIManager()
    picker:bringToTop()
    self.picker = picker
end

function SettingsWindow:closePicker()
    if self.picker then self.picker:removeSelf() end
end

-- Layout ----------------------------------------------------------------------------------------------------------

function SettingsWindow:createChildren()
    ISCollapsableWindow.createChildren(self)
    local w = self.width
    local y = self:titleBarHeight() + PAD

    -- Chat name
    self.nameLabelY = y
    y = y + FONT_HGT_SMALL + 4
    local bw = 70
    self.nameEntry = ISTextEntryBox:new(FRPC.Profiles.name(myUsername()), PAD, y, w - PAD * 2 - (bw + GAP) * 2, BTN_H)
    self.nameEntry:initialise()
    self.nameEntry:instantiate()
    self.nameEntry:setMaxTextLength(FRPC.sandbox("MaxNameLength", 32))
    self:addChild(self.nameEntry)
    self.nameSet = button(self, w - PAD - bw * 2 - GAP, y, bw, getText("UI_FRPC_Set_SetName"), function()
        FRPC.Net.setName(Text.trim(self.nameEntry:getText() or ""))
    end)
    self.nameReset = button(self, w - PAD - bw, y, bw, getText("UI_FRPC_Set_ResetName"), function()
        FRPC.Net.setName("")
    end)
    if not FRPC.sandbox("AllowCustomNames", true) then
        self.nameEntry:setEditable(false)
        self.nameSet:setEnable(false)
        self.nameReset:setEnable(false)
        self.namesOff = true
    end
    y = y + BTN_H + PAD

    -- Colour rows
    self.colorsLabelY = y
    y = y + FONT_HGT_SMALL + 4
    self.rows = {}
    for _, t in ipairs(SettingsWindow.TARGETS) do
        local key = t.key
        local b = button(self, PAD, y, w - PAD * 2, getText(t.label), function() self:select(key) end)
        b.frpcKey = key
        b.render = function(btn)
            ISButton.render(btn)
            local c = self:colorOf(btn.frpcKey)
            local sw = btn.height - 6
            btn:drawRect(btn.width - sw * 3 - 4, 3, sw * 3, sw, 1, c.r, c.g, c.b)
            btn:drawRectBorder(btn.width - sw * 3 - 4, 3, sw * 3, sw, 1, 0.4, 0.4, 0.4)
            if self.selected == btn.frpcKey then
                btn:drawRectBorder(0, 0, btn.width, btn.height, 1, 1, 0.85, 0.4)
            end
        end
        self.rows[#self.rows + 1] = b
        y = y + BTN_H + 2
    end
    y = y + PAD - 2

    -- Palette
    local sw = math.floor((w - PAD * 2 - GAP * (PALETTE_COLS - 1)) / PALETTE_COLS)
    for i, c in ipairs(FRPC.PALETTE) do
        local col = (i - 1) % PALETTE_COLS
        local rowN = math.floor((i - 1) / PALETTE_COLS)
        local b = ISButton:new(PAD + col * (sw + GAP), y + rowN * (BTN_H + GAP), sw, BTN_H, "", self,
            function() self:apply(self.selected, c) end)
        b:initialise()
        b.backgroundColor = { r = c.r, g = c.g, b = c.b, a = 1 }
        b.backgroundColorMouseOver = { r = c.r * 0.8, g = c.g * 0.8, b = c.b * 0.8, a = 1 }
        b.borderColor = { r = 0.3, g = 0.3, b = 0.3, a = 1 }
        self:addChild(b)
    end
    y = y + math.ceil(#FRPC.PALETTE / PALETTE_COLS) * (BTN_H + GAP) + GAP

    local cbw = 110
    self.customButton = button(self, PAD, y, cbw, getText("UI_FRPC_Set_Custom"), function() self:openPicker() end)
    button(self, PAD + cbw + GAP, y, cbw, getText("UI_FRPC_Set_ResetColor"), function() self:reset(self.selected) end)
    y = y + BTN_H + PAD

    -- Preview
    self.previewY = y
    y = y + FONT_HGT_MEDIUM * 3 + PAD

    button(self, w - PAD - 90, y, 90, getText("UI_FRPC_Set_Close"), function() self:close() end)
    y = y + BTN_H + PAD
    self:setHeight(y)
    self.resizeWidget:setY(self.height - self.resizeWidget:getHeight())
end

function SettingsWindow:render()
    ISCollapsableWindow.render(self)
    if self.isCollapsed then return end
    local grey = 0.8
    local label = getText("UI_FRPC_Set_NameHeader")
    if self.namesOff then label = label .. " " .. getText("UI_FRPC_Set_NamesOff") end
    self:drawText(label, PAD, self.nameLabelY, grey, grey, grey, 1, UIFont.Small)
    self:drawText(getText("UI_FRPC_Set_ColorsHeader"), PAD, self.colorsLabelY, grey, grey, grey, 1, UIFont.Small)

    -- Preview: one line of speech, one action, one OOC line, in the current colours.
    local tm = getTextManager()
    local name = FRPC.Profiles.name(myUsername())
    local nc = self:colorOf("name")
    local d, a, q, o = self:colorOf("dialogue"), self:colorOf("action"), self:colorOf("quiet"), self:colorOf("ooc")
    local font = UIFont.Medium
    local y = self.previewY
    self:drawRect(PAD - 4, y - 4, self.width - PAD * 2 + 8, FONT_HGT_MEDIUM * 3 + 8, 0.5, 0, 0, 0)

    local x = PAD
    local function put(s, c)
        self:drawText(s, x, y, c.r, c.g, c.b, 1, font)
        x = x + tm:MeasureStringX(font, s)
    end
    put(name, nc)
    put(": ", { r = 0.62, g = 0.62, b = 0.62 })
    put(getText("UI_FRPC_Set_PreviewSay"), d)
    put(" " .. getText("UI_FRPC_Set_PreviewLow"), q)
    y = y + FONT_HGT_MEDIUM
    x = PAD
    put("* ", a)
    put(name, nc)
    put(" " .. getText("UI_FRPC_Set_PreviewMe"), a)
    y = y + FONT_HGT_MEDIUM
    x = PAD
    put("(( ", o)
    put(name, nc)
    put(": " .. getText("UI_FRPC_Set_PreviewOoc") .. " ))", o)
end

function SettingsWindow:close()
    self:closePicker()
    ISCollapsableWindow.close(self)
    self:removeFromUIManager()
    if SettingsWindow.instance == self then SettingsWindow.instance = nil end
end

function SettingsWindow:new(x, y)
    local o = ISCollapsableWindow.new(self, x, y, WIDTH, 400)
    o.title = getText("UI_FRPC_Set_Title")
    o.resizable = false
    o.selected = "name"
    return o
end

function SettingsWindow.open()
    if SettingsWindow.instance then
        SettingsWindow.instance:bringToTop()
        return SettingsWindow.instance
    end
    local win = SettingsWindow:new((getCore():getScreenWidth() - WIDTH) / 2, getCore():getScreenHeight() / 2 - 260)
    win:initialise()
    win:addToUIManager()
    SettingsWindow.instance = win
    return win
end

return SettingsWindow
