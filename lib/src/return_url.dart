import 'checkout_options.dart';
import 'checkout_result.dart';

/// Which of the three merchant URLs a return URL matched.
enum ReturnKind { success, failure, cancel }

const int maxReturnUrlLength = 1024;
const Set<String> supportedLanguages = {'ar', 'en'};

const Set<String> _webSchemes = {'http', 'https'};
const Set<String> _forbiddenSchemes = {
  'http',
  'https',
  'javascript',
  'data',
  'file',
  'blob',
  'vbscript',
};
const Set<String> _loopbackHosts = {'localhost', '127.0.0.1'};

const String _statusConfirmed = 'confirmed';
const String _statusCancelled = 'cancelled';
const Set<String> _failureStatuses = {'declined', 'expired', 'failed'};

/// Null when [url] can be opened as a checkout, otherwise the reason.
String? paymentUrlProblem(Uri url) {
  if (!url.hasScheme) return 'must be an absolute URL';
  if (url.host.isEmpty) return 'must have a host';
  final scheme = url.scheme.toLowerCase();
  if (scheme == 'https') return null;
  if (scheme == 'http') return _loopbackProblem(url);
  return 'must use https';
}

/// Null when [url] is acceptable as a merchant return URL, otherwise the
/// reason, following the same rules the API applies to `merchantUrl`.
String? merchantUrlProblem(Uri url) {
  if (!url.hasScheme) return 'must be an absolute URL';
  if (url.hasFragment) return 'must not have a fragment';
  if (url.toString().length > maxReturnUrlLength) {
    return 'must be at most $maxReturnUrlLength characters';
  }
  final scheme = url.scheme.toLowerCase();
  if (scheme == 'https') return url.host.isEmpty ? 'must have a host' : null;
  if (scheme == 'http') {
    return url.host.isEmpty ? 'must have a host' : _loopbackProblem(url);
  }
  if (_forbiddenSchemes.contains(scheme)) {
    return 'scheme "$scheme" is not allowed';
  }
  if (scheme.length < 3) return 'a custom scheme must be at least 3 characters';
  return null;
}

String? _loopbackProblem(Uri url) =>
    _loopbackHosts.contains(url.host.toLowerCase())
    ? null
    : 'http is only allowed for localhost and 127.0.0.1';

bool isCustomScheme(Uri url) => !_webSchemes.contains(url.scheme.toLowerCase());

/// Throws [ArgumentError] naming the offending field.
void validateOptions(CheckoutOptions options) {
  _require(
    'paymentUrl',
    options.paymentUrl,
    paymentUrlProblem(options.paymentUrl),
  );
  final m = options.merchantUrl;
  _require('merchantUrl.success', m.success, merchantUrlProblem(m.success));
  _require('merchantUrl.failure', m.failure, merchantUrlProblem(m.failure));
  _require('merchantUrl.cancel', m.cancel, merchantUrlProblem(m.cancel));
  if (!supportedLanguages.contains(options.language)) {
    throw ArgumentError.value(
      options.language,
      'language',
      'must be "ar" or "en"',
    );
  }
  if (options.presentation == Presentation.webAuthenticationSession) {
    final urls = [m.success, m.failure, m.cancel];
    final scheme = m.success.scheme.toLowerCase();
    if (!urls.every((u) => u.scheme.toLowerCase() == scheme)) {
      throw ArgumentError(
        'merchantUrl: webAuthenticationSession needs the same scheme on '
        'success, failure and cancel',
      );
    }
    if (!isCustomScheme(m.success) &&
        !urls.every(
          (u) => _sameHost(u, m.success) && _samePath(u, m.success),
        )) {
      throw ArgumentError(
        'merchantUrl: webAuthenticationSession with https needs the same host '
        'and path on success, failure and cancel',
      );
    }
  }
}

void _require(String name, Uri value, String? problem) {
  if (problem != null) throw ArgumentError.value(value, name, problem);
}

/// Prefix match on scheme, host and path; the query is ignored. Checked in the
/// order success, failure, cancel.
ReturnKind? matchReturnUrl(Uri uri, MerchantUrl merchantUrl) {
  if (_matches(uri, merchantUrl.success)) return ReturnKind.success;
  if (_matches(uri, merchantUrl.failure)) return ReturnKind.failure;
  if (_matches(uri, merchantUrl.cancel)) return ReturnKind.cancel;
  return null;
}

/// The typed outcome for a return URL, or null when [uri] is not one of the
/// merchant URLs.
///
/// `status` decides the type; the matched URL only breaks ties when it is
/// missing. A success is never produced without `status=confirmed` and an
/// `orderId`.
CheckoutResult? parseReturnUrl(Uri uri, MerchantUrl merchantUrl) {
  final kind = matchReturnUrl(uri, merchantUrl);
  if (kind == null) return null;
  final query = _queryOf(uri);
  final status = _nonEmpty(query['status'])?.toLowerCase();
  final orderId = _nonEmpty(query['orderId']);
  final reference = _nonEmpty(query['orderReferenceId']);
  if (status == _statusConfirmed) {
    if (orderId != null) {
      return CheckoutSuccess(orderId: orderId, orderReferenceId: reference);
    }
    return CheckoutFailure(status: 'malformed', orderReferenceId: reference);
  }
  if (status != null && _failureStatuses.contains(status)) {
    return CheckoutFailure(
      status: status,
      orderId: orderId,
      orderReferenceId: reference,
    );
  }
  if (status == _statusCancelled || kind == ReturnKind.cancel) {
    return CheckoutCancelled(orderId: orderId, orderReferenceId: reference);
  }
  return CheckoutFailure(
    status: status ?? 'unknown',
    orderId: orderId,
    orderReferenceId: reference,
  );
}

bool _matches(Uri candidate, Uri expected) =>
    candidate.scheme.toLowerCase() == expected.scheme.toLowerCase() &&
    _sameHost(candidate, expected) &&
    _pathHasPrefix(candidate.path, expected.path);

bool _sameHost(Uri a, Uri b) =>
    a.host.toLowerCase() == b.host.toLowerCase() && a.port == b.port;

bool _samePath(Uri a, Uri b) => _trimSlash(a.path) == _trimSlash(b.path);

bool _pathHasPrefix(String path, String prefix) {
  final p = _trimSlash(path);
  final expected = _trimSlash(prefix);
  if (expected.isEmpty) return true;
  return p == expected || p.startsWith('$expected/');
}

String _trimSlash(String path) =>
    path.endsWith('/') ? path.substring(0, path.length - 1) : path;

Map<String, String> _queryOf(Uri uri) {
  try {
    return uri.queryParameters;
  } on ArgumentError {
    return const {};
  } on FormatException {
    return const {};
  }
}

String? _nonEmpty(String? value) {
  if (value == null) return null;
  final trimmed = value.trim();
  return trimmed.isEmpty ? null : trimmed;
}
