import SwiftUI
import HPD15Core

/// Écran principal : le HPD-15 à gauche, le pad sélectionné et la liste des sons à droite.
struct SetView: View {
    @EnvironmentObject var m: AppModel

    var body: some View {
        VStack(spacing: 12) {
            SetHeader()
            if m.image.bytes.isEmpty {
                emptyState
            } else {
                HStack(alignment: .top, spacing: 12) {
                    SurfaceView()
                        .frame(minWidth: 420, maxWidth: .infinity, maxHeight: .infinity)
                        .card()
                    VStack(spacing: 12) {
                        ZoneInspector()
                        SoundBrowser()
                    }
                    .frame(width: 400)
                }
            }
        }
        .padding(14)
    }

    private var emptyState: some View {
        VStack(spacing: 12) {
            Image(systemName: "circle.grid.cross").font(.system(size: 40)).foregroundColor(Theme.dim)
            Text(m.connected ? L("Aucun set lu pour l'instant") : L("HPD-15 non connecté"))
                .font(.system(size: 20, weight: .bold, design: .rounded))
            Text(L("Choisissez l'entrée et la sortie « UM-ONE » (en bas à gauche), puis lisez le set en cours ou chargez un patch."))
                .foregroundColor(Theme.dim).multilineTextAlignment(.center).frame(maxWidth: 420)
            Button(L("Lire le set en cours du HPD-15")) { m.readFromDevice() }
                .buttonStyle(PrimaryButtonStyle())
                .disabled(!m.connected || m.busy)
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity)
    }
}

// MARK: - En-tête du set

struct SetHeader: View {
    @EnvironmentObject var m: AppModel
    @State private var name = ""
    @State private var showSaveAs = false

    var body: some View {
        HStack(spacing: 10) {
            VStack(alignment: .leading, spacing: 5) {
                HStack(spacing: 8) {
                    Text(L("SET")).font(.system(size: 10, weight: .bold)).foregroundColor(Theme.dim)
                    TextField(L("Nom (10 caractères)"), text: $name)
                        .textFieldStyle(.roundedBorder)
                        .font(.system(size: 15, weight: .semibold, design: .monospaced))
                        .frame(width: 160)
                        .onChange(of: name) { v in
                            let clean = String(v.unicodeScalars.filter { $0.value >= 32 && $0.value <= 126 }.prefix(10).map { Character($0) })
                            if clean != v { name = clean }
                        }
                        .onSubmit { m.setName(name) }
                        .disabled(m.image.bytes.isEmpty)
                        .help(L("Nom du set sur le HPD-15 (validez avec Entrée)."))
                }
                HStack(spacing: 6) {
                    Chip(text: m.origin.isEmpty ? "—" : m.origin)
                    if m.dirty { Chip(text: L("modifié"), color: Theme.accent.opacity(0.25), textColor: Theme.accent) }
                }
            }

            Spacer(minLength: 8)

            VStack(alignment: .leading, spacing: 4) {
                Text(Lf("VOLUME DU SET  %d", m.masterVolume)).font(.system(size: 10, weight: .bold)).foregroundColor(Theme.dim)
                HSlider(value: m.masterVolume, range: 0...127, defaultValue: 100) { m.setMasterVolume($0) }
                    .frame(width: 130)
                    .disabled(m.image.bytes.isEmpty)
            }

            PatchMenu()

            RandomButton()

            Button { if m.loadedEntry != nil { m.save() } else { showSaveAs = true } } label: {
                Label(L("Enregistrer"), systemImage: "square.and.arrow.down.on.square")
            }
                .buttonStyle(SoftButtonStyle())
                .disabled(!m.image.isComplete || m.busy)
                .keyboardShortcut("s", modifiers: .command)
                .help(m.loadedEntry.map { Lf("Écrase « %@ » avec le set en cours (⌘S).", $0.item.name) }
                      ?? L("Le set n'est lié à aucun fichier : ouvre « Enregistrer sous… », où vous pouvez remplacer un fichier existant (⌘S)."))
            Button { showSaveAs = true } label: { Label(L("Enregistrer sous…"), systemImage: "doc.badge.plus") }
                .buttonStyle(SoftButtonStyle())
                .disabled(!m.image.isComplete || m.busy)
                .keyboardShortcut("s", modifiers: [.command, .shift])

            Button { m.readFromDevice() } label: { Image(systemName: "arrow.clockwise") }
                .buttonStyle(SoftButtonStyle())
                .disabled(!m.connected || m.busy)
                .help(L("Relire le HPD-15 : reprend le set en cours sur l'appareil (y compris les réglages faits sur l'appareil lui-même)."))
        }
        .card()
        .sheet(isPresented: $showSaveAs) { SaveAsSheet(currentName: name).environmentObject(m) }
        .onAppear { name = m.image.name ?? "" }
        .onChange(of: m.image.name) { n in if let n = n, n != name { name = n } }
    }
}

