import 'dart:io';
import 'package:flutter/material.dart';
import 'package:flutter_v2ex/service/native_settings_host.dart';
import 'package:flutter/services.dart';
import 'package:get/get.dart';
import 'package:flutter_v2ex/pages/page_setting.dart';
import 'package:flutter_v2ex/pages/page_home.dart';
import 'package:flutter_v2ex/utils/storage.dart';
import 'package:flutter_v2ex/utils/cache.dart';
import 'package:flutter_v2ex/utils/login.dart';
import 'package:flutter_v2ex/service/native_settings_preferences.dart';

/// A transparent navigation coordinator. Compose renders in its own Activity,
/// so Flutter never animates or tears down a full-screen PlatformView.
class CouiSettingsPage extends StatefulWidget {
  const CouiSettingsPage({super.key, this.nativeHost = const NativeSettingsHost()});
  final NativeSettingsHost nativeHost;
  @override
  State<CouiSettingsPage> createState() => _CouiSettingsPageState();
}

class _CouiSettingsPageState extends State<CouiSettingsPage> {
  static int _nextSession = 0;
  final _preferences = NativeSettingsPreferences();
  MethodChannel? _channel;
  int? _session;
  String _cacheSize = '';
  bool _fallback = false;

  Map<String, dynamic> _snapshot() => {
    ..._preferences.snapshot(),
    'loginStatus': GStorage().getLoginStatus(),
    'cacheSize': _cacheSize,
    'dark': Theme.of(context).brightness == Brightness.dark,
    'themeMode': GStorage().getSystemType().name,
    'fontScale': GStorage().getGlobalFs() / 14.0,
  };

  @override
  void initState() {
    super.initState();
    if (widget.nativeHost.isAvailable) {
      _refreshCache();
      WidgetsBinding.instance.addPostFrameCallback((_) => _openSettings());
    }
  }

  Future<void> _refreshCache() async {
    try {
      _cacheSize = await CacheManage().loadApplicationCache();
      if (mounted) await _channel?.invokeMethod<void>('replaceState', _snapshot());
    } on PlatformException catch (_) {
      // Native activity may still be opening or already closing.
    } on MissingPluginException catch (_) {
    } on FileSystemException catch (_) {
      _cacheSize = '暂不可用';
    }
  }

  Future<dynamic> _handleCall(MethodCall call) async {
    if (!mounted) return null;
    switch (call.method) {
      case 'ready': return _snapshot();
      case 'setBoolean':
        final args = Map<String, dynamic>.from(call.arguments as Map);
        await _preferences.setBoolean(args['key'], args['value']);
        return mounted ? _snapshot() : null;
      case 'action':
        switch (call.arguments) {
          case 'clearCacheConfirmed':
            await CacheManage().clearLibraryCache();
            await _refreshCache();
            return mounted ? _snapshot() : null;
          case 'logoutConfirmed':
            await Login.signOut();
            return mounted ? _snapshot() : null;
          default: throw PlatformException(code: 'UNKNOWN_ACTION');
        }
      default: throw MissingPluginException('Unsupported settings call');
    }
  }

  Future<void> _openSettings() async {
    try {
      while (mounted) {
        final id = ++_nextSession;
        _session = id;
        _channel = MethodChannel('vvex/coui_settings/$id');
        _channel!.setMethodCallHandler(_handleCall);
        final action = await widget.nativeHost.open(id, _snapshot());
        _channel?.setMethodCallHandler(null);
        _channel = null;
        _session = null;
        if (!mounted) return;
        switch (action) {
          case 'nodesSort': await Get.toNamed('/nodesSort'); break;
          case 'font': await Get.toNamed('/setFont'); break;
          case 'displayMode': await Get.toNamed('/setDisplayMode'); break;
          case 'loggedOut':
            Get.offAll(const HomePage());
            return;
          default:
            Get.back();
            return;
        }
      }
    } on PlatformException catch (_) {
      if (mounted) setState(() => _fallback = true);
    } on MissingPluginException catch (_) {
      if (mounted) setState(() => _fallback = true);
    }
  }

  @override
  void dispose() {
    _channel?.setMethodCallHandler(null);
    final id = _session;
    if (id != null) widget.nativeHost.close(id).catchError((_) {});
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    if (!widget.nativeHost.isAvailable || _fallback) return const SettingPage();
    // The previous Flutter page remains visible behind the native window.
    return const AbsorbPointer(child: SizedBox.expand());
  }
}
