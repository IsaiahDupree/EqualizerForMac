import SwiftUI

/// Searchable browser over the bundled headphone library.
/// Browse freely. Only an explicit, entitled Apply can change the live EQ.
struct PresetBrowserView: View {
    @Bindable var app: AppState
    @Environment(\.dismiss) private var dismiss

    @State private var searchText = ""
    @State private var category: String?
    @State private var results: [AutoEqPreset] = []
    @State private var showingPaywall = false

    @State private var pending: AutoEqPreset?
    @State private var hiddenByCategory = false
    @State private var lastObservedMatch: ProductJourneyTracker.Step?

    private let store = PresetStore.shared

    var body: some View {
        // Keep just one AppKit sheet. A second sheet can hold Apple's purchase
        // confirmation in the presentation queue until the customer taps Not now.
        NavigationStack {
            browser
                .navigationDestination(isPresented: $showingPaywall) {
                    ProPaywallSheet(app: app, headphone: pending)
                }
        }
        .frame(width: 460, height: 540)
        .onAppear {
            refresh()
            app.journey.observeStep(.finderOpened)
        }
        .task(id: searchText) {
            // Count stable result states only. The query and the preset never leave this view.
            guard !searchText.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty else {
                lastObservedMatch = nil
                return
            }
            do { try await Task.sleep(for: .milliseconds(500)) } catch { return }
            recordResult()
        }
        .onDisappear { Task { await app.journey.flush() } }
    }

    private var browser: some View {
        VStack(spacing: 0) {
            header
            Divider()
            searchBar
            categoryChips
            if !app.license.canUse(.autoEqLibrary) {
                Text("Search for free. Applying a correction requires Pro.")
                    .font(.caption).foregroundStyle(.secondary).padding(.bottom, 8)
            }
            Divider()
            // Keep the search field and filter chips still when results disappear.
            resultsList
                .frame(maxWidth: .infinity, maxHeight: .infinity)
            if let pending, app.license.canUse(.autoEqLibrary) {
                Divider()
                HStack {
                    Text(pending.displayName).lineLimit(2)
                    Spacer()
                    Button("Apply") { apply(pending) }
                }.padding(12)
            }
            Divider()
            opraCredit
        }
    }

    // MARK: Header

    private var header: some View {
        HStack {
            VStack(alignment: .leading, spacing: 1) {
                Text("Headphone Presets").font(.headline)
                Text(EQText.format("%@ total", store.totalCount.formatted()))
                    .font(.caption2).foregroundStyle(.secondary)
            }
            Spacer()
            Button("Done") { dismiss() }.keyboardShortcut(.defaultAction)
        }
        .padding(12)
    }

    // MARK: Search + filters

    private var searchBar: some View {
        HStack(spacing: 6) {
            Image(systemName: "magnifyingglass").foregroundStyle(.secondary)
            TextField("Search e.g. HD 600, AirPods, Moondrop…", text: $searchText)
                .textFieldStyle(.plain)
            if !searchText.isEmpty {
                Button { searchText = "" } label: { Image(systemName: "xmark.circle.fill") }
                    .buttonStyle(.plain).foregroundStyle(.tertiary)
            }
        }
        .padding(8)
        .background(.quaternary.opacity(0.5), in: RoundedRectangle(cornerRadius: 8))
        .padding(.horizontal, 12).padding(.top, 8)
        .onChange(of: searchText) { _, _ in refresh() }
    }

    private var categoryChips: some View {
        HStack(spacing: 6) {
            chip("All", value: nil)
            ForEach(store.categories(), id: \.self) { chip($0.capitalized, value: $0) }
            Spacer()
        }
        .padding(.horizontal, 12).padding(.vertical, 8)
    }

    private func chip(_ label: String, value: String?) -> some View {
        let selected = category == value
        return Button(LocalizedStringKey(label)) { category = value; refresh(); recordResult() }
            .buttonStyle(.plain)
            .font(.caption.weight(selected ? .semibold : .regular))
            .padding(.horizontal, 10).padding(.vertical, 4)
            .background(selected ? Color.accentColor.opacity(0.25) : Color.clear,
                        in: Capsule())
            .overlay(Capsule().stroke(.quaternary, lineWidth: selected ? 0 : 1))
    }

