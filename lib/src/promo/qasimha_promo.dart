import 'package:flutter/widgets.dart';
import 'package:http/http.dart' as http;

import 'plans_api.dart';
import 'promo_copy.dart';
import 'riyal_amount.dart';

/// "Split into 4 monthly payments of [symbol] 300" for product, cart and
/// checkout screens, fed by `GET /api/v1/widget/plans` with the merchant's
/// publishable key.
///
/// Renders nothing (a zero-size box) when the key or amount is invalid, the
/// request fails, or the API returns no plan for the amount; it never shows a
/// computed or fallback number.
class QasimhaPromo extends StatefulWidget {
  const QasimhaPromo({
    super.key,
    required this.amount,
    required this.publicKey,
    this.lang = 'ar',
    this.apiBaseUrl,
    this.client,
    this.style,
    this.accentColor,
  });

  /// The basket or product amount in riyals.
  final double amount;

  /// `pk_test_…` or `pk_live_…`. Never a secret key.
  final String publicKey;

  /// `ar` (default) or `en`; anything else falls back to `ar`.
  final String lang;

  /// Overrides the host chosen from the key prefix. `https` only, `http` for
  /// localhost during development.
  final Uri? apiBaseUrl;

  /// An HTTP client to use instead of a private one; handy for tests.
  final http.Client? client;

  final TextStyle? style;
  final Color? accentColor;

  static const Color defaultAccent = Color(0xFF0F6E56);

  @override
  State<QasimhaPromo> createState() => _QasimhaPromoState();
}

class _QasimhaPromoState extends State<QasimhaPromo> {
  http.Client? _ownClient;
  PromoPlans? _plans;
  int _requestId = 0;

  http.Client get _client => widget.client ?? (_ownClient ??= http.Client());

  String get _lang => widget.lang == 'en' ? 'en' : 'ar';

  @override
  void initState() {
    super.initState();
    _load();
  }

  @override
  void didUpdateWidget(QasimhaPromo oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (widget.client != null) {
      _ownClient?.close();
      _ownClient = null;
    }
    if (oldWidget.amount != widget.amount ||
        oldWidget.publicKey != widget.publicKey ||
        oldWidget.lang != widget.lang ||
        oldWidget.apiBaseUrl != widget.apiBaseUrl) {
      _load();
    }
  }

  @override
  void dispose() {
    _requestId++;
    _ownClient?.close();
    super.dispose();
  }

  Future<void> _load() async {
    final id = ++_requestId;
    final base = _resolveBaseUrl();
    if (base == null || !isValidAmount(widget.amount)) {
      _publish(id, null);
      return;
    }
    final plans = await fetchPlans(
      _client,
      apiBaseUrl: base,
      publicKey: widget.publicKey,
      amount: widget.amount,
      lang: _lang,
    );
    _publish(id, plans);
  }

  Uri? _resolveBaseUrl() {
    if (!isValidPublicKey(widget.publicKey)) return null;
    final override = widget.apiBaseUrl;
    if (override == null) return apiBaseUrlForKey(widget.publicKey);
    return apiBaseUrlProblem(override) == null ? override : null;
  }

  void _publish(int id, PromoPlans? plans) {
    if (!mounted || id != _requestId) return;
    setState(() => _plans = plans);
  }

  @override
  Widget build(BuildContext context) {
    final plans = _plans;
    if (plans == null || plans.plans.isEmpty) return const SizedBox.shrink();
    final plan = plans.plans.first;
    final copy = PromoCopy.of(_lang);
    final accent = widget.accentColor ?? QasimhaPromo.defaultAccent;
    final base = DefaultTextStyle.of(context).style.merge(widget.style);
    final textStyle = base.copyWith(fontSize: base.fontSize ?? 14);
    final fontSize = textStyle.fontSize!;
    final muted = textStyle.copyWith(
      fontSize: fontSize * 0.85,
      color: (textStyle.color ?? const Color(0xFF000000)).withValues(
        alpha: 0.7,
      ),
    );
    final summary = copy.summary.replaceAll(
      '{plan}',
      planPhrase(_lang, plan.instalments, plan.frequency),
    );
    final parts = summary.split('{money}');

    return Directionality(
      textDirection: _lang == 'ar' ? TextDirection.rtl : TextDirection.ltr,
      child: Container(
        padding: EdgeInsets.all(fontSize * 0.85),
        decoration: BoxDecoration(
          border: Border.all(color: accent.withValues(alpha: 0.35)),
          borderRadius: BorderRadius.circular(10),
        ),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Container(
              padding: EdgeInsets.symmetric(
                horizontal: fontSize * 0.6,
                vertical: fontSize * 0.2,
              ),
              decoration: BoxDecoration(
                color: accent,
                borderRadius: BorderRadius.circular(999),
              ),
              child: Text(
                copy.wordmark,
                style: textStyle.copyWith(
                  color: const Color(0xFFFFFFFF),
                  fontWeight: FontWeight.w700,
                  fontSize: fontSize * 0.85,
                ),
              ),
            ),
            SizedBox(height: fontSize * 0.5),
            Text.rich(
              TextSpan(
                style: textStyle,
                children: [
                  TextSpan(text: parts.first),
                  RiyalAmount.span(
                    amount: plan.instalmentAmount,
                    style: textStyle.copyWith(fontWeight: FontWeight.w700),
                  ),
                  if (parts.length > 1) TextSpan(text: parts[1]),
                ],
              ),
            ),
            if (plan.shariaCompliant) ...[
              SizedBox(height: fontSize * 0.3),
              Text(copy.trustLine, style: muted),
            ],
          ],
        ),
      ),
    );
  }
}
