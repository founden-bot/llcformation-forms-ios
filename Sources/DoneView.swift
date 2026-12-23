import PDFKit
import StoreKit
import SwiftUI

/// The finished form: how it looks, what to do with it, and what comes next.
struct DoneView: View {
    @EnvironmentObject private var store: FormStore
    @Environment(\.requestReview) private var requestReview
    @AppStorage("askedForReview") private var askedForReview = false
    let id: UUID
    @Binding var path: [Route]
    @State private var made: MadeForm?
    @State private var file: URL?
    @State private var page: UIImage?
    @State private var failed = false
    @State private var signing = false
    @State private var reading = false
    @State private var used = false

    private var entry: SavedForm? { store.entry(id) }
    private var number: String { Engine.shared.kind(entry?.form ?? "")?.named ?? "" }

    var body: some View {
        List {
            if let made {
                Section {
                    Button { reading = true } label: { preview }.buttonStyle(.plain).accessibilityLabel("Read the whole form")
                }
                .listRowInsets(EdgeInsets(top: 12, leading: 12, bottom: 12, trailing: 12))
                Section { actions(made) }
                Section {
                    ForEach(Array(made.steps.enumerated()), id: \.offset) { i, step in
                        HStack(alignment: .firstTextBaseline, spacing: 12) {
                            Text(verbatim: "\(i + 1)").font(.subheadline.monospacedDigit().weight(.semibold)).foregroundStyle(Color.secondary)
                            Text(step).font(.subheadline).textSelection(.enabled)
                        }
                        .padding(.vertical, 2)
                    }
                } header: { Heading("What to do now") }
                if entry?.form == "nec" { Section { Button { again() } label: { Label("Make one for the next person", systemImage: "person.badge.plus") } } }
                if !made.next.isEmpty { Section { ForEach(made.next, id: \.label) { NextLink(step: $0, from: "\(entry?.form ?? "")-done", path: $path) } } header: { Heading("Next") } }
            } else if failed {
                Text("The form could not be made. Go back, check the answers and try again.")
            } else {
                HStack { Spacer(); ProgressView(); Spacer() }
            }
        }
        .reads(form: entry?.form ?? "")
        .navigationTitle("Your \(number)")
        .navigationBarTitleDisplayMode(.inline)
        .task(id: entry?.signature) { await load() }
        .fullScreenCover(isPresented: $signing) { SignView { sign($0) }.tint(Brand.teal) }
        .sheet(isPresented: $reading) { if let made { PDFSheet(made: made, title: String(localized: "Form \(number)")).tint(Brand.teal) } }
        .onAppear { if Launch.signing { signing = true } }
        .onDisappear(perform: praise)
    }

    @ViewBuilder private var preview: some View {
        if let page {
            Image(uiImage: page).resizable().scaledToFit().frame(maxWidth: .infinity).clipShape(RoundedRectangle(cornerRadius: 6)).overlay(RoundedRectangle(cornerRadius: 6).stroke(Color.secondary.opacity(0.3)))
        } else { ProgressView().frame(maxWidth: .infinity, minHeight: 200) }
    }

    @ViewBuilder private func actions(_ made: MadeForm) -> some View {
        if entry?.form == "w9", entry?.signature == nil {
            Button { signing = true } label: { Label("Sign it here", systemImage: "signature").font(.headline) }
                .disabled(!made.blank.isEmpty)
            if !made.blank.isEmpty { Text("To sign it here, first fill in \(listed(made.blank)).").font(.footnote).foregroundStyle(Color.secondary) }
        }
        if let file {
            ShareLink(item: file) { Label("Send the PDF", systemImage: "square.and.arrow.up").font(.headline) }
                .simultaneousGesture(TapGesture().onEnded { used = true })
        }
        Button { printForm(made); used = true } label: { Label("Print it", systemImage: "printer") }
        Button { path = path.filter { $0 != .form(id) && $0 != .done(id) } + [.form(id)] } label: { Label("Change an answer", systemImage: "pencil") }
    }

