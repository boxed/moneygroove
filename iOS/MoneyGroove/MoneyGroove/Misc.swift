import Foundation
import SwiftUI

let todayColor = Color.yellow
let secondaryColor = Color.teal

let store = NSUbiquitousKeyValueStore.default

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

public struct ExpectedLine: Codable, Identifiable {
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

private let sync = CloudStorageSync.shared

extension CloudStorage where Value: Codable {
    public init(wrappedValue: Value, _ key: String) {
        func syncGet() -> Value {
            guard let data = sync.data(for: key) else { return wrappedValue }
            do {
                let decoder = PropertyListDecoder()
                let value = try decoder.decode(Value.self, from: data)
                return value
            } catch {
                return wrappedValue
            }
        }
        func syncSet(_ newValue: Value) {
            do {
                let encoder = PropertyListEncoder()
                let data = try encoder.encode(newValue)
                sync.set(data, for: key)
            } catch {
                assertionFailure("\(error)")
            }
        }
        self.init(keyName: key, syncGet: syncGet, syncSet: syncSet)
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
