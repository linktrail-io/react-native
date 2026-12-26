require "json"

package = JSON.parse(File.read(File.join(__dir__, "package.json")))

Pod::Spec.new do |s|
  s.name         = "LinktrailReactNative"
  s.version      = package["version"]
  s.summary      = package["description"]
  s.homepage     = package["homepage"]
  s.license      = package["license"]
  s.authors      = package["author"]

  s.platforms    = { :ios => "15.1" }
  s.source       = { :git => "https://github.com/linktrail-io/react-native.git", :tag => "#{s.version}" }

  s.source_files = "ios/*.{h,m,mm,swift}"
  s.swift_version = "5.9"

  # The binary LinkTrail iOS SDK, bundled in this package: CocoaPods trunk accepts no new versions,
  # so it can't be a pod dependency. Update it with scripts/update-ios-sdk.sh.
  s.vendored_frameworks = "ios/Frameworks/LinkTrailSDK.xcframework"

  s.pod_target_xcconfig = {
    "DEFINES_MODULE" => "YES",
  }

  install_modules_dependencies(s)
end
