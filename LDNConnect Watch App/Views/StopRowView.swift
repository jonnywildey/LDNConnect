//
//  StopRowView.swift
//  LDNTransport Watch App
//
//  Created by Jonny Wildey on 18/02/2026.
//

import SwiftUI

struct StopRowView: View {
    let stop: Stop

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
        }
        .padding(.vertical, 2)
    }
}
