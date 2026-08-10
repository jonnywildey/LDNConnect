//
//  StopListView.swift
//  LDNTransport Watch App
//
//  Created by Jonny Wildey on 18/02/2026.
//

import SwiftUI
import MapKit

struct StopListView: View {
    let mode: TransportMode

    @Environment(\.scenePhase) var scenePhase
    @EnvironmentObject var locationManager: LocationManager
    @State private var stops: [Stop] = []
    @State private var isLoading = false
    @State private var errorMessage: String?
    @State private var showMap = false
    @State private var fetchTask: Task<Void, Never>?
    @State private var lastUpdated: Date?
    @State private var lastFetchedLocation: Coordinate?

    var body: some View {
        Group {
            if locationManager.permissionDenied {
                permissionDeniedView
            } else if !locationManager.hasPermission {
                requestPermissionView
            } else if (isLoading || locationManager.isLoading) && stops.isEmpty {
                loadingView
            } else if let error = errorMessage ?? locationManager.errorMessage {
                errorView(message: error)
            } else if stops.isEmpty {
                emptyView
            } else if showMap {
                mapView
            } else {
                stopsList
            }
        }
        .navigationTitle(mode.displayName)
        .toolbar {
            ToolbarItem(placement: .topBarTrailing) {
                Button {
                    lastFetchedLocation = nil
                    locationManager.requestLocation()
                } label: {
                    Image(systemName: "arrow.clockwise")
                }
                .disabled(isLoading || locationManager.isLoading)
            }
            if !stops.isEmpty {
                ToolbarItem(placement: .bottomBar) {
                    Button {
                        showMap.toggle()
                    } label: {
                        Image(systemName: showMap ? "list.bullet" : "map")
                    }
                }
            }

            ToolbarItem(placement: .bottomBar) {
                Spacer()
            }
        }
        .onAppear {
            if locationManager.hasPermission {
                if let location = locationManager.location {
                    scheduleFetch(lat: location.latitude, lon: location.longitude)
                } else {
                    locationManager.requestLocation()
                }
            }
        }
        .onChange(of: locationManager.location) { _, newLocation in
            if let location = newLocation, shouldRefetch(newLocation: location) {
                scheduleFetch(lat: location.latitude, lon: location.longitude)
            }
        }
        .onChange(of: scenePhase) { _, phase in
            if phase == .active {
                lastFetchedLocation = nil
                locationManager.requestLocation()
            }
        }
    }

    private var stopsList: some View {
        List {
            ForEach(stops) { stop in
                NavigationLink(destination: ArrivalsView(stop: stop, mode: mode)) {
                    StopRowView(stop: stop, mode: mode)
                }
            }
            Group {
                if let updated = lastUpdated {
                    TimelineView(.periodic(from: updated, by: 30)) { context in
                        Text(formatUpdatedText(from: updated, at: context.date))
                    }
                }
            }
            .font(.caption2)
            .foregroundStyle(.tertiary)
            .frame(maxWidth: .infinity, alignment: .center)
            .listRowBackground(Color.clear)
        }
        .refreshable {
            lastFetchedLocation = nil
            locationManager.requestLocation()
        }
    }

    private var mapView: some View {
        StopMapView(stops: stops, mode: mode, userLocation: locationManager.location)
    }

    private var loadingView: some View {
        VStack(spacing: 8) {
            ProgressView()
            Text("Finding \(mode.displayName.lowercased())...")
                .font(.caption)
                .foregroundStyle(.secondary)
        }
    }

    private var emptyView: some View {
        ScrollView {
            VStack(spacing: 8) {
                Image(systemName: mode.icon)
                    .font(.title)
                    .foregroundStyle(.secondary)
                Text("No \(mode.displayName.lowercased()) nearby")
                    .font(.headline)
                Text("Try moving closer or increase search area")
                    .font(.caption)
                    .foregroundStyle(.secondary)
                    .multilineTextAlignment(.center)
            }
            .padding()
        }
        .refreshable {
            locationManager.requestLocation()
        }
    }

    private var requestPermissionView: some View {
        ScrollView {
            VStack(spacing: 8) {
                Image(systemName: "location.circle")
                    .font(.title3)
                    .foregroundStyle(.blue)
                Text("Nearby \(mode.displayName)")
                    .font(.headline)
                Text("Your location is used to show \(mode.displayName.lowercased()) closest to you and their live arrivals.")
                    .font(.caption2)
                    .foregroundStyle(.secondary)
                    .multilineTextAlignment(.center)
                    .fixedSize(horizontal: false, vertical: true)
                Button("Continue") {
                    locationManager.requestPermission()
                }
                .buttonStyle(.borderedProminent)
                .padding(.top, 4)
            }
            .padding(.horizontal, 4)
        }
    }

