import SwiftUI
import Combine
import Foundation
import Charts
import WidgetKit
import UniformTypeIdentifiers

// The simulator has no iCloud account, so it shows a demo budget instead.
#if targetEnvironment(simulator)
let useDemoData = !CommandLine.arguments.contains("--empty")
#else
let useDemoData = false
#endif

struct ContentView: View {
    @State var timer = Timer.publish(every: 60 * 5, on: .main, in: .common).autoconnect()
    @State var userConfig: UserConfig = UserConfig()
    @State var currentDay = Date().day
    @State var isImporting = false
    @State var isExporting = false
    @State var pendingImport: UserConfig? = nil
    @State var importFailed = false
    @State var selectedIndex: Int? = nil
    @FocusState var focusedLine: UUID?

    var body: some View {
        let expected = buildExpected(userConfig)

        NavigationStack {
            List {
                Section {
                    if expected.hasIncome && !expected.points.isEmpty {
                        Overview(expected: expected, currentDay: currentDay, selectedIndex: $selectedIndex)
                    }
                    else {
                        GetStarted()
                    }
                }
                .listRowBackground(Color.clear)
                .listRowSeparator(.hidden)
                .listRowInsets(EdgeInsets(top: 0, leading: 4, bottom: 8, trailing: 4))

                LinesSection(
                    title: "Income",
                    addLabel: "Add income",
                    lines: $userConfig.expectedIncomes,
                    focusedLine: $focusedLine
                )

                LinesSection(
                    title: "Expenses",
                    addLabel: "Add expense",
                    lines: $userConfig.expectedExpenses,
                    focusedLine: $focusedLine
                )

                Section {
                    HStack {
                        Text("Every month")
                        TextField("0", value: $userConfig.saveTarget, formatter: NumberFormatter())
                            .keyboardType(.numberPad)
                            .multilineTextAlignment(.trailing)
                            .monospacedDigit()
                    }
                    HStack {
                        Text("This month only")
                        TextField(
                            "",
                            text: $userConfig.saveTargetThisMonthRaw ?? "",
                            prompt: Text(String(userConfig.saveTarget))
                        )
                        .keyboardType(.numberPad)
                        .multilineTextAlignment(.trailing)
                        .monospacedDigit()
                    }
                } header: {
                    SectionTitle(title: "Savings")
                } footer: {
                    Text("Had an unplanned expense? Enter what you'll save this month instead. It resets on your next payday.")
                }
                .listRowBackground(platterColor)
            }
            .listStyle(.insetGrouped)
            .scrollContentBackground(.hidden)
            .contentMargins(.top, 8, for: .scrollContent)
            .background(deckColor)
            .scrollDismissesKeyboard(.interactively)
            .navigationTitle("Money Groove")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .topBarTrailing) {
                    Menu {
                        Button("Export budget…", systemImage: "square.and.arrow.up") {
                            isExporting = true
                        }
                        Button("Import budget…", systemImage: "square.and.arrow.down") {
                            isImporting = true
                        }
                    } label: {
                        Label("More", systemImage: "ellipsis")
                    }
                }
                ToolbarItemGroup(placement: .keyboard) {
                    Spacer()
                    Button("Done") {
                        UIApplication.shared.endEditing()
                    }
                    .fontWeight(.bold)
                }
            }
            .fileExporter(
                isPresented: $isExporting,
                document: JSONFile(userConfig),
                contentType: .json,
                defaultFilename: "money-groove.json",
                onCompletion: { _ in }
            )
        }
        .fileImporter(isPresented: $isImporting, allowedContentTypes: [.json]) { result in
            guard case .success(let url) = result else {
                return
            }
            let scoped = url.startAccessingSecurityScopedResource()
            defer {
                if scoped {
                    url.stopAccessingSecurityScopedResource()
                }
            }
            guard let imported = try? JSONDecoder().decode(UserConfig.self, from: Data(contentsOf: url)) else {
                importFailed = true
                return
            }
            if userConfig == UserConfig() {
                userConfig = imported
            }
            else {
                pendingImport = imported
            }
        }
        .confirmationDialog(
            "Replace your budget with the imported one?",
            isPresented: Binding(get: { pendingImport != nil }, set: { if !$0 { pendingImport = nil } }),
            titleVisibility: .visible
        ) {
            Button("Replace budget", role: .destructive) {
                if let pendingImport {
                    userConfig = pendingImport
                }
                pendingImport = nil
            }
            Button("Keep current budget", role: .cancel) {
                pendingImport = nil
            }
        }
        .alert("That file isn't a Money Groove budget", isPresented: $importFailed) {
            Button("OK") {}
        } message: {
            Text("Choose a file that was exported from Money Groove.")
        }
        .onAppear() {
            if useDemoData {
                userConfig = previewUserConfig
                currentDay = 6
                return
            }
            // Without an iCloud account, fall back to the copy the widget reads.
            let cloud = FileManager.default.ubiquityIdentityToken == nil ? nil : NSUbiquitousKeyValueStore.default.string(forKey: "userConfig")
            guard let s = cloud ?? userDefaults.string(forKey: "userConfig") else {
                return
            }
            do {
                userConfig = try JSONDecoder().decode(UserConfig.self, from: s.data(using: .utf8)!)
                if let saveTargetThisMonthEndTimestamp = userConfig.saveTargetThisMonthEndTimestamp {
                    if Date().timeIntervalSince1970 > saveTargetThisMonthEndTimestamp {
                        userConfig.saveTargetThisMonthRaw = ""
                        userConfig.saveTargetThisMonthEndTimestamp = nil
                    }
                }
            }
            catch {
                NSLog("error loading")
            }
        }
        .onChange(of: userConfig, initial: false) { old, new in
            do {
                if old != new {
                    let data = try JSONEncoder().encode(new)
                    let s = String(data: data, encoding: .utf8)!
                    NSUbiquitousKeyValueStore.default.set(s, forKey: "userConfig")
                    userDefaults.set(s, forKey: "userConfig")

                    if let _ = new.saveTargetThisMonth {
                        if new.saveTargetThisMonthEndTimestamp == nil {
                            let validIncomes = new.expectedIncomes.filter() { $0.isValid }

                            let startOfFinancialMonth = calculateStartOfFinancialMonth(validIncomes: validIncomes)
                            userConfig.saveTargetThisMonthEndTimestamp = Date().nextDay(startOfFinancialMonth).timeIntervalSince1970
                        }
                    }

                    WidgetCenter.shared.reloadAllTimelines()
                }
            }
            catch {
                NSLog("error storing")
            }
        }
        .onReceive(timer) { _ in
            currentDay = Date().day
        }
    }
}

