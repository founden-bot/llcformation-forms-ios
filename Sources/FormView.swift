import SwiftUI

/// The answers of one form on the screen, and the screen the engine draws from them.
@MainActor
final class FormModel: ObservableObject {
    let form: String
    @Published private(set) var screen: FormScreen
    private(set) var kept: String

    init(_ entry: SavedForm) {
        form = entry.form
        kept = entry.kept
        screen = Engine.shared.describe(entry.form, entry.kept)
    }
    func answer(_ row: String, _ value: Any) {
        kept = Engine.shared.answer(form, kept, row, value)
        screen = Engine.shared.describe(form, kept)
    }
    /// The lines a keyboard can go to next, in their order on the screen.
    var typed: [String] { screen.sections.filter { $0.folded != true }.flatMap(\.rows).filter { $0.t == .text }.map(\.id) }
}

struct FormView: View {
    @EnvironmentObject private var store: FormStore
    @StateObject private var model: FormModel
    @Binding private var path: [Route]
    private let id: UUID
    @State private var problem: String?
    @State private var making = false
    @State private var picking: FormRow?
    @FocusState private var focus: String?

    init(entry: SavedForm, path: Binding<[Route]>) {
        id = entry.id
        _model = StateObject(wrappedValue: FormModel(entry))
        _path = path
    }

    private var number: String { Engine.shared.kind(model.form)?.named ?? "" }

    var body: some View {
        Form {
            ForEach(model.screen.sections) { section in
                if section.folded == true {
                    Section { DisclosureGroup(section.title) { ForEach(section.rows) { row($0) } }.font(.headline) }
                } else {
                    Section { ForEach(section.rows) { row($0, in: section) } } header: { if !section.title.isEmpty || section.note != nil { Heading(section.title, note: section.note) } }
                }
            }
            if !model.screen.next.isEmpty { Section { ForEach(model.screen.next, id: \.label) { NextLink(step: $0, from: model.form, path: $path) } } }
            if model.screen.can { finish }
        }
        .scrollDismissesKeyboard(.interactively)
        .navigationTitle("Form \(number)")
        .navigationBarTitleDisplayMode(.inline)
        .toolbar {
            ToolbarItemGroup(placement: .keyboard) {
                Spacer()
                Button("Next", action: next).disabled(focus == model.typed.last)
                Button("Done") { focus = nil }.bold()
            }
        }
        .sheet(item: $picking) { row in OptionList(row: row) { set(row.id, $0) } }
        .reads(form: model.form)
    }

    private var finish: some View {
        Section {
            Button(action: make) {
                HStack(spacing: 8) {
                    if making { ProgressView().tint(.white) }
                    Text("Make my \(number)").font(.headline)
                }
                .frame(maxWidth: .infinity, minHeight: 50)
            }
            .buttonStyle(.borderedProminent)
            .disabled(making)
            .listRowInsets(EdgeInsets())
            .listRowBackground(Color.clear)
        } footer: {
            VStack(alignment: .leading, spacing: 8) {
                if let problem { Text(problem).font(.subheadline).foregroundStyle(Color.primary) }
                else if !model.screen.blank.isEmpty { Text("Still empty: \(listed(model.screen.blank)). You can write these on the printed form.") }
                Text("Nothing you type leaves your iPhone.")
            }
            .padding(.top, 8)
        }
    }

    private func set(_ row: String, _ value: Any) {
        problem = nil
        model.answer(row, value)
        store.change(id, kept: model.kept, who: model.screen.who)
    }
    private func next() {
        let all = model.typed
        guard let now = focus, let i = all.firstIndex(of: now), i + 1 < all.count else { focus = nil; return }
        focus = all[i + 1]
    }
    private func make() {
        focus = nil
        making = true
        Task {
            let made = await Engine.shared.make(model.form, model.kept, nil)
            making = false
            guard let made else { problem = said("The form could not be made. Go back, check the answers and try again."); return }
            if let stop = made.problem { problem = stop; return }
            store.finish(id, made, signature: nil)
            path.append(.done(id))
        }
    }

    @ViewBuilder private func row(_ row: FormRow, in section: FormSection? = nil) -> some View {
        switch row.t {
        case .text: textRow(row)
        case .choice:
            if section?.title != row.label { Text(row.label).font(.subheadline.weight(.semibold)).listRowSeparator(.hidden, edges: .bottom) }
            ForEach(row.options ?? []) { option in
                Button { focus = nil; set(row.id, option.id) } label: { OptionLabel(option: option, on: option.id == row.value) }
                    .accessibilityAddTraits(option.id == row.value ? .isSelected : [])
            }
        case .pick:
            Button { focus = nil; picking = row } label: {
                HStack {
                    VStack(alignment: .leading, spacing: 3) {
                        Text(row.label).font(.subheadline).foregroundStyle(Color.secondary)
                        Text(row.options?.first { $0.id == row.value }?.name ?? said("Choose")).foregroundStyle(row.value?.isEmpty == false ? Color.primary : Brand.teal)
                    }
                    Spacer()
                    Image(systemName: "chevron.up.chevron.down").font(.footnote).foregroundStyle(Color(.tertiaryLabel))
                }
                .contentShape(Rectangle())
            }
            .accessibilityLabel(row.label)
        case .tick: Toggle(isOn: Binding(get: { row.on ?? false }, set: { focus = nil; set(row.id, $0) })) { Text(row.label).font(.subheadline) }
        case .day: DayRow(row: row) { focus = nil; set(row.id, $0) }
        case .note:
            VStack(alignment: .leading, spacing: 4) {
                if !row.label.isEmpty { Text(row.label).font(.headline) }
                if let text = row.text, !text.isEmpty { Text(text).font(.subheadline).foregroundStyle(row.label.isEmpty ? Color.primary : Color.secondary) }
            }
            .padding(.vertical, 2)
        case .button: Button(row.label, role: row.remove == true ? .destructive : nil) { focus = nil; set(row.id, true) }
        case .send: ShareLink(item: row.message ?? "") { Label(row.label, systemImage: "square.and.arrow.up") }
        }
    }

