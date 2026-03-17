//
//  JourneyView.swift
//  LDNTransport Watch App
//
//  Created by Jonny Wildey on 18/02/2026.
//

import SwiftUI

struct JourneyView: View {
    let arrival: Arrival
    let mode: TransportMode

    @State private var stops: [Arrival] = []
    @State private var isLoading = true
    @State private var errorMessage: String?

    var body: some View {
        Group {
            if isLoading {
                loadingView
            } else if let error = errorMessage {
                errorView(message: error)
            } else if stops.isEmpty {
                emptyView
            } else {
                journeyList
            }
        }
        .navigationTitle("\(arrival.lineName) Journey")
        .task {
            await fetchJourney()
        }
    }

    private var journeyList: some View {
        List {
            ForEach(stops) { stop in
                JourneyStopRowView(
                    stop: stop,
                    isCurrentStop: stop.stationName == arrival.stationName
                )
            }
        }
    }

    private var loadingView: some View {
        VStack(spacing: 8) {
            ProgressView()
            Text("Loading journey...")
                .font(.caption)
                .foregroundStyle(.secondary)
        }
    }

    private var emptyView: some View {
        VStack(spacing: 8) {
            Image(systemName: mode.icon)
                .font(.title)
                .foregroundStyle(.secondary)
            Text("No stops found")
                .font(.headline)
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
                Task {
                    await fetchJourney()
                }
            }
            .buttonStyle(.bordered)
        }
        .padding()
    }

    private func fetchJourney() async {
        isLoading = true
        errorMessage = nil

        do {
            if arrival.isDeparture, let destination = arrival.destinationName {
                stops = try await TFLService.shared.fetchRouteStops(
                    lineId: arrival.lineName.lowercased(),
                    destinationName: destination
                )
            } else {
                stops = try await TFLService.shared.fetchVehicleArrivals(vehicleId: arrival.vehicleId)
            }
            errorMessage = nil
        } catch {
            errorMessage = error.localizedDescription
        }

        isLoading = false
    }
}

struct JourneyStopRowView: View {
    let stop: Arrival
    let isCurrentStop: Bool

    var body: some View {
        HStack(spacing: 8) {
            // Timeline indicator
            Circle()
                .fill(isCurrentStop ? Color.blue : Color.gray.opacity(0.5))
                .frame(width: 8, height: 8)

            VStack(alignment: .leading, spacing: 2) {
                Text(stop.shortStationName)
                    .font(isCurrentStop ? .caption.bold() : .caption)
                    .foregroundStyle(isCurrentStop ? .primary : .secondary)
                    .minimumScaleFactor(0.8)
                    .lineLimit(2)
            }

            Spacer()

            Text(stop.formattedTime)
                .font(.system(.caption2, design: .rounded, weight: .medium))
                .foregroundStyle(stop.timeToStation >= 0 && stop.minutesToArrival <= 2 ? .green : .primary)
        }
        .padding(.vertical, 2)
        .listRowBackground(isCurrentStop ? Color.blue.opacity(0.15) : Color.clear)
    }
}
