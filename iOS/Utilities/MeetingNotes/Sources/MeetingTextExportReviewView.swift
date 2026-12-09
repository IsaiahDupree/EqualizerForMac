import SwiftUI

struct MeetingTextExportReview: Identifiable {
    let id = UUID()
    let title: String
    let content: String
    let scope: String
}

struct MeetingTextExportReviewView: View {
    @Environment(\.dismiss) private var dismiss

    let export: MeetingTextExportReview

    var body: some View {
        NavigationStack {
            ScrollView {
                VStack(alignment: .leading, spacing: 16) {
                    Label("REVIEW BEFORE SHARING", systemImage: "doc.text.magnifyingglass")
                        .meetingNotesScaledFont(size: 11, weight: .bold, design: .rounded)
                        .tracking(1.2)
                        .foregroundStyle(.cyan)

                    Text(export.scope)
                        .meetingNotesScaledFont(size: 13, design: .rounded)
                        .foregroundStyle(.white.opacity(0.68))
                        .fixedSize(horizontal: false, vertical: true)

                    Text(export.content)
                        .meetingNotesScaledFont(size: 14, design: .rounded)
                        .lineSpacing(4)
                        .foregroundStyle(.white.opacity(0.9))
                        .textSelection(.enabled)
                        .frame(maxWidth: .infinity, alignment: .leading)
                        .padding(15)
                        .background(Color.black.opacity(0.2), in: RoundedRectangle(cornerRadius: 14))

                    ShareLink(item: export.content) {
                        Label("Continue to Share", systemImage: "square.and.arrow.up")
                            .meetingNotesScaledFont(size: 14, weight: .bold, design: .rounded)
                            .frame(maxWidth: .infinity)
                            .padding(.vertical, 14)
                            .foregroundStyle(.black)
                            .background(Color.cyan, in: RoundedRectangle(cornerRadius: 14))
                    }
                }
                .padding(20)
            }
            .background(Color(red: 0.055, green: 0.065, blue: 0.09).ignoresSafeArea())
            .navigationTitle(export.title)
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button("Done") { dismiss() }
                        .foregroundStyle(.cyan)
                }
            }
        }
        .preferredColorScheme(.dark)
        .protectsMeetingNotesContent()
    }
}
