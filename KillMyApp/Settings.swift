//
//  Settings.swift
//  KillMyApp
//
//  Created by Tim on 19.03.26.
//

import SwiftUI
import SymbolPicker
import KeyboardShortcuts

struct SettingsView: View {
    @AppStorage("appIconDisplayMode") var appIconDisplayMode: AppIconDisplayMode = .whileInUse
    @AppStorage("showsMenubarIcon") var showsMenubarIcon = true
    @AppStorage("overrideMenubarItemCheck") var overrideMenubarItemCheck = false
    @AppStorage("askBeforeKilling") var askBeforeKilling = false
    @AppStorage("customMenuBarIcon") var customMenuBarIcon = "xmark.circle.fill"
    @AppStorage("enableCustomMenubarIcon") var enableCustomMenubarIcon = false
    
    @State var showSymbolPicker = false
    
    var body: some View {
        Form {
            Section("General") {
                KeyboardShortcuts.Recorder(for: .open) {
                    Label("Open App", systemImage: "arrow.up.forward.app")
                }
                Toggle(isOn: $askBeforeKilling) {
                    Label("Ask before killing", systemImage: "questionmark.bubble")
                    Text("Whether or not to ask for confirmation before killing an App in KillMyApp")
                }
                if #available(macOS 15.0, *) {
                    Picker("App Icon Display Mode", systemImage: appIconDisplayMode.systemImage, selection: $appIconDisplayMode.animation()) {
                        ForEach(AppIconDisplayMode.allCases, id: \.self) { icon in
                            Button(action: {}) {
                                Label(icon.title, systemImage: icon.systemImage)
                                Text(icon.description)
                            }
                            .tag(icon)
                        }
                    } currentValueLabel: {
                        Text(appIconDisplayMode.title)
                    }
                } else {
                    Picker("App Icon Display Mode", systemImage: "app", selection: $appIconDisplayMode.animation()) {
                        ForEach(AppIconDisplayMode.allCases, id: \.self) { icon in
                            Button(action: {}) {
                                Label(icon.title, systemImage: icon.systemImage)
                                Text(icon.description)
                            }
                            .tag(icon)
                        }
                    }
                }
            }
            Section("Menubar") {
                Toggle(isOn: $showsMenubarIcon.animation()) {
                    Label("Shows Menubar Icon", systemImage: "menubar.arrow.up.rectangle")
                    if appIconDisplayMode != .always {
                        Text("The Icon Display Mode has to be set to \"Always\" to be able to hide the Menubar Icon in order to prevent being locked out of the App\(overrideMenubarItemCheck ? "" : ", right click to override)")")
                    }
                }
                .disabled(appIconDisplayMode != .always && !overrideMenubarItemCheck)
                .overlay() {
                    if appIconDisplayMode != .always && !overrideMenubarItemCheck {
                        Rectangle()
                            .foregroundStyle(.clear)
                            .contentShape(.rect)
                            .contextMenu {
                                Toggle(isOn: $overrideMenubarItemCheck) {
                                    if #available(macOS 13, *) {
                                        Label("Override Display Mode check", systemImage: "hand.raised.app")
                                    } else {
                                        Label("Override Display Mode check", systemImage: "hand.raised.square")
                                    }
                                    Text("WARNING: This makes it so KillMyApp ignores what your App Icon Display Settings are, this is only useful if you know what you're doing but if you hide both the Menubar Icon and the App Icon you cannot see whether the App is currently running and have to manually open it from the Applications Folder to use it, you can always disable this option by opening \"killMyApp://disableMenubarItemCheckOverride\" or \"killMyApp://whereDidMyAppGo\"")
                                }
                            }
                            .ignoresSafeArea(.all)
                            .frame(maxWidth: .infinity, maxHeight: .infinity)
                            .padding(-15)
                    }
                }
                if overrideMenubarItemCheck {
                    Toggle(isOn: $overrideMenubarItemCheck) {
                        if #available(macOS 13, *) {
                            Label("Override Display Mode check", systemImage: "hand.raised.app")
                        } else {
                            Label("Override Display Mode check", systemImage: "hand.raised.square")
                        }
                        Text("WARNING: This makes it so KillMyApp ignores what your App Icon Display Settings are, this is only useful if you know what you're doing but if you hide both the Menubar Icon and the App Icon you cannot see whether the App is currently running and have to manually open it from the Applications Folder to use it, you can always disable this option by opening \"killMyApp://disableMenubarItemCheckOverride\" or \"killMyApp://whereDidMyAppGo\"")
                    }
                }
                Toggle("Enable Custom Menubar Icon", isOn: $enableCustomMenubarIcon.animation())
                LabeledContent("Custom Menubar Icon") {
                    Button(action: {
                        withAnimation {
                            enableCustomMenubarIcon = true
                        }
                        showSymbolPicker = true
                    }) {
                        Text("Pick")
                    }
                    .opacity(enableCustomMenubarIcon ? 1 : 0.5)
                    .symbolPicker(isPresented: $showSymbolPicker, symbolName: $customMenuBarIcon.animation())
                    .symbolPickerSymbolsStyle(.filled)
                    Image(systemName: customMenuBarIcon)
                        .opacity(enableCustomMenubarIcon ? 1 : 0.5)
                }
            }
        }
        .formStyle(.grouped)
        .frame(minWidth: 400, minHeight: 250)
        .animation(.default, value: overrideMenubarItemCheck)
        .onAppear {
            NSApp.activate(ignoringOtherApps: true)
        }
    }
}

// TODO: About = Form+formStyle.grouped (icon with glow bg like in Permission Popup view + AppName + Version)

import KeyboardShortcuts

extension KeyboardShortcuts.Name {
    static let open = Self("open")
}
