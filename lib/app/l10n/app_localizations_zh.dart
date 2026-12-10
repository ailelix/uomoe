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
  String get navBooking => '预订';

  @override
  String get retry => '重试';

  @override
  String get refresh => '刷新';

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

  @override
  String get cancel => '取消';

  @override
  String get disclaimerAgreeCheckbox => '我已阅读并同意';

  @override
  String get onboardingContinue => '继续';

  @override
  String get onboardingFinish => '完成';

  @override
  String get canvasLoginTitle => '登录 Canvas';

  @override
  String get canvasLoginDescription => '使用你的曼彻斯特大学账号登录，以查看待办、课程、作业和消息。';

  @override
  String get canvasLoginButton => '登录 Canvas';

  @override
  String get canvasLoginInProgress => '正在登录…';

  @override
  String get canvasLoginCancelled => '已取消登录，请重试。';

  @override
  String get featuresDescription => '选择你希望开启的可选功能，之后随时可以在设置中更改。';

  @override
  String get featuresEmpty => '当前没有可用的可选功能。';

  @override
  String get optionalResourceBookerTitle => 'Resource Booker';

  @override
  String get optionalResourceBookerDescription => '用平面图和实时空闲情况预订自习室和教室。';

  @override
  String get bookingNeedsLoginTitle => 'Resource Booker 会话已过期';

  @override
  String get bookingToday => '今天';

  @override
  String get bookingLegendFree => '空闲';

  @override
  String get bookingLegendBusy => '已被预订';

  @override
  String get bookingLegendMine => '我的预订';

  @override
  String get bookingMapReset => '显示整层';

  @override
  String get bookingMyBookings => '我的预订';

  @override
  String get bookingTypeUnavailable => '此预订类型当前不可用。';

  @override
  String get bookingOtherRooms => '其他房间';

  @override
  String get bookingNoResources => '此预订类型暂无可预订房间。';

  @override
  String get bookingLoadFailed => '加载失败';

  @override
  String bookingCapacity(int count) {
    return '$count 人';
  }

  @override
  String bookingRoomFreeCount(int free, int total) {
    return '$free/$total 间空闲';
  }

  @override
  String get bookingLocation => '位置';

  @override
  String get bookingFloor => '楼层';

  @override
  String get bookingConfirmTitle => '确认预订';

  @override
  String get bookingDefaultTitle => 'Study';

  @override
  String get bookingTitleLabel => '标题';

  @override
  String get bookingTitleRequired => '请输入预订标题';

  @override
  String get bookingInfoTitle => '预订须知';

  @override
  String get bookingSubmit => '预订';

  @override
  String get bookingSlotTaken => '这段时间刚被订走了，请选择其他时间。';

  @override
  String get bookingGenericError => '无法创建预订，请重试。';

  @override
  String get bookingFormLoadFailed => '无法加载预订表单。';

  @override
  String get bookingWarningsTitle => '预订提示';

  @override
  String get bookingWarningsBody => '服务端返回了以下提示，仍要继续吗？';

  @override
  String get bookingWarningsContinue => '继续';

  @override
  String get bookingWebFallbackTitle => '请在网页上填写此表单';

  @override
  String get bookingWebFallbackBody =>
      '此预订类型的表单包含 App 无法显示的字段。请在浏览器中打开 Resource Booker 完成预订。';

  @override
  String get bookingOpenInWeb => '在浏览器中打开';

  @override
  String bookingFieldRequired(String field) {
    return '请填写$field';
  }

  @override
  String bookingFieldRange(String field, String min, String max) {
    return '$field 必须在 $min 到 $max 之间';
  }

  @override
  String bookingFieldInvalid(String field) {
    return '$field 无效';
  }

  @override
  String get bookingDateLabel => '日期';

  @override
  String get bookingTimeLabel => '时间段';

  @override
  String get bookingCapacityLabel => '容量';

  @override
  String get bookingRoomLabel => '房间';

  @override
  String get bookingNoBookings => '暂无即将到来的预订';

  @override
  String get bookingCancelTitle => '取消预订？';

  @override
  String get bookingCancelBody => '此操作将取消该预订。';

  @override
  String get bookingCancelReason => '理由（选填）';

  @override
  String get bookingCancelConfirm => '取消预订';

  @override
  String get bookingKeep => '保留';

  @override
  String get bookingCancelFailed => '无法取消预订，请重试。';

  @override
  String get bookingCancelled => '预订已取消';

  @override
  String get settingsSectionAccount => '账号';

  @override
  String get settingsAccountCanvas => 'Canvas';

  @override
  String get settingsAccountResourceBooker => 'Resource Booker';

  @override
  String get settingsRememberPassword => '记住密码';

  @override
  String get settingsRememberPasswordHint => '在本设备保存 Resource Booker 密码以便自动登录。';

  @override
  String get settingsRememberPasswordTitle => '记住密码';

  @override
  String get settingsRememberPasswordRisk =>
      '密码会保存在本设备的安全存储中。任何能使用此设备的人都可能用它登录 Resource Booker。如果与他人共用设备，请关闭此选项。';

  @override
  String get settingsUsername => '用户名';

  @override
  String get settingsPassword => '密码';

  @override
  String get settingsSignIn => '登录';

  @override
  String get settingsAccountSignedIn => '已登录';

  @override
  String get settingsAccountSessionExpired => '登录已过期';

  @override
  String get settingsAccountSignedOut => '未登录';

  @override
  String get settingsRbEnable => '启用预订';

  @override
  String get settingsRbOff => '未开启';

  @override
  String get settingsRbSignOutHint => '同时清除保存的密码';

  @override
  String get settingsRbSignOutConfirmTitle => '退出 Resource Booker？';

  @override
  String get settingsRbSignOutConfirmBody =>
      '退出后需要重新登录才能预订，保存的密码也会被清除。预订标签会保留，可以在上方关闭。';

  @override
  String get settingsSignOut => '退出登录';

  @override
  String get settingsSignOutConfirmTitle => '退出 Canvas 账号？';

  @override
  String get settingsSignOutConfirmBody =>
      '退出后需要重新登录才能使用 uomoe，本机缓存的 Canvas 数据将被清除。';

  @override
  String get settingsSectionFeatures => '可选功能';

  @override
  String get settingsSectionCourses => '课程';

  @override
  String get settingsSectionMessages => '消息';

  @override
  String get settingsMessagesTimelineTitle => '时间线视图';

  @override
  String get settingsMessagesTimelineSubtitle => '将私信和公告按时间顺序合并显示';

  @override
  String get settingsSectionAppearance => '外观';

  @override
  String get settingsThemeTitle => '主题';

  @override
  String get settingsThemeSystem => '跟随系统';

  @override
  String get settingsThemeLight => '浅色';

  @override
  String get settingsThemeDark => '深色';

  @override
  String get settingsFontTitle => '字体';

  @override
  String get settingsFontNotoSans => 'Noto Sans';

  @override
  String get settingsFontSystem => '系统默认';

  @override
  String get settingsReduceMotionTitle => '减少动画';

  @override
  String get settingsReduceMotionSubtitle => '简化页面过渡动画，并关闭按钮形变';

  @override
  String get settingsTextSizeTitle => '字号';

  @override
  String get settingsTextSizeSample => '曼彻斯特大学 Canvas 课程与待办示例文字。12345';

  @override
  String get settingsUiScaleTitle => 'UI 缩放';

  @override
  String get settingsUiScaleSubtitle => '整体等比缩放按钮、间距、图标和文字，松手后生效。';

  @override
  String get settingsSeedColorTitle => '主题色';

  @override
  String get settingsSeedColorUomPurple => '曼大紫';

  @override
  String get settingsSeedColorBlue => '蓝';

  @override
  String get settingsSeedColorTeal => '青';

  @override
  String get settingsSeedColorGreen => '绿';

  @override
  String get settingsSeedColorOrange => '橙';

  @override
  String get settingsSeedColorRed => '红';

  @override
  String get settingsSeedColorPink => '粉';

  @override
  String get settingsSeedColorMono => '黑白';

  @override
  String get settingsSeedColorDynamic => '跟随壁纸';

  @override
  String get settingsLanguageTitle => '语言';

  @override
  String get settingsLanguageSystem => '跟随系统';

  @override
  String get settingsLanguageEn => 'English';

  @override
  String get settingsLanguageZh => '中文';

  @override
  String get settingsSectionStorage => '存储';

  @override
  String get settingsSectionAbout => '关于';

  @override
  String get settingsVersion => '版本号';

  @override
  String get settingsLicenses => '开源许可';

  @override
  String get aboutSourceCode => '源代码';

  @override
  String get aboutDevelopers => '开发者';

  @override
  String get aboutDescription => '个人制作的开源第三方曼彻斯特大学助手应用。';

  @override
  String get close => '关闭';

  @override
  String get openInBrowser => '在网页中打开';

  @override
  String get openLink => '打开链接';

  @override
  String get codeBlockCopy => '复制代码';

  @override
  String get codeBlockCopied => '已复制到剪贴板';

  @override
  String get webRefresh => '刷新';

  @override
  String get webOpenedInSeparateWindow => '已在独立窗口中打开';

  @override
  String get errorOpenLink => '无法打开链接。';

  @override
  String get todoShowCompleted => '显示已完成';

  @override
  String get todoEmpty => '暂无待办事项';

  @override
  String get todoGroupOverdue => '已逾期';

  @override
  String get todoGroupToday => '今天';

  @override
  String get todoGroupTomorrow => '明天';

  @override
  String get todoGroupThisWeek => '本周';

  @override
  String get todoGroupLater => '更晚';

  @override
  String todoGroupWithCount(String group, int count) {
    return '$group · $count';
  }

  @override
  String get todoMarkedComplete => '已完成';

  @override
  String get todoMarkedIncomplete => '已标记为未完成';

  @override
  String get todoUndo => '撤销';

  @override
  String get coursesLayoutList => '列表';

  @override
  String get coursesLayoutCard => '卡片';

  @override
  String get coursesEmpty => '暂无课程';

  @override
  String get coursesAllHidden => '所有课程均已隐藏，可在「管理课程」中重新勾选显示。';

  @override
  String get manageCoursesRestoreDefaults => '恢复默认';

  @override
  String get manageCoursesRestoreConfirmTitle => '恢复默认课程显示？';

  @override
  String get manageCoursesRestoreConfirmBody =>
      '这将清除你自定义的课程显示与排序设置，重新跟随 Canvas 收藏。';

  @override
  String get manageCoursesDragHint => '拖动以排序';

  @override
  String get courseTabsEmpty => '暂无可用课程栏目';

  @override
  String get courseTabExternalHint => '该栏目将在网页视图中打开。';

  @override
  String get modulesEmpty => '暂无模块';

  @override
  String modulesUnlocksAt(String date) {
    return '$date 解锁';
  }

  @override
  String modulesRequires(String modules) {
    return '需先完成：$modules';
  }

  @override
  String get modulesItemCompleted => '已完成';

  @override
  String get modulesItemRequired => '需完成';

  @override
  String get modulesItemMustView => '需查看';

  @override
  String get modulesItemMustSubmit => '需提交';

  @override
  String get modulesItemMustContribute => '需参与';

  @override
  String modulesItemMinScore(String score) {
    return '需达到 $score 分';
  }

  @override
  String get modulesItemMustMarkDone => '需标记完成';

  @override
  String get modulesItemLockedSequence => '需先完成前置条目';

  @override
  String get modulesItemLocked => '已锁定';

  @override
  String modulesItemPoints(String points) {
    return '$points 分';
  }

  @override
  String modulesItemDue(String date) {
    return '截止 $date';
  }

  @override
  String get modulesSequencePrevious => '上一项';

  @override
  String get modulesSequenceNext => '下一项';

  @override
  String get pagesEmpty => '暂无页面';

  @override
  String get pagesFrontPageBadge => '首页';

  @override
  String get pageFrontPageEmpty => '该课程未设置首页。';

  @override
  String get pageEmptyBody => '该页面暂无内容。';

  @override
  String pageUpdatedAt(String date) {
    return '更新于 $date';
  }

  @override
  String get syllabusEmpty => '暂无教学大纲';

  @override
  String get announcementsEmpty => '暂无公告';

  @override
  String get announcementEmptyBody => '该公告暂无内容。';

  @override
  String get assignmentStatusNotSubmitted => '未提交';

  @override
  String get assignmentStatusSubmitted => '已提交';

  @override
  String get assignmentStatusLate => '迟交';

  @override
  String get assignmentStatusMissing => '缺交';

  @override
  String get assignmentStatusGraded => '已评分';

  @override
  String get assignmentStatusExcused => '免交';

  @override
  String get assignmentsEmpty => '暂无作业';

  @override
  String get assignmentsGroupUpcoming => '即将截止';

  @override
  String get assignmentsGroupPast => '已过期';

  @override
  String get assignmentsGroupNoDueDate => '无截止日期';

  @override
  String assignmentDueAt(String date) {
    return '截止 $date';
  }

  @override
  String get assignmentNoDueDate => '无截止日期';

  @override
  String assignmentPoints(String points) {
    return '$points 分';
  }

  @override
  String get assignmentNotGraded => '不计分';

  @override
  String get assignmentGradeCardTitle => '成绩';

  @override
  String assignmentScoreOutOf(String score, String possible) {
    return '$score / $possible';
  }

  @override
  String get assignmentLatestComment => '最新评语';

  @override
  String get assignmentViewSubmissions => '查看提交记录';

  @override
  String get assignmentNoDescription => '暂无作业说明。';

  @override
  String get assignmentSubmitAction => '提交作业';

  @override
  String get assignmentOpenQuizAction => '打开测验';

  @override
  String get assignmentOpenToolAction => '打开工具';

  @override
  String get assignmentNoOnlineSubmission => '无需在线提交';

  @override
  String get submissionsEmpty => '暂无提交记录';

  @override
  String get submissionsAttemptsSection => '提交记录';

  @override
  String get submissionsCommentsSection => '评语';

  @override
  String get submissionsCommentsEmpty => '暂无评语';

  @override
  String submissionAttemptNumber(int number) {
    return '第 $number 次提交';
  }

  @override
  String get submissionAttemptUnnumbered => '提交';

  @override
  String submissionSubmittedAt(String date) {
    return '提交于 $date';
  }

  @override
  String get submissionNotSubmitted => '未提交';

  @override
  String get submissionPendingGrade => '暂未评分';

  @override
  String get submissionCommentUnknownAuthor => '未知用户';

  @override
  String get submitMethodLabel => '提交方式';

  @override
  String get submitTypeUpload => '上传文件';

  @override
  String get submitTypeText => '文本输入';

  @override
  String get submitTypeUrl => '网址';

  @override
  String get submitTypeOpenTool => '外部工具';

  @override
  String get submitPickFiles => '选择文件';

  @override
  String get submitAddMoreFiles => '继续添加文件';

  @override
  String get submitNoFilesSelected => '尚未选择文件';

  @override
  String submitAllowedExtensions(String extensions) {
    return '允许的文件类型：$extensions';
  }

  @override
  String get submitRemoveFile => '移除文件';

  @override
  String get submitFileWaiting => '等待上传…';

  @override
  String get submitFileUploading => '正在上传…';

  @override
  String get submitFileUploaded => '已上传';

  @override
  String get submitTextLabel => '输入内容';

  @override
  String get submitTextHint => '在此输入作业内容…';

  @override
  String get submitTextRequired => '请先输入内容再提交。';

  @override
  String get submitUrlLabel => '网址';

  @override
  String get submitUrlHint => 'https://example.com';

  @override
  String get submitUrlInvalid => '请输入有效的 http:// 或 https:// 网址。';

  @override
  String get submitButton => '提交';

  @override
  String get submitSubmitting => '正在提交…';

  @override
  String get submitSuccess => '作业已提交';

  @override
  String get submitFileReadError => '无法读取所选文件。';

  @override
  String get discussionsEmpty => '暂无讨论';

  @override
  String get discussionNewAction => '新建讨论';

  @override
  String get discussionLoadMore => '加载更多';

  @override
  String get discussionPinned => '置顶';

  @override
  String get discussionLocked => '已锁定';

  @override
  String discussionRepliesCount(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count 条回复',
      zero: '暂无回复',
    );
    return '$_temp0';
  }

  @override
  String discussionUnreadCount(int count) {
    return '$count 条未读';
  }

  @override
  String discussionLastReplyAt(String date) {
    return '最新回复 $date';
  }

  @override
  String get discussionEmptyBody => '暂无内容。';

  @override
  String get discussionRepliesHeader => '回复';

  @override
  String get discussionRepliesEmpty => '暂无回复';

  @override
  String get discussionDeletedReply => '已删除的回复';

  @override
  String discussionReplyingTo(String name) {
    return '回复 $name';
  }

  @override
  String get discussionUnknownAuthor => '未知用户';

  @override
  String get discussionReplyAction => '回复';

  @override
  String get discussionReplyToTopicAction => '回复主题';

  @override
  String get discussionReplyHint => '写下回复…';

  @override
  String get discussionReplySend => '发送';

  @override
  String get discussionReplyPosted => '回复已发送';

  @override
  String get discussionReplyEmptyError => '请输入回复内容。';

  @override
  String get discussionLockedBanner => '此讨论已锁定，无法回复。';

  @override
  String get discussionAnonymousNotice =>
      'Canvas 不向 App 提供匿名讨论的回复。请在 Canvas 中打开此讨论以查看和回复。';

  @override
  String get discussionOpenInCanvas => '在 Canvas 中打开';

  @override
  String get discussionUnavailableBody => '无法在 App 内加载此讨论。请在 Canvas 中打开以继续。';

  @override
  String get discussionNewTitleLabel => '标题';

  @override
  String get discussionNewTitleHint => '输入讨论标题';

  @override
  String get discussionNewTitleRequired => '请输入标题。';

  @override
  String get discussionNewBodyLabel => '正文';

  @override
  String get discussionNewBodyHint => '输入讨论内容…';

  @override
  String get discussionPostAction => '发布';

  @override
  String get discussionPosting => '正在发布…';

  @override
  String get discussionCreated => '讨论已发布';

  @override
  String get gradesCurrentTotal => '当前总成绩';

  @override
  String get gradesHiddenByTeacher => '教师已隐藏';

  @override
  String get gradesNotAvailable => '暂无成绩';

  @override
  String get gradesStatusNotGraded => '未评分';

  @override
  String get filesUnavailableForCourse => '该课程未开放文件功能';

  @override
  String get filesFolderEmpty => '此文件夹为空';

  @override
  String filesFolderSubfoldersCount(int count) {
    return '$count 个文件夹';
  }

  @override
  String filesFolderFilesCount(int count) {
    return '$count 个文件';
  }

  @override
  String filesFolderFallbackName(int id) {
    return '文件夹 #$id';
  }

  @override
  String get filesDownloadedTooltip => '已下载';

  @override
  String get filesNotDownloadedTooltip => '未下载';

  @override
  String get filesLoadMore => '加载更多';

  @override
  String get filesDeleteLocalCopy => '删除本地副本';

  @override
  String get filesDeleteLocalConfirmTitle => '删除本地副本？';

  @override
  String filesDeleteLocalConfirmBody(String name) {
    return '要从本机删除「$name」的本地副本吗？之后可以随时重新下载。';
  }

  @override
  String get filesDeleteAction => '删除';

  @override
  String get filesDeletedLocalCopy => '已删除本地副本';

  @override
  String get filePreviewOpenWith => '用其他应用打开';

  @override
  String get filePreviewDownloading => '正在下载文件…';

  @override
  String get filePreviewLoadingPreview => '正在加载预览…';

  @override
  String get filePreviewOpenedExternallyTitle => '已使用外部应用打开';

  @override
  String get filePreviewOpenedExternallyBody => '此文件已下载并交由设备上的其他应用打开。';

  @override
  String get filePreviewOpenedInWebTitle => '已在网页预览中打开';

  @override
  String get filePreviewOpenedInWebBody => '此文档已在 Canvas 在线预览中打开。';

  @override
  String get filePreviewOpenAgain => '重新打开';

  @override
  String get filePreviewOpenOnCanvas => '在 Canvas 中打开';

  @override
  String get filePreviewMetadataUnavailable =>
      '无法从此链接直接获取文件信息，改为在 Canvas 网页中打开。';

  @override
  String get filePreviewCouldNotOpenExternally => '没有找到可以打开此文件的应用。';

  @override
  String get filePreviewPdfError => '无法渲染此 PDF 文件。';

  @override
  String get filePreviewImageError => '无法加载此图片。';

  @override
  String get downloadsEmpty => '暂无已下载文件';

  @override
  String downloadsTotalSize(String size) {
    return '共占用存储：$size';
  }

  @override
  String downloadsFileCount(int count) {
    return '$count 个文件';
  }

  @override
  String get downloadsDeleteAll => '全部删除';

  @override
  String get downloadsDeleteAllConfirmTitle => '删除全部已下载文件？';

  @override
  String downloadsDeleteAllConfirmBody(int count, String size) {
    return '这将从本机删除全部 $count 个已下载文件（共 $size）。';
  }

  @override
  String get downloadsDeletedAll => '已删除全部已下载文件';

  @override
  String get fileShowInFolder => '打开文件所在位置';

  @override
  String get fileShowInFolderFailed => '无法打开文件所在位置。';

  @override
  String get filePreviewUnsupportedTitle => '无法在应用内预览';

  @override
  String get filePreviewUnsupportedBody => '这种格式不能在应用内显示，可以用右上角的按钮打开或分享。';

  @override
  String get fileShare => '分享';

  @override
  String get fileOpenWithDefaultApp => '用默认应用打开';

  @override
  String get fileShareFailed => '无法打开或分享这个文件。';

  @override
  String get downloadsVideos => '视频';

  @override
  String get messagesSegmentInbox => '收件箱';

  @override
  String get messagesSegmentAnnouncements => '公告';

  @override
  String get messagesFilterInbox => '收件箱';

  @override
  String get messagesFilterUnread => '未读';

  @override
  String get messagesFilterSent => '已发送';

  @override
  String get messagesFilterLabel => '筛选';

  @override
  String get messagesNewAction => '新建私信';

  @override
  String get messagesInboxEmpty => '暂无私信';

  @override
  String get messagesUnreadEmpty => '暂无未读私信';

  @override
  String get messagesSentEmpty => '暂无已发送私信';

  @override
  String get messagesTimelineEmpty => '暂无私信或近期公告';

  @override
  String get messagesAnnouncementsEmpty => '最近 30 天暂无公告';

  @override
  String get messagesLoadMore => '加载更多';

  @override
  String get messagesNoSubject => '（无主题）';

  @override
  String get messagesUnknownAuthor => '未知用户';

  @override
  String get messagesSelectPrompt => '请选择一条私信或公告';

  @override
  String get messagesConversationEmpty => '该会话暂无消息';

  @override
  String get messagesAttachmentsLabel => '附件';

  @override
  String get messagesAttachFiles => '添加附件';

  @override
  String get messagesRemoveAttachment => '移除附件';

  @override
  String get messagesReplyHint => '写下回复…';

  @override
  String get messagesReplySend => '发送';

  @override
  String get messagesReplySent => '回复已发送';

  @override
  String get messagesComposeCourseLabel => '课程';

  @override
  String get messagesComposeCourseHint => '选择课程';

  @override
  String get messagesComposeNoCourses => '没有可发私信的可见课程。';

  @override
  String get messagesComposeRecipientsLabel => '收件人';

  @override
  String get messagesComposeRecipientSearchHint => '在课程内搜索收件人…';

  @override
  String get messagesComposeSelectCourseFirst => '请先选择课程再搜索收件人。';

  @override
  String get messagesComposeNoRecipientsFound => '未找到匹配的收件人';

  @override
  String get messagesComposeSubjectLabel => '主题';

  @override
  String get messagesComposeSubjectHint => '主题（选填）';

  @override
  String get messagesComposeBodyLabel => '正文';

  @override
  String get messagesComposeBodyHint => '输入私信内容…';

  @override
  String get messagesComposeSend => '发送';

  @override
  String get messagesComposeSending => '正在发送…';

  @override
  String get messagesComposeSent => '私信已发送';

  @override
  String get messagesFileReadError => '无法读取所选文件。';

  @override
  String get lectureRecording => '课程录像';

  @override
  String get studioVideo => 'Canvas Studio 视频';

  @override
  String get canvasVideo => 'Canvas 视频';

  @override
  String get videoOpenInBrowser => '在浏览器中打开';

  @override
  String get videoRetry => '重试';

  @override
  String get videoLoadFailed => '无法加载这个录像';

  @override
  String get videoCaptions => '字幕';

  @override
  String get videoSpeed => '倍速';

  @override
  String get videoFullscreen => '全屏';

  @override
  String get videoExitFullscreen => '退出全屏';

  @override
  String get videoDownload => '下载';

  @override
  String get videoCancelDownload => '取消下载';

  @override
  String get videoDownloaded => '已下载';

  @override
  String get videoDownloadFailed => '下载失败';

  @override
  String updateDialogTitle(String version) {
    return '发现新版本 $version';
  }

  @override
  String updateDialogCurrentVersion(String version) {
    return '当前版本 $version';
  }

  @override
  String get updateDialogNoNotes => '该版本暂未填写更新说明。';

  @override
  String get updateDialogAllReleases => '查看全部更新记录';

  @override
  String get updateSkipVersion => '此版本不再提醒';

  @override
  String get updateClose => '关闭';

  @override
  String get updateInstall => '更新';

  @override
  String get updateOpenDownloadPage => '前往下载';

  @override
  String updateDownloading(String received, String total) {
    return '正在下载 $received / $total';
  }

  @override
  String get updateVerifying => '正在校验文件…';

  @override
  String get updateNeedsPermission => '请在系统设置中允许安装未知应用，完成后返回本应用继续安装。';

  @override
  String get updateOpenSettings => '去设置';

  @override
  String get updateInstalling => '正在拉起安装程序…';

  @override
  String get updateInstallerLaunched => '已打开系统安装界面。如果取消了安装，可以重新打开。';

  @override
  String get updateReinstall => '重新安装';

  @override
  String get updateCancel => '取消';

  @override
  String get updateRetry => '重试';

  @override
  String get updateFailedNoAsset => '未找到适配当前设备架构的安装包。';

  @override
  String get updateFailedNetwork => '下载失败，请检查网络连接。';

  @override
  String get updateFailedChecksum => '安装包校验失败，无法安装。';

  @override
  String get updateFailedInstall => '无法拉起系统安装界面。';

  @override
  String get updateUpToDate => '已是最新版本';

  @override
  String get updateCheckFailed => '检查更新失败';

  @override
  String get settingsAutoCheckUpdates => '自动检查更新';

  @override
  String get aboutCheckForUpdates => '检查更新';

  @override
  String get aboutReleaseNotes => '更新说明';

  @override
  String get aboutReleaseNotesUnavailable => '无法加载更新说明';

  @override
  String notificationDueBody(String course, String duration) {
    return '$course · $duration后截止';
  }

  @override
  String notificationDueBodyNoCourse(String duration) {
    return '$duration后截止';
  }

  @override
  String notificationInboxBody(String course, String preview) {
    return '$course：$preview';
  }

  @override
  String get notificationNewMessage => '新私信';

  @override
  String get notificationSessionExpiredTitle => 'Canvas 登录已过期';

  @override
  String get notificationSessionExpiredBody => '打开 uomoe 重新登录';

  @override
  String get notificationChannelDue => '截止提醒';

  @override
  String get notificationChannelInbox => '私信';

  @override
  String get notificationChannelAnnouncements => '公告';

  @override
  String get notificationChannelAccount => '账号';

  @override
  String get dueLeadOneHour => '1 小时';

  @override
  String get dueLeadThreeHours => '3 小时';

  @override
  String get dueLeadOneDay => '1 天';

  @override
  String get dueLeadTwoDays => '2 天';

  @override
  String get settingsSectionNotifications => '通知';

  @override
  String get settingsNotificationsTitle => '通知';

  @override
  String get settingsNotifyDueTitle => '作业截止提醒';

  @override
  String get settingsDueLeadsTitle => '提前提醒';

  @override
  String get settingsDueLeadsOff => '不提醒';

  @override
  String get settingsDueLeadsSeparator => '、';

  @override
  String get settingsDueLeadsSave => '保存';

  @override
  String get settingsNotifyInboxTitle => '新私信';

  @override
  String get settingsNotifyAnnouncementsTitle => '新公告';

  @override
  String get settingsNotificationsDesktopHint => '仅在 uomoe 运行时通知';

  @override
  String get settingsNotificationsPermissionDenied => '通知权限被拒绝，请在系统设置中开启';
}
