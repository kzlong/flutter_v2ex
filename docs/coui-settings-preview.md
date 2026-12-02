# COUI-Kit settings experiment

This branch embeds a native Android Compose settings screen in Flutter using a
PlatformView. COUI-Kit is consumed from Maven Central at
io.github.itoseo:coui:0.0.1-alpha24 (https://github.com/ItosEO/COUI-Kit).

The settings screen uses COUI Theme, Scaffold, TopAppBar, Group, Item, Divider,
Switch and SingleChoiceDialog. It does not copy COUI library sources.

Android 12/API 31 is required for this experimental APK. The retained
fix/reply-tree-grouping branch remains the Flutter-only baseline.

Flutter owns all persisted values through GStorage. A per-view MethodChannel
accepts only an explicit boolean-setting allowlist and existing navigation
actions. Native controls wait for persistence acknowledgments and retain the
old value on failure. No account tokens or cookies cross this bridge.

Toolchain: Flutter 3.44.0, AGP 9.4.1, Kotlin/Compose compiler 2.4.20,
Gradle 9.6.0, Android SDK 37.2, JDK 25 (Java bytecode target 17).
Legacy Kotlin/AGP DSL flags follow Flutter's documented AGP 9 migration path.

COUI-Kit is third-party software distributed under MPL-2.0. Its packaged notices
and licenses remain in the dependency. This preview has no affiliation with OPPO.
