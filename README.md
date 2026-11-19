# qasimha_checkout

New to Qasimha? Start with [Getting started](../../docs/getting-started.md).

Qasimha checkout for Flutter apps. Your server creates the checkout session with a server SDK
and receives a `paymentUrl`; your app hands that URL to this plugin, which presents the hosted
checkout in the system browser sheet and reports how it ended.
The plugin holds no secret and makes no API call with a secret key.

| Platform | Minimum | Presentation |
|---|---|---|
| Android | API 24 | Custom Tabs (`androidx.browser`) |
| iOS | 15.0 | `SFSafariViewController`, or `ASWebAuthenticationSession` on request |

Flutter 3.38 or newer (the iOS side registers for scene lifecycle callbacks).

## Minimum setup

Each item is **Required**; nothing else is needed to take a payment. The levels (**Required**,
**Conditional**, **Recommended**, **Optional**, **Do not send**) and the server side are in
[Integration requirements](../../docs/integration-requirements.md).

1. **Your server** creates the session with its secret key and `merchantUrl.success` and
   `.failure` (and `.cancel` if you want a separate one), returns `orderId`, `paymentUrl` and
   those URLs to the app, and later confirms the order with `orders.get`. The app never holds
   the secret key.
2. Add the package ([Install](#install)).
3. Android: add the `qasimhaReturnScheme` manifest placeholder ([Android](#android)). Both
   platforms: make the return URLs open your app with App Links / Universal Links **or** a
   custom scheme ([Android](#android), [iOS](#ios)).
4. Call `QasimhaCheckout.start` with `paymentUrl` and the return URLs ([Usage](#usage)).
5. On every result, ask your server to read the order before you show "paid".

Optional, and safe to skip on a first integration: `MerchantUrl.cancel`, `presentation`,
`language`, `QasimhaCheckout.handleReturn`, `QasimhaPromo` (and its publishable key),
`RiyalAmount`, flavours per environment.

## Install

Version 0.1.0 is not yet published to pub.dev. Add it from the integrations repository that
Qasimha shared with you; the plugin is in `mobile/flutter`. See
[Installation](../../docs/installation.md) for every package.

From a local copy of the repository, with a `path` dependency in your app's `pubspec.yaml` (the
path is relative to your app, or absolute):

```yaml
dependencies:
  qasimha_checkout:
    path: ../integrations-repository/mobile/flutter
```

Or straight from git, so CI needs no local copy:

```yaml
dependencies:
  qasimha_checkout:
    git:
      url: <URL of your copy of this repository>
      path: mobile/flutter
      ref: main
```

Replace the URL with the git address of the repository Qasimha shared with you; your machine and
CI need read access to it. `ref` is a branch, tag or commit; pin a commit for repeatable builds.

Then run `flutter pub get`.

Once the package is published to pub.dev:

```
flutter pub add qasimha_checkout
```

## How it fits together

1. Your **server** creates the session (`POST /pay/session/create` through a Qasimha server SDK,
   with the merchant's secret key), passing `merchantUrl` — the success, failure and cancel URLs
   — and gets back `paymentUrl`.
2. Your **app** calls `QasimhaCheckout.start` with that `paymentUrl` and the same three URLs.
3. When the hosted checkout navigates to one of them, the plugin closes the sheet and returns a
   typed result parsed from the URL's `orderId`, `orderReferenceId` and `status`.
4. Your app asks **your server** to confirm the order (`GET /merchant/orders/{orderId}`) before it
   shows "paid". The return URL is a navigation, not a proof.

## Configuration

[Configuration](../../docs/configuration.md) covers keys and environments for every package;
[Return URLs](../../docs/return-url-contract.md) gives the full return-URL rules.

### Keys and environments

- **No secret key in the app (Required).** Your server holds the secret key (`sk_test_…` or `sk_live_…`),
  creates the checkout session and returns the `paymentUrl` and the `merchantUrl` it used. The
  app passes both to `QasimhaCheckout.start` unchanged. `start` has no environment setting: the
  `paymentUrl` already points at the environment your server used.
- **Publishable key (Conditional: only if you use the promo widget).** `QasimhaPromo` needs a publishable key: `pk_test_…`
  for sandbox, `pk_live_…` for production. The environment follows the key prefix:

  | Environment | Key | API host |
  |---|---|---|
  | Sandbox | `pk_test_…` | `https://api-uat.qasimha.com` |
  | Production | `pk_live_…` | `https://api.qasimha.com` |

  Keep the key out of source code. Have your backend return it, so the app always matches the
  backend's environment, or pass it per build with `--dart-define`:

  ```sh
  flutter run --flavor sandbox --dart-define=QASIMHA_PUBLISHABLE_KEY=pk_test_XXXXXXXX
  flutter build appbundle --flavor production --dart-define=QASIMHA_PUBLISHABLE_KEY=pk_live_XXXXXXXX
  ```

  ```dart
  const publishableKey = String.fromEnvironment('QASIMHA_PUBLISHABLE_KEY');

  QasimhaPromo(amount: 1200, publicKey: publishableKey)
  ```

  `--dart-define-from-file=config/sandbox.json` does the same from a file. Use the sandbox key
  with a sandbox backend and the live key with a production backend.

### Sandbox and production builds

(Recommended) Build sandbox and production as separate flavours (Android product flavours, iOS schemes with
their own build configurations). Each flavour can have its own publishable key and its own return
scheme or link host, set as shown under [Android](#android) and [iOS](#ios). Your server must
create each session with the return URLs of the build that asked for it. Whatever comes back,
confirm the order on your server with `orders.get` before showing "paid".

## Usage

The smallest call that works passes only `paymentUrl` and `MerchantUrl(success:, failure:)`. The
example below also passes the optional `cancel`, `presentation` and `language`:

```dart
import 'package:qasimha_checkout/qasimha_checkout.dart';

final result = await QasimhaCheckout.start(
  CheckoutOptions(
    paymentUrl: Uri.parse(session.paymentUrl),
    merchantUrl: MerchantUrl(
      success: Uri.parse('https://shop.example/qasimha/return?order=1001'),
      failure: Uri.parse('https://shop.example/qasimha/return?order=1001'),
      cancel: Uri.parse('https://shop.example/cart'),
    ),
    presentation: Presentation.systemBrowser,
    language: 'ar',
  ),
);

switch (result) {
  case CheckoutSuccess(:final orderId):
    final order = await myServer.confirmQasimhaOrder(orderId);
    if (order.isPaid) showThankYou();
  case CheckoutFailure(:final status):
    showNotCompleted(status);
  case CheckoutCancelled():
    backToCart();
}
```

### `CheckoutOptions`

| Field | Required | Rules |
|---|---|---|
| `paymentUrl` | **Required** | Absolute `https` URL from the API. `http` only for `localhost` / `127.0.0.1`. |
| `merchantUrl.success`, `.failure` | **Required** | The URLs the session was created with. Each: absolute, at most 1024 characters, no fragment; `https`, `http` on localhost, or a custom app scheme of at least 3 characters (never `javascript`, `data`, `file`, `blob`, `vbscript`). |
| `merchantUrl.cancel` | **Conditional**: required when your server sent a cancel URL different from `failure`; otherwise leave it out (default: `failure`) | Same rules. |
| `presentation` | **Optional** (default `systemBrowser`) | `systemBrowser` or `webAuthenticationSession` (see iOS below; the same as `systemBrowser` on Android). |
| `language` | **Optional** (default `ar`) | `ar` or `en`. Appended to `paymentUrl` as `lang` unless it already has one. |

`start` throws `ArgumentError` for options that break these rules, `StateError` while another
checkout is in progress, and `CheckoutException` (`no_activity`, `no_browser`,
`no_view_controller`, `unsupported_presentation`, `unsupported_platform`) when the platform
cannot present the checkout.

### Results

| Result | When | Fields |
|---|---|---|
| `CheckoutSuccess` | `status=confirmed` and an `orderId` | `orderId`, `orderReferenceId?` |
| `CheckoutFailure` | `status` is `declined`, `expired` or `failed`; `unknown` when the return URL carried no recognised status; `malformed` when it said `confirmed` without an order id | `status`, `orderId?`, `orderReferenceId?` |
| `CheckoutCancelled` | `status=cancelled`, the cancel URL, or the shopper dismissed the sheet | `orderId?`, `orderReferenceId?` (the order stays awaiting checkout; cancel it through the API if you wish) |

A success is never produced without `status=confirmed` and an order id. Matching is a prefix
match on scheme, host and path (the query is ignored, so the merchant's own parameters are
preserved); `status` decides the type and the matched URL only breaks ties.

**Confirm on your server (Required).** Treat `CheckoutSuccess` as "the shopper came back on the success
URL". Only `GET /merchant/orders/{orderId}` with your secret key, from your server, tells you the
order is approved and captured.

## Return URLs

Use your own HTTPS pages (Android App Links, iOS Universal Links back into your app) when you can:
they are verified against your domain. A custom scheme (`myshop://qasimha/return`) is supported
and simpler to set up, but any app can claim a scheme. Both work with the same `merchantUrl`.

In the standard setups the plugin receives the return link on its own: on Android through the
`onNewIntent` of a `FlutterActivity` / `FlutterFragmentActivity` or through its own
`QasimhaReturnActivity`; on iOS through the app-delegate and scene-delegate callbacks of
`FlutterAppDelegate` / `FlutterSceneDelegate`. `QasimhaCheckout.handleReturn(uri)` exists for apps
that intercept links themselves; it returns `true` when the URI completed the pending checkout and
`false` when it is not a Qasimha return, so your own router can take it.

| Platform | Entry | Required |
|---|---|---|
| Android | `manifestPlaceholders["qasimhaReturnScheme"]` | **Required** in every Android build, with both kinds of return URL |
| Android | Verified `https` intent filter, `singleTask` on that activity, `assetlinks.json` on the return host | **Conditional**: required when your return URLs are `https` |
| Android | `QasimhaCheckoutPlugin.handleReturn(uri)` from `onNewIntent` | **Conditional**: required when the activity that receives the link is not a Flutter activity |
| iOS | `CFBundleURLTypes` with your scheme | **Conditional**: required when your return URLs use a custom scheme |
| iOS | Associated Domains and `apple-app-site-association` | **Conditional**: required when your return URLs are `https` |
| iOS | `QasimhaCheckoutPlugin.handleReturn(url)` from your delegates | **Conditional**: required when your delegates do not derive from Flutter's |
| Both | `QasimhaCheckout.handleReturn(uri)` from Dart | **Conditional**: required when your app intercepts links itself |
| Both | App Links / Universal Links rather than a custom scheme | **Recommended** for production |

## Android

1. (Required) Declare the return scheme placeholder in `android/app/build.gradle.kts`, even if
   you only use App Links (any unused value is fine then):

   ```kotlin
   android {
       defaultConfig {
           manifestPlaceholders["qasimhaReturnScheme"] = "myshop"
       }
   }
   ```

   The plugin's `QasimhaReturnActivity` receives `myshop://…` links, hands them to the pending
   checkout and brings your activity back on top, which closes the Custom Tab.

   With sandbox and production flavours, set it per flavour:

   ```kotlin
   android {
       flavorDimensions += "environment"
       productFlavors {
           create("sandbox") {
               dimension = "environment"
               applicationIdSuffix = ".sandbox"
               manifestPlaceholders["qasimhaReturnScheme"] = "myshop-sandbox"
           }
           create("production") {
               dimension = "environment"
               manifestPlaceholders["qasimhaReturnScheme"] = "myshop"
           }
       }
   }
   ```

2. (Conditional: only for `https` return URLs) App Links: add the intent filter to your activity, host
   `/.well-known/assetlinks.json` on the return host, and set `android:launchMode="singleTask"`
   on the activity so the link reaches the running instance and clears the Custom Tab instead of
   starting a second instance:

   ```xml
   <activity android:name=".MainActivity" android:launchMode="singleTask" …>
       <intent-filter android:autoVerify="true">
           <action android:name="android.intent.action.VIEW" />
           <category android:name="android.intent.category.DEFAULT" />
           <category android:name="android.intent.category.BROWSABLE" />
           <data android:scheme="https" android:host="shop.example" android:pathPrefix="/qasimha/return" />
       </intent-filter>
   </activity>
   ```

3. (Conditional) If the activity that receives the link is not a Flutter activity, forward it from Kotlin:

   ```kotlin
   override fun onNewIntent(intent: Intent) {
       super.onNewIntent(intent)
       intent.data?.let { QasimhaCheckoutPlugin.handleReturn(it) }
   }
   ```

The checkout opens in the device's default Custom Tabs provider with sharing, bookmarks and
downloads off. Without a Custom Tabs provider the default browser is used; without any browser
`start` throws `CheckoutException('no_browser')`. Consumer R8 rules are shipped; the plugin uses no
reflection.

## iOS

1. (Conditional: only for custom-scheme return URLs) Register the scheme in `ios/Runner/Info.plist`. For a different scheme per build
   configuration, define it as a build setting (for example `QASIMHA_RETURN_SCHEME` in each
   configuration's `.xcconfig`) and write `$(QASIMHA_RETURN_SCHEME)` in place of `myshop`.

   ```xml
   <key>CFBundleURLTypes</key>
   <array>
     <dict>
       <key>CFBundleURLName</key><string>com.example.shop</string>
       <key>CFBundleURLSchemes</key><array><string>myshop</string></array>
     </dict>
   </array>
   ```

2. (Conditional: only for `https` return URLs) Universal Links: add the Associated Domains capability (`applinks:shop.example`) and serve
   `/.well-known/apple-app-site-association` on the return host.

3. (Conditional: only with your own delegates) The plugin registers itself for `application(_:open:options:)`,
   `application(_:continue:restorationHandler:)`, `scene(_:openURLContexts:)` and
   `scene(_:continue:)`. With `FlutterAppDelegate` and `FlutterSceneDelegate` nothing else is
   needed. If your delegates do not derive from Flutter's, call
   `QasimhaCheckoutPlugin.handleReturn(url)` from them.

`Presentation.systemBrowser` presents a full-screen `SFSafariViewController` with a Cancel button.
`Presentation.webAuthenticationSession` uses `ASWebAuthenticationSession`, which shows the system
consent sheet and dismisses itself on the callback: it needs custom-scheme return URLs on iOS below
17.4 (`https` callbacks are supported from 17.4), and the three URLs must share a scheme, and for
`https` a host and path. The plugin ships a privacy manifest declaring no tracking and no
collected data.

## Promo widget

```dart
QasimhaPromo(amount: 1200, publicKey: publishableKey, lang: 'ar')
```

The widget is **Optional**. When you use it:

| Parameter | Required |
|---|---|
| `amount`, `publicKey` | **Required** |
| `lang` | **Optional** (default `'ar'`) |
| `style`, `accentColor`, `client` | **Optional** |
| `apiBaseUrl` | **Do not send** in sandbox or production: the host follows the key. Only for a local test server |

Renders "قسّمها على 4 دفعات شهرية بقيمة [symbol] 300" (or "Split into 4 monthly payments of
[symbol] 300") from `GET {api}/api/v1/widget/plans?amount=1200.00&currency=SAR&lang=ar` with the
header `X-Public-Key`, 5-second timeout. `pk_live_` keys talk to `https://api.qasimha.com`,
`pk_test_` keys to `https://api-uat.qasimha.com`; `apiBaseUrl` overrides the host
(`https`, or `http` on localhost). The headline plan is the first entry of `plans`; the backend
decides the order.

It **fails closed**: a zero-size box, never a computed or fallback number, when the key is not a
publishable key, the amount is not positive, the request fails or times out, the status is not
2xx, `success` is not `true`, `currency` is not `SAR`, `plans` is missing or empty, or the amount is
outside `[minAmount, maxAmount]`.

Money is always the Saudi riyal **symbol**, drawn from its outline, on the **left** of the
number, in Arabic and English alike; the row is laid out left-to-right on its own. The word
ريال, the codes SAR/SR and U+FDFC never appear as text. `RiyalAmount` and `RiyalAmount.span` (for
`Text.rich`) and `RiyalSymbol` are exported for your own screens that show Qasimha amounts.

The widget sends only the amount and the publishable key. No cookies, no storage, no other
request.

## No embedded WebView

This plugin has no in-app WebView mode: the hosted checkout redirects to third-party pages (the
payment gateway, the Nafath app switch), which the system browser handles with the platform's TLS,
autofill and cookie isolation. The Qasimha Android and iOS SDKs offer a hardened WebView mode for
apps that need it in-app.

## Security

- **PCI DSS:** the plugin never sees card data; the hosted checkout and the payment gateway do.
  A merchant integrating it stays in SAQ-A scope.
- **No secret on the device.** The checkout session is created on your server. The only credential
  the plugin ever holds is the publishable `pk_` key you pass to the promo widget.
- **TLS** validation is the platform's. There is no option to disable it and no certificate
  pinning, so certificate rotation never breaks an installed app.
- **No analytics, no device fingerprinting, no storage.** Nothing is persisted; nothing is logged
  beyond what the platform logs for a browser launch.
- **Application shielding.** Root and jailbreak detection, anti-tamper and runtime protection are
  recommended for merchant apps that handle payments; they are the app's responsibility, not
  something the plugin performs. The plugin shrinks and obfuscates with your release build (R8
  consumer rules on Android, stripped symbols on iOS).
- **Return URL is not proof.** Confirm every order server-side (above).

Report a vulnerability privately to customercare@qasimha.com; do not open a public issue.

## Example

`example/` is a form: paste a `paymentUrl` your server obtained, tap **Pay with Qasimha**, read the
typed result. It embeds no key; the promo badge takes a `pk_test_` key from a text field. Its
return scheme is `qasimha-example`.

## Development

```
flutter pub get
flutter analyze
flutter test
cd example && flutter build apk --debug
```

## Support

Qasimha Integration Support — customercare@qasimha.com.
