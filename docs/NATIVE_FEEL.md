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

- Game sounds: proven at the title screen on Nov 30 (step 1 below). The mod plays the game's own
  Wwise events with AkGameplayStatics' PostEventAtLocation, called on its class default object
  (like the LineTraceSingle the mod calls on the Kismet one) with the live player controller as
  the world. Posting in the world and 3D placement: proven the same night ("Placement result"
  below). Not yet tried: which volume slider each event follows. Cues the game has no sound for (walls, ledges) stay in
  audio_bridge, but should follow the game's volume settings (PhoenixGameSettings:
  EffectsSoundVolume, SoundMuted, MonoAudio, read the way gamesettings.lua reads its
  accessibility values). They already stop outside gameplay, pause included (world.lua's gate
  calls audio.stop_all).
- Non-Wwise sound: UAvaAudioGameplayStatics has MusicStackAddModMusicAtLocation(USoundBase*),
  a hint that the game can play Unreal's own sound assets as well. Untested; it matters only for
  cues the game has no event for.
- Revelio adds to the scan, never replaces it (Matt, Dec 3: "you should be able to scan when
  the player can. If it was limited to when you learned the spell you'd get it after everybody
  else"). The scanner is sight: a sighted player sees chests, doors and people from the first
  moment, before any spell lesson. So the scanner and the passive world sounds stay available
  from the start, and Revelio's audio version adds only what Revelio adds for a sighted player:
  hidden things revealed and things highlighted through walls, as its wave spreads. Leads in the
  game's code (Phoenix.hpp, untested): ARevelioSpellTool (BP_RevelioSpell_C) has CurrentRadius,
  CurrentInnerRadius and RevelioComponents (URevealComponent, one per revealed thing, each with
  FRevealData), separate effects for interactive, important, hidden, enemy and tagged things,
  and HiddenObjectRange; MapSubSystem has OnRevelioStart(RevelioViewMeters) and OnRevelioEnd;
  field guide hotspots have RevealedByRevelio and HintedByRevelio. A function in the header
  doesn't prove a hook sees it (gamecues found native callers bypass RegisterHook). The Revelio
  lesson comes in the Gringotts vault, after the intro's cave.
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

1. Done Nov 30 (result below): a probe at the front end that lists the loaded AkAudioEvent
   objects and plays one menu sound through AkGameplayStatics. It plays; the volume link is
   untested.
2. Then cues through Wwise wherever the game has a fitting sound, and audio_bridge following the
   game's volume and pause for the rest.
3. The mod's settings in the game's Accessibility Options, its keys in the game's Controls.
4. No startup announcement (a short game-style cue or nothing); where the F6 guide belongs is
   Matt's call.
5. With a character in the world: Revelio's own audio version (on top of the scan, see the
   leads), the map key, the journal.

Full coverage (flying, puzzles, beasts, stealth, deeper combat, dialogue choices, later
cutscenes) is the long tail in docs/ROADMAP.md.

Matt (Nov 30): reworking how the mod works is fine where that's what it takes to feel native.

## Step 1 result (Nov 30, game build 0x6adbd77d, mod dev ce2ac71)

Done at the first-run Accessibility Options screen, no save loaded, the game behind Chrome.

- tools/probe_wwise_list.lua: 388 AkAudioEvent objects loaded at the title (the Oct 5 dump,
  taken in the intro, had 712 under /Game/WWise/Events). Among them: every menu sound (UI_Menu_Hover, Select, Deny,
  Open, Close, Add, Subtract), the map, missions, loot, vendor, XP, stealth awareness (grey,
  yellow, red), the aim reticle's target sounds (Lock_On_Target, Target_Switched), the options
  sliders' samples, revelio_page_shimmer, BP_FieldGuidePage and BP_AncientMagicHotSpot, and
  the game's guide path (Navigation/GuidingMechanic_CastGuiding, SplineGlow, End). "Motion"
  events are controller rumble, not sound. The events' own data (IsInfinite, durations,
  MaxAttenuationRadius) reads empty for all of them: loops can't be told from the data, only
  from the name and by testing.
- tools/probe_wwise_play.lua: UI_Menu_Select posted seven times, every one accepted (playing
  IDs 12, 15, 18, 19, 22, 23, 24), no error, the game kept responding. The three repeats, each
  with all its lookups, stayed under the dispatcher's 40 ms slow mark; a dev request as a whole
  (compiling the probe included) took 50 to 59 ms.
