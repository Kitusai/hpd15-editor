import SwiftUI
import HPD15Core

/// Écran « MIDI » : la note envoyée par chaque zone, pour jouer des instruments virtuels avec le HPD-15.
/// Les sous-vues reçoivent des valeurs simples et le modèle sans l'observer : une frappe ne redessine
/// que les lignes dont l'état change, pas les listes déroulantes.
struct MIDIView: View {
    @EnvironmentObject var m: AppModel
    @AppStorage(Prefs.middleC) private var middleC = 4

    var body: some View {
        if m.image.bytes.isEmpty {
            Text(L("Aucun set lu : lisez le HPD-15 ou chargez un patch depuis l'écran Set."))
                .foregroundColor(Theme.dim)
        } else {
            VStack(spacing: 12) {
                NotesHeader(model: m, setName: m.image.name ?? "")
                HStack(alignment: .top, spacing: 12) {
                    VStack(spacing: 12) {
                        SurfaceView(notes: true)
                            .frame(minWidth: 380, maxWidth: .infinity, maxHeight: .infinity)
                            .card()
                        PlayCard(model: m, sending: NoteLayout.beams.filter { m.sendsPosition($0) }, roll: m.rollSpeed)
                    }
                    VStack(spacing: 12) {
                        ScaleCard(model: m, kept: m.keptNotes, canUndo: !m.noteHistory.isEmpty, middleC: middleC)
                        CurveCard(model: m, curves: m.curvesInUse, canRestore: m.curveBackup != nil)
                        table
                    }
                    .frame(width: 430)
                }
            }
            .padding(14)
            .disabled(m.busy)
        }
    }

    // MARK: Tableau des zones

    private var table: some View {
        let shared = m.image.sharedNotes
        return VStack(alignment: .leading, spacing: 6) {
            if !shared.isEmpty {
                Label(L("Même note que celle d'une autre zone. Cliquez sur le triangle pour en donner une libre."),
                      systemImage: "exclamationmark.triangle.fill")
                    .font(.system(size: 11)).foregroundColor(Theme.accent).fixedSize(horizontal: false, vertical: true)
            }
            rows(shared)
        }
        .frame(maxHeight: .infinity)
        .card()
    }

    private func rows(_ shared: [Zone: [Zone]]) -> some View {
        ScrollViewReader { proxy in
            ScrollView {
                VStack(spacing: 3) {
                    ForEach(Zone.allCases) { z in
                        if let s = m.zoneState(z) {
                            NoteRow(model: m, zone: z, raw: s.midiNoteRaw, caption: caption(z, state: s),
                                    partners: shared[z] ?? [], selected: m.selectedZone == z, middleC: middleC)
                                .id(z)
                        }
                    }
                }
            }
            .onChange(of: m.selectedZone) { z in proxy.scrollTo(z) }
        }
    }

    /// Nom du son, ou pour un ruban et le D Beam la seconde note (émise dans l'autre sens du geste).
    private func caption(_ z: Zone, state s: ZoneState) -> String {
        if z.sendsSecondNote, (3...127).contains(s.midiNoteRaw) {
            return Lf("et %@ dans l'autre sens", noteName(s.midiNoteRaw - 3, middleC: middleC))
        }
        return m.instrument(s.inst)?.name ?? ""
    }
}

private let pitchNames = ["C", "C#", "D", "D#", "E", "F", "F#", "G", "G#", "A", "A#", "B"]

/// Numéro d'octave affiché pour les notes 12 × o à 12 × o + 11.
private func octaveName(_ o: Int, middleC: Int) -> String { "\(o - 5 + middleC)" }

/// En-tête : nom du set, numérotation des octaves, notes enregistrées.
private struct NotesHeader: View {
    let model: AppModel
    let setName: String
    @StateObject private var store = NotesStore()
    @AppStorage(Prefs.middleC) private var middleC = 4
    @State private var showSave = false
    @State private var saveName = ""