/// The part you look at every day: what should be left, and the month around it.
struct Overview: View {
    var expected: Expected
    var currentDay: Int
    @Binding var selectedIndex: Int?

    var body: some View {
        let points = expected.points
        let todayIndex = points.first { $0.date == currentDay }?.id ?? 0
        let index = min(selectedIndex ?? todayIndex, points.count - 1)
        let point = points[index]
        let isToday = index == todayIndex

        VStack(alignment: .leading, spacing: 0) {
            Text(point.benchmark.formatted())
                .grooveNumber(size: 104)
                .foregroundStyle(isToday ? todayColor : sleeveColor)
                .contentTransition(.numericText(value: Double(point.benchmark)))
                .animation(.snappy(duration: 0.2), value: point.benchmark)

            Text(isToday ? "should be left today" : "should be left on the \(ordinal(point.date))")
                .font(.title3.weight(.semibold))
                .foregroundStyle(sleeveColor)

            Text(isToday ? todayDetail(points, todayIndex) : dayDetail(point, index - todayIndex))
                .font(.subheadline)
                .foregroundStyle(.secondary)
                .padding(.top, 2)

            MoneyGrooveChart(points: points, currentDay: currentDay, selectedIndex: $selectedIndex)
                .frame(height: 190)
                .padding(.top, 28)
        }
        .accessibilityElement(children: .contain)
    }

    func todayDetail(_ points: [ExpectedPoint], _ todayIndex: Int) -> String {
        if expected.perDay == 0 {
            return "Your expenses and savings add up to more than your income."
        }
        let perDay = "\(expected.perDay.formatted()) a day"
        if todayIndex + 1 < points.count {
            return "\(points[todayIndex + 1].benchmark.formatted()) tomorrow, at \(perDay)"
        }
        return "Payday tomorrow. You have \(perDay)."
    }

    func dayDetail(_ point: ExpectedPoint, _ daysFromToday: Int) -> String {
        func describe(_ lines: [ExpectedLine], _ verb: String) -> String? {
            if lines.isEmpty {
                return nil
            }
            let items = lines.map { "\($0.name.isEmpty ? "Unnamed" : $0.name) \($0.amount.formatted())" }
            return "\(items.joined(separator: ", ")) \(verb)"
        }
        let events = [describe(point.incomes, "comes in"), describe(point.expenses, "goes out")].compactMap { $0 }
        if !events.isEmpty {
            return events.joined(separator: ". ")
        }
        let days = abs(daysFromToday)
        let count = days == 1 ? "1 day" : "\(days) days"
        return daysFromToday > 0 ? "in \(count)" : "\(count) ago"
    }
}

