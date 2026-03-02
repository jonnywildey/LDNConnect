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
    var body: some View {
        List {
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
}

#Preview {
    ContentView()
        .environmentObject(LocationManager())
}
