import SwiftUI

struct HomeView: View {
    @EnvironmentObject private var store: FormStore
    @Binding var path: [Route]

    var body: some View {
        List {
            if !store.unfinished.isEmpty {
                Section("Not finished") {
                    ForEach(store.unfinished.prefix(3)) { entry in
                        Button { path.append(.form(entry.id)) } label: { SavedRow(entry: entry) }
                    }
                }
            }
            ForEach(Engine.shared.groups) { group in
                Section {
                    ForEach(group.forms) { form in
                        Button { path.append(.form(store.begin(form.id))) } label: { FormCard(form: form) }
                            .accessibilityLabel(Text(verbatim: "\(String(localized: "Form \(form.named)")). \(form.title)"))
                    }
                    if group.forms.contains(where: { $0.id == "nec" }) {
                        ShareLink(item: Engine.shared.request("W-9")) { Label("Ask someone for their W-9", systemImage: "square.and.arrow.up") }
                    }
                } header: { Heading(group.title) }
            }
            Section { } footer: { Text("These are the IRS's own forms, filled in on your iPhone. LLCformation.cc is not a government agency and is not affiliated with the IRS.") }
        }
        .navigationTitle("Tax forms")
    }
}

/// A form as a small sheet of paper with its number, and what it is for.
struct FormCard: View {
    let form: FormKind

    var body: some View {
        HStack(spacing: 14) {
            Paper(number: form.number)
            VStack(alignment: .leading, spacing: 3) {
                Text("Form \(form.named)").font(.headline).foregroundStyle(Color.primary)
                Text(form.title).font(.subheadline).foregroundStyle(Color.secondary).fixedSize(horizontal: false, vertical: true)
            }
            Spacer(minLength: 0)
            Image(systemName: "chevron.right").font(.footnote.weight(.semibold)).foregroundStyle(Color(.tertiaryLabel))
        }
        .padding(.vertical, 6)
        .contentShape(Rectangle())
    }
}

struct Paper: View {
    let number: String

    var body: some View {
        VStack(spacing: 4) {
            Text(number).font(.system(size: number.count > 7 ? 8 : 12, weight: .heavy)).minimumScaleFactor(0.6).lineLimit(1).foregroundStyle(Brand.teal)
            ForEach(0..<3, id: \.self) { _ in Capsule().fill(Color.secondary.opacity(0.35)).frame(height: 2) }
        }
        .padding(.horizontal, 6)
        .frame(width: 46, height: 56)
        .background(RoundedRectangle(cornerRadius: 8).fill(Color(.systemBackground)))
        .overlay(RoundedRectangle(cornerRadius: 8).stroke(Color.secondary.opacity(0.35)))
        .accessibilityHidden(true)
    }
}

/// A section's heading, and the line that explains it.
struct Heading: View {
    let title: String
    var note: String?
    init(_ title: String, note: String? = nil) { self.title = title; self.note = note }

    var body: some View {
        VStack(alignment: .leading, spacing: 4) {
            if !title.isEmpty { Text(said(title)).font(.headline).foregroundStyle(Color.primary) }
            if let note { Text(note).font(.subheadline).foregroundStyle(Color.secondary) }
        }
        .textCase(nil)
        .padding(.bottom, 4)
    }
}

struct SavedRow: View {
    let entry: SavedForm

    var body: some View {
        let form = Engine.shared.kind(entry.form)
        HStack(spacing: 14) {
            Paper(number: form?.number ?? "")
            VStack(alignment: .leading, spacing: 3) {
                Text(entry.who.isEmpty ? String(localized: "Form \(form?.named ?? "")") : entry.who).font(.headline).foregroundStyle(Color.primary).lineLimit(2)
                Text(verbatim: "\(said(entry.made ? (entry.signature == nil ? "Ready" : "Signed") : "Not finished")) · \(entry.changed.formatted(date: .abbreviated, time: .omitted))").font(.subheadline).foregroundStyle(Color.secondary)
            }
            Spacer(minLength: 0)
            Image(systemName: "chevron.right").font(.footnote.weight(.semibold)).foregroundStyle(Color(.tertiaryLabel))
        }
        .padding(.vertical, 4)
        .contentShape(Rectangle())
    }
}

struct SavedView: View {
    @EnvironmentObject private var store: FormStore
    @Binding var path: [Route]

    var body: some View {
        List {
            if store.saved.isEmpty {
                VStack(alignment: .leading, spacing: 6) {
                    Text("No forms yet").font(.headline)
                    Text("A form you fill in stays here until you delete it, so you can send it again or change a line.").foregroundStyle(Color.secondary)
                }
                .padding(.vertical, 6)
            } else {
                Section {
                    ForEach(store.saved) { entry in
                        Button { path.append(entry.made ? .done(entry.id) : .form(entry.id)) } label: { SavedRow(entry: entry) }
                    }
                    .onDelete { rows in store.remove(rows.map { store.saved[$0].id }) }
                } footer: { Text("Kept on this iPhone only.") }
            }
        }
        .navigationTitle("Saved")
        .toolbar { if !store.saved.isEmpty { EditButton() } }
    }
}

extension View {
    /// A form that asks in English reads from the left, also on a phone set to a language that reads from the right.
    @ViewBuilder func reads(form: String) -> some View {
        if Engine.shared.kind(form)?.own == false { environment(\.layoutDirection, .leftToRight) } else { self }
    }
}
