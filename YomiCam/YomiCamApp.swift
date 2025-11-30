//
//  YomiCamApp.swift
//  YomiCam
//
//  Created by 杜标棋 on 2025/11/30.
//

import SwiftUI

@main
struct YomiCamApp: App {
    @StateObject private var appViewModel = AppViewModel()

    var body: some Scene {
        WindowGroup {
            ContentView()
                .environmentObject(appViewModel)
        }
    }
}
