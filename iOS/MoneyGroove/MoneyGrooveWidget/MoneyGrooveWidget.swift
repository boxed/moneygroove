import WidgetKit
import SwiftUI


struct Provider: TimelineProvider {
    func placeholder(in context: Context) -> SimpleEntry {
        SimpleEntry(date: Date(), amount: nil, amountTomorrow: nil)
    }

    func getSnapshot(in context: Context, completion: @escaping (SimpleEntry) -> ()) {
        let entry = SimpleEntry(date: Date(), amount: nil, amountTomorrow: nil)
        completion(entry)
    }

    func getTimeline(in context: Context, completion: @escaping (Timeline<Entry>) -> ()) {
        Task {
            let timeline = Timeline(
                entries: [SimpleEntry(date: Date(), amount: 1, amountTomorrow: 2)],
                policy: .atEnd)
            
            let result = NSUbiquitousKeyValueStore.default.synchronize()
            if !result {
                NSLog("sync failed")
            }
            completion(timeline)
        }
    }
}

struct SimpleEntry: TimelineEntry {
    var date: Date
    let amount: Int?
    let amountTomorrow: Int?
}

struct MoneyGrooveWidgetEntryView : View {
    var entry: Provider.Entry
    
    @CloudStorage("expectedIncomes") var expectedIncomes: [ExpectedLine] = []
    @CloudStorage("expectedExpenses") var expectedExpenses: [ExpectedLine] = []
    @CloudStorage("saveTarget") var saveTarget: Int = 0


    var body: some View {
        VStack {
            let points = buildPoints()
            let today = Date()
            let todaysDate = today.day
            let tomorrowsDate = today.dayTomorrow
            
            let expectedToday = (points.filter() { $0.date == todaysDate })[0]
            let expectedTomorrow = (points.filter() { $0.date == tomorrowsDate })[0]
            
            Text("\(expectedToday.benchmark)").font(.system(size: 30))
            Text("\(expectedTomorrow.benchmark)").font(.system(size: 20))
            Text("test")
        }
    }

    func buildPoints() -> [ExpectedPoint] {
        return buildExpectedPoints(
            incomes: expectedIncomes,
            expenses: expectedExpenses,
            targetSavings: saveTarget
        )
    }
}

struct MoneyGrooveWidget: Widget {
    let kind: String = "MoneyGrooveWidget"
    
    var body: some WidgetConfiguration {
        StaticConfiguration(kind: kind, provider: Provider()) { entry in
            if #available(iOS 17.0, *) {
                MoneyGrooveWidgetEntryView(entry: entry)
                    .containerBackground(.fill.tertiary, for: .widget)
            } else {
                MoneyGrooveWidgetEntryView(entry: entry)
                    .padding()
                    .background()
            }
        }
        .configurationDisplayName("Money Groove Widget")
//        .description("")
    }
}

#Preview(as: .systemSmall) {
    MoneyGrooveWidget()
} timeline: {
    SimpleEntry(date: .now, amount: 31234, amountTomorrow: 30134)
}