/// Menu de chargement des presets d'usine et des mémoires User.
struct PatchMenu: View {
    @EnvironmentObject var m: AppModel
    @State private var pendingCode: String?

    private func load(_ code: String) {
        if m.dirty { pendingCode = code } else { m.loadPatch(code: code) }
    }

    var body: some View {
        Menu {
            if let cat = m.catalog {
                Section(L("Presets d'usine")) {
                    ForEach(cat.presetGroups, id: \.id) { g in
                        Menu("\(String(format: "%02d", g.id)) · \(g.name)") {
                            ForEach(g.patches) { p in
                                Button("\(p.code)  \(p.name)") { load(p.code) }
                            }
                        }
                    }
                }
                Section(L("Mémoires User")) {
                    ForEach(1...10, id: \.self) { g in
                        Menu(Lf("Groupe U%02d", g)) {
                            ForEach(1...8, id: \.self) { i in
                                let code = "U\(String(format: "%02d%02d", g, i))"
                                Button(code) { load(code) }
                            }
                        }
                    }
                }
            }
        } label: {
            Label(L("Charger"), systemImage: "square.and.arrow.down")
        }
        .menuStyle(.borderlessButton)
        .fixedSize()
        .padding(.horizontal, 12).padding(.vertical, 7)
        .background(Theme.accent, in: RoundedRectangle(cornerRadius: 9, style: .continuous))
        .disabled(!m.connected || m.busy)
        .help(L("Sélectionne le patch sur le HPD-15 puis le lit : il devient la base du set."))
        .alert(L("Remplacer le set en cours ?"), isPresented: Binding(get: { pendingCode != nil }, set: { if !$0 { pendingCode = nil } })) {
            Button(L("Annuler"), role: .cancel) { pendingCode = nil }
            Button(Lf("Charger %@", pendingCode ?? ""), role: .destructive) {
                if let c = pendingCode { m.loadPatch(code: c) }
                pendingCode = nil
            }
        } message: {
            Text(L("Le set en cours a des modifications non enregistrées. Elles seront perdues."))
        }
    }
}

// MARK: - Inspecteur du pad sélectionné

struct ZoneInspector: View {
    @EnvironmentObject var m: AppModel
    @ObservedObject private var palette = Palette.shared
    /// Onglet affiché (mémorisé) : « sound », « dynamics » ou « fx ».
    @AppStorage("inspectorTab") private var tab = "sound"

