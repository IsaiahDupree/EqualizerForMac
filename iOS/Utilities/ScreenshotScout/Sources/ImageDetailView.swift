import SwiftUI

struct ImageDetailView: View {
    @EnvironmentObject private var library: ScreenshotLibrary
    @Environment(\.dismiss) private var dismiss
    @State private var confirmRemoval = false
    @State private var selectedSimilar: IndexedImage?
    @State private var canDescribeOnDevice = false
    @State private var isDescribingOnDevice = false
    @State private var sceneDescriptionDraft = ""
    @State private var sceneDescriptionRevision = 0
    @State private var sceneDescriptionRequestID = UUID()
    @State private var savedSceneDescription: String?
    @State private var sceneDescriptionError: String?

    let item: IndexedImage

    private var image: UIImage? { UIImage(contentsOfFile: library.imageURL(for: item).path) }

    var body: some View {
        NavigationStack {
            ScrollView {
                VStack(alignment: .leading, spacing: 20) {
                    if let image {
                        Image(uiImage: image)
                            .resizable()
                            .scaledToFit()
                            .frame(maxWidth: .infinity)
                            .clipShape(RoundedRectangle(cornerRadius: 20))
                    } else {
                        ContentUnavailableView(
                            "Private image copy unavailable",
                            systemImage: "photo.badge.exclamationmark",
                            description: Text("Recognized text and labels remain available. Remove this library entry, then select the original from Photos again to restore a local copy.")
                        )
                    }

                    sceneDescriptionSection

                    VStack(alignment: .leading, spacing: 12) {
                        sectionTitle("IMAGE LABELS", symbol: "sparkles")
                        if item.labels.isEmpty {
                            Text("No confident labels found.").font(.subheadline).foregroundStyle(.secondary)
                        } else {
                            FlowLabels(labels: item.labels)
                        }
                    }

                    VStack(alignment: .leading, spacing: 12) {
                        sectionTitle("RECOGNIZED TEXT", symbol: "text.viewfinder")
                        if item.recognizedText.isEmpty {
                            Text("No visible text was found in this image.").font(.subheadline).foregroundStyle(.secondary)
                        } else {
                            Text(item.recognizedText)
                                .font(.system(.body, design: .rounded))
                                .foregroundStyle(.primary)
                                .textSelection(.enabled)
                        }
                    }
                    .frame(maxWidth: .infinity, alignment: .leading)
                    .padding(16)
                    .background(Color(uiColor: .secondarySystemBackground), in: RoundedRectangle(cornerRadius: 18))

                    Button {
                        library.toggleReviewQueue(item)
                    } label: {
                        Label(
                            library.isInReviewQueue(item) ? "Remove from review queue" : "Add to review queue",
                            systemImage: library.isInReviewQueue(item) ? "checkmark.circle.fill" : "tray.and.arrow.down"
                        )
                        .frame(maxWidth: .infinity)
                    }
                    .buttonStyle(.bordered)
                    .tint(.cyan)
                    .disabled(!library.canModifyLibrary)

                    similarImages(for: item)

                    Text("Imported \(item.importedAt.formatted(date: .long, time: .shortened)). This is a private copy inside Screenshot Scout.")
                        .font(.footnote)
                        .foregroundStyle(.secondary)
                }
                .padding(20)
            }
            .navigationTitle("Image details")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .topBarTrailing) {
                    Menu {
                        if !item.recognizedText.isEmpty {
                            ShareLink(item: item.recognizedText) { Label("Share recognized text", systemImage: "square.and.arrow.up") }
                        }
                        Button(role: .destructive) { confirmRemoval = true } label: {
                            Label("Remove local copy", systemImage: "trash")
                        }
                        .disabled(!library.canModifyLibrary)
                    } label: {
                        Image(systemName: "ellipsis.circle")
                    }
                }
            }
            .confirmationDialog("Remove this image from Screenshot Scout?", isPresented: $confirmRemoval, titleVisibility: .visible) {
                Button("Remove local copy", role: .destructive) {
                    library.remove(item)
                    dismiss()
                }
                Button("Cancel", role: .cancel) { }
            } message: {
                Text("This removes only the private copy and its search data from Screenshot Scout. The original stays in Photos.")
            }
            .sheet(item: $selectedSimilar) { match in
                ImageDetailView(item: match)
                    .environmentObject(library)
                    .presentationDragIndicator(.visible)
            }
            .onAppear {
                canDescribeOnDevice = FoundationModelsImageDescriber.isAvailable
                savedSceneDescription = item.sceneDescription
                sceneDescriptionDraft = item.sceneDescription ?? ""
            }
            .onDisappear {
                invalidateSceneDescriptionRequest()
            }
            .alert("Could not create scene description", isPresented: sceneDescriptionErrorPresented) {
                Button("OK", role: .cancel) { sceneDescriptionError = nil }
            } message: {
                Text(sceneDescriptionError ?? "Try again or enter a description yourself.")
            }
        }
        .protectsScreenshotScoutContent()
    }

    private var sceneDescriptionSection: some View {
        VStack(alignment: .leading, spacing: 12) {
            sectionTitle("SEARCH DESCRIPTION", symbol: "text.magnifyingglass")
            Text("Add a short description to make this image easier to find. Review and edit model suggestions before saving.")
                .font(.system(.caption, design: .rounded))
                .foregroundStyle(.secondary)

            if canDescribeOnDevice {
                Button {
                    Task { await describeSceneOnDevice() }
                } label: {
                    HStack {
                        if isDescribingOnDevice {
                            ProgressView().tint(.cyan)
                        } else {
                            Image(systemName: "sparkles")
                        }
                        Text(isDescribingOnDevice ? "Describing on this device…" : "Suggest description on this device")
                    }
                    .frame(maxWidth: .infinity)
                }
                .buttonStyle(.bordered)
                .tint(.cyan)
                .disabled(isDescribingOnDevice || !library.canModifyLibrary)
            } else {
                Text("Automatic descriptions require iOS 27, Apple Intelligence, and an available on-device model with image support.")
                    .font(.system(.caption, design: .rounded))
                    .foregroundStyle(.secondary)
            }

            TextEditor(text: sceneDescriptionBinding)
                .font(.system(.subheadline, design: .rounded))
                .frame(minHeight: 88)
                .scrollContentBackground(.hidden)
                .padding(8)
                .background(Color(uiColor: .tertiarySystemGroupedBackground), in: RoundedRectangle(cornerRadius: 12))

            HStack {
                Button("Save searchable description") {
                    saveSceneDescription()
                }
                .buttonStyle(.borderedProminent)
                .tint(.cyan)
                .disabled(sceneDescriptionDraft.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty
                          || sceneDescriptionDraft.trimmingCharacters(in: .whitespacesAndNewlines) == savedSceneDescription
                          || !library.canModifyLibrary)

                if savedSceneDescription != nil {
                    Button("Clear", role: .destructive) {
                        clearSceneDescription()
                    }
                    .buttonStyle(.bordered)
                    .disabled(!library.canModifyLibrary)
                }
            }
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .padding(16)
        .background(Color(uiColor: .secondarySystemBackground), in: RoundedRectangle(cornerRadius: 18))
    }

    @MainActor
    private func describeSceneOnDevice() async {
        guard canDescribeOnDevice, !isDescribingOnDevice else { return }
        let requestID = UUID()
        sceneDescriptionRequestID = requestID
        let startingRevision = sceneDescriptionRevision
        isDescribingOnDevice = true
        defer {
            if sceneDescriptionRequestID == requestID { isDescribingOnDevice = false }
        }
        do {
            let suggestion = try await FoundationModelsImageDescriber.describe(
                imageURL: library.imageURL(for: item)
            )
            guard sceneDescriptionRequestID == requestID,
                  sceneDescriptionRevision == startingRevision,
                  library.images.contains(where: { $0.id == item.id }) else { return }
            sceneDescriptionDraft = suggestion
            sceneDescriptionRevision &+= 1
        } catch {
            guard sceneDescriptionRequestID == requestID,
                  sceneDescriptionRevision == startingRevision,
                  library.images.contains(where: { $0.id == item.id }) else { return }
            canDescribeOnDevice = FoundationModelsImageDescriber.isAvailable
            sceneDescriptionError = error.localizedDescription
        }
    }

    private func saveSceneDescription() {
        invalidateSceneDescriptionRequest()
        do {
            try library.updateSceneDescription(for: item.id, description: sceneDescriptionDraft)
            let value = sceneDescriptionDraft.trimmingCharacters(in: .whitespacesAndNewlines)
            sceneDescriptionDraft = value
            savedSceneDescription = value
        } catch {
            sceneDescriptionError = error.localizedDescription
        }
    }

    private func clearSceneDescription() {
        invalidateSceneDescriptionRequest()
        do {
            try library.updateSceneDescription(for: item.id, description: nil)
            sceneDescriptionDraft = ""
            savedSceneDescription = nil
        } catch {
            sceneDescriptionError = error.localizedDescription
        }
    }

    private var sceneDescriptionErrorPresented: Binding<Bool> {
        Binding(get: { sceneDescriptionError != nil }, set: { if !$0 { sceneDescriptionError = nil } })
    }

    private var sceneDescriptionBinding: Binding<String> {
        Binding(
            get: { sceneDescriptionDraft },
            set: { value in
                sceneDescriptionRevision &+= 1
                sceneDescriptionDraft = value
            }
        )
    }

    private func invalidateSceneDescriptionRequest() {
        sceneDescriptionRevision &+= 1
        sceneDescriptionRequestID = UUID()
        isDescribingOnDevice = false
    }

    @ViewBuilder
    private func similarImages(for item: IndexedImage) -> some View {
        VStack(alignment: .leading, spacing: 12) {
            HStack {
                sectionTitle("CLOSEST IMAGES", symbol: "square.on.square")
                Spacer()
                if library.isFindingSimilar && library.similarityTargetID == item.id {
                    Button("Cancel") { library.cancelSimilaritySearch() }
                        .font(.system(.caption, design: .rounded, weight: .semibold))
                        .foregroundStyle(.cyan)
                } else {
                    Button {
                        Task { await library.findSimilar(to: item) }
                    } label: {
                        Text(library.similarityTargetID == item.id ? "Refresh" : "Find")
                            .font(.system(.caption, design: .rounded, weight: .semibold))
                            .foregroundStyle(.cyan)
                    }
                    .disabled(library.isFindingSimilar || library.images.count < 2)
                }
            }

            Text("Vision ranks local images by visual similarity. Review each suggestion yourself; none are removed automatically.")
                .font(.system(.caption, design: .rounded))
                .foregroundStyle(.secondary)

            if library.similarityTargetID == item.id {
                if library.isFindingSimilar {
                    HStack(spacing: 9) {
                        ProgressView().tint(.cyan)
                        Text("Comparing selected images on this device…")
                            .font(.footnote).foregroundStyle(.secondary)
                    }
                } else if library.similarMatches.isEmpty {
                    Text("No other indexed images are available to compare.")
                        .font(.footnote).foregroundStyle(.secondary)
                } else {
                    ScrollView(.horizontal, showsIndicators: false) {
                        HStack(alignment: .top, spacing: 11) {
                            ForEach(0..<library.similarMatches.count, id: \.self) { index in
                                let result = library.similarMatches[index]
                                if let match = library.images.first(where: { $0.id == result.assetID }) {
                                    Button { selectedSimilar = match } label: {
                                        ClosestImageCard(item: match, url: library.imageURL(for: match), rank: index + 1)
                                    }
                                    .buttonStyle(.plain)
                                }
                            }
                        }
                    }
                }
            }
        }
        .padding(16)
        .background(Color(uiColor: .secondarySystemBackground), in: RoundedRectangle(cornerRadius: 18))
    }

    private func sectionTitle(_ title: String, symbol: String) -> some View {
        Label(title, systemImage: symbol)
            .font(.system(.caption, design: .rounded, weight: .bold))
            .tracking(1.1)
            .foregroundStyle(.secondary)
    }
}

