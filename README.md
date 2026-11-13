# Saholat Bazar Reseller App – Flutter source (starter milestone)

This is the first Flutter source-code milestone for the Saholat Bazar Reseller Android app. It is designed to connect to the existing WordPress Mobile API 0.6.0.

## Included in this milestone

- Material 3 app theme using Saholat Bazar maroon branding.
- Login using the existing reseller account and Bearer-token API.
- Secure token storage.
- Product catalogue, search, category filtering and product details.
- Variable product variation selection.
- Local cart and quantity controls.
- Checkout form for customer details and address.
- COD checkout preview through the website's existing checkout preview endpoint.
- Order submission through `/reseller/orders` with an idempotency key.
- Optional `save_customer` flag to let the existing checkout save the customer when an order is placed.
- Read-only wallet balance screen using the existing Saholat Bazar Wallet endpoint.
- Account/logout screen.

## API base URL

Configured in `lib/services/api_service.dart`:

`https://saholatbazar.com/wp-json/saholat-mobile/v1`

Change it there only if the production API domain changes.

## Build requirements

- Flutter SDK 3.3 or later (recommended current stable Flutter)
- Android Studio / Android SDK
- Android device or emulator

## Run

```bash
flutter pub get
flutter run
```

To build an APK:

```bash
flutter build apk --release
```

## Important integration notes

1. The app uses the existing API's login contract: `account_type=reseller`, email and password.
2. The website remains the source of truth for product prices, stock, shipping, COD deduction, WooCommerce tax, order totals, profit ledger and wallet release.
3. The COD preview endpoint currently returns a pre-tax preview. The final amount and taxes are recalculated by WooCommerce during order creation. The app displays the server's returned values and does not calculate or add the COD deduction to the customer's total itself.
4. The API's order creation route supports COD, Shop Pickup and configured bank-transfer gateway IDs. This starter UI exposes COD and Shop Pickup. Bank transfer is intentionally not enabled until the exact gateway ID/options are confirmed from the live Systems settings.
5. The current Mobile API 0.6.0 has no dedicated GET/PUT/DELETE saved-customer address-book endpoints. `save_customer=true` asks the existing checkout hook to save a new customer when placing an eligible delivery order. A complete saved-customer picker/edit/delete UI requires those API endpoints first.
6. The current Mobile API 0.6.0 does not expose reseller order-history/list endpoints yet. Those will be added in a later API milestone before implementing the order-history/tracking screen.
7. Passwords are not stored. The API access token is stored using `flutter_secure_storage`.

## Before production

- Run `flutter analyze` and `flutter test` with the Flutter SDK.
- Test login, expired token, product pagination, variation stock, COD preview and order submission on a staging WordPress site.
- Verify order totals and reseller profit metadata against the existing website checkout.
- Confirm HTTPS, Android release signing, privacy policy, Play Store screenshots and package ID before publishing.

## Generate the Android platform folder (first setup)

This delivery contains the Flutter/Dart application source. The Flutter SDK is not installed in the authoring environment, so the native Gradle wrapper/platform scaffold and compiled APK have not been generated here. On a computer with Flutter installed, open a terminal in this project folder and run:

```bash
flutter create --platforms=android .
flutter pub get
flutter run
```

Then configure the final Android application ID and release signing before producing the Play Store APK/AAB.
