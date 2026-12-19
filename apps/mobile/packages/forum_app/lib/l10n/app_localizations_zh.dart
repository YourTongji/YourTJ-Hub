// ignore: unused_import
import 'package:intl/intl.dart' as intl;
import 'app_localizations.dart';

// ignore_for_file: type=lint

/// The translations for Chinese (`zh`).
class AppLocalizationsZh extends AppLocalizations {
  AppLocalizationsZh([String locale = 'zh']) : super(locale);

  @override
  String get inboxMailBadge => '徽章';

  @override
  String get inboxMailRewards => '随信奖励';

  @override
  String get inboxMailUnsupported => '此版本暂不支持显示这部分内容。';

  @override
  String get agentRepliesDisabled => '作者已关闭机器人回复';

  @override
  String get agentRepliesHelp => '关闭后，本站的机器人账号不能在这里回复，已有回复不受影响。';

  @override
  String get campusCourseReviews => '课程评价';

  @override
  String get myCourseReviewsTitle => '我的课评';

  @override
  String get myCourseReviewsEmpty => '还没有发布课评，去课程目录看看吧。';

  @override
  String get myCourseReviewHidden => '这条评价已被隐藏，可在此删除。';

  @override
  String get myCourseReviewUnavailable => '课程暂不可访问，你仍可管理自己的评价。';

  @override
  String get myCourseReviewOpen => '查看详情';

  @override
  String get courseReviewNetworkError => '网络连接失败，请检查网络后重试，已保留你的评价。';

  @override
  String get courseReviewUnknownError => '评价未能保存，服务端没有提供具体原因，请稍后重试。';

  @override
  String get commonHideKeyboard => '收起键盘';

  @override
  String get appTitle => 'YourTJ';

  @override
  String get navHome => '首页';

  @override
  String get navHomeCompact => '首页';

  @override
  String get navNotificationsCompact => '通知';

  @override
  String get navMessagesCompact => '私信';

  @override
  String get navSearch => '搜索';

  @override
  String get navPublish => '发布';

  @override
  String get navMessages => '私信';

  @override
  String get navProfile => '我的';

  @override
  String get commonCancel => '取消';

  @override
  String get commonSave => '保存';

  @override
  String imageViewPosition(int index, int count) {
    return '查看图片 $index / $count';
  }

  @override
  String get imageSave => '保存图片';

  @override
  String get imageSaved => '图片已保存';

  @override
  String get imageSaveFailed => '图片保存失败，请稍后重试';

  @override
  String get imageUnavailable => '无法显示此图片';

  @override
  String get imageUnavailableNetwork => '网络受限，暂时无法加载图片';

  @override
  String get imageUnavailableFormat => '不支持的图片格式';

  @override
  String get imageRetry => '重试';

  @override
  String get imageOpenInBrowser => '在浏览器打开';

  @override
  String get imagePermissionDenied => '相册权限已拒绝，请前往系统设置开启权限。';

  @override
  String get announcementLabel => '公告';

  @override
  String get announcementCollapse => '折叠公告';

  @override
  String get announcementCollapseAction => '收起';

  @override
  String get announcementExpand => '展开公告';

  @override
  String announcementItem(int index) {
    return '第 $index 条公告';
  }

  @override
  String get commonLoading => '加载中…';

  @override
  String get tabPageLoading => '正在努力加载...';

  @override
  String get commonLoadMore => '加载更多';

  @override
  String get commonRetry => '重试';

  @override
  String get commonClose => '关闭';

  @override
  String get commonSend => '发送';

  @override
  String get commonSearch => '搜索';

  @override
  String get commonEdit => '编辑';

  @override
  String get commonCurrent => '当前';

  @override
  String get commonEmpty => '暂无内容';

  @override
  String get commonBack => '返回';

  @override
  String get commonBackToTop => '返回顶部';

  @override
  String get commonUseLightTheme => '切换浅色模式';

  @override
  String get commonUseDarkTheme => '切换深色模式';

  @override
  String get timeAgoJustNow => '刚刚';

  @override
  String timeAgoMinutes(int count) {
    return '$count 分钟前';
  }

  @override
  String timeAgoHours(int count) {
    return '$count 小时前';
  }

  @override
  String timeAgoDays(int count) {
    return '$count 天前';
  }

  @override
  String timeAgoWeeks(int count) {
    return '$count 周前';
  }

  @override
  String timeAgoMonths(int count) {
    return '$count 个月前';
  }

  @override
  String timeAgoYears(int count) {
    return '$count 年前';
  }

  @override
  String get authLoginTitle => '登录账号';

  @override
  String get authRegisterTitle => '创建新账号';

  @override
  String get authForgotTitle => '重置密码';

  @override
  String get authContinueAfterLogin => '登录后继续刚才的浏览或创作。';

  @override
  String get authSignInMethods => '其他登录方式';

  @override
  String get authMoreSignInMethods => '更多登录方式';

  @override
  String get authLoginSubtitle => '欢迎回来，继续你的讨论和创作。';

  @override
  String get authRegisterSubtitle => '创建账号，加入校园里的每一次讨论。';

  @override
  String get authForgotSubtitle => '输入邮箱，我们会发送一封重置密码邮件。';

  @override
  String get authUsernameOrEmail => '用户名或邮箱';

  @override
  String get authRegistrationUsernameRules =>
      '6–32 个字符，仅限英文字母、数字、下划线（_）和连字符（-）。';

  @override
  String get authRegistrationPasswordRules =>
      '6–64 个字符，须包含英文字母（A–Z／a–z）和数字（0–9），可混合其他字符。';

  @override
  String get authUsername => '用户名';

  @override
  String get authEmail => '邮箱';

  @override
  String get authPassword => '密码';

  @override
  String get authNewPassword => '新密码';

  @override
  String get authConfirmPassword => '确认密码';

  @override
  String get authShowPassword => '显示密码';

  @override
  String get authHidePassword => '隐藏密码';

  @override
  String get authCaptcha => '验证码';

  @override
  String get authForgotPassword => '忘记密码？';

  @override
  String get authCreateAccount => '创建账号';

  @override
  String get authSendResetEmail => '发送重置邮件';

  @override
  String get authBackToLogin => '返回登录';

  @override
  String get authTwoFactorTitle => '两步验证';

  @override
  String get authTwoFactorCode => 'TOTP 验证码';

  @override
  String get authVerify => '验证';

  @override
  String get authGetCode => '获取验证码';

  @override
  String get authRefreshCaptcha => '刷新验证码';

  @override
  String get authCaptchaRequired => '请输入验证码';

  @override
  String get publishCaptchaExplanation =>
      '站点通常会对新账号的高频发布互动要求验证码。近期发布或回复较多时，请先完成验证；近期互动减少或账号注册时间达到站点设定条件后，此要求会自动解除。';

  @override
  String get authOidcLogin => '使用 yourtj 统一登录';

  @override
  String get authRegisterEmailVerify => '账号已创建，请查看邮箱完成验证。未收到邮件时可在账号安全页重发或更换邮箱。';

  @override
  String get authActivationRequired => '请先到邮箱激活账号';

  @override
  String get authResendActivationEmail => '重发验证邮件';

  @override
  String get authRegisterSuccess => '账号已创建。';

  @override
  String get authResetEmailSent => '重置邮件已发送,请查收';

  @override
  String get authLoading => '处理中…';

  @override
  String get authCacheClearFailed => '清除上一账号离线数据失败,请重试';

  @override
  String get authSessionSaveFailed => '安全保存新会话失败,请重试';

  @override
  String get loginWelcome => '欢迎回到 YourTJ';

  @override
  String get loginModeLogin => '登录';

  @override
  String get loginModeRegister => '注册';

  @override
  String get loginModeForgot => '找回密码';

  @override
  String get publishTitle => '发布话题';

  @override
  String get publishEditTitle => '编辑话题';

  @override
  String get publishPublish => '发布';

  @override
  String get publishSaveDraft => '保存草稿';

  @override
  String get publishTitleField => '标题';

  @override
  String get publishAddTitle => '添加标题';

  @override
  String get publishTitleHint => '请输入标题(5-100 字)';

  @override
  String get publishBodyPlaceholder => '正文内容…';

  @override
  String get publishTitleRequired => '标题不能为空';

  @override
  String get publishContentRequired => '内容不能为空';

  @override
  String get publishSuccess => '发布成功';

  @override
  String get publishSavedDraft => '已保存为草稿';

  @override
  String publishFailed(String error) {
    return '发布失败:$error';
  }

  @override
  String publishImageFailed(String error) {
    return '图片上传失败:$error';
  }

  @override
  String get composePreview => '预览';

  @override
  String get composeEdit => '编辑';

  @override
  String get publishBodyField => '正文';

  @override
  String get publishCategoryRequired => '请至少选择一个分类';

  @override
  String get publishPreviewEmpty => '开始输入后，这里会实时显示排版效果';

  @override
  String publishLoadFailed(String error) {
    return '编辑器数据加载失败:$error';
  }

  @override
  String get publishToolBold => '粗体';

  @override
  String get publishToolItalic => '斜体';

  @override
  String get publishToolStrike => '删除线';

  @override
  String get publishToolQuote => '引用';

  @override
  String get publishToolCode => '行内代码';

  @override
  String get publishToolBulletList => '无序列表';

  @override
  String get publishToolOrderedList => '有序列表';

  @override
  String get publishToolImage => '添加图片';

  @override
  String get publishRemoveImage => '移除图片';

  @override
  String topicReplyTarget(String name) {
    return '回复 $name';
  }

  @override
  String get topicTitle => '话题';

  @override
  String get topicSelectionPrompt => '选择一个话题，查看正文和回复';

  @override
  String get topicReply => '回复';

  @override
  String get topicReplySuccess => '回复成功';

  @override
  String topicReplyFailed(String error) {
    return '回复失败:$error';
  }

  @override
  String get topicReplyHint => '写下你的评论…';

  @override
  String get topicReplyTargetUnavailable => '原回复不可见';

  @override
  String get topicReplying => '回复中…(点击取消)';

  @override
  String get topicReport => '举报帖子';

  @override
  String get topicReportHint => '请描述举报原因';

  @override
  String get topicReportSubmit => '提交';

  @override
  String get topicReportSubmitted => '举报已提交';

  @override
  String topicReportFailed(String error) {
    return '举报失败:$error';
  }

  @override
  String get topicWatch => '关注话题回复';

  @override
  String get topicUnwatch => '取消关注话题回复';

  @override
  String topicReplies(int count) {
    return '$count 回复';
  }

  @override
  String get topicNoTitle => '无标题';

  @override
  String get profileTitle => '个人主页';

  @override
  String get profileFollow => '关注';

  @override
  String get profileFollowing => '已关注';

  @override
  String get profileTopics => '主题';

  @override
  String get profilePosts => '内容';

  @override
  String get profileReplies => '回复';

  @override
  String get profileLikedPosts => '赞过';

  @override
  String get profileLikes => '获赞';

  @override
  String get profileFollowers => '粉丝';

  @override
  String get profileFollowingCount => '关注';

  @override
  String get profileBadges => '徽章';

  @override
  String get profileNoBadges => '暂无徽章';

  @override
  String get profileEmptyActivity => '暂无动态';

  @override
  String get profileEmptyTopics => '暂无主题';

  @override
  String get profileEmptyReplies => '暂无回复';

  @override
  String get profileEmptyLikes => '暂无点赞';

  @override
  String get profileEmptyBookmarks => '暂无收藏';

  @override
  String get profileEmptyFollowing => '暂无关注';

  @override
  String get profileEmptyFollowers => '暂无粉丝';

  @override
  String get profileNotLoggedIn => '未登录';

  @override
  String get messagesTitle => '私信';

  @override
  String get messagesEmpty => '还没有私信会话';

  @override
  String get messagesEmptyDescription => '从社区里找一个人开始聊聊。';

  @override
  String get messagesSearchConversations => '搜索会话';

  @override
  String get messagesConversation => '私信对话';

  @override
  String messagesViewProfile(String name) {
    return '查看 $name 的主页';
  }

  @override
  String get messagesStartChat => '开始聊天';

  @override
  String messagesFirstMessageTo(String user) {
    return '给 $user 发出第一条消息。';
  }

  @override
  String get messagesNoMessagesYet => '还没有消息';

  @override
  String get messagesEmptyDetail => '暂无消息,说点什么吧';

  @override
  String get messagesImage => '图片';

  @override
  String get messagesAttachments => '附件';

  @override
  String get messagesInputHint => '输入消息…';

  @override
  String get messagesEmoji => '表情';

  @override
  String get messagesKeyboard => '键盘';

  @override
  String get messagesCopyAll => '复制整条消息';

  @override
  String messagesSendFailed(String error) {
    return '发送失败:$error';
  }

  @override
  String get notificationsTitle => '通知';

  @override
  String get notificationsEmpty => '暂无通知';

  @override
  String get notificationsMarkAllRead => '全部已读';

  @override
  String get notificationsAll => '全部';

  @override
  String get notificationsUnread => '未读';

  @override
  String get searchHint => '搜索帖子、用户、分类…';

  @override
  String get searchUnavailable => '搜索暂不可用';

  @override
  String searchResultCount(int shown, int total) {
    return '已显示 $shown 项 · 匹配 $total 项';
  }

  @override
  String get searchAll => '全部';

  @override
  String get searchTopics => '帖子';

  @override
  String get searchUsers => '用户';

  @override
  String get searchCategories => '分类';

  @override
  String get categoryTitle => '分类';

  @override
  String get settingsTitle => '设置';

  @override
  String get settingsTabProfile => '资料';

  @override
  String get settingsTabAccount => '账号与安全';

  @override
  String get settingsTabPrivacy => '隐私';

  @override
  String get settingsTabBinding => '绑定';

  @override
  String get settingsTabSecurity => '安全';

  @override
  String get settingsSectionProfile => '个人资料';

  @override
  String get settingsNickname => '昵称';

  @override
  String get settingsNicknameEdit => '编辑显示昵称';

  @override
  String get settingsBio => '个人简介';

  @override
  String get settingsBioEdit => '编辑个人简介';

  @override
  String get settingsAvatar => '头像';

  @override
  String get settingsAvatarUpload => '选择图片并裁剪成头像';

  @override
  String get settingsAvatarUploading => '上传中…';

  @override
  String settingsAvatarUploadFailed(String error) {
    return '头像上传失败:$error';
  }

  @override
  String get settingsEmail => '邮箱';

  @override
  String get settingsEmailEdit => '修改绑定邮箱';

  @override
  String get settingsEmailUpdated => '邮箱已更新,请验证';

  @override
  String get settingsEmailOAuthReauthRequired =>
      '此 OAuth 关联账号无法通过当前密码验证，请通过 OAuth 重新认证或联系管理员。';

