//
//  TFLService.swift
//  LDNTransport Watch App
//
//  Created by Jonny Wildey on 18/02/2026.
//

import Foundation

enum TFLError: LocalizedError {
    case invalidURL
    case networkError(Error)
    case decodingError(Error)
    case noData
    case httpError(Int, String?)

    var errorDescription: String? {
        switch self {
        case .invalidURL:
            return "Invalid URL"
        case .networkError(let error):
            return "Network error: \(error.localizedDescription)"
        case .decodingError:
            return "Failed to parse response"
        case .noData:
            return "No data received"
        case .httpError(404, _):
            return "No data available for this stop"
        case .httpError(let code, let message):
            return message ?? "Server error (\(code))"
        }
    }
}

private struct TFLAPIError: Decodable {
    let message: String?
}

class TFLService {
    static let shared = TFLService()

    private let baseURL = "https://api.tfl.gov.uk"
    private let apiKey = "a042b13538154e9181285ab901fa8058"
    private let session: URLSession

    private init() {
        let config = URLSessionConfiguration.default
        config.timeoutIntervalForRequest = 5
        session = URLSession(configuration: config)
    }

    private func fetch(url: URL) async throws -> Data {
        let (data, response) = try await session.data(from: url)
        if let http = response as? HTTPURLResponse, !(200..<300).contains(http.statusCode) {
            let message = try? JSONDecoder().decode(TFLAPIError.self, from: data)
            throw TFLError.httpError(http.statusCode, message?.message)
        }
        return data
    }

    /// Fetch nearby stops within specified radius for a transport mode
    func fetchNearbyStops(lat: Double, lon: Double, mode: TransportMode) async throws -> [Stop] {
        var components = URLComponents(string: "\(baseURL)/StopPoint")
        components?.queryItems = [
            URLQueryItem(name: "app_key", value: apiKey),
            URLQueryItem(name: "lat", value: String(lat)),
            URLQueryItem(name: "lon", value: String(lon)),
            URLQueryItem(name: "stopTypes", value: mode.stopTypes),
            URLQueryItem(name: "radius", value: String(mode.searchRadius))
        ]

        guard let url = components?.url else {
            throw TFLError.invalidURL
        }

        do {
            let data = try await fetch(url: url)
            #if DEBUG
            print("[TFLService] fetchNearbyStops response: \(String(data: data, encoding: .utf8) ?? "<non-UTF8 data>")")
            #endif
            let response = try JSONDecoder().decode(StopPointResponse.self, from: data)
            return response.stopPoints.sorted { $0.distance < $1.distance }
        } catch let error as DecodingError {
            throw TFLError.decodingError(error)
        } catch let error as TFLError {
            throw error
        } catch {
            throw TFLError.networkError(error)
        }
    }

    /// Fetch arrival predictions for a specific stop
    func fetchArrivals(stopId: String) async throws -> [Arrival] {
        var components = URLComponents(string: "\(baseURL)/StopPoint/\(stopId)/Arrivals")
        components?.queryItems = [
            URLQueryItem(name: "app_key", value: apiKey)
        ]

        guard let url = components?.url else {
            throw TFLError.invalidURL
        }

        do {
            let data = try await fetch(url: url)
            #if DEBUG
            print("[TFLService] fetchArrivals(\(stopId)) response: \(String(data: data, encoding: .utf8) ?? "<non-UTF8 data>")")
            #endif
            let arrivals = try JSONDecoder().decode([Arrival].self, from: data)
            return arrivals.sorted { $0.timeToStation < $1.timeToStation }
        } catch let error as DecodingError {
            throw TFLError.decodingError(error)
        } catch let error as TFLError {
            throw error
        } catch {
            throw TFLError.networkError(error)
        }
    }

    /// Fetch stop detail including child stop IDs (used to resolve hub stations)
    func fetchStopDetail(stopId: String) async throws -> StopDetail {
        var components = URLComponents(string: "\(baseURL)/StopPoint/\(stopId)")
        components?.queryItems = [
            URLQueryItem(name: "app_key", value: apiKey)
        ]
        guard let url = components?.url else { throw TFLError.invalidURL }
        do {
            let data = try await fetch(url: url)
            return try JSONDecoder().decode(StopDetail.self, from: data)
        } catch let error as DecodingError {
            throw TFLError.decodingError(error)
        } catch let error as TFLError {
            throw error
        } catch {
            throw TFLError.networkError(error)
        }
    }

    /// Search for stops by name
    func searchStops(query: String, mode: TransportMode) async throws -> [Stop] {
        let encoded = query.addingPercentEncoding(withAllowedCharacters: .urlPathAllowed) ?? query
        var components = URLComponents(string: "\(baseURL)/StopPoint/Search/\(encoded)")
        components?.queryItems = [
            URLQueryItem(name: "app_key", value: apiKey),
            URLQueryItem(name: "modes", value: mode.searchModes)
        ]
        guard let url = components?.url else { throw TFLError.invalidURL }
        do {
            let data = try await fetch(url: url)
            #if DEBUG
            print("[TFLService] searchStops(\(query)) response: \(String(data: data, encoding: .utf8) ?? "<non-UTF8 data>")")
            #endif
            let response = try JSONDecoder().decode(StopSearchResponse.self, from: data)
            return response.matches.map { $0.toStop() }
        } catch let error as DecodingError {
            throw TFLError.decodingError(error)
        } catch let error as TFLError {
            throw error
        } catch {
            throw TFLError.networkError(error)
        }
    }

    /// Fetch all arrivals for a specific vehicle (shows the journey)
    func fetchVehicleArrivals(vehicleId: String) async throws -> [Arrival] {
        var components = URLComponents(string: "\(baseURL)/Vehicle/\(vehicleId)/Arrivals")
        components?.queryItems = [
            URLQueryItem(name: "app_key", value: apiKey)
        ]

        guard let url = components?.url else {
            throw TFLError.invalidURL
        }

        do {
            let data = try await fetch(url: url)
            #if DEBUG
            print("[TFLService] fetchVehicleArrivals(\(vehicleId)) response: \(String(data: data, encoding: .utf8) ?? "<non-UTF8 data>")")
            #endif
            let arrivals = try JSONDecoder().decode([Arrival].self, from: data)
            return arrivals.sorted { $0.timeToStation < $1.timeToStation }
        } catch let error as DecodingError {
            throw TFLError.decodingError(error)
        } catch let error as TFLError {
            throw error
        } catch {
            throw TFLError.networkError(error)
        }
    }
}
