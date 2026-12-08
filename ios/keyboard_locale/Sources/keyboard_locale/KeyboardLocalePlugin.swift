import Flutter
import ObjectiveC
import UIKit

/// Reads the keyboard language from the first responder's `textInputMode`,
/// and chooses the keyboard for Flutter's text fields by overriding
/// `textInputMode` on the engine's `FlutterTextInputView`.
///
/// UIKit shows the keyboard that the first responder's `textInputMode` names,
/// if the user has it enabled. That is the documented way for an app to pick
/// a keyboard language for a text view; Flutter's view doesn't override it,
/// so this plugin adds the override to that class.
public class KeyboardLocalePlugin: NSObject, FlutterPlugin, FlutterStreamHandler {
  private var sink: FlutterEventSink?
  /// The language last sent to Dart; nil before the first event.
  private var lastKey: String?
  private var lastKnown: UITextInputMode?
  /// The user's keyboard before the first `select`, restored by `reset`.
  private var previousMode: UITextInputMode?
  /// True while `reset` is waiting for UIKit to show `previousMode`.
  private var restoring = false

  public static func register(with registrar: FlutterPluginRegistrar) {
    let instance = KeyboardLocalePlugin()
    let channel = FlutterMethodChannel(name: "keyboard_locale", binaryMessenger: registrar.messenger())
    registrar.addMethodCallDelegate(instance, channel: channel)
    let events = FlutterEventChannel(name: "keyboard_locale/changes", binaryMessenger: registrar.messenger())
    events.setStreamHandler(instance)
    TextInputModeOverride.install()
    let center = NotificationCenter.default
    center.addObserver(
      instance, selector: #selector(inputModeChanged),
      name: UITextInputMode.currentInputModeDidChangeNotification, object: nil)
    center.addObserver(
      instance, selector: #selector(inputModeChanged),
      name: UIResponder.keyboardDidShowNotification, object: nil)
  }

  public func handle(_ call: FlutterMethodCall, result: @escaping FlutterResult) {
    switch call.method {
    case "current":
      result(currentMap())
    case "available":
      result(availableModes().map(Self.toMap))
    case "select":
      let args = call.arguments as? [String: Any]
      guard let id = (args?["id"] as? String) ?? (args?["tag"] as? String),
        let mode = availableModes().first(where: { $0.primaryLanguage == id }),
        TextInputModeOverride.isInstalled
      else {
        result(false)
        return
      }
      if previousMode == nil && (TextInputModeOverride.preferred == nil || restoring) {
        previousMode = restoring ? TextInputModeOverride.preferred : realMode()
      }
      restoring = false
      TextInputModeOverride.preferred = mode
      reloadFlutterTextInput()
      result(true)
    case "reset":
      // UIKit keeps the last keyboard as the current one, so clearing the
      // override alone would leave the user in the requested language. Ask
      // for the keyboard they had before, until UIKit has switched back.
      if let previous = previousMode, previous.primaryLanguage != realMode()?.primaryLanguage {
        TextInputModeOverride.preferred = previous
        restoring = true
      } else {
        TextInputModeOverride.preferred = nil
        restoring = false
      }
      previousMode = nil
      reloadFlutterTextInput()
      result(nil)
    case "capabilities":
      result([
        "read": true,
        "listen": true,
        "available": true,
        "switching": TextInputModeOverride.isInstalled ? "focusedField" : "none",
        "backend": "uikit",
      ])
    default:
      result(FlutterMethodNotImplemented)
    }
  }

  private func availableModes() -> [UITextInputMode] {
    var seen = Set<String>()
    return UITextInputMode.activeInputModes.filter { mode in
      guard let lang = mode.primaryLanguage, lang != "emoji", lang != "dictation" else { return false }
      return seen.insert(lang).inserted
    }
  }

  private static func toMap(_ mode: UITextInputMode) -> [String: Any?] {
    let lang = mode.primaryLanguage ?? ""
    return [
      "tag": lang,
      "name": Locale.current.localizedString(forIdentifier: lang),
      "id": lang,
    ]
  }