  @override
  String settingsEmailFailed(String error) {
    return '邮箱修改失败:$error';
  }

  @override
  String get settingsNewEmail => '新邮箱';

  @override
  String get settingsChangePassword => '修改密码';

  @override
  String get settingsChangePasswordSub => '更换登录密码';

  @override
  String get settingsCurrentPassword => '当前密码';

  @override
  String get settingsPasswordUpdated => '密码已更新';

  @override
  String settingsPasswordFailed(String error) {
    return '修改失败:$error';
  }

  @override
  String get settingsBadge => '徽章';

  @override
  String get settingsBadgeNone => '未佩戴';

  @override
  String settingsBadgeCurrent(String name) {
    return '当前:$name';
  }

  @override
  String get settingsBadgePick => '选择佩戴徽章';

  @override
  String get settingsBadgeNoOptions => '暂无可佩戴徽章';

  @override
  String get settingsBadgeUpdated => '已更新佩戴徽章';

  @override
  String settingsBadgeFailed(String error) {
    return '佩戴失败:$error';
  }

  @override
  String get settingsOAuth => '外部账号关联';

  @override
  String get settingsOAuthSub => 'GitHub、Google 与 Apple 登录关联';

  @override
  String get settingsOAuthManage => 'OAuth 绑定管理';

  @override
  String get settingsOAuthBindings => 'OAuth 绑定管理';

  @override
  String get settingsBound => '已绑定';

  @override
  String get settingsUnbound => '未绑定';

  @override
  String get settingsUnbind => '解绑';

  @override
  String get settingsUnboundDone => '已解绑';

  @override
  String settingsUnbindFailed(String error) {
    return '解绑失败:$error';
  }

  @override
  String settingsLoadBindingsFailed(String error) {
    return '加载绑定失败:$error';
  }

  @override
  String get settingsPrivacyDirect => '私信仅好友可见';

  @override
  String get settingsPrivacyLikes => '公开我的点赞';

  @override
  String get settingsSessions => '会话管理';

  @override
  String get settingsSessionsEmpty => '暂无会话';

  @override
  String get settingsRevokeAll => '吊销全部会话';

  @override
  String get settingsRevoked => '已吊销会话';

  @override
  String settingsRevokeFailed(String error) {
    return '吊销失败:$error';
  }

  @override
  String get settingsRevokeAllDone => '已吊销全部会话';

  @override
  String settingsOpFailed(String error) {
    return '操作失败:$error';
  }

  @override
  String get settingsDevice => '此设备';

  @override
  String get settingsYourAccount => '你的账户';

  @override
  String get settingsThemeLight => '浅色';

  @override
  String get settingsThemeDark => '深色';

  @override
  String get settingsRevokeSession => '吊销此会话';

  @override
  String get settingsAppearance => '外观';

  @override
  String get decorationAppearance => '个人装扮';

  @override
  String get decorationTitle => '头像框与多彩昵称';

  @override
  String get decorationFrame => '头像框';

  @override
  String get decorationNickname => '多彩昵称';

  @override
  String get decorationGrant => '装扮由管理员授予。';

  @override
  String get decorationNone => '不装备';

  @override
  String get decorationPreview => '预览';

  @override
  String get decorationEquip => '使用此款';

  @override
  String get decorationLocked => '尚未拥有';

  @override
  String get decorationEquipped => '已装备';

  @override
  String get decorationAvailable => '可使用';

  @override
  String get decorationCurrent => '当前装扮';

  @override
  String get decorationPreviewOnly => '仅供预览';

  @override
  String get decorationLockedHint => '尚未拥有，可以预览效果。';

  @override
  String get settingsDarkMode => '深色模式';

  @override
  String get settingsDarkCurrent => '当前:深色';

  @override
  String get settingsLightCurrent => '当前:浅色';

  @override
  String get settingsAbout => '关于社区';

  @override
  String get settingsAboutVersion => '版本 0.1.0 · 同济大学校园论坛';

  @override
  String get settingsEditProfile => '编辑资料';

  @override
  String get settingsSignature => '签名';

  @override
  String get settingsSaveInfo => '保存';

  @override
  String get settingsInfoSaved => '资料已更新';

  @override
  String settingsInfoFailed(String error) {
    return '资料更新失败:$error';
  }

  @override
  String get settingsUserDataLoading => '账户数据加载中,请稍后再试';

  @override
  String get settingsFillComplete => '请填写完整';

  @override
  String get settingsSecondPhase => '二期接入';

  @override
  String get settingsTotpTitle => '两步验证(TOTP)';

  @override
  String get settingsTotpEnable => '启用';

  @override
  String get settingsTotpDisable => '禁用';

  @override
  String get settingsTotpPasswordPrompt => '输入密码以管理 TOTP';

  @override
  String get settingsTotpSetupSecret => '在验证器应用中扫描或输入密钥';

  @override
  String get settingsTotpCode => '输入 6 位动态验证码';

  @override
  String get settingsTotpRecoveryCodes => '恢复码(请妥善保存):';

  @override
  String get settingsTotpEnabled => 'TOTP 已启用';

  @override
  String get settingsTotpDisabled => 'TOTP 已禁用';

  @override
  String settingsTotpFailed(String error) {
    return 'TOTP 操作失败:$error';
  }

  @override
  String get settingsTotpDisableTitle => '禁用 TOTP';

  @override
  String get settingsTotpEnableTitle => '启用 TOTP';

  @override
  String get settingsTotpPassword => '输入密码';

  @override
  String get settingsTotpNext => '下一步';

  @override
  String get settingsTotpScanSecret => '扫描或输入密钥';

  @override
  String get settingsTotpDone => '完成';

  @override
  String get settingsTotpUnavailable => 'TOTP 不可用';

  @override
  String get draftsTitle => '草稿箱';

  @override
  String get draftsEmpty => '暂无草稿';

  @override
  String get draftsNew => '新建草稿';

  @override
  String get draftsBlocked => '被屏蔽';

  @override
  String draftsMetaCreated(Object date) {
    return '创建于 $date';
  }

  @override
  String draftsMetaViews(Object count) {
    return '$count 次浏览';
  }

  @override
  String draftsMetaReplies(Object count) {
    return '$count 条回复';
  }

  @override
  String get messagesNew => '新私信';

  @override
  String get messagesSearchUsers => '搜索用户';

  @override
  String get messagesNoContactableUsers => '暂无可联系用户';

  @override
  String get settingsLogout => '退出登录';

  @override
  String get settingsLogoutConfirm => '确定退出 yourtj 吗?';

  @override
  String get commonParseFailed => '页面数据解析失败';

  @override
  String get commonLoadFailed => '加载失败';

  @override
  String get topicEmpty => '暂无话题';

  @override
  String homePinnedTopics(int count) {
    return '置顶话题（$count）';
  }

  @override
  String get topicPinned => '置顶';

  @override
  String settingsAvatarUploaded(String url) {
    return '头像已上传:$url';
  }

  @override
  String get settingsImageDecodeFailed => '图片解码失败';

  @override
  String get dateToday => '今天';

  @override
  String get dateYesterday => '昨天';

  @override
  String dateMonthDay(int month, int day) {
    return '$month月$day日';
  }

  @override
  String dateYearMonthDay(int year, int month, int day) {
    return '$year年$month月$day日';
  }

  @override
  String dateMonthDayTime(int month, int day, String time) {
    return '$month月$day日 $time';
  }

  @override
  String dateYearMonthDayTime(int year, int month, int day, String time) {
    return '$year年$month月$day日 $time';
  }

  @override
  String get topicJumpToFloor => '跳转楼层';

  @override
  String topicFloorSelected(Object floor) {
    return '已跳转到 $floor 楼';
  }

  @override
  String get rewardsTitle => '成长与积分';

  @override
  String get rewardsLevel => '等级';

  @override
  String get rewardsTea0 => '茶苗';

  @override
  String get rewardsTea1 => '绿茶';

  @override
  String get rewardsTea2 => '白茶';

  @override
  String get rewardsTea3 => '黄茶';

  @override
  String get rewardsTea4 => '青茶';

  @override
  String get rewardsTea5 => '红茶';

  @override
  String get rewardsTea6 => '黑茶';

  @override
  String rewardsToday(Object n) {
    return '今日 +$n XP';
  }

  @override
  String rewardsNext(Object n) {
    return '还差 $n XP 升级';
  }

  @override
  String get rewardsMax => '已达最高等级';

  @override
  String rewardsLimits(Object plans, Object stickers) {
    return '可保存 $plans 套排课方案，上传 $stickers 个表情';
  }

  @override
  String get rewardsWallet => '可用积分';

  @override
  String rewardsAmount(Object n) {
    return '$n 积分';
  }

  @override
  String get rewardsRecent => '最近的积分变动';

  @override
  String get rewardsEmpty => '还没有积分记录';

  @override
  String get rewardsFrames => '永久头像框';

  @override
  String get rewardsBasic => '清溪';

  @override
  String get rewardsAdvanced => '星河';

  @override
  String get rewardsSupporter => '社区支持纪念';

  @override
  String get rewardsGrantOnly => '由管理员核验后赠送';

  @override
  String get rewardsOwned => '已拥有';

  @override
  String get rewardsPending => '处理中';

  @override
  String get rewardsUnavailable => '暂不可用';

  @override
  String get rewardsInactive => '此账号目前不具备参与资格';

  @override
  String get rewardsPaused => '积分结算已暂停，请稍后再试';

  @override
  String get rewardsBuy => '兑换';

  @override
  String rewardsPurchaseQuestion(Object n, Object name) {
    return '花费 $n 积分兑换「$name」？';
  }

  @override
  String get rewardsDelivered => '已获得头像框，可在下方装备';

  @override
  String get rewardsDeclined => '积分不足，未扣款';

  @override
  String get rewardsRefunded => '操作未完成，积分已退回';

  @override
  String get rewardsPromoted => '积分加热';

  @override
  String get rewardsHeat => '加热主题';

  @override
  String get rewardsHeatInfo => '按加热积分排序展示 24 小时，作者获得 10%，不改变点赞数。';

  @override
  String rewardsHeatQuestion(Object n) {
    return '花费 $n 积分为这个主题加热？';
  }

  @override
  String get rewardsBooked => '加热成功';

  @override
  String get rewardsConfirm => '确认花费';

  @override
  String get rewardsCancel => '取消';

  @override
  String get rewardsRetry => '重试';

  @override
  String get rewardsRefresh => '刷新';

  @override
  String get rewardsLoadFailed => '暂时无法读取积分，请稍后重试';

  @override
  String get rewardsUncertain => '暂未收到结果。重试会查询同一笔交易。';

  @override
  String get rewardsRegistration => '首次注册';

  @override
  String get rewardsCheckIn => '自动签到';

  @override
  String get rewardsTopic => '发布主题';

  @override
  String get rewardsReply => '发布回复';

  @override
  String get rewardsCourse => '课程评价';

  @override
  String get rewardsWiki => 'Wiki 贡献';

  @override
  String get rewardsReport => '有效举报';

  @override
  String get rewardsOpening => '历史积分转入';

  @override
  String get rewardsCompensation => '历史补偿';

  @override
  String get rewardsAdjustment => '积分调整';

  @override
  String get rewardsHeatShare => '加热分成';

  @override
  String get rewardsPurchase => '兑换头像框';

  @override
  String get rewardsRefund => '退款';

  @override
  String get rewardsWithdraw => '奖励撤销';

  @override
  String get sortLatest => '最新';

  @override
  String get sortHot => '热门';

  @override
  String get sortPopular => '流行';

  @override
  String get commentSortAsc => '正序';

  @override
  String get commentSortDesc => '倒序';

  @override
  String get commentSortOnlyOp => '只看楼主';

  @override
  String get topicOpRepliesPending => '已加载楼层暂无楼主回复，可继续加载。';

  @override
  String get topicOpRepliesEmpty => '楼主还没有回复';

  @override
  String get topicLaterReplies => '加载更新回复';

  @override
  String get topicNewTopic => '新建话题';

  @override
  String get scheduleTitle => '选课排课';

  @override
  String get scheduleFilters => '筛选';

  @override
  String get scheduleCandidates => '候选';

  @override
  String get scheduleTabTimetable => '方案预览';

  @override
  String get scheduleTabPick => '选课';

  @override
  String get scheduleTerm => '学期';

  @override
  String get scheduleGrade => '年级';

  @override
  String get scheduleMajor => '专业';

  @override
  String get scheduleSyncLatest => '同步最新';

  @override
  String get scheduleDataOutdated => '教务数据已更新，点击同步';

  @override
  String scheduleSyncedTo(String date) {
    return '已同步至 $date';
  }

  @override
  String get scheduleSyncConflictTitle => '排课方案同步冲突';

  @override
  String get scheduleSyncConflictBody => '本地与云端的排课方案不一致，保留哪一份？';

  @override
  String get scheduleSyncUseCloud => '使用云端';

  @override
  String get scheduleSyncKeepLocal => '保留本地';

  @override
  String get scheduleWeekAll => '全部周次';

  @override
  String scheduleWeekN(int week) {
    return '第 $week 周';
  }

  @override
  String get scheduleCurrentWeek => '当前周次';

  @override
  String get schedulePlanNew => '新建方案';

  @override
  String get schedulePlanRename => '重命名方案';

  @override
  String get schedulePlanDelete => '删除方案';

  @override
  String get schedulePlanClear => '清空课程';

  @override
  String schedulePlanN(int n) {
    return '方案 $n';
  }

  @override
  String scheduleStatsCourses(int count) {
    return '$count 门';
  }

  @override
  String get scheduleStatsCredits => '学分';

  @override
  String get scheduleStatsHours => '学时';

  @override
  String get scheduleStatsConflicts => '冲突';

  @override
  String get scheduleConflictBadge => '冲突';

  @override
  String scheduleConflictWith(String course) {
    return '与「$course」时间冲突';
  }

  @override
  String scheduleConflictsWith(String course, int count) {
    return '与「$course」等$count门课程冲突';
  }

  @override
  String get scheduleConflictCanAdd => '仍可加入';

  @override
  String get scheduleAddCustomEvent => '添加占位';

  @override
  String get scheduleCustomEventLabel => '有事';

  @override
  String get scheduleExportPng => '导出图片';

  @override
  String get scheduleExportCsv => '导出 CSV';

  @override
  String get scheduleDegraded => '检索降级中，结果可能不全';

  @override
  String get scheduleNoReviewData => '暂无课评数据';

  @override
  String get schedulePickClass => '选择教学班';

  @override
  String get scheduleCompulsory => '必修';

  @override
  String get scheduleOptional => '选修';

  @override
  String get scheduleSearchHint => '搜索课程名称';

