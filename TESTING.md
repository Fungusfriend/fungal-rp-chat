# Testing Fungal RP Chat

Almost everything needs two players, so in-game testing needs a dedicated server and two clients. One person can run
all three on one PC ([`MP-TWO-CLIENTS.md`](https://github.com/Fungusfriend/pz-tools/blob/main/docs/MP-TWO-CLIENTS.md) in
[pz-tools](https://github.com/Fungusfriend/pz-tools)).

## Offline tests

```powershell
.\tests\run-tests.ps1
```

They cover command parsing, grammar fixes, text runs and escaping, colours, hearing rules (range, floors, deaf, hard
of hearing, placeholders), typing indicator kinds, the action bonus and shout-line splitting, and the chat window
hooks (`test_chat_hooks.lua`: which input goes to the relay and which to the replaced function, wrap order, errors in
wrapped functions, tab blinks), with the game API stubbed out. They don't prove the game calls behave as expected:
the chat window's look, bubbles, UI, and networking need the in-game cases.

## Setup

- Deploy with pz-tools' [`Deploy-PzMods.ps1`](https://github.com/Fungusfriend/pz-tools/blob/main/scripts/Deploy-PzMods.ps1):
  `Deploy-PzMods.ps1 fungal-rp-chat -NoSteam`, then restart whatever was running. Case 26 also needs
  `Deploy-PzMods.ps1 chat-bubble-fix -NoSteam`.
- Server `servertest.ini`: `Mods=FungalRPChat` (case 26: `Mods=ChatBubbleFix;FungalRPChat`).
- A (`admin`) and B (`tester2`, not admin, no `-debug`). Put both characters next to each other unless a case says
  otherwise. Sandbox defaults unless stated (restart the server after changing sandbox options).
- Watch both clients' `console.txt` for `FungalRPChat`, `ERROR`, and `tried to call nil`.

## In-game cases

| # | Case | Last run |
|---|---|---|
| 1 | **Say.** A types `hello there. how are you`. Both see `Name: "Hello there. How are you"` in the main tab and a bubble in A's name colour. | |
| 2 | **Shortcuts.** A sends `/s`, `/l`, `/w`, `/y`, `/m`, `/lm`, `/wm`, `/ym`, `/lo` messages. Each shows with the right verb (quietly, whispers, yells...) and `/lo` lands in the OOC tab as `(( Name: text ))`. | |
| 3 | **Ranges.** B stands 10 tiles away. `/s` arrives, `/l` doesn't (B sees `[Quiet Conversation]`), `/w` doesn't (`[Whispering]`). At 30 tiles `/s` gives `[Distant Conversation]`. At 50 tiles nothing. One floor up: say carries 3 tiles less. | |
| 4 | **Yell.** `/y` at 50 tiles arrives; nearby zombies react. | |
| 5 | **Actions.** `/me waves. "Over here!"`: `* Name waves. "Over here!"`, the quote in the dialogue colour, bubble `*waves. "Over here!"*`. | |
| 6 | **/name.** B: `/name Dr. Smith`. Notice in chat; A sees B's messages as Dr. Smith. `/name` alone resets. B dies and makes a new character: back to the character name. Sandbox AllowCustomNames off: refused with a notice. | |
| 7 | **Colours.** B: gear > RP Chat settings. Pick a palette name colour: A sees B's name and bubbles in it. Custom (wheel) + Accept: same. Text colours change only B's view, and survive a restart. | |
| 8 | **Drafts.** B types half a message, clicks the world, right-clicks, switches tabs, clicks back in the chat: the text is still there. Enter sends it; the next focus is empty. | |
| 9 | **History key.** B presses Up alone: nothing. Holds Left Alt + Up: last sent message. Alt + Down past the newest: the message being typed comes back. | |
| 10 | **Tab cycles.** In the main tab, `/s hi` + Tab → `/low hi` → ... keeps `hi`. `/pm te` + Tab completes the username. | |
| 11 | **Focus Mode.** A at 10 tiles says something: B sees it. B clicks the crosshair: earlier and new messages from A are hidden, A's bubble becomes a placeholder; A's `/y` still shows. Off: A's hidden messages come back. Focus style Dim: shown small and dark instead. | |
| 12 | **Focal speaker.** Three players or an admin + two: B right-clicks A > Listen to A. Only A's messages show; gear menu has Stop listening. | |
| 13 | **Notifications.** B turns on the speaker button. A's `/y`, `/s`, `/l`, `/w` play Hey / cough / hey / psst in A's voice, from A's direction. Nothing for B's own messages. | |
| 14 | **Typing.** A types `hi` in /say: B sees animated dots over A. A at 5 tiles types `/w hi`: B sees small grey dots. A types `/a hi` in the admin tab: B sees violet `[...]`. A sends or clicks away: dots go. | |
| 15 | **Custom shouts.** B sets Shout lines `Over here!; Anyone?` and presses the Shout key: one of them, in B's name colour, zombies react. Sneaking with Sneak shout lines empty: vanilla's sneak shout. | |
| 16 | **Hover.** B hovers A's message in the chat: A gets the item-highlight outline and the message a faint band. | |
| 17 | **Action bonus.** B (bored) sends a 30-character `/me`: boredom and unhappiness drop by 5. A second one within 120 s: no change. | |
| 18 | **Faction local copy.** A in a faction, B not. A: `/f hello`. A's faction members get it in faction chat; B, 5 tiles away, gets `Name (to their faction): "Hello"`. At 10 tiles B gets nothing. | |
| 19 | **/pm and /all.** `/pm tester2 hi` reaches B only. `/all hi` shows in the OOC tab (option on) or main tab (off). | |
| 20 | **Mute.** B mutes A (vanilla right-click in chat). A's RP messages and bubbles stop for B. | |
| 21 | **Invisible.** A `/invisible`: B gets no placeholders or typing indicators from A, but still gets A's messages in range. | |
| 22 | **Guide.** `?` button and `/rphelp`: both pages render, ranges match the sandbox. | |
| 23 | **Server log.** `Zomboid\Logs\*FungalRPChat.txt` on the server has one line per RP message. | |
| 24 | **No errors.** Search both clients' and the server's `console.txt` for `FungalRPChat`, `ERROR`, and `tried to call nil`. | |
| 25 | **Bubbles after a timeout, without Chat Bubble Fix.** `Mods=FungalRPChat`. A says something next to B. Time A out on B's client: freeze B for 7 s with pz-tools' `.\scripts\Suspend-PzClient.ps1 B` (A flickers on B when it resumes). A sends `/s hi`, then presses the Shout key. B sees both bubbles over A, in A's name colour. Markup: A says `*red*hot *axe* *waves*`: red text, an axe icon, `*waves*` as text. | |
| 26 | **With Chat Bubble Fix.** `Mods=ChatBubbleFix;FungalRPChat`, server restarted, both clients rejoined. Same steps as 25. B sees one bubble per message, in A's name colour, and B's `console.txt` has no `[ChatBubbleFix] redrawing` line. | |
| 27 | **Server commands.** Admin A: `/invisible` toggles invisibility, `/help` lists the server commands, and Alt + Up brings `/help` back. `/foo`: the server's unknown-command reply. `/s hi` from the same entry still goes out as RP say. | |
| 28 | **Clear and prefixes.** B: gear > Clear in the main tab: the tab empties, and new RP and `/all` messages show up in it. Gear > timestamp and tag toggles: `/all` lines gain and lose them; earlier RP lines are all still there, and lines Focus Mode hides stay hidden. | |
| 29 | **Vanilla messages and tabs.** Options > Mods: "/all in the OOC tab" on. B in the OOC tab, A sends `/all hi`: it shows in OOC, and the main tab doesn't blink. B in the main tab: the OOC tab blinks. B scrolls the main tab up, A sends `/pm tester2 hi` twice: B's view stays put; at the bottom it follows. B mutes A, A sends `/all hi`: B sees nothing in either tab. B's `console.txt` has no `[FungalRPChat] addLineInChat:` or `onCommandEntered:` lines. | |
| 30 | **Another mod's error.** Uses `tests/fixtures/FRPCTestWrapper`, a test-only chat mod that fails on `frpcboom` (never upload it). With the server and clients stopped, from the repo root: `..\pz-tools\scripts\Deploy-PzMods.ps1 FRPCTestWrapper -NoSteam -SkipModsLine -ReposRoot (Resolve-Path .\tests\fixtures).Path`, and `Mods=FRPCTestWrapper;FungalRPChat` (wrapper first: the game loads mods' Lua in `Mods=` order). A sends `/all frpcboom`: both clients still show it, and both `console.txt` files have `[FungalRPChat] addLineInChat: error in the function Fungal RP Chat wraps (vanilla's or another mod's): ...`. B types `/frpcboom` + Enter: nothing is sent, `/frpcboom` stays in the entry, and B's `console.txt` has the same line for `onCommandEntered`. B clears the entry, types half a message, clicks the world and back in the chat: the half message is still there. A plain Lua error naming `FRPCTestWrapper.lua` instead means the wrapper loaded second: check `Mods=`. In Results, note whether the logged error names a file and line, and whether a stack trace follows it. Afterwards: the same deploy command with `-Remove`, and `Mods=FungalRPChat`. | |

## Results

| Build | Date | Pass / fail | Notes |
|---|---|---|---|
| | | | Not run in game yet. |