    var body: some View {
        let z = m.selectedZone
        VStack(alignment: .leading, spacing: 10) {
            HStack(alignment: .firstTextBaseline) {
                Text(title(z)).font(.system(size: 20, weight: .heavy, design: .rounded)).foregroundColor(Theme.accent)
                Button { m.toggleLock(z) } label: {
                    Image(systemName: m.lockedZones.contains(z) ? "lock.fill" : "lock.open")
                }
                .buttonStyle(.plain)
                .foregroundColor(m.lockedZones.contains(z) ? Theme.accent : Theme.dim)
                .help(L("Cadenas : la composition aléatoire ne change pas le son de cette zone."))
                Spacer()
                ZoneActionsMenu(zone: z)
                Button { m.audition(z) } label: { Label(L("Écouter"), systemImage: "play.fill") }
                    .buttonStyle(SoftButtonStyle())
                    .disabled(m.padChannel == nil)
                    .help(L("Fait sonner ce pad sur le HPD-15 (ou cliquez à nouveau sur le pad)."))
            }
            if let s = m.zoneState(z) {
                let inst = m.instrument(s.inst)
                HStack(spacing: 8) {
                    Text(inst?.code ?? "—").font(.system(size: 13, weight: .bold, design: .monospaced))
                        .foregroundColor(Theme.category(inst?.category))
                    Text(inst?.name ?? Lf("Son %d", s.inst)).font(.system(size: 15, weight: .semibold))
                    if let c = inst?.category { Chip(text: Theme.categoryLabel(c)) }
                    Spacer()
                }
                let partners = m.zonesSharingNote(with: z)
                if !partners.isEmpty {
                    VStack(alignment: .leading, spacing: 6) {
                        Label(Lf("Même note MIDI que %@ : le HPD-15 ne permet pas au Mac de les distinguer. Frapper l'un sélectionne l'autre, et l'écoute depuis le Mac fait sonner %@.",
                                 partners.map { $0.rawValue }.joined(separator: ", "),
                                 (m.soundingZone(for: z) ?? z).rawValue),
                              systemImage: "exclamationmark.triangle")
                            .font(.system(size: 10)).foregroundColor(Theme.accent)
                            .fixedSize(horizontal: false, vertical: true)
                        Button { m.assignFreeNote(z) } label: { Label(L("Donner une note libre à cette zone"), systemImage: "music.note") }
                            .buttonStyle(SoftButtonStyle())
                            .help(L("Change seulement la note MIDI émise par cette zone ; le son ne change pas."))
                    }
                }
                Divider().overlay(Theme.stroke)
                // Le niveau reste visible dans tous les onglets : c'est le réglage d'équilibre entre pads.
                ParamSlider(label: L("Niveau"), value: s.level, range: 0...127, defaultValue: 100) { m.setParam(.level, $0, for: z) }
                Picker("", selection: $tab) {
                    Text(L("Son")).tag("sound")
                    Text(L("Dynamique")).tag("dynamics")
                    Text(L("Effets et MIDI")).tag("fx")
                }
                .pickerStyle(.segmented)
                .labelsHidden()
                .padding(.top, 2)

                VStack(alignment: .leading, spacing: 12) {
                    switch tab {
                    case "dynamics":
                        if z.isController {
                            Text(L("Pas de courbe de vélocité ni de mode de déclenchement pour les rubans, le D Beam et la pédale."))
                                .font(.system(size: 11)).foregroundColor(Theme.dim).fixedSize(horizontal: false, vertical: true)
                        } else {
                            DynamicsSection(zone: z, state: s)
                        }
                    case "fx":
                        ParamSlider(label: L("Envoi réverbération"), value: s.reverbSend, range: 0...127, defaultValue: 40) { m.setParam(.reverb, $0, for: z) }
                        if let t = m.reverbType, PatchMap.reverbIsOff(t) {
                            Label(L("La réverbération du set est sur OFF : l'envoi n'a pas d'effet (choisissez-la dans « Effets du set »)."),
                                  systemImage: "exclamationmark.triangle")
                                .font(.system(size: 10)).foregroundColor(Theme.accent)
                        }
                        Toggle(isOn: Binding(get: { s.mfx }, set: { m.setParam(.mfx, $0 ? 1 : 0, for: z) })) {
                            VStack(alignment: .leading, spacing: 1) {
                                Text(L("Ce pad passe par le multi-effet")).font(.system(size: 12, weight: .medium))
                                Text(m.multiEffectsOn
                                     ? L("Le type de multi-effet est commun à tout le set (écran « Effets du set »).")
                                     : L("Multi-effet du set désactivé : à activer dans « Effets du set »."))
                                    .font(.system(size: 10)).foregroundColor(m.multiEffectsOn ? Theme.dim : Theme.accent)
                            }
                        }
                        .toggleStyle(.switch)
                        Divider().overlay(Theme.stroke)
                        Text(Lf("Note MIDI : %@ (%d)", noteName(s.midiNoteRaw, middleC: Prefs.int(Prefs.middleC, default: 4)), s.midiNoteRaw))
                            .font(.system(size: 12)).foregroundColor(Theme.dim)
                    default:
                        PitchRow(cents: s.pitchCents) { m.setParam(.pitch, $0, for: z) }
                        PanRow(pan: s.pan) { m.setParam(.pan, $0, for: z) }
                        ParamSlider(label: L("Durée (decay)"), value: s.decay, range: -31...31, defaultValue: 0, signed: true) { m.setParam(.decay, $0, for: z) }
                        ParamSlider(label: L("Balayage (sweep)"), value: s.sweep, range: -31...31, defaultValue: 0, signed: true) { m.setParam(.sweep, $0, for: z) }
                        ParamSlider(label: L("Couleur"), value: s.color, range: -31...31, defaultValue: 0, signed: true) { m.setParam(.color, $0, for: z) }
                    }
                }
                .padding(.top, 4)
            } else {
                Text(L("Zone non lue.")).foregroundColor(Theme.dim)
            }
        }
        .card()
        .disabled(m.busy)
    }

