import 'dart:async';
import 'package:flutter_v2ex/utils/topic_statistics.dart';
import 'dart:convert';
import 'package:dio/dio.dart';
import 'package:html/parser.dart';
import 'package:html/dom.dart' as dom;
import 'package:flutter/material.dart';
import 'package:flutter_v2ex/http/init.dart';
import 'package:flutter_v2ex/utils/utils.dart';
import 'package:flutter_v2ex/utils/string.dart'; // 常量
import 'package:flutter_v2ex/utils/reply_reference.dart';
import 'package:flutter_v2ex/utils/storage.dart'; // 本地存储
// import 'package:dio_http_cache/dio_http_cache.dart'; // dio缓存
import 'package:flutter_v2ex/models/web/item_tab_topic.dart';
import 'package:flutter_smart_dialog/flutter_smart_dialog.dart'; // 弹窗
import 'package:flutter_v2ex/models/web/model_topic_detail.dart'; // 主题详情
import 'package:flutter_v2ex/models/web/item_topic_reply.dart'; // 主题回复
import 'package:flutter_v2ex/models/web/item_topic_subtle.dart'; // 主题附言

class TopicWebApi {
  // 获取帖子详情及下面的评论信息
  static Future<TopicDetailModel> getTopicDetail(String topicId, int p,
      {bool silent = false}) async {
    TopicDetailModel detailModel = TopicDetailModel();
    List<TopicSubtleItem> subtleList = []; // 附言
    List<ReplyItem> replies = [];
    var response = await Request().get(
      "/t/$topicId",
      data: {'p': p},
      // cacheOptions:
      //     buildCacheOptions(const Duration(days: 4), forceRefresh: true),
      extra: {'ua': 'pc', 'silentError': silent, 'resType': ResponseType.plain},
    );
    // V2EX may return a verification page or a non-topic HTML document.
    // Fail explicitly instead of dereferencing absent topic DOM elements.
    if (response.data is! String) {
      throw const FormatException('帖子响应格式异常：服务器未返回 HTML');
    }
    final html = response.data as String;
    var document = parse(html);
    final challenge = response.headers.value('cf-mitigated');
    if (challenge?.toLowerCase() == 'challenge' ||
        (document.querySelector('#Wrapper') == null &&
            (html.contains('cf-challenge') ||
                html.contains('Just a moment') ||
                html.contains('challenge-platform')))) {
      throw const FormatException('V2EX 需要浏览器安全验证，无法解析帖子内容');
    }
    detailModel.topicId = topicId;

    final redirectedToLogin = response.realUri.path == '/signin' ||
        response.realUri.path == '/2fa';
    if (redirectedToLogin ||
        document.querySelector('#Main > div.box > div.message') != null) {
      SmartDialog.show(
        useSystem: true,
        animationType: SmartAnimationType.centerFade_otherSlide,
        builder: (BuildContext context) {
          return AlertDialog(
            title: const Text('权限不足'),
            content: const Text('登录后查看主题内容'),
            actions: [
              TextButton(
                  onPressed: (() =>
                      {SmartDialog.dismiss(), Navigator.pop(context)}),
                  child: const Text('返回上一页')),
              TextButton(
                  // TODO
                  onPressed: (() =>
                      {Navigator.of(context).pushNamed('/login')}),
                  child: const Text('去登录'))
            ],
          );
        },
      );
      detailModel.replyList = replies;
      detailModel.isAuth = true;
      return detailModel;
    }

    void updateOnceFromMenu() {
      final menuCells = document.querySelectorAll('#menu-body > div.cell');
      if (menuCells.isEmpty) {
        return;
      }
      final href = menuCells.last.querySelector('a')?.attributes['href'];
      if (href == null || !href.contains('once=')) {
        return;
      }
      final onceStr = href.split('once=').last;
      final onceValue = int.tryParse(onceStr);
      if (onceValue != null) {
        GStorage().setOnce(onceValue);
      }
    }

    updateOnceFromMenu();

    // Mobile and desktop V2EX layouts do not always share the same wrapper.
    // Locate the topic by its header rather than requiring #Wrapper.
    final wrapperEl = document.querySelector('#Wrapper');
    final wrapperContent = wrapperEl?.querySelector('div') ??
        document.querySelector('#Main') ??
        document.body;
    final topicHeader = document.querySelector('#Main .header h1') ??
        document.querySelector('.box .header h1') ??
        document.querySelector('#Main h1');
    dom.Element? mainBox = topicHeader;
    while (mainBox != null && !mainBox.classes.contains('box')) {
      mainBox = mainBox.parent;
    }
    mainBox ??= document.querySelector('#Main > div.box');
    if (mainBox == null) {
      final pageTitle = document.querySelector('title')?.text.trim() ?? '';
      final hasLogin = document.querySelector('form[action*="signin"]') != null;
      throw FormatException(hasLogin
          ? 'V2EX 返回登录页面，请登录后重试'
          : '无法识别帖子页面（HTTP ${response.statusCode}，标题：${pageTitle.isEmpty ? "无" : pageTitle}）');
    }

    /// 标题、头像、昵称、发布时间、浏览量
    final headerEl = mainBox.querySelector('.header') ??
        topicHeader?.parent;
    if (headerEl == null) {
      throw const FormatException('帖子页面结构发生变化，未找到标题区域');
    }

    final dom.Element? innerEl = mainBox.querySelector('.inner');

    /// 头像
    detailModel.avatar =
        headerEl.querySelector('div.fr > a > img')?.attributes['src'] ?? '';

    /// 昵称
    detailModel.createdId = headerEl.querySelector('small > a')?.text ?? '';

    /// 节点id 和 节点名称
    final nodeAnchor = headerEl.querySelector('a[href^="/go/"]');
    detailModel.nodeId =
        (nodeAnchor?.attributes['href'] ?? '').replaceFirst('/go/', '');
    detailModel.nodeName = nodeAnchor?.text ?? '';

    ///  at 9 小时 26 分钟前，1608 次点击
    final timeText = headerEl.querySelector('small')?.text ?? '';
    final timeParts = timeText.split('at ');
    final pureStr = timeParts.length > 1 ? timeParts.last : timeText;
    List pureStrList = pureStr.split('·');
    detailModel.createdTime = pureStrList[0].replaceFirst(' +08:00', '');
    detailModel.visitorCount = TopicStatistics.visits(timeText)?.toString() ?? '';

    /// APPEND EIDT MOVE
    var opActionNode = headerEl.querySelector('small');
    if (opActionNode?.querySelector('a.op') != null) {
      var opNodes = opActionNode!.querySelectorAll('a.op');
      for (var i in opNodes) {
        if (i.text.contains('APPEND')) {
          detailModel.isAPPEND = true;
        }
        if (i.text.contains('EDIT')) {
          detailModel.isEDIT = true;
        }
        if (i.text.contains('MOVE')) {
          detailModel.isMOVE = true;
        }
      }
    }
    detailModel.topicTitle =
        (headerEl.querySelector('h1') ?? topicHeader)?.text ?? '';
    if (detailModel.topicTitle.isEmpty) {
      throw const FormatException('帖子标题解析失败，网站页面结构可能已变化');
    }

    // [email_protected] 转码回到正确的邮件字符串
    List<dom.Element> aRootNode =
        document.querySelectorAll("a[class='__cf_email__']");
    List<dom.Element> bRootNode =
        document.querySelectorAll("span[class='__cf_email__']");
    var emailNode = aRootNode.isNotEmpty
        ? aRootNode
        : bRootNode.isNotEmpty
            ? bRootNode
            : [];
    if (emailNode.isNotEmpty) {
      for (var aNode in emailNode) {
        String encodedCf = aNode.attributes["data-cfemail"].toString();
        var newEl = document.createElement('a');
        newEl.innerHtml = Utils.cfDecodeEmail(encodedCf);
        newEl.attributes['href'] = 'mailto:${Utils.cfDecodeEmail(encodedCf)}';
        aNode.replaceWith(newEl);
      }
    }

    // 判断是否有正文
    final dom.Element? contentDom =
        mainBox.querySelector('.topic_content') ??
        document.querySelector('#Main .topic_content') ??
        mainBox.querySelector('div.cell > div');
    if (contentDom != null) {
      detailModel.content = contentDom.text;
      detailModel.contentRendered = Utils.linkMatch(contentDom);
      var imgNodes = contentDom.querySelectorAll('img');
      if (imgNodes.isNotEmpty) {
        detailModel.imgCount += imgNodes.length;
        detailModel.imgList = [];
        for (var imgNode in imgNodes) {
          detailModel.imgList.add(Utils().imageUrl(imgNode.attributes['src']!));
        }
      }
    }

    // 附言
    List<dom.Element> appendNodes = mainBox.querySelectorAll("div.subtle");
    if (appendNodes.isNotEmpty) {
      for (var node in appendNodes) {
        TopicSubtleItem subtleItem = TopicSubtleItem();
        subtleItem.fade = node
            .querySelector('span.fade')!
            .text
            .replaceFirst(' +08:00', ''); // 时间（去除+ 08:00）;
        var topicContentDom = node.querySelector('div.topic_content')!;
        subtleItem.content = Utils.linkMatch(topicContentDom);
        var subImgNodes = topicContentDom.querySelectorAll('img');
        if (subImgNodes.isNotEmpty) {
          detailModel.imgCount += subImgNodes.length;
          for (var subImgNode in subImgNodes) {
            detailModel.imgList
                .add(Utils().imageUrl(subImgNode.attributes['src']!));
          }
        }
        subtleList.add(subtleItem);
      }
    }
    detailModel.subtleList = subtleList;

    /// 收藏、感谢、屏蔽区域 未登录为null
    var opElement = innerEl?.querySelector("div > a.op");
    if (opElement != null) {
      /// 收藏状态  isFavorite:true 已收藏
      String collect = opElement.attributes["href"]!;
      detailModel.isFavorite = collect.startsWith('/unfavorite');

      // once
      updateOnceFromMenu();

      /// 收藏人数
      var spanElement = innerEl?.querySelector("div > span");
      if (spanElement != null) {
        final regex = RegExp(r'(\d+)');
        final match = regex.firstMatch(spanElement.text);
        if (match != null) {
          detailModel.favoriteCount = int.parse(match.group(1)!);
        }
      }

      /// 是否感谢 isThank: true已感谢
      detailModel.isThank =
          innerEl?.querySelector("#topic_thank > span") != null;
    }

    /// 判断是否有评论
    if (document.querySelector('#no-comments-yet') == null) {
      /// 回复数 发布时间 评论
      dom.Element? replyBoxDom;

      /// tag标签判断：过滤掉分隔符
      final wrapperChildren = (wrapperContent ?? mainBox.parent ?? mainBox).children
          .where((element) => !(element.localName == 'div' &&
              (element.classes.contains('sep') ||
                  element.id.contains('topic-tip-box'))))
          .toList();
      // var isHasTag = wrapperChildren.length > 2 &&
      //     wrapperChildren[2].querySelector('a.tag') != null;

      // Prefer the actual reply box; a wrapper may also contain topic cells.
      replyBoxDom = document.querySelector('#Replies');
      if (replyBoxDom == null) {
        dom.Element? parent = document.querySelector('#Main .cell[id^="r_"]')?.parent;
        while (parent != null && !parent.classes.contains('box')) {
          parent = parent.parent;
        }
        replyBoxDom = parent;
      }
      if (replyBoxDom == null) {
        for (final element in wrapperChildren) {
          if (element.querySelector('div[id^="r_"].cell') != null) {
            replyBoxDom = element;
            break;
          }
        }
      }

      if (replyBoxDom != null) {
        final infoCells = replyBoxDom.querySelectorAll('div.cell')
            .where((cell) => !cell.id.startsWith('r_') &&
                cell.querySelector('.reply_content') == null);
        dom.Element? replyInfoCell;
        for (final cell in infoCells) {
          final count = TopicStatistics.replies(cell.text);
          if (count != null) {
            detailModel.replyCount = count;
            replyInfoCell = cell;
            break;
          }
        }
        replyInfoCell ??= replyBoxDom.querySelector('div.cell:not([id^="r_"])');
        if (replyInfoCell != null) {
          int? extractTotalPage(dom.Element? scope) {
            if (scope == null) {
              return null;
            }
            int? maxPage;
            final paginationNodes = scope.querySelectorAll(
                'a.page_normal, a.page_current, span.page_current');
            if (paginationNodes.isEmpty) {
              return null;
            }
            for (final element in paginationNodes) {
              final value = int.tryParse(element.text.trim());
              if (value == null) {
                continue;
              }
              if (maxPage == null || value > maxPage) {
                maxPage = value;
              }
            }
            return maxPage;
          }

          int? totalPageFromPagination = extractTotalPage(replyInfoCell);

          if (totalPageFromPagination == null) {
            final pageNodes = replyInfoCell.querySelectorAll('div.fr.fade');
            if (pageNodes.isNotEmpty) {
              totalPageFromPagination = extractTotalPage(pageNodes.last);
            }
          }

          if (totalPageFromPagination != null) {
            detailModel.totalPage = totalPageFromPagination;
          }
        }

        if (detailModel.totalPage == 1 && detailModel.replyCount > 100) {
          detailModel.totalPage = ((detailModel.replyCount - 1) ~/ 100) + 1;
        }

        /// 回复楼层
        /// first td user avatar
        /// third td main content
        List<dom.Element> rootNode =
            replyBoxDom.querySelectorAll('div[id^="r_"].cell');
        var replyTrQuery = 'table > tbody > tr';
        for (var aNode in rootNode) {
          ReplyItem replyItem = ReplyItem();
          final replyItemEl = aNode.querySelector(replyTrQuery);
          final mainContentEl =
              replyItemEl?.querySelector('td:nth-child(5)') ?? aNode;
          final contentDom = mainContentEl.querySelector('.reply_content');
          if (contentDom == null) continue;

          final avatarEl = aNode.querySelector('img.avatar') ??
              aNode.querySelector('.avatar') ??
              replyItemEl?.querySelector('td:nth-child(1) img');
          replyItem.avatar = Uri.encodeFull(
              avatarEl?.attributes['src'] ?? '');
          replyItem.userName = avatarEl?.attributes['alt'] ??
              mainContentEl.querySelector('strong a')?.text ?? '';
          final badges = mainContentEl.querySelectorAll('.badge');
          replyItem.isMod = badges.any((badge) =>
              badge.text.trim().toUpperCase() == 'MOD');
          replyItem.isOwner = badges.any((badge) =>
              badge.text.trim().toUpperCase() == 'OP');

          replyItem.lastReplyTime =
              (mainContentEl.querySelector('.ago')?.text ??
                  mainContentEl.querySelector('span.fade.small')?.text ??
                  '').replaceFirst(' +08:00', '');
          if (replyItem.lastReplyTime.contains('via')) {
            final parts = replyItem.lastReplyTime.split('via');
            replyItem.lastReplyTime = parts.first.trim();
            replyItem.platform = parts.last.trim();
          }

          final thanksText =
              mainContentEl.querySelector('.small.fade')?.text ?? '';
          replyItem.favorites =
              int.tryParse(RegExp(r'\d+').firstMatch(thanksText)?.group(0) ?? '') ?? 0;
          replyItem.favoritesStatus =
              mainContentEl.querySelector('.thanked') != null;
          replyItem.floorNumber = int.tryParse(
              mainContentEl.querySelector('.no')?.text ??
              mainContentEl.querySelector('div.fr > span')?.text ?? '') ?? 0;
          replyItem.contentRendered = Utils.linkMatch(contentDom);
          replyItem.content = contentDom.text;
          replyItem.replyToFloorNumber = ReplyReference.extractFloor(
                  replyItem.content, currentFloor: replyItem.floorNumber) ??
              0;
          for (final img in contentDom.querySelectorAll('img')) {
            final src = img.attributes['src'];
            if (src != null) replyItem.imgList.add(Utils().imageUrl(src));
          }
          for (final link in contentDom.querySelectorAll('a')) {
            if ((link.attributes['href'] ?? '').startsWith('/member/')) {
              replyItem.replyMemberList.add(link.text);
            }
          }
          replyItem.replyId =
              (aNode.attributes['id'] ?? '').replaceFirst('r_', '');
          replies.add(replyItem);
        }
      }
    }
    for (final reply in replies) {
      if (reply.floorNumber > detailModel.replyCount) {
        detailModel.replyCount = reply.floorNumber;
      }
    }
    if (detailModel.replyCount < replies.length) {
      detailModel.replyCount = replies.length;
    }
    final minimumPages = ((detailModel.replyCount - 1) ~/ 100) + 1;
    if (minimumPages > detailModel.totalPage) detailModel.totalPage = minimumPages;
    detailModel.replyList = replies;
    return detailModel;
  }

