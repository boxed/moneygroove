import Foundation
import SwiftUI
import Charts


let todayColor = Color.yellow
let secondaryColor = Color.teal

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
    
    var body: some View {
        let dateById: [Int: Int] = points.reduce(into: [:]) { dict, p in
            dict[p.id] = p.date
        }
        
        Chart {
            ForEach(points) { p in
                BarMark(
                    x: .value("id", p.id),
                    y: .value("benchmark", p.benchmark)
                )
                .foregroundStyle(by: .value("today", p.date == currentDay ? "today" : ""))
                .shadow(color: todayColor, radius: p.date == currentDay ? 2 : 0)
            }
        }
        .chartXAxis {
            AxisMarks(values: .automatic(desiredCount: points.count / 3)) { x in
                let index = Int(Float(points.count) / Float(x.count) * Float(x.index))
                if let value = dateById[index] {
                    AxisValueLabel("\(value)")
                }
                else {
                    AxisValueLabel("")
                }
            }
        }
        .chartYAxis {
            AxisMarks(values: .automatic(desiredCount: 0))
        }
        .chartLegend(.hidden)
        .chartForegroundStyleScale([
            "today": todayColor,
            "": secondaryColor
        ])
    }
}
