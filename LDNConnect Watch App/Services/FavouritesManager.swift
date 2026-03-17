//
//  FavouritesManager.swift
//  LDNConnect Watch App
//
//  Created by Jonny Wildey on 18/02/2026.
//

import Foundation
import SwiftUI
import Combine

@MainActor
class FavouritesManager: ObservableObject {
    static let shared = FavouritesManager()
    
    private let favouritesKey = "com.jonnywildey.LDNTransport.favourites"
    private let modesKey = "com.jonnywildey.LDNTransport.favouriteModes"
    private var isLoading = false

    @Published var favouriteStopIds: Set<String> = [] {
        didSet {
            if !isLoading {
                saveFavourites()
            }
        }
    }

    private var favouriteModes: [String: String] = [:]

    private init() {
        isLoading = true
        loadFavourites()
        loadModes()
        isLoading = false
    }

    // MARK: - Public Methods

    func isFavourite(stopId: String) -> Bool {
        favouriteStopIds.contains(stopId)
    }

    func modeForFavourite(stopId: String) -> TransportMode {
        if let raw = favouriteModes[stopId], let mode = TransportMode(rawValue: raw) {
            return mode
        }
        return .bus
    }

    func setFavourite(stopId: String, isFavourite: Bool, mode: TransportMode = .bus) {
        if isFavourite {
            favouriteStopIds.insert(stopId)
            favouriteModes[stopId] = mode.rawValue
        } else {
            favouriteStopIds.remove(stopId)
            favouriteModes.removeValue(forKey: stopId)
        }
        saveModes()
    }

    func toggleFavourite(stopId: String, mode: TransportMode = .bus) {
        if isFavourite(stopId: stopId) {
            setFavourite(stopId: stopId, isFavourite: false)
        } else {
            setFavourite(stopId: stopId, isFavourite: true, mode: mode)
        }
    }
    
    func getAllFavourites() -> Set<String> {
        favouriteStopIds
    }
    
    // MARK: - Persistence
    
    private func saveFavourites() {
        UserDefaults.standard.set(Array(favouriteStopIds), forKey: favouritesKey)
        #if DEBUG
        if favouriteStopIds.isEmpty {
            print("[Favourites] Saved 0 favourites (cleared)")
        } else {
            print("[Favourites] Saved \(favouriteStopIds.count) favourites: \(Array(favouriteStopIds).joined(separator: ", "))")
        }
        #endif
    }
    
    private func loadFavourites() {
        if let savedIds = UserDefaults.standard.array(forKey: favouritesKey) as? [String] {
            favouriteStopIds = Set(savedIds)
            #if DEBUG
            print("[Favourites] Loaded \(favouriteStopIds.count) favourites: \(Array(favouriteStopIds).joined(separator: ", "))")
            #endif
        } else {
            #if DEBUG
            print("[Favourites] No saved favourites found")
            #endif
        }
    }
    
    // MARK: - Modes Persistence

    private func saveModes() {
        UserDefaults.standard.set(favouriteModes, forKey: modesKey)
    }

    private func loadModes() {
        if let saved = UserDefaults.standard.dictionary(forKey: modesKey) as? [String: String] {
            favouriteModes = saved
        }
    }

    // MARK: - Migration/Reset

    func resetFavourites() {
        favouriteStopIds.removeAll()
        favouriteModes.removeAll()
        UserDefaults.standard.removeObject(forKey: favouritesKey)
        UserDefaults.standard.removeObject(forKey: modesKey)
        #if DEBUG
        print("[Favourites] Reset all favourites")
        #endif
    }
}
