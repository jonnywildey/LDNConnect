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

    @State private var refreshID = 0
    @State private var arrivals: [Arrival] = []
    @State private var isLoading = true
    @State private var errorMessage: String?
    @State private var lastUpdated: Date?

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
                await fetchArrivals()
            }
        }
    }

    private var arrivalsList: some View {
        List {
            ForEach(arrivals) { arrival in
                NavigationLink(destination: JourneyView(arrival: arrival, mode: mode)) {
                    ArrivalRowView(arrival: arrival, mode: mode)
                }
            }
            if let updated = lastUpdated {
                TimelineView(.periodic(from: updated, by: 10)) { context in
                    Text(updatedText(from: updated, at: context.date))
                        .font(.caption2)
                        .foregroundStyle(.tertiary)
                        .frame(maxWidth: .infinity, alignment: .center)
                }
                .listRowBackground(Color.clear)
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
            if fetched.isEmpty {
                arrivals = await resolveChildArrivals()
            } else {
                arrivals = fetched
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

    private func updatedText(from date: Date, at now: Date) -> String {
        let seconds = max(0, Int(now.timeIntervalSince(date)))
        if seconds < 10 {
            return "Just updated"
        }
        if seconds < 60 {
            let bucket = ((seconds / 10) + 1) * 10
            if bucket >= 60 { return "Updated less than 1m ago" }
            return "Updated less than \(bucket)s ago"
        }
        if seconds < 3600 {
            let minutes = (seconds / 60) + 1
            return "Updated less than \(minutes)m ago"
        }
        return "Updated over 1h ago"
    }

    // Best-effort: fetch stop detail, then fetch arrivals for all children in parallel.
    // Any individual child failure is silently ignored so partial results still show.
    private func resolveChildArrivals() async -> [Arrival] {
        guard let detail = try? await TFLService.shared.fetchStopDetail(stopId: stop.id),
              !detail.children.isEmpty else { return [] }

        let childArrivals = await withTaskGroup(of: [Arrival].self) { group in
            for child in detail.children {
                group.addTask {
                    (try? await TFLService.shared.fetchArrivals(stopId: child.naptanId)) ?? []
                }
            }
            return await group.reduce(into: []) { $0 += $1 }
        }
        return childArrivals.sorted { $0.timeToStation < $1.timeToStation }
    }
}
