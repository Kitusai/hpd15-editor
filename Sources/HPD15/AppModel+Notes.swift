import Foundation
import HPD15Core

/// Notes MIDI émises par les zones (écran « MIDI »). Tout reste dans le patch temporaire.
extension AppModel {
    /// Notes actuelles (128 = OFF), pour l'annulation et la bibliothèque de notes.
    var currentNotes: [Zone: Int] {
        var out: [Zone: Int] = [:]
        for z in Zone.allCases { if let s = image.zone(z) { out[z] = s.midiNoteRaw } }
        return out
    }

    /// Applique une affectation de notes ; seules les zones présentes dans `map` changent.
    func applyNotes(_ map: [Zone: Int]) {
        let before = currentNotes
        guard map.contains(where: { before[$0.key] != nil && before[$0.key] != $0.value }) else { return }
        noteHistory.append(before)
        for z in Zone.allCases { if let n = map[z] { setParam(.note, n, for: z) } }
    }

    /// Notes de la pédale et des Trig, qu'une affectation de gamme ne change pas.
    var keptNotes: Set<Int> { Set([Zone.pedal, .trig1, .trig2].compactMap { image.zone($0)?.midiNoteRaw }) }

    /// Remet les notes d'avant la dernière affectation.
    func undoNotes() {
        guard let before = noteHistory.popLast() else { return }
        for z in Zone.allCases { if let n = before[z] { setParam(.note, n, for: z) } }
    }
}

/// Courbe de vélocité de tout le set : elle agit aussi sur la vélocité envoyée en MIDI (vérifié le 2026-12-22).
extension AppModel {
    /// Zones qui ont une courbe : les 15 pads et les Trig.
    static let curveZones: [Zone] = NoteLayout.pads + [.trig1, .trig2]

    /// Courbes utilisées dans le set, sans doublon (une seule valeur si le set est homogène).
    var curvesInUse: [Int] { Array(Set(Self.curveZones.compactMap { image.zone($0)?.velocityCurve })).sorted() }

    func applyCurve(_ curve: Int) {
        guard curvesInUse != [curve] else { return }
        if curveBackup == nil {
            var before: [Zone: Int] = [:]
            for z in Self.curveZones { if let s = image.zone(z) { before[z] = s.velocityCurve } }
            curveBackup = before
        }
        for z in Self.curveZones { setParam(.velocityCurve, curve, for: z) }
    }

    func restoreCurves() {
        guard let before = curveBackup else { return }
        curveBackup = nil
        for z in Self.curveZones { if let c = before[z] { setParam(.velocityCurve, c, for: z) } }
    }
}

/// Position des rubans et du D Beam envoyée en contrôleurs MIDI, et vitesse du roulement.
/// Vérifié le 2026-12-22 : CC 81 (D Beam), 82 (ruban G), 83 (ruban D), émis dès qu'un des trois octets
/// Ctrl / Pitch / Mute Tx est actif ; pour le D Beam, il faut aussi son bouton [CONTROL].
extension AppModel {
    static func positionCC(_ z: Zone) -> Int { z == .dBeam ? 81 : z == .ribbonL ? 82 : 83 }

    private func controlBytes(_ z: Zone) -> [UInt8]? {
        image.zone(z).map { Array($0.raw[PatchMap.ZoneParam.ctrlTx..<(PatchMap.ZoneParam.ctrlTx + 3)]) }
    }

    func sendsPosition(_ z: Zone) -> Bool {
        guard let b = controlBytes(z), b.contains(where: { $0 != 0 }) else { return false }
        return z != .dBeam || image.byte(PatchMap.common + PatchMap.CommonParam.dBeamControl) == 1
    }

