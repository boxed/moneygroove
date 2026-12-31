import WidgetKit
import SwiftUI


func loadUserConfig() -> UserConfig? {
    guard let data = userDefaults.string(forKey: "userConfig")?.data(using: .utf8) else {
        return nil
    }
    return try? JSONDecoder().decode(UserConfig.self, from: data)
}

struct Provider: TimelineProvider {
    func placeholder(in context: Context) -> SimpleEntry {
        SimpleEntry(date: Date(), userConfig: previewUserConfig)
    }

    func getSnapshot(in context: Context, completion: @escaping (SimpleEntry) -> ()) {
        // The widget gallery shows this, so never leave it blank
        completion(SimpleEntry(date: Date(), userConfig: loadUserConfig() ?? previewUserConfig))
    }

    func getTimeline(in context: Context, completion: @escaping (Timeline<Entry>) -> ()) {
        let userConfig = loadUserConfig()
        // One entry now and one per midnight, so "today" rolls over on its own
        let midnight = Calendar.current.startOfDay(for: Date())
        let entries = [SimpleEntry(date: Date(), userConfig: userConfig)] + (1...6).map {
            SimpleEntry(date: Calendar.current.date(byAdding: .day, value: $0, to: midnight)!, userConfig: userConfig)
        }
        completion(Timeline(entries: entries, policy: .atEnd))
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
        if let userConfig = entry.userConfig, userConfig.expectedIncomes.contains(where: { $0.isValid }) {
            let points = buildExpectedPoints(userConfig, now: entry.date)
            let todaysDate = entry.date.day
            let todayIndex = points.firstIndex { $0.date == todaysDate } ?? 0
            let today = points[todayIndex].benchmark
            let tomorrow = points[todayIndex + 1 < points.count ? todayIndex + 1 : 0].benchmark

            switch family {
            case .systemSmall:
                VStack(alignment: .leading, spacing: 0) {
                    Text(today.formatted())
                        .grooveNumber(size: 50)
                        .foregroundStyle(todayColor)
                    Text("left today")
                        .font(.footnote.weight(.semibold))
                        .foregroundStyle(sleeveColor)
                    Spacer(minLength: 0)
                    Text(tomorrow.formatted())
                        .grooveNumber(size: 26)
                        .foregroundStyle(secondaryColor)
                    Text("tomorrow")
                        .font(.caption)
                        .foregroundStyle(.secondary)
                }
                .frame(maxWidth: .infinity, alignment: .leading)
            case .accessoryCircular:
                VStack(spacing: -2) {
                    Text(today.formatted(.number.notation(.compactName)))
                        .grooveNumber(size: 24)
                    Text("left")
                        .font(.system(size: 10, weight: .medium))
                }
                .widgetAccentable()
            case .accessoryInline:
                Text("\(today.formatted()) left today")
            case .accessoryRectangular:
                VStack(alignment: .leading, spacing: 0) {
                    Text(today.formatted())
                        .grooveNumber(size: 34)
                        .widgetAccentable()
                    Text("left today")
                        .font(.caption.weight(.semibold))
                    Text("\(tomorrow.formatted()) tomorrow")
                        .font(.caption)
                        .foregroundStyle(.secondary)
                }
                .frame(maxWidth: .infinity, alignment: .leading)
            case .systemLarge:
                VStack(alignment: .leading, spacing: 0) {
                    Text(today.formatted())
                        .grooveNumber(size: 64)
                        .foregroundStyle(todayColor)
                    Text("left today")
                        .font(.subheadline.weight(.semibold))
                        .foregroundStyle(sleeveColor)
                    Text("\(tomorrow.formatted()) tomorrow")
                        .font(.footnote)
                        .foregroundStyle(.secondary)
                    MoneyGrooveChart(points: points, currentDay: todaysDate)
                        .padding(.top, 16)
                }
            default:
                // Numbers beside the chart rather than on top of it, so they
                // can never cover the bars
                HStack(alignment: .top, spacing: 14) {
                    VStack(alignment: .leading, spacing: 0) {
                        Text(today.formatted())
                            .grooveNumber(size: 44)
                            .foregroundStyle(todayColor)
                        Text("left today")
                            .font(.footnote.weight(.semibold))
                            .foregroundStyle(sleeveColor)
                        Spacer(minLength: 0)
                        Text(tomorrow.formatted())
                            .grooveNumber(size: 26)
                            .foregroundStyle(secondaryColor)
                        Text("tomorrow")
                            .font(.caption)
                            .foregroundStyle(.secondary)
                    }
                    .fixedSize(horizontal: true, vertical: false)

                    MoneyGrooveChart(points: points, currentDay: todaysDate)
                }
            }
        }
        else {
            Text("Open Money Groove and add your income to get started.")
                .font(.footnote)
                .foregroundStyle(.secondary)
        }
    }
}

struct MoneyGrooveWidget: Widget {
    let kind: String = "MoneyGrooveWidget"
    
    var body: some WidgetConfiguration {
        StaticConfiguration(kind: kind, provider: Provider()) { entry in
            // The palette is dark only, like the app
            MoneyGrooveWidgetEntryView(entry: entry)
                .environment(\.colorScheme, .dark)
                .containerBackground(deckColor, for: .widget)
        }
        .configurationDisplayName("Money Groove")
        .description("What should be left in your account today and tomorrow.")
        .supportedFamilies([.systemSmall, .systemMedium, .systemLarge, .accessoryCircular, .accessoryRectangular, .accessoryInline])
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
