-- Copyright (C) 2026 Fungusfriend
-- SPDX-License-Identifier: GPL-3.0-or-later

-- Client settings.
--   Options > Mods (PZAPI.ModOptions): history key, notifications, Focus Mode, grammar fixes, custom shouts...
--   Text colours: the RP Chat settings window (palette or colour picker), saved to Zomboid\Lua\FungalRPChat.ini.
--   The name colour is stored on the server so everyone sees it (Net.setColor).

require "FungalRPChat/Core"
require "FungalRPChat/Text"
require "PZAPI/ModOptions"

local FRPC = FungalRPChat
local Text = FRPC.Text

local Options = {}
FRPC.Options = Options

local opts = PZAPI.ModOptions:create("FungalRPChat", "UI_FRPC_Options_Title")

Options.historyKey = opts:addKeyBind("historyKey", "UI_FRPC_Opt_HistoryKey", Keyboard.KEY_LMENU,
    "UI_FRPC_Opt_HistoryKey_tooltip")
Options.notify = opts:addTickBox("notify", "UI_FRPC_Opt_Notify", false, "UI_FRPC_Opt_Notify_tooltip")
Options.grammar = opts:addTickBox("grammar", "UI_FRPC_Opt_Grammar", true, "UI_FRPC_Opt_Grammar_tooltip")
Options.focusRange = opts:addSlider("focusRange", "UI_FRPC_Opt_FocusRange", 2, 30, 1, 6,
    "UI_FRPC_Opt_FocusRange_tooltip")
Options.focusStyle = opts:addComboBox("focusStyle", "UI_FRPC_Opt_FocusStyle", "UI_FRPC_Opt_FocusStyle_tooltip")
Options.focusStyle:addItem("UI_FRPC_Opt_FocusStyle_Hide", true)
Options.focusStyle:addItem("UI_FRPC_Opt_FocusStyle_Dim", false)
Options.dimAlways = opts:addTickBox("dimAlways", "UI_FRPC_Opt_DimAlways", false, "UI_FRPC_Opt_DimAlways_tooltip")
Options.dimRange = opts:addSlider("dimRange", "UI_FRPC_Opt_DimRange", 2, 60, 1, 12, "UI_FRPC_Opt_DimRange_tooltip")
Options.typing = opts:addTickBox("typing", "UI_FRPC_Opt_Typing", true, "UI_FRPC_Opt_Typing_tooltip")
Options.oocAll = opts:addTickBox("oocAll", "UI_FRPC_Opt_OocAll", true, "UI_FRPC_Opt_OocAll_tooltip")
Options.shouts = opts:addTextEntry("shouts", "UI_FRPC_Opt_Shouts", "", "UI_FRPC_Opt_Shouts_tooltip")
Options.sneakShouts = opts:addTextEntry("sneakShouts", "UI_FRPC_Opt_SneakShouts", "",
    "UI_FRPC_Opt_SneakShouts_tooltip")

function Options.get(option)
    return option:getValue()
end

function Options.historyKeyCode()
    return tonumber(Options.historyKey:getValue()) or 0
end

function Options.isDimStyle()
    return Options.focusStyle:getValue() == 2
end

function Options.setNotify(on)
    Options.notify:setValue(on and true or false)
    PZAPI.ModOptions:save()
end

-- "Hey!; Over here!" -> { "Hey!", "Over here!" }. Not "|": ModOptions.ini uses it as its field separator.
function Options.splitLines(s)
    local out = {}
    for part in string.gmatch(s or "", "[^;|]+") do
        part = Text.trim(part)
        if part ~= "" then out[#out + 1] = part end
    end
    return out
end

-- Text colours --------------------------------------------------------------------------------------------------

Options.COLOR_KEYS = { "dialogue", "action", "quiet", "ooc" }

Options.DEFAULT_COLORS = {
    dialogue = { r = 1.00, g = 1.00, b = 1.00 },
    action   = { r = 0.80, g = 0.70, b = 0.95 },
    quiet    = { r = 0.72, g = 0.76, b = 0.86 },
    ooc      = { r = 0.62, g = 0.82, b = 0.62 },
}

Options.colors = {}
for k, c in pairs(Options.DEFAULT_COLORS) do
    Options.colors[k] = { r = c.r, g = c.g, b = c.b }
end

-- The local player's own name colour as last sent to the server (nil: the default for their username).
Options.nameColor = nil

local FILE = "FungalRPChat.ini"

function Options.saveFile()
    local w = getFileWriter(FILE, true, false)
    if w == nil then return end
    for _, k in ipairs(Options.COLOR_KEYS) do
        local c = Options.colors[k]
        w:write(string.format("color.%s=%s,%s,%s\r\n", k, tostring(c.r), tostring(c.g), tostring(c.b)))
    end
    w:close()
end

function Options.loadFile()
    local r = getFileReader(FILE, false)
    if r == nil then return end
    while true do
        local line = r:readLine()
        if line == nil then break end
        local k, cr, cg, cb = string.match(line, "^color%.(%a+)=([%d%.]+),([%d%.]+),([%d%.]+)")
        if k and Options.colors[k] then
            local c = Text.toColor({ r = tonumber(cr), g = tonumber(cg), b = tonumber(cb) })
            if c then Options.colors[k] = c end
        end
    end
    r:close()
end

function Options.setColor(key, c)
    c = Text.toColor(c)
    if c == nil or Options.colors[key] == nil then return end
    Options.colors[key] = c
    Options.saveFile()
    if FRPC.ChatLog then FRPC.ChatLog.renderAll() end
end

function Options.resetColor(key)
    Options.setColor(key, Options.DEFAULT_COLORS[key])
end

Options.loadFile()

return Options