  // 感谢主题
  static Future thankTopic(String topicId) async {
    int once = GStorage().getOnce();
    SmartDialog.showLoading(msg: '表示感谢ing');
    try {
      var response = await Request().post("/thank/topic/$topicId?once=$once");
      // ua mob
      var data = jsonDecode(response.toString());
      SmartDialog.dismiss();
      bool responseStatus = data['success'];
      if (responseStatus) {
        SmartDialog.showToast('操作成功');
      } else {
        SmartDialog.showToast(data['message']);
      }
      if (data['once'] != null) {
        int onceR = data['once'];
        GStorage().setOnce(onceR);
      }
      // 操作成功
      return responseStatus;
    } on DioException catch (e) {
      SmartDialog.dismiss();
      SmartDialog.showToast(e.message!);
    }
  }

  // 收藏主题
  static Future<bool> favoriteTopic(bool isFavorite, String topicId) async {
    int once = GStorage().getOnce();
    SmartDialog.showLoading(msg: isFavorite ? '取消中...' : '收藏中...');
    String url = isFavorite
        ? ("/unfavorite/topic/$topicId?once=$once")
        : ("/favorite/topic/$topicId?once=$once");
    var response = await Request().get(url, extra: {'ua': 'mob'});
    SmartDialog.dismiss();
    // 返回的pc端ua
    if (response.statusCode == 200 || response.statusCode == 302) {
      if (response.statusCode == 200) {
        var document = parse(response.data);
        var menuBodyNode = document
            .querySelector("div[id='Top'] > div > div.site-nav > div.tools");
        var loginOutNode = menuBodyNode!.querySelectorAll('a').last;
        var loginOutHref = loginOutNode.attributes['onclick']!;
        RegExp regExp = RegExp(r'\d{3,}');
        Iterable<Match> matches = regExp.allMatches(loginOutHref);
        for (Match m in matches) {
          GStorage().setOnce(int.parse(m.group(0)!));
        }
      }
      // 操作成功
      return true;
    }
    return false;
  }

