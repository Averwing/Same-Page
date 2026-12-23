# Same Page - Changelog

## v1.0.8

**Release name:** Same Page v1.0.8

### New

- Treasure map look. The window is now a weathered old map that your whole party writes on. Your own note is a scrap of the map, pinned down with a dagger, and each player is a stop on the trail to the X.
- A ribbon shows where you stand: "All agreed" or "Talk first".
- Minimap button. Left-click opens or closes the window, right-click turns opening by itself on or off, and you can drag it around the minimap. Type /samepage minimap to hide it.
- Opens at the portal. The window opens by itself the first time your party enters a dungeon, with the dungeon name filled in. It stays closed when you die and run back in.
- Share dungeon quests. A new button offers your party the quests you have for that dungeon, and skips the ones everyone already has. You can also type /samepage quests.
- Works inside the dungeon. You can send and receive answers, ask in chat and share the result after you've gone in.
- More natural chat replies. Players without the addon can answer with things like "I have an hour, quick run" or "about 45 min, whatever".

### Changed

- The send button now says "Add to the page", or "Update my line" once you've answered. If something is missing, it tells you what to pick first.

### Fixed

- The "Waiting for" text no longer runs into the player names in a full party.

### Good to know

- The game only lets an addon share one quest per click, so press the button once for each quest. It shows how many are left.
- The game blocks addon chat during boss fights. Your answers go out afterwards, and the chat buttons tell you to press them again.
- Everyone in the party should update, because older versions can't send or receive answers inside the dungeon.

### Please note

- This version adds new picture files and fonts. Close WoW completely and start it again after updating. A /reload is not enough.

## v1.0.1

**Release name:** Same Page v1.0.1

### Fixed

- Time reminder. The clock no longer restarts when someone joins the party or goes through a loading screen, so the 10 minute warning comes on time.
- Chat replies. "1h 30m", "1h30" and "1.5h" are now read correctly, and "not new" or "no new" no longer marks someone as a first-timer.
- Joining close together. When players join within a few seconds of each other, each one now gets the check that's already under way.
- First-time tick. "It's my first time here" now clears for each new check, so it can't carry over to a dungeon you already know.

### Good to know

- Works with v1.0.0, but everyone in the party should update to get all the fixes.

## v1.0.0

**Release name:** Same Page v1.0.0

### New

- Group check before a dungeon. Each player picks how long they have, full clear or quick run, whether it's their first time, and up to five quests they need. When one person starts, the window opens for everyone in the party who has the addon.
- Clash warnings. Everyone sees where the group disagrees on time or pace before going in, such as one player wanting a full clear and another wanting a quick run.
- Quest list for the group. See which quests are needed and who needs them. Dungeon quests from your log are listed first.
- First-timer note. The group can see who is new to the dungeon and may need bosses explained.
- Ask in chat. Players without the addon can answer in party chat with a reply like "45 full" or "60 quick new".
- Share result. Post the group's result in party chat so everyone can read it.
- Time reminder. Inside the dungeon, you get a private warning when someone has about 10 minutes left.
- Demo mode. Type /samepage demo while not in a group to try it with a made-up party. Nothing is sent.
- Pop-up setting. Type /samepage popup to stop the window opening by itself.

### Good to know

- Do the check before anyone enters the dungeon. The addon sends nothing once you're inside.
- Works in parties of up to five, not raids.
- Trial and veteran accounts can't send addon messages, so those players need to answer in party chat.
