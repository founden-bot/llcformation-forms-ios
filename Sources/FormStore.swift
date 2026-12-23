import Foundation
import SwiftUI

/// A form someone is filling in or has made. The PDF is made again from its answers whenever it is opened.
struct SavedForm: Codable, Identifiable, Equatable {
    var id = UUID()
    var form: String
    /// The answers, as the engine writes them.
    var kept: String
    var who = ""
    var signature: Signature?
    /// Made into a PDF since its last change.
    var made = false
    /// Nothing is kept of a form nobody typed in.
    var touched = false
    var changed = Date()
}

/// The forms on this iPhone. They are kept in one file that iOS encrypts while the phone is locked and that no backup copies.
@MainActor
final class FormStore: ObservableObject {
    @Published private(set) var forms: [SavedForm] = []
    /// The PDFs made since the app was opened.
    private(set) var pdfs: [UUID: MadeForm] = [:]
    private let file: URL

    init() {
        let folder = FileManager.default.urls(for: .applicationSupportDirectory, in: .userDomainMask)[0]
        try? FileManager.default.createDirectory(at: folder, withIntermediateDirectories: true)
        file = folder.appendingPathComponent("forms.json")
        if !Launch.demo, let data = try? Data(contentsOf: file), let kept = try? JSONDecoder().decode([SavedForm].self, from: data) { forms = kept }
        try? FileManager.default.removeItem(at: Self.outbox)
    }

    var saved: [SavedForm] { forms.filter(\.touched).sorted { $0.changed > $1.changed } }
    var unfinished: [SavedForm] { saved.filter { !$0.made } }
    func entry(_ id: UUID) -> SavedForm? { forms.first { $0.id == id } }

    /// A new form, with answers of an earlier one when there are any.
    func begin(_ form: String, from kept: String? = nil) -> UUID {
        let entry = SavedForm(form: form, kept: kept ?? Engine.shared.start(form), touched: kept != nil)
        forms.append(entry)
        return entry.id
    }

    func change(_ id: UUID, kept: String, who: String) {
        edit(id) { $0.kept = kept; $0.who = who; $0.signature = nil; $0.made = false; $0.touched = true; $0.changed = Date() }
        pdfs[id] = nil
    }
    func finish(_ id: UUID, _ made: MadeForm, signature: Signature?) {
        pdfs[id] = made
        edit(id) { $0.made = true; $0.touched = true; $0.signature = signature }
    }
    /// A made form whose PDF is still to be written again.
    func restore(_ id: UUID, signature: Signature?) { edit(id) { $0.made = true; $0.signature = signature } }
    func remove(_ ids: [UUID]) {
        forms.removeAll { ids.contains($0.id) }
        ids.forEach { pdfs[$0] = nil }
        write()
    }

    private func edit(_ id: UUID, _ change: (inout SavedForm) -> Void) {
        guard let i = forms.firstIndex(where: { $0.id == id }) else { return }
        change(&forms[i])
        write()
    }
    private func write() {
        guard !Launch.demo, let data = try? JSONEncoder().encode(forms.filter(\.touched)) else { return }
        try? data.write(to: file, options: [.atomic, .completeFileProtection])
        var kept = URLResourceValues()
        kept.isExcludedFromBackup = true
        var url = file
        try? url.setResourceValues(kept)
    }

    private static let outbox = FileManager.default.temporaryDirectory.appendingPathComponent("forms", isDirectory: true)
    /// The PDF as a file, for the share sheet. Emptied each time the app opens.
    static func file(_ made: MadeForm, _ id: UUID) -> URL? {
        guard let pdf = made.pdf, let data = Data(base64Encoded: pdf) else { return nil }
        let folder = outbox.appendingPathComponent(id.uuidString, isDirectory: true)
        try? FileManager.default.createDirectory(at: folder, withIntermediateDirectories: true)
        let url = folder.appendingPathComponent(made.file)
        do { try data.write(to: url, options: [.atomic, .completeFileProtectionUnlessOpen]) } catch { return nil }
        return url
    }
}