- tools/game_audio_meter.ps1 (the game's audio session peak, from Windows): the game keeps
  playing sound in the background. With the title music at 1 out of 100, four posts 700 ms
  apart showed as four peaks of 15 to 21. Matt heard it.
- Not tested: the volume sliders (changing them means changing Matt's saved settings), 3D
  placement (needs the world; the meter can tell left from right with per-channel peaks).

What decides step 2 is placement: UI events are very likely 2D, so they can stand in for the
mod's play_ui sounds but not for anything played from where a thing is (people, enemies, doors,
items, the beacon). Which candidate events are placed in 3D, and how far they carry, has to be
measured in the world: post one to the listener's left, then right, and compare the meter's
channel peaks.

## Placement result (Nov 30, a new test character in the intro's cave, Story difficulty)

tools/probe_wwise_place.lua posts an event 5 m to the camera's right, then left, alternating;
game_audio_meter.ps1 -Channels reads the left and right peaks (Wandsong's own world sounds muted
with Shift+F5 first: they play in the game's process). 707 events were loaded there.

- Placed in 3D, posted anywhere: revelio_ping (right post 23 right / 7 left, left post 23-28 /
  11-13, all four alternations; at 20 m 12 / 5, half the 5 m level and still placed; at 40 m
  lost in the cave's other sound) and BP_S_Container_Open (a chest: 16-25 against 7-8, both
  sides, three alternations). The door's unlock_lock: inconclusive (its readings sat inside
  that run's floor of 9 to 13).
- 2D, the same in both ears: UI_Menu_Select, as expected.
- Accepted but not heard over the cave's sound (no clear peak): revelio_page_shimmer and
  Navigation/GuidingMechanic_End_Play. A playing ID doesn't prove a sound is audible: audition
  every candidate with the meter before using it.
- So the game's own world sounds can come from where a thing is, through the game's mixer.
- A posted event plays at the game's own volume and pitch. The mod codes meaning in both: its
  quieter background layer, and pitch (the beacon higher or lower with the path, a chest lower
  than a collectible, a creature lower than a person). That can't ride on a borrowed sound as
  is; the event's RTPCs or an AkComponent might allow it (untested). A borrowed sound keeps the
  game's meaning instead: Revelio's ping means Revelio found something.
- Measured from the camera: where the game's Wwise listener sits (camera or character) is
  unknown, and audio_bridge listens from the character. That matters once game-placed and
  mod-placed sounds play together.
- Matt has heard only a 2D sound (step 1). Placement rests on the meter, which can't tell front
  from back, or how it sounds to him.
- Not yet known: whether the game's pause holds posted sounds. Stopping: audio.stop_all doesn't reach posted game sounds, so loops and the
cutscene gate need something like UAvaAudioGameplayStatics StopPlayingID(int32&), untested, its
by-reference parameter through dispatch.call_out.

## The first swap: the scanner's pick (Dec 3)

Listening test in the world (tools/probe_audition_ping.lua, a test character following Fig up
to the ruins): the game's revelio_ping 5 m right, then left, then the mod's pick sound ("item"
at pitch 1.25) at the same spots. Matt: "The game sound was clearer than the
mod one but I heard both."

So the scanner's pick now beats with the game's Revelio ping (a picked enemy keeps its growl,
the threat cue; puzzle knights keep their bells): one sound meaning "your pick", standing out
from the background layer, whose kind sounds stay the mod's for now. The scanner has already said what it is. Farther than 20 m
it's posted 20 m away in its direction (the ping was still placed at 20 m and lost at 40 m in
the cave; the scanner reaches 40 m). gamesound.lua does the posting; where the game's ping
can't play, the mod's own sound stands in, and the log says why, once per reason. The sound
legend's entry plays the game's ping. Before deploying, tools/probe_gamesound.lua loaded the
repo's gamesound.lua into the running game and posted the ping with each world context
world.lua passes: the player controller (playing ID 4011) and the pawn (4029).

Not yet seen in the game: the swap itself (needs a restart to deploy), whether a ping every
1.5 s reads as a beat or gets tiring, whether it can be confused with casting Revelio, and how
it carries in the open air and in Hogwarts.
