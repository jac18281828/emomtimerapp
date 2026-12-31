//
//  AboutView.swift
//  EMOMTimer
//
//  Copyright (c) 2023-2026 John Cairns
//  Licensed under BSD-3-Clause License
//
//  The About button and the panel it opens: version, privacy policy and support.
//

import SwiftUI

struct AboutButton: View {
    @Environment(TimerEngine.self) private var engine

    let size: CGFloat
    let action: () -> Void

    var body: some View {
        Color.clear
            .frame(width: 44, height: 0)
            .overlay {
                Button(action: action) {
                    Image(systemName: "info.circle")
                        .font(.system(size: size))
                        .foregroundStyle(Color.keyLabel)
                        .frame(width: 44, height: 44, alignment: .trailing)
                        .contentShape(Rectangle())
                }
                .buttonStyle(.plain)
                .accessibilityLabel("About")
                .opacity(engine.isRunning ? 0 : 1)
                .disabled(engine.isRunning)
            }
    }
}

struct AboutView: View {
    @Environment(\.dismiss) private var dismiss

    private let version = Bundle.main.object(forInfoDictionaryKey: "CFBundleShortVersionString") as? String ?? ""

    var body: some View {
        NavigationStack {
            List {
                Section {
                    LabeledContent("Version", value: version)
                    Link("Privacy Policy",
                         destination: URL(string: "https://emomtimer.2ad.com/privacy.html")!)
                    Link("Support",
                         destination: URL(string: "https://emomtimer.2ad.com/support.html")!)
                } footer: {
                    Text("EMOM Timer collects no data.")
                        .font(.footnote)
                }
            }
            .navigationTitle("EMOM Timer")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .confirmationAction) {
                    Button("Done") { dismiss() }
                }
            }
        }
        .presentationDetents([.medium, .large])
        .presentationBackground(Color(uiColor: .systemGroupedBackground))
    }
}
