//
//  KillMyAppApp.swift
//  KillMyApp
//
//  Created by Tim on 13.03.26.
//

import SwiftUI
import SkyLightWindow
import UserNotifications
import KeyboardShortcuts

enum AppIconDisplayMode: String, Codable, Hashable, CaseIterable {
    case always
    case whileInUse
    case never

    var title: LocalizedStringKey {
        switch self {
        case .always:
            "Always"
        case .whileInUse:
            "While in Use"
        case .never:
            "Never"
        }
    }
    var systemImage: String {
        switch self {
        case .always:
            "app"
        case .whileInUse:
            "app.dashed"
        case .never:
            "xmark.app"
        }
    }
    var description: LocalizedStringKey {
        switch self {
        case .always:
            "Always shows the App Icon while KillMyApp is running"
        case .whileInUse:
            "Shows the App Icon only while KillMyApp is in the foreground and showing a View"
        case .never:
            "Never shows the App Icon, even when KillMyApp is running"
        }
    }
}

@main
struct KillMyAppApp: App {
    init() {
        KeyboardShortcuts.onKeyUp(for: .open) {
            Self.spawn()
        }
        DispatchQueue.main.asyncAfter(deadline: .now() + 1) {
            Self.spawn()
        }
        NotificationCenter.default.addObserver(forName: UserDefaults.didChangeNotification, object: nil, queue: .main) { _ in
            if UserDefaults.standard.string(forKey: "appIconDisplayMode") != "always" && !UserDefaults.standard.bool(forKey: "overrideMenubarItemCheck") {
                DispatchQueue.main.async {
                    withAnimation {
                        UserDefaults.standard.set(true, forKey: "showsMenubarIcon")
                    }
                }
            }
        }
        NSWindow.swizzleCanBecomeKey()
        let center = UNUserNotificationCenter.current()
        center.requestAuthorization(options: [.alert, .sound, .badge]) { granted, error in
            if let error = error {
                print("Error requesting notifications permission: \(error)")
                return
            }
            
            if granted {
                print("Notifications permission granted")
            } else {
                print("Notifications permission denied")
            }
        }
    }
    
    @NSApplicationDelegateAdaptor var appDelegate: AppDelegate
    @AppStorage("appIconDisplayMode") var appIconDisplayMode: AppIconDisplayMode = .whileInUse
    @AppStorage("showsMenubarIcon") var showsMenubarIcon = true
    @AppStorage("customMenuBarIcon") var customMenuBarIcon = "xmark.circle.fill"
    @AppStorage("enableCustomMenubarIcon") var enableCustomMenubarIcon = false
    @Environment(\.openWindow) var openWindow
    
    var body: some Scene {
        MenuBarExtra("KillMyApp", systemImage: enableCustomMenubarIcon ? customMenuBarIcon : "xmark.circle.fill", isInserted: $showsMenubarIcon) {
            Button("Open", systemImage: "arrow.up.forward.app") {
                Self.spawn()
            }
            .keyboardShortcut("O", modifiers: .command)
            Button("Settings", systemImage: "gear") {
                openWindow(id: "settings")
            }
            .keyboardShortcut(",", modifiers: .command)
            Button("Quit", systemImage: "xmark") {
                NSApp.terminate(nil)
            }
            .keyboardShortcut("Q", modifiers: .command)
        }
        .onChange(of: appIconDisplayMode) { _ in
            switch appIconDisplayMode {
            case .always:
                showDockIcon()
            case .never:
                hideDockIcon()
            case .whileInUse:
                break
            }
        }
        .commands {
            CommandGroup(replacing: .appInfo) {
                Button("About KillMyApp", systemImage: "info.circle") {
                    openWindow(id: "settings")
                }
            }
            CommandGroup(replacing: .appSettings) {
                Button("Settings", systemImage: "gear") {
                    openWindow(id: "settings")
                }
                .keyboardShortcut(",", modifiers: .command)
            }
        }
        WindowGroup("Settings", id: "settings") {
            SettingsView()
                .showsAppIcon()
        }
    }
    
