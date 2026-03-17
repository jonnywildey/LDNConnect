//
//  LDNConnectApp.swift
//  LDNConnect Watch App
//
//  Created by Jonny Wildey on 01/03/2026.
//

import SwiftUI

@main
struct LDNConnect_Watch_AppApp: App {
    @StateObject private var locationManager = LocationManager()

        var body: some Scene {
            WindowGroup {
                ContentView()
                    .environmentObject(locationManager)
                    .environmentObject(FavouritesManager.shared)
            }
        }
}
