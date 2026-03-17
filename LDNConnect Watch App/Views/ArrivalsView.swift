//
//  ArrivalsView.swift
//  LDNTransport Watch App
//
//  Created by Jonny Wildey on 18/02/2026.
//

import SwiftUI

struct ArrivalsView: View {
    let stop: Stop
    let mode: TransportMode

    @Environment(\.scenePhase) private var scenePhase
    @State private var refreshID = 0
    @State private var arrivals: [Arrival] = []
    @State private var isLoading = true
    @State private var errorMessage: String?
    @State private var lastUpdated: Date?

    private var incomingArrivals: [Arrival] { arrivals.filter { !$0.isDeparture } }
    private var outgoingDepartures: [Arrival] { arrivals.filter { $0.isDeparture } }

    var body: some View {
        Group {
            if isLoading && arrivals.isEmpty {
                loadingView
            } else if let error = errorMessage, arrivals.isEmpty {
                errorView(message: error)
            } else if arrivals.isEmpty {
                emptyView
            } else {
                arrivalsList
            }
        }
        .navigationTitle(stop.commonName)
        .toolbar {
            ToolbarItem(placement: .topBarTrailing) {
                Button {
                    refreshID += 1
                } label: {
                    Image(systemName: "arrow.clockwise")
                }
                .disabled(isLoading)
            }
        }
        .task(id: refreshID) {
            await fetchArrivals()
            while !Task.isCancelled {
                try? await Task.sleep(for: .seconds(30))
                guard !Task.isCancelled else { break }
                if scenePhase == .active {
                    await fetchArrivals()
                }
            }
        }
        .onChange(of: scenePhase) { _, newPhase in
            if newPhase == .active {
                refreshID += 1
            }
        }
    }

    private var arrivalsList: some View {
        ScrollViewReader { proxy in
            List {
                if outgoingDepartures.isEmpty {
                    ForEach(incomingArrivals) { arrival in
                        NavigationLink(destination: JourneyView(arrival: arrival, mode: mode)) {
                            ArrivalRowView(arrival: arrival, mode: mode)
                        }
                    }
                } else {
                    if !incomingArrivals.isEmpty {
                        Section("Arrivals") {
                            Button {
                                withAnimation { proxy.scrollTo("departures", anchor: .top) }
                            } label: {
                                Label("Jump to Departures", systemImage: "arrow.down")
                                    .font(.caption2)
                                    .foregroundStyle(.secondary)
                            }
                            .listRowBackground(Color.clear)

                            ForEach(incomingArrivals) { arrival in
                                NavigationLink(destination: JourneyView(arrival: arrival, mode: mode)) {
                                    ArrivalRowView(arrival: arrival, mode: mode)
                                }
                            }
                        }
                    }
                    Section("Departures") {
                        ForEach(outgoingDepartures) { arrival in
                            NavigationLink(destination: JourneyView(arrival: arrival, mode: mode)) {
                                ArrivalRowView(arrival: arrival, mode: mode)
                            }
                        }
                    }
                    .id("departures")
                }
                if let updated = lastUpdated {
                    TimelineView(.periodic(from: updated, by: 30)) { context in
                        Text(formatUpdatedText(from: updated, at: context.date))
                            .font(.caption2)
                            .foregroundStyle(.tertiary)
                            .frame(maxWidth: .infinity, alignment: .center)
                    }
                    .listRowBackground(Color.clear)
                }
            }
        }
    }

    private var loadingView: some View {
        VStack(spacing: 8) {
            ProgressView()
            Text("Loading arrivals...")
                .font(.caption)
                .foregroundStyle(.secondary)
        }
    }

    private var emptyView: some View {
        VStack(spacing: 8) {
            Image(systemName: "clock")
                .font(.title)
                .foregroundStyle(.secondary)
            Text("No arrivals")
                .font(.headline)
            Text("No arrivals predicted at this stop")
                .font(.caption)
                .foregroundStyle(.secondary)
                .multilineTextAlignment(.center)
        }
        .padding()
    }

    private func errorView(message: String) -> some View {
        VStack(spacing: 8) {
            Image(systemName: "exclamationmark.triangle")
                .font(.title)
                .foregroundStyle(.orange)
            Text("Error")
                .font(.headline)
            Text(message)
                .font(.caption)
                .foregroundStyle(.secondary)
                .multilineTextAlignment(.center)
            Button("Retry") {
                refreshID += 1
            }
            .buttonStyle(.bordered)
        }
        .padding()
    }

    @MainActor
    private func fetchArrivals() async {
        if arrivals.isEmpty {
            isLoading = true
        }
        errorMessage = nil

        do {
            let fetched = try await TFLService.shared.fetchArrivals(stopId: stop.id)
            let hasDepartureLines = stop.lineIds.contains { Self.arrivalDeparturesLineIds.contains($0) }

            if fetched.isEmpty || hasDepartureLines {
                let resolved = await resolveChildArrivals()
                arrivals = deduped(fetched + resolved)
            } else {
                arrivals = deduped(fetched)
            }
            lastUpdated = Date()
            errorMessage = nil
        } catch {
            guard !Task.isCancelled else { return }
            if arrivals.isEmpty {
                errorMessage = error.localizedDescription
            }
        }

        isLoading = false
    }

    // Line IDs that support the ArrivalDepartures endpoint (Overground + Elizabeth line only)
    private static let arrivalDeparturesLineIds: Set<String> = [
        "elizabeth",
        "london-overground", "weaver", "mildmay", "windrush",
        "lioness", "suffragette", "liberty", "meridian"
    ]

    // Best-effort: fetch stop detail and resolve arrivals/departures for all children in parallel.
    // Falls back to querying the stop itself if it has no children (e.g. direct terminus stop).
    // Any individual request failure is silently ignored so partial results still show.
    private func resolveChildArrivals() async -> [Arrival] {
        let detail = try? await TFLService.shared.fetchStopDetail(stopId: stop.id)
        let stopIds = detail.flatMap { $0.children.isEmpty ? nil : $0.children.map { $0.naptanId } }
                      ?? [stop.id]

        let supportedLineIds = stop.lineIds.filter {
            Self.arrivalDeparturesLineIds.contains($0)
        }

        let combined = await withTaskGroup(of: [Arrival].self) { group in
            for stopId in stopIds {
                group.addTask {
                    (try? await TFLService.shared.fetchArrivals(stopId: stopId)) ?? []
                }
                for lineId in supportedLineIds {
                    group.addTask {
                        (try? await TFLService.shared.fetchArrivalDepartures(stopId: stopId, lineId: lineId)) ?? []
                    }
                }
            }
            var results: [Arrival] = []
            for await batch in group { results += batch }
            return results
        }

        return deduped(combined)
    }

    private func deduped(_ arrivals: [Arrival]) -> [Arrival] {
        var seen = Set<String>()
        return arrivals.filter { seen.insert($0.id).inserted }
            .sorted { $0.timeToStation < $1.timeToStation }
    }
}
