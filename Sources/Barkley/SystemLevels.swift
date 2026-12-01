import AudioToolbox
import CoreAudio
import CoreGraphics
import Foundation

/// The volume of the current output (speakers, headphones…), through Core Audio.
enum SystemVolume {
    private static var volume = AudioObjectPropertyAddress(
        mSelector: kAudioHardwareServiceDeviceProperty_VirtualMainVolume,
        mScope: kAudioDevicePropertyScopeOutput,
        mElement: kAudioObjectPropertyElementMain)
    private static var mute = AudioObjectPropertyAddress(
        mSelector: kAudioDevicePropertyMute,
        mScope: kAudioDevicePropertyScopeOutput,
        mElement: kAudioObjectPropertyElementMain)

    private static var output: AudioDeviceID? {
        var device = AudioDeviceID(0)
        var size = UInt32(MemoryLayout<AudioDeviceID>.size)
        var address = AudioObjectPropertyAddress(
            mSelector: kAudioHardwarePropertyDefaultOutputDevice,
            mScope: kAudioObjectPropertyScopeGlobal,
            mElement: kAudioObjectPropertyElementMain)
        let status = AudioObjectGetPropertyData(AudioObjectID(kAudioObjectSystemObject), &address, 0, nil, &size, &device)
        return status == noErr && device != 0 ? device : nil
    }

    /// From 0 to 1; nil when the output has no volume of its own (some HDMI and USB devices).
    static var level: Float? {
        guard let device = output, AudioObjectHasProperty(device, &volume) else { return nil }
        var value = Float32(0)
        var size = UInt32(MemoryLayout<Float32>.size)
        return AudioObjectGetPropertyData(device, &volume, 0, nil, &size, &value) == noErr ? value : nil
    }

    @discardableResult
    static func set(_ level: Float) -> Bool {
        guard let device = output, AudioObjectHasProperty(device, &volume) else { return false }
        var value = Float32(max(0, min(1, level)))
        let done = AudioObjectSetPropertyData(device, &volume, 0, nil, UInt32(MemoryLayout<Float32>.size), &value) == noErr
        // Turning it up unmutes, as the volume keys do.
        if done, value > 0, isMuted { isMuted = false }
        return done
    }

    static var isMuted: Bool {
        get {
            guard let device = output, AudioObjectHasProperty(device, &mute) else { return false }
            var value = UInt32(0)
            var size = UInt32(MemoryLayout<UInt32>.size)
            return AudioObjectGetPropertyData(device, &mute, 0, nil, &size, &value) == noErr && value != 0
        }
        set {
            guard let device = output, AudioObjectHasProperty(device, &mute) else { return }
            var value = UInt32(newValue ? 1 : 0)
            AudioObjectSetPropertyData(device, &mute, 0, nil, UInt32(MemoryLayout<UInt32>.size), &value)
        }
    }
}

/// The built-in display's brightness, through DisplayServices, the private framework macOS's
/// own brightness keys use. Loaded at runtime, like the Touch Bar calls.
enum DisplayBrightness {
    private typealias Get = @convention(c) (CGDirectDisplayID, UnsafeMutablePointer<Float>) -> Int32
    private typealias Set = @convention(c) (CGDirectDisplayID, Float) -> Int32

    private static let framework = dlopen("/System/Library/PrivateFrameworks/DisplayServices.framework/DisplayServices", RTLD_NOW)
    private static let getBrightness = framework.flatMap { dlsym($0, "DisplayServicesGetBrightness") }.map { unsafeBitCast($0, to: Get.self) }
    private static let setBrightness = framework.flatMap { dlsym($0, "DisplayServicesSetBrightness") }.map { unsafeBitCast($0, to: Set.self) }

    /// The built-in screen, or the main one when the lid is closed.
    private static var display: CGDirectDisplayID {
        var count: UInt32 = 0
        CGGetOnlineDisplayList(0, nil, &count)
        var displays = [CGDirectDisplayID](repeating: 0, count: Int(count))
        CGGetOnlineDisplayList(count, &displays, &count)
        return displays.first { CGDisplayIsBuiltin($0) != 0 } ?? CGMainDisplayID()
    }

    /// From 0 to 1; nil when the display can't be read.
    static var level: Float? {
        var value: Float = 0
        guard let getBrightness, getBrightness(display, &value) == 0 else { return nil }
        return value
    }

    @discardableResult
    static func set(_ level: Float) -> Bool {
        guard let setBrightness else { return false }
        return setBrightness(display, max(0, min(1, level))) == 0
    }
}