    static func spawn(with app: NSRunningApplication? = nil) {
        if !NSApplication.shared.windows.contains(where: { $0.identifier?.rawValue.contains("fullscreen") == true }) {
            let screen = NSScreen.main!
            
            let window = NSWindow(
                contentRect: NSRect(x: 0, y: 0, width: screen.frame.width, height: screen.frame.height),
                styleMask: [.borderless],
                backing: .buffered,
                defer: true
            )
            window.identifier = .init("fullscreen")
            window.contentView = NSHostingView(rootView: PickerView(window: window, confirmKillApp: app))
            window.backgroundColor = .clear
            window.isOpaque = true
            window.styleMask = [.borderless]
            window.hasShadow = false
            window.level = .screenSaver
            DispatchQueue.main.asyncAfter(deadline: .now() + 0.01) {
                window.makeKeyAndOrderFront(nil)
            }
        }
    }
}

struct PickerView: View {
    init(window: NSWindow, confirmKillApp: NSRunningApplication? = nil) {
        self.mouseLocation = CGPoint(
            x: NSEvent.mouseLocation.x,
            y: window.frame.height - NSEvent.mouseLocation.y
        )
        self.window = window
        self.receivedApp = confirmKillApp
    }
    @Environment(\.scenePhase) var scenePhase
    @Environment(\.openWindow) var openWindow

    @AppStorage("appIconDisplayMode") var appIconDisplayMode: AppIconDisplayMode = .whileInUse
    @AppStorage("askBeforeKilling") var askBeforeKilling = false

    @State private var screenshot: NSImage? = nil
    @State private var mouseLocation: CGPoint
    @State private var displaySize: CGSize = .zero
    @State private var shouldClose = false
    @State private var hasAppeared = false
    @State private var showError = false
    @State private var cancelButtonHovered = false
    @State private var confirmKillApp: NSRunningApplication?
    @State private var isKilling = false
    
    @StateObject var perms = PermissionManager.shared
    
    let receivedApp: NSRunningApplication?
    let window: NSWindow
    
