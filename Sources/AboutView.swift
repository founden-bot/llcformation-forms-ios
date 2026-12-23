import SwiftUI

struct AboutView: View {
    @EnvironmentObject private var store: FormStore
    @State private var emptying = false

    /// The day the forms were last compared with irs.gov, in the phone's words. A date that ends in a stop of its own takes no second one.
    private static var checked: String {
        let day = (Engine.isoDay.date(from: "2026-12-23") ?? Date()).formatted(date: .long, time: .omitted)
        return day.hasSuffix(".") ? String(day.dropLast()) : day
    }

    var body: some View {
        List {
            Section { Text("Answer a few plain questions and get the IRS's own form, filled in and ready to sign. Free, with no account and no ads.") }
            Section {
                ForEach(Engine.shared.groups.flatMap(\.forms)) { form in
                    HStack { Text("Form \(form.named)"); Spacer(); Text(form.revision).foregroundStyle(Color.secondary) }
                }
            } header: { Heading("The forms in this app") } footer: { Text("Each is the current form from irs.gov, last checked on \(Self.checked). What goes on which line follows the IRS's own instructions for it.") }
            Section { Text("What you type and the forms you make stay on this iPhone. Nothing is sent to us, and they are left out of your backups.")
                Link("Privacy policy", destination: URL(string: "https://llcformation.cc/legal/privacy")!)
                if !store.saved.isEmpty { Button("Delete every saved form", role: .destructive) { emptying = true } }
            } header: { Heading("Your privacy") }
            Section { Text("LLCformation.cc is an independent website. It is not a government agency, is not affiliated with the IRS, and is not a law firm or an accountant. Nothing here is tax or legal advice. Check every line before you sign.") } header: { Heading("Good to know") }
            Section {
                Link("What a US LLC costs, state by state", destination: Brand.page(Engine.shared.guide, from: "about"))
                Link("More free forms and LLC documents", destination: Brand.page("/llc-documents", from: "about"))
                Link("Questions? Write to us", destination: Brand.page("/contact", from: "about"))
            } header: { Heading("LLCformation.cc") }
        }
        .navigationTitle("About")
        .confirmationDialog("Delete every saved form?", isPresented: $emptying, titleVisibility: .visible) {
            Button("Delete all", role: .destructive) { store.remove(store.saved.map(\.id)) }
        } message: { Text("They cannot be brought back.") }
    }
}