    private func load() async {
        guard let entry else { return }
        var done = store.pdfs[id]
        if done == nil || done?.signed != (entry.signature != nil) { done = await Engine.shared.make(entry.form, entry.kept, entry.signature) }
        guard let done, let pdf = done.pdf, let data = Data(base64Encoded: pdf) else { failed = true; return }
        store.finish(id, done, signature: entry.signature)
        file = FormStore.file(done, id)
        made = done
        page = await Task.detached(priority: .userInitiated) { PDFDocument(data: data)?.page(at: 0)?.thumbnail(of: CGSize(width: 1224, height: 1584), for: .mediaBox) }.value
    }
    private func sign(_ signature: Signature) {
        guard let entry else { return }
        Task {
            guard let signed = await Engine.shared.make(entry.form, entry.kept, signature), signed.problem == nil else { failed = true; return }
            store.finish(id, signed, signature: signature)
        }
    }
    private func again() {
        guard let entry else { return }
        path.append(.form(store.begin(entry.form, from: Engine.shared.answer(entry.form, entry.kept, "next", true))))
    }
    private func printForm(_ made: MadeForm) {
        guard let pdf = made.pdf, let data = Data(base64Encoded: pdf) else { return }
        let printer = UIPrintInteractionController.shared
        let info = UIPrintInfo.printInfo()
        info.jobName = made.file
        info.outputType = .grayscale
        printer.printInfo = info
        printer.printingItem = data
        printer.present(animated: true)
    }
    /// Asks for a rating once, when someone leaves a form they sent, saved or printed.
    private func praise() {
        guard used, !askedForReview else { return }
        askedForReview = true
        requestReview()
    }
}

struct PDFSheet: View {
    let made: MadeForm
    let title: String
    @Environment(\.dismiss) private var dismiss

    var body: some View {
        NavigationStack {
            PDFPages(data: Data(base64Encoded: made.pdf ?? "") ?? Data())
                .ignoresSafeArea(edges: .bottom)
                .navigationTitle(title)
                .navigationBarTitleDisplayMode(.inline)
                .toolbar { ToolbarItem(placement: .confirmationAction) { Button("Done") { dismiss() } } }
        }
    }
}

struct PDFPages: UIViewRepresentable {
    let data: Data
    func makeUIView(context: Context) -> PDFView {
        let view = PDFView()
        view.autoScales = true
        view.displayMode = .singlePageContinuous
        view.document = PDFDocument(data: data)
        return view
    }
    func updateUIView(_ view: PDFView, context: Context) {}
}

/// Part II of the W-9 in the IRS's own words, and a finger to sign it with.
struct SignView: View {
    let done: (Signature) -> Void
    @Environment(\.dismiss) private var dismiss
    @State private var strokes: [[CGPoint]] = Launch.signing ? Launch.ink : []

    private static let certify = [
        "The number shown on this form is my correct taxpayer identification number (or I am waiting for a number to be issued to me); and",
        "I am not subject to backup withholding because (a) I am exempt from backup withholding, or (b) I have not been notified by the Internal Revenue Service (IRS) that I am subject to backup withholding as a result of a failure to report all interest or dividends, or (c) the IRS has notified me that I am no longer subject to backup withholding; and",
        "I am a U.S. citizen or other U.S. person (defined below); and",
        "The FATCA code(s) entered on this form (if any) indicating that I am exempt from FATCA reporting is correct.",
    ]
    /// Something is written: the length of the lines, since how many points a stroke has depends on the phone.
    private var drawn: Bool { strokes.reduce(0.0) { sum, s in sum + zip(s, s.dropFirst()).reduce(0.0) { $0 + hypot($1.1.x - $1.0.x, $1.1.y - $1.0.y) } } > 40 }

