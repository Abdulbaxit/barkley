import AppKit

/// The private calls that put Barkley's bar on the Touch Bar in every app, with a button
/// for it in the Control Strip. MTMR and Pock rely on the same ones. They are looked up
/// at runtime so the project builds with the Command Line Tools alone.
enum PrivateTouchBar {
    private static let dfr = dlopen("/System/Library/PrivateFrameworks/DFRFoundation.framework/DFRFoundation", RTLD_LAZY)

    private static func function<T>(_ name: String, as _: T.Type) -> T? {
        guard let dfr, let symbol = dlsym(dfr, name) else { return nil }
        return unsafeBitCast(symbol, to: T.self)
    }

    private static func classMethod<T>(_ cls: AnyClass, _ name: String, as _: T.Type) -> (selector: Selector, call: T)? {
        let selector = NSSelectorFromString(name)
        guard let method = class_getClassMethod(cls, selector) else { return nil }
        return (selector, unsafeBitCast(method_getImplementation(method), to: T.self))
    }

    static var isAvailable: Bool {
        class_getClassMethod(NSTouchBar.self, NSSelectorFromString("presentSystemModalTouchBar:systemTrayItemIdentifier:")) != nil
    }

    static func showCloseBox(_ show: Bool) {
        typealias Fn = @convention(c) (Bool) -> Void
        function("DFRSystemModalShowsCloseBoxWhenFrontMost", as: Fn.self)?(show)
    }

    static func setControlStripPresence(_ identifier: NSTouchBarItem.Identifier, _ present: Bool) {
        typealias Fn = @convention(c) (NSString, Bool) -> Void
        function("DFRElementSetControlStripPresenceForIdentifier", as: Fn.self)?(identifier.rawValue as NSString, present)
    }

    static func addSystemTrayItem(_ item: NSTouchBarItem) {
        typealias Fn = @convention(c) (AnyObject, Selector, NSTouchBarItem) -> Void
        guard let method = classMethod(NSTouchBarItem.self, "addSystemTrayItem:", as: Fn.self) else { return }
        method.call(NSTouchBarItem.self, method.selector, item)
    }

    /// With `coverControlStrip` the bar takes the whole Touch Bar; otherwise the Control Strip
    /// (brightness, volume, Siri) stays on the right.
    static func present(_ bar: NSTouchBar, coverControlStrip: Bool, tray: NSTouchBarItem.Identifier) {
        typealias WithPlacement = @convention(c) (AnyObject, Selector, NSTouchBar, Int64, NSString) -> Void
        typealias Plain = @convention(c) (AnyObject, Selector, NSTouchBar, NSString) -> Void
        if coverControlStrip,
           let method = classMethod(NSTouchBar.self, "presentSystemModalTouchBar:placement:systemTrayItemIdentifier:", as: WithPlacement.self) {
            method.call(NSTouchBar.self, method.selector, bar, 1, tray.rawValue as NSString)
        } else if let method = classMethod(NSTouchBar.self, "presentSystemModalTouchBar:systemTrayItemIdentifier:", as: Plain.self) {
            method.call(NSTouchBar.self, method.selector, bar, tray.rawValue as NSString)
        }
    }

    static func minimize(_ bar: NSTouchBar) {
        typealias Fn = @convention(c) (AnyObject, Selector, NSTouchBar) -> Void
        guard let method = classMethod(NSTouchBar.self, "minimizeSystemModalTouchBar:", as: Fn.self) else { return }
        method.call(NSTouchBar.self, method.selector, bar)
    }

    static func dismiss(_ bar: NSTouchBar) {
        typealias Fn = @convention(c) (AnyObject, Selector, NSTouchBar) -> Void
        guard let method = classMethod(NSTouchBar.self, "dismissSystemModalTouchBar:", as: Fn.self) else { return }
        method.call(NSTouchBar.self, method.selector, bar)
    }
}
