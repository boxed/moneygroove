import Foundation


struct UserConfig : Codable, Equatable {
    static func == (lhs: UserConfig, rhs: UserConfig) -> Bool {
        return lhs.saveTarget == rhs.saveTarget && lhs.expectedIncomes == rhs.expectedIncomes && lhs.expectedExpenses == rhs.expectedExpenses
    }
    
    var expectedIncomes: [ExpectedLine] = []
    var expectedExpenses: [ExpectedLine] = []
    var saveTarget: Int = 0
    var saveTargetThisMonth: Int? = nil
}

struct ExpectedPoint: Identifiable {
    var id: Int
    
    var date: Int
    var benchmark: Int
}

func previousMonthLength() -> Int {
    let now = Date()
    let calendar = Calendar.current
    let previousMonth = calendar.date(byAdding: .month, value: -1, to: now)!
    let range = calendar.range(of: .day, in: .month, for: previousMonth)!
    return range.count
}

func currentMonthLength() -> Int {
    let now = Date()
    let calendar = Calendar.current
    let range = calendar.range(of: .day, in: .month, for: now)!
    return range.count
}

func buildExpectedPoints(_ d: UserConfig) -> [ExpectedPoint] {
    let validIncomes = d.expectedIncomes.filter() { $0.isValid }
    let validExpenses = d.expectedExpenses.filter() { $0.isValid }
    
    let startOfFinancialMonth = if validIncomes.isEmpty {
        25
    }
    else {
        (validIncomes.map { $0.date }).min()!
    }

    let sumIncome = validIncomes.reduce(0) { $0 + $1.amount }
    let sumExpenses = validExpenses.reduce(0) { $0 + $1.amount }
    let endOfMonth = Date().day <= startOfFinancialMonth ? previousMonthLength() : currentMonthLength()
    let afterExpectedExpenses = sumIncome - sumExpenses - d.saveTarget
    let perDay = max(Double(afterExpectedExpenses) / Double(endOfMonth), 0)
    
    let daysLeftOnLastFinancialMonth = -(previousMonthLength() - startOfFinancialMonth)
        
    var dates = [Int]()
    for x in daysLeftOnLastFinancialMonth...(startOfFinancialMonth - 1) {
        if x <= 0 {
            dates.append(endOfMonth + x)
        } else {
            dates.append(x)
        }
    }
    
    func passedDate(_ x: Int, _ i: Int) -> Bool {
        let cappedX = min(x, endOfMonth)
        return dates.firstIndex(of: cappedX)! <= i
    }
    
    var expectedPoints = [ExpectedPoint]()
    for (i, date) in dates.enumerated() {
        let inc = Double(validIncomes.filter { passedDate($0.date, i) }.map { $0.amount }.reduce(0, +))
        let exp = Double(validExpenses.filter { passedDate($0.date, i) }.map { $0.amount }.reduce(0, +))
        let benchmark = Int(inc - (perDay * Double(i)) - exp)
        expectedPoints.append(ExpectedPoint(id: i, date: date, benchmark: benchmark))
    }
    
    return expectedPoints
}