    var body: some View {
        Group {
            if perms.isGranted, confirmKillApp == nil {
                ZStack {
                    Color.black.opacity(hasAppeared ? 0.75 : 0)
                        .mask(
                            Canvas { context, size in
                                context.fill(Path(CGRect(origin: .zero, size: size)), with: .color(.black))
                                context.blendMode = .destinationOut
                                context.fill(
                                    Path(ellipseIn: CGRect(x: mouseLocation.x - 150, y: mouseLocation.y - 150, width: 300, height: 300)),
                                    with: .radialGradient(Gradient(colors: [.black, .clear]), center: mouseLocation, startRadius: 0, endRadius: 75)
                                )
                            }
                        )
                        .overlay(alignment: .bottomLeading) {
                            HStack(alignment: .bottom) {
                                BottomBarButton("Cancel", systemImage: "xmark") {
                                    shouldClose = true
                                }
                                .keyboardShortcut(.escape, modifiers: [])
                                BottomBarButton("Settings", systemImage: "gear") {
                                    openWindow(id: "settings")
                                }
                            }
                            .padding()
                        }
                }
                .onAppear {
                    setupMouseTracking()
                }
                .onTapGesture {
                    let screenPoint = window.convertToScreen(CGRect(origin: mouseLocation, size: .zero)).origin
                    print("Real Screen Position: \(screenPoint)")
                    
                    hideDockIcon()
                    shouldClose = true
                    DispatchQueue.main.asyncAfter(deadline: .now() + 0.55) {
                        // Use the Accessibility API
                        let systemWideElement = AXUIElementCreateSystemWide()
                        var element: AXUIElement?
                        let result = AXUIElementCopyElementAtPosition(systemWideElement, Float(screenPoint.x), Float(screenPoint.y), &element)
                        
                        if result == .success, let element = element {
                            var pid: pid_t = 0
                            AXUIElementGetPid(element, &pid)
                            if let app = NSRunningApplication(processIdentifier: pid) {
                                let appName = app.localizedName ?? "Unknown App"
                                print("Application under cursor: \(appName)")
                                if askBeforeKilling {
                                    confirmKillApp = app
                                    KillMyAppApp.spawn(with: app)
                                } else {
                                    terminateApp(app, name: appName)
                                }
                            }
                        } else {
                            sendNotification(icon: nil, title: "An Error occured", message: "KillMyApp was unable to find the App under the cursor, please try again")
                        }
                    }
                }
                .onChange(of: scenePhase) { _ in
                    let locationInWindow = NSEvent.mouseLocation
                    
                    // Flip the Y axis: Window Height - Mouse Y
                    self.mouseLocation = CGPoint(
                        x: locationInWindow.x,
                        y: window.frame.height - locationInWindow.y
                    )
                }
            } else if perms.isGranted, let confirmKillApp {
                ZStack {
                    Color.black.opacity(hasAppeared ? 0.75 : 0)
                        .onTapGesture {
                            shouldClose = true
                        }
                    VStack {
                        let appName = confirmKillApp.localizedName ?? "Unknown App"
                        let appIcon = Image(nsImage: confirmKillApp.icon ?? NSApp.applicationIconImage)
                            .resizable()
                            .scaledToFit()
                            .frame(width: 100, height: 100)
                        VStack {
                            appIcon
                                .background {
                                    appIcon
                                        .blur(radius: 25)
                                        .opacity(0.5)
                                }
                                .padding()
                            
                            Text("Kill \"\(appName)\"")
                                .multilineTextAlignment(.center)
                                .font(.title.bold())
                            Text("Are you sure you want to kill \(appName)?")
                                .foregroundStyle(.secondary)
                                .multilineTextAlignment(.center)
                                .frame(height: 50)
                        }
                        .padding(.horizontal)
                        .padding(.vertical, 10)
                        VStack {
                            Button(action: {
                                withAnimation {
                                    isKilling = true
                                }
                                DispatchQueue.main.asyncAfter(deadline: .now() + 0.25) {
                                    terminateApp(confirmKillApp, name: appName)
                                    shouldClose = true
                                }
                            }) {
                                HStack {
                                    Spacer()
                                    if isKilling {
                                        ProgressView()
                                            .controlSize(.small)
                                    } else {
                                        Text("Yes")
                                            .bold()
                                    }
                                    Spacer()
                                }
                                .padding(12.5)
                                .roundedBackground(in: Capsule(), tint: .accentColor)
                                .contentShape(.capsule)
                            }
                            .buttonStyle(.plain)
                            .tint(Color.accentColor)
                            Button(action: {
                                self.confirmKillApp = nil
                            }) {
                                HStack {
                                    Spacer()
                                    Text("No")
                                        .bold()
                                    Spacer()
                                }
                                .padding(12.5)
                                .roundedBackground(in: Capsule())
                                .contentShape(.capsule)
                                .overlay {
                                    Capsule()
                                        .stroke(.gray.opacity(0.25))
                                }
                            }
                            .buttonStyle(.plain)
                        }
                        .padding(10)
                    }
                    .frame(maxWidth: 350)
                    .roundedBackground()
                    .scaleEffect(hasAppeared ? 1 : 0.25)
                    .padding()
                }
            } else {
                ZStack(alignment: perms.isWaitingForGrant ? .bottom : .center) {
                    Color.black.opacity(hasAppeared && !perms.isWaitingForGrant ? 0.75 : 0)
                        .onTapGesture {
                            shouldClose = true
                        }
                    VStack {
                        let appIcon = Image(nsImage: NSApp.applicationIconImage)
                            .resizable()
                            .scaledToFit()
                            .frame(width: 100, height: 100)
                        VStack {
                            appIcon
                                .background {
                                    appIcon
                                        .blur(radius: 25)
                                        .opacity(0.5)
                                }
                                .padding()
                            
                            Text("Permission Required")
                                .multilineTextAlignment(.center)
                                .font(.title.bold())
                            Text("The Accessibility Permission is required so KillMyApp can detect the App you want to kill from under the mouse cursor")
                                .foregroundStyle(.secondary)
                                .multilineTextAlignment(.center)
                                .frame(height: 50)
                        }
                        .padding(.horizontal)
                        .padding(.vertical, 10)
                        VStack {
                            if showError {
                                Label("That didn't work, please try again", systemImage: "exclamationmark.triangle.fill")
                                    .foregroundStyle(.red)
                                    .bold()
                            }
                            Button(action: {
                                showError = false
                                perms.prompt()
                            }) {
                                HStack {
                                    Spacer()
                                    if perms.isWaitingForGrant {
                                        ProgressView()
                                            .controlSize(.small)
                                    } else {
                                        Text("Grant")
                                            .bold()
                                    }
                                    Spacer()
                                }
                                .padding(12.5)
                                .roundedBackground(in: Capsule(), tint: .accentColor)
                                .contentShape(.capsule)
                            }
                            .buttonStyle(.plain)
                            .tint(Color.accentColor)
                        }
                        .padding(10)
                    }
                    .frame(maxWidth: 350)
                    .roundedBackground()
                    .scaleEffect(hasAppeared ? 1 : 0.25)
                    .padding()
                }
            }
        }
        .moveToSky()
        .onChange(of: shouldClose) { _ in
            if shouldClose {
                hasAppeared = false
                DispatchQueue.main.asyncAfter(deadline: .now() + 0.5) {
                    window.close()
                }
                if case .whileInUse = appIconDisplayMode {
                    hideDockIcon()
                } else if case .never = appIconDisplayMode {
                    hideDockIcon()
                }
            }
        }
        .onAppear {
            confirmKillApp = receivedApp
            hasAppeared = true
            if case .always = appIconDisplayMode {
                showDockIcon()
            } else if case .whileInUse = appIconDisplayMode {
                showDockIcon()
            }
        }
        .opacity(shouldClose ? 0 : 1)
        .animation(.easeInOut(duration: 0.5), value: shouldClose)
        .animation(.smooth(duration: 0.5), value: hasAppeared)
        .animation(.smooth(duration: 0.5), value: perms.isGranted)
        .animation(.smooth(duration: 0.5), value: perms.isWaitingForGrant)
        .animation(.smooth(duration: 0.5), value: confirmKillApp)
        .onChange(of: perms.isWaitingForGrant) { _ in
            if !perms.isWaitingForGrant && !perms.getIsGranted() {
                showError = true
            } else {
                showError = false
            }
        }
        .showsAppIcon()
        .onAppear {
            NotificationCenter.default.addObserver(forName: NSWindow.didResignKeyNotification, object: window,  queue: .main) { _ in
                shouldClose = true
            }
        }
    }

