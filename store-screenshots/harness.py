"""Temporarily patches the app so the simulator can show the states used in the
App Store screenshots: a mock Home Screen with the real widget views
(--store-home), a preselected chart bar (--store-scrub <index>) and the budget
form without the overview (--store-form).

Run by generate.sh, which backs up and restores the two files this rewrites."""
import pathlib

root = pathlib.Path('.')
widget = (root / 'MoneyGrooveWidget/MoneyGrooveWidget.swift').read_text()
start = widget.index('struct MoneyGrooveWidgetEntryView : View {')
end = widget.index('struct MoneyGrooveWidget: Widget {')
entry_view = widget[start:end]
old = '''    var entry: Provider.Entry
    @Environment(\\.widgetFamily) var family
'''
assert old in entry_view
entry_view = entry_view.replace(old, '''    var entry: SimpleEntry
    var family: WidgetFamily
''')

app = '''import SwiftUI
import WidgetKit

@main
struct MoneyGrooveApp: App {
    var body: some Scene {
        WindowGroup {
            Group {
                if CommandLine.arguments.contains("--store-home") {
                    StoreHomeScreen()
                }
                else if let i = CommandLine.arguments.firstIndex(of: "--store-scrub") {
                    ContentView(selectedIndex: Int(CommandLine.arguments[i + 1]))
                }
                else {
                    ContentView()
                }
            }
            .preferredColorScheme(.dark)
        }
    }
}

struct SimpleEntry {
    var date: Date
    let userConfig: UserConfig?
}

struct StoreHomeScreen: View {
    @Environment(\\.horizontalSizeClass) var sizeClass
    let entry = SimpleEntry(
        date: Calendar.current.date(from: DateComponents(year: 2027, month: 1, day: 6, hour: 9))!,
        userConfig: previewUserConfig
    )
    let tile: CGFloat = 164
    let gap: CGFloat = 22
    let shape = RoundedRectangle(cornerRadius: 28, style: .continuous)

    var body: some View {
        ZStack(alignment: .top) {
            Wallpaper().ignoresSafeArea()
            VStack(alignment: .leading, spacing: gap) {
                HStack(spacing: gap) {
                    BankWidget()
                        .frame(width: tile, height: tile)
                        .clipShape(shape)
                    widget(.systemSmall, width: tile)
                }
                widget(.systemMedium, width: tile * 2 + gap)
            }
            .padding(.top, 24)
            .padding(.horizontal, 26)
            .frame(maxWidth: .infinity, alignment: sizeClass == .regular ? .leading : .center)
        }
    }

    func widget(_ family: WidgetFamily, width: CGFloat) -> some View {
        MoneyGrooveWidgetEntryView(entry: entry, family: family)
            .environment(\\.colorScheme, .dark)
            .padding(16)
            .frame(width: width, height: tile)
            .background(deckColor)
            .clipShape(shape)
    }
}

struct BankWidget: View {
    let blue = Color(red: 0.24, green: 0.52, blue: 0.96)

    var body: some View {
        VStack(spacing: 0) {
            Text("MyBank")
                .font(.system(size: 17, weight: .medium))
                .frame(maxWidth: .infinity)
                .padding(.vertical, 7)
                .background(blue)
            Spacer(minLength: 0)
            Text(11248.formatted())
                .font(.system(size: 30, weight: .regular))
                .monospacedDigit()
            Spacer(minLength: 0)
            Text("Balance")
                .font(.system(size: 17, weight: .medium))
                .frame(maxWidth: .infinity)
                .padding(.vertical, 7)
                .background(blue)
        }
        .foregroundStyle(.white)
        .background(Color(white: 0.12))
    }
}

struct Wallpaper: View {
    var body: some View {
        GeometryReader { geo in
            let w = geo.size.width
            let h = geo.size.height
            ZStack {
                Color(red: 0.07, green: 0.05, blue: 0.13)
                Circle().fill(Color(red: 0.75, green: 0.22, blue: 0.20)).frame(width: w * 1.1).position(x: w * 0.95, y: h * 0.18)
                Circle().fill(Color(red: 0.45, green: 0.14, blue: 0.42)).frame(width: w * 1.2).position(x: w * 0.1, y: h * 0.55)
                Circle().fill(Color(red: 0.14, green: 0.18, blue: 0.50)).frame(width: w * 1.2).position(x: w * 0.9, y: h * 0.95)
                Circle().fill(Color(red: 0.85, green: 0.45, blue: 0.20)).frame(width: w * 0.7).position(x: w * 0.2, y: h * 1.0)
            }
            .blur(radius: w * 0.22)
        }
    }
}

''' + entry_view
(root / 'moneygroove/MoneyGrooveApp.swift').write_text(app)

cv_path = root / 'moneygroove/ContentView.swift'
cv = cv_path.read_text()
a = '''                Section {
                    if expected.hasIncome && !expected.points.isEmpty {'''
b = '''                .listRowInsets(EdgeInsets(top: 0, leading: 4, bottom: 8, trailing: 4))
'''
assert cv.count(a) == 1 and cv.count(b) == 1
cv = cv.replace(a, '                if !CommandLine.arguments.contains("--store-form") {\n' + a)
cv = cv.replace(b, b + '                }\n')
cv_path.write_text(cv)
