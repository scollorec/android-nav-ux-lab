# UX test plan

The detailed journey contract is in [USER_SCENARIOS.md](USER_SCENARIOS.md). This file tracks delivery stages and the evidence required to advance them.

## Stage 0 — emulator and artifact plumbing

- [x] Obtain a dedicated x86_64 test APK from a trusted Android-nav CI run.
- [x] Verify the artifact's source commit and SHA-256.
- [x] Enable KVM permissions where `/dev/kvm` is available and verify `emulator -accel-check`; use TCG only as an explicit fallback.
- [x] Boot the selected x86_64 emulator image on a GitHub-hosted Linux runner with the verified acceleration mode.
- [x] Wait for `sys.boot_completed`, InputManager registration and a responsive Settings provider before input or settings operations.
- [x] Install the APK and verify the expected package is present.
- [x] Launch the main activity and capture a baseline screenshot.
- [x] Capture logcat and upload evidence even when a test fails.

**Evidence:** UX Lab [run #12](https://github.com/scollorec/android-nav-ux-lab/actions/runs/45369689487), source Android-nav [run #173](https://github.com/scollorec/Android-nav/actions/runs/44998552450). Run #12 completed successfully using KVM. Seven JUnit smoke assertions and the Android framework readiness test passed. This stage proves the harness and APK plumbing, not the full user journeys.

## Stage 1 — launch, lifecycle and permissions

- [ ] Cold launch reaches an interactive Explore/map screen (not merely a foreground activity).
- [ ] App remains stable after background / foreground.
- [ ] Force-stop and relaunch follow the intended state-restoration policy.
- [ ] Rotation or supported window-size changes do not crash or obscure controls.
- [ ] Permission-denied, permission-granted and permission-revoked states are handled.

See APP-01 to APP-04 and PERM-01 to PERM-03 in the scenario catalogue.

## Stage 2 — map and location

- [x] MapLibre MapView appears in the UI hierarchy and the captured viewport contains visible map detail; the viewport check is a visual heuristic only.
- [ ] Initial app callback, camera and user-location marker follow an injected synthetic coordinate that differs materially from the demo camera. (**FAIL in hosted run #13:** no marker or camera movement observed.) The lab now asserts callback receipt separately through a non-sensitive accessibility state; it does not log coordinates.
- [ ] A second synthetic GPS fix moves the location marker correctly. (**FAIL in hosted run #13:** no marker or material viewport change observed.)
- [ ] Manual map movement disables follow; the recenter control restores the camera to the injected fix. (**FAIL in hosted run #13:** map pan worked, but recenter tap did not restore the viewport.)
- [ ] Disabled, unavailable, stale and low-accuracy location states are communicated correctly.
- [ ] Location updates recover after interruption without duplicate listeners or a crash.

The existing run #12 evidence covers only MapLibre surface presence and a viewport-detail heuristic. Run #13 exercised the new GPS scenarios but failed the app-visible marker/follow/recenter assertions. See the [run #13 artifact](https://github.com/scollorec/android-nav-ux-lab/actions/runs/45386108369/artifacts/14917260922) and [scenario-level results](USER_SCENARIOS.md) for evidence. Provider-level GPS state must not be mistaken for proof of app callback delivery or rendering.

See MAP-01 and LOC-01 to LOC-06 in the scenario catalogue.

## Stage 3 — destination search and route preview

- [ ] Search accepts address, postcode and place queries.
- [ ] Results render, stale responses do not replace newer queries and a selected result opens the correct preview.
- [ ] Recent destinations, favourites and Home/Work shortcuts persist as intended.
- [ ] Map taps create the expected destination preview.
- [ ] Route preview and alternative selection use the intended route geometry and summaries.
- [ ] No-results, offline, timeout and service-error states are explicit and do not fabricate data.

Separate deterministic UI tests from public Photon/Valhalla integration checks.

See SRCH-01 to SRCH-07 and ROUTE-01 to ROUTE-05 in the scenario catalogue.

## Stage 4 — active navigation

- [ ] Navigation starts from a valid route preview.
- [ ] Guidance panel, next manoeuvre and trip summary render.
- [ ] Synthetic location updates advance route progress and guidance.
- [ ] Off-route detection and bounded rerouting are exercised.
- [ ] Reroute failures preserve the current guidance and show a recovery state.
- [ ] Arrival and explicit end-navigation states are handled.
- [ ] Background/foreground behaviour follows the documented session lifecycle.

See NAV-01 to NAV-07 in the scenario catalogue.

## Stage 5 — wider product scenarios

- [ ] Charging discovery, tariff provenance/freshness and route charging suggestions.
- [ ] Saved trips and trip restoration.

These tests remain out of scope until the corresponding application capability exists in the APK under test.

## Stage 6 — Android Auto

- [ ] Desktop Head Unit connect, disconnect and reconnect.
- [ ] Supported navigation template and map-surface lifecycle.
- [ ] Driver-safe browse and charging-stop flows.
- [ ] Shared phone/car navigation-session behaviour.
- [ ] Physical head-unit acceptance.

A hosted phone emulator cannot satisfy these Android Auto acceptance criteria.

## Evidence for every run

- Android-nav source commit SHA and upstream workflow run ID.
- Upstream artifact name, artifact digest and APK SHA-256.
- APK package name, version and ABI.
- Emulator API level, system image, device profile and acceleration mode.
- Scenario-level JUnit XML and a concise machine-readable summary.
- Screenshots for key screens and failures.
- UI hierarchy and relevant bounded logcat.
- Explicit classification of app failures versus external dependency failures.

## Constraints

- Use synthetic GPS coordinates and test destinations only.
- Do not store real location history, personal destinations, tokens or production credentials in this repository or evidence.
- Tests must distinguish app defects from unavailable public prototype services.
- Network-dependent tests must report dependency failures separately from deterministic UI assertions.
- A command that injects emulator GPS is not proof that the app consumed the fix or placed the marker correctly; assert app-visible behaviour independently.


## S23 Stitch drawer and camera-follow regression — 2026-12-10

### Production drawer capture

Android-nav production build [run 48613402372](https://github.com/scollorec/Android-nav/actions/runs/48613402372) completed successfully for source SHA `a3b3ee310d7face5ab0a7d6374f3e63ae9cdb1c1`. Its signed DEV APK was validated and dispatched:

- Artifact [16437466697](https://github.com/scollorec/Android-nav/actions/runs/48613402372/artifacts/16437466697), ZIP digest `sha256:848686c6489e7bae32e4cbac3f62700a5ac45eb4059764f9217763496822c114`.
- Package `com.scollorec.androidnav.dev`; APK version `0.2.128-dev`; ABIs `arm64-v8a` and `x86_64`.
- APK SHA-256 `9ef236cac49cc81f570d7a8e886091b4dfff328c2841c0423777435dcc6c9167`.

Hosted UX Lab run [48614741248](https://github.com/scollorec/android-nav-ux-lab/actions/runs/48614741248) verified artifact provenance, KVM emulator boot, install/launch, MapLibre surface, initial GPS marker, second distant fix and manual map pan. Its existing four-case GPS suite passed.

The run failed its drawer suite on one assertion: the test expected the covered MapLibre MapView to remain a separate UIAutomator accessibility node while the drawer/scrim overlay was displayed. That node is not exposed in the overlay hierarchy. The actual drawer screenshot was captured and the visible map strip on the right is present. The evidence artifact is [16436828601](https://github.com/scollorec/android-nav-ux-lab/actions/runs/48614741248/artifacts/16436828601), containing `screenshots/drawer-open.png` and `junit-drawer.xml`. Drawer heading, Quick Waypoints, Route Preview and screenshot-capture assertions passed; the accessibility-node assertion failed.

The screenshot is 1080×1920. The left drawer is 886px wide (82.0% of the viewport); the exposed 195px map strip has visible map detail. The harness has replaced the inaccessible-node assertion with a pixel-based check of this exposed map strip. Do not equate that screenshot check with proof of the underlying view's accessibility tree.

### Camera-follow / recenter emulator journey added

The Lab main branch now extends the synthetic GPS journey:

1. Pan the map and verify its viewport changes.
2. Inject a third fix. Require the marker to move off-centre while the map background remains unchanged, proving the camera did not follow it.
3. Open the production drawer, scroll to Map Controls, discover the actual `Recenter map` UI node and tap its bounds.
4. Require the marker/camera to return to the current location.
5. Inject a fourth fix and require the marker to remain centred with map-background movement, proving follow resumed.

The marker checker now supports marker-displacement and maximum background-difference assertions, masking the marker itself while comparing map pixels. The UX Lab regression suite includes mocked cases for follow suspension, recenter recovery, map-visible drawer capture and the negative blank-map case.

**Not yet executed on a hosted emulator:** these new pan-suspension and recenter-recovery assertions are committed but require a new trusted Android-nav build/dispatch. The six Android unit tests for `CameraFollowPolicy` already passed in production CI run 48613402372; they remain distinct from this device-level journey.

### Current acceptance state

- [x] Production signed DEV build and package / signature / ABI verification.
- [x] Hosted emulator app launch, map and basic GPS journey.
- [x] Drawer-open screenshot captured.
- [x] Drawer width, hierarchy and exposed map strip visually inspected.
- [ ] New drawer map-strip regression and negative blank-map test passed in CI.
- [ ] Hosted camera-follow suspension and recenter-recovery journey passed.
- [ ] Exact pixel comparison with Stitch reference screen `Apex Drive - S23 Minimal Map` (project `8933265630107415570`, screen `9aef2e81095e49fdb041acf3ef9dfeee`). The Stitch service is currently returning internal errors, so a pixel-perfect comparison is not claimed.
- [ ] Physical Galaxy S23 installation and owner acceptance.



## Source-run validation and S23 viewport follow-up — 2026-12-10

The second dispatch attempt, UX Lab run [48627376278](https://github.com/scollorec/android-nav-ux-lab/actions/runs/48627376278), failed before APK retrieval or emulator startup. The Android-nav source run [48626244980](https://github.com/scollorec/Android-nav/actions/runs/48626244980) had already uploaded its artifact and emitted `repository_dispatch`, but was still `in_progress` while the Lab made its one-time status request. This is a dispatch-order race, not a source build or emulator assertion result. The source run later completed successfully.

The validator is now changed to poll the source Actions run every 5 seconds for up to 60 attempts (5 minutes) before checking successful completion, exact SHA, trusted branch and event. Its static harness regression test asserts the bounded polling loop.

The emulator launcher has also been adjusted before app launch to set `wm size 1080x2340` and `wm density 440`. This yields a 19.5:9 S23-shaped image and approximately 393dp logical width, close to the 390dp Stitch canvas. The launcher verifies both overrides; location and drawer tap/scroll calculations prefer the override size over the AVD's physical size. The drawer screenshot checker validates the portrait aspect ratio and exposed map strip pixels.

The run 48627376278 used the older Lab main revision and did not execute the emulator. These latest changes require a new trusted APK dispatch. Do not mark the corrected drawer suite or eight-case camera-follow journey PASS until JUnit and screenshot evidence from that new run are inspected.



### Current production retry

Android-nav push run [48628168154](https://github.com/scollorec/Android-nav/actions/runs/48628168154), source SHA `a7c421b52cfbc6975f9f5bfc54a24c30baba453d`, has completed setup and SDK installation and is currently running `:app:testDevDebugUnitTest`. It has not yet uploaded/dispatched a signed APK. Await only its terminal run state before the corrected Lab polling validator downloads the artifact; then inspect the emulator JUnit and screenshots.
