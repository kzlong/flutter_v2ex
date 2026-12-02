import 'package:flutter/services.dart';
import 'package:flutter_v2ex/utils/storage.dart';

/// The native screen can access preferences only, never arbitrary storage keys.
class NativeSettingsPreferences {
  Map<String, dynamic> snapshot() {
    final storage = GStorage();
    return {
      'autoSign': storage.getAutoSign(),
      'linkOpenInApp': storage.getLinkOpenInApp(),
      'noticeOn': storage.getNoticeOn(),
      'sideslip': storage.getSideslip(),
      'expendAppBar': storage.getExpendAppBar(),
      'highlightOp': storage.getHighlightOp(),
      'replyTreeMode': storage.getReplyTreeMode(),
    };
  }

  Future<void> setBoolean(Object? key, Object? value) async {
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
  }
}
