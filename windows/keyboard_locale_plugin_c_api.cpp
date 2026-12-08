#include "include/keyboard_locale/keyboard_locale_plugin_c_api.h"

#include <flutter/plugin_registrar_windows.h>

#include "keyboard_locale_plugin.h"

void KeyboardLocalePluginCApiRegisterWithRegistrar(
    FlutterDesktopPluginRegistrarRef registrar) {
  keyboard_locale::KeyboardLocalePlugin::RegisterWithRegistrar(
      flutter::PluginRegistrarManager::GetInstance()
          ->GetRegistrar<flutter::PluginRegistrarWindows>(registrar));
}
