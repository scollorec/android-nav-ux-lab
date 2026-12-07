# Architecture

## Components

| Component | Responsibility |
|---|---|
| Private Android-nav repository | Source code, unit tests and trusted emulator APK build |
| Public android-nav-ux-lab repository | Emulator orchestration, UI tests, screenshots and reports |
| GitHub Actions | Temporary Linux runner and emulator lifecycle |
| Cross-repository artifact access | Retrieve the exact APK from a trusted Android-nav workflow run |
| Test evidence | APK SHA-256, source commit, JUnit XML, screenshots and logcat |

The lab does not clone or build the private application source. It tests the
APK produced by the private repository's trusted workflow.

## APK contract

Android-nav builds one signed DEV APK containing both `arm64-v8a` and `x86_64` native libraries. This keeps the Galaxy S23 installation and the hosted x86_64 emulator on the same source revision and application package. The artifact is named `android-nav-production-dev-universal-release-apk`, contains `Android-Nav-Production-dev.apk`, and is retained for seven days. The package is `com.scollorec.androidnav.dev`.

The lab rejects any source run that is not completed successfully, is not from an explicitly trusted feature branch, does not match the supplied source SHA, or lacks exactly one unexpired artifact with the expected name and digest. Before installation it verifies the APK filename, package, both required ABIs and APK SHA-256.

## Security boundary

- The lab repository is public; all committed workflow and test code is public.
- The private-repository read token must be stored only as an Actions secret.
- Use a fine-grained token restricted to the Android-nav repository with
  Actions read access only, where GitHub supports the required artifact API.
- The read token is used only in trusted `repository_dispatch` or explicit manual runs on `main`. The dispatch event is emitted only by the private source build after successful APK upload.
- Never print the token or include it in artifacts.
- Never upload signing keys, private app configuration or real user data.
- Do not use `pull_request_target` or expose secrets to forked pull requests.
- Test locations and route fixtures must be synthetic and clearly labelled.

## Workflow shape

1. After a successful push build uploads the signed universal DEV APK, Android-nav sends a `repository_dispatch` event containing the source workflow run ID, source SHA and branch.
2. The lab validates the run succeeded, is from an allowed trusted branch, and has the exact source commit.
3. Download artifact `android-nav-production-dev-universal-release-apk` from that run.
4. Verify the GitHub artifact ZIP digest, APK SHA-256, package name and both native ABIs before installation.
5. Explicit `workflow_dispatch` remains available for controlled reruns; it uses the same validation path.
6. Start a pinned Android x86_64 emulator image on a GitHub-hosted Linux runner.
7. Install the APK, wait for boot completion and launch the application.
8. Run smoke/UI tests and collect screenshots plus logcat on both success and failure.
9. Upload test evidence with short retention.
10. Let the runner terminate the emulator at job completion.

The workflow must fail if the artifact is missing, stale, has the wrong package
or ABI, or does not match the requested source commit.

## Test framework direction

Use AndroidX Test / UI Automator for black-box app interaction. Add Compose
testing APIs only if the application exposes suitable test tags and the
additional test dependencies are justified. Keep tests independent of private
backend credentials; use deterministic fixtures or explicitly configured
non-production test services.
