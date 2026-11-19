Pod::Spec.new do |s|
  s.name             = 'qasimha_checkout'
  s.version          = '0.1.0'
  s.summary          = 'Qasimha checkout for Flutter apps.'
  s.description      = <<-DESC
Presents the Qasimha hosted checkout in SFSafariViewController or ASWebAuthenticationSession
and reports the outcome from the merchant return URL.
                       DESC
  s.homepage         = 'https://api.qasimha.com'
  s.license          = { :file => '../LICENSE' }
  s.author           = { 'Qasimha' => 'customercare@qasimha.com' }
  s.source           = { :path => '.' }
  s.source_files     = 'qasimha_checkout/Sources/qasimha_checkout/**/*.swift'
  s.resource_bundles = { 'qasimha_checkout_privacy' => ['qasimha_checkout/Sources/qasimha_checkout/PrivacyInfo.xcprivacy'] }
  s.dependency 'Flutter'
  s.frameworks = 'SafariServices', 'AuthenticationServices'
  s.platform = :ios, '15.0'

  s.pod_target_xcconfig = { 'DEFINES_MODULE' => 'YES', 'EXCLUDED_ARCHS[sdk=iphonesimulator*]' => 'i386' }
  s.swift_version = '5.9'
end
