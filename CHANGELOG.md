# Changelog

## 0.1.0

- `QasimhaCheckout.start` presents the hosted checkout in Android Custom Tabs or iOS
  `SFSafariViewController` (`ASWebAuthenticationSession` on request) and returns
  `CheckoutSuccess`, `CheckoutFailure` or `CheckoutCancelled` from the merchant return URL.
- `QasimhaCheckout.handleReturn` for apps that receive the return link themselves.
- `QasimhaPromo` instalment badge fed by `GET /api/v1/widget/plans`, riyal symbol on the left,
  renders nothing on any failure.
- `RiyalAmount` and `RiyalSymbol` for merchant screens that show Qasimha amounts.
