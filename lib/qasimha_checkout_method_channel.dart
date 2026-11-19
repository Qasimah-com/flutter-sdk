import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';

import 'qasimha_checkout_platform_interface.dart';

/// [QasimhaCheckoutPlatform] over the `qasimha_checkout` method channel.
///
/// Dart to native: `open(map)`, `close()`. Native to Dart: `onReturn(uri)`,
/// answered with whether a pending checkout consumed the URI.
class MethodChannelQasimhaCheckout extends QasimhaCheckoutPlatform {
  @visibleForTesting
  final MethodChannel methodChannel = const MethodChannel('qasimha_checkout');

  ReturnHandler? _handler;
  bool _listening = false;

  @override
  Future<void> open(OpenRequest request) =>
      methodChannel.invokeMethod<void>('open', request.toMap());

  @override
  Future<void> close() => methodChannel.invokeMethod<void>('close');

  @override
  void setReturnHandler(ReturnHandler? handler) {
    _handler = handler;
    if (!_listening) {
      _listening = true;
      methodChannel.setMethodCallHandler(_onNativeCall);
    }
  }

  Future<Object?> _onNativeCall(MethodCall call) async {
    if (call.method != 'onReturn') {
      throw MissingPluginException('${call.method} is not implemented');
    }
    final raw = call.arguments;
    if (raw is! String) return false;
    final uri = Uri.tryParse(raw);
    if (uri == null) return false;
    return _handler?.call(uri) ?? false;
  }
}
