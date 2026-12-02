import 'dart:io';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:get/get.dart';
import 'package:flutter_smart_dialog/flutter_smart_dialog.dart';
import 'package:flutter_v2ex/pages/page_setting.dart';
import 'package:flutter_v2ex/pages/page_home.dart';
import 'package:flutter_v2ex/utils/storage.dart';
import 'package:flutter_v2ex/utils/cache.dart';
import 'package:flutter_v2ex/utils/login.dart';

/// Android owns the controls; Flutter remains the single owner of settings.
class CouiSettingsPage extends StatefulWidget {
  const CouiSettingsPage({super.key});
  @override
  State<CouiSettingsPage> createState() => _CouiSettingsPageState();
}

class _CouiSettingsPageState extends State<CouiSettingsPage> {
  MethodChannel? _channel;
  String _cacheSize = '';
  bool _disposed = false;

  Map<String, dynamic> _snapshot() {
    final storage = GStorage();
    return {
      'autoSign': storage.getAutoSign(),
      'linkOpenInApp': storage.getLinkOpenInApp(),
      'noticeOn': storage.getNoticeOn(),
      'sideslip': storage.getSideslip(),
      'expendAppBar': storage.getExpendAppBar(),
      'highlightOp': storage.getHighlightOp(),
      'replyTreeMode': storage.getReplyTreeMode(),
      'loginStatus': storage.getLoginStatus(),
      'cacheSize': _cacheSize,
      'dark': Theme.of(context).brightness == Brightness.dark,
      'fontScale': storage.getGlobalFs() / 14.0,
    };
  }

  @override
  void initState() {
    super.initState();
    _refreshCache();
  }

  Future<void> _refreshCache() async {
    _cacheSize = await CacheManage().loadApplicationCache();
    await _refreshNative();
  }

  Future<void> _refreshNative() async {
    if (!mounted || _disposed) return;
    try {
      await _channel?.invokeMethod<void>('replaceState', _snapshot());
    } on PlatformException catch (_) {
      // A platform view may have been disposed during route replacement.
    } on MissingPluginException catch (_) {}
  }

  Future<dynamic> _handleCall(MethodCall call) async {
    if (!mounted || _disposed) return null;
    if (call.method == 'setBoolean') {
      final args = Map<String, dynamic>.from(call.arguments as Map);
      final key = args['key'];
      final value = args['value'];
      if (value is! bool) throw PlatformException(code: 'INVALID_VALUE');
      final storage = GStorage();
      switch (key) {
        case 'autoSign': await storage.setAutoSign(value); break;
        case 'linkOpenInApp': await storage.setLinkOpenInApp(value); break;
        case 'noticeOn': await storage.setNoticeOn(value); break;
        case 'sideslip': await storage.setSideslip(value); break;
        case 'expendAppBar': await storage.setExpendAppBar(value); break;
        case 'highlightOp': await storage.setHighlightOp(value); break;
        case 'replyTreeMode': await storage.setReplyTreeMode(value); break;
        default: throw PlatformException(code: 'UNKNOWN_SETTING');
      }
      return mounted ? _snapshot() : null;
    }
    if (call.method == 'action') {
      final action = call.arguments as String?;
      switch (action) {
        case 'back':
          Get.back();
          return null;
        case 'nodesSort': await Get.toNamed('/nodesSort'); break;
        case 'font': await Get.toNamed('/setFont'); break;
        case 'displayMode': await Get.toNamed('/setDisplayMode'); break;
        case 'linkSettings':
          await const MethodChannel('vvex/link_settings').invokeMethod<void>('openLinkSettings');
          break;
        case 'clearCache':
          final success = await CacheManage().clearCacheAll();
          if (!success) throw PlatformException(code: 'CACHE_CLEAR_FAILED');
          await _refreshCache();
          break;
        case 'logout':
          final confirmed = await showDialog<bool>(
            context: context,
            builder: (context) => AlertDialog(
              title: const Text('退出登录'),
              content: const Text('确认退出当前账号？'),
              actions: [
                TextButton(onPressed: () => Navigator.pop(context, false), child: const Text('取消')),
                TextButton(onPressed: () => Navigator.pop(context, true), child: const Text('退出')),
              ],
            ),
          );
          if (confirmed == true) {
            await Login.signOut();
            SmartDialog.showToast('已退出登录');
            Get.offAll(const HomePage());
            return null;
          }
          break;
        default: throw PlatformException(code: 'UNKNOWN_ACTION');
      }
      return mounted ? _snapshot() : null;
    }
    throw MissingPluginException('Unsupported native settings call');
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    _refreshNative();
  }

  @override
  void dispose() {
    _disposed = true;
    _channel?.setMethodCallHandler(null);
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    if (!Platform.isAndroid) return const SettingPage();
    return Scaffold(
      body: AndroidView(
        viewType: 'vvex/coui_settings',
        creationParams: _snapshot(),
        creationParamsCodec: const StandardMessageCodec(),
        onPlatformViewCreated: (id) {
          if (!mounted) return;
          _channel = MethodChannel('vvex/coui_settings/$id');
          _channel!.setMethodCallHandler(_handleCall);
          _refreshNative();
        },
      ),
    );
  }
}
