import Charts
import SwiftUI

struct JournalTrendView: View {
    let entries: [JournalEntry]
    @Environment(\.calendar) private var calendar

    private var monthlyCounts: [MonthlyJournalCount] {
        let currentMonth = calendar.dateInterval(of: .month, for: .now)?.start ?? calendar.startOfDay(for: .now)
        let counts = Dictionary(grouping: entries) { entry in
            calendar.dateInterval(of: .month, for: entry.date)?.start ?? calendar.startOfDay(for: entry.date)
        }.mapValues(\.count)

        return (0..<6).reversed().compactMap { monthOffset in
            guard let month = calendar.date(byAdding: .month, value: -monthOffset, to: currentMonth) else { return nil }
            return MonthlyJournalCount(month: month, count: counts[month, default: 0])
        }
    }

    private var topicCounts: [(name: String, count: Int)] {
        let counts = entries
            .flatMap(\.topics)
            .reduce(into: [String: Int]()) { result, topic in result[topic, default: 0] += 1 }
        return counts.sorted {
            $0.value == $1.value ? $0.key.localizedStandardCompare($1.key) == .orderedAscending : $0.value > $1.value
        }.map { (name: $0.key, count: $0.value) }
    }

    var body: some View {
        if entries.isEmpty {
            Text("Add your own entries to see note and topic counts here.")
                .font(.footnote)
                .foregroundStyle(.secondary)
        } else {
            VStack(alignment: .leading, spacing: 14) {
                Chart(monthlyCounts) { item in
                    BarMark(
                        x: .value("Month", item.month, unit: .month),
                        y: .value("Notes", item.count)
                    )
                    .foregroundStyle(.tint)
                }
                .chartXAxis {
                    AxisMarks(values: .stride(by: .month)) { _ in
                        AxisGridLine()
                        AxisValueLabel(format: .dateTime.month(.abbreviated))
                    }
                }
                .chartYAxis {
                    AxisMarks(position: .leading)
                }
                .frame(height: 150)
                .accessibilityLabel("Journal note counts by month for the last six months")
                .accessibilityHint("Counts only entries that you recorded. This chart does not rate or interpret symptoms.")

                if !topicCounts.isEmpty {
                    VStack(alignment: .leading, spacing: 8) {
                        Text("Tags in your entries")
                            .font(.subheadline.weight(.semibold))
                        ForEach(topicCounts, id: \.name) { item in
                            HStack {
                                Text(item.name)
                                Spacer()
                                Text("\(item.count)")
                                    .monospacedDigit()
                                    .foregroundStyle(.secondary)
                                Text(item.count == 1 ? "entry" : "entries")
                                    .foregroundStyle(.secondary)
                            }
                            .font(.subheadline)
                        }
                    }
                }
            }
            .padding(.vertical, 4)
        }
    }
}

private struct MonthlyJournalCount: Identifiable {
    let month: Date
    let count: Int

    var id: Date { month }
}
