# Fungal RP Chat

## Scope
- Multiplayer roleplay chat. Server and client. Requires `ChatBubbleFix` and draws every bubble through
  `ChatBubbleFix.Bubbles.show`; bubble fixes belong in that repo, RP features here. If vanilla fixes the stale
  bubbles, Chat Bubble Fix is retired, and this mod drops the dependency first (`DECISIONS.md`).
- RP channels go through the mod's relay (`Net.lua` client, `Server.lua` server), never vanilla chat. Vanilla channels
  (faction, safehouse, /all, /pm, admin) stay on vanilla chat.

## Layout
- `shared/FungalRPChat/Core.lua`: stream table (`FRPC.STREAMS`), ranges, sandbox lookup. Add a channel there first.
- `shared/FungalRPChat/Text.lua`, `Rules.lua`: no game calls, so the offline tests cover them. Keep game calls out.
- `client/FungalRPChat/ChatHooks.lua`: every ISChat replacement. `ChatLog.lua`: per-tab entry list and rendering.
- UI windows in `client/FungalRPChat/UI/`.

## Rules
- Kahlua strings are Java strings: non-ASCII characters are written literally (see `Text.QUOTE_CHARS`), never as
  byte escapes. `"\160"` is one NBSP char.
- ISRichTextPanel trims run edges: use `Text.padRun` for coloured runs, `Text.escapeRich` for user text.
- Server trusts nothing from clients: stream ids, lengths, colours and names are validated in `Server.lua`.
- Translation keys: `IGUI_FRPC_*` (IG_UI.json), `UI_FRPC_*` (UI.json), `ContextMenu_FRPC_*`, `Sandbox_FungalRPChat_*`.
- License: GPL-3.0-or-later, except `Callout.lua` and `VanillaChat.lua` (ported game code, The Indie Stone's; see
  README License). New code ported from the game (Java or vanilla Lua) goes in one of those or another file headed the
  same way, never in a GPL file. A replaced vanilla function keeps its vanilla steps in `VanillaChat.lua`.
- Java names used from Lua were checked against the build 26486631 bytecode dump. Re-check after a game update,
  especially `IsoGameCharacter.Callout` (ported in `Callout.lua`).

## Testing
- `tests/run-tests.ps1` runs the offline tests (LuaJIT with stubs).
- In-game checks are in `TESTING.md`; they need a dedicated server and two clients (`pz-tools\docs\MP-TWO-CLIENTS.md`).
