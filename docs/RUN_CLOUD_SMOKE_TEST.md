# Running the cloud emulator smoke test

## One-time secret setup

### Lab → Android-nav read access

1. Create a fine-grained token restricted to **only** `scollorec/Android-nav`.
2. Grant **Actions: Read-only**.
3. In this public lab repository, add an Actions secret named `ANDROID_NAV_READ_TOKEN`.

### Android-nav → Lab dispatch access

1. Create a separate fine-grained token restricted to **only** `scollorec/android-nav-ux-lab`.
2. Grant **Contents: Read and write** (required by GitHub's repository-dispatch API).
3. In the private Android-nav repository, add an Actions secret named `ANDROID_NAV_LAB_DISPATCH_TOKEN`.

Do not reuse the read-only token for dispatch, commit either token, put tokens in workflow inputs, or send them in chat. The source workflow uses the dispatch token only after a successful push build and artifact upload. It does not expose the token to pull-request jobs. The lab workflow has only `contents: read` permissions and never executes source-repository code.

## Automatic operation

Every successful Android-nav push build on an allowed feature branch uploads the signed universal DEV APK and then dispatches this workflow with its exact run ID and source SHA. The lab validates the run and artifact before installation. If the source dispatch secret is missing or the dispatch API rejects the event, the Android-nav workflow fails visibly at its final hand-off step; it does not silently report complete delivery.

## Manual rerun

In GitHub, open **Actions → Android-nav cloud emulator smoke test → Run workflow** on `main`. Supply the successful Android-nav run ID and its exact source SHA. The same trusted-run, artifact and APK validation applies.

## What is checked

- Private workflow run status, branch, event and exact source SHA.
- Exactly one unexpired universal DEV artifact with the expected name.
- Artifact ZIP digest against GitHub's artifact metadata.
- Extracted APK filename, package `com.scollorec.androidnav.dev`, and both `arm64-v8a` and `x86_64` native ABIs.
- APK SHA-256 recorded in evidence.
- Android API 35 Google APIs x86_64 Pixel 2 AVD created on the hosted runner. The workflow enables KVM permissions and verifies `emulator -accel-check`; it uses KVM when available and only falls back to TCG when the check fails. Before input/settings commands, the launcher checks boot completion, InputManager registration and a responsive Settings provider.
- APK installation, launcher execution, MapLibre MapView accessibility presence, map viewport visual heuristic and crash/ANR checks.
- Foreground location permission grant and a synthetic GPS fix before app launch, followed by marker-centering, second-fix follow, map-pan and accessible recenter assertions. The red-marker pixel detector is a visual heuristic; command-level GPS injection is not treated as app-level proof.
- Emulator output, readiness probes and test JUnit reports retained in the evidence bundle.
- Screenshot, UI hierarchy, activity dump, bounded logcat and JUnit smoke report.

The workflow first applies GitHub's documented KVM udev permission rule and checks whether KVM is usable. Hardware acceleration is preferred; TCG remains an explicit fallback and can be extremely slow on hosted runners. The selected mode and check output are retained in evidence.

The emulator is started by the checked-in launcher rather than delegating boot completion to a third-party Action. This is intentional: `sys.boot_completed=1` can be observable before InputManager and Settings are registered. The launcher waits for both before issuing unlock or settings commands. Do not reintroduce the third-party runner unless its post-boot service-readiness behaviour has been verified in the exact version selected.

The UI hierarchy assertion checks the MapLibre MapView accessibility node. The app's diagnostic `MAP READY` TextView is hidden in the normal landing UI, so it is not a valid UI-automator readiness signal. The separate screenshot and viewport check are evidence of rendered map detail, but remain a heuristic and do **not** prove semantic map-tile or route correctness.

## Evidence retention

The lab uploads the evidence bundle for five days, including on failure when the runner has produced files. The temporary hosted emulator is discarded with the job.

## Security notes

- Do not add automatic PR triggers to this workflow.
- Do not run code from forks in a job that receives `ANDROID_NAV_READ_TOKEN`.
- Do not store production credentials, signing keys, real location history or personal destinations in this repository or its artifacts.
- Use synthetic GPS coordinates and non-production test data for future navigation tests.
