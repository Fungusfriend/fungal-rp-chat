# Decisions

Why Fungal RP Chat is the way it is: the reason, what was rejected, and who decided. What the mod does is in the
README. Decisions that apply to every Fungusfriend mod (licensing, layout, testing) are in
[pz-tools `DECISIONS.md`](https://github.com/Fungusfriend/pz-tools/blob/main/DECISIONS.md).

One entry per decision. Add new entries at the end. When a decision changes, add a new entry and mark the old one
superseded rather than editing it. "By" is "Fungusfriend" for Fungusfriend's own instructions, "Claude, accepted by
Fungusfriend" when Claude Code proposed it and Fungusfriend agreed, and "Claude, not explicitly approved" when Claude
decided and Fungusfriend hasn't confirmed. Entries up to 2026-12-08 were backfilled from a review of the work
sessions.

A superseded entry gets a strikethrough on its heading and, as its first line, a **Status:** line saying when and by
what it was superseded, with a link. Don't otherwise change the heading: GitHub builds the anchor from the heading
text, so an emoji or added word would break links to the entry.

```markdown
### ~~Old decision~~

- **Status:** ❌ Superseded 2026-12-08 by [New decision](#new-decision).
- **Date:** ...
```

---

### Feature set from the spec

- **Date:** 2026-12-08
- **Decision:** The mod implements every feature in Fungusfriend's spec, including Focus Mode, Focal Speaker, typing
  indicators, custom shouts and hover highlighting.
- **Reason:** Specs are pulled from a combination of gameplay experience, features from other mods, and various other
  forms of inspiration. They form the basis for a full-featured RP chat mod.
- **Rejected:** None recorded.
- **By:** Fungusfriend

### `/w` whispers, `/pm` sends private messages

- **Date:** 2026-12-08
- **Decision:** `/w` is the roleplay whisper. Private messages move to `/pm`.
- **Reason:** `/w` is standard across many RP mods, so it's what most people are used to. People rarely use `/pm` in
  roleplay.
- **Rejected:** Keeping `/w` for private messages, as in vanilla.
- **By:** Fungusfriend, answering Claude's question

### Moodle bonus covers mood and needs

- **Date:** 2026-12-08
- **Decision:** The moodle bonus covers both mood and needs moodles, each with its own toggle.
- **Reason:** Server owners may want to control how realistic the moodle bonus is.
- **Rejected:** None recorded.
- **By:** Fungusfriend, answering Claude's question

### Notification cue is the sender's voice

- **Date:** 2026-12-08
- **Decision:** The notification cue is the sender's voice, played from the sender's position.
- **Reason:** This makes for a realistic, immersive notification cue that also hints at where the voice came from.
- **Rejected:** The options Claude offered; Fungusfriend wrote this one.
- **By:** Fungusfriend

### Custom names belong to one character

- **Date:** 2026-12-08
- **Decision:** A custom name sticks to one character.
- **Reason:** On roleplay servers, a player won't use the same name for multiple characters.
- **Rejected:** None recorded.
- **By:** Fungusfriend, answering Claude's question

### No muffling of sound effects outside Focus range

- **Date:** 2026-12-08
- **Decision:** Muffling sound effects outside the Focus range is not implemented, and the README says so. The spec
  marked it optional.
- **Reason:** Not viable.
- **Rejected:** Implementing it.
- **By:** Claude, not explicitly approved

### No profanity filter

- **Date:** 2026-12-08
- **Decision:** The profanity filter isn't applied.
- **Reason:** Not needed or wanted.
- **Rejected:** None recorded.
- **By:** Claude, not explicitly approved

### Sandbox range defaults

- **Date:** 2026-12-08
- **Decision:** Default ranges: Say 20, Low 8, Whisper 2, Yell 60.
- **Reason:** These ranges are generally believable and well-suited for roleplay.
- **Rejected:** None recorded.
- **By:** Claude, not explicitly approved

### The server validates client input

- **Date:** 2026-12-08
- **Decision:** The server validates everything it receives from clients.
- **Reason:** Best practice for consistency and fairness.
- **Rejected:** None recorded.
- **By:** Claude, not explicitly approved

### Ported shout logic in Callout.lua

- **Date:** 2026-12-08
- **Decision:** The port of vanilla's `IsoGameCharacter.Callout` (radii, megaphone and sneak cases, shout items, voice,
  `addSound`, the `isCanShout` check and the shout emote) lives in `Callout.lua`, which is (C) The Indie Stone, not GPL,
  with a GPLv3 section 7 additional permission. `Shouts.lua` keeps only the mod's own code.
- **Reason:** It is ported game code. See "Ported game code is not GPL" in pz-tools.
- **Rejected:** Keeping the port in `Shouts.lua`, a GPL file.
- **By:** Fungusfriend

### Vanilla chat steps in VanillaChat.lua

- **Date:** 2026-12-08
- **Decision:** The vanilla steps kept by the five ISChat functions the mod replaces (`onCommandEntered`,
  `onSwitchStream`, `addLineInChat`, `updateChatPrefixSettings`, `onContextClear`) live in `VanillaChat.lua`, a
  non-GPL file with the section 7 header. `ChatHooks.lua` and `ChatLog.lua` call its helpers. Single calls that can
  only be written one way, such as `chat:unfocus()`, stay in the GPL files. Hooks that call vanilla first and then add
  to it need nothing. Any future replaced vanilla function keeps its vanilla steps in `VanillaChat.lua`.
- **Reason:** The kept steps are vanilla's code. See "Ported game code is not GPL" in pz-tools.
- **Rejected:** Keeping those steps in `ChatHooks.lua` and `ChatLog.lua`, which are GPL.
- **By:** Fungusfriend

### ~~Drop the Chat Bubble Fix dependency if vanilla fixes the bubbles~~

- **Status:** ❌ Superseded 2026-12-11 by [No dependency on Chat Bubble Fix](#no-dependency-on-chat-bubble-fix).
- **Date:** 2026-12-09
- **Decision:** If and when The Indie Stone fixes the stale say and shout bubbles, this mod is updated to stop
  requiring Chat Bubble Fix, which is then retired.
- **Reason:** Chat Bubble Fix is to be retired once vanilla fixes the bug (its `DECISIONS.md`), and this mod draws
  every bubble through it.
- **Rejected:** None recorded.
- **By:** Fungusfriend

### No dependency on Chat Bubble Fix

- **Date:** 2026-12-11
- **Decision:** The mod no longer requires Chat Bubble Fix and doesn't touch it (it used to turn its repair off with
  `ChatBubbleFix.enabled = false`). It draws its bubbles itself (`Bubbles.draw`), and `BubbleText.lua` is a copy of
  Chat Bubble Fix's bubble markup port. When both mods run, Chat Bubble Fix skips the vanilla bubbles this mod
  cancels, so neither needs to know about the other.
- **Reason:** Keep the mods independent. Chat Bubble Fix should work with other chat mods, which is harder to claim
  if this mod has to turn it off. Fungusfriend may also move Chat Bubble Fix into Reishi Balm, which is simpler with
  nothing depending on it.
- **Rejected:** Keeping the dependency. Keeping a soft off switch in this mod (`ChatBubbleFix.enabled = false` without
  the dependency), which Claude offered.
- **By:** Fungusfriend
