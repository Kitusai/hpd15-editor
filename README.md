# HPD-15 Editor

A native macOS editor and librarian for the **Roland HandSonic HPD-15**, written in Swift / SwiftUI.

Build your own percussion sets on the Mac, keep them in a library of files, and send them back to the HPD-15 in one click. Strike a pad on the instrument or click it on screen: it gets selected and is ready to receive another sound.

The interface is available in **English and French** (automatic, or chosen in Settings).

![Set screen](docs/screenshot-set.png)

![MIDI screen](docs/screenshot-midi.png)

> This project replaces the earlier Electron prototype [`hpd15-studio`](https://github.com/Kitusai/hpd15-studio), now archived.

## Features

- **Set screen**: faithful drawing of the HPD-15 surface (pads A1–C5, ribbons, D Beam, pedal, external triggers). Select a zone by clicking it or by playing it. The 601 instruments are listed by family with search; one click assigns a sound to the selected pad and plays it. Per-pad level, tuning, pan (fixed / random / alternate), decay, sweep, color, reverb send and multi-effect routing are sent live to the HPD-15. Drag a sound onto any zone of the drawing; mark favorite sounds.
- **MIDI screen** (new in 1.2): play virtual instruments from the HPD-15. Choose the note sent by each pad, ribbon, D Beam, pedal and trigger, or assign one of 28 modes and scales to the whole set in any key. Velocity curve for the whole set, roll speed (including tempo-relative values), ribbon and D Beam position sent as MIDI controllers (CC 81–83), note assignments saved separately and usable with any set.
- **Dynamics**: per-pad velocity curve (Linear, Exp, Log, Spline, Loud, Fix1–16) and trigger mode (Shot / Gate / Trig), velocity of the last hits received from each pad, audition at soft / medium / hard velocity. Handy to even out levels before recording.
- **Copy, paste, swap** a zone's sound and settings (each zone keeps its MIDI note).
- **Random composition**: draw sounds for all pads, one row or the selected zone, from chosen families, with padlocks on the zones to keep, *Again* and undo.
- **Factory and user patches**: load any of the 160 presets or 80 user memories as the starting point of a set.
- **Set effects**: reverb (18 types) and multi-effect (85 types, on/off, depth, level, reverb send), with the list of zones routed to the multi-effect. Effects are clearly shown as set-wide settings.
- **Library**: one `.hpdset` file (JSON) per set, holding the complete patch data plus name, description and tags. Search, filter by tags, duplicate, move to Trash, **Save** (⌘S) / **Save as…** (⇧⌘S), with the option to replace an existing set. *Send to HPD-15* writes the set into the current (temporary) patch, reads it back and checks it.
- **Patch changes made on the instrument** are detected and handled (automatic read, or a question if the set on screen has unsaved changes).
- **Settings**: language, sound family colors, auditioning options and audition volume.

The editor **never writes to the HPD-15 user memories**: it only uses the temporary patch. Use [WRITE] on the instrument if you want to store a set there.

## Requirements

- macOS 12 or later, Intel or Apple Silicon.
- A MIDI interface connected to the HPD-15 MIDI IN and OUT (developed with a Roland UM-ONE).
  With a UM-ONE, set its physical switch to **TAB** (class-compliant mode on macOS), not COMP.
- HPD-15 Device ID 17 (factory setting). Recommended: SYSTEM > MIDI > Soft Thru = OFF, and SYSTEM > UTILITY > Seq Sync = Int, unless you want rolls to follow the MIDI clock of your music software (see below).
- To build: Xcode or just the Command Line Tools (`xcode-select --install`).

## Install

1. Download `HPD15-Editor-1.2-macOS.zip` from the [latest release](https://github.com/Kitusai/hpd15-editor/releases/latest) and unzip it.
2. Move **Editeur HPD15** to your Applications folder.
3. The application is not notarized by Apple, so macOS blocks it the first time:
   1. A message says that "Editeur HPD15" was not opened: click **Done** (not *Move to Trash*).
   2. Open **System Settings → Privacy & Security**, scroll down to Security and click **Open Anyway** next to the message about Editeur HPD15.
   3. Click **Open Anyway** again in the dialog that appears.
   4. Confirm with Touch ID or your administrator password.

   After that, it opens normally.

User manuals: [English](docs/HPD-15-Editor-manual-en.pdf) · [French](docs/HPD-15-Editor-manual-fr.pdf).

## Rolls in time with your music software

With a tempo-relative roll speed (1/2 to 1/48), the HPD-15 roll follows any software that sends MIDI clock:

1. On the HPD-15, set SYSTEM > UTILITY > Seq Sync = Ext.
2. Select an empty User pattern on the HPD-15: its internal sequencer starts along with your software, and there is no setting to prevent it.
3. Turn on MIDI clock output to the HPD-15 interface in your software.

The roll follows the tempo but starts when you press the pad. **Reaper users** can add the optional JSFX [`Reaper/HPD15-Roll-Snap.jsfx`](Reaper/HPD15-Roll-Snap.jsfx) before the virtual instrument: it holds each hit until the next grid step or beat (labels in French).

## Build and run

```sh
git clone https://github.com/Kitusai/hpd15-editor.git
cd hpd15-editor
swift run HPD15            # run directly
./make-app.sh              # or build "Editeur HPD15.app" (universal binary, custom icon)
```

`make-app.sh` builds arm64 and x86_64 separately and merges them with `lipo`, so a full Xcode install is not required. The app is signed ad hoc, not notarized: on another Mac, the first launch follows the steps in *Install* above. When copying the app between Macs, zip it first (Finder > Compress): cloud drives may strip the executable permission.

Other targets:

```sh
swift run HPD15Checks      # self-tests, no hardware needed
swift run HPD15Diag        # console MIDI diagnostics (see below)
```

## MIDI diagnostics tool

`HPD15Diag` talks to the instrument from the terminal and writes a log in `Journaux/`. Commands: `complet` (default, read-only), `ports`, `ecoute` (shows which notes the pads send), `ecriture` (write test, restored afterwards), `cadence` (measures the required delay between messages), `effets` (guided effects test), `midi` (guided test: velocity curve over MIDI, ribbon and D Beam controllers; settings restored afterwards), `charger P0101`, `user U0101`. Options: `--port "UM-ONE"`, `--dev 10`, `--canal 10`, `-v`. *(The diagnostics tool is in French.)*

## Technical notes

The SysEx implementation was checked on real hardware. Highlights (details in [docs/HPD-15-SysEx.md](docs/HPD-15-SysEx.md)):

- Model ID is `00 2E` (two bytes).
- **The HPD-15 silently ignores any message received less than ~30 ms after one of its own replies.** The client waits 100 ms after every received message. This was the cause of the unreliable communication of the prototype.
- A whole patch is read with one dump request (`11 00 00 00`, 27 DT1 messages in about 2 s).
- Instrument, pitch, pan and note values are "nibbled" (4 bits per byte).
- Reverb and multi-effect type values are *list position + 1*, unlike what the manual suggests.
- The velocity curve also shapes the velocity sent over MIDI, and the ribbons and D Beam send a second note three semitones below their own.
- Writing a Pad Set instrument applies its five sounds to the whole row, so the editor never sends it.

## Project layout

| Target | Role |
|---|---|
| `HPD15Core` | Roland SysEx frames, address map, nibble encoding, MIDI client, sound catalogue (JSON) |
| `HPD15` | The SwiftUI application |
| `HPD15Diag` | Console diagnostics |
| `HPD15Checks` | Tests without hardware |

## License

MIT, see [LICENSE](LICENSE). Roland, HandSonic and HPD-15 are trademarks of Roland Corporation; this project is not affiliated with Roland. Sound, preset and effect names come from the HPD-15 Owner's Manual.
