//
//  FavouritesListView.swift
//  LDNConnect Watch App
//
//  Created by Jonny Wildey on 18/02/2026.
//

import SwiftUI

struct FavouritesListView: View {
    @EnvironmentObject var favouritesManager: FavouritesManager
    @State private var stops: [Stop] = []
    @State private var isLoading = false
    @State private var errorMessage: String? = nil

    var body: some View {
        List {
            if isLoading && stops.isEmpty {
                ProgressView("Loading starred...")
                    .progressViewStyle(.circular)
                    .padding()
                    .frame(maxWidth: .infinity)
                    .listRowBackground(Color.clear)
            } else if let errorMessage = errorMessage {
                VStack(spacing: 8) {
                    Text("Error Loading Starred")
                        .font(.headline)
                    Text(errorMessage)
                        .font(.caption)
                        .foregroundStyle(.secondary)
                        .multilineTextAlignment(.center)
                    Button("Retry") { Task { await loadStarred() } }
                        .buttonStyle(.bordered)
                        .tint(.blue)
                }
                .padding()
                .listRowBackground(Color.clear)
            } else if stops.isEmpty {
                VStack(spacing: 8) {
                    Image(systemName: "star")
                        .font(.system(size: 32))
                        .foregroundStyle(.yellow)
                    Text("No Starred Stops")
                        .font(.headline)
                    Text("Tap the star icon on any stop to add it to your starred stops.")
                        .font(.caption)
                        .foregroundStyle(.secondary)
                        .multilineTextAlignment(.center)
                }
                .padding()
                .frame(maxWidth: .infinity)
                .listRowBackground(Color.clear)
            } else {
                ForEach(stops) { stop in
                    let stopMode = favouritesManager.modeForFavourite(stopId: stop.id)
                    NavigationLink(destination: ArrivalsView(stop: stop, mode: stopMode)) {
                        StopRowView(stop: stop, mode: stopMode)
                    }
                    .listRowBackground(favouritesManager.isFavourite(stopId: stop.id) ? Color.yellow.opacity(0.1) : Color.clear)
                }
            }
        }
        .navigationTitle("Starred")
        .onAppear {
            if stops.isEmpty {
                Task { await loadStarred() }
            }
        }
        .onChange(of: favouritesManager.favouriteStopIds) { _, newIds in
            stops = stops.filter { newIds.contains($0.id) }
        }
        .refreshable {
            await loadStarred()
        }
    }

    private func loadStarred() async {
        isLoading = true
        errorMessage = nil

        let starredIds = favouritesManager.getAllFavourites()

        guard !starredIds.isEmpty else {
            stops = []
            isLoading = false
            return
        }

        do {
            let ids = Array(starredIds)
            stops = try await withThrowingTaskGroup(of: Stop.self) { group in
                var result: [Stop] = []
                var index = 0
                let maxConcurrent = 4

                // Seed initial batch
                while index < min(maxConcurrent, ids.count) {
                    let id = ids[index]
                    group.addTask { try await TFLService.shared.fetchStop(stopId: id) }
                    index += 1
                }

                // As each completes, add the next one
                for try await stop in group {
                    result.append(stop)
                    if index < ids.count {
                        let id = ids[index]
                        group.addTask { try await TFLService.shared.fetchStop(stopId: id) }
                        index += 1
                    }
                }
                return result
            }
        } catch {
            errorMessage = error.localizedDescription
            if stops.isEmpty { stops = [] }
        }

        isLoading = false
    }
}

struct EmptyFavouritesView: View {
    var body: some View {
        VStack(spacing: 16) {
            Image(systemName: "star")
                .font(.system(size: 40))
                .foregroundStyle(.yellow)
                .symbolEffect(.bounce, value: true)

            Text("No Starred Stops")
                .font(.headline)

            Text("Tap the star icon on any stop to add it to your starred stops for quick access.")
                .font(.caption)
                .multilineTextAlignment(.center)
                .foregroundStyle(.secondary)
                .padding(.horizontal)
        }
        .padding()
        .navigationTitle("Starred")
    }
}

#Preview {
    FavouritesListView()
        .environmentObject(FavouritesManager.shared)
}

#Preview("Empty") {
    EmptyFavouritesView()
}
