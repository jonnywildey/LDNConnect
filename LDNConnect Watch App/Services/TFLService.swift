//
//  TFLService.swift
//  LDNTransport Watch App
//
//  Created by Jonny Wildey on 18/02/2026.
//

import Foundation
import Network

enum TFLError: LocalizedError {
    case invalidURL
    case networkError(Error)
    case decodingError(Error)
    case noData
    case httpError(Int, String?)
    case noNetworkConnection
    case maxRetriesExceeded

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
        case .noNetworkConnection:
            return "No network connection available"
        case .maxRetriesExceeded:
            return "Request failed after multiple attempts"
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
    private let decoder = JSONDecoder()
    private let monitor = NWPathMonitor()
    private var isNetworkAvailable: Bool = true

    private init() {
        let config = URLSessionConfiguration.default
        // Optimized timeout settings for watch connectivity
        config.timeoutIntervalForRequest = 10  // Adjusted to 10s
        config.timeoutIntervalForResource = 20
        config.waitsForConnectivity = true  // Wait for network if temporarily unavailable
        
        // Enable caching
        config.urlCache = URLCache(
            memoryCapacity: 2 * 1024 * 1024,  // 2MB memory cache
            diskCapacity: 5 * 1024 * 1024,  // 5MB disk cache
            diskPath: "com.jonnywildey.LDNTransport.cache"
        )
        
        // Optimize for cellular networks
        config.allowsCellularAccess = true
        config.allowsExpensiveNetworkAccess = true
        config.allowsConstrainedNetworkAccess = true
        
        session = URLSession(configuration: config)
        
        // Start monitoring network connectivity
        startNetworkMonitoring()
    }

    deinit {
        monitor.cancel()
    }

    private func startNetworkMonitoring() {
        monitor.pathUpdateHandler = { [weak self] path in
            DispatchQueue.main.async {
                self?.isNetworkAvailable = path.status == .satisfied
            }
        }
        monitor.start(queue: .global(qos: .utility))
    }

    private func checkNetworkConnection() throws {
        if !isNetworkAvailable {
            throw TFLError.noNetworkConnection
        }
    }

    private func fetch(url: URL, retryCount: Int = 0) async throws -> Data {
        try checkNetworkConnection()

        let maxRetries = 3
        let baseDelay: TimeInterval = 0.5

        do {
            let (data, response) = try await session.data(from: url)

            if let httpResponse = response as? HTTPURLResponse,
               !(200..<300).contains(httpResponse.statusCode) {
                let message = try? JSONDecoder().decode(TFLAPIError.self, from: data)

                if (500..<600).contains(httpResponse.statusCode) || httpResponse.statusCode == 429 {
                    if retryCount < maxRetries {
                        let delay = baseDelay * pow(2.0, Double(retryCount))
                        try await Task.sleep(nanoseconds: UInt64(delay * 1_000_000_000))
                        return try await fetch(url: url, retryCount: retryCount + 1)
                    } else {
                        throw TFLError.maxRetriesExceeded
                    }
                }

                throw TFLError.httpError(httpResponse.statusCode, message?.message)
            }

            return data
        } catch let error as URLError {
            // Retry on network-related errors
            if error.code == .timedOut || error.code == .networkConnectionLost || error.code == .notConnectedToInternet {
                if retryCount < maxRetries {
                    let delay = baseDelay * pow(2.0, Double(retryCount))
                    try await Task.sleep(nanoseconds: UInt64(delay * 1_000_000_000))
                    return try await fetch(url: url, retryCount: retryCount + 1)
                } else {
                    throw TFLError.maxRetriesExceeded
                }
            }
            throw TFLError.networkError(error)
        } catch {
            // For other errors, don't retry
            throw error
        }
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
            print("[TFLService] fetchNearbyStops response: \(data.count) bytes")
            #endif
            let response = try decoder.decode(StopPointResponse.self, from: data)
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
            print("[TFLService] fetchArrivals(\(stopId)) response: \(data.count) bytes")
            #endif
            let arrivals = try decoder.decode([Arrival].self, from: data)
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
            return try decoder.decode(StopDetail.self, from: data)
        } catch let error as DecodingError {
            throw TFLError.decodingError(error)
        } catch let error as TFLError {
            throw error
        } catch {
            throw TFLError.networkError(error)
        }
    }

    /// Fetch a single stop by its ID
    func fetchStop(stopId: String) async throws -> Stop {
        var components = URLComponents(string: "\(baseURL)/StopPoint/\(stopId)")
        components?.queryItems = [URLQueryItem(name: "app_key", value: apiKey)]
        guard let url = components?.url else { throw TFLError.invalidURL }
        do {
            let data = try await fetch(url: url)
            return try decoder.decode(Stop.self, from: data)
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
            print("[TFLService] searchStops(\(query)) response: \(data.count) bytes")
            #endif
            let response = try decoder.decode(StopSearchResponse.self, from: data)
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
            print("[TFLService] fetchVehicleArrivals(\(vehicleId)) response: \(data.count) bytes")
            #endif
            let arrivals = try decoder.decode([Arrival].self, from: data)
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
