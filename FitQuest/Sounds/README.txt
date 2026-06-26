CUSTOM SOUND EFFECTS
====================

Drop audio files in THIS folder to override the synthesized System sounds.
The app automatically prefers a matching file; if none exists, it falls back
to the generated tone — so you can replace them one at a time.

HOW IT WORKS
- SoundManager looks up a bundled file named exactly after the sound, trying
  these extensions in order: wav, caf, m4a, mp3, aif, aiff.
- If found, it plays your file instead of the synth. If not, it synthesizes.

FILE NAMES (must match exactly, case-sensitive):
  tap.wav         -> button taps / row taps
  complete.wav    -> completing an objective
  uncomplete.wav  -> un-completing an objective
  notify.wav      -> System notifications (welcome, quest complete, achievement)
  levelUp.wav     -> level-up fanfare
  confirm.wav     -> Accept / confirm actions
  openMenu.wav    -> opening the routine drawer
  closeMenu.wav   -> closing the drawer / editor
  tabSwitch.wav   -> switching the Quest/Status tabs

(Any of the listed extensions work, e.g. tap.m4a instead of tap.wav.)

AFTER ADDING FILES
1. Put the file(s) here: FitQuest/Sounds/
2. Regenerate the Xcode project so they get bundled:  xcodegen generate
3. Build/run. That's it — no code changes needed.

Keep clips short (UI sounds ~0.1-0.6s). Long files will play to completion and
can overlap awkwardly on rapid taps.