  // 举报主题
  static Future<bool> onReportTopic(String topicId) async {
    SmartDialog.showLoading();
    int once = GStorage().getOnce();
    Response response;
    response =
        await Request().get('/report/topic/$topicId', data: {'once': once});
    SmartDialog.dismiss();
    if (response.statusCode == 200) {
      // 操作成功
      return true;
    } else {
      return false;
    }
  }

  // 屏蔽主题 完成后返回上一页
  static Future<bool> onIgnoreTopic(String topicId) async {
    SmartDialog.showLoading();
    int once = GStorage().getOnce();
    Response response;
    response =
        await Request().get('/ignore/topic/$topicId', data: {'once': once});
    SmartDialog.dismiss();
    if (response.statusCode == 200) {
      // 操作成功
      return true;
    } else {
      return false;
    }
  }

  // 历史浏览主题
  static Future<List<TabTopicItem>> getTopicsHistory() async {
    var topics = <TabTopicItem>[];
    Response response;
    try {
      response = await Request().get(
        '/',
        extra: {'ua': 'pc'},
      );
    } catch (err) {
      rethrow;
    }
    var document = parse(response.data);
    var historyDom = document.body!.querySelector('div[id="my-recent-topics"]');
    if (historyDom != null) {
      var topicNodes =
          historyDom.querySelectorAll('div.cell:not(.flex-one-row)');
      if (topicNodes.isNotEmpty) {
        for (var aNode in topicNodes) {
          var item = TabTopicItem();
          item.memberId = aNode.querySelector('img')!.attributes['alt']!;
          item.avatar = aNode.querySelector('img')!.attributes['src']!;
          item.topicId = aNode
              .querySelectorAll('a')
              .last
              .attributes['href']!
              .replaceAll(RegExp(r'\D'), '');
          item.topicTitle = aNode.querySelectorAll('a').last.text;
          topics.add(item);
        }
      }
    }
    return topics;
  }

