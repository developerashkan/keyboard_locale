import Carbon
import Cocoa
import FlutterMacOS

/// Reads, lists and selects keyboard input sources with the Text Input
/// Sources (TIS) API, and reports changes from the distributed notification
/// macOS posts when the selected input source changes.
public class KeyboardLocalePlugin: NSObject, FlutterPlugin, FlutterStreamHandler {
  private var sink: FlutterEventSink?
  private var lastKey: String?
  private var previousSourceID: String?
  private var observer: NSObjectProtocol?

  public static func register(with registrar: FlutterPluginRegistrar) {
    let instance = KeyboardLocalePlugin()
    let channel = FlutterMethodChannel(name: "keyboard_locale", binaryMessenger: registrar.messenger)
    registrar.addMethodCallDelegate(instance, channel: channel)
    let events = FlutterEventChannel(name: "keyboard_locale/changes", binaryMessenger: registrar.messenger)
    events.setStreamHandler(instance)
  }

  public func handle(_ call: FlutterMethodCall, result: @escaping FlutterResult) {
    switch call.method {
    case "current":
      result(Self.toMap(TISCopyCurrentKeyboardInputSource().takeRetainedValue()))
    case "available":
      result(Self.selectableSources().compactMap(Self.toMap))
    case "select":
      let args = call.arguments as? [String: Any]
      guard let id = args?["id"] as? String,
        let source = Self.selectableSources().first(where: { Self.string($0, kTISPropertyInputSourceID) == id })
      else {
        result(false)
        return
      }
      if previousSourceID == nil {
        previousSourceID = Self.string(TISCopyCurrentKeyboardInputSource().takeRetainedValue(), kTISPropertyInputSourceID)
      }
      let status = TISSelectInputSource(source)
      let now = Self.string(TISCopyCurrentKeyboardInputSource().takeRetainedValue(), kTISPropertyInputSourceID)
      // macOS doesn't always post the change notification to the process
      // that made the change.
      emitIfChanged()
      result(status == noErr && now == id)
    case "reset":
      if let previous = previousSourceID,
        let source = Self.selectableSources().first(where: { Self.string($0, kTISPropertyInputSourceID) == previous })
      {
        _ = TISSelectInputSource(source)
      }
      previousSourceID = nil
      emitIfChanged()
      result(nil)
    case "capabilities":
      result(["read": true, "listen": true, "available": true, "switching": "system", "backend": "tis"])
    default:
      result(FlutterMethodNotImplemented)
    }
  }

  private static func property(_ source: TISInputSource, _ key: CFString) -> AnyObject? {
    guard let pointer = TISGetInputSourceProperty(source, key) else { return nil }
    return Unmanaged<AnyObject>.fromOpaque(pointer).takeUnretainedValue()
  }

  private static func string(_ source: TISInputSource, _ key: CFString) -> String? {
    property(source, key) as? String
  }

  /// Keyboard layouts and input methods the user can switch to: the ones in
  /// the menu bar's input menu.
  private static func selectableSources() -> [TISInputSource] {
    let filter: [CFString: Any] = [
      kTISPropertyInputSourceCategory: kTISCategoryKeyboardInputSource as Any,
      kTISPropertyInputSourceIsSelectCapable: true,
    ]
    guard let list = TISCreateInputSourceList(filter as CFDictionary, false)?.takeRetainedValue() as? [TISInputSource]
    else { return [] }
    return list.filter { source in
      // Input-mode entries (such as Hiragana under Japanese) carry no
      // language of their own; keep the ones that do.
      (property(source, kTISPropertyInputSourceLanguages) as? [String])?.isEmpty == false
    }
  }

  private static func toMap(_ source: TISInputSource) -> [String: Any?]? {
    guard let languages = property(source, kTISPropertyInputSourceLanguages) as? [String],
      let tag = languages.first
    else { return nil }
    return [
      "tag": tag,
      "name": string(source, kTISPropertyLocalizedName),
      "id": string(source, kTISPropertyInputSourceID),
    ]
  }

  private func emitIfChanged() {
    guard let sink = sink else { return }
    let now = Self.toMap(TISCopyCurrentKeyboardInputSource().takeRetainedValue())
    let key = (now?["id"] as? String) ?? ""
    if key == lastKey { return }
    lastKey = key
    sink(now)
  }

  public func onListen(withArguments arguments: Any?, eventSink events: @escaping FlutterEventSink) -> FlutterError? {
    sink = events
    lastKey = nil
    let name = Notification.Name(kTISNotifySelectedKeyboardInputSourceChanged as String)
    observer = DistributedNotificationCenter.default().addObserver(forName: name, object: nil, queue: .main) {
      [weak self] _ in
      self?.emitIfChanged()
    }
    emitIfChanged()
    return nil
  }

  public func onCancel(withArguments arguments: Any?) -> FlutterError? {
    if let observer = observer {
      DistributedNotificationCenter.default().removeObserver(observer)
    }
    observer = nil
    sink = nil
    return nil
  }
}
