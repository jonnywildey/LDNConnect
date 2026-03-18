//
//  StopRowView.swift
//  LDNTransport Watch App
//
//  Created by Jonny Wildey on 18/02/2026.
//

import SwiftUI
import WatchKit

struct StopRowView: View {
    let stop: Stop
    var mode: TransportMode = .bus
    var showFavouriteButton: Bool = true
    @EnvironmentObject var favouritesManager: FavouritesManager
    @State private var isTogglingFavourite = false

    var body: some View {
        HStack(spacing: 10) {
            // Stop letter badge
            if let letter = stop.displayLabel {
                Text(letter)
                    .font(.system(.caption2, design: .rounded, weight: .bold))
                    .foregroundStyle(.white)
                    .frame(minWidth: 24)
                    .padding(.horizontal, 6)
                    .padding(.vertical, 4)
                    .background(Color.red)
                    .clipShape(Circle())
            }

            VStack(alignment: .leading, spacing: 2) {
                Text(stop.commonName)
                    .font(.headline)
                    .lineLimit(2)
                    .minimumScaleFactor(0.8)

                if let towards = stop.shortTowards {
                    Text("towards \(towards)")
                        .font(.caption2)
                        .foregroundStyle(.secondary)
                        .lineLimit(1)
                        .minimumScaleFactor(0.8)
                } else if !stop.lines.isEmpty {
                    Text(stop.lineNames)
                        .font(.caption2)
                        .foregroundStyle(.secondary)
                        .lineLimit(1)
                        .minimumScaleFactor(0.8)
                }
            }

            Spacer()

            // Favourite button
            if showFavouriteButton {
                let isStarred = favouritesManager.isFavourite(stopId: stop.id)
                Button(action: {
                    isTogglingFavourite = true
                    favouritesManager.toggleFavourite(stopId: stop.id, mode: mode)
                    WKInterfaceDevice.current().play(.click)
                    DispatchQueue.main.asyncAfter(deadline: .now() + 0.4) {
                        isTogglingFavourite = false
                    }
                }) {
                    ZStack {
                        if isTogglingFavourite {
                            ProgressView()
                                .progressViewStyle(.circular)
                        } else {
                            Image(systemName: isStarred ? "star.fill" : "star")
                                .foregroundStyle(isStarred ? .yellow : .gray)
                        }
                    }
                    .imageScale(.medium)
                    .frame(width: 20, height: 20)
                    .animation(.none, value: isTogglingFavourite)
                }
                .buttonStyle(.plain)
                .accessibilityLabel(isStarred ? "Remove from starred" : "Add to starred")
                .accessibilityHint("Double tap to toggle starred status")
            }
        }
        .padding(.vertical, 2)
    }
}