    private func title(_ z: Zone) -> String {
        switch z {
        case .ribbonL: return L("Ruban gauche")
        case .ribbonR: return L("Ruban droit")
        case .dBeam: return "D Beam"
        case .pedal: return L("Pédale")
        case .trig1: return "Trig 1"
        case .trig2: return "Trig 2"
        default: return Lf("Pad %@", z.rawValue)
        }
    }
}

/// Curseur horizontal avec valeur et remise à la valeur par défaut.
struct ParamSlider: View {
    let label: String
    let value: Int
    let range: ClosedRange<Int>
    var defaultValue: Int = 0
    var signed = false
    let onChange: (Int) -> Void

    var body: some View {
        HStack(spacing: 8) {
            Text(label).font(.system(size: 12)).frame(width: 128, alignment: .leading)
                .onTapGesture(count: 2) { onChange(defaultValue) }
            HSlider(value: value, range: range, defaultValue: defaultValue, origin: signed ? 0 : nil, onChange: onChange)
            Text(signed && value > 0 ? "+\(value)" : "\(value)")
                .font(.system(size: 12, weight: .semibold, design: .monospaced))
                .frame(width: 38, alignment: .trailing)
            Button { onChange(defaultValue) } label: { Image(systemName: "arrow.uturn.backward") }
                .buttonStyle(.plain).foregroundColor(Theme.dim)
                .help(Lf("Valeur par défaut (%d)", defaultValue))
        }
    }
}

/// Accord : curseur par demi-tons, réglage fin par 5 cents.
struct PitchRow: View {
    let cents: Int
    let onChange: (Int) -> Void

    var body: some View {
        HStack(spacing: 8) {
            Text(L("Accord")).font(.system(size: 12)).frame(width: 128, alignment: .leading)
            HSlider(value: cents, range: -2400...2400, defaultValue: 0, step: 100, origin: 0, onChange: onChange)
            Stepper("", onIncrement: { onChange(min(2400, cents + 5)) }, onDecrement: { onChange(max(-2400, cents - 5)) })
                .labelsHidden()
            Text(text).font(.system(size: 12, weight: .semibold, design: .monospaced)).frame(width: 62, alignment: .trailing)
            Button { onChange(0) } label: { Image(systemName: "arrow.uturn.backward") }
                .buttonStyle(.plain).foregroundColor(Theme.dim).help(L("0 cent"))
        }
    }

    private var text: String {
        let semis = Double(cents) / 100
        if cents % 100 == 0 { return String(format: L("%+.0f dt"), semis) }
        return "\(cents > 0 ? "+" : "")\(cents) c"
    }
}

/// Panoramique : fixe (L63…R63), aléatoire ou alterné.
struct PanRow: View {
    let pan: Int
    let onChange: (Int) -> Void

    var body: some View {
        HStack(spacing: 8) {
            Text(L("Panoramique")).font(.system(size: 12)).frame(width: 128, alignment: .leading)
            HSlider(value: min(127, max(1, pan)), range: 1...127, defaultValue: 64, origin: 64, disabled: pan > 127, onChange: onChange)
            Menu(label) {
                Button(L("Fixe (centre)")) { onChange(64) }
                Button(L("Aléatoire")) { onChange(128) }
                Button(L("Alterné G/D")) { onChange(129) }
            }
            .menuStyle(.borderlessButton)
            .frame(width: 64)
        }
    }

    private var label: String {
        switch pan {
        case 64: return "C"
        case 1..<64: return Lf("G%d", 64 - pan)
        case 65...127: return Lf("D%d", pan - 64)
        case 128: return L("Aléa.")
        default: return L("Alt.")
        }
    }
}