    private var permissionDeniedView: some View {
        ScrollView {
            VStack(spacing: 8) {
                Image(systemName: "location.slash")
                    .font(.title3)
                    .foregroundStyle(.red)
                Text("Location Off")
                    .font(.headline)
                Text("Nearby \(mode.displayName.lowercased()) can't be shown without location. You can turn it on in Settings › Privacy & Security › Location Services › LDNConnect.")
                    .font(.caption2)
                    .foregroundStyle(.secondary)
                    .multilineTextAlignment(.center)
                    .fixedSize(horizontal: false, vertical: true)
            }
            .padding(.horizontal, 4)
        }
    }

    private func errorView(message: String) -> some View {
        ScrollView {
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
                    locationManager.requestLocation()
                }
                .buttonStyle(.bordered)
            }
            .padding()
        }
        .refreshable {
            locationManager.requestLocation()
        }
    }

    private func shouldRefetch(newLocation: Coordinate) -> Bool {
        guard let last = lastFetchedLocation else { return true }
        let latDiff = (newLocation.latitude - last.latitude) * 111_000
        let lonDiff = (newLocation.longitude - last.longitude) * 111_000 * cos(last.latitude * .pi / 180)
        let distance = sqrt(latDiff * latDiff + lonDiff * lonDiff)
        return distance >= 20
    }

    private func scheduleFetch(lat: Double, lon: Double) {
        fetchTask?.cancel()
        fetchTask = Task {
            try? await Task.sleep(for: .milliseconds(300))
            guard !Task.isCancelled else { return }
            await fetchStops(lat: lat, lon: lon)
        }
    }

    @MainActor
    private func fetchStops(lat: Double, lon: Double) async {
        isLoading = true
        errorMessage = nil

        do {
            stops = try await TFLService.shared.fetchNearbyStops(lat: lat, lon: lon, mode: mode)
            lastFetchedLocation = Coordinate(CLLocationCoordinate2D(latitude: lat, longitude: lon))
            lastUpdated = Date()
            errorMessage = nil
        } catch {
            guard !Task.isCancelled else { return }
            errorMessage = error.localizedDescription
        }

        isLoading = false
    }
}

// MARK: - Map View

struct StopMapView: View {
    let stops: [Stop]
    let mode: TransportMode
    let userLocation: Coordinate?

    @State private var selectedStop: Stop?
    @State private var position: MapCameraPosition = .automatic

    var body: some View {
        Map(position: $position) {
                // User location
                if let location = userLocation {
                    Annotation("You", coordinate: CLLocationCoordinate2D(latitude: location.latitude, longitude: location.longitude)) {
                        Circle()
                            .fill(.blue)
                            .frame(width: 12, height: 12)
                            .overlay(
                                Circle()
                                    .stroke(.white, lineWidth: 2)
                            )
                    }
                }

                // Stop markers
                ForEach(stops) { stop in
                    Annotation(
                        stop.displayLabel ?? "",
                        coordinate: CLLocationCoordinate2D(latitude: stop.lat, longitude: stop.lon)
                    ) {
                        Button {
                            selectedStop = stop
                        } label: {
                            StopMarkerView(stop: stop, mode: mode)
                        }
                        .buttonStyle(.plain)
                    }
                }
            }
            .mapStyle(.standard)
            .navigationDestination(item: $selectedStop) { stop in
                ArrivalsView(stop: stop, mode: mode)
            }
    }
}

struct StopMarkerView: View {
    let stop: Stop
    let mode: TransportMode

    var body: some View {
        ZStack {
            Circle()
                .fill(mode == .bus ? .red : .blue)
                .frame(width: 28, height: 28)

            if let letter = stop.displayLabel {
                Text(letter)
                    .font(.system(size: 12, weight: .bold, design: .rounded))
                    .foregroundStyle(.white)
            } else {
                Image(systemName: mode.icon)
                    .font(.system(size: 12))
                    .foregroundStyle(.white)
            }
        }
    }
}

extension Stop: Hashable {
    func hash(into hasher: inout Hasher) {
        hasher.combine(id)
    }

    static func == (lhs: Stop, rhs: Stop) -> Bool {
        lhs.id == rhs.id
    }
}