    func setupMouseTracking() {
        NSEvent.addLocalMonitorForEvents(matching: [.mouseMoved, .leftMouseDragged]) { event in
            let locationInWindow = event.locationInWindow
            
            // Flip the Y axis: Window Height - Mouse Y
            self.mouseLocation = CGPoint(
                x: locationInWindow.x,
                y: window.frame.height - locationInWindow.y
            )
            return event
        }
    }
    func terminateApp(_ app: NSRunningApplication, name appName: String) {
        if !app.terminate() {
            if app.forceTerminate() {
                sendNotification(icon: app.icon, title: "KillMyApp", message: "\"\(appName)\" was successfully quit forcefully.")
                print("App force terminated")
            } else {
                sendNotification(icon: app.icon, title: "KillMyApp", message: "\"\(appName)\" could not be force quit.")
                print("ERROR: could not terminate nor force terminate", app)
            }
        } else {
            sendNotification(icon: app.icon, title: "KillMyApp", message: "\"\(appName)\" was quit successfully.")
            print("App terminated")
        }
    }
}

class AppDelegate: NSObject, NSApplicationDelegate {
    func applicationShouldHandleReopen(_ sender: NSApplication, hasVisibleWindows: Bool) -> Bool {
        KillMyAppApp.spawn()
        PermissionManager.shared.isWaitingForGrant = false
        return true
    }
    func application(_ application: NSApplication, open urls: [URL]) {
        urls.forEach(handleURL)
    }
    func handleURL(_ url: URL) {
        switch url.host() {
        case "disableMenubarItemCheckOverride", "whereDidMyAppGo": UserDefaults.standard.set(false, forKey: "overrideMenubarItemCheck")
        default: break
        }
    }
}

func showDockIcon() {
    NSApp.setActivationPolicy(.regular)
}

func hideDockIcon() {
    NSApp.setActivationPolicy(.accessory)
}

extension View {
    @ViewBuilder func roundedBackground<S: Shape>(in shape: S = RoundedRectangle(cornerRadius: 25), tint: Color? = nil) -> some View {
        Group {
            if #available(macOS 26.0, *) {
                self
                    .glassEffect(.clear.tint(tint), in: shape)
            } else if let tint {
                self
                    .background {
                        shape
                            .foregroundStyle(tint)
                    }
            } else {
                self
                    .background {
                        shape
                            .foregroundStyle(.ultraThinMaterial)
                    }
            }
        }
        .contentShape(shape)
    }
}

extension NSWindow {
    @objc func swizzled_canBecomeKey() -> Bool {
        return true
    }

