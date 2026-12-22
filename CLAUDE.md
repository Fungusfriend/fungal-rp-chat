# Fungal RP Chat

## Scope
- Multiplayer roleplay chat. Server and client. Doesn't require Chat Bubble Fix or any other mod, and doesn't
  reach into it (`DECISIONS.md`). Every bubble goes through `Bubbles.draw`, which looks the player up by username
  each time, so vanilla's stale-player bug can't lose them. Vanilla say/shout bubbles are cancelled
  (`setOverHeadSpeech(false)`) and redrawn; Chat Bubble Fix skips cancelled bubbles, so both can run.
- `BubbleText.lua` is a copy of Chat Bubble Fix's `Text.lua` (the bubble markup port). A fix to one goes in both.
- RP channels go through the mod's relay (`Net.lua` client, `Server.lua` server), never vanilla chat. Vanilla channels
  (faction, safehouse, /all, /pm, admin) stay on vanilla chat.

## Layout
- `shared/FungalRPChat/Core.lua`: stream table (`FRPC.STREAMS`), ranges, sandbox lookup. Add a channel there first.
- `shared/FungalRPChat/Text.lua`, `Rules.lua`: no game calls, so the offline tests cover them. Keep game calls out.
- `client/FungalRPChat/ChatHooks.lua`: every ISChat hook. `ChatLog.lua`: per-tab entry list and rendering.
- UI windows in `client/FungalRPChat/UI/`.

## Rules
- Kahlua strings are Java strings: non-ASCII characters are written literally (see `Text.QUOTE_CHARS`), never as
  byte escapes. `"\160"` is one NBSP char.
- ISRichTextPanel trims run edges: use `Text.padRun` for coloured runs, `Text.escapeRich` for user text.
- Server trusts nothing from clients: stream ids, lengths, colours, and names are validated in `Server.lua`.
- Translation keys: `IGUI_FRPC_*` (IG_UI.json), `UI_FRPC_*` (UI.json), `ContextMenu_FRPC_*`, `Sandbox_FungalRPChat_*`.
- License: GPL-3.0-or-later, except `BubbleText.lua`, `Callout.lua`, and `VanillaChat.lua` (ported game code, The Indie Stone's; see
  README License). New code ported from the game (Java or vanilla Lua) goes in one of those or another file headed the
  same way, never in a GPL file. A replaced vanilla function keeps its vanilla steps in `VanillaChat.lua`.
- An ISChat hook calls the function it replaces (saved when the file loads), unless vanilla's behaviour is the thing it
  changes. Replacing drops other mods' wrappers that loaded earlier (`DECISIONS.md`).
- Java names used from Lua were checked against the build 26486631 bytecode dump. Re-check after a game update,
  especially `IsoGameCharacter.Callout` (ported in `Callout.lua`), `ChatUtility.parseStringForChatBubble`, and
  `RangeBasedChat.selectFont` (ported in `BubbleText.lua`) and `SayChat` / `ShoutChat.getDefaultSettings`
  (`Bubbles.FORMATS`).

## Testing
- `tests/run-tests.ps1` runs the offline tests (every `tests/test_*.lua`, LuaJIT with stubs). Game-free code in
  `Text.lua` and `Rules.lua` runs as is; code that calls the game, like `ChatHooks.lua`, is tested with stubs
  (`test_chat_hooks.lua`).
- `tests/fixtures/FRPCTestWrapper`: a test-only chat mod with a bug on purpose (TESTING case 30). The offline tests
  load it too. Never upload it or move it into `Contents/`.
- In-game checks are in `TESTING.md`; they need a dedicated server and two clients (`pz-tools\docs\MP-TWO-CLIENTS.md`).
