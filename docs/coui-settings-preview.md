# Native COUI settings preview

This experimental Android 12+ APK uses COUI-Kit
io.github.itoseo:coui:0.0.1-alpha24.

## Rendering and navigation

Settings now owns a native Android Activity. There is no full-screen Flutter
PlatformView or Flutter animation around the Compose screen. A transparent,
zero-transition Flutter coordinator remains behind the native window and reuses
existing Flutter font, display-mode and node-order subpages.

Both the native toolbar button and Android system back finish the native
Activity. The Activity result removes the coordinator once. An external Flutter
navigation closes any still-open native window. A lost process-local session
finishes safely after process reclamation.

The page uses COUI LargeTopAppBar with scroll collapse, grouped icon rows, native
switches, and persistent COUI choice/confirmation dialogs. The opaque root uses
ProvideCouiMenuBackdrop(isolateContent = false), so idle pages do not force a
full-window offscreen buffer. Each backdrop still has a distinct owner.

## Data

Flutter GStorage remains the sole persistent preference owner. The per-session
channel exposes only the existing boolean allowlist and confirmed cache/logout
actions. No tokens or cookies are sent to native UI. Changes wait for Flutter
acknowledgment. Native cache/logout confirmation no longer opens Flutter dialogs
behind a native window.

## Validation

CI checks preference persistence, toolbar/system-return results, subpage return,
external-route disposal, Chinese text composition, reply regressions and static
analysis before release APK compilation. Return-frame performance and visual
behavior still require real-device validation; compilation alone does not
establish a measured frame-rate improvement.

Toolchain: Flutter 3.44.0, AGP 9.4.1, Kotlin/Compose 2.4.20, Gradle 9.6.0,
Android SDK 37.2, JDK 25 / Java bytecode 17. The baseline Flutter-only branch is
fix/reply-tree-grouping.

COUI-Kit is third-party software under MPL-2.0; its packaged notices are retained.
Upstream: https://github.com/ItosEO/COUI-Kit