  @override
  String get scheduleStaged => '备选';

  @override
  String get scheduleSelected => '已选';

  @override
  String get scheduleRemoveCourse => '退课';

  @override
  String get scheduleParityOdd => '单周';

  @override
  String get scheduleParityEven => '双周';

  @override
  String scheduleWeeksN(String range) {
    return '共$range周';
  }

  @override
  String get scheduleDayMon => '周一';

  @override
  String get scheduleDayTue => '周二';

  @override
  String get scheduleDayWed => '周三';

  @override
  String get scheduleDayThu => '周四';

  @override
  String get scheduleDayFri => '周五';

  @override
  String get scheduleDaySat => '周六';

  @override
  String get scheduleDaySun => '周日';

  @override
  String get scheduleMorning => '上午';

  @override
  String get scheduleAfternoon => '下午';

  @override
  String get scheduleEvening => '晚上';

  @override
  String get coursesTitle => '课程目录';

  @override
  String get coursesSearchHint => '搜索课程';

  @override
  String get coursesFilterDepartment => '院系';

  @override
  String get coursesFilterTerm => '学期';

  @override
  String get coursesFilterCampus => '校区';

  @override
  String get coursesFilterInstructor => '教师';

  @override
  String get coursesOnlyWithReviews => '只看有评价';

  @override
  String coursesRatingCount(int count) {
    return '$count 条评价';
  }

  @override
  String get coursesNoRating => '暂无评分';

  @override
  String get courseDetailReviews => '课评';

  @override
  String get courseShareThisReview => '本条评分';

  @override
  String get courseDetailInfo => '课程信息';

  @override
  String get courseDetailOfferings => '开课班级';

  @override
  String get courseDetailLineage => '课程沿革';

  @override
  String get courseDetailRelated => '相关课程';

  @override
  String get courseDetailAiSummary => 'AI 总结';

  @override
  String get courseDetailAiSummaryEmpty => '暂无 AI 总结';

  @override
  String get courseBookmark => '收藏';

  @override
  String get courseBookmarked => '已收藏';

  @override
  String get courseWriteReview => '写课评';

  @override
  String get reviewAnonymous => '匿名评价';

  @override
  String get reviewSubmit => '发布评价';

  @override
  String get reviewHelpful => '有用';

  @override
  String get reviewsEmpty => '还没有评价';

  @override
  String get wikiTitle => 'Wiki';

  @override
  String get wikiLinkOpenFailed => '无法打开链接，请重试。';

  @override
  String get wikiRecent => '最近更新';

  @override
  String get wikiEditOnGithub => '在 GitHub 编辑';

  @override
  String get wikiToc => '目录';

  @override
  String get wikiNamespaces => '内容分类';

  @override
  String wikiViewCount(int count) {
    return '$count 次浏览';
  }

  @override
  String get settingsPush => '推送通知';

  @override
  String get settingsPushDenied => '系统通知权限未授予，点击前往设置';

  @override
  String get settingsFollowSiteTheme => '跟随站点主题';

  @override
  String get settingsFollowSiteThemeDesc => '使用服务器下发的站点配色';

  @override
  String get settingsNavigationStyle => '底部导航';

  @override
  String get settingsNavigationDock => '悬浮 Dock';

  @override
  String get settingsNavigationBar => '经典底栏';

  @override
  String get settingsNavigationStyleDesc => '宽屏窗口始终使用侧边导航。';

  @override
  String get richContentCopyCode => '复制代码';

  @override
  String get richContentCodeCopied => '已复制代码';

  @override
  String get textSizeTitle => '字体大小';

  @override
  String get textSizeReset => '恢复默认';

  @override
  String get textSizeDefault => '默认';

  @override
  String textSizePercent(int percent) {
    return '$percent%';
  }

  @override
  String textSizeSummary(String appSize, String readingSize) {
    return '全局 $appSize · 阅读 $readingSize';
  }

  @override
  String get textSizeGlobal => '全局字号';

  @override
  String get textSizeGlobalDesc => '整个 App 的文字，包括正文';

  @override
  String get textSizeReading => '阅读字号';

  @override
  String get textSizeReadingDesc => '在全局字号基础上，单独调整帖子、Wiki 和课程评价的正文';

  @override
  String get textSizePreview => '预览';

  @override
  String get textSizePreviewTime => '10 分钟前';

  @override
  String get textSizePreviewTitle => '拖动下方滑块，预览会实时变化';

  @override
  String get textSizePreviewExcerpt => '全局字号改变整个 App 的文字，阅读字号在此基础上只调整正文。';

  @override
  String get textSizePreviewCategory => '使用指南';

  @override
  String get textSizePreviewBody =>
      '### 正文预览\n阅读字号只改变这段帖子正文，其他文字跟随**全局字号**。\n\n- 默认大小已按系统字体设置和屏幕宽度适配';

  @override
  String get entryCourses => '课程';

  @override
  String get entrySchedule => '课表';

  @override
  String get entryWiki => 'Wiki';

  @override
  String get navCampus => '校园';

  @override
  String get navShortcutsHint => '长按打开快捷入口';

  @override
  String get campusTitle => '我的校园';

  @override
  String get campusSubtitle => '选好课，排好每一天，分享你的校园经验。';

  @override
  String get campusCoursesHint => '查课程、看评价，选课更有底气';

  @override
  String get campusScheduleHint => '多方案排课、冲突提示与课表导出';

  @override
  String get campusWikiHint => '校园指南，与大家一起完善的知识库';

  @override
  String get publishMoment => '瞬间';

  @override
  String get publishQuestion => '提问';

  @override
  String get publishArticle => '文章';

  @override
  String get publishNext => '下一步';

  @override
  String get publishGallery => '先选图片，再记录这一刻';

  @override
  String get publishGalleryHint => '最多 9 张，长按拖动排序';

  @override
  String get publishBodyDragHint => '长按正文图片，可拖动到任意段落位置';

  @override
  String get publishMomentTitleHint => '标题（可留空）';

  @override
  String get publishCategoryLabel => '分区';

  @override
  String publishCategoryLimit(int count) {
    return '最多选 $count 个';
  }

  @override
  String get publishCategoryPickOne => '选择一个分区';

  @override
  String get publishImageOrderTitle => '图片顺序';

  @override
  String get publishImageOrderHint => '长按拖动，调整图片在正文中的先后';

  @override
  String publishImageOrderPosition(int index) {
    return '第 $index 张图片';
  }

  @override
  String publishStepOf(int current, int total) {
    return '第 $current 步，共 $total 步';
  }

  @override
  String get publishFormatting => '文字格式';

  @override
  String get publishClassification => '选择分区';

  @override
  String get publishLeaveTitle => '保留这次创作？';

  @override
  String get publishLeaveBody => '可以保存到本机后离开，或放弃本次修改。';

  @override
  String get publishDiscard => '放弃修改';

  @override
  String get publishContinue => '继续编辑';

  @override
  String get publishImageOnlyTitle => '分享此刻';

  @override
  String get publishTypeLocked => '编辑已有帖子时保留原类型';

  @override
  String get profileMore => '更多功能';

  @override
  String get profileContent => '我的内容';

  @override
  String get profileTrash => '回收站';

  @override
  String get profileAdmin => '管理工作台';

  @override
  String get fabDiscussion => '前往讨论区';

  @override
  String get fabRefresh => '刷新并回到顶部';

  @override
  String get contentRestore => '恢复';

  @override
  String get contentDelete => '删除';

  @override
  String get contentPurge => '永久删除';

  @override
  String get contentDeleteConfirm => '内容会移入回收站，符合恢复条件时可在 30 天内恢复。';

  @override
  String get contentPurgeConfirm => '此操作不可撤销。正文和图片将被永久清除。';

  @override
  String get contentPassword => '请输入当前密码以确认操作';

  @override
  String get contentSelected => '已选择';

  @override
  String get contentSelectAll => '全选当前列表';

  @override
  String get contentEmpty => '这里还没有内容';

  @override
  String get contentTrashHint => '可恢复的内容保留 30 天；审核移除的内容不能自行恢复。';

  @override
  String get commonConfirm => '确认';

  @override
  String get adminUnavailable => '管理后台暂不可用。请确认账号有管理权限、登录未过期，并检查网络后重试。';

  @override
  String get adminDownloadFailed => '导出下载失败，请稍后重试。';

  @override
  String get publishGalleryTooMany => '最多支持 9 张图片，请减少图片后再试。';

  @override
  String get profileActivity => '动态';

  @override
  String get profileBookmarks => '收藏';

  @override
  String get profileModeration => '审核工作台';

  @override
  String get settingsCloseAccount => '注销账号';

  @override
  String get settingsCloseAccountWarning =>
      '注销不可撤销，所有设备都会退出登录。你可以保留匿名化后的历史内容，或请求删除自己的内容；受保留规则限制的内容可能仍会保留。请输入当前账号密码以确认。';

  @override
  String get settingsCloseKeepContent => '保留匿名内容';

  @override
  String get settingsCloseDeleteContent => '请求删除内容';

  @override
  String get publishUndo => '撤销';

  @override
  String get publishRedo => '重做';

  @override
  String get publishHeading => '标题 · 长按选级别';

  @override
  String get publishHeadingLevel1 => '一级标题';

  @override
  String get publishHeadingLevel2 => '二级标题';

  @override
  String get publishHeadingLevel3 => '三级标题';

  @override
  String get publishToolLink => '插入链接';

  @override
  String get publishLinkInvalid => '请输入有效的 http、https 或邮件链接。';

  @override
  String get publishPhotoLibrary => '从相册选择';

  @override
  String get publishCamera => '拍摄照片';

  @override
  String get settingsWebsiteName => '网站名称';

  @override
  String get settingsWebsite => '个人网站';

  @override
  String get settingsSocialLinks => '社交链接';

  @override
  String get settingsProfileLanguage => '资料语言';

  @override
  String get settingsInvalidLink => '请输入有效的 http 或 https 链接';

  @override
  String get siteInfoTitle => '关于社区';

  @override
  String get siteInfoAnalytics => 'App 访问统计说明';

  @override
  String get siteInfoAnalyticsDescription =>
      '正式 Android、iOS 和 HarmonyOS 版本连接 https://f.yourtj.de 时会自动统计公开页面访问，访客和已登录用户均适用。App 内没有统计开关；新安装及升级后均按此方式运行，包括旧版曾关闭统计的安装。调试版本、其他站点、Web 和桌面端构建不会通过此原生统计通道发送数据。\n\nApp 在前台时向 YourTJ 自托管的 Umami 服务（umi.yourtj.de）发送公开页面的固定类别、YourTJ App 标记、系统家族和手机／平板类型，用于访问统计及状态页。不发送账号、登录凭据、设备或广告标识、帖子／课程标识、搜索词及内容；校园、课表、私信、通知、个人资料、登录、设置、创作及管理页面不参与统计。\n\n服务会接收到网络 IP 和通用客户端请求头，并可能推算大致国家、地区或城市；不获取 GPS 定位。访客数通过统计规则估算，不与账号关联。\n\nApp 进入后台即停止发送并丢弃待发送项，不重试失败的请求，不在磁盘保存访问队列或访客标识；统计缓存标记仅保留在内存中。已送达的数据按服务端保留设置管理，不会随退出 App 而撤回。状态页仅公开粗粒度设备、系统、客户端类别及汇总数量。';

  @override
  String get siteInfoLinks => '友情链接';

  @override
  String get siteInfoSponsors => '支持与赞助';

  @override
  String get siteInfoTerms => '服务条款';

  @override
  String get siteInfoPrivacy => '隐私政策';

  @override
  String get siteInfoEmpty => '暂无公开内容';

  @override
  String get settingsUsernameHint => '这是用于登录的用户名，需符合站点命名规则。';

  @override
  String get settingsUsernameUpdated => '用户名已更新';

  @override
  String get settingsPresetAvatar => '选择预设头像';

  @override
  String get coursesManagement => '课程管理';

  @override
  String get coursesReviewModeration => '课评审核';

  @override
  String get settingsCover => '主页封面';

  @override
  String get settingsCoverDescription => '选择图片并调整裁切范围';

  @override
  String get settingsCoverRemove => '移除封面';

  @override
  String get settingsCoverRemoveConfirm => '移除后将恢复默认主页背景。';

  @override
  String get settingsCoverMinSize => '请选择至少 1200 × 240 像素的图片';

  @override
  String get settingsCoverSafeArea => '中间明亮区域是手机上主要显示的部分；完整横图会保留给宽屏。';

  @override
  String get settingsCropHint => '拖动图片调整位置，双指缩放查看效果';

  @override
  String get settingsCropPreview => '图片裁切预览';

  @override
  String get settingsCropZoom => '缩放';

  @override
  String get settingsCropReset => '重置位置';

  @override
  String get settingsImageSaved => '图片已更新';

  @override
  String settingsImageTooLarge(int maxMb) {
    return '图片不能超过 $maxMb MB';
  }

  @override
  String get settingsOAuthUnavailable => '站点尚未启用';

  @override
  String get settingsOAuthOpenBrowser => '在浏览器中管理绑定';

  @override
  String settingsOAuthBrowserHint(String username) {
    return '请在浏览器中使用当前账号 @$username 登录并完成绑定，返回 App 后会刷新绑定状态。';
  }

  @override
  String get commonRefresh => '刷新';

  @override
  String get topicEarliest => '最早';

  @override
  String get topicLatest => '最新';

  @override
  String get topicEarlierReplies => '加载更早回复';

  @override
  String get topicHistory => '修订记录';

  @override
  String get topicHistoryUnavailable => '此版本的内容不可见';

  @override
  String get topicHistoryEmpty => '暂无修订记录';

  @override
  String get topicDeleteConfirm => '确定删除这条内容？可以在回收站中查看可恢复的内容。';

  @override
  String get topicModerateBan => '屏蔽内容';

  @override
  String get topicModerateUnban => '恢复显示';

  @override
  String get topicModerateConfirm => '确定更改这条内容的可见状态？';

  @override
  String get topicShare => '分享';

  @override
  String get topicEditReply => '编辑回复';

  @override
  String get topicOriginalReply => '原回复';

  @override
  String get topicRemoved => '这条内容已被删除或移除';

  @override
  String get topicBookmark => '收藏';

  @override
  String get topicBookmarked => '取消收藏';

  @override
  String get topicLike => '点赞';

  @override
  String get authEmailPrefix => '邮箱前缀';

  @override
  String get authEmailDomain => '邮箱域名';

  @override
  String get authAgreePolicies => '我已阅读并同意已发布的协议';

  @override
  String get authPasswordMismatch => '两次输入的密码不一致';

  @override
  String get schedulerWebTitle => '在网页端体验完整选课排课';

