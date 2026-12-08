#ifndef FLUTTER_PLUGIN_KEYBOARD_LANGUAGE_PLUGIN_H_
#define FLUTTER_PLUGIN_KEYBOARD_LANGUAGE_PLUGIN_H_

#include <windows.h>

#include <flutter/encodable_value.h>
#include <flutter/event_channel.h>
#include <flutter/method_channel.h>
#include <flutter/plugin_registrar_windows.h>

#include <memory>
#include <optional>
#include <string>

namespace keyboard_language {

// Reads, lists and activates keyboard layouts (HKLs) with the Win32 keyboard
// layout API, and reports WM_INPUTLANGCHANGE to Dart.
class KeyboardLanguagePlugin : public flutter::Plugin {
 public:
  static void RegisterWithRegistrar(flutter::PluginRegistrarWindows* registrar);

  explicit KeyboardLanguagePlugin(flutter::PluginRegistrarWindows* registrar);
  virtual ~KeyboardLanguagePlugin();

  KeyboardLanguagePlugin(const KeyboardLanguagePlugin&) = delete;
  KeyboardLanguagePlugin& operator=(const KeyboardLanguagePlugin&) = delete;

  void HandleMethodCall(const flutter::MethodCall<flutter::EncodableValue>& method_call,
                        std::unique_ptr<flutter::MethodResult<flutter::EncodableValue>> result);

  void SetSink(std::unique_ptr<flutter::EventSink<flutter::EncodableValue>> sink);

 private:
  std::optional<LRESULT> HandleWindowProc(HWND hwnd, UINT message, WPARAM wparam, LPARAM lparam);
  void EmitIfChanged();

  flutter::PluginRegistrarWindows* registrar_;
  std::unique_ptr<flutter::MethodChannel<flutter::EncodableValue>> channel_;
  std::unique_ptr<flutter::EventChannel<flutter::EncodableValue>> events_;
  int window_proc_id_ = -1;
  std::unique_ptr<flutter::EventSink<flutter::EncodableValue>> sink_;
  std::optional<std::string> last_sent_;
  HKL previous_layout_ = nullptr;
};

}  // namespace keyboard_language

#endif  // FLUTTER_PLUGIN_KEYBOARD_LANGUAGE_PLUGIN_H_
