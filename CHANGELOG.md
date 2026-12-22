# Changelog

## 1.2 — 2026-12-22

- MIDI screen: note and octave sent by each pad, ribbon, D Beam, pedal and trigger, to play virtual instruments.
- Assign a scale to the whole set: 28 modes and scales, any key, from the chosen octave; undo.
- Velocity curve for the whole set, with the velocity of the last hit; one color per pad row, beams, pedal and triggers.
- Pads light up faster when played (hits no longer redraw the whole window).
- Roll speed, including tempo-relative values; ribbon and D Beam position as MIDI controllers (CC 81-83).
- Note assignments saved separately (`.hpdnotes`) and usable with any set.
- Octave numbering: note 60 shown as C4 or C3.
- The D Beam's second note (three semitones lower) is now recognized.
- The drawing no longer gets clipped in tall windows.
- Optional Reaper effect `Reaper/HPD15-Roll-Snap.jsfx`: starts rolls on the grid.
- Diagnostics: `swift run HPD15Diag midi` (velocity curve over MIDI, ribbon and D Beam controllers).

## 1.1 — 2026-12-19

- Pad panel: velocity curve (Linear, Exp, Log, Spline, Loud, Fix1-16) and trigger mode (Shot / Gate / Trig).
- Received hits: velocity of the last 16 hits per pad, as sent by the HPD-15; audition at soft / medium / hard velocity.
- Audition volume setting (velocity of the notes sent by the Mac).
- Copy, paste and swap the sound and settings between zones (each zone keeps its MIDI note).
- Drag a sound from the list onto the drawing.
- Favorite sounds; tag filter in the library.
- Random composition: all pads, one row or the selected zone; sound families; padlocks; Again; undo.
- “Save as…” now suggests the name shown on the Set screen.
- Closing the window quits the app.
- Zones sharing a MIDI note (e.g. D Beam and C3) are flagged, with a one-click free note.

## 1.0 — 2026-11-15

First public release of the Swift editor, replacing the Electron prototype `hpd15-studio`.

- Set screen with the HPD-15 surface, pad selection by click or by playing, 601 instruments, live per-pad editing.
- Loading of the 160 factory presets and 80 user patches.
- Set effects screen (reverb, multi-effect, routing).
- Library of `.hpdset` files: Save / Save as, send to the HPD-15 with read-back check, duplicate, Trash.
- Detection of patch changes made on the instrument.
- English and French interface.
- Universal app (Intel + Apple Silicon) built without a full Xcode install, custom icon.
- Console diagnostics tool and hardware-free self-tests.