    static func swizzleCanBecomeKey() {
        let originalSelector = #selector(getter: NSWindow.canBecomeKey)
        let swizzledSelector = #selector(swizzled_canBecomeKey)

        guard
            let originalMethod = class_getInstanceMethod(NSWindow.self, originalSelector),
            let swizzledMethod = class_getInstanceMethod(NSWindow.self, swizzledSelector)
        else { return }

        method_exchangeImplementations(originalMethod, swizzledMethod)
    }
}

func sendNotification(icon: NSImage?, title: String, message: String) {
    let content = UNMutableNotificationContent()
    content.title = title
    content.body = message
    
    if let iconURL = tempStoreIcon(icon) {
        try? content.attachments.append(.init(identifier: UUID().uuidString, url: iconURL))
    }
    let notificationCenter = UNUserNotificationCenter.current()
    let trigger = UNTimeIntervalNotificationTrigger(timeInterval: 0.10, repeats: false)
    let req = UNNotificationRequest(identifier: UUID().uuidString, content: content, trigger: trigger)
    notificationCenter.add(req)
}

func tempStoreIcon(_ icon: NSImage?) -> URL? {
    guard let icon else { return nil }
    
    guard let tiffData = icon.tiffRepresentation,
          let bitmap = NSBitmapImageRep(data: tiffData),
          let pngData = bitmap.representation(using: .png, properties: [:]) else {
        return nil
    }
    
    let tempURL = URL.temporaryDirectory
        .appendingPathComponent(UUID().uuidString)
        .appendingPathExtension("png")
    
    do {
        try pngData.write(to: tempURL)
        return tempURL
    } catch {
        print("Failed to write icon to temp file:", error)
        return nil
    }
}

struct ShowsAppIconModifier: ViewModifier {
    @AppStorage("appIconDisplayMode") var appIconDisplayMode: AppIconDisplayMode = .whileInUse
    @State var isDisplayed = false
    
    func body(content: Content) -> some View {
        content
            .onAppear {
                isDisplayed = true
                switch appIconDisplayMode {
                case .always:
                    showDockIcon()
                case .never:
                    hideDockIcon()
                case .whileInUse:
                    showDockIcon()
                }
                DispatchQueue.main.asyncAfter(deadline: .now() + 0.01) {
                    NSApp.activate(ignoringOtherApps: true)
                }
            }
            .onDisappear {
                isDisplayed = false
                switch appIconDisplayMode {
                case .always:
                    showDockIcon()
                case .never:
                    hideDockIcon()
                case .whileInUse:
                    hideDockIcon()
                }
            }
            .onChange(of: appIconDisplayMode) { _ in
                if case .never = appIconDisplayMode {
                    DispatchQueue.main.asyncAfter(deadline: .now() + 0.01) {
                        NSApp.activate(ignoringOtherApps: true)
                    }
                } else if case .whileInUse = appIconDisplayMode, isDisplayed {
                    showDockIcon()
                }
            }
    }
}

extension View {
    func showsAppIcon() -> some View {
        modifier(ShowsAppIconModifier())
    }
}

struct BottomBarButton: View {
    init(_ title: LocalizedStringKey, systemImage: String, action: @escaping () -> Void) {
        self.title = title
        self.systemImage = systemImage
        self.action = action
    }
    @State var buttonHovered = false
    
    var title: LocalizedStringKey
    var systemImage: String
    var action: () -> Void
    var body: some View {
        VStack {
            if buttonHovered {
                Text(title)
                    .foregroundStyle(.secondary)
                    .font(.caption)
                    .padding(.horizontal, 5)
                    .padding(.vertical, 2.5)
                    .background {
                        RoundedRectangle(cornerRadius: 5)
                            .foregroundStyle(.ultraThinMaterial)
                    }
            }
            Button(action: action) {
                Image(systemName: systemImage)
                    .font(.system(size: 25))
                    .frame(width: 25, height: 25)
                    .padding()
                    .roundedBackground(in: Circle())
                    .onHover { isHovering in
                        withAnimation {
                            buttonHovered = isHovering
                        }
                    }
                    .scaleEffect(buttonHovered ? 1 : 0.5)
            }
            .buttonStyle(.plain)
            .padding(.horizontal, buttonHovered ? 0 : -20)
        }
    }
}
