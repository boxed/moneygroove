import Foundation
import SwiftUI
import Charts


// Palette taken from the app icon: a gold record on a charcoal deck.
let deckColor = Color(red: 0.086, green: 0.086, blue: 0.094)     // background
let platterColor = Color(red: 0.145, green: 0.145, blue: 0.157)  // row surfaces
let sleeveColor = Color(red: 0.949, green: 0.933, blue: 0.902)   // primary text
let todayColor = Color(red: 0.918, green: 0.686, blue: 0.227)    // gold: today
let secondaryColor = Color(red: 0.604, green: 0.471, blue: 0.220) // worn gold: days ahead
let pastColor = Color(white: 0.30)                                // days already played

extension View {
    /// The tall, condensed numerals used for every benchmark amount.
    func grooveNumber(size: CGFloat) -> some View {
        self
            .font(.system(size: size, weight: .heavy))
            .fontWidth(.compressed)
            .monospacedDigit()
            .lineLimit(1)
            .minimumScaleFactor(0.4)
    }
}

func ordinal(_ n: Int) -> String {
    let formatter = NumberFormatter()
    formatter.numberStyle = .ordinal
    formatter.locale = Locale(identifier: "en_US")
    return formatter.string(from: NSNumber(value: n)) ?? "\(n)"
}

let store = NSUbiquitousKeyValueStore.default
let userDefaults = UserDefaults(suiteName: "group.moneygroove")!

extension UIApplication {
    func endEditing() {
        sendAction(#selector(UIResponder.resignFirstResponder), to: nil, from: nil, for: nil)
    }
}

struct TotalData: Codable {
    var expectedIncomes: [ExpectedLine] = []
    var expectedExpenses: [ExpectedLine] = []
    var saveTarget: Int = 0
}

func parseDate(_ x: String) -> Int? {
    if let d = Int(x) {
        if d <= 0 || d > 31 {
            return nil
        }
        return d
    }
    return nil
}

public struct ExpectedLine: Codable, Identifiable, Equatable {
    public var id: UUID = UUID()
    
    var name: String = ""
    var amountRaw: String = ""
    var dateRaw: String = ""

    var amount: Int {
        get {
            return Int(amountRaw) ?? 0
        }
    }
    var date: Int {
        get {
            return parseDate(dateRaw) ?? 31
        }
    }
    var isValid: Bool {
        get {
            return Int(dateRaw) != nil && Int(amountRaw) != nil
        }
    }
}

extension Date {
    var day: Int {
        get {
            let components = Calendar.current.dateComponents([.day], from: self)
            return components.day!
        }
    }
    
    var dayTomorrow: Int {
        get {
            let midnight = Calendar.current.startOfDay(for: Date())
            let tomorrow = Calendar.current.date(byAdding: .day, value: 1, to: midnight)!

            let components = Calendar.current.dateComponents([.day], from: tomorrow)
            return components.day!
        }
    }
    
    func nextDay(_ targetDay: Int) -> Date {
        let oneDay = TimeInterval(24 * 60 * 60)
        var r = self.addingTimeInterval(oneDay)
        while r.day != targetDay {
            r = r.addingTimeInterval(oneDay)
        }
        return r
    }
}

extension Array: RawRepresentable where Element: Codable {
    public init?(rawValue: String) {
        guard let data = rawValue.data(using: .utf8),
              let result = try? JSONDecoder().decode([Element].self, from: data)
        else {
            return nil
        }
        self = result
    }

    public var rawValue: String {
        guard let data = try? JSONEncoder().encode(self),
              let result = String(data: data, encoding: .utf8)
        else {
            return "[]"
        }
        return result
    }
}



struct MoneyGrooveChart: View {

    var points: [ExpectedPoint]
    var currentDay: Int
    /// Index of the bar under the finger while scrubbing. Leave nil for a static chart.
    var selectedIndex: Binding<Int?>? = nil

    @State private var scrubX: Double?

    var body: some View {
        let todayIndex = points.first { $0.date == currentDay }?.id ?? 0
        let selected = selectedIndex?.wrappedValue
        let labelPositions = stride(from: 0, to: points.count, by: 3).map { Double($0) + 0.5 }

        Chart {
            ForEach(points) { p in
                // Each day owns the span p.id..<p.id + 1 on the x axis, so a scrub
                // position maps to a day by rounding down.
                RectangleMark(
                    xStart: .value("day", Double(p.id) + 0.12),
                    xEnd: .value("day", Double(p.id) + 0.88),
                    yStart: .value("left", 0),
                    yEnd: .value("left", p.benchmark)
                )
                .cornerRadius(2)
                .foregroundStyle(color(p.id, todayIndex: todayIndex, selected: selected))
                .accessibilityLabel(p.id == todayIndex ? "Today" : "The \(ordinal(p.date))")
                .accessibilityValue("\(p.benchmark.formatted()) left")
            }
        }
        .chartXScale(domain: 0...Double(max(points.count, 1)))
        .chartXAxis {
            AxisMarks(values: labelPositions) { x in
                if let position = x.as(Double.self), points.indices.contains(Int(position)) {
                    AxisValueLabel(anchor: .top, collisionResolution: .disabled) {
                        Text("\(points[Int(position)].date)")
                    }
                }
            }
        }
        .chartYAxis(.hidden)
        .chartLegend(.hidden)
        .chartXSelection(value: $scrubX)
        .onChange(of: scrubX) { _, x in
            guard let selectedIndex else { return }
            if let x, !points.isEmpty {
                selectedIndex.wrappedValue = min(max(Int(x.rounded(.down)), 0), points.count - 1)
            }
            else {
                selectedIndex.wrappedValue = nil
            }
        }
    }

    func color(_ index: Int, todayIndex: Int, selected: Int?) -> Color {
        if index == selected {
            sleeveColor
        }
        else if index == todayIndex {
            todayColor
        }
        else if index < todayIndex {
            pastColor
        }
        else {
            secondaryColor
        }
    }
}