// MARK: - Liste des sons

struct SoundBrowser: View {
    @EnvironmentObject var m: AppModel
    @ObservedObject private var palette = Palette.shared
    @State private var search = ""
    @State private var family: String?
    @State private var favoritesOnly = false
    @ObservedObject private var favorites = Favorites.shared
    @AppStorage("auditionOnPick") private var auditionOnPick = true

    var body: some View {
        let z = m.selectedZone
        let current = m.zoneState(z)?.inst
        let list = filtered
        VStack(alignment: .leading, spacing: 8) {
            HStack {
                Text(L("SONS")).font(.system(size: 10, weight: .bold)).foregroundColor(Theme.dim)
                Text(Lf("— un clic remplace le son de %@", z.rawValue)).font(.system(size: 10)).foregroundColor(Theme.dim)
                Spacer()
                Toggle(L("Écouter"), isOn: $auditionOnPick).toggleStyle(.checkbox).font(.system(size: 11))
            }
            TextField(L("Rechercher parmi les 601 sons (nom ou code, ex. « conga », « L11 »)"), text: $search)
                .textFieldStyle(.roundedBorder)
            ScrollView(.horizontal, showsIndicators: false) {
                HStack(spacing: 5) {
                    FilterChip(label: "★ " + L("Favoris"), on: favoritesOnly) { favoritesOnly.toggle() }
                    FilterChip(label: L("Tous"), on: family == nil) { family = nil }
                    ForEach(m.catalog?.categories ?? [], id: \.self) { c in
                        FilterChip(label: Theme.categoryLabel(c), on: family == c, color: Theme.category(c)) {
                            family = (family == c) ? nil : c
                        }
                    }
                }
            }
            ScrollViewReader { proxy in
                List {
                    ForEach(list) { i in
                        SoundRow(inst: i, current: i.value == current, favorite: favorites.contains(i.value)) {
                            favorites.toggle(i.value)
                        }
                            .id(i.value)
                            .contentShape(Rectangle())
                            .onTapGesture { pick(i, for: z) }
                            .onDrag { NSItemProvider(object: SoundDrag.payload(i.value) as NSString) }
                            .contextMenu {
                                Button(Lf("Mettre sur %@", z.rawValue)) { pick(i, for: z) }
                                Button(favorites.contains(i.value) ? L("Retirer des favoris") : L("Ajouter aux favoris")) {
                                    favorites.toggle(i.value)
                                }
                            }
                    }
                }
                .listStyle(.plain)
                .onAppear { if let c = current { proxy.scrollTo(c, anchor: .center) } }
                .onChange(of: m.selectedZone) { _ in
                    if let c = m.zoneState(m.selectedZone)?.inst { proxy.scrollTo(c, anchor: .center) }
                }
            }
            Text(favoritesOnly && list.isEmpty
                 ? L("Aucun favori : cliquez sur l'étoile d'un son pour l'ajouter.")
                 : Lf("%d sons", list.count) + L(" · glissez un son sur le dessin pour le poser sur une zone"))
                .font(.system(size: 10)).foregroundColor(Theme.dim)
        }
        .card()
        .frame(maxHeight: .infinity)
        .disabled(m.busy || m.image.bytes.isEmpty)
    }

    private var filtered: [HPD15Catalog.Instrument] {
        let all = m.catalog?.instruments ?? []
        let q = search.trimmingCharacters(in: .whitespaces).lowercased()
        return all.filter { i in
            (family == nil || i.category == family) &&
            (!favoritesOnly || favorites.contains(i.value)) &&
            (q.isEmpty || i.name.lowercased().contains(q) || i.code.lowercased() == q || i.code.lowercased().hasPrefix(q))
        }
    }

    private func pick(_ i: HPD15Catalog.Instrument, for z: Zone) {
        m.setInstrument(i.value, for: z)
        if auditionOnPick {
            Task { @MainActor in
                try? await Task.sleep(nanoseconds: 250_000_000)
                m.audition(z)
            }
        }
    }
}

struct SoundRow: View, Equatable {
    let inst: HPD15Catalog.Instrument
    let current: Bool
    var favorite = false
    var onStar: () -> Void = {}

