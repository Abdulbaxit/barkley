import ServiceManagement

/// "Open at login", through SMAppService on macOS 13 and later.
enum LoginItem {
    static var isSupported: Bool {
        if #available(macOS 13, *) { return true }
        return false
    }

    static var isEnabled: Bool {
        if #available(macOS 13, *) { return SMAppService.mainApp.status == .enabled }
        return false
    }

    /// Returns whether it's on afterwards.
    @discardableResult
    static func set(_ enabled: Bool) -> Bool {
        if #available(macOS 13, *) {
            do {
                if enabled {
                    try SMAppService.mainApp.register()
                } else {
                    try SMAppService.mainApp.unregister()
                }
            } catch {
                log.error("Couldn't change the login item: \(error.localizedDescription)")
            }
        }
        return isEnabled
    }
}
