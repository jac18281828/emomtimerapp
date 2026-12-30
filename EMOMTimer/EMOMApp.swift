//
//  EMOMApp.swift
//  EMOMTimer
//
//  Copyright (c) 2023-2026 John Cairns
//  Licensed under BSD-3-Clause License
//

import SwiftUI

@main
struct EMOMApp: App {
    @State private var engine = TimerEngine()

    var body: some Scene {
        WindowGroup {
            ContentView()
                .environment(engine)
        }
    }
}