private struct ClosestImageCard: View {
    let item: IndexedImage
    let url: URL
    let rank: Int

    var body: some View {
        VStack(alignment: .leading, spacing: 7) {
            Group {
                if let image = UIImage(contentsOfFile: url.path) {
                    Image(uiImage: image).resizable().scaledToFill()
                } else {
                    Rectangle().fill(.secondary.opacity(0.2))
                        .overlay(Image(systemName: "photo").foregroundStyle(.secondary))
                }
            }
            .frame(width: 118, height: 92)
            .clipped()
            Text("Suggestion \(rank)")
                .font(.system(.caption, design: .rounded, weight: .semibold))
                .foregroundStyle(.primary)
                .lineLimit(1)
        }
        .frame(width: 118, alignment: .leading)
    }
}

private struct FlowLabels: View {
    let labels: [String]

    var body: some View {
        LazyVGrid(columns: [GridItem(.adaptive(minimum: 100), alignment: .leading)], alignment: .leading, spacing: 8) {
            ForEach(labels, id: \.self) { label in
                Text(label.capitalized)
                    .font(.system(.caption, design: .rounded, weight: .medium))
                    .padding(.horizontal, 11)
                    .padding(.vertical, 8)
                    .background(Color.cyan.opacity(0.13), in: Capsule())
                    .foregroundStyle(Color.cyan)
            }
        }
    }
}