  // 回复主题
  static Future<String> onSubmitReplyTopic(
      String topicId, String replyContent, int totalPage) async {
    SmartDialog.showLoading(msg: '回复中...');
    int once = GStorage().getOnce();
    Options options = Options();
    options.contentType = Headers.formUrlEncodedContentType;
    options.headers = {
      // 'content-type': 'application/x-www-form-urlencoded',
      'refer': '${Strings.v2exHost}/t/$topicId',
      'origin': Strings.v2exHost
    };
    FormData formData =
        FormData.fromMap({'once': once, 'content': replyContent});
    Response response;
    response = await Request().post('/t/$topicId',
        data: formData, extra: {'ua': 'mob'}, options: options);
    SmartDialog.dismiss();
    var bodyDom = parse(response.data).body;
    if (response.statusCode == 302) {
      SmartDialog.showToast('回复成功');
      // 获取最后一页最近一条
      SmartDialog.showLoading(msg: '获取最新回复');
      var replyDetail = await getTopicDetail(topicId, totalPage + 1);
      var lastReply = replyDetail.replyList.reversed.firstWhere(
          (item) => item.userName == GStorage().getUserInfo()['userName']);
      SmartDialog.dismiss();
      GStorage().setReplyItem(lastReply);
      return 'true';
    } else if (response.statusCode == 200) {
      String responseText = '回复失败了';
      var contentDom = bodyDom!.querySelector('#Main');
      if (contentDom!.querySelector('div.problem') != null) {
        responseText = contentDom.querySelector('div.problem')!.text;
      }
      return responseText;
    } else {
      SmartDialog.dismiss();
      return 'false';
    }
  }
}