  @override
  String get schedulerWebAction => '前往 f.yourtj.de';

  @override
  String get schedulerPlanDisclaimer => '这是你的选课规划，最终选课结果以教务为准。';

  @override
  String get campusExploreCourses => '从同学的真实评价，发现适合你的课';

  @override
  String get campusPlanTitle => '把感兴趣的课，排成自己的方案';

  @override
  String get campusPlanDescription => '比较教学班、检查时间冲突，再决定怎么选。';

  @override
  String get loginGoogle => '使用 Google 登录';

  @override
  String get loginGithub => '使用 GitHub 登录';

  @override
  String get wikiSearchUnavailable => '搜索暂不可用，你仍可以返回目录浏览。';

  @override
  String get wikiSearchHint => '搜索校园知识';

  @override
  String get wikiExploreTitle => '你的校园生活指南';

  @override
  String notificationComment(String actor) {
    return '$actor 评论了你的主题';
  }

  @override
  String notificationMention(String actor) {
    return '$actor 提到了你';
  }

  @override
  String get mentionListboxLabel => '提到用户';

  @override
  String get mentionLoading => '正在搜索用户…';

  @override
  String get mentionNoResults => '没有匹配的用户';

  @override
  String get mentionSearchFailed => '搜索用户失败，可继续输入';

  @override
  String get mentionKeepTyping => '继续输入以搜索用户';

  @override
  String get mentionTagReplyTarget => '正在回复';

  @override
  String get mentionTagTopicAuthor => '主题作者';

  @override
  String get mentionTagParticipant => '参与者';

  @override
  String get mentionAgentLabel => '机器人';

  @override
  String notificationPostReply(String actor) {
    return '$actor 回复了你';
  }

  @override
  String notificationTopicPost(String actor) {
    return '$actor 在你关注的主题中发表了新回复';
  }

  @override
  String notificationFollow(String actor) {
    return '$actor 关注了你';
  }

  @override
  String notificationLike(String actor) {
    return '$actor 赞了你的回复';
  }

  @override
  String get notificationWikiUpdated => '你订阅的 Wiki 页面有更新';

  @override
  String notificationBadge(String badge) {
    return '你获得了「$badge」徽章';
  }

  @override
  String get notificationNew => '你有一条新的系统通知';

  @override
  String get notificationSomeone => '有人';

  @override
  String get profileRoleAdmin => '管理员';

  @override
  String get profileOnline => '在线';

  @override
  String get profileAccountClosedBadge => '已注销';

  @override
  String get profileAccountClosedTitle => '已注销用户';

  @override
  String get profileAccountClosedDescription => '该账号已注销，历史内容保留展示，主页不再开放。';

  @override
  String profileJoinedAt(String date) {
    return '加入于 $date';
  }

  @override
  String profileLastActive(String time) {
    return '最后活跃 $time';
  }

  @override
  String get profileActionSignup => '加入社区';

  @override
  String get profileActionPost => '发布主题';

  @override
  String get profileActionLike => '点赞';

  @override
  String get profileActionFollow => '关注用户';

  @override
  String get profileActionComment => '发表回复';

  @override
  String get replyQuoteExpand => '展开引用';

  @override
  String get replyQuoteCollapse => '收起引用';

  @override
  String get notificationBadgeUnnamed => '你获得了一枚新徽章';

  @override
  String get settingsAppLanguage => '应用语言';

  @override
  String get settingsLanguageSystem => '跟随系统';

  @override
  String scheduleGradeYear(String year) {
    return '$year 级';
  }

  @override
  String get schedulePeriods => '节次';

  @override
  String get scheduleWeeksLabel => '周次';

  @override
  String schedulePeriodRange(String range) {
    return '第 $range 节';
  }

  @override
  String get courseCopyCreditUnit => '学分';

  @override
  String get courseCopyNoTeacher => '无教师';

  @override
  String get courseCopyCatalogEmptyTitle => '暂无课程';

  @override
  String get courseCopyCatalogEmptyDescription => '课程目录尚未导入。';

  @override
  String get courseCopyNoFilterResults => '没有找到符合筛选条件的课程。';

  @override
  String get courseCopyNoFilterResultsDescription => '试试调整或清除筛选，查看更广的课程。';

  @override
  String get courseCopyClearSearch => '清空搜索';

  @override
  String get courseCopyDone => '完成';

  @override
  String get courseCopyNoOptions => '暂无可选项';

  @override
  String courseCopySelectedCount(int count) {
    return '已选 $count 项';
  }

  @override
  String get courseCopyInstructorInputHint => '输入教师姓名，回车添加';

  @override
  String get courseCopyInstructorAdd => '添加';

  @override
  String get courseCopyInstructorEmptyHint => '通过上方输入框添加教师';

  @override
  String get courseCopyAliasesLabel => '别名：';

  @override
  String get courseCopyLegacyNamesLabel => '原名：';

  @override
  String get courseCopyReviewScopeTeam => '教学团队';

  @override
  String get courseCopyReviewScopeCourse => '课程级评价';

  @override
  String get courseCopyTeamInstructorsPrefix => '教学团队 · ';

  @override
  String courseCopyTeamInstructorsSuffix(int count) {
    return '等 $count 位教师';
  }

  @override
  String get courseCopyRatingTitle => '课程评分';

  @override
  String get courseCopyRatingOutOf => '/ 5.0';

  @override
  String get courseCopyNoRatingQuiet => '暂无评分';

  @override
  String get courseCopyOfferingsEmpty => '暂无开课记录。';

  @override
  String get courseCopyOfferingFocusLabel => '只看该教学班的评价';

  @override
  String get courseCopyOfferingFocusClear => '查看全部评价';

  @override
  String get courseCopySummaryGenerated => '已生成';

  @override
  String get courseCopySummaryKeywords => '关键词';

  @override
  String get courseCopySummaryPros => '优点';

  @override
  String get courseCopySummaryCons => '缺点';

  @override
  String get courseCopySummaryRepresentativeReviews => '代表性评价';

  @override
  String get courseCopySummarySentimentPositive => '好评';

  @override
  String get courseCopySummarySentimentNeutral => '中立';

  @override
  String get courseCopySummarySentimentNegative => '差评';

  @override
  String get courseCopySummaryRefresh => '刷新';

  @override
  String get courseCopySummaryExpand => '展开';

  @override
  String get courseCopySummaryCollapse => '收起';

  @override
  String get courseCopySummaryDisclaimer => '以上内容由 AI 基于学生评价自动生成，仅供参考，不构成选课建议。';

  @override
  String get courseCopySummaryInsufficient => '评价数量不足，暂无法生成 AI 总结。';

  @override
  String get courseCopySummaryLoadFailed => 'AI 总结生成失败，请稍后重试。';

  @override
  String get courseCopyWriteReviewTitle => '写一条评价';

  @override
  String get courseCopyEditReviewTitle => '编辑评价';

  @override
  String get courseCopySelectOffering => '选择开课实例';

  @override
  String get courseCopyRatingLabel => '评分';

  @override
  String get courseCopyContentLabel => '评价内容';

  @override
  String get courseCopyContentPlaceholder => '写下你的学习体验、课程质量或给分情况…';

  @override
  String get courseCopyRatingRequired => '请选择 1–5 星评分。';

  @override
  String get courseCopyContentRequired => '评价内容不能为空。';

  @override
  String get courseCopyAnonymousLabel => '匿名发布（对公众隐藏身份）';

  @override
  String get courseCopyAnonymousTitle => '匿名发布';

  @override
  String get courseCopyAnonymousHint => '对公众隐藏身份';

  @override
  String courseCopyPublishAs(String name) {
    return '以 $name 发布';
  }

  @override
  String get courseCopyPublishPublic => '公开身份';

  @override
  String get courseCopySubmitSuccess => '已提交';

  @override
  String get courseCopyUpdateSuccess => '已更新';

  @override
  String get courseCopyDelete => '删除';

  @override
  String get courseCopyDeleteReviewTitle => '删除评价';

  @override
  String get courseCopyConfirmDeleteReview => '确定删除这条评价吗？删除后不可恢复。';

  @override
  String get courseCopyReviewDeleted => '评价已删除';

  @override
  String get courseCopyOperationFailed => '操作失败，请稍后重试。';

  @override
  String get courseCopyReviewsLoadFailed => '评价加载失败，请稍后重试。';

  @override
  String get courseCopyAuthorAnonymousLabel => '匿名同学';

  @override
  String get courseCopyAuthorLegacyLabel => '历史匿名评价';

  @override
  String get courseCopyRelatedTeacherCoursesTitle => '同教师其他课程';

  @override
  String get courseCopyRelatedOtherTeachersTitle => '同课程其他教师';

  @override
  String get courseCopyRelatedEmpty => '暂无相关内容';

  @override
  String get courseCopyRelationEquivalent => '等价';

  @override
  String get courseCopyRelationRenamed => '改名';

  @override
  String get courseCopyRelationSplit => '拆分';

  @override
  String get courseCopyRelationMerged => '合并';

  @override
  String get courseCopyRelationRelated => '相关';

  @override
  String get courseCopySummaryConsensusStrongRecommend => '强烈推荐';

  @override
  String get courseCopySummaryConsensusRecommend => '推荐';

  @override
  String get courseCopySummaryConsensusNeutral => '褒贬不一';

  @override
  String get courseCopySummaryConsensusCautious => '谨慎选择';

  @override
  String get courseCopySummaryConsensusNotRecommend => '不推荐';

  @override
  String get courseCopySummaryConsensusTextStrongRecommend => '多数同学强烈推荐这门课程。';

  @override
  String get courseCopySummaryConsensusTextRecommend => '多数同学推荐这门课程。';

  @override
  String get courseCopySummaryConsensusTextNeutral => '同学们对这门课程的评价褒贬不一。';

  @override
  String get courseCopySummaryConsensusTextCautious => '多数同学建议谨慎选择这门课程。';

  @override
  String get courseCopySummaryConsensusTextNotRecommend => '多数同学不推荐这门课程。';

  @override
  String get topicJoinDiscussion => '参与讨论';

  @override
  String get updateCheck => '检查更新';

  @override
  String get updateAvailable => '发现新版本';

  @override
  String get updateLatest => '已是最新版本';

  @override
  String get updateFailed => '暂时无法检查或下载更新，请稍后重试。';

  @override
  String get updateDownload => '下载更新';

  @override
  String get updateSkip => '忽略此版本';

  @override
  String get updateLater => '稍后';

  @override
  String get updatePreparing => '正在选择最快的下载来源…';

  @override
  String get updateDownloading => '正在下载…';

  @override
  String get updateReady => '更新已验证，可以开始安装。';

  @override
  String get updateInstall => '安装更新';

  @override
  String get updatePermission => '请允许 YourTJ 安装应用，然后返回并再次点击安装。';

  @override
  String get updateRetry => '重试';

  @override
  String get updateCancelDownload => '取消下载';

  @override
  String get updateIncomplete => '更新未完成。请检查网络连接后重试。';

  @override
  String get updateOpenAppStore => '前往 App Store';

  @override
  String get updateOpenTestFlight => '在 App Store 查看 TestFlight';

  @override
  String get updateTestFlightInstructions =>
      '此链接会打开 TestFlight 的 App Store 页面。若已安装 TestFlight，请打开它并查看 YourTJ 的测试版更新。';

  @override
  String get updateOpenPermissionSettings => '前往安装权限设置';

  @override
  String get updateChannelUnknown => '无法确认当前更新渠道。你仍可在“关于”中查看更新记录。';

  @override
  String get releaseNotes => '本次更新';

  @override
  String get releaseNotesHistory => '更新记录';

  @override
  String get releaseNotesEmpty => '暂时没有可用的更新说明。';

  @override
  String get releaseNotesEarlier => '还包含此前版本的其他改进。';

  @override
  String get releaseNotesIncomplete => '此前版本的更新记录不完整，本提示仅显示目标版本的内容。';

  @override
  String get releaseHistoryIncomplete => '此发布渠道的可用更新记录不完整。';

  @override
  String get releaseNotesMore => '查看全部更新内容';

  @override
  String get releaseNotesFewer => '收起';

  @override
  String releaseNotesShowRemaining(int count) {
    return '展开其余 $count 项更新';
  }

  @override
  String get releaseNotesRequired => '重要提示';

  @override
  String get releaseNotesHistoryError => '暂时无法读取更新记录。';

  @override
  String get releaseNotesKindFeature => '新功能';

  @override
  String get releaseNotesKindImprovement => '体验改进';

  @override
  String get releaseNotesKindFix => '问题修复';

  @override
  String get releaseNotesKindSecurity => '安全更新';

  @override
  String get settingsPushConsent =>
      '开启后通过 Apple（iOS）或极光及手机厂商（Android）发送系统通知，会处理设备推送标识及通知内容。';

  @override
  String get settingsPushUnsupported => '此构建尚未配置推送服务';

  @override
  String get settingsPushServerDisabled => '服务器尚未启用此设备的推送通道，点击重试';

  @override
  String get settingsPushFailed => '推送注册失败，请检查网络后点击重试';

  @override
  String get settingsPushPrivacy => '极光推送隐私说明（Android）';

  @override
  String get accountFollowing => '正在关注';

  @override
  String get accountFollowers => '关注者';

  @override
  String get publishMomentHint => '记录校园里值得分享的这一刻';

  @override
  String get publishArticleHint => '写下经验、故事与思考';

  @override
  String get publishQuestionHint => '描述你的疑问，让大家一起想办法';

  @override
  String get accountContent => '我的内容';

  @override
  String get commonEndOfList => '已经到底了';

  @override
  String get campusTools => '校园工具';

  @override
  String get campusCoursesTitle => '发现好课';

  @override
  String get campusCoursesEmpty => '还没有课程评价，去课程目录逛逛吧';

  @override
  String get notificationsEmptyDescription => '新的回复、提及和关注会出现在这里。先去看看校园里的新鲜事吧。';

  @override
  String get draftsEmptyDescription => '还没写完的想法可以存成草稿，随时回来继续。';

  @override
  String get messagesSending => '发送中…';

  @override
  String get messagesSent => '已发送';

  @override
  String get messagesFailed => '发送失败';

  @override
  String get messagesRetry => '重新发送';

  @override
  String get draftLocalSaved => '已保存到本机';

  @override
  String get draftLocalSaving => '正在保存…';

  @override
  String get draftLocalSaveFailed => '本机保存失败，请重试';

  @override
  String get draftLocalRestored => '已恢复上次未完成的内容';

  @override
  String get draftLocalSection => '本机草稿';

  @override
  String get draftCloudSection => '云端草稿';

  @override
  String get draftKeepAndLeave => '保存并离开';

  @override
  String get draftDeleteLocal => '删除本机草稿';

