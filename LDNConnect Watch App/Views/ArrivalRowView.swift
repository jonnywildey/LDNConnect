//
//  ArrivalRowView.swift
//  LDNTransport Watch App
//
//  Created by Jonny Wildey on 18/02/2026.
//

import SwiftUI

struct ArrivalRowView: View {
    let arrival: Arrival
    let mode: TransportMode

    var body: some View {
        HStack(spacing: 8) {
            // Line badge
            Text(arrival.shortLineName)
                .font(.system(.caption2, design: .rounded, weight: .bold))
                .foregroundStyle(.white)
                .padding(.horizontal, 6)
                .padding(.vertical, 4)
                .background(lineColor)
                .clipShape(RoundedRectangle(cornerRadius: 4))
                .fixedSize()

            // Destination
            Text(arrival.shortDestination)
                .font(.caption)
                .lineLimit(1)
                .minimumScaleFactor(0.8)

            Spacer()

            // Time
            Text(arrival.formattedTime)
                .font(.system(.caption2, design: .rounded, weight: .semibold))
                .foregroundStyle(arrival.minutesToArrival <= 2 ? .green : .primary)
                .minimumScaleFactor(0.8)

        }
        .padding(.vertical, 2)
    }

    private var lineColor: Color {
        switch mode {
        case .bus:
            return .red
        case .train:
            return tubeLineColor(arrival.lineName)
        }
    }

    private func tubeLineColor(_ lineName: String) -> Color {
        // TfL tube line colors
        switch lineName.lowercased() {
        case "bakerloo":
            return Color(red: 0.6, green: 0.4, blue: 0.2)
        case "central":
            return .red
        case "circle":
            return .yellow
        case "district":
            return .green
        case "hammersmith & city", "hammersmith-city":
            return .pink
        case "jubilee":
            return .gray
        case "metropolitan":
            return Color(red: 0.6, green: 0.2, blue: 0.4)
        case "northern":
            return .black
        case "piccadilly":
            return .blue
        case "victoria":
            return Color(red: 0.0, green: 0.6, blue: 0.8)
        case "waterloo & city", "waterloo-city":
            return Color(red: 0.6, green: 0.8, blue: 0.8)
        case "elizabeth":
            return .purple
        case "dlr":
            return Color(red: 0.0, green: 0.7, blue: 0.7)
        case "london overground", "overground":
            return .orange
        case "lioness":
            return Color(red: 250/255, green: 166/255, blue: 26/255)
        case "mildmay":
            return Color(red: 0/255, green: 119/255, blue: 173/255)
        case "windrush":
            return Color(red: 237/255, green: 27/255, blue: 0/255)
        case "weaver":
            return Color(red: 130/255, green: 58/255, blue: 98/255)
        case "suffragette":
            return Color(red: 91/255, green: 189/255, blue: 114/255)
        case "liberty":
            return Color(red: 93/255, green: 96/255, blue: 97/255)
        default:
            return .blue
        }
    }
}
