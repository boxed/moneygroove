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
    // The lines that land on this day
    var incomes: [ExpectedLine] = []
    var expenses: [ExpectedLine] = []
}

struct Expected {
    var points: [ExpectedPoint] = []
    // What can be spent each day while still hitting the save target
    var perDay: Int = 0
    var hasIncome = false
}

func previousMonthLength(_ now: Date = Date()) -> Int {
    let calendar = Calendar.current
    let previousMonth = calendar.date(byAdding: .month, value: -1, to: now)!
    let range = calendar.range(of: .day, in: .month, for: previousMonth)!
    return range.count
}

func currentMonthLength(_ now: Date = Date()) -> Int {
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

func buildExpectedPoints(_ d: UserConfig, now: Date = Date()) -> [ExpectedPoint] {
    return buildExpected(d, now: now).points
}

func buildExpected(_ d: UserConfig, now: Date = Date()) -> Expected {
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
    // Length of the calendar month that the current financial month started in
    let startedThisMonth = now.day >= startOfFinancialMonth
    let endOfMonth = startedThisMonth ? currentMonthLength(now) : previousMonthLength(now)
    let afterExpectedExpenses = sumIncome - sumExpenses - saveTarget
    let perDay = max(Double(afterExpectedExpenses) / Double(endOfMonth), 0)
    
    // If the start day doesn't exist in that month (e.g. the 30th in February),
    // the financial month starts on the 1st of the next one.
    var dates = [Int]()
    if startOfFinancialMonth <= endOfMonth {
        dates += startOfFinancialMonth...endOfMonth
    }
    let nextMonth = Calendar.current.date(byAdding: .month, value: 1, to: now)!
    let lengthOfSecondMonth = currentMonthLength(startedThisMonth ? nextMonth : now)
    dates += 1..<min(startOfFinancialMonth, lengthOfSecondMonth + 1)
    
    func passedDate(_ x: Int, _ i: Int) -> Bool {
        if x >= startOfFinancialMonth && startOfFinancialMonth > endOfMonth {
            return true
        }
        var cappedX = x >= startOfFinancialMonth ? min(x, endOfMonth) : x
        while cappedX >= 0 {
            if let x = dates.firstIndex(of: cappedX) {
                return x <= i
            }
            cappedX -= 1
        }
        return false
    }
    
    var expectedPoints = [ExpectedPoint]()
    for (i, date) in dates.enumerated() {
        let passedIncomes = validIncomes.filter { passedDate($0.date, i) }
        let passedExpenses = validExpenses.filter { passedDate($0.date, i) }
        let inc = Double(passedIncomes.map { $0.amount }.reduce(0, +))
        let exp = Double(passedExpenses.map { $0.amount }.reduce(0, +)) + Double(extraExpense)
        let benchmark = Int(inc - (perDay * Double(i)) - exp)
        func landsToday(_ line: ExpectedLine) -> Bool {
            return i == 0 || !passedDate(line.date, i - 1)
        }
        expectedPoints.append(ExpectedPoint(
            id: i,
            date: date,
            benchmark: benchmark,
            incomes: passedIncomes.filter(landsToday),
            expenses: passedExpenses.filter(landsToday)
        ))
    }
    
    return Expected(points: expectedPoints, perDay: Int(perDay), hasIncome: !validIncomes.isEmpty)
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