    private func textRow(_ row: FormRow) -> some View {
        VStack(alignment: .leading, spacing: 3) {
            Text(row.label).font(.subheadline).foregroundStyle(Color.secondary).accessibilityHidden(true)
            TextField(row.placeholder ?? "", text: Binding(get: { row.value ?? "" }, set: { if $0 != row.value { set(row.id, $0) } }), axis: row.tall == true ? .vertical : .horizontal)
                .lineLimit(row.tall == true ? 4...10 : 1...1)
                .focused($focus, equals: row.id)
                .keyboardType(keyboard(row.keys))
                .textContentType(content(row))
                .textInputAutocapitalization(row.keys == nil && row.tall != true ? .sentences : row.tall == true ? .sentences : .words)
                .autocorrectionDisabled(row.tall != true)
                .submitLabel(.next)
                .onSubmit(next)
                .accessibilityLabel(row.label)
            if let hint = row.hint { Text(hint).font(.footnote).foregroundStyle(Color.secondary) }
        }
        .contentShape(Rectangle())
        .onTapGesture { focus = row.id }
    }
    private func keyboard(_ keys: String?) -> UIKeyboardType {
        switch keys {
        case "number": return .numberPad
        case "money": return .decimalPad
        case "phone": return .phonePad
        default: return .default
        }
    }
    private func content(_ row: FormRow) -> UITextContentType? {
        if row.id == "address.street" || row.id == "mail.street" { return .streetAddressLine1 }
        if row.id == "phone" { return .telephoneNumber }
        return nil
    }
}

struct OptionLabel: View {
    let option: FormRow.Option
    let on: Bool

    var body: some View {
        HStack(spacing: 12) {
            Image(systemName: on ? "largecircle.fill.circle" : "circle").font(.title3).foregroundStyle(on ? Brand.teal : Color.secondary.opacity(0.6))
            VStack(alignment: .leading, spacing: 2) {
                Text(option.name).foregroundStyle(Color.primary)
                if let note = option.note { Text(note).font(.footnote).foregroundStyle(Color.secondary) }
            }
            Spacer(minLength: 0)
        }
        .contentShape(Rectangle())
    }
}

/// A long list of choices with a search field, such as the states.
struct OptionList: View {
    let row: FormRow
    let pick: (String) -> Void
    @Environment(\.dismiss) private var dismiss
    @State private var words = ""

    private var shown: [FormRow.Option] {
        let all = row.options ?? []
        return words.isEmpty ? all : all.filter { $0.name.localizedCaseInsensitiveContains(words) }
    }

    var body: some View {
        NavigationStack {
            let list = List(shown) { option in Button { pick(option.id); dismiss() } label: { OptionLabel(option: option, on: option.id == row.value) } }
                .navigationTitle(row.label)
                .navigationBarTitleDisplayMode(.inline)
                .toolbar { ToolbarItem(placement: .cancellationAction) { Button("Cancel") { dismiss() } } }
            if (row.options?.count ?? 0) > 12 { list.searchable(text: $words, placement: .navigationBarDrawer(displayMode: .always), prompt: "Search") } else { list }
        }
        .tint(Brand.teal)
    }
}

/// A day, empty until someone picks it.
struct DayRow: View {
    let row: FormRow
    let set: (String) -> Void

    private var day: Date? { row.value.flatMap { $0.isEmpty ? nil : Engine.isoDay.date(from: $0) } }

    var body: some View {
        VStack(alignment: .leading, spacing: 4) {
            if let day {
                DatePicker(selection: Binding(get: { day }, set: { set(Engine.today($0)) }), displayedComponents: .date) { Text(row.label).font(.subheadline) }
            } else {
                HStack {
                    Text(row.label).font(.subheadline)
                    Spacer()
                    Button("Choose") { set(row.id == "born" ? "1990-01-01" : Engine.today()) }.buttonStyle(.bordered)
                }
            }
            if let hint = row.hint { Text(hint).font(.footnote).foregroundStyle(Color.secondary) }
        }
    }
}

/// Where a form leads: a page of ours in Safari, or another form in the app.
struct NextLink: View {
    @EnvironmentObject private var store: FormStore
    let step: NextStep
    let from: String
    @Binding var path: [Route]

    var body: some View {
        VStack(alignment: .leading, spacing: 6) {
            if !step.text.isEmpty { Text(step.text).font(.subheadline) }
            if let page = step.path {
                Link(destination: Brand.page(page, from: from)) { Label(step.label, systemImage: "arrow.up.right.square").font(.subheadline.weight(.semibold)) }
            } else if let form = step.form {
                Button { path.append(.form(store.begin(form))) } label: { Label(step.label, systemImage: "doc.text").font(.subheadline.weight(.semibold)) }
            }
        }
        .buttonStyle(.borderless)
        .padding(.vertical, 2)
    }
}