  @override
  String get draftLocalOnly => '仅保存在这台设备';

  @override
  String get searchRecent => '最近搜索';

  @override
  String get searchClearRecent => '清空记录';

  @override
  String get searchCourses => '搜索课程';

  @override
  String get searchWiki => '搜索 Wiki';

  @override
  String get searchIdleHint => '搜索帖子、用户和分类，最近的搜索会显示在这里。';

  @override
  String searchFor(String query) {
    return '搜索“$query”';
  }

  @override
  String searchCoursesFor(String query) {
    return '在课程中搜索“$query”';
  }

  @override
  String searchWikiFor(String query) {
    return '在 Wiki 中搜索“$query”';
  }

  @override
  String get searchRemoveRecent => '从最近搜索中移除';

  @override
  String get searchSeeAll => '查看全部';

  @override
  String searchNoResults(String query) {
    return '没有找到“$query”的相关结果';
  }

  @override
  String get searchNoResultsHint => '换个关键词试试，或者在课程和 Wiki 中搜索。';

  @override
  String get refreshFailedRetained => '刷新失败，已保留当前内容';

  @override
  String get scheduleOpenWebShort => '网页版';

  @override
  String get settingsProfileLinks => '网站与社交链接';

  @override
  String get settingsAvatarSources => '选择预设头像或上传图片';

  @override
  String get settingsEmailChangeStaged => '激活邮件已发送到新邮箱，请查收并完成验证。';

  @override
  String settingsEmailPending(String email) {
    return '待确认：$email';
  }

  @override
  String get campusOfficialTitle => '我的校园 · 官方身份';

  @override
  String get campusOfficialSubtitle => '绑定同济账号，查看课表、成绩与校园消息';

  @override
  String get campusToday => '今天';

  @override
  String get campusTimetable => '学校课表';

  @override
  String get campusAcademics => '学业记录';

  @override
  String get campusMessages => '学校通知';

  @override
  String get campusCalendars => '校历';

  @override
  String get campusConnection => '身份连接';

  @override
  String get campusExplore => '探索校园';

  @override
  String get campusTodayCourses => '今日课表';

  @override
  String get campusNoClasses => '今天没有排课，好好享受这一天。';

  @override
  String get campusNoNotices => '暂时没有校园消息';

  @override
  String get campusAllNotices => '全部消息';

  @override
  String get campusBind => '连接同济身份';

  @override
  String get campusReauthorize => '更新学校授权';

  @override
  String get campusReplace => '更换绑定身份';

  @override
  String get campusUnbind => '解绑身份';

  @override
  String get campusUnbindBody =>
      '将删除校园凭据并停用该同济身份登录。账号邮箱和论坛内容保留，可通过邮箱找回设置密码，之后也可重新绑定。';

  @override
  String get campusConfirmBinding => '确认绑定';

  @override
  String get campusConfirmUpdate => '确认更新授权';

  @override
  String get campusConfirmBody => '学校认证已完成，请核对身份。确认后此身份可用于登录，换绑时替换原身份，账号邮箱不变。';

  @override
  String get campusPrivacy => '一个账号绑定一个官方身份。姓名、校历和课表会保存在本设备，供离线查看；可在下方清除。';

  @override
  String get campusDisabled => '本站尚未启用校园连接';

  @override
  String get campusUnavailable => '学校暂未提供可用数据，请稍后重试。';

  @override
  String get campusUpstreamUnavailable => '学校服务暂时不可用，请稍后重试。';

  @override
  String get campusRulesAIUnavailable => 'AI 暂不可用，请检查“AI 课程总结”的模型连接配置，或手动添加规则。';

  @override
  String get campusRulesAIOutput => 'AI 未生成有效规则，请补充完整日期和教学对应关系后重试，或手动编辑。';

  @override
  String get campusRulesLimited => 'AI 调用较频繁，请稍后再试。';

  @override
  String get campusNoData => '暂无记录';

  @override
  String get campusAuthRequired => '学校授权需要更新，身份绑定仍然保留。';

  @override
  String get campusIdentityConflict => '该身份已被绑定，或连接已变化。请刷新后重试。';

  @override
  String get campusAuthExpired => '本次授权已过期，请重新发起。';

  @override
  String get campusMessageUnavailable => '该消息已不可用，请刷新消息列表。';

  @override
  String get campusMorning => '早上好';

  @override
  String get campusNoon => '中午好';

  @override
  String get campusAfternoon => '下午好';

  @override
  String get campusEvening => '晚上好';

  @override
  String get campusNight => '夜深了';

  @override
  String get campusWish1 => '愿你今天的灵感，比校园网信号还稳定。';

  @override
  String get campusWish2 => '今天的好运已在路上，可能正在等红灯。';

  @override
  String get campusWish3 => '为什么数学书总是不开心？因为它有太多问题。';

  @override
  String get campusWish4 => '允许自己慢一点，树也不是一天长高的。';

  @override
  String get campusAnotherWish => '换一句';

  @override
  String get campusWeekUnknown => '教学周暂不可用';

  @override
  String get campusCreditProgress => '学分进度';

  @override
  String get campusGradeTrend => '学期平均绩点';

  @override
  String get campusCet => '四六级成绩';

  @override
  String get campusCourses => '课程成绩';

  @override
  String get campusSchoolLogin => '学校官方登录';

  @override
  String get campusUpstreamGaps => '体测、健康与调课暂未取得可用数据；考试接口未获当前应用授权。';

  @override
  String get campusExportCalendar => '导出课程日历';

  @override
  String get campusExportingCalendar => '正在导出…';

  @override
  String get campusExportCalendarHint =>
      '导出整个学期的 .ics 文件，可保存或分享至其他日历 App；不会自动同步调课。文件包含课程和上课地点。';

  @override
  String get campusCalendarIncomplete => '校历日期、课程周次或节次信息不完整，暂时无法准确导出。请刷新后重试。';

  @override
  String get campusCalendarEmpty => '本学期没有可导出的课程安排。';

  @override
  String get campusApplyAdjustments => '开启调休规则';

  @override
  String get campusApplyAdjustmentsHint => '按管理员确认的放假与补课日期导出；未设置时使用原课表。';

  @override
  String get campusCalendarRules => '查看已发布的调休规则';

  @override
  String get campusCalendarRulesHint =>
      '今日课表和开启调休的日历导出应用已发布规则；周课表保留学校原始安排。刷新或导出时读取最新规则。';

  @override
  String get campusNoCalendarRules => '管理员尚未设置调休，按学校原课表导出。';

  @override
  String campusMakeupDate(String original, String actual) {
    return '$actual 上 $original 的课';
  }

  @override
  String get loginTongji => '同济统一认证登录';

  @override
  String get loginTongjiHint =>
      '首次认证后填写用户名和密码完成注册，自动绑定“学号@tongji.edu.cn”并连接校园，无需再次验证邮箱。';

  @override
  String get loginTongjiPolicies => '继续即表示同意本站公布的条款：';

  @override
  String get linkPreviewExternalTitle => '即将离开 YourTJ';

  @override
  String linkPreviewExternalBody(String domain) {
    return '你将前往 $domain。请确认网址，并谨慎输入账号、验证码或支付信息。';
  }

  @override
  String get linkPreviewRememberDomain => '本次浏览期间不再询问此域名';

  @override
  String get linkPreviewContinue => '继续访问';

  @override
  String linkPreviewAuthorArtist(String author) {
    return '艺术家：$author';
  }

  @override
  String linkPreviewAuthorUploader(String author) {
    return 'UP主：$author';
  }

  @override
  String get linkPreviewCampusFallbackTitle => '校园网';

  @override
  String get linkPreviewCampusFallbackDescription => '需校园网络访问';

  @override
  String get linkPreviewPlatformAppleMusic => 'Apple Music';

  @override
  String get linkPreviewPlatformBilibili => '哔哩哔哩';

  @override
  String get linkPreviewResourceTypeAlbum => '专辑';

  @override
  String get linkPreviewResourceTypeSong => '歌曲';

  @override
  String get linkPreviewResourceTypeVideo => '视频';

  @override
  String campusTodayMakeup(String name, String date) {
    return '$name：今天按 $date 的课表上课。';
  }

  @override
  String campusTodayHoliday(String name) {
    return '$name：今天放假停课。';
  }

  @override
  String campusTodayMoved(String name) {
    return '$name：今天的课程已调整至其他日期。';
  }

  @override
  String get campusRulesUnavailable => '暂时无法读取调休规则，请稍后重试，或关闭调休后导出原课表。';

  @override
  String get planSyncTitle => '处理方案冲突';

  @override
  String get planSyncBody => '其他设备也修改了这些内容。请选择每项要保留的值，其余修改会自动合并。';

  @override
  String get planSyncLocal => '保留本地';

  @override
  String get planSyncRemote => '使用云端';

  @override
  String get planSyncDeleted => '已删除';

  @override
  String get planSyncPlan => '方案';

  @override
  String get planSyncName => '名称';

  @override
  String get planSyncCreatedAt => '创建时间';

  @override
  String get planSyncCourse => '课程';

  @override
  String get planSyncEvent => '自定义事件';

  @override
  String get planSyncLabel => '事件名称';

  @override
  String get planSyncDay => '星期';

  @override
  String get planSyncSections => '节次';

  @override
  String get planSyncWeeks => '周次';

  @override
  String get planSyncApply => '合并并保存';

  @override
  String get planSyncDrafts => '恢复草稿';

  @override
  String get planSyncDraftHint => '这些草稿仅保存在此设备，不占云端方案额度。恢复时会创建新方案。';

  @override
  String get planSyncRestore => '恢复为新方案';

  @override
  String get planSyncAdopt => '将此设备的本地方案同步到当前账号';

  @override
  String get planSyncAdoptHint => '本地方案尚未归属当前账号，确认后才会上传。';

  @override
  String get planSyncCapacity => '云端最多保存十套方案，请先腾出空间后重试。';

  @override
  String get planSyncRejected => '保存被拒绝：当前账号不可写入，或方案数据未通过校验。';

  @override
  String get planSyncArchived => '本地修改已保存为恢复草稿。';

  @override
  String get privateNoteEdit => '编辑备注';

  @override
  String get privateNoteLabel => '私有备注';

  @override
  String get privateNoteHint => '仅自己可见，最多 64 个字符；留空保存即可清除。';

  @override
  String get badgeDisplayTitle => '资料卡展示徽章';

  @override
  String get badgeDisplayHint => '最多展示 5 枚，可全部取消；与头像佩戴徽章独立。';

  @override
  String get badgeDisplayUp => '上移';

  @override
  String get badgeDisplayDown => '下移';

  @override
  String get notificationsMarkRead => '标为已读';

  @override
  String get scheduleWidgetSettingsTitle => '桌面课表小组件';

  @override
  String get scheduleWidgetPrivacyDescription =>
      '小组件会展示本机课表中的课程名称、时间、教师和地点，也会展示你自建格子的名称和地点（不含备注）。同意后，刷新课表会将这些内容同步到桌面。';

  @override
  String get scheduleWidgetRefresh => '从离线课表刷新';

  @override
  String get scheduleWidgetClear => '清除桌面数据';

  @override
  String get scheduleWidgetCleared => '已清除桌面课表数据';

  @override
  String get scheduleWidgetDiagnostics => '刷新诊断';

  @override
  String get scheduleWidgetDiagnosticsDescription =>
      '如果日期或课程状态更新较慢，请检查系统对 YourTJ 的后台运行和电量设置；不同设备的菜单名称可能不同。';

  @override
  String get scheduleWidgetTransparencyTitle => '小组件背景透明度';

  @override
  String get scheduleWidgetTransparencyDescription =>
      '调高后会透出更多桌面背景。范围为 0%–15%，兼顾透出壁纸与课程文字辨识。';

  @override
  String campusSnapshotUpdated(String time) {
    return '设备快照更新于 $time';
  }

  @override
  String get campusSnapshotStale => '快照可能已过期，请刷新获取最新数据。';

  @override
  String get campusSnapshotOffline => '连接核验失败，正在显示本设备快照。';

  @override
  String get campusSnapshotRefreshFailed => '部分数据更新失败，保留上次可用内容。';

  @override
  String get campusDataNeedsRefresh => '此内容尚未更新，请手动刷新。';

  @override
  String get campusCacheClear => '清除校园缓存';

  @override
  String get campusCacheClearDescription => '清除本设备的校园快照和桌面课表。草稿、排课方案与学校绑定不受影响。';

  @override
  String get campusCacheCleared => '校园缓存已清除';

  @override
  String get campusCacheClearFailed => '部分缓存未能清除，请重试。';

  @override
  String get scheduleTimeAxis => '节次';

  @override
  String scheduleEmptyCell(String day, int section) {
    return '$day，第 $section 节，选课';
  }

  @override
  String scheduleSectionsN(String range) {
    return '第 $range 节';
  }

  @override
  String get scheduleGridScrollHint => '左右滑动查看整周课表';

  @override
  String get coursesFilterSearchHint => '搜索筛选项';

  @override
  String get coursesFilterNoMatches => '没有匹配的筛选项';

  @override
  String get coursesClearSelection => '清空选择';

  @override
  String get coursesResetSearch => '重置搜索和筛选';

  @override
  String get coursesFilterLoadFailed => '筛选项加载失败，请重试。';

  @override
  String get coursesPaginationStalled => '暂未获取到更多课程，请重试本页。';

  @override
  String get messagesNewMessages => '有新消息，回到底部';

  @override
  String get messagesReadSyncFailed => '已读状态未同步；你的未读消息会保留。';

  @override
  String get messagesReadUnavailable => '服务器暂不支持逐条已读；未读消息会保留。';

  @override
  String get messagesDraftLabel => '草稿';

  @override
  String get messagesDraftStorageFailed => '无法读取或保存本机私信草稿，请重试。';

  @override
  String get draftCollapse => '收起';

  @override
  String get draftKindNew => '新话题';

  @override
  String get draftKindServer => '云端草稿的本机副本';

  @override
  String get draftKindEdit => '话题修改';

  @override
  String get draftKindReply => '回复';

  @override
  String get draftLocalEmpty => '未完成的创作会保存在本机，显示在这里。';

  @override
  String get draftReplyLeaveUnsaved =>
      '最新回复修改未能保存。可以继续编辑并重试，或放弃这些修改后离开；已有的本机副本仍会保留。';

  @override
  String get publishMediaQueueTitle => '照片上传';

  @override
  String get publishMediaPendingWarning => '仍有未上传的图片。请完成上传或移除后，再保存、发布、切换类型或离开。';

  @override
  String get publishMediaTemporary => '待上传图片只在本次编辑中保留，应用关闭后需重新选择。';

  @override
  String get publishMediaUploading => '正在上传';

