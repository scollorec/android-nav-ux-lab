# Android-Nav UX Lab handover

**Updated:** 2026-11-24 15:15 UTC  
**Repository:** `scollorec/android-nav-ux-lab`  
**Default branch:** `main`  

## Purpose and scope

The public UX Lab is a black-box test harness for the private `scollorec/Android-nav` application. It consumes a trusted APK artifact; it must not clone or contain private app source, signing material, production credentials or real location history.

Keep UX Lab changes separate from Android-nav application fixes. Use synthetic GPS coordinates and synthetic destinations only.

## Current validated baseline

- Android-nav source workflow run: [#173](https://github.com/scollorec/Android-nav/actions/runs/44998552450)
- Android-nav source SHA: `31dbb27aa81cc37b889a01610aab3db23aecc560`
- Trusted artifact: `android-nav-emulator-x86_64-release-apk`
- APK: `Android-Nav-emulator-x86_64.apk`
- Package: `com.scollorec.androidnav.emulator`
- Build label observed in UI: `Build #173`
- ABI: `x86_64`
- UX Lab run #12 passed the 7 smoke assertions and framework readiness check using KVM. It proves emulator/APK/install/launch/MapLibre-surface plumbing only; it does not prove GPS, search, routing or navigation.

## Latest hosted run — GPS scenario failure

[UX Lab run #13](https://github.com/scollorec/android-nav-ux-lab/actions/runs/45386108369) ran on `main` at the pre-documentation merge SHA `9b0b5be62721d00d2dcd76949e2730570184b88f`.

- Runner and emulator booted successfully with KVM.
- Trusted APK validation, install and launch succeeded.
- The seven smoke assertions and the harness regression step completed successfully.
- The six-case location suite reported **2 passed / 4 failed**:
  - Foreground location permissions granted before launch: PASS.
  - Initial synthetic location marker centred: FAIL.
  - Follow after second synthetic fix: FAIL.
  - Marker moves off-centre after map pan: FAIL.
  - Recenter control discovered and tapped by accessibility: PASS.
  - Marker/camera returns to centre after recenter: FAIL.
- All four marker screenshots reported: `No qualifying red location-marker component found`.
- Final `dumpsys location` recorded `48.860598, 2.337600` and an app-attributed high-accuracy GPS request. This is provider-level evidence only; it does not prove app callback delivery or map rendering.
- Evidence artifact: [run #13 artifact](https://github.com/scollorec/android-nav-ux-lab/actions/runs/45386108369/artifacts/14917260922). It contains screenshots, JUnit XML, provider dump, UI hierarchy and bounded logcat.
- Do not rerun the same test unchanged or downgrade the assertions to turn this into a pass.

## Repository changes

- PR #1 merged the 39-scenario catalogue and initial synthetic GPS/recenter harness: [PR #1](https://github.com/scollorec/android-nav-ux-lab/pull/1).
- PR #2 merged the run #13 failure record, corrected scenario statuses and an engineering rule distinguishing GMS/provider state from proof that the app consumed a location fix: [PR #2](https://github.com/scollorec/android-nav-ux-lab/pull/2).
- The run #13 app was built from `feature/t1-tesla-experience` at source commit `31dbb27aa81cc37b889a01610aab3db23aecc560`. That T1 implementation uses a red Tesla current-position arrow (`createTeslaCurrentPositionArrow`), so the red-arrow screenshot checker is correct; all four run #13 screenshots contain no such marker. The defect is app-side, not a marker-colour mismatch. The manual-only emulator workflow allowlists `feature/uxlab-gps-location-follow-t1` alongside the existing `feature/t1-tesla-experience` source branch; exact run/SHA/artifact digest/package/ABI/checksum checks remain intact.
- PR #2 merge commit: `d2e686ff8e1f6853bb67136e445f71259a929774`.
- [PR #5](https://github.com/scollorec/android-nav-ux-lab/pull/5) merged as `d74d7e398c3d7f2396438a724d4c0ad2b47bd4a4`; it adds only the new T1 GPS fix branch to the trusted-source allowlist and regression guard. It does not change the marker checker or retroactively reclassify run #13.
- [PR #6](https://github.com/scollorec/android-nav-ux-lab/pull/6) merged as `95493d467ffda3f10d905874363ab42d314d293e`; the location suite now separately asserts app callback receipt through the non-sensitive accessibility label `Location fix received`.

## Application-repository gate

The private app repository was checked read-only after run #13. Its `AGENTS.md` requires reading the milestone handoff/plan and completing the current milestone's acceptance gates before source changes. Current `docs/HANDOFF.md` records `milestone: M1`, `status: D2_ACCEPTED`, `next_milestone: D2 merge approval`; it also states that PR #10 is closed/unmerged and explicit merge approval is required. Therefore no Android-nav source edits or app PR merge were made as part of this UX Lab task. Any location correction must first be aligned with the app repository's milestone owner/gate, then follow its unit-test, signed DEV APK, Galaxy S23 acceptance and handoff-update protocol.

The 39 catalogue rows currently classify as: **0 VERIFIED, 2 PARTIAL, 3 FAIL, 1 DEPENDENCY-GATED, 27 PLANNED, 3 NOT IN CURRENT POC, 3 DEVICE-ONLY**. The seven passing smoke assertions in run #13 are harness checks, not seven additional verified user journeys.

## Next actions

1. Wait for Android-nav workflow run [#181](https://github.com/scollorec/Android-nav/actions/runs/45424518011); inspect all unit-test tasks, signed DEV/emulator APK artifacts, source SHA, package IDs, ABIs and checksums.
2. Install the signed DEV APK on the Galaxy S23 and obtain owner acceptance for that exact source SHA before merging any app-source PR. The local Fedora workstation MCP is not available in this chat session, so do not claim a local emulator deployment.
3. Use the trusted emulator artifact from the same source run to dispatch the manual-only UX Lab workflow on `main` with exact run ID and SHA.
4. Inspect callback receipt, red marker screenshots, second-fix camera movement, map pan and recenter. Mark LOC-01/02/03 verified only when all stated app-visible assertions pass.
5. Once Stage 2 is genuinely passing, automate the next deterministic journeys: destination search/results selection, route preview and map interaction during navigation. Keep Photon/Valhalla dependency tests separate from deterministic UI tests.
6. Run and report the full 39-scenario catalogue by status. Do not label planned, dependency-gated, device-only or not-implemented scenarios as passed. Android Auto remains a separate Desktop Head Unit/physical-device programme.

## Execution constraints

- Workflow is intentionally manual-only. Do not add `push`, `pull_request` or `pull_request_target` triggers.
- Do not expose `ANDROID_NAV_READ_TOKEN` outside the trusted artifact-download steps.
- Do not change Android-nav app source from this repository.
- Do not mark a scenario PASS without hosted evidence for its stated assertion.
- For each user interaction on the app/lab project, update this handover with the actual work, exact commits/runs, evidence, blockers and next action.
- GPS-fix source branch: `feature/uxlab-gps-location-follow-t1` in the private app repository, HEAD `b40cb0b915db242f20b74e785fb323cd3a570ae3`. App workflow run [#181](https://github.com/scollorec/Android-nav/actions/runs/45424518011) is currently in progress; no APK or GPS pass is claimed yet. The public lab PRs only add the trusted source branch and callback assertion; the red-arrow checker is unchanged.
- Handover PR [#3](https://github.com/scollorec/android-nav-ux-lab/pull/3) was merged to `main` as commit `69f241c033da26e08dbba82c4baab51a7b0af059`; the merged file was fetched back and verified.

## Actions plugin teardown — 2026-11-24

The standalone ChatGPT integration created to list and dispatch approved GitHub Actions workflows for `scollorec/Android-nav` and `scollorec/android-nav-ux-lab` was rolled back after it was found to be Desktop-only and unsuitable for the intended ChatGPT web use.

- Cloudflare Worker `android-nav-actions-mcp` was deleted successfully.
- Its dedicated Workers KV namespace `android-nav-actions-oauth` (ID `12411b286e64457f8d37428ee0d34476`) was deleted successfully. A subsequent account inventory confirmed that neither resource remains.
- Deleting the Worker removed its bound `GITHUB_TOKEN` and `ADMIN_PASSWORD` secrets with it. The original GitHub personal access token was **not** revoked; its use outside this Worker could not be established from the available GitHub connection.
- The existing `ha-sentinel` Worker was verified present and left unchanged. Fedora MCP was not touched.
- GitHub repositories, branches, workflow files, Actions secrets and workflow runs were not modified. Repository metadata and file listings were read only; no workflow was dispatched as part of this integration teardown.
- The ChatGPT plugin record `android-nav-actions` (private personal plugin, version `1.0.2`, backend ID `plugins_6b05e134290c819195f7c6da9c2cce1f`) remains in Created by you. The app-uninstall operation reported `not_installed`, and the available Plugin Creator interface exposes no permanent-delete operation. Manual deletion through ChatGPT's plugin management UI or OpenAI Support remains outstanding if the record is to be removed completely.

**Status:** Cloudflare backend teardown verified; no GitHub repository/workflow changes; ChatGPT plugin record and original GitHub token revocation remain outstanding. Do not recreate or redeploy this integration without an explicit new request and a verified browser-compatible hosting path.




## Current S23 Minimal Map validation update — 2026-12-10

The application branch `feature/s23-stitch-drawer-parity` is integrating the selected Stitch screen `Apex Drive - S23 Minimal Map`. App source remains in the private `scollorec/Android-nav` repository; this public repository remains a black-box emulator harness.

- App PR: [Android-nav PR #15](https://github.com/scollorec/Android-nav/pull/15).
- The app integration launches the S23 shell with the live MapLibre map surface and preserves existing search, destination selection, route-preview and Quick Controls paths.
- Hosted UX Lab run [#48547430893](https://github.com/scollorec/android-nav-ux-lab/actions/runs/48547430893) launched the S23 screen and passed the initial GPS marker and manual-pan checks. The second synthetic GPS fix assertion failed because the marker was not found in the expected viewport.
- Evidence artifact: `uxlab-evidence.zip`, artifact ID `16406671050`; it contains launch/location screenshots and diagnostic logs. Fused-location "too close"/"too fast" messages are clues, not a confirmed root cause.
- App commit `6f310e2986ce43cae9d0f4c07c32ad6f15959c32` changes MapLibre camera behaviour to follow subsequent GPS updates until a user pan occurs; explicit recenter re-enables following.
- That correction is **not yet validated** by a production CI run or a subsequent UX Lab run. No GPS-fix pass or S23 visual acceptance is claimed.

**Next:** inspect CI and the UX Lab run for exact commit `6f310e2`; require second-fix marker visibility, follow-camera behaviour, manual-pan suspension and recenter recovery to pass. Keep app PR #15 open until validation and owner acceptance are complete.

**Harness boundary:** do not modify app source from this repository, do not weaken marker assertions to manufacture a pass, and do not treat emulator launch/smoke checks as proof of GPS, routing or physical-device acceptance.


### Exact `6f310e2` validation handoff — 2026-12-10

- Production app CI [run 48581584564](https://github.com/scollorec/Android-nav/actions/runs/48581584564) completed successfully for exact app source SHA `6f310e2986ce43cae9d0f4c07c32ad6f15959c32`; unit tests, signed DEV build and APK verification passed. Artifact ID `16421553183`.
- The automatically dispatched UX Lab run [48582562405](https://github.com/scollorec/android-nav-ux-lab/actions/runs/48582562405) failed before artifact download or emulator startup. The source-run validator observed the production workflow as `in_progress` and rejected it although it completed successfully shortly afterward. This is a dispatch timing race, not a GPS scenario result.
- The failed job was re-run through GitHub Actions. Retry status at handoff: queued; no new emulator evidence yet.
- Previous evidence artifact `16406671050` belongs to app source SHA `144526d86b33bba977ded3e2b88e5edc17466e64`, not `6f310e2`. Its second-fix assertion failed; preserve that failure and do not weaken the marker check.
- Root cause remains open. The old artifact records repeated Fused Location Provider `blocked - too close` diagnostics, while the provider dump contains the second synthetic coordinate. App source uses a 5 m minimum update distance; test the actual callback/update path before attributing causality. MapLibre 13.7.1 `OnMoveListener` is gesture-dispatched, not a programmatic `animateCamera` callback.
- Harness boundary: do not modify app source here or weaken assertions. The current pan check measures viewport pixel change only; it does not prove follow suspension or explicit-recenter recovery.
- Acceptance remains blocked on successful exact-SHA emulator GPS validation, screenshot inspection, complete interaction/regression checks, and physical Galaxy S23 owner acceptance.


## Codex takeover checkpoint (2026-12-10 17:11 UTC)
Latest check: UX Lab run 48582562405 emulator-smoke retry is still queued. Production app run 48581584564 passed for exact app SHA 6f310e2986ce43cae9d0f4c07c32ad6f15959c32; signed APK artifact 16421553183. No emulator result exists yet for this APK. Earlier run 48547430893 / artifact 16406671050 tested SHA 144526d86b33bba977ded3e2b88e5edc17466e64 and failed second-fix marker detection. Root cause remains unproven. App PR #15 is open/draft/unmerged. Codex should re-check live run/branch state, read both handovers, inspect exact APK provenance and screenshots/logs, preserve existing features, update both handovers, and keep PR open until all acceptance criteria plus physical Galaxy S23 owner acceptance pass.


---

## S23 Minimal Map — verified GPS run and drawer capture update — 2026-12-10

### Corrected result for the earlier takeover checkpoint

The queued retry of UX Lab run [48582562405](https://github.com/scollorec/android-nav-ux-lab/actions/runs/48582562405) completed successfully. It tested the signed DEV APK from Android-nav production run [48581584564](https://github.com/scollorec/Android-nav/actions/runs/48581584564), exact source SHA `6f310e2986ce43cae9d0f4c07c32ad6f15959c32`, branch `feature/s23-stitch-drawer-parity`.

- APK provenance, artifact digest, package and ABI validation: PASS.
- KVM-backed API 35 x86_64 emulator boot, install and app launch: PASS.
- Live MapLibre surface and visible map: PASS.
- Initial synthetic GPS marker: PASS.
- Second distant synthetic GPS fix and marker/map update: PASS.
- Manual map pan changes the map viewport: PASS.
- JUnit location suite: four assertions, zero failures.
- Evidence artifact: [16431109393](https://github.com/scollorec/android-nav-ux-lab/actions/runs/48582562405/artifacts/16431109393).

The prior failure [run 48547430893](https://github.com/scollorec/android-nav-ux-lab/actions/runs/48547430893) used a different, older app source SHA and remains historical evidence; it is superseded for the second-fix result by run 48582562405.

**What this run did not test:** it did not open the drawer, compare against Stitch, prove that follow is suspended after a user pan, or prove that explicit recenter restores follow. A viewport pixel difference after pan is not equivalent to a camera-follow assertion.

### Drawer-open screenshot scenario added

UX Lab main now contains:
- `.github/scripts/drawer-scenario.sh`: opens the drawer using a tap inside the left-edge activation area, captures `evidence/screenshots/drawer-open.png`, captures the UI hierarchy, and asserts the app, Quick Waypoints, Route Preview and live MapLibre node are visible.
- `tests/test-drawer-scenario.sh`: shell/structure regression checks plus mocked positive and negative drawer-state tests.
- The emulator launcher runs the scenario after the GPS suite; the workflow's pre-emulator regression step runs the new test.
- The workflow remains restricted to `repository_dispatch` and explicit `workflow_dispatch` on main. No push/PR trigger or additional secret exposure was introduced.

Current UX Lab head after these file updates: `6b0976e77cafac9bb375e0934362e7c2ee70206a`.

The drawer screenshot has **not yet been captured by a hosted run**. The successful artifact 16431109393 contains the resting screen and GPS screenshots only. The new drawer scenario requires a subsequent successful production-app push build that dispatches the current Lab main.

### App-side camera-follow tests

The app branch now has the extracted `CameraFollowPolicy` and six deterministic unit tests for manual-pan suspension, GPS updates remaining suspended, successful recenter recovery, failed/no-location recenter, and destination/route-preview camera ownership. Source implementation commit: `247fbc3e218ebd68d6aa90f2d3d229c809c07c19`.

Production app push run [48613026738](https://github.com/scollorec/Android-nav/actions/runs/48613026738) and PR run [48613035841](https://github.com/scollorec/Android-nav/actions/runs/48613035841) were in progress at the unit-test step when this handover was updated. Do not claim these new tests passed until CI completes. If the production push succeeds, its trusted build should dispatch the APK to this Lab and exercise the drawer capture.

### Remaining work

1. Inspect production CI and the resulting UX Lab run for exact source SHA `247fbc3`.
2. Inspect the drawer-open screenshot and the drawer JUnit assertions.
3. Compare it with the canonical Stitch screen `Apex Drive - S23 Minimal Map`, project `8933265630107415570`, screen `9aef2e81095e49fdb041acf3ef9dfeee`. Stitch retrieval failed internally in this update; no pixel-level result is claimed.
4. Add/verify direct hosted interaction checks for pan-suspension and recenter-resume. Current unit tests cover the state policy; current emulator GPS tests do not simulate these transitions.
5. Require physical Galaxy S23 owner validation before marking the UI accepted or merging PR #15.



### CI cancellation and current production run — 2026-12-10

- Android-nav push run [48613026738](https://github.com/scollorec/Android-nav/actions/runs/48613026738) and PR run [48613035841](https://github.com/scollorec/Android-nav/actions/runs/48613035841) were cancelled before the unit-test step completed; neither is evidence of a test result or signed artifact.
- Later production push run [48613402372](https://github.com/scollorec/Android-nav/actions/runs/48613402372), on commit `a3b3ee310d7face5ab0a7d6374f3e63ae9cdb1c1`, was in the `:app:testDevDebugUnitTest` step at the time of this handover update.
- The successful earlier build/GPS evidence at SHA `6f310e2` remains valid for that earlier source revision only. It does not validate the new camera-follow policy refactor or drawer-open capture.
- If run 48613402372 succeeds through APK upload and dispatch, the updated Lab workflow will execute the added drawer scenario and upload `screenshots/drawer-open.png`; inspect its JUnit report and screenshot before marking the drawer capture complete.



### Camera-follow unit tests passed; APK dispatch pending — 2026-12-10

Android-nav production push run [48613402372](https://github.com/scollorec/Android-nav/actions/runs/48613402372) passed its unit-test step, including the six new camera-follow policy tests. It had advanced to signed DEV APK assembly at the time of this update. No signed APK dispatch or drawer-open screenshot exists for this new source revision until the remaining production steps and this Lab's dispatched run succeed. Keep the prior exact-SHA GPS evidence scoped to app SHA `6f310e2`.



---

## S23 drawer screenshot and camera-follow regression — corrected status — 2026-12-10

### Production build and exact APK provenance

Android-nav production run [48613402372](https://github.com/scollorec/Android-nav/actions/runs/48613402372) completed successfully for source SHA `a3b3ee310d7face5ab0a7d6374f3e63ae9cdb1c1`.

- App unit tests, including all six `CameraFollowPolicyTest` cases: PASS.
- Signed DEV build and signature verification: PASS.
- Package: `com.scollorec.androidnav.dev`; version `0.2.128-dev`; ABIs `arm64-v8a` and `x86_64`.
- APK SHA-256: `9ef236cac49cc81f570d7a8e886091b4dfff328c2841c0423777435dcc6c9167`.
- Signed DEV artifact [16437466697](https://github.com/scollorec/Android-nav/actions/runs/48613402372/artifacts/16437466697), ZIP digest `sha256:848686c6489e7bae32e4cbac3f62700a5ac45eb4059764f9217763496822c114`.

### Hosted run 48614741248 — screenshot captured, one false-negative assertion

[UX Lab run 48614741248](https://github.com/scollorec/android-nav-ux-lab/actions/runs/48614741248) verified exact source-run provenance, package/ABI/checksum, KVM-backed emulator startup, APK install/launch and the live MapLibre screen.

- Location JUnit: 4 tests, 0 failures — permission fixture, initial centred location marker, second distant synthetic fix and map viewport change after manual pan all passed.
- Drawer scenario opened the panel and saved `screenshots/drawer-open.png`.
- Drawer JUnit: 5 tests, 1 failure. The only failure was the assertion that the MapLibre MapView must still appear as its own UiAutomator accessibility node while covered by the drawer/scrim. The visible screenshot disproves the implied map-disappearance interpretation: the exposed map strip is clearly rendered to the right of the panel.
- Drawer hierarchy assertions for app identity, APEX DRIVE, Quick Waypoints and Route Preview passed; screenshot capture passed.

Evidence artifact [16436828601](https://github.com/scollorec/android-nav-ux-lab/actions/runs/48614741248/artifacts/16436828601). Screenshot resolution 1080×1920; drawer right edge x=885px (about 82% width), exposed map strip 195px. Pixel inspection of that strip: bright-pixel fraction 0.0183 and mean channel standard deviation 5.067, confirming visible map detail.

### Harness correction now committed to Lab main

The accessibility-node assertion is replaced by `scripts/check-drawer-map-visible.py`, which inspects only the exposed right-hand map strip in the captured PNG and fails on a blank/dark placeholder fixture. The drawer test now has positive and negative map-visibility coverage.

The synthetic location scenario has been extended from 4 to 8 device assertions:
1. Initial marker is centred.
2. Second distant fix updates marker/camera.
3. Manual pan changes map viewport.
4. Third GPS fix moves the marker while map-background pixels remain unchanged (follow suspended).
5. Open the production drawer and scroll to the real Map Controls section.
6. Find and tap the actual Recenter map accessibility bounds.
7. Require marker/camera to return to the current fix.
8. Inject a fourth fix and require follow to remain active (marker centred, background changes).

The marker checker supports both marker-displacement and marker-masked background-difference thresholds. Mock regression tests cover suspension, recenter recovery, drawer exposed-map pixels and negative blank-map states.

Relevant current Lab main files:
- `.github/scripts/location-scenario.sh`
- `tests/test-location-scenario.sh`
- `.github/scripts/drawer-scenario.sh`
- `tests/test-drawer-scenario.sh`
- `scripts/check-location-marker.py`
- `scripts/check-drawer-map-visible.py`

Latest Lab handover/test-plan head before this handover update: `3ef3e492c1b20047a68629268e33a8e73cf0eed8`. Workflow remains repository-dispatch / manual-only; no push or PR trigger was introduced.

**The corrected harness tests have not yet been executed by a hosted run.** Android-nav checklist commit `e113a8c097d9fbcd9ae9010ab1adba5cd9159480` is intended to trigger a fresh signed DEV build and Lab dispatch with these checks enabled. Record that run separately; do not promote the mock-test result to hosted-device PASS.

### Visual comparison and acceptance

The screenshot visually shows the known requested drawer geometry and hierarchy: full-height charcoal panel, 82% width, Quick Waypoints and Route Preview near the top, EV Chargers on Route and Alternative Routes lower down, and a dimmed live map strip on the right. The Stitch retrieval API for project `8933265630107415570`, screen `9aef2e81095e49fdb041acf3ef9dfeee` continues to return internal errors. No exact screenshot-to-Stitch pixel comparison is claimed.

Physical Galaxy S23 acceptance remains outstanding. Keep PR #15 draft/unmerged until corrected hosted tests, exact Stitch comparison when its asset can be retrieved, and device owner acceptance are complete.



### Corrected harness dispatch — current status 2026-12-10

Android-nav checklist commit `e113a8c097d9fbcd9ae9010ab1adba5cd9159480` triggered production build [run 48626244980](https://github.com/scollorec/Android-nav/actions/runs/48626244980). It was in Gradle setup at last check; signed APK and UX Lab dispatch are still pending. If successful, the exact APK should exercise the corrected pixel-based drawer map-strip check and the eight-case GPS pan/suspend/recenter/resume suite. The first run [48614741248](https://github.com/scollorec/android-nav-ux-lab/actions/runs/48614741248) remains accurately recorded as 4/4 location checks passed, drawer screenshot captured and 4/5 drawer checks passed due to the false-negative accessibility-node assertion.


### Mock fixture hardening — 2026-12-10

While reviewing the new marker-displacement tests, the synthetic street-grid fixture colours were found to overlap the blue-halo detector's colour thresholds. This could have made the test mistake map-road pixels for the GPS marker. The fixture roads have been changed to neutral greys, and a road-grid-only negative fixture now asserts that no location marker is detected without the blue halo.

- Regression commit: `9dfdb3db175e9ada1857d3c56b8d857e394ec3b7`.
- The production build run [48626244980](https://github.com/scollorec/Android-nav/actions/runs/48626244980) is already in progress. Its dispatched UX Lab will test the Lab main revision that exists at dispatch time, including this fixture correction if the build succeeds.
- This is a mocked regression-test hardening change, not an emulator result. The eight direct app interaction checks remain unverified until the hosted run reports its JUnit outcome.


### Source-run dispatch race diagnosed and corrected — 2026-12-10

Android-nav production run [48626244980](https://github.com/scollorec/Android-nav/actions/runs/48626244980) completed successfully for source SHA `e113a8c097d9fbcd9ae9010ab1adba5cd9159480`. It passed app unit tests, signed DEV APK build, signature/package/ABI verification, upload, and the repository-dispatch step.

- Artifact [16445635537](https://github.com/scollorec/Android-nav/actions/runs/48626244980/artifacts/16445635537), ZIP digest `sha256:fd9f009a907a2dd9eb19593f7cbd1273d3338dd31c9b5d6d4a94b52120aaecef`.
- APK SHA-256 `52586a65d32141418326d3c47c41ed996471f47054526e68458700dc7ffd1b44`, size 28,435,662 bytes.

UX Lab run [48627376278](https://github.com/scollorec/android-nav-ux-lab/actions/runs/48627376278) failed at its source-run validation step before APK download or emulator execution. The validator fetched the source run once immediately after `repository_dispatch`; the source production workflow was still `in_progress` because its Telegram delivery/cleanup steps had not finished. The workflow correctly rejected that non-terminal result. No app, GPS, drawer or screenshot assertions ran in this attempt.

**Correction:** the source-run validation step now polls the private Android-nav Actions API every 5 seconds for up to 60 attempts (5 minutes) until the source run is terminal, then checks `completed/success`, exact SHA, trusted branch and event before artifact retrieval. The workflow regression test now guards the poll loop. Commits:
- Workflow fix: `935bd3fdfc2977f6be4f6324a48b6f3b648ec591`.
- Regression guard: `8eab9bcb88e15124e1f95bfd2317fecb20f79389`.

### S23 viewport alignment for visual validation

To make the next screenshot comparable with the S23 / Stitch portrait canvas, the launcher now sets and verifies Android display overrides before app launch:
- `wm size 1080x2340` — Galaxy S23 FHD+ 19.5:9 display geometry.
- `wm density 440` — logical width of approximately 393dp, close to the Stitch 390dp design width.
- Drawer and GPS input scripts now prefer `Override size` over the AVD's physical size when calculating touch and scroll points.
- The drawer screenshot checker now verifies the 19.5:9 height-to-width ratio as well as exposed-map pixels; regression fixtures use the same portrait ratio.

Relevant commits: launcher `0094a771551600da3da4e8330998f07e15d0e896`, display assertions `8764f78cdf244167a23269f332fc62af18e4a9da`, drawer aspect checker `f1e6c3399940f72df3f2044b393b28512b38b8ba`, tap-size parsing `fc26712fa19512a0b05b8b2d3efeb5bc57d66818` / `cfa0aae26151b14c8d7f4aa8aed734027ca3afd9`.

These changes are committed but have not yet been exercised in a successful hosted run. A new signed app build/dispatch is required; the last failed Lab run used an earlier Lab main revision and did not reach the emulator.



### Viewport-aligned rerun — current status 2026-12-10

Android-nav checklist commit `a7c421b52cfbc6975f9f5bfc54a24c30baba453d` triggered production run [48628168154](https://github.com/scollorec/Android-nav/actions/runs/48628168154). It is currently in setup/Android SDK preparation. A successful signed APK build will dispatch to this Lab main revision, which contains the source-run polling correction, S23-shaped 1080×2340/440dpi display override, override-size coordinate parsing, drawer screenshot aspect/pixel checks and the eight-case location/recenter journey.

Previous dispatched run [48627376278](https://github.com/scollorec/android-nav-ux-lab/actions/runs/48627376278) failed only at one-shot source-run completion validation. It did not download the APK or launch an emulator, and produced no device test evidence. The new polling guard allows up to five minutes for the source build to reach `completed/success` before verifying exact branch and SHA.



### Latest build status — 2026-12-10

Production run [48628168154](https://github.com/scollorec/Android-nav/actions/runs/48628168154), exact source SHA `a7c421b52cfbc6975f9f5bfc54a24c30baba453d`, has finished Android SDK installation and is currently running `:app:testDevDebugUnitTest`. The signed DEV build and dispatch have not yet started. Once the source run completes successfully, this Lab's corrected validator will poll until completion before retrieving the exact artifact. Run 48627376278 failed before emulator execution; it remains a source-run timing-race result, not a user-journey test.

## Recenter accessibility fixture correction — 2026-12-10

The latest hosted validation for Android-nav source SHA `48d065db92b65ed49d5f3923b0c2ecb09cd10d82` reached the UX Lab regression suite but stopped before emulator creation in run [48638173194](https://github.com/scollorec/android-nav-ux-lab/actions/runs/48638173194). APK provenance, download, package/ABI checks, emulator-readiness checks and smoke fixtures passed. The location harness reported three assertion failures; no live GPS scenario or drawer emulator result was produced.

Root cause was the mocked UI hierarchy in `tests/test-location-scenario.sh`: it marked the **Recenter map** text node itself clickable, whereas `.github/scripts/location-scenario.sh` resolves the clickable parent container for the label. The mock therefore supplied no matching parent bounds. The resulting failure of the recenter lookup cascaded into the explicit-recenter and follow-after-recenter assertions. This was a test-fixture mismatch, not evidence of an Android-nav app defect or a failure of the park-fill change.

The fixture now models a clickable row container with a non-clickable child text node and valid row bounds. The eight location assertions and their thresholds are unchanged; no app source, GPS assertions, workflow triggers, credentials or trusted-artifact checks were modified.

**Next validation:** run the complete Lab pre-emulator suite (including location and drawer regression scripts) through the next trusted dispatch. Only if those pass, inspect the hosted emulator screenshots and all location/drawer assertions. The neighbourhood-zoom screenshot must then be checked for park fill `#1F5B3A`, unchanged woodland texture, roads, water and electric-blue route. Physical Galaxy S23 acceptance remains outstanding; Android-nav PR #15 remains open, draft and unmerged.

## Drawer regression Python environment fix — 2026-12-11

Android-nav production run [48656332422](https://github.com/scollorec/Android-nav/actions/runs/48656332422) completed successfully for source SHA `e1018cca6ec99df04e6d5ba6846bcd4e0001b112`. App unit tests, signed DEV APK assembly, signature/package/ABI validation, artifact upload, automatic Lab dispatch and Telegram delivery of the APK/checklist all passed. The commit changed only the S23 checklist; application source remained unchanged.

The dispatched UX Lab run [48657289206](https://github.com/scollorec/android-nav-ux-lab/actions/runs/48657289206) validated exact source SHA `e1018cca6ec99df04e6d5ba6846bcd4e0001b112`, downloaded the signed artifact and passed package/ABI/checksum verification. Emulator-readiness and emulator-smoke regression tests passed. The corrected mocked location suite also passed all eight permission/marker/follow-pan/recenter/recovery assertions.

The pre-emulator test step then failed in `tests/test-drawer-scenario.sh` with `ModuleNotFoundError: No module named 'PIL'`. The workflow installs Pillow in its isolated screenshot venv and exports the interpreter path as `SCREENSHOT_PYTHON`; however, the drawer test hard-coded system `python3` for its Python fixture generator, syntax compile and JUnit parsing. Consequently the drawer test could not run. AVD creation, emulator launch and device-side screenshots were skipped.

**Correction:** this test is rewritten to use `PYTHON_BIN="${SCREENSHOT_PYTHON:-python3}"` consistently for every Pillow-dependent Python invocation and exports that same interpreter to the drawer scenario. The duplicated tail and malformed tap assertion in the previous test file were also removed. The actual drawer checks, positive/negative fixtures and five JUnit assertions are preserved.

No production app source, GPS assertions, screenshot thresholds, workflow triggers, credentials or trusted artifact checks changed. The next trusted signed build/dispatch must run the full regression step again; only after all four preflight test scripts pass can the hosted emulator stage execute. The emulator must then capture resting/drawer/neighbourhood-zoom screenshots and prove the park fill `#1F5B3A`; woodland texture, roads, water and electric-blue route must remain unchanged. Physical Galaxy S23 acceptance remains outstanding and Android-nav PR #15 remains open/draft/unmerged.

## Park-fill root-cause fix and hosted visual evidence — 2026-12-11

App source commit `6e15d700b412ba2c058469d88e7f9107d4892608` corrects the park mapping gap: in addition to the existing `landuse_park` layer override, it creates a fill overlay for `openmaptiles/landcover` features where `class=grass` and `subclass` is `park`, `recreation_ground`, `village_green` or `garden`. The overlay uses `#1F5B3A`, is placed above the base park fill layer (before roads/labels), and leaves patterned woodland untouched. Unit tests were added for this second representation and exclusion of woodland classes. Production CI run [48750057723](https://github.com/scollorec/Android-nav/actions/runs/48750057723) is running for this change; no build/test result is claimed here.

The preceding hosted Lab run [48747937981](https://github.com/scollorec/android-nav-ux-lab/actions/runs/48747937981) reached the emulator. Preflight checks and mocked location/drawer tests passed; on-device smoke passed, but five real location assertions failed because no blue location halo was detected and the camera remained at the world-scale default view. The screenshots therefore did not provide neighbourhood-zoom park evidence. The log records repeated Fused Location Provider `blocked - too close` messages. Do not report GPS acceptance or attribute those failures to the park style.

The harness now adds:
- `scripts/check-park-fill.py`: checks a neighbourhood screenshot for pixels near the exact approved RGB fill (31, 91, 58), not just generic map detail.
- `.github/scripts/park-style-scenario.sh`: restarts the app to restore the deterministic initial camera, pans from the default UK centre to Hyde Park, zooms to neighbourhood scale and captures `screenshots/park-neighbourhood.png`.
- `tests/test-park-style-scenario.sh`: positive and negative pixel fixtures plus command/JUnit regression checks.
- The launcher now collects park and drawer evidence even when the independent GPS suite fails, while preserving the GPS JUnit failure and returning its non-zero result at the end.

The next trusted production dispatch must run the new preflight test, then inspect the actual park screenshot and `diagnostics/park-fill-check.json`. Only a passing pixel result for both park data representations, with woodland/roads/water/route preserved on-screen, supports a visual park-fill pass. PR #15 stays open/draft/unmerged and physical Galaxy S23 acceptance remains outstanding.

## Park fill and full hosted regression validation passed — 2026-12-11

Lab run [48751680945](https://github.com/scollorec/android-nav-ux-lab/actions/runs/48751680945) completed **SUCCESS** on Lab main SHA `d34c512b0966f75ff149873fdf78d116d35e664f`, consuming the signed DEV APK from Android-nav production run [48750578844](https://github.com/scollorec/Android-nav/actions/runs/48750578844), exact app source SHA `dea243c63e054fb982cd376c39718b3af9e5d742`.

- Source-run provenance, signed artifact download, digest, package, ABI and APK checksum: PASS.
- All five pre-emulator regression scripts: PASS (readiness, smoke, location mock, park-style mock, drawer mock).
- Android API 35 x86_64 AVD and KVM: PASS.
- Installed app, MapLibre map, viewport visual-detail and no-crash smoke suite: **7 tests / 0 failures**.
- Synthetic location/follow/recenter device suite: **8 tests / 0 failures**.
- Drawer screenshot and visible-map strip suite: **5 tests / 0 failures**.
- Neighbourhood park-fill screenshot suite: **2 tests / 0 failures**.

### Park screenshot evidence

- Image: `screenshots/park-neighbourhood.png`, 1080×2340.
- The launcher restarted Android-nav, panned from its default camera to the Hyde Park neighbourhood and zoomed to neighbourhood scale before capture.
- The pixel checker inspected the map viewport for approved RGB `(31, 91, 58)` / `#1F5B3A`.
- Exact target-colour pixels: **22,162**.
- Pixels within tolerance: **22,438**.
- Green-hue pixels: **22,568**, ratio **1.0629%** of the checked map viewport.
- Minimum threshold: 300 pixels.
- Checker JSON: `diagnostics/park-fill-check.json`, result `ok=true`.
- Screenshot SHA-256: `55b93d90870548f2b379e18500f927b84af091bffea559e8f3b3dc3eacc8d67f`.
- Evidence artifact [16503407290](https://github.com/scollorec/android-nav-ux-lab/actions/runs/48751680945/artifacts/16503407290), expires 2026-12-16.

**Conclusion:** hosted emulator visual acceptance for the park-fill change is PASS. The screenshot visibly shows dark-green park polygons while retaining the electric-blue route and map detail. The GPS/follow/recenter checks also passed in this run. Physical Galaxy S23 owner acceptance remains device-only and outstanding; app PR #15 remains draft/unmerged.


## Configurable map layers — Android-nav feature branch 2026-12-11

Android-nav commit [8ebd6d1](https://github.com/scollorec/Android-nav/commit/8ebd6d1f54a899fac3f2216c1ef442136593b4b3) adds Tesla-inspired cartographic colours and a drawer Map layer settings dialog with ten independent persistent layer-group switches. The production build/UX Lab dispatch was triggered from that commit.

The Lab drawer scenario is being extended to scroll to the actual Map Controls entry, tap **Map layer settings**, and verify the dialog exposes individual Water, Road network and Buildings controls. It captures a dedicated `screenshots/map-layer-settings.png` and records two additional JUnit assertions. The preflight mock fixture is updated in parallel to model the action/dialog and check the tap coordinates. This remains a Lab harness test; physical Galaxy S23 acceptance is separate.


## Route-line screenshot harness — 2026-12-11

The UX Lab now includes a route-line visual scenario for the Stitch S23 gradient. After the location and park scenarios, it restarts Android-Nav with a synthetic central-Paris origin, selects a destination using a map tap, waits for the real route-preview state, and captures `screenshots/route-gradient.png`. The screenshot checker separately requires the electric-blue origin colour, mid periwinkle and pale destination colour in the map viewport. Its positive/negative fixtures are covered by `tests/test-route-line-scenario.sh`.

The route scenario is independent from the GPS/park/drawer suites: failure is recorded and the drawer evidence is still collected, but the overall hosted run remains failed if the gradient cannot be verified. It uses the app's actual routing service and the app's actual MapLibre GeoJSON route source; a successful mock fixture is only a preflight regression result, not an emulator/device pass.
