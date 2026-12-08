#
# To learn more about a Podspec see http://guides.cocoapods.org/syntax/podspec.html.
# Run `pod lib lint keyboard_language.podspec` to validate before publishing.
#
Pod::Spec.new do |s|
  s.name             = 'keyboard_language'
  s.version          = '0.1.0'
  s.summary          = 'Read, watch and switch the keyboard language from Flutter.'
  s.description      = <<-DESC
Read, watch and switch the keyboard (input) language, and give each text field its own keyboard language.
                       DESC
  s.homepage         = 'https://github.com/developerashkan/keyboard_language'
  s.license          = { :file => '../LICENSE' }
  s.author           = { 'Ashkan Bahmani' => '74037732+developerashkan@users.noreply.github.com' }
  s.source           = { :path => '.' }
  s.source_files = 'keyboard_language/Sources/keyboard_language/**/*'
  s.dependency 'Flutter'
  s.platform = :ios, '15.0'

  # Flutter.framework does not contain a i386 slice.
  s.pod_target_xcconfig = { 'DEFINES_MODULE' => 'YES', 'EXCLUDED_ARCHS[sdk=iphonesimulator*]' => 'i386' }
  s.swift_version = '5.0'

  # If your plugin requires a privacy manifest, for example if it uses any
  # required reason APIs, update the PrivacyInfo.xcprivacy file to describe your
  # plugin's privacy impact, and then uncomment this line. For more information,
  # see https://developer.apple.com/documentation/bundleresources/privacy_manifest_files
  s.resource_bundles = {'keyboard_language_privacy' => ['keyboard_language/Sources/keyboard_language/PrivacyInfo.xcprivacy']}
end
