import WidgetKit
import SwiftUI


struct Provider: TimelineProvider {
    func placeholder(in context: Context) -> SimpleEntry {
        SimpleEntry(date: Date(), userConfig: nil)
    }

    func getSnapshot(in context: Context, completion: @escaping (SimpleEntry) -> ()) {
        let entry = SimpleEntry(date: Date(), userConfig: nil)
        completion(entry)
    }

    func getTimeline(in context: Context, completion: @escaping (Timeline<Entry>) -> ()) {
        Task {
            do {
                let s = userDefaults.string(forKey: "userConfig") ?? ""
                let userConfig = try JSONDecoder().decode(UserConfig.self, from: s.data(using: .utf8)!)
                let timeline = Timeline(
                    entries: [SimpleEntry(date: Date(), userConfig: userConfig)],
                    policy: .atEnd)
                completion(timeline)
            }
            catch {
                NSLog("error loading")
            }
            
        }
    }
}

struct SimpleEntry: TimelineEntry {
    var date: Date
    let userConfig: UserConfig?
}


struct MoneyGrooveWidgetEntryView : View {
    var entry: Provider.Entry
    @Environment(\.widgetFamily) var family

    var body: some View {
        if let userConfig = entry.userConfig {
            ZStack {
                let points = buildExpectedPoints(userConfig, now: entry.date)
                let today = entry.date
                let todaysDate = today.day
                let tomorrowsDate = today.dayTomorrow
                let expectedToday = points.first { $0.date == todaysDate } ?? points[0]
                let expectedTomorrow = points.first { $0.date == tomorrowsDate } ?? points[0]

                switch family {
                case .systemSmall:
                    VStack {
                        Text("\(expectedToday.benchmark)")
                            .font(.system(size: 30))
                            .foregroundColor(todayColor)
                            .shadow(color: todayColor, radius: 2)
                        Text("\(expectedTomorrow.benchmark)")
                            .font(.system(size: 20))
                            .foregroundColor(secondaryColor)
                    }
                case .accessoryCircular:
                    Text("\(expectedToday.benchmark)")
                        .font(.system(size: 20))
                case .accessoryInline, .accessoryRectangular:
                    Text("\(expectedToday.benchmark)")
                        .font(.system(size: 40))
                default:
                    MoneyGrooveChart(points: points, currentDay: todaysDate)
                    
                    HStack {
                        Spacer()
                        VStack {
                            Text("\(expectedToday.benchmark)")
                                .font(.system(size: 30))
                                .foregroundColor(todayColor)
                                .shadow(color: todayColor, radius: 2)
                            Text("\(expectedTomorrow.benchmark)")
                                .font(.system(size: 20))
                                .foregroundColor(secondaryColor)
                            Spacer()
                        }
                    }
                }
            }
        }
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

#Preview("medium", as: .systemMedium) {
    MoneyGrooveWidget()
} timeline: {
    SimpleEntry(date: Date.init(timeIntervalSince1970: 470000), userConfig: previewUserConfig)
}

#Preview("small", as: .systemSmall) {
    MoneyGrooveWidget()
} timeline: {
    SimpleEntry(date: Date.init(timeIntervalSince1970: 470000), userConfig: previewUserConfig)
}