    var body: some View {
        HStack(spacing: 12) {
            VStack(alignment: .leading, spacing: 2) {
                Text(Lf("Notes MIDI de « %@ »", setName)).font(.system(size: 18, weight: .bold, design: .rounded))
                Text(L("Les notes pilotent vos instruments virtuels ; elles ne changent pas les sons du HPD-15. Elles font partie du set : enregistrez-le dans l'écran Set."))
                    .font(.system(size: 11)).foregroundColor(Theme.dim).fixedSize(horizontal: false, vertical: true)
            }
            Spacer()
            Picker(L("Note 60 ="), selection: $middleC) {
                Text("C4").tag(4)
                Text("C3").tag(3)
            }
            .frame(width: 140)
            .help(L("Numérotation des octaves : prenez celle de votre logiciel. Les notes envoyées ne changent pas."))
            Menu(L("Mes notes")) {
                Button(L("Enregistrer ces notes…")) { saveName = ""; showSave = true }
                Divider()
                ForEach(store.entries) { e in
                    Button(e.item.name) { model.applyNotes(e.item.map) }
                }
                if !store.entries.isEmpty {
                    Divider()
                    Menu(L("Mettre à la corbeille")) {
                        ForEach(store.entries) { e in
                            Button(e.item.name) { attempt { try store.trash(e, in: model.library.folder) } }
                        }
                    }
                }
            }
            .frame(width: 130)
            .help(L("Affectations de notes enregistrées à part, applicables à n'importe quel set."))
        }
        .card()
        .onAppear { store.reload(model.library.folder) }
        .sheet(isPresented: $showSave) { saveSheet }
    }

    private var saveSheet: some View {
        VStack(alignment: .leading, spacing: 12) {
            Text(L("Enregistrer ces notes…")).font(.headline)
            Text(L("Seules les notes sont enregistrées, sans les sons : vous pourrez les appliquer à un autre set."))
                .font(.system(size: 12)).foregroundColor(Theme.dim).fixedSize(horizontal: false, vertical: true)
            TextField(L("Nom"), text: $saveName).textFieldStyle(.roundedBorder)
            HStack {
                Spacer()
                Button(L("Annuler")) { showSave = false }.buttonStyle(SoftButtonStyle())
                Button(L("Enregistrer")) {
                    attempt { try store.save(name: saveName, notes: model.currentNotes, in: model.library.folder) }
                    showSave = false
                }
                .buttonStyle(PrimaryButtonStyle())
                .keyboardShortcut(.defaultAction)
            }
        }
        .padding(18)
        .frame(width: 380)
    }

    private func attempt(_ work: () throws -> Void) {
        do { try work() } catch { model.errorMessage = error.localizedDescription }
    }
}

/// Affectation d'une gamme à tout le set.
private struct ScaleCard: View {
    let model: AppModel
    /// Notes de la pédale et des Trig, évitées par les rubans et le D Beam.
    let kept: Set<Int>
    let canUndo: Bool
    let middleC: Int
    @AppStorage("scaleMode") private var modeRaw = ScaleMode.major.rawValue
    @AppStorage("scaleTonic") private var tonic = 0
    /// Octave de départ : numéro MIDI de son do, divisé par 12 (5 = octave de la note 60).
    @AppStorage("scaleOctave") private var octave = 4
    @AppStorage("scaleBeams") private var includeBeams = true

    private var mode: ScaleMode { ScaleMode(rawValue: modeRaw) ?? .major }

    var body: some View {
        let root = octave * 12 + tonic
        let plan = NoteLayout.assign(mode: mode, root: root, includeBeams: includeBeams, reserved: kept)
        return VStack(alignment: .leading, spacing: 10) {
            Text(L("AFFECTER UNE GAMME À TOUT LE SET")).font(.system(size: 10, weight: .bold)).foregroundColor(Theme.dim)
            Picker(L("Mode"), selection: $modeRaw) {
                ForEach(0..<ScaleMode.groups.count, id: \.self) { g in
                    if g > 0 { Divider() }
                    ForEach(ScaleMode.groups[g]) { s in Text(L(s.label)).tag(s.rawValue) }
                }
            }
            HStack(spacing: 12) {
                Picker(L("Tonalité"), selection: $tonic) {
                    ForEach(0..<12, id: \.self) { i in Text(pitchNames[i]).tag(i) }
                }
                Picker(L("Octave de départ"), selection: $octave) {
                    ForEach(0..<9, id: \.self) { o in Text(octaveName(o, middleC: middleC)).tag(o) }
                }
            }
            Toggle(L("Avec les deux rubans et le D Beam"), isOn: $includeBeams)
                .help(L("Rubans et D Beam reçoivent des notes de la gamme au-dessus des pads. La pédale et les Trig gardent leur note."))
            Text(planText(plan, root: root))
                .font(.system(size: 11)).foregroundColor(plan == nil ? Theme.accent : Theme.dim)
                .fixedSize(horizontal: false, vertical: true)
            HStack(spacing: 8) {
                Button(L("Affecter au set")) { if let p = plan { model.applyNotes(p) } }
                    .buttonStyle(PrimaryButtonStyle())
                    .disabled(plan == nil)
                Button(L("Annuler l'affectation")) { model.undoNotes() }
                    .buttonStyle(SoftButtonStyle())
                    .disabled(!canUndo)
                    .help(L("Remet les notes d'avant la dernière affectation (gamme ou notes enregistrées)."))
            }
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .card()
    }

    private func planText(_ plan: [Zone: Int]?, root: Int) -> String {
        guard let p = plan, let top = p[.c5] else {
            return L("Cette gamme dépasse la note 127 : choisissez une octave plus basse.")
        }
        return Lf("Montée A1 → A5, B1 → B5, C1 → C5 : de %@ (%d) à %@ (%d).",
                  noteName(root, middleC: middleC), root, noteName(top, middleC: middleC), top)
    }
}

/// Courbe de vélocité commune à tout le set.
private struct CurveCard: View {
    let model: AppModel
    let curves: [Int]
    let canRestore: Bool