  @override
  String get publishMediaWaiting => '等待前一张图片';

  @override
  String get publishMediaSavedPartial => '文字和已上传图片已保存到本机';

  @override
  String get draftSearchHint => '搜索标题和正文';

  @override
  String get draftSearchScope => '搜索本机草稿与当前云端列表。';

  @override
  String draftMatchCount(int count) {
    return '当前显示 $count 份草稿';
  }

  @override
  String get draftNoMatches => '没有符合这些条件的草稿。';

  @override
  String get draftClearFilters => '清空搜索与筛选';

  @override
  String get draftDeleteDone => '本机草稿已删除，可撤销最近一次删除。';

  @override
  String get draftDeleteRestored => '已恢复本机草稿';

  @override
  String get draftRestoreConflict => '已有本机副本，已保留其内容。';

  @override
  String get draftRestoreFailed => '恢复失败，请再次点击撤销。';

  @override
  String get settingsDataStorage => '数据与存储';

  @override
  String get settingsProfileDisplay => '个人资料与展示';

  @override
  String get settingsNotSet => '未设置';

  @override
  String get settingsUnsavedTitle => '放弃未保存的更改？';

  @override
  String get settingsUnsavedBody => '更改尚未保存，返回后将丢弃这些内容。';

  @override
  String get settingsKeepEditing => '继续编辑';

  @override
  String get settingsDiscardChanges => '放弃更改';

  @override
  String get settingsPushPreference => '允许推送通知';

  @override
  String get settingsPushDelivery => '此设备送达状态';

  @override
  String get settingsPushReady => '可以接收通知';

  @override
  String get settingsPushOff => '尚未开启';

  @override
  String get settingsPushIOSConsent => '通过 Apple 推送通知服务接收通知，会处理设备推送标识及通知内容。';

  @override
  String get settingsPushAndroidConsent => '通过极光及手机厂商接收通知，会处理设备推送标识及通知内容。';

  @override
  String get settingsDeviceUnknown => '其他设备';

  @override
  String get settingsDeviceCurrent => '当前设备';

  @override
  String get badgeDisplayReorder => '拖动调整展示顺序';

  @override
  String badgeDisplaySelectedCount(int count) {
    return '已展示 $count/5';
  }

  @override
  String get sortFollowing => '关注';

  @override
  String get notificationsUnreadEmpty => '暂无未读通知';

  @override
  String get notificationsUnreadEmptyDescription => '所有通知都已查看。';

  @override
  String get homeAllCategories => '全部分类';

  @override
  String get sortNew => '新发布';

  @override
  String get profileRoleAdminDescription => '维护社区秩序，保障论坛正常运行。';

  @override
  String profileBadgeEarnedOn(String date) {
    return '获得于 $date';
  }

  @override
  String settingsProfilePartialSave(String saved) {
    return '已保存：$saved。其余修改仍保留，请重试保存。';
  }

  @override
  String get userBlock => '屏蔽用户';

  @override
  String get userUnblock => '取消屏蔽';

  @override
  String get userBlocks => '已屏蔽用户';

  @override
  String get userBlockExplanation =>
      '屏蔽后，你们无法互发新私信，也不会收到彼此的互动通知。公开内容和历史私信仍保留，方便核查与举报。';

  @override
  String get userBlocksEmpty => '尚未屏蔽任何用户';

  @override
  String get messageCopied => '已复制';

  @override
  String get messageReply => '回复';

  @override
  String get messagesJumpToQuotedMessage => '跳转到引用消息';

  @override
  String get messagesReturnToReplySource => '返回刚才位置';

  @override
  String get messageReplyCancel => '取消回复';

  @override
  String get messageReplySelf => '我';

  @override
  String get messageReport => '举报私信';

  @override
  String get messageReportPrivacy => '提交后，站点管理员可以查看这条私信及你的说明，用于处理举报。不会提交整段会话。';

  @override
  String get contentReport => '举报内容';

  @override
  String get reportSpam => '垃圾信息';

  @override
  String get reportAbuse => '辱骂或骚扰';

  @override
  String get reportIllegal => '违法内容';

  @override
  String get reportIrrelevant => '无关内容';

  @override
  String get reportOther => '其他';

  @override
  String get messageActions => '消息操作';

  @override
  String get messageForwardIndividualLimit => '超过 10 条消息时使用合并转发。';

  @override
  String get messageForward => '转发';

  @override
  String get messageSelect => '多选';

  @override
  String messagesSelected(int count) {
    return '已选 $count 条';
  }

  @override
  String get messageForwardTitle => '转发消息';

  @override
  String get messageForwardIndividual => '逐条转发';

  @override
  String get messageForwardMerged => '合并转发';

  @override
  String get messageForwardExplanation => '所选消息会复制给接收者；合并转发会附上原发送者名称和时间。';

  @override
  String messageForwardTargets(int count) {
    return '转发给 $count 人';
  }

  @override
  String get messageForwardConfirm => '确认转发';

  @override
  String get messageForwardSuccess => '已发送';

  @override
  String get messageForwardFailed => '未发送';

  @override
  String get messageForwardPending => '待发送';

  @override
  String get messageForwardSending => '正在发送';

  @override
  String get messageForwardRetry => '重试未完成的转发';

  @override
  String get messageForwardResume => '继续转发';

  @override
  String messageForwardLimit(int count) {
    return '最多选择 $count 条消息';
  }

  @override
  String messageForwardRecipientLimit(int count) {
    return '最多选择 $count 位接收者';
  }

  @override
  String get messageForwardHistory => '聊天记录';

  @override
  String messageForwardCount(int count) {
    return '共 $count 条消息';
  }

  @override
  String get messageForwardEmptyRecipients => '暂无可转发的会话或联系人';

  @override
  String get messageForwardCancelRemaining => '放弃剩余转发';

  @override
  String get messageForwardAbandonNotice =>
      '已发送的消息会保留。未确认送达的消息可能已被接收；再次新建转发可能产生重复。';

  @override
  String get messageForwardSearch => '搜索会话或联系人';

  @override
  String get messageForwardChooseTargets => '选择接收者';

  @override
  String get draftDeleteCloud => '删除云端草稿';

  @override
  String get draftDeleteLocalConfirm => '只删除这份本机副本，不影响云端草稿和已发布内容。留在本页时可撤销本次删除。';

  @override
  String get draftDeleteCloudConfirm =>
      '云端内容会移入回收站，符合恢复条件时可在 30 天内恢复。本机恢复副本会保留。';

  @override
  String get draftDeleteCloudFailed => '未能删除这份云端草稿，列表已保留，请重试。';

  @override
  String get draftDeleteCloudDone => '云端草稿已移入回收站，本机副本已保留。';

  @override
  String get draftOpenRecycleBin => '打开回收站';

  @override
  String get draftCloudLimit => '此页最多加载最近 100 份云端草稿，删除后会刷新并显示后续草稿。';

  @override
  String get topicShareImage => '生成分享图片';

  @override
  String get shareImageTitle => '分享图片';

  @override
  String get shareImageTheme => '主题';

  @override
  String get shareImageThemePaper => '纸白';

  @override
  String get shareImageThemeSand => '暖砂';

  @override
  String get shareImageThemeBlue => '晴蓝';

  @override
  String get shareImageThemeMint => '薄荷';

  @override
  String get shareImageThemeDark => '深色';

  @override
  String get shareImageGenerating => '正在生成图片…';

  @override
  String get reviewDislike => '无用';

  @override
  String get courseReviewShare => '分享';

  @override
  String get courseReviewShareImage => '生成分享图片';

  @override
  String get courseReviewReportReasonHint => '请选择举报理由';

  @override
  String get courseReviewReportNoteLabel => '补充说明';

  @override
  String get courseReviewTemplates => '评价模板';

  @override
  String get courseReviewTemplateApply => '应用';

  @override
  String get courseReviewTemplateReplaceTitle => '替换现有内容？';

  @override
  String get courseReviewTemplateReplaceBody => '现有评价内容将被模板替换。';

  @override
  String get courseReviewTemplateKeepEditing => '继续编辑';

  @override
  String get courseReviewTemplateComprehensiveName => '综合评价';

  @override
  String get courseReviewTemplateComprehensiveDescription =>
      '从课程、教师、工作量、考核和建议几个方面评价。';

  @override
  String get courseReviewTemplateQuickName => '简短评价';

  @override
  String get courseReviewTemplateQuickDescription => '简要概括课程整体体验。';

  @override
  String get courseReviewTemplateTeacherFocusedName => '教师评价';

  @override
  String get courseReviewTemplateTeacherFocusedDescription => '重点评价教学风格、进度和交流。';

  @override
  String get courseReviewTemplateExamFocusedName => '考核评价';

  @override
  String get courseReviewTemplateExamFocusedDescription => '介绍考试、作业和评分方式。';

  @override
  String get courseReviewTemplateWorkloadName => '工作量评价';

  @override
  String get courseReviewTemplateWorkloadDescription => '介绍每周工作量和时间投入。';

  @override
  String get courseReviewTemplateBlankName => '空白模板';

  @override
  String get courseReviewTemplateBlankDescription => '从空白评价开始。';

  @override
  String get courseReviewContentLimitError => '评价内容最多 2000 个字符。';

  @override
  String courseReviewCharacterCount(Object count) {
    return '$count/2000';
  }

  @override
  String get shareImageTooLong => '帖子内容过长，无法生成分享图片。';

  @override
  String get shareImageFailed => '分享图片失败，请稍后重试。';

  @override
  String get moderationBlockedTitle => '内容未发布';

  @override
  String get moderationBlockedPolicyHint =>
      '请检查图片和文字是否符合社区规范，删除或替换可能不合适的部分后再发布。如果你认为判断有误，可以联系管理员。';

  @override
  String get moderationBlockedExternalHint =>
      '本站不显示站外图片。请先保存图片，再通过编辑器上传到本站，然后重新发布。';

  @override
  String get moderationBlockedDraftKept => '你的文字和图片仍保留在编辑器中。';

  @override
  String get moderationBlockedBack => '返回修改';

  @override
  String get notificationReviewApproved => '你的内容已通过审核，现在所有人都能看到它';

  @override
  String get notificationReviewRejected => '你的内容未通过审核，不会公开显示';

  @override
  String get topicPendingReviewBanner => '这篇内容正在审核，目前只有你和审核员能看到。通过后所有人可见。';

  @override
  String get topicPendingReviewBannerModerator => '这篇内容正在等待审核，其他读者暂时看不到。';

  @override
  String get topicPendingReviewReply => '审核中 · 通过审核前，只有你和审核员能看到这条回复。';

  @override
  String get contentReviewBlocked => '未通过审核';

  @override
  String get contentReviewRetry => '修改并重新提交';

  @override
  String get contentReviewLive => '之前公开的版本仍然可见，这次修改没有公开。';

  @override
  String get contentReviewView => '查看内容';

  @override
  String get contentReviewPending => '审核中';

  @override
  String get notificationReviewPending => '你的内容正在等待人工审核';

  @override
  String get notificationReviewPendingDetail =>
      '我们会尽快处理，审核结果会通知你。等待期间你可以查看或修改内容。';

  @override
  String get notificationReviewRejectedDetail =>
      '它不会公开显示。你可以在内容管理修改后重新提交。如果认为判断有误，可申诉的条目会显示「申诉」按钮；Wiki 首楼和冻结账号不支持申诉。';

  @override
  String get contentReviewReasonLabel => '审核说明';

  @override
  String get contentReviewSheetTitle => '审核结果';

  @override
  String get appealAction => '申诉';

  @override
  String get appealFormTitle => '申诉这次审核结果';

  @override
  String get appealFormIntro => '觉得判断有误？版主会对照原文重新复核。申诉不会改动内容，想修改请用「修改并重新提交」。';

  @override
  String get appealReasonLabel => '申诉理由';

  @override
  String get appealReasonPlaceholder => '例如：这段话引用的是课程原文，并不是针对任何人。';

  @override
  String get appealOncePerVersion => '每个版本只能申诉一次。';

  @override
  String get appealSubmit => '提交申诉';

  @override
  String get appealSubmitted => '申诉已提交，结果会通过通知告诉你。';

  @override
  String get appealSubmitFailed => '申诉没有提交成功。检查网络后再试一次，你写的理由还在。';

  @override
  String get appealYourReason => '你的申诉理由';

  @override
  String get appealReviewerNote => '版主说明';

  @override
  String get appealNoReviewerNote => '版主没有填写说明。';

  @override
  String appealSubmittedAt(String time) {
    return '提交于 $time';
  }

  @override
  String appealDecidedAt(String time) {
    return '处理于 $time';
  }

  @override
  String get appealStatePendingTitle => '申诉复核中';

  @override
  String get appealStatePendingBody =>
      '版主会对照原文复核，结果会通过通知告诉你。在此期间修改并重新提交，这次申诉会失效。';

  @override
  String get appealStateApprovedTitle => '申诉已通过';

  @override
  String get appealStateApprovedBody => '内容已经公开，所有人都能看到。';

  @override
  String get appealStateRejectedTitle => '申诉未通过';

  @override
  String get appealStateRejectedBody => '这个版本不能再申诉了。修改后重新提交，会进入新的审核。';

  @override
  String get appealStateStaleTitle => '申诉已失效';

  @override
  String get appealStateStaleBody => '复核前内容已修改或不再可见，这次申诉不会再处理。';

  @override
  String get appealEditWarning => '修改并重新提交后，正在复核的申诉会失效。';

  @override
  String get appealEditAnyway => '继续修改';

  @override
  String get notificationAppealSubmitted => '申诉已提交，等待版主复核';

  @override
  String get notificationAppealApproved => '申诉通过，内容已公开';

  @override
  String get notificationAppealRejected => '申诉未通过';

  @override
  String get notificationAppealStale => '申诉已失效';

  @override
  String get notificationAppealSubmittedDetail =>
      '复核结果会通知你。在此期间修改并重新提交，这次申诉会失效。';

  @override
  String get notificationAppealApprovedDetail => '现在所有人都能看到它。';

  @override
  String get notificationAppealRejectedDetail => '可以在内容管理查看版主的说明，修改后重新提交。';

  @override
  String get notificationAppealStaleDetail => '复核前内容已修改或不再可见，这次申诉不再处理。';

  @override
  String get anonymousIdentity => '匿名身份';

  @override
  String get anonymousBoundary =>
      '每个账号只有一个匿名身份，花名确认后一年内不能更改。匿名身份不能登录、私信或关注他人；点赞和投票仍按账号计算，切换身份不会多算一次。';

  @override
  String get anonymousRetry => '重试';

  @override
  String get anonymousUnavailable => '匿名身份暂时不可用';

  @override
  String get anonymousPublishAs => '发布身份';

  @override
  String get anonymousMember => '主账号';