    var body: some View {
        NavigationStack {
            VStack(spacing: 0) {
                ScrollView {
                    VStack(alignment: .leading, spacing: 10) {
                        Text("Under penalties of perjury, I certify that:").font(.headline)
                        ForEach(Array(Self.certify.enumerated()), id: \.offset) { i, line in
                            HStack(alignment: .firstTextBaseline, spacing: 8) {
                                Text(verbatim: "\(i + 1).")
                                VStack(alignment: .leading, spacing: 4) {
                                    Text(said(line))
                                    // What is signed is the form's own English: it stands under the IRS's translation of it.
                                    if said(line) != line { Text(line).font(.footnote).foregroundStyle(Color.secondary) }
                                }
                            }.font(.subheadline)
                        }
                        Text("Has the IRS told you that you are subject to backup withholding? Then print the form, cross out item 2 and sign it with a pen.").font(.footnote).foregroundStyle(Color.secondary)
                    }
                    .frame(maxWidth: .infinity, alignment: .leading)
                    .padding()
                }
                VStack(spacing: 12) {
                    pad
                    HStack {
                        Text("Date: \(Self.usDay(Date()))").font(.subheadline).foregroundStyle(Color.secondary)
                        Spacer()
                        Button("Clear") { strokes = [] }.disabled(strokes.isEmpty)
                    }
                    Button { done(signature); dismiss() } label: { Text("Sign the form").font(.headline).frame(maxWidth: .infinity, minHeight: 50) }
                        .buttonStyle(.borderedProminent)
                        .disabled(!drawn)
                }
                .padding()
                .background(Color(.secondarySystemBackground))
            }
            .navigationTitle("Sign your W-9")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar { ToolbarItem(placement: .cancellationAction) { Button("Cancel") { dismiss() } } }
        }
    }

    private var pad: some View {
        ZStack(alignment: .bottom) {
            RoundedRectangle(cornerRadius: 12).fill(Color.white)
            RoundedRectangle(cornerRadius: 12).stroke(Color.secondary.opacity(0.4))
            Rectangle().fill(Color.gray.opacity(0.5)).frame(height: 1).padding(.horizontal, 24).padding(.bottom, 40)
            if strokes.isEmpty { Text("Sign with your finger").font(.subheadline).foregroundStyle(Color.gray).padding(.bottom, 14) }
            Canvas { context, _ in
                for stroke in strokes {
                    var line = Path()
                    guard let first = stroke.first else { continue }
                    line.move(to: first)
                    if stroke.count == 1 { line.addLine(to: CGPoint(x: first.x + 0.5, y: first.y)) }
                    for (a, b) in zip(stroke.dropFirst(), stroke.dropFirst(2)) { line.addQuadCurve(to: CGPoint(x: (a.x + b.x) / 2, y: (a.y + b.y) / 2), control: a) }
                    if let last = stroke.last { line.addLine(to: last) }
                    context.stroke(line, with: .color(Color(red: 0.05, green: 0.1, blue: 0.35)), style: StrokeStyle(lineWidth: 3, lineCap: .round, lineJoin: .round))
                }
            }
            .accessibilityLabel("Signature")
        }
        .frame(height: 170)
        .contentShape(Rectangle())
        .gesture(DragGesture(minimumDistance: 0)
            .onChanged { move in
                if move.translation == .zero || strokes.isEmpty { strokes.append([move.location]) } else { strokes[strokes.count - 1].append(move.location) }
            })
    }

    private var signature: Signature { Signature(ink: .init(strokes: strokes.map { $0.flatMap { [Double($0.x), Double($0.y)] } }), date: Self.usDay(Date())) }
    static func usDay(_ day: Date) -> String {
        let f = DateFormatter()
        f.calendar = Calendar(identifier: .gregorian)
        f.locale = Locale(identifier: "en_US_POSIX")
        f.dateFormat = "MM/dd/yyyy"
        return f.string(from: day)
    }
}
