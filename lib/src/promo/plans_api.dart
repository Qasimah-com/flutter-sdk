import 'dart:convert';

import 'package:http/http.dart' as http;

import 'money_format.dart';

const Duration plansTimeout = Duration(seconds: 5);
const String plansPath = '/api/v1/widget/plans';

final Uri productionApi = Uri.parse('https://api.qasimha.com');
final Uri sandboxApi = Uri.parse('https://api-uat.qasimha.com');

final RegExp _publicKey = RegExp(r'^pk_(test|live)_[A-Za-z0-9]+$');
const double _maxAmount = 999999999.99;

class PromoPlan {
  const PromoPlan({
    required this.instalments,
    required this.frequency,
    required this.instalmentAmount,
    required this.firstInstalmentAmount,
    required this.lastInstalmentAmount,
    required this.feesIncludingVat,
    required this.totalPayable,
    required this.shariaCompliant,
  });

  final int instalments;
  final String frequency;
  final num instalmentAmount;
  final num firstInstalmentAmount;
  final num lastInstalmentAmount;
  final num feesIncludingVat;
  final num totalPayable;
  final bool shariaCompliant;
}

class PromoPlans {
  const PromoPlans({
    required this.merchantName,
    required this.minAmount,
    required this.maxAmount,
    required this.plans,
  });

  final String merchantName;
  final num minAmount;
  final num maxAmount;

  /// Never empty; the first entry is the headline plan.
  final List<PromoPlan> plans;
}

bool isValidPublicKey(String key) => _publicKey.hasMatch(key);

bool isValidAmount(num amount) =>
    amount.isFinite && amount > 0 && amount <= _maxAmount;

/// `pk_live_` keys talk to production, `pk_test_` keys to the sandbox.
Uri? apiBaseUrlForKey(String publicKey) {
  if (!isValidPublicKey(publicKey)) return null;
  return publicKey.startsWith('pk_live_') ? productionApi : sandboxApi;
}

/// Null unless [url] is `https`, or `http` on localhost / 127.0.0.1.
String? apiBaseUrlProblem(Uri url) {
  if (!url.hasScheme || url.host.isEmpty) return 'must be an absolute URL';
  final scheme = url.scheme.toLowerCase();
  if (scheme == 'https') return null;
  if (scheme == 'http' && const {'localhost', '127.0.0.1'}.contains(url.host)) {
    return null;
  }
  return 'must use https';
}

Uri plansUrl(Uri apiBaseUrl, num amount, String lang) {
  final base = apiBaseUrl.path.endsWith('/')
      ? apiBaseUrl.path.substring(0, apiBaseUrl.path.length - 1)
      : apiBaseUrl.path;
  return apiBaseUrl.replace(
    path: '$base$plansPath',
    queryParameters: <String, String>{
      'amount': amountParam(amount),
      'currency': 'SAR',
      'lang': lang,
    },
  );
}

/// The plans for [amount], or null on any failure: transport error, timeout,
/// non-2xx status, malformed body, wrong currency, amount out of range, no
/// plans. Never invents a number.
Future<PromoPlans?> fetchPlans(
  http.Client client, {
  required Uri apiBaseUrl,
  required String publicKey,
  required num amount,
  required String lang,
}) async {
  try {
    final response = await client
        .get(
          plansUrl(apiBaseUrl, amount, lang),
          headers: <String, String>{
            'X-Public-Key': publicKey,
            'Accept': 'application/json',
          },
        )
        .timeout(plansTimeout);
    if (response.statusCode < 200 || response.statusCode >= 300) return null;
    return parsePlans(jsonDecode(utf8.decode(response.bodyBytes)), amount);
  } catch (_) {
    return null;
  }
}

PromoPlans? parsePlans(Object? body, num amount) {
  if (body is! Map<String, dynamic>) return null;
  if (body['success'] != true) return null;
  final data = body['data'];
  if (data is! Map<String, dynamic>) return null;
  if (data['currency'] != 'SAR') return null;
  final minAmount = _money(data['minAmount']);
  final maxAmount = _money(data['maxAmount']);
  if (minAmount == null || maxAmount == null) return null;
  if (amount < minAmount || amount > maxAmount) return null;
  final rawPlans = data['plans'];
  if (rawPlans is! List) return null;
  final plans = <PromoPlan>[];
  for (final raw in rawPlans) {
    final plan = _parsePlan(raw);
    if (plan != null) plans.add(plan);
  }
  if (plans.isEmpty) return null;
  final merchantName = data['merchantName'];
  return PromoPlans(
    merchantName: merchantName is String ? merchantName : '',
    minAmount: minAmount,
    maxAmount: maxAmount,
    plans: List.unmodifiable(plans),
  );
}

PromoPlan? _parsePlan(Object? raw) {
  if (raw is! Map<String, dynamic>) return null;
  final instalments = raw['instalments'];
  if (instalments is! int || instalments < 1 || instalments > 60) return null;
  final instalmentAmount = _money(raw['instalmentAmount']);
  final totalPayable = _money(raw['totalPayable']);
  if (instalmentAmount == null || totalPayable == null) return null;
  final first = raw.containsKey('firstInstalmentAmount')
      ? _money(raw['firstInstalmentAmount'])
      : instalmentAmount;
  final last = raw.containsKey('lastInstalmentAmount')
      ? _money(raw['lastInstalmentAmount'])
      : instalmentAmount;
  final fees = raw.containsKey('feesIncludingVat')
      ? _money(raw['feesIncludingVat'])
      : 0;
  if (first == null || last == null || fees == null) return null;
  final frequency = raw['frequency'];
  return PromoPlan(
    instalments: instalments,
    frequency: frequency is String ? frequency.toLowerCase() : 'monthly',
    instalmentAmount: instalmentAmount,
    firstInstalmentAmount: first,
    lastInstalmentAmount: last,
    feesIncludingVat: fees,
    totalPayable: totalPayable,
    shariaCompliant: raw['shariaCompliant'] == true,
  );
}

num? _money(Object? value) =>
    value is num && value.isFinite && value >= 0 ? value : null;
