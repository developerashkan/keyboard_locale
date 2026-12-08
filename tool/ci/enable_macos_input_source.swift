// Enables a keyboard layout for the current user, so CI can test switching.
//
//   swift tool/ci/enable_macos_input_source.swift com.apple.keylayout.Persian-ISIRI2901
import Carbon

let id = CommandLine.arguments.dropFirst().first ?? "com.apple.keylayout.Persian-ISIRI2901"
let filter = [kTISPropertyInputSourceID as String: id] as CFDictionary
guard let list = TISCreateInputSourceList(filter, true)?.takeRetainedValue() as? [TISInputSource],
  let source = list.first
else {
  print("input source \(id) is not installed")
  exit(1)
}
let status = TISEnableInputSource(source)
print("TISEnableInputSource(\(id)) = \(status)")
exit(status == noErr ? 0 : 1)
