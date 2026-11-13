# Build the Saholat Bazar Reseller APK with GitHub Actions

## What this workflow does
- Creates the missing Android platform folder in GitHub's cloud runner.
- Installs Flutter dependencies.
- Runs `flutter analyze` and `flutter test`.
- Builds `app-release.apk` and uploads it as a GitHub Actions artifact.

## Upload this project to GitHub
1. Sign in to GitHub and create a **private** repository named `saholat-bazar-reseller-app`.
2. Extract the project ZIP on your computer.
3. Open the new repository page and choose **Add file → Upload files**.
4. Upload the *contents* of the extracted project folder, not the ZIP file itself. Ensure `pubspec.yaml`, `lib/`, `test/`, and `.github/workflows/android-apk.yml` are at the repository root.
5. Commit the upload to the `main` branch.

## Start the cloud build
1. Open the repository's **Actions** tab.
2. Select **Build Saholat Bazar Android APK** on the left.
3. Click **Run workflow**, choose `main`, then click **Run workflow** again.
4. Open the running workflow. Wait for it to finish.
5. If successful, open the completed run and download the artifact named `saholat-bazar-reseller-apk`.
6. Extract the downloaded artifact ZIP. It contains `app-release.apk`.

A push to `main` also starts a build automatically.

## Important release-signing warning
This workflow currently creates a cloud-built APK for installation testing. It is **not yet signed with a private production upload key** for Google Play publishing. Do not publish it to Play Store. Before public launch, create a private Android upload keystore and store its values as GitHub Actions secrets; then add a release-signing step. Never commit a keystore, passwords, API secrets, or customer data to GitHub.

## Before public launch
- Run the build and resolve any analyzer/test failures.
- Test login, products, variations, cart, COD checkout, customer save, order creation, wallet and order totals on a staging website.
- Confirm the app's final unique Android application ID and privacy policy.
- Add production signing and build an Android App Bundle (`flutter build appbundle --release`) for Google Play.