    /// Activation : réglages d'avant s'ils sont connus, sinon Pitch Tx (le seul essayé sur les trois commandes).
    /// Arrêt : [CONTROL] éteint pour le D Beam ; pour un ruban, les trois octets à zéro.
    func setSendsPosition(_ z: Zone, _ on: Bool) {
        guard let b = controlBytes(z) else { return }
        let offset = PatchMap.ZoneParam.ctrlTx
        if on {
            if !b.contains(where: { $0 != 0 }) { writeZone(z, offset: offset, bytes: controlBackup[z] ?? [0, 1, 0]) }
            if z == .dBeam { setCommon(PatchMap.CommonParam.dBeamControl, 1) }
        } else if z == .dBeam {
            setCommon(PatchMap.CommonParam.dBeamControl, 0)
        } else {
            controlBackup[z] = b
            writeZone(z, offset: offset, bytes: [0, 0, 0])
        }
    }

    var rollSpeed: Int? { image.byte(PatchMap.common + PatchMap.CommonParam.rollSpeed).map { Int($0) } }
}

/// Correspondance zones → notes enregistrée dans un fichier `.hpdnotes` (JSON), applicable à n'importe quel set.
struct StoredNotes: Codable, Identifiable, Equatable {
    var formatVersion = 1
    var id = UUID()
    var name: String
    var created = Date()
    /// Nom de zone (« A1 », « D BEAM »…) → numéro de note MIDI (128 = OFF).
    var notes: [String: Int]

    var map: [Zone: Int] {
        var out: [Zone: Int] = [:]
        for (k, n) in notes { if let z = Zone(rawValue: k), (0...128).contains(n) { out[z] = n } }
        return out
    }
}

/// Fichiers de notes, rangés dans le dossier de la bibliothèque de sets.
@MainActor
final class NotesStore: ObservableObject {
    struct Entry: Identifiable, Equatable {
        var url: URL
        var item: StoredNotes
        var id: String { url.path }
    }

    static let fileExtension = "hpdnotes"
    @Published var entries: [Entry] = []
    private let fm = FileManager.default

    func reload(_ folder: URL) {
        let dec = JSONDecoder()
        dec.dateDecodingStrategy = .iso8601
        let urls = (try? fm.contentsOfDirectory(at: folder, includingPropertiesForKeys: nil)) ?? []
        entries = urls.filter { $0.pathExtension.lowercased() == Self.fileExtension }.compactMap { u in
            guard let d = try? Data(contentsOf: u), let i = try? dec.decode(StoredNotes.self, from: d) else { return nil }
            return Entry(url: u, item: i)
        }
        .sorted { $0.item.name.localizedCaseInsensitiveCompare($1.item.name) == .orderedAscending }
    }

    /// Nouveau fichier ; si le nom est pris, un numéro est ajouté (rien n'est écrasé).
    func save(name: String, notes: [Zone: Int], in folder: URL) throws {
        let trimmed = name.trimmingCharacters(in: .whitespaces)
        let title = trimmed.isEmpty ? L("Sans titre") : trimmed
        let base = title.components(separatedBy: CharacterSet(charactersIn: "/:\\?*\"<>|")).joined(separator: "-")
        var shown = title
        var url = folder.appendingPathComponent(base).appendingPathExtension(Self.fileExtension)
        var i = 2
        while fm.fileExists(atPath: url.path) {
            shown = "\(title) \(i)"
            url = folder.appendingPathComponent("\(base) \(i)").appendingPathExtension(Self.fileExtension)
            i += 1
        }
        var raw: [String: Int] = [:]
        for (z, n) in notes { raw[z.rawValue] = n }
        let enc = JSONEncoder()
        enc.outputFormatting = [.prettyPrinted, .sortedKeys]
        enc.dateEncodingStrategy = .iso8601
        try enc.encode(StoredNotes(name: shown, notes: raw)).write(to: url, options: .atomic)
        reload(folder)
    }

    func trash(_ e: Entry, in folder: URL) throws {
        try fm.trashItem(at: e.url, resultingItemURL: nil)
        reload(folder)
    }
}
