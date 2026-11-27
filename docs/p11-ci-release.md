# P11: regression tests, build, and release

## Branch flow

| Branch | CI | Hosting |
| --- | --- | --- |
| `v1.0_dev` | Analyze, run the regression suite and Firestore Rules emulator tests, build Android test APK and web app | Deploy verified Firestore Rules, then deploy the web build to the `v1-0-dev` preview channel |
| `V1.1` | Run the same checks and builds | Deploy verified Firestore Rules, then deploy the web build to Firebase Hosting `live` |

The deploy jobs depend on both Flutter verification and the Firestore Rules emulator tests. If analysis, a test, or a build fails, the check is red and Firebase deployment is skipped. Pull requests only run verification and do not deploy.

## Run the checks locally

```powershell
flutter pub get
flutter analyze --no-pub
flutter test --no-pub --reporter expanded
flutter build apk --debug --no-pub
flutter build web --release --no-pub
```

The expected regression suite has 200 individual test cases. Most are a matrix over supported/unsupported profile skills, availability and learning modes, plus input length boundaries. The APK is a debug-signed test build for reviewers to install; it is not a Play Store release artifact.

## Demonstrate a failing unit test

Do not commit a deliberately failing test. Temporarily add this case to `test/validators_test.dart`:

```dart
test('P11 deliberate failure example', () {
  expect(validateEmail('invalid'), isNull);
});
```

Run:

```powershell
flutter test --no-pub --plain-name "P11 deliberate failure example"
```

The test fails and the command exits with a non-zero code. In GitHub Actions, the `verify` job turns red; both deploy jobs are skipped because they require `verify` to succeed. Remove the temporary case, rerun the full suite, and only commit with a green result.

## Enable Firebase Hosting deployment

The workflow requires a repository Actions secret named `FIREBASE_SERVICE_ACCOUNT_SKILLSWAP_3C1F9`. Add the Firebase deploy service-account JSON as that secret in GitHub repository Settings → Secrets and variables → Actions. Never put the JSON key in the repository or a chat message. The service account needs Firebase Hosting deployment permissions, Firebase Auth admin permissions for preview-channel domains, and Firebase Rules admin permissions to publish the tested Firestore rules.

The preview build uses this app's configured Firebase project. Use test accounts and test records when reviewing the preview; the preview URL itself is temporary, but its Firebase backend is the configured project.

## Screenshot evidence

`review_screenshots/05-p11-tests-green.png` summarizes the actual local 200-test run. `review_screenshots/06-p11-tests-red-demo.png` summarizes the temporary expected-failure run. These are rendered evidence summaries, not screenshots from GitHub Actions. Existing `01`–`04` screenshots document the earlier layout, keyboard and feedback review.
