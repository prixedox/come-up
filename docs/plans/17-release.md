# 17. Release polish

**Goal (plan 9):** a game someone can install and start without a command line: a title menu, save slots,
a controller, audio for everything, Steam, exports, playtests.

## Tasks
- 17.1 Title menu: Continue, New game, slots, Host co-op, Join (address), Settings, Quit. The command line
  (`--host`, `--join=`, `--save=`) still skips straight into the game, for testers' scripts and the checks.
- 17.2 Save slots: three, slot 1 is the existing `user://save.json` (players' saves stay where they are),
  slots 2 and 3 beside it. Each shows its day, cash and when it was last played. Deleting a slot asks twice.
- 17.3 Controller: buttons for every action (Come Up's and the engine's), sticks for moving and looking.
  Looking with a stick needs the engine's FollowCamera to take it: an engine request.
- 17.4 Audio for everything: printer and cook loops, the rivals' and heists' cues (with 7).
- 17.5 Steam: GodotSteam lobbies replace typing an IP. Needs Martin: a Steamworks app id and the addon.
- 17.6 Exports and the playtest round (6.4) once 17.1-17.3 are in.

## Progress
- 2026-11-28: 17.1 and 17.2 first pass. The title menu (scenes/title.tscn, now the main scene): Continue (the slot
  played last), New game (the first empty slot, never over a save), each slot with its day and cash, Host co-op,
  Join with an address, Quit. Slot 1 is `user://save.json`; settings stay one file for every slot. The command line
  still goes straight into the game. `tools/title_shot.gd` screenshots the menu. Not yet: deleting a slot, a
  settings button on the title (Esc in the game has them), a backdrop.
- 17.3 first pass: `Pad` gives every action a controller button or axis (left stick, triggers, face buttons,
  shoulders, d-pad, Back, Start). Right-stick look asked of the engine.
- 17.4 first pass: `WorkSounds`, the printer's clack and the cook's bubbling as synthesised loops, heard at the
  garage and the flat while they work, for every player.
- 17.2 deleting: each slot on the title has Delete, which asks twice; the save is moved aside to
  `<slot>.deleted` (replacing an older one), so a slip can still be undone by hand.