    static func == (a: SoundRow, b: SoundRow) -> Bool {
        a.inst.value == b.inst.value && a.current == b.current && a.favorite == b.favorite
    }

    var body: some View {
        HStack(spacing: 8) {
            Circle().fill(Theme.category(inst.category)).frame(width: 7, height: 7)
            Text(inst.code).font(.system(size: 11, weight: .bold, design: .monospaced)).foregroundColor(Theme.dim)
                .frame(width: 34, alignment: .leading)
            Text(inst.name).font(.system(size: 13, weight: current ? .bold : .regular))
            Spacer()
            if current { Image(systemName: "checkmark").foregroundColor(Theme.accent) }
            Image(systemName: favorite ? "star.fill" : "star")
                .font(.system(size: 11))
                .foregroundColor(favorite ? Theme.accent : Theme.dim.opacity(0.45))
                .frame(width: 18, height: 18)
                .contentShape(Rectangle())
                .onTapGesture { onStar() }
                .help(favorite ? L("Retirer des favoris") : L("Ajouter aux favoris"))
        }
        .padding(.vertical, 2)
        .foregroundColor(current ? Theme.accent : .white)
    }
}

// MARK: - Glisser un son de la liste vers le dessin

enum SoundDrag {
    static let prefix = "hpd15-inst:"
    static func payload(_ value: Int) -> String { prefix + String(value) }
    static func value(_ text: String) -> Int? {
        guard text.hasPrefix(prefix) else { return nil }
        return Int(text.dropFirst(prefix.count)).flatMap { (0...615).contains($0) ? $0 : nil }
    }
}

// MARK: - Copier, coller, échanger

struct ZoneActionsMenu: View {
    @EnvironmentObject var m: AppModel
    let zone: Zone

    var body: some View {
        Menu {
            Button(Lf("Copier les réglages de %@", zone.rawValue)) { m.copyZone(zone) }
            Button(m.zoneClip.map { Lf("Coller ici les réglages de %@", $0.from.rawValue) } ?? L("Coller ici")) {
                m.pasteZone(on: zone)
            }
            .disabled(!m.canPaste(on: zone))
            Menu(Lf("Échanger %@ avec…", zone.rawValue)) {
                ForEach(Zone.allCases.filter { $0 != zone }) { o in
                    Button(label(o)) { m.swapZones(zone, o) }
                }
            }
        } label: {
            Image(systemName: "doc.on.doc")
        }
        .menuStyle(.borderlessButton)
        .fixedSize()
        .help(L("Copier, coller ou échanger le son et ses réglages entre zones. La note MIDI de chaque zone ne change pas."))
    }

    private func label(_ z: Zone) -> String {
        let name = m.zoneState(z).flatMap { m.instrument($0.inst)?.name } ?? "—"
        return "\(z.rawValue)  ·  \(name)"
    }
}

// MARK: - Dynamique du pad : courbe de vélocité, déclenchement, frappes reçues

struct HitsRow: View {
    @ObservedObject var live: LiveStore
    let zone: Zone

    var body: some View {
        HStack(spacing: 8) {
            Text(L("Frappes reçues")).font(.system(size: 12)).frame(width: 128, alignment: .leading)
            if let h = live.hits[zone], let last = h.last, let lo = h.min(), let hi = h.max() {
                Text(Lf("dernière %d · min %d · max %d", last, lo, hi))
                    .font(.system(size: 11, weight: .semibold, design: .monospaced))
                Spacer(minLength: 0)
                Button { live.hits[zone] = nil } label: { Image(systemName: "xmark.circle") }
                    .buttonStyle(.plain).foregroundColor(Theme.dim)
                    .help(L("Effacer les frappes mémorisées"))
            } else {
                Text(L("frappez le pad pour voir la force des coups (1-127)"))
                    .font(.system(size: 11)).foregroundColor(Theme.dim)
                Spacer(minLength: 0)
            }
        }
        .help(L("Vélocité des 16 dernières frappes, telle que le HPD-15 l'envoie en MIDI."))
    }
}

struct DynamicsSection: View {
    @EnvironmentObject var m: AppModel
    let zone: Zone
    let state: ZoneState