    var body: some View {
        VStack(alignment: .leading, spacing: 8) {
            Text(L("VÉLOCITÉ DE TOUT LE SET")).font(.system(size: 10, weight: .bold)).foregroundColor(Theme.dim)
            HStack(spacing: 8) {
                Text(L("Courbe de vélocité")).font(.system(size: 12))
                Menu(curves.count == 1 ? PatchMap.velocityCurveName(curves[0]) : L("variable")) {
                    ForEach(0..<8, id: \.self) { i in
                        Button(PatchMap.velocityCurveNames[i]) { model.applyCurve(i) }
                    }
                    Divider()
                    Menu(L("Volume fixe (Fix1 à Fix16)")) {
                        ForEach(8..<24, id: \.self) { i in
                            Button(PatchMap.velocityCurveNames[i]) { model.applyCurve(i) }
                        }
                    }
                }
                .frame(width: 110)
                Button(L("Courbes d'origine")) { model.restoreCurves() }
                    .buttonStyle(SoftButtonStyle())
                    .disabled(!canRestore)
                    .help(L("Remet les courbes d'avant le premier changement fait ici."))
            }
            .help(L("Appliquée aux 15 pads et aux Trig, et envoyée à vos instruments virtuels. Elle change aussi la dynamique des sons du HPD-15."))
            LastHit(live: model.live)
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .card()
    }
}

/// Vitesse du roulement et position des rubans et du D Beam en contrôleurs.
private struct PlayCard: View {
    let model: AppModel
    let sending: [Zone]
    let roll: Int?

    /// Vitesses fixes proposées : les nombres entiers.
    private static let fixed = (0..<PatchMap.rollSpeedFirstTempo).filter { !PatchMap.rollSpeedNames[$0].contains(".") }

    var body: some View {
        VStack(alignment: .leading, spacing: 8) {
            HStack(spacing: 8) {
                Text(L("Vitesse du roulement")).font(.system(size: 12))
                Menu(roll.map { name($0) } ?? "—") {
                    ForEach(PatchMap.rollSpeedFirstTempo..<PatchMap.rollSpeedNames.count, id: \.self) { v in
                        Button(name(v)) { model.setCommon(PatchMap.CommonParam.rollSpeed, v) }
                    }
                    Divider()
                    Menu(L("Vitesse fixe (notes par seconde)")) {
                        ForEach(Self.fixed, id: \.self) { v in
                            Button(name(v)) { model.setCommon(PatchMap.CommonParam.rollSpeed, v) }
                        }
                    }
                }
                .frame(width: 130)
            }
            .help(L("Bouton [ROLL/HOLD] du HPD-15. Les fractions suivent son tempo, ou celui de votre logiciel si Seq Sync est sur Ext (réglage à faire sur l'appareil)."))
            HStack(spacing: 12) {
                Text(L("Position en CC")).font(.system(size: 11))
                ForEach(NoteLayout.beams) { z in
                    Toggle("\(z.shortLabel) (\(AppModel.positionCC(z)))",
                           isOn: Binding(get: { sending.contains(z) }, set: { model.setSendsPosition(z, $0) }))
                        .font(.system(size: 11))
                }
            }
            .help(L("Envoie la position du doigt ou de la main (0-127) sur ce numéro de contrôleur, en plus des notes. Peut aussi agir sur la hauteur des sons du HPD-15, selon le set."))
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .card()
    }

    private func name(_ v: Int) -> String {
        guard PatchMap.rollSpeedNames.indices.contains(v) else { return "(\(v))" }
        let n = PatchMap.rollSpeedNames[v]
        if v < PatchMap.rollSpeedFirstTempo { return "\(n) /s" }
        return (v - PatchMap.rollSpeedFirstTempo) % 2 == 1 ? Lf("%@ (triolet)", n) : n
    }
}

/// Vélocité de la dernière frappe, telle qu'elle est envoyée en MIDI.
private struct LastHit: View {
    @ObservedObject var live: LiveStore
    var body: some View {
        Text(live.last.map { Lf("Dernière frappe : %@, vélocité %d", $0.zone.shortLabel, $0.velocity) }
             ?? L("Frappez un pad pour voir la vélocité envoyée (1-127)."))
            .font(.system(size: 11, weight: .semibold)).foregroundColor(Theme.dim)
    }
}

/// Une zone du tableau.
private struct NoteRow: View {
    let model: AppModel
    let zone: Zone
    let raw: Int
    let caption: String
    let partners: [Zone]
    let selected: Bool
    let middleC: Int

