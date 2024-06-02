import Foundation


struct UserConfig : Codable, Equatable {
    static func == (lhs: UserConfig, rhs: UserConfig) -> Bool {
        return (
            lhs.expectedIncomes == rhs.expectedIncomes &&
            lhs.expectedExpenses == rhs.expectedExpenses &&
            lhs.saveTarget == rhs.saveTarget &&
            lhs.saveTargetThisMonthRaw == rhs.saveTargetThisMonthRaw &&
            lhs.saveTargetThisMonthEndTimestamp == rhs.saveTargetThisMonthEndTimestamp
        )
    }
    
    var expectedIncomes: [ExpectedLine] = []
    var expectedExpenses: [ExpectedLine] = []
    var saveTarget: Int = 0
    var saveTargetThisMonthRaw: Optional<String> = ""
    var saveTargetThisMonth: Int? {
        get {
            if let saveTargetThisMonthRaw {
                Int(saveTargetThisMonthRaw)
            }
            else {
                nil
            }
        }
    }
    var saveTargetThisMonthEndTimestamp: TimeInterval? = nil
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

func calculateStartOfFinancialMonth(validIncomes: [ExpectedLine]) -> Int {
    return if validIncomes.isEmpty {
        25
    }
    else {
        (validIncomes.map { $0.date }).min()!
    }
}

func buildExpectedPoints(_ d: UserConfig) -> [ExpectedPoint] {
    let validIncomes = d.expectedIncomes.filter() { $0.isValid }
    let validExpenses = d.expectedExpenses.filter() { $0.isValid }
    
    let startOfFinancialMonth = calculateStartOfFinancialMonth(validIncomes: validIncomes)
    
    let (saveTarget, extraExpense) = if let saveTargetThisMonth = d.saveTargetThisMonth {
        (saveTargetThisMonth, d.saveTarget - saveTargetThisMonth)
    }
    else {
        (d.saveTarget, 0)
    }

    let sumIncome = validIncomes.reduce(0) { $0 + $1.amount }
    let sumExpenses = validExpenses.reduce(0) { $0 + $1.amount } + extraExpense
    let endOfMonth = Date().day <= startOfFinancialMonth ? previousMonthLength() : currentMonthLength()
    let afterExpectedExpenses = sumIncome - sumExpenses - saveTarget
    let perDay = max(Double(afterExpectedExpenses) / Double(endOfMonth), 0)
    
    let daysLeftOnLastFinancialMonth = -(previousMonthLength() - startOfFinancialMonth)
        
    var dates = [Int]()
    for x in daysLeftOnLastFinancialMonth...(startOfFinancialMonth - 1) {
        if x <= 0 {
            dates.append(previousMonthLength() + x)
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
        let exp = Double(validExpenses.filter { passedDate($0.date, i) }.map { $0.amount }.reduce(0, +)) + Double(extraExpense)
        let benchmark = Int(inc - (perDay * Double(i)) - exp)
        expectedPoints.append(ExpectedPoint(id: i, date: date, benchmark: benchmark))
    }
    
    return expectedPoints
}


let previewUserConfig = UserConfig(
    expectedIncomes: [
        ExpectedLine(name: "Salary", amountRaw: "24000", dateRaw: "25"),
    ],
    expectedExpenses: [
        ExpectedLine(name: "Rent", amountRaw: "4000", dateRaw: "30"),
        ExpectedLine(name: "Electricity", amountRaw: "4000", dateRaw: "3"),
        ExpectedLine(name: "Water", amountRaw: "230", dateRaw: "5"),
        ExpectedLine(name: "Insurance", amountRaw: "1300", dateRaw: "1"),
    ],
    saveTarget: 4000,
    saveTargetThisMonthRaw: ""
)