    var body: some View {
        VStack(alignment: .leading, spacing: 12) {
            HStack(spacing: 8) {
                Text(L("Courbe de vélocité")).font(.system(size: 12)).frame(width: 128, alignment: .leading)
                Menu(PatchMap.velocityCurveName(state.velocityCurve)) {
                    ForEach(0..<8, id: \.self) { i in
                        Button(PatchMap.velocityCurveNames[i]) { m.setParam(.velocityCurve, i, for: zone) }
                    }
                    Divider()
                    Menu(L("Volume fixe (Fix1 à Fix16)")) {
                        ForEach(8..<24, id: \.self) { i in
                            Button(PatchMap.velocityCurveNames[i]) { m.setParam(.velocityCurve, i, for: zone) }
                        }
                    }
                }
                .menuStyle(.borderlessButton)
                .frame(width: 96)
                Text(hint(state.velocityCurve)).font(.system(size: 10)).foregroundColor(Theme.dim)
                    .lineLimit(2).fixedSize(horizontal: false, vertical: true)
                Spacer(minLength: 0)
            }
            .help(L("Comment la force de la frappe change le volume. Loud1/Loud2 réduisent l'écart entre coups doux et forts ; le niveau du pad règle ensuite l'équilibre avec les autres."))

            HStack(spacing: 8) {
                Text(L("Déclenchement")).font(.system(size: 12)).frame(width: 128, alignment: .leading)
                Picker("", selection: Binding(get: { state.triggerMode }, set: { m.setParam(.triggerMode, $0, for: zone) })) {
                    ForEach(0..<PatchMap.triggerModeNames.count, id: \.self) { i in
                        Text(PatchMap.triggerModeNames[i]).tag(i)
                    }
                }
                .pickerStyle(.segmented)
                .labelsHidden()
                .frame(width: 170)
                Spacer(minLength: 0)
            }
            .help(L("Shot : le son va jusqu'au bout. Gate : il s'arrête quand on relâche le pad. Trig : une frappe le lance, la suivante l'arrête."))

            HitsRow(live: m.live, zone: zone)

            HStack(spacing: 6) {
                Text(L("Écouter à la force")).font(.system(size: 12)).frame(width: 128, alignment: .leading)
                ForEach([40, 80, 120], id: \.self) { v in
                    Button(v == 40 ? L("douce") : v == 80 ? L("moyenne") : L("forte")) { m.audition(zone, velocity: v) }
                        .buttonStyle(SoftButtonStyle())
                        .help(Lf("Fait sonner ce pad avec une vélocité de %d", v))
                }
                Spacer(minLength: 0)
            }
            .disabled(m.padChannel == nil)
        }
    }

    private func hint(_ c: Int) -> String {
        switch c {
        case 0: return L("réponse naturelle")
        case 1, 2: return L("écarts surtout dans les coups forts")
        case 3, 4: return L("écarts surtout dans les coups doux")
        case 5: return L("écarts très marqués")
        case 6, 7: return L("peu d'écart : volume plus régulier")
        default: return L("volume fixe, quelle que soit la force")
        }
    }
}

// MARK: - Composition aléatoire

struct RandomButton: View {
    @EnvironmentObject var m: AppModel
    @State private var show = false

    var body: some View {
        Button { show = true } label: { Label(L("Hasard"), systemImage: "die.face.5") }
            .buttonStyle(SoftButtonStyle())
            .disabled(!m.image.isComplete || m.busy)
            .help(L("Composer un set au hasard : tirer au sort les sons des pads."))
            .popover(isPresented: $show, arrowEdge: .bottom) { RandomPanel().environmentObject(m) }
    }
}

struct RandomPanel: View {
    @EnvironmentObject var m: AppModel
    @ObservedObject private var palette = Palette.shared
    @AppStorage("randomScope") private var scope = "all"
    @AppStorage("randomControllers") private var includeControllers = false
    /// Familles choisies, séparées par des virgules ; vide = toutes sauf « Others » (sons mélodiques).
    @AppStorage("randomFamilies") private var familiesText = ""
    @State private var result: String?

    private var categories: [String] { m.catalog?.categories ?? [] }

    private var families: Set<String> {
        familiesText.isEmpty ? Set(categories.filter { $0 != "Others" })
                             : Set(familiesText.split(separator: ",").map(String.init))
    }

