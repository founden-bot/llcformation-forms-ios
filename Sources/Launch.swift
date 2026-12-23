import CoreGraphics
import Foundation

/// Launch arguments used to take the App Store screenshots with made-up people: -demo -tab saved -open w9 -done w9 -signed -signing
enum Launch {
    static let args = ProcessInfo.processInfo.arguments
    private static func value(_ flag: String) -> String? {
        guard let i = args.firstIndex(of: flag), i + 1 < args.count else { return nil }
        return args[i + 1]
    }
    static var demo: Bool { args.contains("-demo") }
    static var signing: Bool { args.contains("-signing") }
    static var tab: AppTab {
        switch value("-tab") {
        case "saved": return .saved
        case "about": return .about
        default: return .forms
        }
    }

    @MainActor static func path(in store: FormStore) -> [Route] {
        guard demo else { return [] }
        if tab == .saved { for form in ["w9", "nec", "f2553"] { _ = sample(form, in: store, finished: true) } }
        if let form = value("-open") { return [.form(sample(form, in: store, finished: false))] }
        if let form = value("-done") { return [.done(sample(form, in: store, finished: true))] }
        return []
    }
    @MainActor private static func sample(_ form: String, in store: FormStore, finished: Bool) -> UUID {
        var kept = Engine.shared.start(form)
        for (row, value) in samples[form] ?? [] { kept = Engine.shared.answer(form, kept, row, value) }
        let id = store.begin(form, from: kept)
        store.change(id, kept: kept, who: Engine.shared.describe(form, kept).who)
        if finished { store.restore(id, signature: args.contains("-signed") && form == "w9" ? Signature(ink: .init(strokes: ink.map { $0.flatMap { [Double($0.x), Double($0.y)] } }), date: SignView.usDay(Date())) : nil) }
        return id
    }

    /// A drawn line that looks like a signature, for the pictures.
    static let ink: [[CGPoint]] = {
        var name: [CGPoint] = []
        for i in 0...60 {
            let t = Double(i) / 60
            let x: Double = 60 + 200 * t + 14 * sin(t * 26)
            let y: Double = 88 - 34 * sin(t * 21) * (1 - 0.55 * t) - 10 * cos(t * 9)
            name.append(CGPoint(x: x, y: y))
        }
        let under = [CGPoint(x: 74, y: 112), CGPoint(x: 140, y: 106), CGPoint(x: 210, y: 104), CGPoint(x: 286, y: 98)]
        return [name, under]
    }()
    private static let samples: [String: [(String, Any)]] = [
        "w9": [("kind", "single"), ("name", "Jordan Avery"), ("secondName", "Avery Design Studio LLC"), ("number", "000-12-3456"), ("address.street", "100 Main Street"), ("address.suite", "Suite 4"), ("address.city", "Austin"), ("address.region", "TX"), ("address.postal", "78701")],
        "nec": [("amount", "12500"), ("owner", "Jordan Avery"), ("name", "Avery Design Studio LLC"), ("ein", "00-1234567"), ("address.street", "100 Main Street"), ("address.city", "Austin"), ("address.region", "TX"), ("address.postal", "78701"), ("phone", "512-555-0100"), ("person", "Sam Rivera"), ("personAddress.street", "9 Hill Road"), ("personAddress.city", "Denver"), ("personAddress.region", "CO"), ("personAddress.postal", "80202"), ("number", "000-65-4321")],
        "f2553": [("from", "2027"), ("startedOn", "2025-06-10"), ("name", "Avery Design Studio LLC"), ("ein", "00-1234567"), ("street", "100 Main Street"), ("city", "Austin"), ("office", "Texas"), ("postal", "78701"), ("officer", "Jordan Avery"), ("phone", "512-555-0100"), ("owners.0.name", "Jordan Avery"), ("owners.0.street", "100 Main Street"), ("owners.0.place", "Austin, TX 78701"), ("owners.0.share", "100"), ("owners.0.since", "2025-06-10")],
        "w8ben": [("name", "Ana Costa"), ("citizenship", "Portugal"), ("address.street", "12 Rua Nova"), ("address.city", "Porto"), ("address.postal", "4000-123"), ("address.country", "Portugal"), ("homeNumber", "000 000 000")],
        "ss4": [("name", "Costa Trading LLC"), ("state", "Wyoming"), ("startedOn", "2026-12-01"), ("party.name", "Ana Costa"), ("phone", "+351 21 555 0100"), ("fax", "+1 307 555 0100"), ("mail.street", "12 Rua Nova"), ("mail.city", "Porto"), ("mail.country", "Portugal"), ("place", "Porto, Portugal"), ("activity", "retail"), ("sells", "Ceramics sold online")],
    ]
}
