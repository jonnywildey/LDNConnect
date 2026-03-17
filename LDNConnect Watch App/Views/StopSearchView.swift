//
//  StopSearchView.swift
//  LDNTransport Watch App
//
//  Created by Jonny Wildey on 25/02/2026.
//

import SwiftUI

struct StopSearchView: View {
    @State private var mode: TransportMode = .bus
    @State private var query = ""
    @State private var stops: [Stop] = []
    @State private var isLoading = false
    @State private var errorMessage: String?
    @State private var hasSearched = false
    @State private var selectedStop: Stop?
    @State private var scrollToFirstResult = false

    var body: some View {
        ScrollViewReader { proxy in
        List {
            Section {
                TextField("Stop or station name", text: $query)

                Picker("Mode", selection: $mode) {
                    ForEach(TransportMode.allCases, id: \.self) { m in
                        Text(m.displayName).tag(m)
                    }
                }
                .onChange(of: mode) { _, _ in
                    stops = []
                    hasSearched = false
                    errorMessage = nil
                }
            

                Button("Search") {
                    Task { await performSearch() }
                }
                .buttonStyle(.borderedProminent)
                .disabled(query.trimmingCharacters(in: .whitespaces).isEmpty || isLoading)
                .listRowBackground(Color.clear)
            }.listRowBackground(Color.clear)

            if isLoading {
                HStack {
                    Spacer()
                    ProgressView()
                    Spacer()
                }
                .listRowBackground(Color.clear)
            } else if let error = errorMessage {
                VStack(spacing: 6) {
                    Image(systemName: "exclamationmark.triangle")
                        .foregroundStyle(.orange)
                    Text(error)
                        .font(.caption)
                        .foregroundStyle(.secondary)
                        .multilineTextAlignment(.center)
                }
                .frame(maxWidth: .infinity)
                .listRowBackground(Color.clear)
            } else if hasSearched && stops.isEmpty {
                VStack(spacing: 6) {
                    Image(systemName: "magnifyingglass")
                        .foregroundStyle(.secondary)
                    Text("No results for \"\(query)\"")
                        .font(.caption)
                        .foregroundStyle(.secondary)
                        .multilineTextAlignment(.center)
                }
                .frame(maxWidth: .infinity)
                .listRowBackground(Color.clear)
            } else {
                ForEach(stops) { stop in
                    Button {
                        selectedStop = stop
                    } label: {
                        StopRowView(stop: stop, mode: mode)
                    }
                }
            }
        }
        .navigationTitle("Search")
        .navigationDestination(item: $selectedStop) { stop in
            ArrivalsView(stop: stop, mode: mode)
        }
        .onChange(of: scrollToFirstResult) { _, triggered in
            if triggered, let firstId = stops.first?.id {
                withAnimation {
                    proxy.scrollTo(firstId, anchor: .top)
                }
                scrollToFirstResult = false
            }
        }
        } // ScrollViewReader
    }

    @MainActor
    private func performSearch() async {
        let trimmed = query.trimmingCharacters(in: .whitespaces)
        guard !trimmed.isEmpty else { return }

        isLoading = true
        errorMessage = nil
        hasSearched = false

        do {
            stops = try await TFLService.shared.searchStops(query: trimmed, mode: mode)
            hasSearched = true
            scrollToFirstResult = !stops.isEmpty
        } catch {
            errorMessage = error.localizedDescription
        }

        isLoading = false
    }
}