    // MARK: Results

    private var resultsList: some View {
        Group {
            if hiddenByCategory {
                ContentUnavailableView {
                    Label("Matches in other categories", systemImage: "headphones")
                } actions: {
                    Button("Show all matches") {
                        app.journey.observeStep(.showAllMatches)
                        category = nil
                        refresh()
                        recordResult()
                    }
                }
            } else if results.isEmpty {
                ContentUnavailableView("No matches", systemImage: "headphones",
                                       description: Text("Try a different model name."))
            } else {
                List(results) { preset in
                    Button { apply(preset) } label: {
                        HStack {
                            row(preset)
                            if app.license.canUse(.autoEqLibrary) {
                                Text("Apply").foregroundStyle(Color.accentColor)
                            } else {
                                Label("Apply with Pro", systemImage: "lock.fill")
                                    .foregroundStyle(Color.accentColor)
                            }
                        }
                    }
                        .buttonStyle(.plain)
                        .contextMenu {
                            if let url = preset.sourceURL {
                                Link("Published preset", destination: url)
                            }
                            if preset.dataLicense == "CC BY-SA 4.0" {
                                Link("CC BY-SA 4.0", destination: URL(string: "https://creativecommons.org/licenses/by-sa/4.0/")!)
                            }
                        }
                }
                .listStyle(.plain)
            }
        }
    }

    /// Attribution and freely downloadable source data remain available without Pro access.
    private var opraCredit: some View {
        HStack(spacing: 8) {
            if let url = Bundle.main.url(forResource: "OPRA-logo", withExtension: "png"),
               let logo = NSImage(contentsOf: url) {
                Image(nsImage: logo).resizable().scaledToFit().frame(width: 52, height: 24)
                    .padding(3).background(.white, in: RoundedRectangle(cornerRadius: 3))
                    .accessibilityLabel("OPRA")
            }
            VStack(alignment: .leading, spacing: 2) {
                Link("OPRA — Open headphone EQ database", destination: URL(string: "https://github.com/opra-project/OPRA")!)
                Link("Beats preset data · CC BY-SA 4.0", destination: URL(string: "https://github.com/IsaiahDupree/EqualizerForMac/tree/main/Tools/headphone_presets/opra")!)
            }
            .font(.caption2)
            Spacer(minLength: 0)
        }
        .padding(.horizontal, 12).padding(.vertical, 8)
    }

    private func row(_ preset: AutoEqPreset) -> some View {
        HStack(spacing: 8) {
            VStack(alignment: .leading, spacing: 1) {
                Text(preset.model).font(.callout)
                Text(preset.source).font(.caption2).foregroundStyle(.secondary)
            }
            Spacer()
            Text(LocalizedStringKey(preset.category.capitalized))
                .font(.caption2).foregroundStyle(.secondary)
                .padding(.horizontal, 6).padding(.vertical, 2)
                .background(.quaternary.opacity(0.5), in: Capsule())
        }
        .contentShape(Rectangle())
        .padding(.vertical, 2)
    }

    // MARK: Actions

    private func refresh() {
        pending = nil
        let response = store.browserResults(searchText, category: category)
        results = response.rows
        hiddenByCategory = response.hiddenByCategory
    }

    private func recordResult() {
        guard !searchText.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty else { return }
        let outcome: ProductJourneyTracker.Step = hiddenByCategory
            ? .filteredOut : (results.isEmpty ? .noResults : .resultsFound)
        guard lastObservedMatch != outcome else { return }
        lastObservedMatch = outcome
        app.journey.observeStep(outcome)
    }

    private func apply(_ preset: AutoEqPreset) {
        recordResult()
        app.journey.observeStep(.applyRequested)
        guard app.license.canUse(.autoEqLibrary) else {
            pending = preset
            app.journey.observeStep(.headphonePaywall)
            app.license.paywallShown()
            showingPaywall = true
            return
        }
        // Do not auto-change sound when a delayed purchase or restore arrives.
        if app.applyAutoEq(preset) { dismiss() }
    }
}
