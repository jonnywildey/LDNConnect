//
//  ContentView.swift
//  LDNTransport Watch App
//
//  Created by Jonny Wildey on 18/02/2026.
//

import SwiftUI

struct ContentView: View {
    @EnvironmentObject var locationManager: LocationManager

    var body: some View {
        NavigationStack {
            ModeSelectionView()
        }
    }
}

struct ModeSelectionView: View {
    @EnvironmentObject var favouritesManager: FavouritesManager
    
    var body: some View {
        let favourites = favouritesManager.getAllFavourites()
        List {
            // Favourites section (always visible)
            Section() {
                if favourites.isEmpty {
                    NavigationLink(destination: EmptyFavouritesView()) {
                        HStack(spacing: 12) {
                            Image(systemName: "star")
                                .font(.title2)
                                .foregroundStyle(.yellow)
                                .frame(width: 32)

                            Text("Starred")
                                .font(.headline)
                                .foregroundStyle(.secondary)
                        }
                        .padding(.vertical, 8)
                    }
                } else {
                    NavigationLink(destination: FavouritesListView()) {
                        HStack(spacing: 12) {
                            Image(systemName: "star.fill")
                                .font(.title2)
                                .foregroundStyle(.yellow)
                                .frame(width: 32)

                            Text("Starred")
                                .font(.headline)

                            Spacer()

                            Text("(\(favourites.count))")
                                .font(.caption)
                                .foregroundStyle(.secondary)
                        }
                        .padding(.vertical, 8)
                    }
                }
            }
            
            // Transport modes section
            Section() {
                ForEach(TransportMode.allCases, id: \.self) { mode in
                    NavigationLink(destination: StopListView(mode: mode)) {
                        HStack(spacing: 12) {
                            Image(systemName: mode.icon)
                                .font(.title2)
                                .foregroundStyle(mode == .bus ? .red : .blue)
                                .frame(width: 32)
                            
                            Text(mode.displayName)
                                .font(.headline)
                        }
                        .padding(.vertical, 8)
                    }
                }
            }
            
            // Search section
            Section {
                NavigationLink(destination: StopSearchView()) {
                    HStack(spacing: 12) {
                        Image(systemName: "magnifyingglass")
                            .font(.title2)
                            .frame(width: 32)
                        Text("Search")
                            .font(.headline)
                    }
                    .padding(.vertical, 8)
                }
            }
        }
        .listStyle(.carousel)
    }
}

#Preview {
    ContentView()
        .environmentObject(LocationManager())
        .environmentObject(FavouritesManager.shared)
}
