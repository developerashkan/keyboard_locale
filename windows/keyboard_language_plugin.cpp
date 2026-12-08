#include "keyboard_language_plugin.h"

// This must be included before many other Windows headers.
#include <windows.h>

#include <flutter/event_stream_handler_functions.h>
#include <flutter/standard_method_codec.h>

#include <cstdio>
#include <cstdlib>
#include <memory>
#include <string>
#include <vector>

namespace keyboard_language {

namespace {

using flutter::EncodableList;
using flutter::EncodableMap;
using flutter::EncodableValue;

std::string ToUtf8(const wchar_t* wide) {
  if (wide == nullptr || *wide == L'\0') return std::string();
  int size = WideCharToMultiByte(CP_UTF8, 0, wide, -1, nullptr, 0, nullptr, nullptr);
  if (size <= 1) return std::string();
  std::string out(static_cast<size_t>(size - 1), '\0');
  WideCharToMultiByte(CP_UTF8, 0, wide, -1, out.data(), size, nullptr, nullptr);
  return out;
}

// The HKL as text. Its low word is the input language; the high word is the
// physical layout (or an IME). Dart treats it as opaque.
std::string HklId(HKL hkl) {
  char buffer[32];
  std::snprintf(buffer, sizeof(buffer), "%llX",
                static_cast<unsigned long long>(reinterpret_cast<uintptr_t>(hkl)));
  return buffer;
}

HKL HklFromId(const std::string& id) {
  return reinterpret_cast<HKL>(static_cast<uintptr_t>(std::strtoull(id.c_str(), nullptr, 16)));
}

// {tag, name, id} for a keyboard layout, or null if it has no language.
EncodableValue LayoutValue(HKL hkl) {
  if (hkl == nullptr) return EncodableValue();
  LANGID lang = LOWORD(reinterpret_cast<uintptr_t>(hkl));
  wchar_t locale[LOCALE_NAME_MAX_LENGTH] = {0};
  if (LCIDToLocaleName(MAKELCID(lang, SORT_DEFAULT), locale, LOCALE_NAME_MAX_LENGTH, 0) == 0) {
    return EncodableValue();
  }
  wchar_t display[256] = {0};
  GetLocaleInfoEx(locale, LOCALE_SLOCALIZEDDISPLAYNAME, display, 256);
  EncodableMap map;
  map[EncodableValue("tag")] = EncodableValue(ToUtf8(locale));
  std::string name = ToUtf8(display);
  map[EncodableValue("name")] = name.empty() ? EncodableValue() : EncodableValue(name);
  map[EncodableValue("id")] = EncodableValue(HklId(hkl));
  return EncodableValue(map);
}

std::vector<HKL> InstalledLayouts() {
  int count = GetKeyboardLayoutList(0, nullptr);
  std::vector<HKL> layouts(count > 0 ? count : 0);
  if (count > 0) GetKeyboardLayoutList(count, layouts.data());
  return layouts;
}

}  // namespace

// static
void KeyboardLanguagePlugin::RegisterWithRegistrar(flutter::PluginRegistrarWindows* registrar) {
  auto channel = std::make_unique<flutter::MethodChannel<EncodableValue>>(
      registrar->messenger(), "keyboard_language", &flutter::StandardMethodCodec::GetInstance());
  auto events = std::make_unique<flutter::EventChannel<EncodableValue>>(
      registrar->messenger(), "keyboard_language/changes", &flutter::StandardMethodCodec::GetInstance());

  auto plugin = std::make_unique<KeyboardLanguagePlugin>(registrar);
  KeyboardLanguagePlugin* plugin_pointer = plugin.get();

  channel->SetMethodCallHandler([plugin_pointer](const auto& call, auto result) {
    plugin_pointer->HandleMethodCall(call, std::move(result));
  });

  events->SetStreamHandler(std::make_unique<flutter::StreamHandlerFunctions<EncodableValue>>(
      [plugin_pointer](const EncodableValue* arguments,
                       std::unique_ptr<flutter::EventSink<EncodableValue>>&& sink)
          -> std::unique_ptr<flutter::StreamHandlerError<EncodableValue>> {
        plugin_pointer->SetSink(std::move(sink));
        return nullptr;
      },
      [plugin_pointer](const EncodableValue* arguments)
          -> std::unique_ptr<flutter::StreamHandlerError<EncodableValue>> {
        plugin_pointer->SetSink(nullptr);
        return nullptr;
      }));

  // The plugin owns its channels, so their handlers never outlive it.
  plugin->channel_ = std::move(channel);
  plugin->events_ = std::move(events);
  registrar->AddPlugin(std::move(plugin));
}

KeyboardLanguagePlugin::KeyboardLanguagePlugin(flutter::PluginRegistrarWindows* registrar)
    : registrar_(registrar) {
  window_proc_id_ = registrar_->RegisterTopLevelWindowProcDelegate(
      [this](HWND hwnd, UINT message, WPARAM wparam, LPARAM lparam) {
        return HandleWindowProc(hwnd, message, wparam, lparam);
      });
}

KeyboardLanguagePlugin::~KeyboardLanguagePlugin() {
  registrar_->UnregisterTopLevelWindowProcDelegate(window_proc_id_);
}

std::optional<LRESULT> KeyboardLanguagePlugin::HandleWindowProc(HWND hwnd, UINT message, WPARAM wparam,
                                                                LPARAM lparam) {
  if (message == WM_INPUTLANGCHANGE || message == WM_ACTIVATEAPP) EmitIfChanged();
  return std::nullopt;
}

void KeyboardLanguagePlugin::SetSink(std::unique_ptr<flutter::EventSink<EncodableValue>> sink) {
  sink_ = std::move(sink);
  last_sent_.reset();
  if (sink_) EmitIfChanged();
}

void KeyboardLanguagePlugin::EmitIfChanged() {
  if (!sink_) return;
  HKL now = GetKeyboardLayout(0);
  std::string id = HklId(now);
  if (last_sent_.has_value() && *last_sent_ == id) return;
  last_sent_ = id;
  sink_->Success(LayoutValue(now));
}

void KeyboardLanguagePlugin::HandleMethodCall(const flutter::MethodCall<EncodableValue>& method_call,
                                              std::unique_ptr<flutter::MethodResult<EncodableValue>> result) {
  const std::string& method = method_call.method_name();
  if (method == "current") {
    result->Success(LayoutValue(GetKeyboardLayout(0)));
  } else if (method == "available") {
    EncodableList list;
    for (HKL hkl : InstalledLayouts()) {
      EncodableValue value = LayoutValue(hkl);
      if (!value.IsNull()) list.push_back(value);
    }
    result->Success(EncodableValue(list));
  } else if (method == "select") {
    const auto* args = std::get_if<EncodableMap>(method_call.arguments());
    const std::string* id = nullptr;
    if (args) {
      auto it = args->find(EncodableValue("id"));
      if (it != args->end()) id = std::get_if<std::string>(&it->second);
    }
    if (id == nullptr) {
      result->Success(EncodableValue(false));
      return;
    }
    HKL target = HklFromId(*id);
    bool installed = false;
    for (HKL hkl : InstalledLayouts()) installed = installed || hkl == target;
    if (!installed) {
      result->Success(EncodableValue(false));
      return;
    }
    if (previous_layout_ == nullptr) previous_layout_ = GetKeyboardLayout(0);
    ActivateKeyboardLayout(target, KLF_SETFORPROCESS);
    bool switched = GetKeyboardLayout(0) == target;
    EmitIfChanged();
    result->Success(EncodableValue(switched));
  } else if (method == "reset") {
    if (previous_layout_ != nullptr) {
      ActivateKeyboardLayout(previous_layout_, KLF_SETFORPROCESS);
      previous_layout_ = nullptr;
      EmitIfChanged();
    }
    result->Success();
  } else if (method == "capabilities") {
    EncodableMap caps;
    caps[EncodableValue("read")] = EncodableValue(true);
    caps[EncodableValue("listen")] = EncodableValue(true);
    caps[EncodableValue("available")] = EncodableValue(true);
    caps[EncodableValue("switching")] = EncodableValue("system");
    caps[EncodableValue("backend")] = EncodableValue("win32");
    result->Success(EncodableValue(caps));
  } else {
    result->NotImplemented();
  }
}

}  // namespace keyboard_language
