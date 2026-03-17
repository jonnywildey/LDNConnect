//
//  TFLModels.swift
//  LDNTransport Watch App
//
//  Created by Jonny Wildey on 18/02/2026.
//

import Foundation

// MARK: - Transport Mode

enum TransportMode: String, CaseIterable {
    case bus
    case train

    var displayName: String {
        switch self {
        case .bus: return "Buses"
        case .train: return "Trains"
        }
    }

    var icon: String {
        switch self {
        case .bus: return "bus.fill"
        case .train: return "tram.fill"
        }
    }

    var stopTypes: String {
        switch self {
        case .bus:
            return "NaptanPublicBusCoachTram"
        case .train:
            return "NaptanMetroStation,NaptanRailStation"
        }
    }

    var searchRadius: Int {
        switch self {
        case .bus: return 300
        case .train: return 2000  // Larger radius for train stations
        }
    }

    var searchModes: String {
        switch self {
        case .bus: return "bus"
        case .train: return "tube,overground,elizabeth-line,national-rail"
        }
    }
}

// MARK: - Stop

struct Stop: Identifiable, Codable {
    let id: String
    let commonName: String
    let distance: Double
    let lat: Double
    let lon: Double
    let stopLetter: String?
    let towards: String?
    let lines: [Line]

    var formattedDistance: String {
        if distance < 1000 {
            return "\(Int(distance))m"
        } else {
            return String(format: "%.1fkm", distance / 1000)
        }
    }

    var lineNames: String {
        lines.map { $0.name }.joined(separator: ", ")
    }

    var displayLabel: String? {
        // Prefer stop letter, fall back to towards direction
        if let letter = stopLetter, !letter.isEmpty {
            return letter
        }
        return nil
    }

    var shortTowards: String? {
        guard let towards = towards, !towards.isEmpty else { return nil }
        if towards.count > 18 {
            return String(towards.prefix(16)) + "..."
        }
        return towards
    }

    struct Line: Codable {
        let name: String
    }

    enum CodingKeys: String, CodingKey {
        case id = "naptanId"
        case commonName
        case distance
        case lat
        case lon
        case stopLetter
        case towards
        case lines
    }
}

extension Stop {
    init(from decoder: Decoder) throws {
        let container = try decoder.container(keyedBy: CodingKeys.self)
        id = try container.decode(String.self, forKey: .id)
        commonName = try container.decode(String.self, forKey: .commonName)
        distance = (try? container.decode(Double.self, forKey: .distance)) ?? 0
        lat = try container.decode(Double.self, forKey: .lat)
        lon = try container.decode(Double.self, forKey: .lon)
        stopLetter = try container.decodeIfPresent(String.self, forKey: .stopLetter)
        towards = try container.decodeIfPresent(String.self, forKey: .towards)
        lines = (try? container.decode([Line].self, forKey: .lines)) ?? []
    }
}

// MARK: - Stop Point Response

struct StopPointResponse: Codable {
    let stopPoints: [Stop]
}

// MARK: - Stop Detail (for resolving hub children)

struct StopDetail: Decodable {
    let naptanId: String
    let children: [Child]

    struct Child: Decodable {
        let naptanId: String
    }

    init(from decoder: Decoder) throws {
        let container = try decoder.container(keyedBy: CodingKeys.self)
        naptanId = try container.decode(String.self, forKey: .naptanId)
        children = (try? container.decode([Child].self, forKey: .children)) ?? []
    }

    enum CodingKeys: String, CodingKey {
        case naptanId
        case children
    }
}

// MARK: - Stop Search

struct StopSearchResult: Codable {
    let id: String
    let name: String
    let lat: Double
    let lon: Double
    let modes: [String]
    let towards: String?

    func toStop() -> Stop {
        let lines = modes.map { Stop.Line(name: $0) }
        return Stop(id: id, commonName: name, distance: 0, lat: lat, lon: lon,
                    stopLetter: nil, towards: towards, lines: lines)
    }
}

struct StopSearchResponse: Codable {
    let matches: [StopSearchResult]
}

// MARK: - Arrival

struct Arrival: Identifiable, Codable {
    let id: String
    let vehicleId: String
    let lineName: String
    let destinationName: String?
    let stationName: String
    let timeToStation: Int // seconds
    let expectedArrival: String

    var minutesToArrival: Int {
        max(0, timeToStation / 60)
    }

    var formattedTime: String {
        let minutes = minutesToArrival
        if minutes == 0 {
            return "Due"
        } else {
            return "\(minutes)m"
        }
    }

    var shortLineName: String {
        String(lineName.prefix(4))
    }

    var shortDestination: String {
        guard let name = destinationName, !name.isEmpty else { return "" }
        if name.count > 20 {
            return String(name.prefix(18)) + "..."
        }
        return name
    }

    var shortStationName: String {
        // Truncate long station names for watch display
        if stationName.count > 25 {
            return String(stationName.prefix(23)) + "..."
        }
        return stationName
    }
}

// MARK: - Shared Helpers

func formatUpdatedText(from date: Date, at now: Date) -> String {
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
