# Fungal RP Chat

> [!IMPORTANT]
> **On hold.** Development has stopped in favor of
> [TICS: Total Immersive Chat System](https://github.com/Phibonacci/Total-Immersive-Chat-System), which does almost
> everything this mod does, and more. For roleplay chat in Project Zomboid, use TICS. 

> [!CAUTION]
> This mod has not been fully tested yet. Expect bugs.

Project Zomboid (Build 42) roleplay chat for multiplayer. Server and client: everyone on the server needs it.

## Features

| Feature | How |
|---|---|
| RP channels | `/say` `/s`, `/low` `/l`, `/whisper` `/w`, `/yell` `/y` `/shout`; actions `/me` `/m`, `/lme` `/lm`, `/wme` `/wm`, `/yme` `/ym`; `/looc` `/lo`. Ranges are sandbox options (defaults 20 / 8 / 2 / 60 / 20 tiles). Each floor between speaker and listener adds 3 tiles. |
| Private messages | `/pm <user> <text>` (vanilla's `/w` is now the RP whisper). |
| Out-of-range indicators | A player in sight (45 tiles) but out of range gets a grey bubble: `[Distant Conversation]` (say), `[Quiet Conversation]` (low), `[Whispering]` (whisper). |
| Name customization | `/name <name>` per character; `/name` alone resets to the character's name. Server can turn it off. |
| Colours | Gear menu > RP Chat settings: name colour (stored on the server, everyone sees it), and your own dialogue, action, quiet and OOC text colours. 16-colour palette or the colour wheel. |
| Colour consistency | Bubbles (RP and vanilla say/shout) are drawn in the speaker's name colour. |
| Drafts | Clicking away, right-clicking or switching tabs keeps the unsent message. Up/Down only browse history while the history key is held (default Left Alt; Options > Mods). |
| Grammar | Speech gets double quotes, a capital first letter and capitals after `. ` `! ` `? `. Actions get sentence capitals. Toggle in Options > Mods. |
| OOC tab | `/looc` (and optionally `/all`) go to an OOC tab. |
| Focus Mode | Title-bar crosshair button or `/focus`: other players' RP messages beyond the Focus range (default 6) are hidden, or shown smaller and darker (Focus style Dim). Shouts always pass. Turning it off brings hidden messages back. Bubbles of filtered speakers become placeholders. |
| Always dim | Optional: messages beyond a range (default 12) always in small dark text, Discord `-#` style. |
| Focal Speaker | Right-click a player > Listen to: only their messages (and shouts) show. |
| Audible notifications | Speaker button: a cue in the sender's voice, from where they stand. Yell: "Hey!"; say/me: muffled cough; low/faction/safehouse: quiet "hey"; whisper/PM: "psst". Local only. |
| Typing indicators | Animated dots over typists. Small grey dots: typing in a channel you're out of range of. Violet `[...]`: a channel you can't read (admin, other faction). |
| Custom shouts | Options > Mods > Shout lines / Sneak shout lines (`;`-separated). The Shout key picks one at random. |
| Hover | Hovering a chat message outlines its sender in the world. |
| Action bonus | `/me`-family actions of 25+ characters ease boredom, unhappiness and stress (Mood, default 5%) and hunger, thirst and fatigue (Needs, default 1%), at most every 120 s. Separate sandbox toggles. |
| Faction/safehouse local copy | `/f` and `/sh` also go to non-members nearby at `/low` range. |
| Guide | `?` button, gear menu or `/rphelp`: command cheat sheet (with the server's ranges) and feature list. |

## How it works

- RP channels don't use vanilla chat. The client sends `sendClientCommand(player, "FungalRPChat", "msg", ...)`; the
  server (`server/FungalRPChat/Server.lua`) checks range, deafness and invisibility per player and sends each one the
  message, a placeholder or nothing. Faction, safehouse, `/all`, `/pm` and admin chat still use vanilla chat.
- The chat window keeps its own entry list per tab (`ChatLog.lua`) and rebuilds the text from the entries that pass
  the filters. That's what lets Focus Mode hide and restore messages, and the hover find the message under the mouse.
- Names and name colours live in global ModData `FungalRPChat` on the server, per username, tied to the character
  (forename|surname and hours survived). A new character gets their own name back.
- Messages are logged server-side with `writeLog("FungalRPChat", ...)` (`Zomboid\Logs\*FungalRPChat.txt`).

### Vanilla code replaced or wrapped

- `ISChat`, replaced: `onCommandEntered` (slash commands that are neither chat nor the mod's own still go to the
  function it replaced) and `onSwitchStream`. Wrapped, calling the function they replace (vanilla's, or another mod's
  wrapper): `focus`, `unfocus`, `onPressUp` and `onPressDown` (only while the history key is held), `addLineInChat`,
  `updateChatPrefixSettings`, `onContextClear`, `createTab`, `onTabAdded`, `onActivateView`, `initChat`,
  `createChildren`, `makeFade`, `onGearButtonClick`. Other chat mods that replace these will conflict. The steps of
  the replaced ones that must match vanilla are in `VanillaChat.lua` (see License).
- `IsoGameCharacter.Callout` (via `__classmetatables`), for custom shouts. `Callout.lua` ports vanilla's Callout
  with the line swapped (see License).
- Vanilla say/shout bubbles are cancelled in `OnAddMessage` (`setOverHeadSpeech(false)`) and redrawn in the name
  colour. Every bubble is drawn on the player object the client has now (looked up by username), so vanilla's stale
  bubbles after a remote player times out don't affect them. The mod doesn't need
  [Chat Bubble Fix](https://github.com/Fungusfriend/chat-bubble-fix), and works alongside it: its repair skips the
  bubbles this mod cancels.

## Options

Sandbox (page Fungal RP Chat, server): ranges (Say, Low, Whisper, Yell, Local OOC, Visible), placeholder bubbles,
typing indicators, faction/safehouse local copies, yell zombie radius (30), custom names and max name length (32),
custom shouts, mood/needs bonus toggles and amounts (5 / 1 %), bonus cooldown (120 s) and minimum length (25).

Options > Mods (each player): history key, audible notifications, grammar fixes, Focus range and style, always dim
and its range, typing indicators, `/all` in the OOC tab, shout lines, sneak shout lines.
Text colours: `Zomboid\Lua\FungalRPChat.ini`.

## Limitations

- **No sound muffling in Focus Mode.** Lua can only set the volume of a sound it started itself (character emitters
  expose per-sound volume only), so other players' footsteps, gunshots etc. can't be turned down by distance.
- **No radio.** RP messages don't go through vanilla chat, so radios and walkie-talkies don't pick up `/say` etc.
  Vanilla say (e.g. from other mods) still works with radios.
- **No profanity filter** on RP channels: vanilla's filter is Java-only and not reachable from Lua.
- **Multiplayer only.** Single player has no chat window. Custom shouts only apply in multiplayer: in single player
  only vanilla's Callout can set the flag animals react to.
- Yell placeholders only show if Visible range is above Yell range (defaults 45 < 60, so never by default).
- Vanilla's chat history log (`chat.txt`) doesn't get RP messages; the mod's own log does.

## Development

- Offline tests: `.\tests\run-tests.ps1` (LuaJIT, stubbed game API): parsing, grammar, colours, hearing rules, bonus,
  chat window hooks.
- In-game cases: `TESTING.md`.
- Icons: `.\tools\Make-Icons.ps1` regenerates `media\ui\FungalRPChat\Icon_*.png`.
- Deploy to the dev profiles with [pz-tools](https://github.com/Fungusfriend/pz-tools)' `Deploy-PzMods.ps1`:
  `Deploy-PzMods.ps1 fungal-rp-chat`.

## Contributing

Bug reports, fixes and translations are welcome: see the shared
[contributing guide](https://github.com/Fungusfriend/pz-tools/blob/main/CONTRIBUTING.md) in pz-tools.

## License

Copyright (C) 2026 Fungusfriend. Licensed under the GNU General Public License v3.0 or later (GPL-3.0-or-later):
see [LICENSE](LICENSE). A copy ships with the mod in `Contents/mods/FungalRPChat/LICENSE`.

### Exception: code ported from the game

Three files port code from Project Zomboid, which belongs to The Indie Stone:

- `BubbleText.lua`: Java `ChatUtility.parseStringForChatBubble` and `RangeBasedChat.selectFont` (the same port as
  Chat Bubble Fix's `Text.lua`).
- `Callout.lua`: Java `IsoGameCharacter.Callout`.
- `VanillaChat.lua`: steps of vanilla Lua `ISChat` functions that the mod replaces (`onCommandEntered`,
  `onSwitchStream`, `addLineInChat`).

These files are not licensed under the GPL; their headers say so.

Additional permission under GNU GPL version 3 section 7: If you modify this mod, or any covered work, by combining it
with `BubbleText.lua`, `Callout.lua` or `VanillaChat.lua` (or a modified version of them), containing parts covered by the terms of
Project Zomboid's licence, the licensors of this mod grant you additional permission to convey the resulting work.