    var body: some View {
        HStack(spacing: 8) {
            Text(zone.shortLabel).font(.system(size: 12, weight: .heavy, design: .rounded))
                .foregroundColor(zone.seriesColor)
                .frame(width: 58, alignment: .leading)
            Text(caption).font(.system(size: 11)).foregroundColor(Theme.dim)
                .lineLimit(1).frame(maxWidth: .infinity, alignment: .leading)
            if !partners.isEmpty {
                Button { model.assignFreeNote(zone) } label: { Image(systemName: "exclamationmark.triangle.fill") }
                    .buttonStyle(.plain).foregroundColor(Theme.accent)
                    .help(Lf("Note aussi envoyée par %@. Cliquez pour donner à cette zone la note libre la plus proche.",
                             partners.map { $0.shortLabel }.joined(separator: ", ")))
            }
            NotePickers(model: model, zone: zone, raw: raw, middleC: middleC)
        }
        .padding(.horizontal, 8).padding(.vertical, 3)
        .background(selected ? zone.seriesColor.opacity(0.28) : Color.white.opacity(0.04),
                    in: RoundedRectangle(cornerRadius: 6))
        .contentShape(Rectangle())
        .onTapGesture { model.selectedZone = zone }
    }
}

/// Listes « note » et « octave » d'une zone (vue à part : la sélection ne les redessine pas).
private struct NotePickers: View {
    let model: AppModel
    let zone: Zone
    let raw: Int
    let middleC: Int

    var body: some View {
        HStack(spacing: 8) {
            Picker("", selection: Binding(get: { raw > 127 ? -1 : raw % 12 },
                                          set: { p in if p >= 0 { write(octave: raw > 127 ? 5 : raw / 12, pitch: p) } })) {
                if raw > 127 { Text("OFF").tag(-1) }
                ForEach(0..<12, id: \.self) { i in Text(pitchNames[i]).tag(i) }
            }
            .labelsHidden().frame(width: 66)
            Picker("", selection: Binding(get: { raw > 127 ? -1 : raw / 12 },
                                          set: { o in if o >= 0 { write(octave: o, pitch: raw > 127 ? 0 : raw % 12) } })) {
                if raw > 127 { Text("—").tag(-1) }
                ForEach(0..<11, id: \.self) { o in Text(octaveName(o, middleC: middleC)).tag(o) }
            }
            .labelsHidden().frame(width: 62)
            Text(raw > 127 ? "—" : "\(raw)").font(.system(size: 12, weight: .semibold, design: .monospaced))
                .frame(width: 28, alignment: .trailing)
        }
    }

    /// Au-dessus de la note 127, on redescend d'une octave.
    private func write(octave o: Int, pitch p: Int) {
        let n = o * 12 + p
        model.selectedZone = zone
        model.setParam(.note, n > 127 ? n - 12 : n, for: zone)
    }
}

extension Zone {
    /// Nom court affiché dans le tableau des notes.
    var shortLabel: String {
        switch self {
        case .ribbonL: return L("Ruban G")
        case .ribbonR: return L("Ruban D")
        case .dBeam: return "D Beam"
        case .pedal: return L("Pédale")
        case .trig1: return "Trig 1"
        case .trig2: return "Trig 2"
        default: return rawValue
        }
    }

    /// Couleur de la série sur l'écran MIDI : rangées A, B, C, puis rubans et D Beam, puis pédale et Trig.
    var seriesColor: Color {
        switch self {
        case .a1, .a2, .a3, .a4, .a5: return Color(red: 0.97, green: 0.66, blue: 0.20)
        case .b1, .b2, .b3, .b4, .b5: return Color(red: 0.36, green: 0.62, blue: 1.00)
        case .c1, .c2, .c3, .c4, .c5: return Color(red: 0.36, green: 0.80, blue: 0.42)
        case .ribbonL, .ribbonR, .dBeam: return Color(red: 0.95, green: 0.40, blue: 0.72)
        case .pedal, .trig1, .trig2: return Color(red: 0.68, green: 0.66, blue: 0.84)
        }
    }
}