  /// The mode the keyboard is really in. The override is bypassed so a
  /// switch made with the globe key is seen.
  private func realMode() -> UITextInputMode? {
    if let responder = FirstResponder.find() {
      let mode = TextInputModeOverride.withoutOverride { responder.textInputMode }
      if mode?.primaryLanguage != nil { lastKnown = mode }
    }
    return lastKnown
  }

  private func currentMap() -> [String: Any?]? {
    guard let mode = realMode(), let lang = mode.primaryLanguage, lang != "emoji", lang != "dictation" else {
      return nil
    }
    return Self.toMap(mode)
  }

  @objc private func inputModeChanged() {
    if restoring {
      if let real = realMode(), real.primaryLanguage == TextInputModeOverride.preferred?.primaryLanguage {
        TextInputModeOverride.preferred = nil
        restoring = false
      }
      emitIfChanged()
      return
    }
    // A switch with the globe key wins over the requested language until the
    // field is focused again.
    if let preferred = TextInputModeOverride.preferred, let real = realMode(),
      real.primaryLanguage != preferred.primaryLanguage,
      FirstResponder.find().map({ TextInputModeOverride.isFlutterView($0) }) == true
    {
      TextInputModeOverride.userOverrodeAt = Date()
    }
    emitIfChanged()
  }

  private func emitIfChanged() {
    guard let sink = sink else { return }
    let now = currentMap()
    let key = (now?["tag"] as? String) ?? ""
    if key == lastKey { return }
    lastKey = key
    sink(now)
  }

  private func reloadFlutterTextInput() {
    TextInputModeOverride.userOverrodeAt = nil
    if let responder = FirstResponder.find(), TextInputModeOverride.isFlutterView(responder) {
      responder.reloadInputViews()
    }
  }

  public func onListen(withArguments arguments: Any?, eventSink events: @escaping FlutterEventSink) -> FlutterError? {
    sink = events
    lastKey = nil
    emitIfChanged()
    return nil
  }

  public func onCancel(withArguments arguments: Any?) -> FlutterError? {
    sink = nil
    return nil
  }
}

/// Finds the first responder without walking the view tree.
enum FirstResponder {
  fileprivate static weak var found: UIResponder?

  static func find() -> UIResponder? {
    found = nil
    UIApplication.shared.sendAction(#selector(UIResponder.kl_captureFirstResponder(_:)), to: nil, from: nil, for: nil)
    return found
  }
}

extension UIResponder {
  @objc fileprivate func kl_captureFirstResponder(_ sender: Any?) {
    FirstResponder.found = self
  }
}

/// Adds a `textInputMode` getter to `FlutterTextInputView` that returns the
/// requested mode, and otherwise behaves as before.
enum TextInputModeOverride {
  static var preferred: UITextInputMode?
  /// Set when the user picks another keyboard with the globe key while a
  /// language is requested: the user's choice is kept until the next request.
  static var userOverrodeAt: Date?
  private static var bypass = 0
  private(set) static var isInstalled = false
  private static var flutterClass: AnyClass?

  static func isFlutterView(_ responder: UIResponder) -> Bool {
    guard let cls = flutterClass else { return false }
    return responder.isKind(of: cls)
  }

  static func withoutOverride<T>(_ body: () -> T) -> T {
    bypass += 1
    defer { bypass -= 1 }
    return body()
  }

  static func install() {
    guard !isInstalled, let cls = NSClassFromString("FlutterTextInputView") else { return }
    let selector = #selector(getter: UIResponder.textInputMode)
    guard let method = class_getInstanceMethod(cls, selector) else { return }
    typealias Getter = @convention(c) (AnyObject, Selector) -> UITextInputMode?
    let original = unsafeBitCast(method_getImplementation(method), to: Getter.self)
    let block: @convention(block) (AnyObject) -> UITextInputMode? = { view in
      if bypass == 0, userOverrodeAt == nil, let mode = preferred {
        return mode
      }
      return original(view, selector)
    }
    // Adds the method to FlutterTextInputView (it inherits UIResponder's
    // today), or replaces it if a future engine defines one.
    class_replaceMethod(cls, selector, imp_implementationWithBlock(block), method_getTypeEncoding(method))
    flutterClass = cls
    isInstalled = true
  }
}
