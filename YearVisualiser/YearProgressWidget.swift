import WidgetKit
import SwiftUI

enum DayState {
    case past
    case today
    case future
}

struct DayItem: Identifiable {
    let id: Date
    let state: DayState
}

struct YearProgressEntry: TimelineEntry {
    let date: Date
    let year: Int
    let weekCount: Int
    let dayItems: [DayItem?]
    let dayOfYear: Int
    let totalDays: Int
}

struct YearProgressProvider: TimelineProvider {
    func placeholder(in context: Context) -> YearProgressEntry {
        buildEntry(for: Date())
    }

    func getSnapshot(in context: Context, completion: @escaping (YearProgressEntry) -> Void) {
        completion(buildEntry(for: Date()))
    }

    func getTimeline(in context: Context, completion: @escaping (Timeline<YearProgressEntry>) -> Void) {
        let now = Date()
        let entry = buildEntry(for: now)
        let nextMidnight = Calendar.current.startOfDay(for: Calendar.current.date(byAdding: .day, value: 1, to: now) ?? now)
        completion(Timeline(entries: [entry], policy: .after(nextMidnight)))
    }

    private func buildEntry(for date: Date) -> YearProgressEntry {
        var calendar = Calendar.current
        calendar.timeZone = TimeZone.current
        calendar.firstWeekday = 2 // Monday-first grid.

        let year = calendar.component(.year, from: date)
        let startOfYear = calendar.date(from: DateComponents(year: year, month: 1, day: 1)) ?? date
        let startOfToday = calendar.startOfDay(for: date)

        // Calendar range accounts for leap years (365 vs 366) without custom logic.
        let totalDays = calendar.range(of: .day, in: .year, for: startOfYear)?.count ?? 365
        let lastDay = calendar.date(byAdding: .day, value: totalDays - 1, to: startOfYear) ?? startOfYear
        let weekCount = (calendar.dateComponents([.weekOfYear], from: startOfYear, to: lastDay).weekOfYear ?? 0) + 1

        var items = Array<DayItem?>(repeating: nil, count: weekCount * 7)
        var current = startOfYear

        for _ in 0..<totalDays {
            let state: DayState
            if calendar.isDate(current, inSameDayAs: startOfToday) {
                state = .today
            } else if current < startOfToday {
                state = .past
            } else {
                state = .future
            }

            // Map a day to (weekIndex, weekdayIndex) and then to a row-major grid index.
            let weekdayIndex = (calendar.component(.weekday, from: current) + 5) % 7
            let weekIndex = calendar.dateComponents([.weekOfYear], from: startOfYear, to: current).weekOfYear ?? 0
            let gridIndex = weekdayIndex * weekCount + weekIndex
            if gridIndex < items.count {
                items[gridIndex] = DayItem(id: current, state: state)
            }

            current = calendar.date(byAdding: .day, value: 1, to: current) ?? current
        }

        let dayOfYear = calendar.ordinality(of: .day, in: .year, for: date) ?? 1
        return YearProgressEntry(
            date: date,
            year: year,
            weekCount: weekCount,
            dayItems: items,
            dayOfYear: dayOfYear,
            totalDays: totalDays
        )
    }
}

struct YearProgressWidgetView: View {
    let entry: YearProgressEntry
    @Environment(\.widgetFamily) private var family

    var body: some View {
        VStack(alignment: .leading, spacing: 6) {
            Text(String(entry.year))
                .font(.system(.headline, design: .rounded))
                .foregroundStyle(.primary)

            DotGrid(items: entry.dayItems, weekCount: entry.weekCount)

            if family == .systemMedium {
                Text("Day \(entry.dayOfYear) / \(entry.totalDays)")
                    .font(.system(.caption, design: .rounded))
                    .foregroundStyle(.secondary)
            }
        }
        .padding(10)
    }
}

struct DotGrid: View {
    let items: [DayItem?]
    let weekCount: Int

    var body: some View {
        GeometryReader { proxy in
            let columnsCount = max(weekCount, 1)
            let availableWidth = proxy.size.width
            let spacing = max(0.5, min(1.5, availableWidth / CGFloat(columnsCount) * 0.25))
            let dotSize = min(4.5, max(2.0, (availableWidth - spacing * CGFloat(columnsCount - 1)) / CGFloat(columnsCount)))
            let columns = Array(repeating: GridItem(.fixed(dotSize), spacing: spacing, alignment: .center), count: columnsCount)

            // 7 rows x N weeks mirrors a calendar heatmap while keeping vertical height compact.
            LazyVGrid(columns: columns, alignment: .leading, spacing: spacing) {
                ForEach(Array(items.enumerated()), id: \.offset) { _, item in
                    DotView(item: item, size: dotSize)
                }
            }
            .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topLeading)
        }
    }
}

struct DotView: View {
    let item: DayItem?
    let size: CGFloat

    var body: some View {
        Group {
            if let item = item {
                switch item.state {
                case .past:
                    Circle()
                        .fill(Color.primary)
                case .today:
                    Circle()
                        .fill(Color.primary.opacity(0.5))
                        .overlay(
                            Circle().stroke(Color.primary.opacity(0.6), lineWidth: 0.6)
                        )
                case .future:
                    Circle()
                        .stroke(Color.secondary.opacity(0.35), lineWidth: 0.6)
                }
            } else {
                Circle().fill(Color.clear)
            }
        }
        .frame(width: size, height: size)
    }
}

@main
struct YearProgressWidget: Widget {
    private let kind = "YearProgressWidget"

    var body: some WidgetConfiguration {
        StaticConfiguration(kind: kind, provider: YearProgressProvider()) { entry in
            YearProgressWidgetView(entry: entry)
                .containerBackground(.fill.tertiary, for: .widget)
        }
        .supportedFamilies([.systemSmall, .systemMedium])
        .configurationDisplayName("Year Progress Grid")
        .description("See the year at a glance.")
    }
}
