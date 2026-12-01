# Making Wandsong feel part of the game (plan, Nov 30, 2026)

Matt's goal (Nov 30): Wandsong should feel like a native part of Hogwarts Legacy, not a layer
bolted on top. His model is an access mod for another game that works through its game's own
Controls screen, sound and names, gives every action a keyboard route with one consistent way
of moving and reading, and never breaks the game. That game has an official mod API; this one
doesn't (UE4SS injection), so every touchpoint below is built by hand under the hard-won rules
in CLAUDE.md.

Status: the goal is Matt's (he asked for this work twice on Nov 30). The order and the items
below are proposals he hasn't confirmed yet. The prerequisite is done: the startup heap
corruption is fixed (ce2ac71, CLAUDE.md's first hard-won rule).

## Principles (Matt's, Nov 30)

- The game's sound engine for cues: placed in the world, under the game's volume sliders,
  paused when the game pauses.
- The game's Controls list for the mod's keys, the game's Options for its settings.
- The game's own words and names. The mod doesn't announce itself.
- The game's own way of moving the player: no instant snaps.
- Step outside the game only where it can't do the job, and say why in the code.

Wandsong's standing rules still hold: a zero-key world, every instruction in the player's real
keys, puzzles as equivalent audio puzzles.

## Where Wandsong stands

Already native:
- Menus speak through the game's own Menu Reader (the ReadMenu hook, the game's voice at volume
  0) as the player moves with the game's keys.
- The objective beacon and autowalk follow the game's own route (PathTS, GuidePathPoints);
  lock-on uses the game's own target; the game's accessibility settings and its deaf-player cue
  events are used.

Bolted on (each one a candidate):
1. Sound: synthesized tones from the mod's own XAudio2 engine (audio_bridge), outside the
   game's mix: not under its volume sliders, no reverb or occlusion.
2. Keys: about 30 mod actions, several for things the game already has a key for (Page Down's
   scanner beside the game's Revelio, F11's places beside the game's map, the up arrow's quest
   task beside the journal). The mod's keys live in its own Controls screen (Ctrl+'), not the
   game's.
3. Settings: text files in the mod folder (game_settings.txt, lifetime_enabled.txt,
   ai_walk_enabled.txt, keys.ini), not the game's Options.
4. Announcing itself: "Wandsong ready. Semicolon for help." at every start, "works in the world,
   not in menus", one-time tips, and the F6 guide as a separate help menu.
5. Movement: Shift+End teleports (an instant snap, there for being stuck).
6. Screens the game's Menu Reader doesn't cover are read with the mod's review keys (brackets,
   backslash).

## Leads, and what's proven about each

- Game sounds: AkGameplayStatics has PostEventAtLocation, PostEventAtLocationByName and
  PostEvent (sdk/CXXHeaderDump/AkAudio.hpp, the local class dump). Only the header is known:
  never called yet. They're static functions on a class default object, like the LineTraceSingle
  the mod already calls on the Kismet one. The object dump held 741 AkAudioEvent objects when it
  was taken; which are menu, Revelio, collectible or chest sounds is unknown (a probe should list
  them). Cues the game has no sound for (walls, ledges) stay in audio_bridge, but should follow
  the game's volume settings (PhoenixGameSettings, read the way gamesettings.lua reads its
  accessibility values). They already stop outside gameplay, pause included (world.lua's gate
  calls audio.stop_all).
- Revelio as the scan: BP_RevelioSpell_C is in the object dump (the name only; which events
  fire is untested). Idea: casting Revelio with the game's own key sounds what it reveals around
  the player, nearest first, and the scanner then browses that set.
- The game's map: places.lua already reads MapSubSystem's per-category UBeaconInfo lists (F11).
  Idea: that list opens when the game's own map does.
- Options and Controls: the game's Accessibility Options (UI_BP_SettingsDetails_C) and Controls
  screens are widget lists. Adding the mod's rows means creating or reusing widgets: untested,
  and risky under the menu rules in CLAUDE.md.
- Words: feedback.translate already reads the game's own strings.

## Testing constraints

- RegisterCustomEvent and the other functions in host.LEAKY only while main.lua loads (first
  hard-won rule). New hooks for this work go in at load time like the rest.
- World features (Revelio, the map, sounds in the world) need a character in the world. The
  front end needs none: the title, the first-run Accessibility Options screen and the settings
  screens are enough for menu sounds through Wwise, the settings and Controls rows, and the
  startup announcement.
- Probes run without keys: `tools/dev.ps1 -File <probe.lua>` (rules in CLAUDE.md).

## Proposed first steps (not confirmed)

1. A probe at the front end that lists the loaded AkAudioEvent objects and plays one menu sound
   through AkGameplayStatics, to hear whether it plays and follows the game's volume.
2. Then cues through Wwise wherever the game has a fitting sound, and audio_bridge following the
   game's volume and pause for the rest.
3. The mod's settings in the game's Accessibility Options, its keys in the game's Controls.
4. No startup announcement (a short game-style cue or nothing); where the F6 guide belongs is
   Matt's call.
5. With a character in the world: Revelio as the scan, the map key, the journal.

Full coverage (flying, puzzles, beasts, stealth, deeper combat, dialogue choices, later
cutscenes) is the long tail in docs/ROADMAP.md.