struct GetStarted: View {
    var body: some View {
        VStack(alignment: .leading, spacing: 8) {
            Text("Start with your income")
                .font(.title.weight(.bold))
                .foregroundStyle(todayColor)
            Text("Add your salary and the bills you know are coming. Money Groove then shows what should be left in your account each day.")
                .foregroundStyle(.secondary)
        }
        .padding(.vertical, 24)
    }
}

struct SectionTitle: View {
    var title: String
    var total: Int? = nil

    var body: some View {
        HStack {
            Text(title)
            Spacer()
            if let total {
                Text(total.formatted()).monospacedDigit()
            }
        }
        .font(.headline)
        .foregroundStyle(sleeveColor)
        .textCase(nil)
    }
}

struct LinesSection: View {
    var title: String
    var addLabel: String
    @Binding var lines: [ExpectedLine]
    var focusedLine: FocusState<UUID?>.Binding

    var body: some View {
        Section {
            ForEach($lines) { $line in
                LineRow(line: $line, focusedLine: focusedLine)
            }
            .onDelete { lines.remove(atOffsets: $0) }

            Button {
                let line = ExpectedLine()
                lines.append(line)
                // The row has to exist before it can take focus
                DispatchQueue.main.async {
                    focusedLine.wrappedValue = line.id
                }
            } label: {
                Label(addLabel, systemImage: "plus")
            }
        } header: {
            SectionTitle(title: title, total: lines.filter { $0.isValid }.reduce(0) { $0 + $1.amount })
        }
        .listRowBackground(platterColor)
    }
}

struct LineRow: View {
    @Binding var line: ExpectedLine
    var focusedLine: FocusState<UUID?>.Binding

    var body: some View {
        // A line only counts once it has both an amount and a day, so point at
        // whichever one is missing as soon as the line has been started.
        let started = !(line.name.isEmpty && line.amountRaw.isEmpty && line.dateRaw.isEmpty)
        let amountMissing = started && Int(line.amountRaw) == nil
        let dayMissing = started && parseDate(line.dateRaw) == nil

        HStack(spacing: 12) {
            TextField("Name", text: $line.name)
                .focused(focusedLine, equals: line.id)

            TextField("", text: $line.amountRaw, prompt: Text("Amount").foregroundStyle(amountMissing ? Color.red : Color.secondary))
                .keyboardType(.numberPad)
                .multilineTextAlignment(.trailing)
                .monospacedDigit()
                .foregroundStyle(amountMissing ? Color.red : sleeveColor)

            HStack(spacing: 4) {
                Text("day")
                    .font(.footnote)
                    .foregroundStyle(dayMissing ? Color.red : Color.secondary)
                TextField("", text: $line.dateRaw, prompt: Text("–").foregroundStyle(dayMissing ? Color.red : Color.secondary))
                    .keyboardType(.numberPad)
                    .multilineTextAlignment(.trailing)
                    .monospacedDigit()
                    .foregroundStyle(dayMissing ? Color.red : sleeveColor)
                    .frame(width: 26)
            }
        }
        .alignmentGuide(.listRowSeparatorLeading) { _ in 0 }
    }
}

struct JSONFile: FileDocument {
    // tell the system we support only plain text
    static var readableContentTypes: [UTType] = [.json]
    static var writableContentTypes: [UTType] = [.json]

    // by default our document is empty
    var userConfig: UserConfig

    // a simple initializer that creates new, empty documents
    init(_ u: UserConfig) {
        userConfig = u
    }

    // this initializer loads data that has been saved previously
    init(configuration: ReadConfiguration) throws {
        if let data = configuration.file.regularFileContents {
            userConfig = try JSONDecoder().decode(UserConfig.self, from: data)
        }
        else {
            userConfig = UserConfig()
        }
    }

    // this will be called when the system wants to write our data to disk
    func fileWrapper(configuration: WriteConfiguration) throws -> FileWrapper {
        return FileWrapper(regularFileWithContents: try JSONEncoder().encode(userConfig))
    }
}

func ??<T>(lhs: Binding<Optional<T>>, rhs: T) -> Binding<T> {
    Binding(
        get: { lhs.wrappedValue ?? rhs },
        set: { lhs.wrappedValue = $0 }
    )
}


#Preview {
    ContentView(userConfig: previewUserConfig, currentDay: 6)
}
