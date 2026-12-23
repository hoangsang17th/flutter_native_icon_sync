Pod::Spec.new do |s|
  s.name = 'flutter_native_icon_sync'
  s.version = '0.2.0'
  s.summary = 'Switch bundled alternate app icons.'
  s.homepage = 'https://finvoras.com'
  s.author = 'Finvoras'
  s.license = { :type => 'MIT', :file => '../LICENSE' }
  s.source = { :path => '.' }
  s.source_files = 'flutter_native_icon_sync/Sources/flutter_native_icon_sync/*.swift'
  s.dependency 'Flutter'
  s.platform = :ios, '13.0'
  s.swift_version = '5.0'
end