  @override
  String get anonymousSetup => '设置匿名身份';

  @override
  String get anonymousNext => '下一页';

  @override
  String get anonymousPersonaLabel => '匿名身份';

  @override
  String get anonymousManage => '管理匿名身份';

  @override
  String get sortForYou => '为你推荐';

  @override
  String get feedReasonFollowing => '来自你关注的人';

  @override
  String get feedReasonCategory => '你参与过的分类';

  @override
  String get feedReasonNewReply => '有新回复';

  @override
  String get feedReasonRecent => '最近发布';

  @override
  String get sortDaily => '今日热榜';

  @override
  String get anonymousPurpose => '用一个固定的花名发帖和回复，别人看不到你的主账号。';

  @override
  String get anonymousSettingsHint => '用固定花名发言，不显示主账号';

  @override
  String get anonymousIntroTitle => '先选一个花名';

  @override
  String get anonymousConfirmHint => '每个账号只有一个匿名身份。确认后一年内不能换花名。';

  @override
  String get anonymousPrivacySummary =>
      '其他用户和普通版主看不到你的主账号。少数获授权的管理员处理违规时可以查看，每次都要填写理由并留下记录。注销账号后，这条对应关系仍会保留。';

  @override
  String get anonymousRules => '查看完整规则';

  @override
  String get anonymousChooseName => '选一个花名';

  @override
  String get anonymousRefreshNames => '换一批';

  @override
  String anonymousDrawsRemaining(int remaining) {
    return '今天还能换 $remaining 批';
  }

  @override
  String anonymousBatchNumber(int number) {
    return '第 $number 批';
  }

  @override
  String get anonymousPreviousBatches => '已生成的批次';

  @override
  String get anonymousNamePreview => '你将使用的花名';

  @override
  String get anonymousConfirmName => '使用这个花名';

  @override
  String get anonymousInactive => '已停用';

  @override
  String get anonymousReady => '可用';

  @override
  String anonymousLockedUntil(String date) {
    return '$date 后可以换花名';
  }

  @override
  String get anonymousNameLockHint => '确认后一年内不能换花名。';

  @override
  String get anonymousShowContent => '在主页展示我的发言';

  @override
  String get anonymousShowContentDescription =>
      '关闭后，匿名主页只显示花名和头像。帖子和回复在原处照常显示。';

  @override
  String get anonymousProfileContentHidden => '这位成员的发言不在主页展示';

  @override
  String get agentRepliesAllow => '允许机器人回复';

  @override
  String get agentRepliesOff => '已关闭机器人回复';

  @override
  String get anonymousTag => '匿名';

  @override
  String get anonymousTagOwn => '你的匿名身份';

  @override
  String get anonymousIntroBody => '花名和头像会代替你的主账号，显示在帖子和回复上。';

  @override
  String get anonymousGenerateNames => '生成花名';

  @override
  String anonymousBatchOf(int number, int total) {
    return '第 $number 批，共 $total 批';
  }

  @override
  String get anonymousPreviewCaption => '别人会这样看到你';

  @override
  String get anonymousPreviewPlaceholder => '从下面挑一个花名';

  @override
  String get anonymousRestricted => '已被限制';

  @override
  String anonymousQuota(String date) {
    return '今天的次数用完了，$date 恢复。已生成的花名仍可选择。';
  }

  @override
  String get anonymousProfileContentHiddenOwn => '主页上的发言已隐藏';

  @override
  String get anonymousProfileContentHiddenOwnDescription =>
      '包括你在内，所有人都看不到这里的发言列表。帖子和回复在原处照常显示。';

  @override
  String get anonymousProfileOwnerHint =>
      '这是你的匿名身份。别人只能看到花名、头像和公开的发言，看不到你的主账号。';

  @override
  String get anonymousProfileMemberHint => '这位成员以匿名身份发言，主账号不公开。';

  @override
  String get anonymousProfileGuestHint => '本站成员的匿名身份，主账号不对外公开。';

  @override
  String get anonymousActiveLabel => '启用匿名身份';

  @override
  String get anonymousDisabledHint => '停用后不能用它发言，已发布的内容不受影响。';

  @override
  String get anonymousStatusRestricted => '已被管理员限制，暂时不能用它发言';

  @override
  String get anonymousStatusDisabled => '已停用，暂时不能用它发言';

  @override
  String get anonymousLinkabilityHint =>
      '用这个身份发的内容会集中在它的主页上，别人可能把它们联系起来；内容本身也可能透露你是谁。';

  @override
  String get anonymousViewProfile => '查看匿名主页';

  @override
  String get profilePrivacyTitle => '个人主页可见范围';

  @override
  String get profilePrivacyDescription => '选择谁能在你的个人主页上看到这些内容。';

  @override
  String get profilePrivacyScope =>
      '这里只控制个人主页的展示。你发布的内容和回复仍会出现在版块、搜索和原讨论中，关注数、粉丝数等统计也会继续显示。';

  @override
  String get profilePrivacyViewProfile => '查看我的主页';

  @override
  String get profilePrivacyTopics => '内容';

  @override
  String get profilePrivacyTopicsDescription => '你发布的内容列表';

  @override
  String get profilePrivacyActivity => '动态';

  @override
  String get profilePrivacyActivityDescription =>
      '回复等动态记录；其中的发布、点赞和关注记录还会分别遵循对应设置';

  @override
  String get profilePrivacyLikes => '赞过的内容';

  @override
  String get profilePrivacyLikesDescription => '你点赞过的内容列表';

  @override
  String get profilePrivacyFollowing => '关注列表';

  @override
  String get profilePrivacyFollowingDescription => '你关注的人';

  @override
  String get profilePrivacyFollowers => '粉丝列表';

  @override
  String get profilePrivacyFollowersDescription => '关注你的人';

  @override
  String get profilePrivacyBookmarksDescription => '你收藏的内容，始终只有你能看到';

  @override
  String get profilePrivacyEveryone => '所有人';

  @override
  String get profilePrivacyMembers => '登录用户';

  @override
  String get profilePrivacyFollowersOnly => '关注我的人';

  @override
  String get profilePrivacyMutual => '互相关注的人';

  @override
  String get profilePrivacySelf => '仅自己';

  @override
  String profilePrivacyAudienceTitle(String section) {
    return '谁能看到$section';
  }

  @override
  String get profilePrivacyLoadFailed => '无法加载个人主页可见范围。';

  @override
  String get profilePrivacySaved => '可见范围已保存到你的账号';

  @override
  String get profilePrivacySaveFailed => '未能保存，设置保持不变。请检查网络后重试。';

  @override
  String get profilePrivacyWidenTitle => '扩大可见范围？';

  @override
  String profilePrivacyWidenDescription(String section, String audience) {
    return '「$section」将改为「$audience」可见，之前隐藏期间的记录也会一并显示。';
  }

  @override
  String get profilePrivacyWidenConfirm => '扩大可见范围';

  @override
  String get profileHiddenTitle => '这部分内容未公开';

  @override
  String profileHiddenPrivate(String name) {
    return '$name 选择不在个人主页展示这部分内容。';
  }

  @override
  String profileHiddenSignin(String name) {
    return '$name 只向登录用户展示这部分内容。';
  }

  @override
  String profileHiddenFollowers(String name) {
    return '$name 只向关注者展示这部分内容，关注后即可查看。';
  }

  @override
  String profileHiddenFollowersGuest(String name) {
    return '$name 只向关注者展示这部分内容，登录并关注后即可查看。';
  }

  @override
  String profileHiddenMutual(String name) {
    return '$name 只向互相关注的人展示这部分内容。';
  }

  @override
  String get profileHiddenSignIn => '登录';

  @override
  String get profileOwnerMembers => '只有登录用户能看到这部分内容。';

  @override
  String get profileOwnerFollowers => '只有关注你的人能看到这部分内容。';

  @override
  String get profileOwnerMutual => '只有和你互相关注的人能看到这部分内容。';

  @override
  String get profileOwnerSelf => '只有你能看到这部分内容。';

  @override
  String get notificationsMentions => '提及';

  @override
  String get notificationsReplies => '回复';

  @override
  String get notificationsLikes => '赞';

  @override
  String get notificationsFollowing => '关注';

  @override
  String get notificationsSystem => '系统';

  @override
  String get pushChat => '私信';

  @override
  String get pushMentionsAndReplies => '提及和回复';

  @override
  String get pushActivity => '赞';

  @override
  String get pushFollowing => '关注动态';

  @override
  String get pushSystem => '系统与审核';

  @override
  String notificationMentionTopic(String actor, String topic) {
    return '$actor 在《$topic》中提到了你';
  }

  @override
  String notificationCommentTopic(String actor, String topic) {
    return '$actor 评论了《$topic》';
  }

  @override
  String notificationTopicPostTopic(String actor, String topic) {
    return '$actor 在你关注的《$topic》中发表了新回复';
  }

  @override
  String notificationWikiTopic(String topic) {
    return '《$topic》有更新';
  }

  @override
  String get authPasskey => '使用通行密钥登录';

  @override
  String get authPasskeyUnavailable => '此设备暂不支持通行密钥。';

  @override
  String get authPasskeyAvailabilityFailed => '暂时无法检查通行密钥是否可用，请重试或使用密码登录。';

  @override
  String get authPasskeyFailed => '通行密钥登录失败，请重试或使用密码登录。';

  @override
  String get authPasskeyCancelled => '未选择或没有可用的通行密钥，请重试或使用密码登录。';

  @override
  String get settingsPasskeyTitle => '通行密钥';

  @override
  String get settingsPasskeyManage => '管理通行密钥';

  @override
  String get settingsPasskeyDescription =>
      '使用设备通行密钥免密码登录。即使开启两步验证，仍可直接使用通行密钥登录。';

  @override
  String get settingsPasskeyReauthHint =>
      '添加、重命名或移除通行密钥都需要登录密码；若已启用两步验证，还需输入当前验证码。';

  @override
  String get settingsPasskeyName => '通行密钥名称';

  @override
  String get settingsPasskeyPassword => '登录密码';

  @override
  String get settingsPasskeyAdd => '添加通行密钥';

  @override
  String get settingsPasskeyAddedAt => '添加时间';

  @override
  String get settingsPasskeyLastUsed => '最近使用';

  @override
  String get settingsPasskeyNeverUsed => '尚未使用';

  @override
  String get settingsPasskeySyncCapable => '可同步';

  @override
  String get settingsPasskeyDeviceBound => '仅此设备';

  @override
  String get settingsPasskeyBackedUp => '已同步';

  @override
  String get settingsPasskeyRevokedHint => '从 YourTJ 移除通行密钥不会删除密码管理器中保存的凭据。';

  @override
  String get settingsPasskeyRename => '重命名';

  @override
  String get settingsPasskeyRevoke => '移除';

  @override
  String get settingsPasskeyAdded => '已添加通行密钥';

  @override
  String get settingsPasskeyRevoked => '已移除通行密钥';

  @override
  String get settingsPasskeyEmpty => '尚未添加通行密钥。';

  @override
  String get settingsPasskeyUnavailable => '此服务器尚未启用通行密钥。';

  @override
  String get previewUpdateInstructions => '开发包随 dev 自动分发，请从开发构建页或内部测试获取最新版本。';

  @override
  String get previewStale => '已有更新的开发构建。查看 dev 分发状态获取最新版本。';

  @override
  String get previewStatusUnknown => '暂时无法读取开发分发状态，你仍可以继续使用当前开发版本。';

  @override
  String get previewCurrentLabel => '已是最新';

  @override
  String get previewBuildingLabel => '构建中';

  @override
  String get previewStaleLabel => '有新版本';

  @override
  String get previewUnknownLabel => '状态未知';

  @override
  String get previewStatusLink => '开发构建';

  @override
  String get timetableOptions => '课表设置';

  @override
  String get timetableWeekPicker => '选择周次';

  @override
  String timetableDateRange(String start, String end) {
    return '$start – $end';
  }

  @override
  String timetableUpdatedAt(String time) {
    return '更新于 $time';
  }

  @override
  String get timetableShowingSnapshot => '正在显示本机快照';

  @override
  String get timetablePartlyUpdated => '部分数据未更新';

  @override
  String get timetableMayBeOutdated => '可能不是最新';

  @override
  String get timetableFocusDay => '聚焦这一天';

  @override
  String get timetableUnfocusDay => '恢复整周视图';

  @override
  String get timetableAddBlockHere => '在这里添加格子';

  @override
  String get timetableOtherWeek => '非本周';

  @override
  String get timetableBlock => '自定义格子';

  @override
  String get timetableInProgress => '正在上课';

  @override
  String get timetableEmptyWeek => '本周没有课。点空白格可以添加自己的安排。';

  @override
  String get timetableDayFree => '这天没有安排。点空白格可以添加格子。';

  @override
  String get timetableGestureTip => '点星期聚焦当天；点空白格添加格子，长按并拖动可一次选中多节。';

  @override
  String get timetableDisplay => '显示';

  @override
  String get settingsDisplay => '显示';

  @override
  String get timetableAlwaysShowWeekend => '始终显示周末';

  @override
  String get timetableAlwaysShowWeekendHint => '关闭时，没有安排的周末会自动收起。';

  @override
  String get timetableShowOtherWeeks => '显示非本周课程';

  @override
  String get timetableShowOtherWeeksHint => '在空闲格里以淡色显示。';

  @override
  String get timetableShowSectionTimes => '显示上课时间';

  @override
  String get timetableFocusToday => '打开时聚焦今天';

  @override
  String get timetableMemos => '格子与备注';

  @override
  String get timetableNoMemos => '还没有格子或备注。可以为社团活动、自习或提醒添加格子。';

  @override
  String get timetableAddBlock => '添加格子';

  @override
  String get timetableEditBlock => '编辑格子';

  @override
  String get timetableBlockTitle => '名称';

  @override
  String get timetableBlockTitleHint => '社团例会';

  @override
  String get timetableBlockPlace => '地点';

  @override
  String get timetableBlockPlaceHint => '图书馆三楼';

  @override
  String get timetableBlockNote => '备注';

  @override
  String get timetableBlockDays => '星期';

  @override
  String get timetableBlockStart => '开始节次';

  @override
  String get timetableBlockEnd => '结束节次';

  @override
  String timetableWeeksOnly(int week) {
    return '仅第 $week 周';
  }

  @override
  String get timetableWeeksEvery => '每周';

  @override
  String get timetableWeeksOdd => '单周';

  @override
  String get timetableWeeksEven => '双周';

  @override
  String get timetableBlockColor => '颜色';

  @override
  String timetableColorN(int number) {
    return '颜色 $number';
  }

  @override
  String get timetableSaveBlock => '保存';

  @override
  String get timetableDeleteBlock => '删除格子';

