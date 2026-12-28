Pod::Spec.new do |s|
  s.name             = 'RustifyFFI'
  s.version          = '0.2.2'
  s.summary          = 'Rustify native Spotify engine FFI static XCFramework.'
  s.homepage         = 'https://github.com/Davidonchik/rustify'
  s.license          = { :type => 'MIT' }
  s.author           = { 'Rustify' => 'https://github.com/Davidonchik/rustify' }
  s.source           = { :path => '.' }
  s.platform         = :ios, '13.0'
  s.vendored_frameworks = 'Frameworks/RustifyFFI.xcframework'
  s.pod_target_xcconfig = {
    'DEFINES_MODULE' => 'YES',
    'OTHER_LDFLAGS' => '-ObjC -all_load'
  }
  s.user_target_xcconfig = {
    'OTHER_LDFLAGS' => '$(inherited) -ObjC -all_load'
  }
end
