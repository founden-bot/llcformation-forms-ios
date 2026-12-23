import Foundation
@preconcurrency import JavaScriptCore

/// A phrase in the phone's language, by its English (Resources/<language>.lproj, written by the site's scripts/build-forms-app.mjs).
func said(_ english: String) -> String { NSLocalizedString(english, comment: "") }
/// Several phrases in one line, with the comma of the phone's language.
func listed(_ items: [String]) -> String {
    let language = Bundle.main.preferredLocalizations.first ?? "en"
    return items.joined(separator: language == "ja" || language.hasPrefix("zh") ? "、" : language == "ar" || language == "ur" ? "، " : ", ")
}

/// One line of a form's screen, as the engine describes it (Resources/engine.js).
struct FormRow: Codable, Identifiable, Equatable {
    struct Option: Codable, Identifiable, Equatable { var id: String; var name: String; var note: String? }
    enum Kind: String, Codable { case text, choice, pick, tick, day, note, button, send }
    var t: Kind
    var id: String
    var label: String
    var value: String?
    var hint: String?
    var placeholder: String?
    var keys: String?
    var tall: Bool?
    var options: [Option]?
    var on: Bool?
    var text: String?
    var remove: Bool?
    var message: String?
}

struct FormSection: Codable, Identifiable, Equatable {
    var id: String
    var title: String
    var note: String?
    var rows: [FormRow]
    var folded: Bool?
}

/// Where a finished or refused form leads: a page of llcformation.cc, or another form in the app.
struct NextStep: Codable, Equatable {
    var text: String
    var label: String
    var path: String?
    var form: String?
}

struct FormScreen: Codable, Equatable {
    var sections: [FormSection]
    var can: Bool
    var blank: [String]
    var who: String
    var next: [NextStep]
}

struct MadeForm: Codable {
    var file: String
    var pdf: String?
    var problem: String?
    /// Lines the PDF leaves empty.
    var blank: [String]
    var steps: [String]
    var next: [NextStep]
    var signed: Bool
}

struct FormKind: Codable, Identifiable, Hashable {
    var id: String
    var number: String
    var title: String
    var revision: String
    var file: String
    /// It asks its questions in the phone's language; the others ask in English.
    var own: Bool
    /// The number inside a phrase: a mark in front keeps "1099-NEC" from turning into "NEC-1099" between words that read from the right.
    var named: String { said("Tax forms").first.map { $0 >= "\u{0590}" && $0 <= "\u{08FF}" } == true ? "\u{200E}" + number : number }
}
struct FormGroup: Codable, Identifiable { var title: String; var forms: [FormKind]; var id: String { title } }

struct Signature: Codable, Equatable {
    struct Ink: Codable, Equatable { var strokes: [[Double]] }
    var ink: Ink
    var date: String
}

/// Runs the site's own form fillers on the phone. Nothing here, or in the script it runs, reaches the network.
final class Engine: @unchecked Sendable {
    static let shared = Engine(resources: Bundle.main.resourceURL ?? URL(fileURLWithPath: "/"))

    private let queue = DispatchQueue(label: "cc.llcformation.forms.engine", qos: .userInitiated)
    private let context: JSContext

    /// The language of the app's own screens, which the forms then speak too.
    init(resources: URL, language: String = Bundle.main.preferredLocalizations.first ?? "en") {
        context = JSContext()
        let readForm: @convention(block) (String) -> String = { path in
            let name = (path as NSString).lastPathComponent
            let places = [resources.appendingPathComponent("Forms/\(name)"), resources.appendingPathComponent(name)]
            return places.lazy.compactMap { try? Data(contentsOf: $0) }.first?.base64EncodedString() ?? ""
        }
        context.setObject(readForm, forKeyedSubscript: "readForm" as NSString)
        if let script = try? String(contentsOf: resources.appendingPathComponent("engine.js"), encoding: .utf8) {
            context.evaluateScript(script)
            // A promise is settled by the time the call into the script returns, so its answer waits here.
            context.objectForKeyedSubscript("FormsApp")?.forProperty("engine")?.invokeMethod("language", withArguments: [language])
            context.evaluateScript("var made=null,failed=null;function makeForm(f,k,s,t){made=failed=null;FormsApp.engine.make(f,k,s,t).then(function(r){made=r},function(e){failed=String(e)})}")
        }
    }

    static func today(_ now: Date = Date()) -> String { isoDay.string(from: now) }
    static let isoDay: DateFormatter = {
        let f = DateFormatter()
        f.calendar = Calendar(identifier: .gregorian)
        f.locale = Locale(identifier: "en_US_POSIX")
        f.dateFormat = "yyyy-MM-dd"
        return f
    }()

    private func ask(_ name: String, _ arguments: [Any]) -> String {
        queue.sync { context.objectForKeyedSubscript("FormsApp")?.forProperty("engine")?.invokeMethod(name, withArguments: arguments)?.toString() ?? "" }
    }
    private static func read<T: Decodable>(_ json: String) -> T? { try? JSONDecoder().decode(T.self, from: Data(json.utf8)) }

    lazy var groups: [FormGroup] = Self.read(ask("forms", [])) ?? []
    func kind(_ id: String) -> FormKind? { groups.flatMap(\.forms).first { $0.id == id } }
    func start(_ form: String) -> String { ask("start", [form, Self.today()]) }
    func describe(_ form: String, _ kept: String) -> FormScreen { Self.read(ask("describe", [form, kept, Self.today()])) ?? FormScreen(sections: [], can: false, blank: [], who: "", next: []) }
    func answer(_ form: String, _ kept: String, _ row: String, _ value: Any) -> String { ask("answer", [form, kept, row, value, Self.today()]) }
    func request(_ form: String) -> String { ask("ask", [form]) }
    /// The page about what a US LLC costs, in the phone's language.
    lazy var guide: String = { let page = ask("guide", []); return page.isEmpty ? "/" : page }()

    /// Writes the PDF. Takes a second or so on an older phone, so it is never asked for on the main thread.
    func make(_ form: String, _ kept: String, _ signature: Signature?) async -> MadeForm? {
        let signed = signature.flatMap { try? JSONEncoder().encode($0) }.map { String(decoding: $0, as: UTF8.self) } ?? ""
        return await withCheckedContinuation { done in
            queue.async { [context] in
                context.objectForKeyedSubscript("makeForm")?.call(withArguments: [form, kept, signed, Self.today()])
                let made = context.objectForKeyedSubscript("made")
                done.resume(returning: made?.isString == true ? Self.read(made?.toString() ?? "") : nil)
            }
        }
    }
    /// What the script threw last, for the tests.
    var failure: String? { queue.sync { context.objectForKeyedSubscript("failed")?.toString() ?? context.exception?.toString() } }
}