  @override
  String get timetableDeleteNote => '删除备注';

  @override
  String timetableCredits(String credits) {
    return '$credits 学分';
  }

  @override
  String get timetableCourseNote => '每周备注';

  @override
  String get timetableCourseNoteHint => '带计算器';

  @override
  String timetableWeekNote(int week) {
    return '第 $week 周备注';
  }

  @override
  String get timetableWeekNoteHint => '小测、交作业';

  @override
  String get timetableNotesLocal => '备注只保存在本设备。';

  @override
  String get timetableNotesSaved => '已保存在本设备。';

  @override
  String get timetableNotesUnsaved => '无法保存到本设备。修改备注即可重试。';

  @override
  String get timetableWidgets => '桌面小组件';

  @override
  String get timetableWidgetNext => '下一节课';

  @override
  String get timetableWidgetNextHint => '即将开始的课，含时间与教室';

  @override
  String get timetableWidgetToday => '今日课表';

  @override
  String get timetableWidgetTodayHint => '今天的全部课程一览';

  @override
  String get timetableWidgetTimeline => '课程时间线';

  @override
  String get timetableWidgetTimelineHint => '按时间轴排列今天的课';

  @override
  String get timetableWidgetAdd => '添加';

  @override
  String timetableWidgetAddNamed(String name) {
    return '添加“$name”小组件';
  }

  @override
  String get timetableWidgetRequested => '在系统弹窗中确认后，小组件会放到桌面。';

  @override
  String get timetableWidgetManual => '添加小组件：长按桌面空白处，打开“小组件”，选择 YourTJ。';

  @override
  String get timetableWidgetIosSteps =>
      '添加小组件：长按主屏幕空白处，轻点左上角的 +，搜索 YourTJ 并选择尺寸。';

  @override
  String get timetableCalendarSection => '课程日历';

  @override
  String get timetableMore => '更多';

  @override
  String get timetableMemosNone => '还没有格子或备注';

  @override
  String timetableMemoSummary(int blocks, int notes) {
    return '$blocks 个格子 · $notes 条备注';
  }

  @override
  String get timetableMemosIntro => '格子和备注只保存在本设备。点课程可以写备注。';

  @override
  String get timetableBlocksHeading => '格子';

  @override
  String get timetableNotesHeading => '课程备注';

  @override
  String get timetableWidgetsHint => '把下一节课或今日课表放到桌面。';

  @override
  String get timetableExportHint => '保存为 .ics 文件，导入其他日历 App。';

  @override
  String get timetableBlockWhen => '时间';

  @override
  String get timetableAddNote => '添加备注';

  @override
  String timetableWeeksRange(String range) {
    return '第 $range 周';
  }

  @override
  String get timetableListSeparator => '、';

  @override
  String get timetableConfirmDelete => '再点一次删除';

  @override
  String get profileMutualFollowing => '已互关';

  @override
  String get homeFeedSwitchToList => '切换为列表';

  @override
  String get homeFeedSwitchToCard => '切换为卡片';

  @override
  String get profileStreamManage => '管理';

  @override
  String get searchFilterInCatalog => '在课程目录中筛选';

  @override
  String get profileEditAddCover => '添加封面';

  @override
  String get profileEditAddSocialLinks => '添加社交链接';

  @override
  String get profileEditAddWebsite => '添加个人网站';

  @override
  String get profileEditBasics => '基本信息';

  @override
  String get profileEditBioHint => '介绍一下自己';

  @override
  String get profileEditChangeAvatar => '更换头像';

  @override
  String get profileEditChangeCover => '更换封面';

  @override
  String get profileEditDisplay => '展示';

  @override
  String get profileEditDone => '完成';

  @override
  String get profileEditFromPhotos => '从相册选择';

  @override
  String get profileEditLinks => '链接';

  @override
  String get profileEditNicknameHint => '填写昵称';

  @override
  String get profileEditSignatureHint => '添加一句签名';

  @override
  String get profileEditSocialHint => '用户名或 HTTPS 链接';

  @override
  String get profileEditTakePhoto => '拍照';

  @override
  String get profileEditWebsiteUrl => '网站地址';

  @override
  String get profileLanguageHint => '公开主页使用的语言，与 App 语言分开设置。';

  @override
  String profileEditBadgeSummary(String name, int count) {
    return '佩戴：$name · 展示 $count 枚';
  }

  @override
  String get contentMineTitle => '我的内容';

  @override
  String get settingsManageBadges => '管理徽章';

  @override
  String get campusSettings => '校园设置';

  @override
  String get scheduleStatusHelp => '方案状态与帮助';

  @override
  String get courseAddToPlanner => '添加到选课排课';

  @override
  String get coursePlannerSelectTerm => '请先选择相同学期和专业，再确认教学班；现有方案不会自动更改。';

  @override
  String get coursePlannerUnavailable => '这个学期的教学班不可用，请返回课程详情选择其他开课记录。';

  @override
  String get coursePlannerCalendarsFailed => '学期列表加载失败，请检查网络后重试。';

  @override
  String get authCheckEmailVerification => '检查邮箱验证';

  @override
  String get authWriteRecoveryHint => '输入会保留。验证完成后返回，手动继续。';

  @override
  String get activationStatusRefresh => '刷新状态';

  @override
  String scheduleSearchNoMatch(String query) {
    return '没有找到名称匹配“$query”的课程';
  }

  @override
  String get scheduleNoOptional => '当前学期未返回选修课程';

  @override
  String get scheduleMajorSearchHint => '搜索专业名称或代码';

  @override
  String get chatMessagePolicyLabel => '谁可以发起私信';

  @override
  String get activationStatusMailUnavailable => '邮件服务暂不可用，请稍后刷新';

  @override
  String get activationStatusMissingEmail => '请先在账号设置中添加邮箱';

  @override
  String get chatMessagePolicyTitle => '私信权限';

  @override
  String get campusTimetableNotConnected => '尚未连接同济身份';

  @override
  String scheduleSearchScope(String term) {
    return '按课程名称搜索：$term';
  }

  @override
  String get scheduleConfigureScope => '配置排课范围';

  @override
  String get chatMessagePolicySaved => '私信权限已保存到你的账号';

  @override
  String scheduleChangeMajorBody(
    int planCount,
    int courseCount,
    int eventCount,
  ) {
    return '更改专业将清空 $planCount 个方案中的 $courseCount 门课程和 $eventCount 个自定义安排。取消会保留原配置与方案。';
  }

  @override
  String get activationStatusDailyLimit => '今日额度已用完，请明天再试';

  @override
  String get activationStatusDisabled => '本站暂未要求邮箱验证';

  @override
  String get authVerificationPendingHint =>
      '请使用邮箱中的链接完成验证，之后刷新本页。未收到时可重发或更换邮箱；验证前，部分操作暂不可用。';

  @override
  String get scheduleChangeMajorUpdated => '方案内容已变化，请重新选择专业。';

  @override
  String activationStatusCooldown(int seconds) {
    return '请在 $seconds 秒后重发';
  }

  @override
  String get authVerificationPending => '等待验证邮箱';

  @override
  String get activationStatusFrozen => '账号受限，暂不能重发';

  @override
  String get authRegistrationUnavailable => '注册暂不可用，请稍后再试。';

  @override
  String get imageViewerThumbnails => '图片缩略图';

  @override
  String activationStatusTarget(String email) {
    return '收件目标：$email';
  }

  @override
  String activationStatusRemaining(int count, int limit) {
    return '今天还可重发 $count / $limit 次';
  }

  @override
  String get chatMessagePolicyNobody => '禁止新私信';

  @override
  String scheduleCourseScope(String scope) {
    return '当前范围：$scope';
  }

  @override
  String get activationStatusVerified => '邮箱已验证，无需重发';

  @override
  String get authCheckSignupAvailability => '重新检查注册状态';

  @override
  String scheduleSetupMissing(String fields) {
    return '请选择：$fields，再查找课程或教学班。';
  }

  @override
  String get imageViewerOriginalSize => '原始尺寸';

  @override
  String get imageViewerFitPreview => '适配预览';

  @override
  String get scheduleChangeMajorConfirm => '更改并清空';

  @override
  String get campusTimetableConnectBody =>
      '连接同济身份后，这里会显示学校提供的个人课表。暂不连接也可以使用课程目录和模拟排课。';

  @override
  String get chatMessagePolicyHint => '已有消息的会话可以继续；空会话不算。屏蔽始终优先，机器人也遵守此设置。';

  @override
  String get scheduleSearchReady => '输入课程名称开始查找';

  @override
  String get scheduleNoCompulsory => '当前范围未返回必修课程';

  @override
  String get scheduleMajorNoMatch => '没有匹配的专业';

  @override
  String get scheduleChangeMajorTitle => '更改专业并清空方案？';

  @override
  String get scheduleEmptyCourseHint => '可以调整排课范围，或按课程名称搜索。';

  @override
  String get scheduleSetupTitle => '先设置排课范围';

  @override
  String get scheduleConfigChangeTitle => '切换排课配置？';

  @override
  String scheduleConfigChangeBody(
    int planCount,
    int courseCount,
    int eventCount,
  ) {
    return '将清空全部方案的课程和自定义安排，其中 $planCount 个方案有内容（$courseCount 门课程、$eventCount 个安排）。方案名称保留。';
  }

  @override
  String scheduleConfigChangePlan(
    String name,
    int courseCount,
    int eventCount,
  ) {
    return '$name：$courseCount 门课程、$eventCount 个安排';
  }

  @override
  String get scheduleConfigChangeSync => '如果这些方案已开启同步，清空内容也会同步到其他设备。';

  @override
  String get scheduleConfigChangeConfirm => '清空方案并切换';

  @override
  String get scheduleConfigChangeUpdated => '方案已发生变化，请重新选择并确认。';

  @override
  String get unreadStyleTitle => '未读提醒';

  @override
  String get unreadStyleNumbers => '显示未读数量';

  @override
  String get unreadStyleHint => '关闭后仅显示红点。此设置在该账号的 Web 和 App 间同步，不会标记已读或改变推送。';

  @override
  String get unreadStyleSaving => '正在保存提醒样式…';

  @override
  String get previewBuildPending => '新的 dev 构建正在生成，当前仍是此平台最新可用的开发包。';

  @override
  String get unreadBadgeCategoriesTitle => '计入角标的通知分类';

  @override
  String get unreadBadgeCategoriesHint =>
      '仅选中的分类计入通知角标。包含直接 @ 的回复归入“提及”。不会标记已读，也不改变推送或私信角标。';

  @override
  String get settingsCommentView => '评论视图';

  @override
  String get settingsCommentViewTreeDesc => '在每条评论下嵌套展示子回复';

  @override
  String get settingsCommentViewFlatDesc => '按时间顺序平铺展示并附带引用块';

  @override
  String get commentViewTree => '树状';

  @override
  String get commentViewFlat => '扁平';

  @override
  String get commentAuthorOp => '作者';

  @override
  String commentTreeReplyTo(String name) {
    return '回复 $name';
  }

  @override
  String commentTreeExpandReplies(int count) {
    return '展开 $count 条回复';
  }

  @override
  String get commentTreeCollapseReplies => '收起';

  @override
  String get settingsLiquidGlassLayoutTitle => '液态玻璃与大屏布局';

  @override
  String get settingsGlassClarityTitle => '玻璃清晰度';

  @override
  String get settingsGlassClarityClear => '通透';

  @override
  String get settingsGlassClarityBalanced => '标准';

  @override
  String get settingsGlassClarityFrosted => '磨砂';

  @override
  String get settingsGlassClarityOff => '关闭';

  @override
  String get settingsGlassClarityClearDesc => '高通透度与完整边缘折射，突出浮动层次。';

  @override
  String get settingsGlassClarityBalancedDesc => '推荐默认档位，平衡通透质感与密集文字可读性。';

  @override
  String get settingsGlassClarityFrostedDesc => '增强磨砂扩散并关闭折射，专注长文阅读且更省电。';

  @override
  String get settingsGlassClarityOffDesc => '关闭实时模糊与折射，改用高对比纯色表面。';

  @override
  String settingsGlassTierLabel(String tier) {
    return '当前光学档位：$tier';
  }

  @override
  String get settingsGlassTierADesc => 'Tier A · 全光学折射';

  @override
  String get settingsGlassTierBDesc => 'Tier B · 精致光学磨砂';

  @override
  String get settingsGlassTierCDesc => 'Tier C · 高对比实体表面';

  @override
  String settingsGlassSystemOverrideNotice(String reasons) {
    return '系统已自动接管（$reasons），已按无障碍或温控策略调整玻璃效果。';
  }

  @override
  String get settingsGlassOverrideTransparency => '降低透明度';

  @override
  String get settingsGlassOverrideHighContrast => '增强对比度';

  @override
  String get settingsGlassOverrideLowPower => '低电量模式';

  @override
  String get settingsGlassOverrideThermal => '设备温控保护';

  @override
  String get settingsGlassOverrideAssistive => '辅助导航';

  @override
  String get settingsRailEdgeTitle => '折叠屏侧边导航栏位置';

  @override
  String get settingsRailEdgeAuto => '自动';

  @override
  String get settingsRailEdgeTrailing => '右侧';

  @override
  String get settingsRailEdgeLeading => '左侧';

  @override
  String get settingsRailEdgeDesc =>
      '在折叠屏展开横屏下调整竖排拇指导航栏贴边方向；选“左侧”方便左手单手拇指操作，“自动”将随系统分屏位置自动镜像。';

  @override
  String get settingsGlassPreviewBadge => '实时预览';

  @override
  String get settingsPasskeyBiometricHint =>
      '系统弹出验证提示时，请使用触控 ID（含侧边按钮）、面容 ID 或设备密码完成确认。';

  @override
  String get topicRepost => '转发';

  @override
  String get topicUndoRepost => '取消转发';

  @override
  String get topicQuote => '引用';

  @override
  String get topicReposted => '已转发';

  @override
  String get topicRepostedByYou => '你已转发';

  @override
  String topicRepostedBy(String name) {
    return '$name 转发了';
  }

  @override
  String get topicQuoteUnavailable => '该帖子已不可用';

  @override
  String get topicQuoteRemove => '移除引用';

  @override
  String get profileReposts => '转发';

  @override
  String get profileEmptyReposts => '还没有转发';

  @override
  String notificationRepost(String actor) {
    return '$actor 转发了你的帖子';
  }

  @override
  String notificationRepostTopic(String actor, String topic) {
    return '$actor 转发了《$topic》';
  }

  @override
  String notificationQuote(String actor) {
    return '$actor 引用了你的帖子';
  }

  @override
  String notificationQuoteTopic(String actor, String topic) {
    return '$actor 引用了《$topic》';
  }
}