    private func toggle(_ c: String) {
        var f = families
        if f.contains(c) { f.remove(c) } else { f.insert(c) }
        familiesText = f.isEmpty ? "-" : categories.filter { f.contains($0) }.joined(separator: ",")
    }

    private var zones: [Zone] {
        let pads = Zone.allCases.filter { $0.isPad }
        switch scope {
        case "A", "B", "C": return pads.filter { $0.rawValue.hasPrefix(scope) }
        case "selected": return [m.selectedZone]
        default: return pads + (includeControllers ? [.ribbonL, .ribbonR, .dBeam] : [])
        }
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 12) {
            Text(L("Composition aléatoire")).font(.system(size: 16, weight: .bold, design: .rounded))
            Text(L("Tire au sort le son des zones choisies (un son différent par zone). Les réglages des pads restent. Le résultat va dans le set en cours, jamais dans les mémoires du HPD-15 : « Enregistrer sous… » pour le garder."))
                .font(.system(size: 11)).foregroundColor(Theme.dim).fixedSize(horizontal: false, vertical: true)

            Text(L("ZONES")).font(.system(size: 10, weight: .bold)).foregroundColor(Theme.dim)
            Picker("", selection: $scope) {
                Text(L("Les 15 pads")).tag("all")
                Text(L("Rangée A")).tag("A")
                Text(L("Rangée B")).tag("B")
                Text(L("Rangée C")).tag("C")
                Text(Lf("Zone sélectionnée (%@)", m.selectedZone.rawValue)).tag("selected")
            }
            .pickerStyle(.radioGroup)
            .labelsHidden()
            Toggle(L("Avec les deux rubans et le D Beam"), isOn: $includeControllers)
                .disabled(scope != "all")
                .help(L("Ajoute au tirage les rubans gauche et droit et le D Beam (seulement avec « Les 15 pads »)."))

            Text(L("FAMILLES DE SONS")).font(.system(size: 10, weight: .bold)).foregroundColor(Theme.dim)
            LazyVGrid(columns: Array(repeating: GridItem(.flexible(), spacing: 5), count: 3), alignment: .leading, spacing: 5) {
                ForEach(categories, id: \.self) { c in
                    FilterChip(label: Theme.categoryLabel(c), on: families.contains(c), color: palette.color(c)) { toggle(c) }
                }
            }
            Text(Lf("%d sons possibles (le son « Off » n'est jamais tiré).", m.randomPool(families: families).count))
                .font(.system(size: 10)).foregroundColor(Theme.dim)

            HStack(spacing: 8) {
                Image(systemName: "lock.fill").foregroundColor(Theme.dim)
                Text(m.lockedZones.isEmpty
                     ? L("Aucune zone verrouillée (cadenas dans le panneau du pad).")
                     : Lf("Zones verrouillées : %@", Zone.allCases.filter { m.lockedZones.contains($0) }.map { $0.rawValue }.joined(separator: ", ")))
                    .font(.system(size: 11)).foregroundColor(Theme.dim).fixedSize(horizontal: false, vertical: true)
                Spacer(minLength: 0)
                if !m.lockedZones.isEmpty {
                    Button(L("Tout déverrouiller")) { m.lockedZones = [] }.buttonStyle(SoftButtonStyle())
                }
            }

            HStack(spacing: 8) {
                Button {
                    let n = m.composeRandom(zones: zones, families: families)
                    result = n == 0 ? L("Rien à changer : zones verrouillées, ou aucune famille choisie.")
                                    : Lf("%d zone(s) changée(s).", n)
                } label: {
                    Label(m.randomHistory.isEmpty ? L("Tirer au sort") : L("Encore"), systemImage: "die.face.5")
                }
                .buttonStyle(PrimaryButtonStyle())
                .keyboardShortcut(.defaultAction)
                Button { m.undoRandom(); result = L("Tirage annulé.") } label: {
                    Label(L("Annuler le dernier tirage"), systemImage: "arrow.uturn.backward")
                }
                .buttonStyle(SoftButtonStyle())
                .disabled(m.randomHistory.isEmpty)
                Spacer(minLength: 0)
            }
            if let r = result { Text(r).font(.system(size: 11)).foregroundColor(Theme.accent) }
        }
        .padding(16)
        .frame(width: 420)
        .disabled(m.busy)
    }
}
