#
# To learn more about a Podspec see http://guides.cocoapods.org/syntax/podspec.html.
# Run `pod lib lint motion_activity.podspec` to validate before publishing.
#
Pod::Spec.new do |s|
  s.name             = 'motion_activity'
  s.version          = '0.1.0'
  s.summary          = 'Detects the current user activity (still, walking, running, cycling, in vehicle) using Activity Recognition on Android and Core Motion on iOS.'
  s.description      = <<-DESC
Detects the current user activity (still, walking, running, cycling, in vehicle) using Activity Recognition on Android and Core Motion on iOS.
                       DESC
  s.homepage         = 'https://github.com/ozdemirberkay/motion_activity'
  s.license          = { :file => '../LICENSE' }
  s.author           = 'Berkay Özdemir'
  s.source           = { :path => '.' }
  s.source_files = 'motion_activity/Sources/motion_activity/**/*'
  s.dependency 'Flutter'
  s.frameworks = 'CoreMotion'
  s.platform = :ios, '15.0'

  # Flutter.framework does not contain a i386 slice.
  s.pod_target_xcconfig = { 'DEFINES_MODULE' => 'YES', 'EXCLUDED_ARCHS[sdk=iphonesimulator*]' => 'i386' }
  s.swift_version = '5.9'
end
