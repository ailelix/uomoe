// ignore_for_file: deprecated_member_use

// ignore: unused_import
import 'package:intl/intl.dart' as intl;

import 'app_localizations.dart';

// ignore_for_file: type=lint

/// The translations for Chinese (`zh`).
class AppLocalizationsZh extends AppLocalizations {
  AppLocalizationsZh([String locale = 'zh']) : super(locale);

  @override
  String get appTitle => 'uomoe';

  @override
  String get navTodo => '待办';

  @override
  String get navCourses => '课程';

  @override
  String get navMessages => '消息';

  @override
  String get navSettings => '设置';

  @override
  String get retry => '重试';

  @override
  String get needsLoginBannerTitle => 'Canvas 登录已过期';

  @override
  String get needsLoginBannerAction => '重新登录';

  @override
  String get errorNeedsLogin => '登录已过期，请重新登录。';

  @override
  String get errorOffline => '无网络连接，请检查网络后重试。';

  @override
  String errorServerRejected(int statusCode) {
    return '服务器拒绝了此请求（$statusCode）。';
  }

  @override
  String get errorServiceFailure => '服务暂时不可用，请稍后再试。';

  @override
  String get errorUnknown => '出了点问题，请重试。';

  @override
  String get offlineLabel => '离线';

  @override
  String offlineUpdatedAt(String timeAgo) {
    return '离线 · 更新于 $timeAgo';
  }

  @override
  String get relativeTimeJustNow => '刚刚';

  @override
  String relativeTimeMinutesAgo(int count) {
    return '$count 分钟前';
  }

  @override
  String relativeTimeHoursAgo(int count) {
    return '$count 小时前';
  }

  @override
  String relativeTimeDaysAgo(int count) {
    return '$count 天前';
  }

  @override
  String get placeholderComingSoon => '即将推出';

  @override
  String get routeDisclaimer => '免责声明';

  @override
  String get routeCanvasLogin => '登录 Canvas';

  @override
  String get routeFeatures => '可选功能';

  @override
  String get routeCourseDetail => '课程详情';

  @override
  String get routeModules => '模块';

  @override
  String get routeAssignments => '作业';

  @override
  String get routeAssignmentDetail => '作业详情';

  @override
  String get routeSubmissions => '提交记录';

  @override
  String get routeSubmitAssignment => '提交作业';

  @override
  String get routeDiscussions => '讨论';

  @override
  String get routeDiscussionDetail => '讨论详情';

  @override
  String get routeAnnouncements => '公告';

  @override
  String get routeAnnouncementDetail => '公告详情';

  @override
  String get routePages => '页面';

  @override
  String get routePageDetail => '页面详情';

  @override
  String get routeFiles => '文件';

  @override
  String get routeGrades => '成绩';

  @override
  String get routeSyllabus => '教学大纲';

  @override
  String get routeCourseTab => '课程栏目';

  @override
  String get routeConversation => '会话';

  @override
  String get routeComposeMessage => '新建私信';

  @override
  String get routeManageCourses => '管理课程';

  @override
  String get routeDownloads => '已下载文件';

  @override
  String get routeAbout => '关于';

  @override
  String get routeFilePreview => '文件预览';

  @override
  String get routeWeb => '网页';
}
