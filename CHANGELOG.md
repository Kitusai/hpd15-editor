# Changelog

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
