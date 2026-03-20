//
//  PermissionManager.swift
//  KillMyApp
//
//  Created by Tim on 15.03.26.
//

import SwiftUI
import Combine
import ApplicationServices

class PermissionManager: ObservableObject {
    private init() {
        self.startMonitoring()
    }
    static let shared = PermissionManager()
    
    var timer: Timer?
    
    @Published var isGranted: Bool = AXIsProcessTrusted() {
        didSet {
            if isGranted {
                warmUpAccessibilityAPI()
            }
        }
    }
    @Published var isWaitingForGrant = false
    
    func getIsGranted() -> Bool {
        AXIsProcessTrusted()
    }
    func prompt() {
        isWaitingForGrant = true
        let options: NSDictionary = [
            kAXTrustedCheckOptionPrompt.takeUnretainedValue() as String: true
        ]
        AXIsProcessTrustedWithOptions(options)
    }
    func openAccessibilitySettingsManually() {
        if let url = URL(string: "x-apple.systempreferences:com.apple.preference.security?Privacy_Accessibility") {
            NSWorkspace.shared.open(url)
        }
    }
    
    func startMonitoring() {
        stopMonitoring()
        timer = Timer.scheduledTimer(withTimeInterval: 1, repeats: true) { [weak self] _ in
            guard let self else { return }
            DispatchQueue.main.async {
                self.isGranted = self.getIsGranted()
                if self.isGranted {
                    self.isWaitingForGrant = false
                }
            }
        }
    }
    func stopMonitoring() {
        timer?.invalidate()
        timer = nil
    }
}

func warmUpAccessibilityAPI() {
    let systemWide = AXUIElementCreateSystemWide()
    var dummy: CFTypeRef? = nil
    let _ = AXUIElementCopyAttributeValue(systemWide, kAXFocusedWindowAttribute as CFString, &dummy)
}
