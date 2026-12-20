// ignore: unused_import
import 'package:intl/intl.dart' as intl;
import 'app_localizations.dart';

// ignore_for_file: type=lint

/// The translations for English (`en`).
class AppLocalizationsEn extends AppLocalizations {
  AppLocalizationsEn([String locale = 'en']) : super(locale);

  @override
  String get inboxMailBadge => 'Badge';

  @override
  String get inboxMailRewards => 'Enclosed rewards';

  @override
  String get inboxMailUnsupported =>
      'This version cannot display this part of the message.';

  @override
  String get agentRepliesDisabled => 'The author has turned off bot replies';

  @override
  String get agentRepliesHelp =>
      'When off, this site\'s bot accounts can\'t reply here. Existing replies stay.';

  @override
  String get campusCourseReviews => 'Course reviews';

  @override
  String get myCourseReviewsTitle => 'My course reviews';

  @override
  String get myCourseReviewsEmpty =>
      'No reviews yet. Explore the course catalog to get started.';

  @override
  String get myCourseReviewHidden =>
      'This review is hidden. You can delete it here.';

  @override
  String get myCourseReviewUnavailable =>
      'This course is unavailable. You can still manage your review.';

  @override
  String get myCourseReviewOpen => 'View details';

  @override
  String get courseReviewNetworkError =>
      'Could not connect. Check your connection and retry; your review has been kept.';

  @override
  String get courseReviewUnknownError =>
      'Your review could not be saved. The server did not provide a specific reason; please retry later.';

  @override
  String get commonHideKeyboard => 'Hide keyboard';

  @override
  String get appTitle => 'YourTJ';

  @override
  String get navHome => 'Home';

  @override
  String get navHomeCompact => 'Home';

  @override
  String get navNotificationsCompact => 'Alerts';

  @override
  String get navMessagesCompact => 'Chats';

  @override
  String get navSearch => 'Search';

  @override
  String get navPublish => 'Publish';

  @override
  String get navMessages => 'Direct messages';

  @override
  String get navProfile => 'Me';

  @override
  String get commonCancel => 'Cancel';

  @override
  String get commonSave => 'Save';

  @override
  String imageViewPosition(int index, int count) {
    return 'View image $index of $count';
  }

  @override
  String get imageSave => 'Save image';

  @override
  String get imageSaved => 'Image saved';

  @override
  String get imageSaveFailed => 'Couldn’t save the image. Try again later.';

  @override
  String get imageUnavailable => 'Can’t display this image';

  @override
  String get imageUnavailableNetwork =>
      'The network blocked this image. Try again later.';

  @override
  String get imageUnavailableFormat => 'Unsupported image format';

  @override
  String get imageRetry => 'Retry';

  @override
  String get imageOpenInBrowser => 'Open in browser';

  @override
  String get imagePermissionDenied =>
      'Photo access was denied. Enable it in system settings.';

  @override
  String get announcementLabel => 'Announcement';

  @override
  String get announcementCollapse => 'Collapse announcement';

  @override
  String get announcementCollapseAction => 'Collapse';

  @override
  String get announcementExpand => 'Expand announcement';

  @override
  String announcementItem(int index) {
    return 'Announcement $index';
  }

  @override
  String get commonLoading => 'Loading…';

  @override
  String get tabPageLoading => 'Loading, just a moment…';

  @override
  String get commonLoadMore => 'Load more';

  @override
  String get commonRetry => 'Retry';

  @override
  String get commonClose => 'Close';

  @override
  String get commonSend => 'Send';

  @override
  String get commonSearch => 'Search';

  @override
  String get commonEdit => 'Edit';

  @override
  String get commonCurrent => 'Current';

  @override
  String get commonEmpty => 'Nothing here';

  @override
  String get commonBack => 'Back';

  @override
  String get commonBackToTop => 'Back to top';

  @override
  String get commonUseLightTheme => 'Use light theme';

  @override
  String get commonUseDarkTheme => 'Use dark theme';

  @override
  String get timeAgoJustNow => 'just now';

  @override
  String timeAgoMinutes(int count) {
    return '$count min ago';
  }

  @override
  String timeAgoHours(int count) {
    return '$count h ago';
  }

  @override
  String timeAgoDays(int count) {
    return '$count d ago';
  }

  @override
  String timeAgoWeeks(int count) {
    return '$count w ago';
  }

  @override
  String timeAgoMonths(int count) {
    return '$count mo ago';
  }

  @override
  String timeAgoYears(int count) {
    return '$count y ago';
  }

  @override
  String get authLoginTitle => 'Sign in';

  @override
  String get authRegisterTitle => 'Create account';

  @override
  String get authForgotTitle => 'Reset password';

  @override
  String get authContinueAfterLogin =>
      'Sign in to continue where you left off.';

  @override
  String get authSignInMethods => 'Other sign-in options';

  @override
  String get authMoreSignInMethods => 'Sign-in options';

  @override
  String get authLoginSubtitle =>
      'Welcome back. Continue your discussions and writing.';

  @override
  String get authRegisterSubtitle =>
      'Create an account and join the campus conversation.';

  @override
  String get authForgotSubtitle =>
      'Enter your email and we will send a reset link.';

  @override
  String get authUsernameOrEmail => 'Username or email';

  @override
  String get authRegistrationUsernameRules =>
      '6–32 characters: English letters, digits, underscores (_) and hyphens (-).';

  @override
  String get authRegistrationPasswordRules =>
      '6–64 characters, including an English letter (A–Z/a–z) and a digit (0–9). Other characters are allowed.';

  @override
  String get authUsername => 'Username';

  @override
  String get authEmail => 'Email';

  @override
  String get authPassword => 'Password';

  @override
  String get authNewPassword => 'New password';

  @override
  String get authConfirmPassword => 'Confirm password';

  @override
  String get authShowPassword => 'Show password';

  @override
  String get authHidePassword => 'Hide password';

  @override
  String get authCaptcha => 'Captcha';

  @override
  String get authForgotPassword => 'Forgot password?';

  @override
  String get authCreateAccount => 'Create account';

  @override
  String get authSendResetEmail => 'Send reset email';

  @override
  String get authBackToLogin => 'Back to login';

  @override
  String get authTwoFactorTitle => 'Two-factor authentication';

  @override
  String get authTwoFactorCode => 'TOTP code';

  @override
  String get authVerify => 'Verify';

  @override
  String get authGetCode => 'Get code';

  @override
  String get authRefreshCaptcha => 'Refresh captcha';

  @override
  String get authCaptchaRequired => 'Please enter the captcha';

  @override
  String get publishCaptchaExplanation =>
      'The site may require a captcha for frequent posting by newer accounts. This check lifts as recent activity subsides or the account meets the site\'s age condition.';

  @override
  String get authOidcLogin => 'Sign in with yourtj';

  @override
  String get authRegisterEmailVerify =>
      'Account created. Check your inbox to verify your email. If no email arrives, resend it or change the address under Account security.';

  @override
  String get authActivationRequired =>
      'Please activate your account from your inbox first.';

  @override
  String get authResendActivationEmail => 'Resend verification email';

  @override
  String get authRegisterSuccess => 'Account created.';

  @override
  String get authResetEmailSent => 'Reset email sent, please check your inbox';

  @override
  String get authLoading => 'Processing…';

  @override
  String get authCacheClearFailed =>
      'Failed to clear the previous account\'s offline data. Please retry.';

  @override
  String get authSessionSaveFailed =>
      'Failed to save the new session securely. Please retry.';

  @override
  String get loginWelcome => 'Welcome to YourTJ';

  @override
  String get loginModeLogin => 'Sign in';

  @override
  String get loginModeRegister => 'Sign up';

  @override
  String get loginModeForgot => 'Forgot password';

  @override
  String get publishTitle => 'Publish topic';

  @override
  String get publishEditTitle => 'Edit topic';

  @override
  String get publishPublish => 'Publish';

  @override
  String get publishSaveDraft => 'Save draft';

  @override
  String get publishTitleField => 'Title';

  @override
  String get publishAddTitle => 'Add title';

  @override
  String get publishTitleHint => 'Enter title (5-100 chars)';

  @override
  String get publishBodyPlaceholder => 'Content…';

  @override
  String get publishTitleRequired => 'Title is required';

  @override
  String get publishContentRequired => 'Content is required';

  @override
  String get publishSuccess => 'Published successfully';

  @override
  String get publishSavedDraft => 'Saved as draft';

  @override
  String publishFailed(String error) {
    return 'Publish failed: $error';
  }

  @override
  String publishImageFailed(String error) {
    return 'Image upload failed: $error';
  }

  @override
  String get composePreview => 'Preview';

  @override
  String get composeEdit => 'Edit';

  @override
  String get publishBodyField => 'Body';

  @override
  String get publishCategoryRequired => 'Select at least one category';

  @override
  String get publishPreviewEmpty =>
      'Start writing to see the formatted preview here';

  @override
  String publishLoadFailed(String error) {
    return 'Failed to load editor data: $error';
  }

  @override
  String get publishToolBold => 'Bold';

  @override
  String get publishToolItalic => 'Italic';

  @override
  String get publishToolStrike => 'Strikethrough';

  @override
  String get publishToolQuote => 'Quote';

  @override
  String get publishToolCode => 'Inline code';

  @override
  String get publishToolBulletList => 'Bulleted list';

  @override
  String get publishToolOrderedList => 'Numbered list';

  @override
  String get publishToolImage => 'Add image';

  @override
  String get publishRemoveImage => 'Remove image';

  @override
  String topicReplyTarget(String name) {
    return 'Replying to $name';
  }

  @override
  String get topicTitle => 'Topic';

  @override
  String get topicSelectionPrompt =>
      'Select a topic to read the post and replies.';

  @override
  String get topicReply => 'Reply';

  @override
  String get topicReplySuccess => 'Reply posted';

  @override
  String topicReplyFailed(String error) {
    return 'Reply failed: $error';
  }

  @override
  String get topicReplyHint => 'Write a comment…';

  @override
  String get topicReplyTargetUnavailable => 'The original reply is unavailable';

  @override
  String get topicReplying => 'Replying… (tap to cancel)';

  @override
  String get topicReport => 'Report post';

  @override
  String get topicReportHint => 'Describe the reason';

  @override
  String get topicReportSubmit => 'Submit';

  @override
  String get topicReportSubmitted => 'Report submitted';

  @override
  String topicReportFailed(String error) {
    return 'Report failed: $error';
  }

  @override
  String get topicWatch => 'Watch topic replies';

  @override
  String get topicUnwatch => 'Stop watching topic replies';

  @override
  String topicReplies(int count) {
    return '$count replies';
  }

  @override
  String get topicNoTitle => 'Untitled';

  @override
  String get profileTitle => 'Profile';

  @override
  String get profileFollow => 'Follow';

  @override
  String get profileFollowing => 'Following';

  @override
  String get profileTopics => 'Topics';

  @override
  String get profilePosts => 'Posts';

  @override
  String get profileReplies => 'Replies';

  @override
  String get profileLikedPosts => 'Likes';

  @override
  String get profileLikes => 'Likes';

  @override
  String get profileFollowers => 'Followers';

  @override
  String get profileFollowingCount => 'Following';

  @override
  String get profileBadges => 'Badges';

  @override
  String get profileNoBadges => 'No badges';

  @override
  String get profileEmptyActivity => 'No activity yet';

  @override
  String get profileEmptyTopics => 'No topics yet';

  @override
  String get profileEmptyReplies => 'No replies yet';

  @override
  String get profileEmptyLikes => 'No likes yet';

  @override
  String get profileEmptyBookmarks => 'No bookmarks yet';

  @override
  String get profileEmptyFollowing => 'Not following anyone';

  @override
  String get profileEmptyFollowers => 'No followers yet';

  @override
  String get profileNotLoggedIn => 'Not signed in';

  @override
  String get messagesTitle => 'Direct messages';

  @override
  String get messagesEmpty => 'No conversations yet';

  @override
  String get messagesEmptyDescription =>
      'Start a conversation with someone from the community.';

  @override
  String get messagesSearchConversations => 'Search conversations';

  @override
  String get messagesConversation => 'Private conversation';

  @override
  String messagesViewProfile(String name) {
    return 'View the profile of $name';
  }

  @override
  String get messagesStartChat => 'Start a conversation';

  @override
  String messagesFirstMessageTo(String user) {
    return 'Send the first message to $user.';
  }

  @override
  String get messagesNoMessagesYet => 'No messages yet';

  @override
  String get messagesEmptyDetail => 'No messages yet, say hi!';

  @override
  String get messagesImage => 'Image';

  @override
  String get messagesAttachments => 'Attachments';

  @override
  String get messagesInputHint => 'Type a message…';

  @override
  String get messagesEmoji => 'Emoji';

  @override
  String get messagesKeyboard => 'Keyboard';

  @override
  String get messagesCopyAll => 'Copy entire message';

  @override
  String messagesSendFailed(String error) {
    return 'Send failed: $error';
  }

  @override
  String get notificationsTitle => 'Notifications';

  @override
  String get notificationsEmpty => 'No notifications';

  @override
  String get notificationsMarkAllRead => 'Mark all read';

  @override
  String get notificationsAll => 'All';

  @override
  String get notificationsUnread => 'Unread';

  @override
  String get searchHint => 'Search topics, users, categories…';

  @override
  String get searchUnavailable => 'Search unavailable';

  @override
  String searchResultCount(int shown, int total) {
    return '$shown shown · $total matches';
  }

  @override
  String get searchAll => 'All';

  @override
  String get searchTopics => 'Topics';

  @override
  String get searchUsers => 'Users';

  @override
  String get searchCategories => 'Categories';

  @override
  String get categoryTitle => 'Category';

  @override
  String get settingsTitle => 'Settings';

  @override
  String get settingsTabProfile => 'Profile';

  @override
  String get settingsTabAccount => 'Account & security';

  @override
  String get settingsTabPrivacy => 'Privacy';

  @override
  String get settingsTabBinding => 'Bindings';

  @override
  String get settingsTabSecurity => 'Security';

  @override
  String get settingsSectionProfile => 'Personal info';

  @override
  String get settingsNickname => 'Nickname';

  @override
  String get settingsNicknameEdit => 'Edit display nickname';

  @override
  String get settingsBio => 'Bio';

  @override
  String get settingsBioEdit => 'Edit your bio';

  @override
  String get settingsAvatar => 'Avatar';

  @override
  String get settingsAvatarUpload => 'Choose and crop a profile photo';

  @override
  String get settingsAvatarUploading => 'Uploading…';

  @override
  String settingsAvatarUploadFailed(String error) {
    return 'Avatar upload failed: $error';
  }

  @override
  String get settingsEmail => 'Email';

  @override
  String get settingsEmailEdit => 'Change bound email';

  @override
  String get settingsEmailUpdated => 'Email updated, please verify';

  @override
  String get settingsEmailOAuthReauthRequired =>
      'The password could not be verified for this OAuth-linked account. Re-authenticate with your provider or contact an administrator.';

  @override
  String settingsEmailFailed(String error) {
    return 'Email update failed: $error';
  }

  @override
  String get settingsNewEmail => 'New email';

  @override
  String get settingsChangePassword => 'Change password';

  @override
  String get settingsChangePasswordSub => 'Change login password';

  @override
  String get settingsCurrentPassword => 'Current password';

  @override
  String get settingsPasswordUpdated => 'Password updated';

  @override
  String settingsPasswordFailed(String error) {
    return 'Password change failed: $error';
  }

  @override
  String get settingsBadge => 'Badge';

  @override
  String get settingsBadgeNone => 'Not wearing';

  @override
  String settingsBadgeCurrent(String name) {
    return 'Current: $name';
  }

  @override
  String get settingsBadgePick => 'Choose badge to wear';

  @override
  String get settingsBadgeNoOptions => 'No wearable badges';

  @override
  String get settingsBadgeUpdated => 'Badge updated';

  @override
  String settingsBadgeFailed(String error) {
    return 'Badge update failed: $error';
  }

  @override
  String get settingsOAuth => 'External account connections';

  @override
  String get settingsOAuthSub => 'GitHub, Google and Apple login connections';

  @override
  String get settingsOAuthManage => 'Manage OAuth bindings';

  @override
  String get settingsOAuthBindings => 'OAuth bindings';

  @override
  String get settingsBound => 'Bound';

  @override
  String get settingsUnbound => 'Not bound';

  @override
  String get settingsUnbind => 'Unbind';

  @override
  String get settingsUnboundDone => 'Unbound';

  @override
  String settingsUnbindFailed(String error) {
    return 'Unbind failed: $error';
  }

  @override
  String settingsLoadBindingsFailed(String error) {
    return 'Failed to load bindings: $error';
  }

  @override
  String get settingsPrivacyDirect => 'Messages visible to friends only';

  @override
  String get settingsPrivacyLikes => 'Show my likes publicly';

  @override
  String get settingsSessions => 'Session management';

  @override
  String get settingsSessionsEmpty => 'No sessions';

  @override
  String get settingsRevokeAll => 'Revoke all sessions';

  @override
  String get settingsRevoked => 'Session revoked';

  @override
  String settingsRevokeFailed(String error) {
    return 'Revoke failed: $error';
  }

  @override
  String get settingsRevokeAllDone => 'All sessions revoked';

  @override
  String settingsOpFailed(String error) {
    return 'Operation failed: $error';
  }

  @override
  String get settingsDevice => 'This device';

  @override
  String get settingsYourAccount => 'Your account';

  @override
  String get settingsThemeLight => 'Light';

  @override
  String get settingsThemeDark => 'Dark';

  @override
  String get settingsRevokeSession => 'Revoke this session';

  @override
  String get settingsAppearance => 'Appearance';

  @override
  String get decorationAppearance => 'Appearance';

  @override
  String get decorationTitle => 'Avatar frames & colorful names';

  @override
  String get decorationFrame => 'Avatar frames';

  @override
  String get decorationNickname => 'Colorful names';

  @override
  String get decorationGrant => 'Styles are granted by administrators.';

  @override
  String get decorationNone => 'None';

  @override
  String get decorationPreview => 'Preview';

  @override
  String get decorationEquip => 'Use this style';

  @override
  String get decorationLocked => 'Not owned';

  @override
  String get decorationEquipped => 'Equipped';

  @override
  String get decorationAvailable => 'Available';

  @override
  String get decorationCurrent => 'Current look';

  @override
  String get decorationPreviewOnly => 'Preview only';

  @override
  String get decorationLockedHint => 'Not owned. You can preview this style.';

  @override
  String get settingsDarkMode => 'Dark mode';

  @override
  String get settingsDarkCurrent => 'Current: dark';

  @override
  String get settingsLightCurrent => 'Current: light';

  @override
  String get settingsAbout => 'About the community';

  @override
  String get settingsAboutVersion => 'v0.1.0 · Tongji campus forum';

  @override
  String get settingsEditProfile => 'Edit profile';

  @override
  String get settingsSignature => 'Signature';

  @override
  String get settingsSaveInfo => 'Save';

  @override
  String get settingsInfoSaved => 'Profile updated';

  @override
  String settingsInfoFailed(String error) {
    return 'Profile update failed: $error';
  }

  @override
  String get settingsUserDataLoading => 'Account data loading…';

  @override
  String get settingsFillComplete => 'Please fill in all fields';

  @override
  String get settingsSecondPhase => 'Coming in phase 2';

  @override
  String get settingsTotpTitle => 'Two-factor auth (TOTP)';

  @override
  String get settingsTotpEnable => 'Enable';

  @override
  String get settingsTotpDisable => 'Disable';

  @override
  String get settingsTotpPasswordPrompt => 'Enter password to manage TOTP';

  @override
  String get settingsTotpSetupSecret =>
      'Scan or enter the secret in your authenticator app';

  @override
  String get settingsTotpCode => 'Enter the 6-digit code';

  @override
  String get settingsTotpRecoveryCodes => 'Recovery codes (save them safely):';

  @override
  String get settingsTotpEnabled => 'TOTP enabled';

  @override
  String get settingsTotpDisabled => 'TOTP disabled';

  @override
  String settingsTotpFailed(String error) {
    return 'TOTP operation failed: $error';
  }

  @override
  String get settingsTotpDisableTitle => 'Disable TOTP';

  @override
  String get settingsTotpEnableTitle => 'Enable TOTP';

  @override
  String get settingsTotpPassword => 'Password';

  @override
  String get settingsTotpNext => 'Next';

  @override
  String get settingsTotpScanSecret => 'Scan or enter the secret';

  @override
  String get settingsTotpDone => 'Done';

  @override
  String get settingsTotpUnavailable => 'TOTP unavailable';

  @override
  String get draftsTitle => 'Drafts';

  @override
  String get draftsEmpty => 'No drafts';

  @override
  String get draftsNew => 'New draft';

  @override
  String get draftsBlocked => 'Blocked';

  @override
  String draftsMetaCreated(Object date) {
    return 'Created $date';
  }

  @override
  String draftsMetaViews(Object count) {
    return '$count views';
  }

  @override
  String draftsMetaReplies(Object count) {
    return '$count replies';
  }

  @override
  String get messagesNew => 'New message';

  @override
  String get messagesSearchUsers => 'Search users';

  @override
  String get messagesNoContactableUsers => 'No contactable users';

  @override
  String get settingsLogout => 'Log out';

  @override
  String get settingsLogoutConfirm => 'Log out of yourtj?';

  @override
  String get commonParseFailed => 'Failed to parse page data';

  @override
  String get commonLoadFailed => 'Failed to load';

  @override
  String get topicEmpty => 'No topics yet';

  @override
  String homePinnedTopics(int count) {
    return 'Pinned topics ($count)';
  }

  @override
  String get topicPinned => 'Pinned';

  @override
  String settingsAvatarUploaded(String url) {
    return 'Avatar uploaded: $url';
  }

  @override
  String get settingsImageDecodeFailed => 'Failed to decode image';

  @override
  String get dateToday => 'Today';

  @override
  String get dateYesterday => 'Yesterday';

  @override
  String dateMonthDay(int month, int day) {
    return '$month/$day';
  }

  @override
  String dateYearMonthDay(int year, int month, int day) {
    return '$year/$month/$day';
  }

  @override
  String dateMonthDayTime(int month, int day, String time) {
    return '$month/$day $time';
  }

  @override
  String dateYearMonthDayTime(int year, int month, int day, String time) {
    return '$year/$month/$day $time';
  }

  @override
  String get topicJumpToFloor => 'Jump to floor';

  @override
  String topicFloorSelected(Object floor) {
    return 'Jumped to floor $floor';
  }

  @override
  String get rewardsTitle => 'Level and credits';

  @override
  String get rewardsLevel => 'Level';

  @override
  String get rewardsTea0 => 'Tea seedling';

  @override
  String get rewardsTea1 => 'Green tea';

  @override
  String get rewardsTea2 => 'White tea';

  @override
  String get rewardsTea3 => 'Yellow tea';

  @override
  String get rewardsTea4 => 'Oolong tea';

  @override
  String get rewardsTea5 => 'Black tea';

  @override
  String get rewardsTea6 => 'Dark tea';

  @override
  String rewardsToday(Object n) {
    return 'Today +$n XP';
  }

  @override
  String rewardsNext(Object n) {
    return '$n XP to next level';
  }

  @override
  String get rewardsMax => 'Highest level reached';

  @override
  String rewardsLimits(Object plans, Object stickers) {
    return 'Save $plans schedules and upload $stickers stickers';
  }

  @override
  String get rewardsWallet => 'Available credits';

  @override
  String rewardsAmount(Object n) {
    return '$n credits';
  }

  @override
  String get rewardsRecent => 'Recent credit activity';

  @override
  String get rewardsEmpty => 'No credit activity yet';

  @override
  String get rewardsFrames => 'Permanent avatar frames';

  @override
  String get rewardsBasic => 'Clear stream';

  @override
  String get rewardsAdvanced => 'Milky Way';

  @override
  String get rewardsSupporter => 'Community supporter';

  @override
  String get rewardsGrantOnly => 'Granted after staff verification';

  @override
  String get rewardsOwned => 'Owned';

  @override
  String get rewardsPending => 'Processing';

  @override
  String get rewardsUnavailable => 'Unavailable';

  @override
  String get rewardsInactive => 'This account is currently ineligible.';

  @override
  String get rewardsPaused => 'Credit settlement is paused. Try again later.';

  @override
  String get rewardsBuy => 'Redeem';

  @override
  String rewardsPurchaseQuestion(Object n, Object name) {
    return 'Spend $n credits on “$name”?';
  }

  @override
  String get rewardsDelivered => 'Frame received. Equip it below.';

  @override
  String get rewardsDeclined => 'Insufficient credits. No charge.';

  @override
  String get rewardsRefunded =>
      'The action could not be completed. Credits refunded.';

  @override
  String get rewardsPromoted => 'Promoted with credits';

  @override
  String get rewardsHeat => 'Promote topic';

  @override
  String get rewardsHeatInfo =>
      'Ranked by credits for 24 hours. The author receives 10%. Likes stay unchanged.';

  @override
  String rewardsHeatQuestion(Object n) {
    return 'Spend $n credits to promote this topic?';
  }

  @override
  String get rewardsBooked => 'Topic promoted';

  @override
  String get rewardsConfirm => 'Confirm spend';

  @override
  String get rewardsCancel => 'Cancel';

  @override
  String get rewardsRetry => 'Retry';

  @override
  String get rewardsRefresh => 'Refresh';

  @override
  String get rewardsLoadFailed => 'Credits are unavailable. Try again later.';

  @override
  String get rewardsUncertain =>
      'No result yet. Retry to check the same transaction.';

  @override
  String get rewardsRegistration => 'Registration';

  @override
  String get rewardsCheckIn => 'Daily check-in';

  @override
  String get rewardsTopic => 'Topic published';

  @override
  String get rewardsReply => 'Reply posted';

  @override
  String get rewardsCourse => 'Course review';

  @override
  String get rewardsWiki => 'Wiki contribution';

  @override
  String get rewardsReport => 'Confirmed report';

  @override
  String get rewardsOpening => 'Opening balance';

  @override
  String get rewardsCompensation => 'Migration adjustment';

  @override
  String get rewardsAdjustment => 'Adjustment';

  @override
  String get rewardsHeatShare => 'Promotion share';

  @override
  String get rewardsPurchase => 'Frame purchase';

  @override
  String get rewardsRefund => 'Refund';

  @override
  String get rewardsWithdraw => 'Reward reversed';

  @override
  String get sortLatest => 'Latest';

  @override
  String get sortHot => 'Hot';

  @override
  String get sortPopular => 'Popular';

  @override
  String get commentSortAsc => 'Oldest first';

  @override
  String get commentSortDesc => 'Newest first';

  @override
  String get commentSortOnlyOp => 'OP only';

  @override
  String get topicOpRepliesPending =>
      'No author replies in the loaded window. Load more to continue.';

  @override
  String get topicOpRepliesEmpty => 'No replies from the author yet';

  @override
  String get topicLaterReplies => 'Load newer replies';

  @override
  String get topicNewTopic => 'New topic';

  @override
  String get scheduleTitle => 'Course planner';

  @override
  String get scheduleFilters => 'Filters';

  @override
  String get scheduleCandidates => 'Candidates';

  @override
  String get scheduleTabTimetable => 'Plan preview';

  @override
  String get scheduleTabPick => 'Pick courses';

  @override
  String get scheduleTerm => 'Term';

  @override
  String get scheduleGrade => 'Grade';

  @override
  String get scheduleMajor => 'Major';

  @override
  String get scheduleSyncLatest => 'Sync latest';

  @override
  String get scheduleDataOutdated => 'Course data updated, tap to sync';

  @override
  String scheduleSyncedTo(String date) {
    return 'Synced to $date';
  }

  @override
  String get scheduleSyncConflictTitle => 'Plan sync conflict';

  @override
  String get scheduleSyncConflictBody =>
      'Your local schedule plans differ from the cloud copy. Which one should be kept?';

  @override
  String get scheduleSyncUseCloud => 'Use cloud';

  @override
  String get scheduleSyncKeepLocal => 'Keep local';

  @override
  String get scheduleWeekAll => 'All weeks';

  @override
  String scheduleWeekN(int week) {
    return 'Week $week';
  }

  @override
  String get scheduleCurrentWeek => 'Current week';

  @override
  String get schedulePlanNew => 'New plan';

  @override
  String get schedulePlanRename => 'Rename plan';

  @override
  String get schedulePlanDelete => 'Delete plan';

  @override
  String get schedulePlanClear => 'Clear courses';

  @override
  String schedulePlanN(int n) {
    return 'Plan $n';
  }

  @override
  String scheduleStatsCourses(int count) {
    return '$count courses';
  }

  @override
  String get scheduleStatsCredits => 'Credits';

  @override
  String get scheduleStatsHours => 'Hours';

  @override
  String get scheduleStatsConflicts => 'Conflicts';

  @override
  String get scheduleConflictBadge => 'Conflict';

  @override
  String scheduleConflictWith(String course) {
    return 'Conflicts with \"$course\"';
  }

  @override
  String scheduleConflictsWith(String course, int count) {
    return 'Conflicts with \"$course\" and $count other courses';
  }

  @override
  String get scheduleConflictCanAdd => 'Can still add';

  @override
  String get scheduleAddCustomEvent => 'Add placeholder';

  @override
  String get scheduleCustomEventLabel => 'Busy';

  @override
  String get scheduleExportPng => 'Export image';

  @override
  String get scheduleExportCsv => 'Export CSV';

  @override
  String get scheduleDegraded => 'Degraded search, results may be incomplete';

  @override
  String get scheduleNoReviewData => 'No review data yet';

  @override
  String get schedulePickClass => 'Pick class';

  @override
  String get scheduleCompulsory => 'Compulsory';

  @override
  String get scheduleOptional => 'Elective';

  @override
  String get scheduleSearchHint => 'Search course name';

  @override
  String get scheduleStaged => 'Staged';

  @override
  String get scheduleSelected => 'Selected';

  @override
  String get scheduleRemoveCourse => 'Remove';

  @override
  String get scheduleParityOdd => 'odd weeks';

  @override
  String get scheduleParityEven => 'even weeks';

  @override
  String scheduleWeeksN(String range) {
    return '$range weeks';
  }

  @override
  String get scheduleDayMon => 'Mon';

  @override
  String get scheduleDayTue => 'Tue';

  @override
  String get scheduleDayWed => 'Wed';

  @override
  String get scheduleDayThu => 'Thu';

  @override
  String get scheduleDayFri => 'Fri';

  @override
  String get scheduleDaySat => 'Sat';

  @override
  String get scheduleDaySun => 'Sun';

  @override
  String get scheduleMorning => 'Morning';

  @override
  String get scheduleAfternoon => 'Afternoon';

  @override
  String get scheduleEvening => 'Evening';

  @override
  String get coursesTitle => 'Courses';

  @override
  String get coursesSearchHint => 'Search courses';

  @override
  String get coursesFilterDepartment => 'Department';

  @override
  String get coursesFilterTerm => 'Term';

  @override
  String get coursesFilterCampus => 'Campus';

  @override
  String get coursesFilterInstructor => 'Instructor';

  @override
  String get coursesOnlyWithReviews => 'With reviews only';

  @override
  String coursesRatingCount(int count) {
    return '$count reviews';
  }

  @override
  String get coursesNoRating => 'No rating';

  @override
  String get courseDetailReviews => 'Reviews';

  @override
  String get courseShareThisReview => 'This review';

  @override
  String get courseDetailInfo => 'Course info';

  @override
  String get courseDetailOfferings => 'Classes';

  @override
  String get courseDetailLineage => 'History';

  @override
  String get courseDetailRelated => 'Related courses';

  @override
  String get courseDetailAiSummary => 'AI summary';

  @override
  String get courseDetailAiSummaryEmpty => 'No AI summary';

  @override
  String get courseBookmark => 'Bookmark';

  @override
  String get courseBookmarked => 'Bookmarked';

  @override
  String get courseWriteReview => 'Write review';

  @override
  String get reviewAnonymous => 'Anonymous';

  @override
  String get reviewSubmit => 'Submit';

  @override
  String get reviewHelpful => 'Helpful';

  @override
  String get reviewsEmpty => 'No reviews yet';

  @override
  String get wikiTitle => 'Wiki';

  @override
  String get wikiLinkOpenFailed => 'Could not open the link. Please try again.';

  @override
  String get wikiRecent => 'Recently updated';

  @override
  String get wikiEditOnGithub => 'Edit on GitHub';

  @override
  String get wikiToc => 'Contents';

  @override
  String get wikiNamespaces => 'Collections';

  @override
  String wikiViewCount(int count) {
    return '$count views';
  }

  @override
  String get settingsPush => 'Push notifications';

  @override
  String get settingsPushDenied =>
      'Notification permission denied, tap to open Settings';

  @override
  String get settingsFollowSiteTheme => 'Follow site theme';

  @override
  String get settingsFollowSiteThemeDesc => 'Use server-issued site colors';

  @override
  String get settingsNavigationStyle => 'Navigation';

  @override
  String get settingsNavigationDock => 'Floating dock';

  @override
  String get settingsNavigationBar => 'Classic bar';

  @override
  String get settingsNavigationStyleDesc => 'Wide windows keep the side rail.';

  @override
  String get richContentCopyCode => 'Copy code';

  @override
  String get richContentCodeCopied => 'Code copied';

  @override
  String get textSizeTitle => 'Text size';

  @override
  String get textSizeReset => 'Reset to default';

  @override
  String get textSizeDefault => 'Default';

  @override
  String textSizePercent(int percent) {
    return '$percent%';
  }

  @override
  String textSizeSummary(String appSize, String readingSize) {
    return 'App $appSize · Reading $readingSize';
  }

  @override
  String get textSizeGlobal => 'App text';

  @override
  String get textSizeGlobalDesc => 'All text in the app, including body text';

  @override
  String get textSizeReading => 'Reading text';

  @override
  String get textSizeReadingDesc =>
      'Adjusts body text in posts, Wiki pages and course reviews on top of app text';

  @override
  String get textSizePreview => 'Preview';

  @override
  String get textSizePreviewTime => '10m';

  @override
  String get textSizePreviewTitle =>
      'Drag a slider below to preview the change';

  @override
  String get textSizePreviewExcerpt =>
      'App text changes all text in the app. Reading text adjusts only body text on top of it.';

  @override
  String get textSizePreviewCategory => 'Guide';

  @override
  String get textSizePreviewBody =>
      '### Body text preview\nReading text changes only this post body. Everything else follows **app text**.\n\n- The default size is adapted to your system text size and screen';

  @override
  String get entryCourses => 'Courses';

  @override
  String get entrySchedule => 'Schedule';

  @override
  String get entryWiki => 'Wiki';

  @override
  String get navCampus => 'Campus';

  @override
  String get navShortcutsHint => 'Long press for shortcuts';

  @override
  String get campusTitle => 'My campus';

  @override
  String get campusSubtitle =>
      'Find courses, plan your week and share campus knowledge.';

  @override
  String get campusCoursesHint => 'Explore courses and student reviews';

  @override
  String get campusScheduleHint => 'Plan your week, check conflicts and export';

  @override
  String get campusWikiHint => 'A campus guide built by the community';

  @override
  String get publishMoment => 'Moment';

  @override
  String get publishQuestion => 'Question';

  @override
  String get publishArticle => 'Article';

  @override
  String get publishNext => 'Next';

  @override
  String get publishGallery => 'Choose photos, then tell your story';

  @override
  String get publishGalleryHint => 'Up to 9 photos. Hold and drag to reorder.';

  @override
  String get publishBodyDragHint =>
      'Long-press an image in the body to drag it to any paragraph.';

  @override
  String get publishMomentTitleHint => 'Title (optional)';

  @override
  String get publishCategoryLabel => 'Category';

  @override
  String publishCategoryLimit(int count) {
    return 'Up to $count';
  }

  @override
  String get publishCategoryPickOne => 'Choose a category';

  @override
  String get publishImageOrderTitle => 'Image order';

  @override
  String get publishImageOrderHint =>
      'Long-press and drag to change where each image appears';

  @override
  String publishImageOrderPosition(int index) {
    return 'Image $index';
  }

  @override
  String publishStepOf(int current, int total) {
    return 'Step $current of $total';
  }

  @override
  String get publishFormatting => 'Formatting';

  @override
  String get publishClassification => 'Choose categories';

  @override
  String get publishLeaveTitle => 'Keep your work?';

  @override
  String get publishLeaveBody =>
      'Save a copy on this device before leaving, or discard these changes.';

  @override
  String get publishDiscard => 'Discard changes';

  @override
  String get publishContinue => 'Keep editing';

  @override
  String get publishImageOnlyTitle => 'A moment to share';

  @override
  String get publishTypeLocked => 'The original type is retained when editing';

  @override
  String get profileMore => 'More options';

  @override
  String get profileContent => 'My content';

  @override
  String get profileTrash => 'Recycle bin';

  @override
  String get profileAdmin => 'Admin workspace';

  @override
  String get fabDiscussion => 'Jump to discussion';

  @override
  String get fabRefresh => 'Refresh and return to top';

  @override
  String get contentRestore => 'Restore';

  @override
  String get contentDelete => 'Delete';

  @override
  String get contentPurge => 'Delete permanently';

  @override
  String get contentDeleteConfirm =>
      'Content moves to the recycle bin and can be restored within 30 days when eligible.';

  @override
  String get contentPurgeConfirm =>
      'This cannot be undone. Text and images will be permanently erased.';

  @override
  String get contentPassword => 'Enter your current password to confirm';

  @override
  String get contentSelected => 'Selected';

  @override
  String get contentSelectAll => 'Select loaded items';

  @override
  String get contentEmpty => 'No content here yet';

  @override
  String get contentTrashHint =>
      'Eligible content can be restored for 30 days. Moderated removals cannot be restored here.';

  @override
  String get commonConfirm => 'Confirm';

  @override
  String get adminUnavailable =>
      'The admin console is unavailable. Check your permissions, session and connection, then retry.';

  @override
  String get adminDownloadFailed =>
      'Could not download the export. Please try again.';

  @override
  String get publishGalleryTooMany =>
      'Up to 9 images are supported. Use fewer images and try again.';

  @override
  String get profileActivity => 'Activity';

  @override
  String get profileBookmarks => 'Bookmarks';

  @override
  String get profileModeration => 'Moderation workspace';

  @override
  String get settingsCloseAccount => 'Close account';

  @override
  String get settingsCloseAccountWarning =>
      'Account closure is irreversible and signs out all devices. Keep historical content under an anonymized identity, or request deletion of your content. Retention rules may preserve some content. Enter your current password to confirm.';

  @override
  String get settingsCloseKeepContent => 'Keep anonymized content';

  @override
  String get settingsCloseDeleteContent => 'Request content deletion';

  @override
  String get publishUndo => 'Undo';

  @override
  String get publishRedo => 'Redo';

  @override
  String get publishHeading => 'Heading · hold to pick level';

  @override
  String get publishHeadingLevel1 => 'Heading 1';

  @override
  String get publishHeadingLevel2 => 'Heading 2';

  @override
  String get publishHeadingLevel3 => 'Heading 3';

  @override
  String get publishToolLink => 'Insert link';

  @override
  String get publishLinkInvalid => 'Enter a valid http, https or email link.';

  @override
  String get publishPhotoLibrary => 'Choose from library';

  @override
  String get publishCamera => 'Take a photo';

  @override
  String get settingsWebsiteName => 'Website name';

  @override
  String get settingsWebsite => 'Website';

  @override
  String get settingsSocialLinks => 'Social links';

  @override
  String get settingsProfileLanguage => 'Profile language';

  @override
  String get settingsInvalidLink => 'Enter a valid http or https link';

  @override
  String get siteInfoTitle => 'About the community';

  @override
  String get siteInfoAnalytics => 'App visit statistics';

  @override
  String get siteInfoAnalyticsDescription =>
      'Official Android, iOS and HarmonyOS releases connected to https://f.yourtj.de automatically collect public-page visits for guests and signed-in users. There is no statistics switch. New installations and upgrades use this policy, including when statistics were disabled in an older version. Debug builds, other servers, Web and desktop builds do not use this native collection channel.\n\nWhile the App is in the foreground, it sends fixed public-page categories, the YourTJ App marker, OS family and phone/tablet type to YourTJ’s own Umami service at umi.yourtj.de for visit statistics and the status page. It does not send accounts, credentials, device or advertising identifiers, post/course IDs, search terms or content. Campus, schedules, messages, notifications, profiles, login, settings, writing and administration pages are excluded.\n\nThe service receives your network IP and general client headers and may derive an approximate country, region or city. No GPS location is collected. Visitor estimates are not linked to accounts.\n\nBackgrounding stops sends and discards pending visits. Requests are not retried, and the App stores no visit queue or visitor identifier on disk. The analytics cache token exists only in memory. Delivered records follow the service’s retention settings and are not removed when you leave the App. The status page shows only coarse device, OS and client categories and aggregate counts.';

  @override
  String get siteInfoLinks => 'Community links';

  @override
  String get siteInfoSponsors => 'Supporters';

  @override
  String get siteInfoTerms => 'Terms of service';

  @override
  String get siteInfoPrivacy => 'Privacy policy';

  @override
  String get siteInfoEmpty => 'No public content yet';

  @override
  String get settingsUsernameHint =>
      'This is your sign-in name. Site naming rules apply.';

  @override
  String get settingsUsernameUpdated => 'Username updated';

  @override
  String get settingsPresetAvatar => 'Choose a preset avatar';

  @override
  String get coursesManagement => 'Manage courses';

  @override
  String get coursesReviewModeration => 'Review moderation';

  @override
  String get settingsCover => 'Profile cover';

  @override
  String get settingsCoverDescription => 'Choose an image and adjust the crop';

  @override
  String get settingsCoverRemove => 'Remove cover';

  @override
  String get settingsCoverRemoveConfirm =>
      'Your profile will use the default background.';

  @override
  String get settingsCoverMinSize =>
      'Choose an image at least 1200 × 240 pixels';

  @override
  String get settingsCoverSafeArea =>
      'The bright center is the main mobile view. The full width is preserved for wider screens.';

  @override
  String get settingsCropHint => 'Drag to reposition. Pinch to zoom.';

  @override
  String get settingsCropPreview => 'Image crop preview';

  @override
  String get settingsCropZoom => 'Zoom';

  @override
  String get settingsCropReset => 'Reset position';

  @override
  String get settingsImageSaved => 'Image updated';

  @override
  String settingsImageTooLarge(int maxMb) {
    return 'Image must be no larger than $maxMb MB';
  }

  @override
  String get settingsOAuthUnavailable => 'Not enabled on this site';

  @override
  String get settingsOAuthOpenBrowser => 'Manage connections in browser';

  @override
  String settingsOAuthBrowserHint(String username) {
    return 'Sign in as @$username in the browser to connect an account. Connections refresh when you return to the app.';
  }

  @override
  String get commonRefresh => 'Refresh';

  @override
  String get topicEarliest => 'Earliest';

  @override
  String get topicLatest => 'Latest';

  @override
  String get topicEarlierReplies => 'Load earlier replies';

  @override
  String get topicHistory => 'Revision history';

  @override
  String get topicHistoryUnavailable => 'This version is unavailable';

  @override
  String get topicHistoryEmpty => 'No revisions yet';

  @override
  String get topicDeleteConfirm =>
      'Delete this content? Recoverable items can be found in the recycle bin.';

  @override
  String get topicModerateBan => 'Hide content';

  @override
  String get topicModerateUnban => 'Restore visibility';

  @override
  String get topicModerateConfirm => 'Change the visibility of this content?';

  @override
  String get topicShare => 'Share';

  @override
  String get topicEditReply => 'Edit reply';

  @override
  String get topicOriginalReply => 'Original reply';

  @override
  String get topicRemoved => 'This content has been deleted or removed';

  @override
  String get topicBookmark => 'Bookmark';

  @override
  String get topicBookmarked => 'Remove bookmark';

  @override
  String get topicLike => 'Like';

  @override
  String get authEmailPrefix => 'Email username';

  @override
  String get authEmailDomain => 'Email domain';

  @override
  String get authAgreePolicies =>
      'I have read and agree to the published policies';

  @override
  String get authPasswordMismatch => 'The passwords do not match';

  @override
  String get schedulerWebTitle => 'Explore the full course planner on the Web';

  @override
  String get schedulerWebAction => 'Open f.yourtj.de';

  @override
  String get schedulerPlanDisclaimer =>
      'This is a course plan. Final enrolment is determined by the university.';

  @override
  String get campusExploreCourses =>
      'Find your next course through student reviews';

  @override
  String get campusPlanTitle => 'Turn your course shortlist into a plan';

  @override
  String get campusPlanDescription =>
      'Compare offerings and check conflicts before choosing.';

  @override
  String get loginGoogle => 'Continue with Google';

  @override
  String get loginGithub => 'Continue with GitHub';

  @override
  String get wikiSearchUnavailable =>
      'Search is unavailable. You can still browse the directory.';

  @override
  String get wikiSearchHint => 'Search campus knowledge';

  @override
  String get wikiExploreTitle => 'Your campus companion';

  @override
  String notificationComment(String actor) {
    return '$actor commented on your topic';
  }

  @override
  String notificationMention(String actor) {
    return '$actor mentioned you';
  }

  @override
  String get mentionListboxLabel => 'Mention users';

  @override
  String get mentionLoading => 'Searching users…';

  @override
  String get mentionNoResults => 'No matching users';

  @override
  String get mentionSearchFailed => 'User search failed, keep typing';

  @override
  String get mentionKeepTyping => 'Keep typing to search users';

  @override
  String get mentionTagReplyTarget => 'Replying to';

  @override
  String get mentionTagTopicAuthor => 'Topic author';

  @override
  String get mentionTagParticipant => 'Participant';

  @override
  String get mentionAgentLabel => 'Bot';

  @override
  String notificationPostReply(String actor) {
    return '$actor replied to you';
  }

  @override
  String notificationTopicPost(String actor) {
    return '$actor posted a reply in a topic you follow';
  }

  @override
  String notificationFollow(String actor) {
    return '$actor followed you';
  }

  @override
  String notificationLike(String actor) {
    return '$actor liked your reply';
  }

  @override
  String get notificationWikiUpdated => 'A Wiki page you follow was updated';

  @override
  String notificationBadge(String badge) {
    return 'You earned the “$badge” badge';
  }

  @override
  String get notificationNew => 'You have a new system notification';

  @override
  String get notificationSomeone => 'Someone';

  @override
  String get profileRoleAdmin => 'Admin';

  @override
  String get profileOnline => 'Online';

  @override
  String get profileAccountClosedBadge => 'Deactivated';

  @override
  String get profileAccountClosedTitle => 'Account deactivated';

  @override
  String get profileAccountClosedDescription =>
      'This account has been deactivated. Historical content stays visible, but the profile is no longer accessible.';

  @override
  String profileJoinedAt(String date) {
    return 'Joined $date';
  }

  @override
  String profileLastActive(String time) {
    return 'Last active $time';
  }

  @override
  String get profileActionSignup => 'Joined the community';

  @override
  String get profileActionPost => 'Published a topic';

  @override
  String get profileActionLike => 'Liked';

  @override
  String get profileActionFollow => 'Followed';

  @override
  String get profileActionComment => 'Replied';

  @override
  String get replyQuoteExpand => 'Show full quote';

  @override
  String get replyQuoteCollapse => 'Collapse quote';

  @override
  String get notificationBadgeUnnamed => 'You earned a new badge';

  @override
  String get settingsAppLanguage => 'App language';

  @override
  String get settingsLanguageSystem => 'Follow system';

  @override
  String scheduleGradeYear(String year) {
    return 'Class of $year';
  }

  @override
  String get schedulePeriods => 'Periods';

  @override
  String get scheduleWeeksLabel => 'Weeks';

  @override
  String schedulePeriodRange(String range) {
    return 'Periods $range';
  }

  @override
  String get courseCopyCreditUnit => 'Credits';

  @override
  String get courseCopyNoTeacher => 'No teacher';

  @override
  String get courseCopyCatalogEmptyTitle => 'No courses yet';

  @override
  String get courseCopyCatalogEmptyDescription =>
      'The course catalog has not been imported yet.';

  @override
  String get courseCopyNoFilterResults => 'No courses match these filters.';

  @override
  String get courseCopyNoFilterResultsDescription =>
      'Try adjusting or clearing filters to see more courses.';

  @override
  String get courseCopyClearSearch => 'Clear search';

  @override
  String get courseCopyDone => 'Done';

  @override
  String get courseCopyNoOptions => 'No options available';

  @override
  String courseCopySelectedCount(int count) {
    return '$count selected';
  }

  @override
  String get courseCopyInstructorInputHint =>
      'Enter an instructor name and press enter';

  @override
  String get courseCopyInstructorAdd => 'Add';

  @override
  String get courseCopyInstructorEmptyHint =>
      'Add instructors with the field above';

  @override
  String get courseCopyAliasesLabel => 'Aliases: ';

  @override
  String get courseCopyLegacyNamesLabel => 'Former name: ';

  @override
  String get courseCopyReviewScopeTeam => 'Teaching Team';

  @override
  String get courseCopyReviewScopeCourse => 'Course-level Reviews';

  @override
  String get courseCopyTeamInstructorsPrefix => 'Teaching team · ';

  @override
  String courseCopyTeamInstructorsSuffix(int count) {
    return ' ($count teachers)';
  }

  @override
  String get courseCopyRatingTitle => 'Course rating';

  @override
  String get courseCopyRatingOutOf => '/ 5.0';

  @override
  String get courseCopyNoRatingQuiet => 'No rating yet';

  @override
  String get courseCopyOfferingsEmpty => 'No offerings yet.';

  @override
  String get courseCopyOfferingFocusLabel =>
      'Showing reviews for this class only';

  @override
  String get courseCopyOfferingFocusClear => 'Show all reviews';

  @override
  String get courseCopySummaryGenerated => 'Generated';

  @override
  String get courseCopySummaryKeywords => 'Keywords';

  @override
  String get courseCopySummaryPros => 'Pros';

  @override
  String get courseCopySummaryCons => 'Cons';

  @override
  String get courseCopySummaryRepresentativeReviews => 'Representative reviews';

  @override
  String get courseCopySummarySentimentPositive => 'Positive';

  @override
  String get courseCopySummarySentimentNeutral => 'Neutral';

  @override
  String get courseCopySummarySentimentNegative => 'Negative';

  @override
  String get courseCopySummaryRefresh => 'Refresh';

  @override
  String get courseCopySummaryExpand => 'Expand';

  @override
  String get courseCopySummaryCollapse => 'Collapse';

  @override
  String get courseCopySummaryDisclaimer =>
      'Generated by AI from student reviews. For reference only; not a course recommendation.';

  @override
  String get courseCopySummaryInsufficient =>
      'Not enough reviews to generate an AI summary yet.';

  @override
  String get courseCopySummaryLoadFailed =>
      'Failed to generate the AI summary. Please try again later.';

  @override
  String get courseCopyWriteReviewTitle => 'Write a review';

  @override
  String get courseCopyEditReviewTitle => 'Edit review';

  @override
  String get courseCopySelectOffering => 'Select offering';

  @override
  String get courseCopyRatingLabel => 'Rating';

  @override
  String get courseCopyContentLabel => 'Review';

  @override
  String get courseCopyContentPlaceholder =>
      'Share your experience with the course, teaching quality, or grading…';

  @override
  String get courseCopyRatingRequired => 'Please choose a 1–5 star rating.';

  @override
  String get courseCopyContentRequired => 'Review content cannot be empty.';

  @override
  String get courseCopyAnonymousLabel =>
      'Post anonymously (identity hidden from the public)';

  @override
  String get courseCopyAnonymousTitle => 'Post anonymously';

  @override
  String get courseCopyAnonymousHint => 'Your identity stays hidden';

  @override
  String courseCopyPublishAs(String name) {
    return 'Posting as $name';
  }

  @override
  String get courseCopyPublishPublic => 'Public identity';

  @override
  String get courseCopySubmitSuccess => 'Submitted';

  @override
  String get courseCopyUpdateSuccess => 'Updated';

  @override
  String get courseCopyDelete => 'Delete';

  @override
  String get courseCopyDeleteReviewTitle => 'Delete review';

  @override
  String get courseCopyConfirmDeleteReview =>
      'Delete this review? This cannot be undone.';

  @override
  String get courseCopyReviewDeleted => 'Review deleted';

  @override
  String get courseCopyOperationFailed =>
      'Operation failed. Please try again later.';

  @override
  String get courseCopyReviewsLoadFailed =>
      'Failed to load reviews. Please try again later.';

  @override
  String get courseCopyAuthorAnonymousLabel => 'Anonymous';

  @override
  String get courseCopyAuthorLegacyLabel => 'Legacy anonymous review';

  @override
  String get courseCopyRelatedTeacherCoursesTitle =>
      'Other courses by the same teachers';

  @override
  String get courseCopyRelatedOtherTeachersTitle =>
      'Other teachers of this course';

  @override
  String get courseCopyRelatedEmpty => 'No related content';

  @override
  String get courseCopyRelationEquivalent => 'Equivalent';

  @override
  String get courseCopyRelationRenamed => 'Renamed';

  @override
  String get courseCopyRelationSplit => 'Split';

  @override
  String get courseCopyRelationMerged => 'Merged';

  @override
  String get courseCopyRelationRelated => 'Related';

  @override
  String get courseCopySummaryConsensusStrongRecommend =>
      'Strongly recommended';

  @override
  String get courseCopySummaryConsensusRecommend => 'Recommended';

  @override
  String get courseCopySummaryConsensusNeutral => 'Mixed';

  @override
  String get courseCopySummaryConsensusCautious => 'Caution advised';

  @override
  String get courseCopySummaryConsensusNotRecommend => 'Not recommended';

  @override
  String get courseCopySummaryConsensusTextStrongRecommend =>
      'Most students strongly recommend this course.';

  @override
  String get courseCopySummaryConsensusTextRecommend =>
      'Most students recommend this course.';

  @override
  String get courseCopySummaryConsensusTextNeutral =>
      'Students have mixed opinions about this course.';

  @override
  String get courseCopySummaryConsensusTextCautious =>
      'Most students advise caution before choosing this course.';

  @override
  String get courseCopySummaryConsensusTextNotRecommend =>
      'Most students do not recommend this course.';

  @override
  String get topicJoinDiscussion => 'Join discussion';

  @override
  String get updateCheck => 'Check for updates';

  @override
  String get updateAvailable => 'Update available';

  @override
  String get updateLatest => 'You’re up to date';

  @override
  String get updateFailed =>
      'Unable to check or download updates. Please try again later.';

  @override
  String get updateDownload => 'Download update';

  @override
  String get updateSkip => 'Skip this version';

  @override
  String get updateLater => 'Later';

  @override
  String get updatePreparing => 'Choosing the fastest download source…';

  @override
  String get updateDownloading => 'Downloading…';

  @override
  String get updateReady => 'Update verified and ready to install.';

  @override
  String get updateInstall => 'Install update';

  @override
  String get updatePermission =>
      'Allow YourTJ to install apps, then return and tap Install again.';

  @override
  String get updateRetry => 'Retry';

  @override
  String get updateCancelDownload => 'Cancel download';

  @override
  String get updateIncomplete =>
      'The update didn’t finish. Check your connection and try again.';

  @override
  String get updateOpenAppStore => 'View on App Store';

  @override
  String get updateOpenTestFlight => 'View TestFlight in App Store';

  @override
  String get updateTestFlightInstructions =>
      'This opens TestFlight\'s App Store page. If TestFlight is installed, open it and check YourTJ for the beta update.';

  @override
  String get updateOpenPermissionSettings => 'Open install permission settings';

  @override
  String get updateChannelUnknown =>
      'Update channel could not be verified. You can still view release history in About.';

  @override
  String get releaseNotes => 'What’s new';

  @override
  String get releaseNotesHistory => 'Release history';

  @override
  String get releaseNotesEmpty => 'No release notes are available right now.';

  @override
  String get releaseNotesEarlier =>
      'Includes other improvements from earlier versions.';

  @override
  String get releaseNotesIncomplete =>
      'Earlier release notes are incomplete. This prompt shows notes for the target release only.';

  @override
  String get releaseHistoryIncomplete =>
      'The available history is incomplete for this release channel.';

  @override
  String get releaseNotesMore => 'Show all updates';

  @override
  String get releaseNotesFewer => 'Show fewer';

  @override
  String releaseNotesShowRemaining(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: 'Show $count more updates',
      one: 'Show 1 more update',
    );
    return '$_temp0';
  }

  @override
  String get releaseNotesRequired => 'Required';

  @override
  String get releaseNotesHistoryError =>
      'Release history is temporarily unavailable.';

  @override
  String get releaseNotesKindFeature => 'New';

  @override
  String get releaseNotesKindImprovement => 'Improved';

  @override
  String get releaseNotesKindFix => 'Fixed';

  @override
  String get releaseNotesKindSecurity => 'Security';

  @override
  String get settingsPushConsent =>
      'Enable system notifications via Apple (iOS) or JPush and device vendors (Android). These services process push identifiers and notification content.';

  @override
  String get settingsPushUnsupported => 'Push is not configured in this build';

  @override
  String get settingsPushServerDisabled =>
      'The server has not enabled this delivery channel. Tap to retry.';

  @override
  String get settingsPushFailed =>
      'Push registration failed. Check your connection and tap to retry.';

  @override
  String get settingsPushPrivacy => 'JPush privacy policy (Android)';

  @override
  String get accountFollowing => 'Following';

  @override
  String get accountFollowers => 'Followers';

  @override
  String get publishMomentHint => 'Share a moment from campus life';

  @override
  String get publishArticleHint => 'Share your experience, stories and ideas';

  @override
  String get publishQuestionHint => 'Ask a question and explore it together';

  @override
  String get accountContent => 'My content';

  @override
  String get commonEndOfList => 'You’re all caught up';

  @override
  String get campusTools => 'Campus tools';

  @override
  String get campusCoursesTitle => 'Discover courses';

  @override
  String get campusCoursesEmpty =>
      'No course reviews yet. Explore the course catalog.';

  @override
  String get notificationsEmptyDescription =>
      'Replies, mentions and follows will appear here. Explore what’s new on campus.';

  @override
  String get draftsEmptyDescription =>
      'Save unfinished ideas as drafts and come back when you’re ready.';

  @override
  String get messagesSending => 'Sending…';

  @override
  String get messagesSent => 'Sent';

  @override
  String get messagesFailed => 'Not sent';

  @override
  String get messagesRetry => 'Retry sending';

  @override
  String get draftLocalSaved => 'Saved on this device';

  @override
  String get draftLocalSaving => 'Saving…';

  @override
  String get draftLocalSaveFailed => 'Could not save locally. Try again.';

  @override
  String get draftLocalRestored => 'Your unfinished draft has been restored';

  @override
  String get draftLocalSection => 'On this device';

  @override
  String get draftCloudSection => 'Cloud drafts';

  @override
  String get draftKeepAndLeave => 'Save and leave';

  @override
  String get draftDeleteLocal => 'Delete local draft';

  @override
  String get draftLocalOnly => 'Stored only on this device';

  @override
  String get searchRecent => 'Recent searches';

  @override
  String get searchClearRecent => 'Clear history';

  @override
  String get searchCourses => 'Search courses';

  @override
  String get searchWiki => 'Search Wiki';

  @override
  String get searchIdleHint =>
      'Search topics, users and categories. Your recent searches will appear here.';

  @override
  String searchFor(String query) {
    return 'Search for “$query”';
  }

  @override
  String searchCoursesFor(String query) {
    return 'Search courses for “$query”';
  }

  @override
  String searchWikiFor(String query) {
    return 'Search the Wiki for “$query”';
  }

  @override
  String get searchRemoveRecent => 'Remove from recent searches';

  @override
  String get searchSeeAll => 'See all';

  @override
  String searchNoResults(String query) {
    return 'No results for “$query”';
  }

  @override
  String get searchNoResultsHint =>
      'Try different keywords, or search courses and the Wiki.';

  @override
  String get refreshFailedRetained =>
      'Refresh failed. Your current content is still here.';

  @override
  String get scheduleOpenWebShort => 'Web version';

  @override
  String get settingsProfileLinks => 'Website and social links';

  @override
  String get settingsAvatarSources => 'Choose a preset or upload a photo';

  @override
  String get settingsEmailChangeStaged =>
      'An activation email was sent to your new address. Check your inbox to activate it.';

  @override
  String settingsEmailPending(String email) {
    return 'Awaiting confirmation: $email';
  }

  @override
  String get campusOfficialTitle => 'My campus · official identity';

  @override
  String get campusOfficialSubtitle =>
      'Connect Tongji for your timetable, grades and campus notices';

  @override
  String get campusToday => 'Today';

  @override
  String get campusTimetable => 'School timetable';

  @override
  String get campusAcademics => 'Academic records';

  @override
  String get campusMessages => 'School notices';

  @override
  String get campusCalendars => 'Calendars';

  @override
  String get campusConnection => 'Connection';

  @override
  String get campusExplore => 'Explore campus';

  @override
  String get campusTodayCourses => 'Today’s classes';

  @override
  String get campusNoClasses => 'No classes today. Enjoy your day.';

  @override
  String get campusNoNotices => 'No campus notices yet';

  @override
  String get campusAllNotices => 'All notices';

  @override
  String get campusBind => 'Connect Tongji identity';

  @override
  String get campusReauthorize => 'Update school authorization';

  @override
  String get campusReplace => 'Change linked identity';

  @override
  String get campusUnbind => 'Unlink identity';

  @override
  String get campusUnbindBody =>
      'This removes campus credentials and disables sign-in with this Tongji identity. Your email and forum content remain. Use email password recovery to set a password, or link an identity again.';

  @override
  String get campusConfirmBinding => 'Confirm connection';

  @override
  String get campusConfirmUpdate => 'Confirm authorization update';

  @override
  String get campusConfirmBody =>
      'Verify the school identity before confirming. It will be usable for sign-in, replacing any previous linked identity. Your account email stays unchanged.';

  @override
  String get campusPrivacy =>
      'One account, one school identity. Name, calendar and timetable snapshots are stored on this device for offline use. You can clear them below.';

  @override
  String get campusDisabled => 'Campus connection is not enabled on this site';

  @override
  String get campusUnavailable =>
      'School data is temporarily unavailable. Try again later.';

  @override
  String get campusUpstreamUnavailable =>
      'School services are temporarily unavailable. Try again later.';

  @override
  String get campusRulesAIUnavailable =>
      'AI is unavailable. Check the model connection in AI course summaries, or add rules manually.';

  @override
  String get campusRulesAIOutput =>
      'AI did not return valid rules. Add complete dates and explicit makeup mappings, or edit manually.';

  @override
  String get campusRulesLimited => 'Too many AI requests. Try again later.';

  @override
  String get campusNoData => 'No records yet';

  @override
  String get campusAuthRequired =>
      'School authorization needs updating. Your identity remains linked.';

  @override
  String get campusIdentityConflict =>
      'This identity is already linked, or the connection changed. Refresh and retry.';

  @override
  String get campusAuthExpired =>
      'This authorization attempt expired. Please start again.';

  @override
  String get campusMessageUnavailable =>
      'This notice is unavailable. Refresh the list.';

  @override
  String get campusMorning => 'Good morning';

  @override
  String get campusNoon => 'Good afternoon';

  @override
  String get campusAfternoon => 'Good afternoon';

  @override
  String get campusEvening => 'Good evening';

  @override
  String get campusNight => 'Up late?';

  @override
  String get campusWish1 =>
      'May your inspiration be more reliable than campus Wi-Fi.';

  @override
  String get campusWish2 =>
      'Good luck is on its way. It might be waiting at a red light.';

  @override
  String get campusWish3 =>
      'Why was the maths book sad? It had too many problems.';

  @override
  String get campusWish4 =>
      'Take your time. Trees don’t grow tall in a day either.';

  @override
  String get campusAnotherWish => 'Another thought';

  @override
  String get campusWeekUnknown => 'Teaching week unavailable';

  @override
  String get campusCreditProgress => 'Credit progress';

  @override
  String get campusGradeTrend => 'GPA by semester';

  @override
  String get campusCet => 'CET results';

  @override
  String get campusCourses => 'Course results';

  @override
  String get campusSchoolLogin => 'School sign-in';

  @override
  String get campusUpstreamGaps =>
      'Sports, health and course changes are not available. This client has no exam permission.';

  @override
  String get campusExportCalendar => 'Export course calendar';

  @override
  String get campusExportingCalendar => 'Exporting…';

  @override
  String get campusExportCalendarHint =>
      'Export the whole term as an .ics file to save or share with a calendar app. This snapshot does not sync timetable changes. The file contains courses and locations.';

  @override
  String get campusCalendarIncomplete =>
      'Term dates, teaching weeks or class times are incomplete. Refresh and try again.';

  @override
  String get campusCalendarEmpty =>
      'There are no scheduled classes to export this term.';

  @override
  String get campusApplyAdjustments => 'Apply holiday adjustments';

  @override
  String get campusApplyAdjustmentsHint =>
      'Use administrator-confirmed holidays and makeup dates; otherwise use the original timetable.';

  @override
  String get campusCalendarRules => 'View published adjustments';

  @override
  String get campusCalendarRulesHint =>
      'Today’s classes and exports with adjustments enabled use published rules. The weekly grid keeps the original timetable. Refresh or export to read the latest rules.';

  @override
  String get campusNoCalendarRules =>
      'No adjustments are published. The original timetable will be exported.';

  @override
  String campusMakeupDate(String original, String actual) {
    return 'Classes from $original move to $actual';
  }

  @override
  String get loginTongji => 'Continue with Tongji SSO';

  @override
  String get loginTongjiHint =>
      'After your first school verification, choose a username and password to register. Your student-ID@tongji.edu.cn and campus connection are verified without another email challenge.';

  @override
  String get loginTongjiPolicies =>
      'By continuing, you agree to the published policies:';

  @override
  String get linkPreviewExternalTitle => 'Leaving YourTJ';

  @override
  String linkPreviewExternalBody(String domain) {
    return 'You are going to $domain. Check the address before entering account, verification, or payment details.';
  }

  @override
  String get linkPreviewRememberDomain =>
      'Do not ask again for this domain during this session';

  @override
  String get linkPreviewContinue => 'Continue';

  @override
  String linkPreviewAuthorArtist(String author) {
    return 'Artist: $author';
  }

  @override
  String linkPreviewAuthorUploader(String author) {
    return 'Uploader: $author';
  }

  @override
  String get linkPreviewCampusFallbackTitle => 'Campus network';

  @override
  String get linkPreviewCampusFallbackDescription =>
      'Requires campus network access';

  @override
  String get linkPreviewPlatformAppleMusic => 'Apple Music';

  @override
  String get linkPreviewPlatformBilibili => 'Bilibili';

  @override
  String get linkPreviewResourceTypeAlbum => 'Album';

  @override
  String get linkPreviewResourceTypeSong => 'Song';

  @override
  String get linkPreviewResourceTypeVideo => 'Video';

  @override
  String campusTodayMakeup(String name, String date) {
    return '$name: today follows the timetable for $date.';
  }

  @override
  String campusTodayHoliday(String name) {
    return '$name: no classes today.';
  }

  @override
  String campusTodayMoved(String name) {
    return '$name: today’s classes have moved to another date.';
  }

  @override
  String get campusRulesUnavailable =>
      'Holiday rules could not be loaded. Retry later, or disable adjustments to export the original timetable.';

  @override
  String get planSyncTitle => 'Resolve plan conflicts';

  @override
  String get planSyncBody =>
      'Another device changed these items too. Choose each value to keep; other changes merge automatically.';

  @override
  String get planSyncLocal => 'Keep local';

  @override
  String get planSyncRemote => 'Use cloud';

  @override
  String get planSyncDeleted => 'Deleted';

  @override
  String get planSyncPlan => 'Plan';

  @override
  String get planSyncName => 'Name';

  @override
  String get planSyncCreatedAt => 'Created';

  @override
  String get planSyncCourse => 'Course';

  @override
  String get planSyncEvent => 'Custom event';

  @override
  String get planSyncLabel => 'Event name';

  @override
  String get planSyncDay => 'Day';

  @override
  String get planSyncSections => 'Periods';

  @override
  String get planSyncWeeks => 'Weeks';

  @override
  String get planSyncApply => 'Merge and save';

  @override
  String get planSyncDrafts => 'Recovery drafts';

  @override
  String get planSyncDraftHint =>
      'These drafts stay on this device and do not use cloud plan slots. Restoring creates a new plan.';

  @override
  String get planSyncRestore => 'Restore as new plan';

  @override
  String get planSyncAdopt => 'Sync this device’s local plans to this account';

  @override
  String get planSyncAdoptHint =>
      'These local plans do not yet belong to this account. Confirm before uploading.';

  @override
  String get planSyncCapacity =>
      'The cloud holds at most ten plans. Free a slot and retry.';

  @override
  String get planSyncRejected =>
      'Saving was rejected. The account cannot write or the plan data failed validation.';

  @override
  String get planSyncArchived =>
      'Local changes were saved as a recovery draft.';

  @override
  String get privateNoteEdit => 'Edit note';

  @override
  String get privateNoteLabel => 'Private note';

  @override
  String get privateNoteHint =>
      'Only you can see this. Up to 64 characters; save empty to clear.';

  @override
  String get badgeDisplayTitle => 'Profile badges';

  @override
  String get badgeDisplayHint =>
      'Display up to 5 badges, or clear all. Separate from your avatar badge.';

  @override
  String get badgeDisplayUp => 'Move up';

  @override
  String get badgeDisplayDown => 'Move down';

  @override
  String get notificationsMarkRead => 'Mark as read';

  @override
  String get scheduleWidgetSettingsTitle => 'Home screen schedule';

  @override
  String get scheduleWidgetPrivacyDescription =>
      'Widgets show course names, times, teachers and locations from the schedule saved on this device, plus the titles and locations of blocks you create (notes are excluded). If you agree, refreshing the schedule updates the home-screen view.';

  @override
  String get scheduleWidgetRefresh => 'Refresh from offline schedule';

  @override
  String get scheduleWidgetClear => 'Clear home screen data';

  @override
  String get scheduleWidgetCleared => 'Home screen schedule data cleared';

  @override
  String get scheduleWidgetDiagnostics => 'Refresh diagnostics';

  @override
  String get scheduleWidgetDiagnosticsDescription =>
      'If the date or class status is slow to update, check YourTJ\'s background activity and battery settings. Menu names vary by device.';

  @override
  String get scheduleWidgetTransparencyTitle =>
      'Widget background transparency';

  @override
  String get scheduleWidgetTransparencyDescription =>
      'Higher values reveal more of your wallpaper. The 0%–15% range balances the background effect with readable course text.';

  @override
  String campusSnapshotUpdated(String time) {
    return 'Device snapshot updated $time';
  }

  @override
  String get campusSnapshotStale =>
      'This snapshot may be outdated. Refresh for the latest data.';

  @override
  String get campusSnapshotOffline =>
      'Connection verification failed. Showing this device’s snapshot.';

  @override
  String get campusSnapshotRefreshFailed =>
      'Some data could not be updated. Previous content is retained.';

  @override
  String get campusDataNeedsRefresh =>
      'This content has not been updated. Refresh to load it.';

  @override
  String get campusCacheClear => 'Clear campus cache';

  @override
  String get campusCacheClearDescription =>
      'Remove campus snapshots and home-screen schedules from this device. Drafts, schedule plans and the school connection are kept.';

  @override
  String get campusCacheCleared => 'Campus cache cleared';

  @override
  String get campusCacheClearFailed =>
      'Some cached data could not be cleared. Please retry.';

  @override
  String get scheduleTimeAxis => 'Sections';

  @override
  String scheduleEmptyCell(String day, int section) {
    return '$day, section $section, choose a course';
  }

  @override
  String scheduleSectionsN(String range) {
    return 'Sections $range';
  }

  @override
  String get scheduleGridScrollHint => 'Swipe sideways to view the full week';

  @override
  String get coursesFilterSearchHint => 'Search filter options';

  @override
  String get coursesFilterNoMatches => 'No matching filter options';

  @override
  String get coursesClearSelection => 'Clear selection';

  @override
  String get coursesResetSearch => 'Reset search and filters';

  @override
  String get coursesFilterLoadFailed => 'Filter options could not be loaded.';

  @override
  String get coursesPaginationStalled =>
      'No additional courses arrived. Try loading this page again.';

  @override
  String get messagesNewMessages => 'New messages · Jump to latest';

  @override
  String get messagesReadSyncFailed =>
      'Read status could not sync. Unread messages are preserved.';

  @override
  String get messagesReadUnavailable =>
      'This server does not support individual read receipts. Unread messages are preserved.';

  @override
  String get messagesDraftLabel => 'Draft';

  @override
  String get messagesDraftStorageFailed =>
      'Could not read or save message drafts on this device. Try again.';

  @override
  String get draftCollapse => 'Collapse';

  @override
  String get draftKindNew => 'New topic';

  @override
  String get draftKindServer => 'Cloud draft recovery';

  @override
  String get draftKindEdit => 'Topic edit';

  @override
  String get draftKindReply => 'Reply';

  @override
  String get draftLocalEmpty =>
      'Unfinished writing is saved here on this device.';

  @override
  String get draftReplyLeaveUnsaved =>
      'The latest reply changes could not be saved. Continue editing to retry, or leave without these changes. Any previously saved local copy will remain.';

  @override
  String get publishMediaQueueTitle => 'Photo uploads';

  @override
  String get publishMediaPendingWarning =>
      'Some photos have not uploaded. Finish uploading or remove them before saving, publishing, switching type or leaving.';

  @override
  String get publishMediaTemporary =>
      'Photos waiting to upload are kept only during this edit. Select them again if the app closes.';

  @override
  String get publishMediaUploading => 'Uploading';

  @override
  String get publishMediaWaiting => 'Waiting for the previous photo';

  @override
  String get publishMediaSavedPartial =>
      'Text and uploaded photos saved on this device';

  @override
  String get draftSearchHint => 'Search titles and text';

  @override
  String get draftSearchScope =>
      'Search device drafts and the current cloud list.';

  @override
  String draftMatchCount(int count) {
    return 'Drafts shown: $count';
  }

  @override
  String get draftNoMatches => 'No drafts match these conditions.';

  @override
  String get draftClearFilters => 'Clear search and filters';

  @override
  String get draftDeleteDone =>
      'Local draft deleted. You can undo the latest deletion.';

  @override
  String get draftDeleteRestored => 'Draft restored on this device';

  @override
  String get draftRestoreConflict =>
      'An existing copy was kept without changes.';

  @override
  String get draftRestoreFailed =>
      'Could not restore the draft. Try Undo again.';

  @override
  String get settingsDataStorage => 'Data and storage';

  @override
  String get settingsProfileDisplay => 'Profile and display';

  @override
  String get settingsNotSet => 'Not set';

  @override
  String get settingsUnsavedTitle => 'Discard unsaved changes?';

  @override
  String get settingsUnsavedBody =>
      'Your changes have not been saved. Leaving will discard them.';

  @override
  String get settingsKeepEditing => 'Keep editing';

  @override
  String get settingsDiscardChanges => 'Discard changes';

  @override
  String get settingsPushPreference => 'Allow push notifications';

  @override
  String get settingsPushDelivery => 'Delivery on this device';

  @override
  String get settingsPushReady => 'Ready to receive notifications';

  @override
  String get settingsPushOff => 'Not enabled';

  @override
  String get settingsPushIOSConsent =>
      'Apple Push Notification service processes your device push identifier and notification content to deliver notifications.';

  @override
  String get settingsPushAndroidConsent =>
      'JPush and your device manufacturer process your device push identifier and notification content to deliver notifications.';

  @override
  String get settingsDeviceUnknown => 'Other device';

  @override
  String get settingsDeviceCurrent => 'This device';

  @override
  String get badgeDisplayReorder => 'Drag to reorder';

  @override
  String badgeDisplaySelectedCount(int count) {
    return 'Displayed $count/5';
  }

  @override
  String get sortFollowing => 'Following';

  @override
  String get notificationsUnreadEmpty => 'You’re all caught up';

  @override
  String get notificationsUnreadEmptyDescription =>
      'You have read all your notifications.';

  @override
  String get homeAllCategories => 'All categories';

  @override
  String get sortNew => 'Newest posts';

  @override
  String get profileRoleAdminDescription =>
      'Helps maintain the community and keep the forum running.';

  @override
  String profileBadgeEarnedOn(String date) {
    return 'Earned on $date';
  }

  @override
  String settingsProfilePartialSave(String saved) {
    return 'Saved: $saved. Your remaining changes are still here. Try saving again.';
  }

  @override
  String get userBlock => 'Block user';

  @override
  String get userUnblock => 'Unblock user';

  @override
  String get userBlocks => 'Blocked users';

  @override
  String get userBlockExplanation =>
      'Blocking stops new direct messages and interaction notifications in both directions. Public content and existing messages remain available for context and reporting.';

  @override
  String get userBlocksEmpty => 'No blocked users';

  @override
  String get messageCopied => 'Copied';

  @override
  String get messageReply => 'Reply';

  @override
  String get messagesJumpToQuotedMessage => 'Jump to quoted message';

  @override
  String get messagesReturnToReplySource => 'Back to where you were';

  @override
  String get messageReplyCancel => 'Cancel reply';

  @override
  String get messageReplySelf => 'You';

  @override
  String get messageReport => 'Report message';

  @override
  String get messageReportPrivacy =>
      'Submitting shares this message and your explanation with site administrators for review. The rest of the conversation is not submitted.';

  @override
  String get contentReport => 'Report content';

  @override
  String get reportSpam => 'Spam';

  @override
  String get reportAbuse => 'Abuse or harassment';

  @override
  String get reportIllegal => 'Illegal content';

  @override
  String get reportIrrelevant => 'Off-topic content';

  @override
  String get reportOther => 'Other';

  @override
  String get messageActions => 'Message actions';

  @override
  String get messageForwardIndividualLimit =>
      'Use merged history for more than 10 messages.';

  @override
  String get messageForward => 'Forward';

  @override
  String get messageSelect => 'Select messages';

  @override
  String messagesSelected(int count) {
    return '$count selected';
  }

  @override
  String get messageForwardTitle => 'Forward messages';

  @override
  String get messageForwardIndividual => 'Individually';

  @override
  String get messageForwardMerged => 'As chat history';

  @override
  String get messageForwardExplanation =>
      'Selected messages are copied to recipients. Merged history includes original sender names and times.';

  @override
  String messageForwardTargets(int count) {
    return 'Forward to $count people';
  }

  @override
  String get messageForwardConfirm => 'Confirm forwarding';

  @override
  String get messageForwardSuccess => 'Sent';

  @override
  String get messageForwardFailed => 'Not sent';

  @override
  String get messageForwardPending => 'Pending';

  @override
  String get messageForwardSending => 'Sending';

  @override
  String get messageForwardRetry => 'Retry unfinished deliveries';

  @override
  String get messageForwardResume => 'Continue forwarding';

  @override
  String messageForwardLimit(int count) {
    return 'Select up to $count messages';
  }

  @override
  String messageForwardRecipientLimit(int count) {
    return 'Select up to $count recipients';
  }

  @override
  String get messageForwardHistory => 'Chat history';

  @override
  String messageForwardCount(int count) {
    return '$count messages';
  }

  @override
  String get messageForwardEmptyRecipients =>
      'No conversations or contacts available';

  @override
  String get messageForwardCancelRemaining => 'Discard remaining deliveries';

  @override
  String get messageForwardAbandonNotice =>
      'Sent messages remain. Unacknowledged messages may already be delivered; starting a new forward can duplicate them.';

  @override
  String get messageForwardSearch => 'Search conversations or contacts';

  @override
  String get messageForwardChooseTargets => 'Choose recipients';

  @override
  String get draftDeleteCloud => 'Delete cloud draft';

  @override
  String get draftDeleteLocalConfirm =>
      'Only this device copy will be deleted. The cloud draft and published content will stay unchanged. You can undo this deletion while this page stays open.';

  @override
  String get draftDeleteCloudConfirm =>
      'The cloud content will move to the recycle bin and may be restored there within 30 days if eligible. Device recovery copies will be kept.';

  @override
  String get draftDeleteCloudFailed =>
      'Could not delete this cloud draft. It is still in the list; try again.';

  @override
  String get draftDeleteCloudDone =>
      'Cloud draft moved to the recycle bin. Device copies were kept.';

  @override
  String get draftOpenRecycleBin => 'Open recycle bin';

  @override
  String get draftCloudLimit =>
      'This page loads the 100 most recently updated cloud drafts. Deleting a draft refreshes the list to show the next one.';

  @override
  String get topicShareImage => 'Generate share image';

  @override
  String get shareImageTitle => 'Share image';

  @override
  String get shareImageTheme => 'Theme';

  @override
  String get shareImageThemePaper => 'Paper';

  @override
  String get shareImageThemeSand => 'Sand';

  @override
  String get shareImageThemeBlue => 'Blue';

  @override
  String get shareImageThemeMint => 'Mint';

  @override
  String get shareImageThemeDark => 'Dark';

  @override
  String get shareImageGenerating => 'Preparing image…';

  @override
  String get reviewDislike => 'Not useful';

  @override
  String get courseReviewShare => 'Share';

  @override
  String get courseReviewShareImage => 'Generate share image';

  @override
  String get courseReviewReportReasonHint => 'Select a reason';

  @override
  String get courseReviewReportNoteLabel => 'Additional details';

  @override
  String get courseReviewTemplates => 'Review templates';

  @override
  String get courseReviewTemplateApply => 'Apply';

  @override
  String get courseReviewTemplateReplaceTitle => 'Replace existing content?';

  @override
  String get courseReviewTemplateReplaceBody =>
      'The current review content will be replaced by the template.';

  @override
  String get courseReviewTemplateKeepEditing => 'Keep editing';

  @override
  String get courseReviewTemplateComprehensiveName => 'Comprehensive';

  @override
  String get courseReviewTemplateComprehensiveDescription =>
      'Cover the course, instructor, workload, assessment and advice.';

  @override
  String get courseReviewTemplateQuickName => 'Quick review';

  @override
  String get courseReviewTemplateQuickDescription =>
      'A short summary of your overall experience.';

  @override
  String get courseReviewTemplateTeacherFocusedName => 'Instructor focused';

  @override
  String get courseReviewTemplateTeacherFocusedDescription =>
      'Focus on teaching style, pace and communication.';

  @override
  String get courseReviewTemplateExamFocusedName => 'Assessment focused';

  @override
  String get courseReviewTemplateExamFocusedDescription =>
      'Describe exams, assignments and grading.';

  @override
  String get courseReviewTemplateWorkloadName => 'Workload focused';

  @override
  String get courseReviewTemplateWorkloadDescription =>
      'Describe weekly workload and time commitment.';

  @override
  String get courseReviewTemplateBlankName => 'Blank';

  @override
  String get courseReviewTemplateBlankDescription =>
      'Start with an empty review.';

  @override
  String get courseReviewContentLimitError =>
      'Reviews can contain up to 2,000 characters.';

  @override
  String courseReviewCharacterCount(Object count) {
    return '$count/2000';
  }

  @override
  String get shareImageTooLong =>
      'This post is too long to turn into one image.';

  @override
  String get shareImageFailed => 'Couldn’t share the image. Try again later.';

  @override
  String get moderationBlockedTitle => 'Not published';

  @override
  String get moderationBlockedPolicyHint =>
      'Check that your images and text follow the community guidelines. Remove or replace anything that may be inappropriate, then publish again. If you think this is a mistake, contact an administrator.';

  @override
  String get moderationBlockedExternalHint =>
      'This site doesn’t show external images. Save the image, upload it through the editor, then publish again.';

  @override
  String get moderationBlockedDraftKept =>
      'Your text and images are still in the editor.';

  @override
  String get moderationBlockedBack => 'Edit post';

  @override
  String get notificationReviewApproved =>
      'Your post was approved and is now visible to everyone';

  @override
  String get notificationReviewRejected =>
      'Your post wasn’t approved and won’t be shown publicly';

  @override
  String get topicPendingReviewBanner =>
      'This post is under review. Only you and reviewers can see it until it’s approved.';

  @override
  String get topicPendingReviewBannerModerator =>
      'This post is awaiting review. Other readers can’t see it yet.';

  @override
  String get topicPendingReviewReply =>
      'Under review · Only you and reviewers can see this reply until it’s approved.';

  @override
  String get contentReviewBlocked => 'Not approved';

  @override
  String get contentReviewRetry => 'Edit and resubmit';

  @override
  String get contentReviewLive =>
      'Your previously published version is still public; this edit isn’t.';

  @override
  String get contentReviewView => 'View content';

  @override
  String get contentReviewPending => 'Under review';

  @override
  String get notificationReviewPending => 'Your post is awaiting manual review';

  @override
  String get notificationReviewPendingDetail =>
      'We’ll review it soon and notify you of the result. You can view or edit it while you wait.';

  @override
  String get notificationReviewRejectedDetail =>
      'This submission won’t be shown publicly. Edit and resubmit it from content management. If you think the decision was wrong, eligible items show an “Appeal” button there; Wiki first posts and frozen accounts can’t be appealed.';

  @override
  String get contentReviewReasonLabel => 'Reviewer’s reason';

  @override
  String get contentReviewSheetTitle => 'Review result';

  @override
  String get appealAction => 'Appeal';

  @override
  String get appealFormTitle => 'Appeal this decision';

  @override
  String get appealFormIntro =>
      'Think the decision was wrong? A moderator will re-check the original post. An appeal doesn’t change your post — to change it, use “Edit and resubmit”.';

  @override
  String get appealReasonLabel => 'Reason for appeal';

  @override
  String get appealReasonPlaceholder =>
      'For example: this quotes the course handout and isn’t aimed at anyone.';

  @override
  String get appealOncePerVersion => 'Each version can be appealed once.';

  @override
  String get appealSubmit => 'Submit appeal';

  @override
  String get appealSubmitted =>
      'Appeal submitted. We’ll notify you of the decision.';

  @override
  String get appealSubmitFailed =>
      'Couldn’t submit the appeal. Check your connection and try again — your reason is still here.';

  @override
  String get appealYourReason => 'Your reason';

  @override
  String get appealReviewerNote => 'Moderator’s note';

  @override
  String get appealNoReviewerNote => 'The moderator didn’t leave a note.';

  @override
  String appealSubmittedAt(String time) {
    return 'Submitted $time';
  }

  @override
  String appealDecidedAt(String time) {
    return 'Decided $time';
  }

  @override
  String get appealStatePendingTitle => 'Appeal under review';

  @override
  String get appealStatePendingBody =>
      'A moderator will re-check the original post and notify you. If you edit and resubmit before then, this appeal closes.';

  @override
  String get appealStateApprovedTitle => 'Appeal approved';

  @override
  String get appealStateApprovedBody =>
      'Your post is public and everyone can see it.';

  @override
  String get appealStateRejectedTitle => 'Appeal not approved';

  @override
  String get appealStateRejectedBody =>
      'This version can’t be appealed again. Edit and resubmit to start a new review.';

  @override
  String get appealStateStaleTitle => 'Appeal closed';

  @override
  String get appealStateStaleBody =>
      'The post changed or became unavailable before review, so this appeal won’t be decided.';

  @override
  String get appealEditWarning =>
      'Editing and resubmitting will close the appeal under review.';

  @override
  String get appealEditAnyway => 'Edit anyway';

  @override
  String get notificationAppealSubmitted =>
      'Appeal submitted — awaiting a moderator';

  @override
  String get notificationAppealApproved =>
      'Appeal approved — your post is public';

  @override
  String get notificationAppealRejected => 'Appeal not approved';

  @override
  String get notificationAppealStale => 'Appeal closed';

  @override
  String get notificationAppealSubmittedDetail =>
      'We’ll notify you of the decision. Editing and resubmitting before then closes the appeal.';

  @override
  String get notificationAppealApprovedDetail => 'Everyone can see it now.';

  @override
  String get notificationAppealRejectedDetail =>
      'See the moderator’s note in content management. You can edit and resubmit.';

  @override
  String get notificationAppealStaleDetail =>
      'The post changed or became unavailable before review, so this appeal won’t be decided.';

  @override
  String get anonymousIdentity => 'Anonymous identity';

  @override
  String get anonymousBoundary =>
      'Each account has one anonymous identity, and a confirmed name can\'t change for a year. It can\'t sign in, send messages or follow people. Likes and votes still count once per account, whichever identity you use.';

  @override
  String get anonymousRetry => 'Try again';

  @override
  String get anonymousUnavailable =>
      'Anonymous identity is unavailable right now';

  @override
  String get anonymousPublishAs => 'Post as';

  @override
  String get anonymousMember => 'Main account';

  @override
  String get anonymousSetup => 'Set up anonymous identity';

  @override
  String get anonymousNext => 'Next page';

  @override
  String get anonymousPersonaLabel => 'Anonymous identity';

  @override
  String get anonymousManage => 'Manage anonymous identity';

  @override
  String get sortForYou => 'For you';

  @override
  String get feedReasonFollowing => 'From someone you follow';

  @override
  String get feedReasonCategory => 'A category you\'ve posted in';

  @override
  String get feedReasonNewReply => 'New replies';

  @override
  String get feedReasonRecent => 'Recently posted';

  @override
  String get sortDaily => 'Today\'s top';

  @override
  String get anonymousPurpose =>
      'Post and reply under a fixed name. Others can\'t see your main account.';

  @override
  String get anonymousSettingsHint =>
      'Post under a fixed name without showing your main account';

  @override
  String get anonymousIntroTitle => 'Pick a name first';

  @override
  String get anonymousConfirmHint =>
      'Each account has one anonymous identity. Once confirmed, the name can\'t be changed for a year.';

  @override
  String get anonymousPrivacySummary =>
      'Other members and regular moderators can\'t see your main account. A few authorized admins can look it up when handling violations; each lookup needs a reason and is logged. The link is kept even after you close your account.';

  @override
  String get anonymousRules => 'Read the full rules';

  @override
  String get anonymousChooseName => 'Pick a name';

  @override
  String get anonymousRefreshNames => 'New batch';

  @override
  String anonymousDrawsRemaining(int remaining) {
    return '$remaining batches left today';
  }

  @override
  String anonymousBatchNumber(int number) {
    return 'Batch $number';
  }

  @override
  String get anonymousPreviousBatches => 'Generated batches';

  @override
  String get anonymousNamePreview => 'Your chosen name';

  @override
  String get anonymousConfirmName => 'Use this name';

  @override
  String get anonymousInactive => 'Turned off';

  @override
  String get anonymousReady => 'Available';

  @override
  String anonymousLockedUntil(String date) {
    return 'You can change the name after $date';
  }

  @override
  String get anonymousNameLockHint =>
      'You can\'t change the name for a year after confirming.';

  @override
  String get anonymousShowContent => 'Show my posts on this profile';

  @override
  String get anonymousShowContentDescription =>
      'When off, the profile shows only the name and avatar. Topics and replies still appear where you posted them.';

  @override
  String get anonymousProfileContentHidden =>
      'This member\'s posts aren\'t shown on this page';

  @override
  String get agentRepliesAllow => 'Allow bot replies';

  @override
  String get agentRepliesOff => 'Bot replies off';

  @override
  String get anonymousTag => 'Anonymous';

  @override
  String get anonymousTagOwn => 'Your anonymous identity';

  @override
  String get anonymousIntroBody =>
      'The name and avatar appear on your posts and replies instead of your main account.';

  @override
  String get anonymousGenerateNames => 'Generate names';

  @override
  String anonymousBatchOf(int number, int total) {
    return 'Batch $number of $total';
  }

  @override
  String get anonymousPreviewCaption => 'How others will see you';

  @override
  String get anonymousPreviewPlaceholder => 'Pick a name below';

  @override
  String get anonymousRestricted => 'Restricted';

  @override
  String anonymousQuota(String date) {
    return 'No batches left today. More on $date; you can still pick from earlier batches.';
  }

  @override
  String get anonymousProfileContentHiddenOwn =>
      'Posts are hidden on this profile';

  @override
  String get anonymousProfileContentHiddenOwnDescription =>
      'Nobody, including you, sees the post list here. Your topics and replies still appear where you posted them.';

  @override
  String get anonymousProfileOwnerHint =>
      'This is your anonymous identity. Others see only its name, avatar and public posts — never your main account.';

  @override
  String get anonymousProfileMemberHint =>
      'This member posts anonymously. Their main account isn\'t shown.';

  @override
  String get anonymousProfileGuestHint =>
      'An anonymous identity of a forum member. The main account is kept private.';

  @override
  String get anonymousActiveLabel => 'Use anonymous identity';

  @override
  String get anonymousDisabledHint =>
      'While it\'s off you can\'t post with it. Existing posts stay as they are.';

  @override
  String get anonymousStatusRestricted =>
      'Restricted by an admin — you can\'t post with it right now';

  @override
  String get anonymousStatusDisabled =>
      'Turned off — you can\'t post with it right now';

  @override
  String get anonymousLinkabilityHint =>
      'Everything you post with it is gathered on one profile, so people may connect it. The content itself can still reveal who you are.';

  @override
  String get anonymousViewProfile => 'View anonymous profile';

  @override
  String get profilePrivacyTitle => 'Profile visibility';

  @override
  String get profilePrivacyDescription =>
      'Choose who can see each part of your profile.';

  @override
  String get profilePrivacyScope =>
      'This only changes what your profile shows. Your topics and replies still appear in categories, search and their original discussions, and counts such as followers stay visible.';

  @override
  String get profilePrivacyViewProfile => 'View my profile';

  @override
  String get profilePrivacyTopics => 'Posts';

  @override
  String get profilePrivacyTopicsDescription => 'Posts you published';

  @override
  String get profilePrivacyActivity => 'Activity';

  @override
  String get profilePrivacyActivityDescription =>
      'Replies and other activity. Posts, likes and follows in it also follow their own settings';

  @override
  String get profilePrivacyLikes => 'Liked posts';

  @override
  String get profilePrivacyLikesDescription => 'Posts you liked';

  @override
  String get profilePrivacyFollowing => 'Following list';

  @override
  String get profilePrivacyFollowingDescription => 'People you follow';

  @override
  String get profilePrivacyFollowers => 'Followers list';

  @override
  String get profilePrivacyFollowersDescription => 'People who follow you';

  @override
  String get profilePrivacyBookmarksDescription =>
      'Posts you bookmarked. Always visible only to you';

  @override
  String get profilePrivacyEveryone => 'Everyone';

  @override
  String get profilePrivacyMembers => 'Signed-in members';

  @override
  String get profilePrivacyFollowersOnly => 'Your followers';

  @override
  String get profilePrivacyMutual => 'Mutual follows';

  @override
  String get profilePrivacySelf => 'Only you';

  @override
  String profilePrivacyAudienceTitle(String section) {
    return 'Who can see $section';
  }

  @override
  String get profilePrivacyLoadFailed => 'Unable to load profile visibility.';

  @override
  String get profilePrivacySaved => 'Visibility saved to your account';

  @override
  String get profilePrivacySaveFailed =>
      'Unable to save. Your setting hasn’t changed. Check your connection and try again.';

  @override
  String get profilePrivacyWidenTitle => 'Show to more people?';

  @override
  String profilePrivacyWidenDescription(String section, String audience) {
    return '“$section” will be visible to “$audience”, including anything recorded while it was hidden.';
  }

  @override
  String get profilePrivacyWidenConfirm => 'Show to more people';

  @override
  String get profileHiddenTitle => 'This section isn’t public';

  @override
  String profileHiddenPrivate(String name) {
    return '$name chose not to show this on their profile.';
  }

  @override
  String profileHiddenSignin(String name) {
    return '$name shows this only to signed-in members.';
  }

  @override
  String profileHiddenFollowers(String name) {
    return '$name shows this only to followers. Follow to see it.';
  }

  @override
  String profileHiddenFollowersGuest(String name) {
    return '$name shows this only to followers. Sign in and follow to see it.';
  }

  @override
  String profileHiddenMutual(String name) {
    return '$name shows this only to mutual follows.';
  }

  @override
  String get profileHiddenSignIn => 'Sign in';

  @override
  String get profileOwnerMembers => 'Only signed-in members can see this.';

  @override
  String get profileOwnerFollowers => 'Only your followers can see this.';

  @override
  String get profileOwnerMutual => 'Only mutual follows can see this.';

  @override
  String get profileOwnerSelf => 'Only you can see this.';

  @override
  String get notificationsMentions => 'Mentions';

  @override
  String get notificationsReplies => 'Replies';

  @override
  String get notificationsLikes => 'Likes';

  @override
  String get notificationsFollowing => 'Following';

  @override
  String get notificationsSystem => 'System';

  @override
  String get pushChat => 'Direct messages';

  @override
  String get pushMentionsAndReplies => 'Mentions and replies';

  @override
  String get pushActivity => 'Likes';

  @override
  String get pushFollowing => 'Following activity';

  @override
  String get pushSystem => 'System and moderation';

  @override
  String notificationMentionTopic(String actor, String topic) {
    return '$actor mentioned you in “$topic”';
  }

  @override
  String notificationCommentTopic(String actor, String topic) {
    return '$actor commented on “$topic”';
  }

  @override
  String notificationTopicPostTopic(String actor, String topic) {
    return '$actor posted a reply in “$topic”, which you follow';
  }

  @override
  String notificationWikiTopic(String topic) {
    return '“$topic” was updated';
  }

  @override
  String get authPasskey => 'Sign in with a passkey';

  @override
  String get authPasskeyUnavailable =>
      'Passkeys are not available on this device.';

  @override
  String get authPasskeyAvailabilityFailed =>
      'Could not check passkey availability. Retry or use your password.';

  @override
  String get authPasskeyFailed =>
      'Passkey sign-in failed. Try again or use your password.';

  @override
  String get authPasskeyCancelled =>
      'No passkey was selected or available. Try again or use your password.';

  @override
  String get settingsPasskeyTitle => 'Passkeys';

  @override
  String get settingsPasskeyManage => 'Manage passkeys';

  @override
  String get settingsPasskeyDescription =>
      'Use a device passkey to sign in without your password. Passkey sign-in still works when two-factor authentication is enabled.';

  @override
  String get settingsPasskeyReauthHint =>
      'Adding, renaming, or removing a passkey requires your password and, when enabled, a current authenticator code.';

  @override
  String get settingsPasskeyName => 'Passkey name';

  @override
  String get settingsPasskeyPassword => 'Login password';

  @override
  String get settingsPasskeyAdd => 'Add a passkey';

  @override
  String get settingsPasskeyAddedAt => 'Added';

  @override
  String get settingsPasskeyLastUsed => 'Last used';

  @override
  String get settingsPasskeyNeverUsed => 'Not used yet';

  @override
  String get settingsPasskeySyncCapable => 'Sync-capable';

  @override
  String get settingsPasskeyDeviceBound => 'Device-bound';

  @override
  String get settingsPasskeyBackedUp => 'Synced';

  @override
  String get settingsPasskeyRevokedHint =>
      'Removing a passkey from YourTJ does not delete it from your password manager.';

  @override
  String get settingsPasskeyRename => 'Rename';

  @override
  String get settingsPasskeyRevoke => 'Remove';

  @override
  String get settingsPasskeyAdded => 'Passkey added';

  @override
  String get settingsPasskeyRevoked => 'Passkey removed';

  @override
  String get settingsPasskeyEmpty => 'No passkeys are registered.';

  @override
  String get settingsPasskeyUnavailable =>
      'Passkeys are not enabled on this server.';

  @override
  String get previewUpdateInstructions =>
      'Development builds follow dev automatically. Get the latest build from dev distribution or internal testing.';

  @override
  String get previewStale =>
      'A newer development build is available. Check dev distribution for the latest version.';

  @override
  String get previewStatusUnknown =>
      'Cannot read dev distribution status. You can keep using this development build.';

  @override
  String get previewCurrentLabel => 'Up to date';

  @override
  String get previewBuildingLabel => 'Building';

  @override
  String get previewStaleLabel => 'Update ready';

  @override
  String get previewUnknownLabel => 'Status unknown';

  @override
  String get previewStatusLink => 'Dev builds';

  @override
  String get timetableOptions => 'Timetable options';

  @override
  String get timetableWeekPicker => 'Choose a week';

  @override
  String timetableDateRange(String start, String end) {
    return '$start – $end';
  }

  @override
  String timetableUpdatedAt(String time) {
    return 'Updated $time';
  }

  @override
  String get timetableShowingSnapshot => 'Showing saved copy';

  @override
  String get timetablePartlyUpdated => 'Partly updated';

  @override
  String get timetableMayBeOutdated => 'May be outdated';

  @override
  String get timetableFocusDay => 'Focus this day';

  @override
  String get timetableUnfocusDay => 'Show the whole week';

  @override
  String get timetableAddBlockHere => 'Add a block here';

  @override
  String get timetableOtherWeek => 'Other week';

  @override
  String get timetableBlock => 'Your block';

  @override
  String get timetableInProgress => 'In progress';

  @override
  String get timetableEmptyWeek =>
      'No classes this week. Tap an empty cell to add a block.';

  @override
  String get timetableDayFree =>
      'Nothing scheduled. Tap an empty cell to add a block.';

  @override
  String get timetableGestureTip =>
      'Tap a weekday to focus it. Tap an empty cell to add a block, or long-press and drag to cover several sections.';

  @override
  String get timetableDisplay => 'Display';

  @override
  String get settingsDisplay => 'Display';

  @override
  String get timetableAlwaysShowWeekend => 'Always show weekends';

  @override
  String get timetableAlwaysShowWeekendHint =>
      'When off, weekends without classes fold away.';

  @override
  String get timetableShowOtherWeeks => 'Show classes from other weeks';

  @override
  String get timetableShowOtherWeeksHint => 'They appear faded in free cells.';

  @override
  String get timetableShowSectionTimes => 'Show class times';

  @override
  String get timetableFocusToday => 'Focus today when opened';

  @override
  String get timetableMemos => 'Blocks and notes';

  @override
  String get timetableNoMemos =>
      'No blocks or notes yet. Add blocks for club meetings, study time or reminders.';

  @override
  String get timetableAddBlock => 'Add block';

  @override
  String get timetableEditBlock => 'Edit block';

  @override
  String get timetableBlockTitle => 'Title';

  @override
  String get timetableBlockTitleHint => 'Club meeting';

  @override
  String get timetableBlockPlace => 'Place';

  @override
  String get timetableBlockPlaceHint => 'Library, 3rd floor';

  @override
  String get timetableBlockNote => 'Note';

  @override
  String get timetableBlockDays => 'Days';

  @override
  String get timetableBlockStart => 'First section';

  @override
  String get timetableBlockEnd => 'Last section';

  @override
  String timetableWeeksOnly(int week) {
    return 'Week $week only';
  }

  @override
  String get timetableWeeksEvery => 'Every week';

  @override
  String get timetableWeeksOdd => 'Odd weeks';

  @override
  String get timetableWeeksEven => 'Even weeks';

  @override
  String get timetableBlockColor => 'Color';

  @override
  String timetableColorN(int number) {
    return 'Color $number';
  }

  @override
  String get timetableSaveBlock => 'Save';

  @override
  String get timetableDeleteBlock => 'Delete block';

  @override
  String get timetableDeleteNote => 'Delete note';

  @override
  String timetableCredits(String credits) {
    return '$credits credits';
  }

  @override
  String get timetableCourseNote => 'Note for every week';

  @override
  String get timetableCourseNoteHint => 'Bring a calculator';

  @override
  String timetableWeekNote(int week) {
    return 'Note for week $week';
  }

  @override
  String get timetableWeekNoteHint => 'Quiz, homework due';

  @override
  String get timetableNotesLocal => 'Notes stay on this device.';

  @override
  String get timetableNotesSaved => 'Saved on this device.';

  @override
  String get timetableNotesUnsaved =>
      'Unable to save on this device. Edit the note to try again.';

  @override
  String get timetableWidgets => 'Home screen widgets';

  @override
  String get timetableWidgetNext => 'Next class';

  @override
  String get timetableWidgetNextHint =>
      'The upcoming class with its time and room';

  @override
  String get timetableWidgetToday => 'Today’s classes';

  @override
  String get timetableWidgetTodayHint => 'Every class today in one list';

  @override
  String get timetableWidgetTimeline => 'Class timeline';

  @override
  String get timetableWidgetTimelineHint => 'Today’s classes along a timeline';

  @override
  String get timetableWidgetAdd => 'Add';

  @override
  String timetableWidgetAddNamed(String name) {
    return 'Add $name widget';
  }

  @override
  String get timetableWidgetRequested =>
      'Confirm in the system dialog to place the widget.';

  @override
  String get timetableWidgetManual =>
      'To add a widget, long-press an empty area of your home screen, open Widgets and choose YourTJ.';

  @override
  String get timetableWidgetIosSteps =>
      'To add a widget, long-press an empty area of the Home Screen, tap +, then search for YourTJ and choose a size.';

  @override
  String get timetableCalendarSection => 'Course calendar';

  @override
  String get timetableMore => 'More';

  @override
  String get timetableMemosNone => 'No blocks or notes yet';

  @override
  String timetableMemoSummary(int blocks, int notes) {
    String _temp0 = intl.Intl.pluralLogic(
      blocks,
      locale: localeName,
      other: '$blocks blocks',
      one: '1 block',
    );
    String _temp1 = intl.Intl.pluralLogic(
      notes,
      locale: localeName,
      other: '$notes notes',
      one: '1 note',
    );
    return '$_temp0 · $_temp1';
  }

  @override
  String get timetableMemosIntro =>
      'Blocks and notes stay on this device. Tap a class to add a note.';

  @override
  String get timetableBlocksHeading => 'Blocks';

  @override
  String get timetableNotesHeading => 'Class notes';

  @override
  String get timetableWidgetsHint =>
      'Put your next class or today’s classes on the home screen.';

  @override
  String get timetableExportHint =>
      'Save as an .ics file for your calendar app.';

  @override
  String get timetableBlockWhen => 'When';

  @override
  String get timetableAddNote => 'Add note';

  @override
  String timetableWeeksRange(String range) {
    return 'Weeks $range';
  }

  @override
  String get timetableListSeparator => ', ';

  @override
  String get timetableConfirmDelete => 'Tap again to delete';

  @override
  String get profileMutualFollowing => 'Mutual';

  @override
  String get homeFeedSwitchToList => 'Switch to list';

  @override
  String get homeFeedSwitchToCard => 'Switch to cards';

  @override
  String get profileStreamManage => 'Manage';

  @override
  String get searchFilterInCatalog => 'Filter in the course catalog';

  @override
  String get profileEditAddCover => 'Add a cover';

  @override
  String get profileEditAddSocialLinks => 'Add social links';

  @override
  String get profileEditAddWebsite => 'Add a website';

  @override
  String get profileEditBasics => 'Basic information';

  @override
  String get profileEditBioHint => 'Tell people a little about yourself';

  @override
  String get profileEditChangeAvatar => 'Change avatar';

  @override
  String get profileEditChangeCover => 'Change cover';

  @override
  String get profileEditDisplay => 'Display';

  @override
  String get profileEditDone => 'Done';

  @override
  String get profileEditFromPhotos => 'Choose from photos';

  @override
  String get profileEditLinks => 'Links';

  @override
  String get profileEditNicknameHint => 'Your display name';

  @override
  String get profileEditSignatureHint => 'Add a short signature';

  @override
  String get profileEditSocialHint => 'Username or HTTPS link';

  @override
  String get profileEditTakePhoto => 'Take a photo';

  @override
  String get profileEditWebsiteUrl => 'Website URL';

  @override
  String get profileLanguageHint =>
      'Language of your public profile, separate from the app language.';

  @override
  String profileEditBadgeSummary(String name, int count) {
    return 'Wearing: $name · $count displayed';
  }

  @override
  String get contentMineTitle => 'My content';

  @override
  String get settingsManageBadges => 'Manage badges';

  @override
  String get campusSettings => 'Campus settings';

  @override
  String get scheduleStatusHelp => 'Plan status and help';

  @override
  String get courseAddToPlanner => 'Add to course planner';

  @override
  String get coursePlannerSelectTerm =>
      'Select the same term and your major before confirming the class. Existing plans stay unchanged.';

  @override
  String get coursePlannerUnavailable =>
      'This class is unavailable for the term. Choose another offering from course details.';

  @override
  String get coursePlannerCalendarsFailed =>
      'Failed to load the term list. Check your network and try again.';

  @override
  String get authCheckEmailVerification => 'Check email verification';

  @override
  String get authWriteRecoveryHint =>
      'Your input stays here. Return after verification and continue manually.';

  @override
  String get activationStatusRefresh => 'Refresh status';

  @override
  String scheduleSearchNoMatch(String query) {
    return 'No course names match “$query”';
  }

  @override
  String get scheduleNoOptional => 'No optional courses returned for this term';

  @override
  String get scheduleMajorSearchHint => 'Search major name or code';

  @override
  String get chatMessagePolicyLabel => 'Who can start a conversation';

  @override
  String get activationStatusMailUnavailable =>
      'Mail is unavailable. Refresh later.';

  @override
  String get activationStatusMissingEmail =>
      'Add an email address in account settings first';

  @override
  String get chatMessagePolicyTitle => 'Private messages';

  @override
  String get campusTimetableNotConnected => 'Tongji identity not connected';

  @override
  String scheduleSearchScope(String term) {
    return 'Search course names in $term';
  }

  @override
  String get scheduleConfigureScope => 'Configure course scope';

  @override
  String get chatMessagePolicySaved =>
      'Message permissions saved to your account';

  @override
  String scheduleChangeMajorBody(
    int planCount,
    int courseCount,
    int eventCount,
  ) {
    return 'Changing the major clears $planCount plans containing $courseCount courses and $eventCount custom events. Cancel to keep your current configuration and plans.';
  }

  @override
  String get activationStatusDailyLimit =>
      'Daily limit reached. Try again tomorrow.';

  @override
  String get activationStatusDisabled =>
      'Email verification is currently disabled';

  @override
  String get authVerificationPendingHint =>
      'Use the link in your inbox, then refresh this page. If no email arrives, resend it or change the address. Some actions remain unavailable until verification.';

  @override
  String get scheduleChangeMajorUpdated =>
      'Plan content changed. Please select the major again.';

  @override
  String activationStatusCooldown(int seconds) {
    return 'Resend in $seconds seconds';
  }

  @override
  String get authVerificationPending => 'Email verification pending';

  @override
  String get activationStatusFrozen => 'This account cannot resend email';

  @override
  String get authRegistrationUnavailable =>
      'Registration is unavailable. Please try again later.';

  @override
  String get imageViewerThumbnails => 'Image thumbnails';

  @override
  String activationStatusTarget(String email) {
    return 'Send to: $email';
  }

  @override
  String activationStatusRemaining(int count, int limit) {
    return 'Resends left today: $count / $limit';
  }

  @override
  String get chatMessagePolicyNobody => 'No new conversations';

  @override
  String scheduleCourseScope(String scope) {
    return 'Current scope: $scope';
  }

  @override
  String get activationStatusVerified => 'Email verified. No resend needed.';

  @override
  String get authCheckSignupAvailability => 'Check registration again';

  @override
  String scheduleSetupMissing(String fields) {
    return 'Select $fields before finding courses or classes.';
  }

  @override
  String get imageViewerOriginalSize => 'Original size';

  @override
  String get imageViewerFitPreview => 'Fit preview';

  @override
  String get scheduleChangeMajorConfirm => 'Change and clear';

  @override
  String get campusTimetableConnectBody =>
      'Connect your Tongji identity to see your personal school timetable here. You can use the course catalog and schedule planner without connecting.';

  @override
  String get chatMessagePolicyHint =>
      'Conversations with actual messages can continue; empty conversations do not count. Blocks take precedence, including for bots.';

  @override
  String get scheduleSearchReady => 'Enter a course name to start';

  @override
  String get scheduleNoCompulsory =>
      'No compulsory courses returned for this scope';

  @override
  String get scheduleMajorNoMatch => 'No matching majors';

  @override
  String get scheduleChangeMajorTitle => 'Change major and clear plans?';

  @override
  String get scheduleEmptyCourseHint =>
      'Adjust the course scope or search by course name.';

  @override
  String get scheduleSetupTitle => 'Set your course scope first';

  @override
  String get scheduleConfigChangeTitle => 'Change setup?';

  @override
  String scheduleConfigChangeBody(
    int planCount,
    int courseCount,
    int eventCount,
  ) {
    return 'This clears courses and custom blocks from every plan. $planCount plans contain $courseCount courses and $eventCount blocks. Plan names are kept.';
  }

  @override
  String scheduleConfigChangePlan(
    String name,
    int courseCount,
    int eventCount,
  ) {
    return '$name: $courseCount courses, $eventCount blocks';
  }

  @override
  String get scheduleConfigChangeSync =>
      'If these plans are already synced, the cleared contents also sync to other devices.';

  @override
  String get scheduleConfigChangeConfirm => 'Clear plans and switch';

  @override
  String get scheduleConfigChangeUpdated =>
      'Plans changed. Choose again and review the current impact.';

  @override
  String get unreadStyleTitle => 'Unread indicators';

  @override
  String get unreadStyleNumbers => 'Show unread counts';

  @override
  String get unreadStyleHint =>
      'Turn off to show dots. This setting syncs between Web and App for this account without marking anything read or changing push delivery.';

  @override
  String get unreadStyleSaving => 'Saving indicator style…';

  @override
  String get previewBuildPending =>
      'A newer dev build is in progress. This is still the latest available build for this platform.';

  @override
  String get unreadBadgeCategoriesTitle => 'Categories included in badges';

  @override
  String get unreadBadgeCategoriesHint =>
      'Only selected categories count toward notification badges. Replies containing a direct @ mention count as Mentions. This does not mark notifications read or change push or private message badges.';

  @override
  String get settingsCommentView => 'Comment view';

  @override
  String get settingsCommentViewTreeDesc => 'Group replies under each comment';

  @override
  String get settingsCommentViewFlatDesc =>
      'List replies chronologically with quoted parents';

  @override
  String get commentViewTree => 'Tree';

  @override
  String get commentViewFlat => 'Flat';

  @override
  String get commentAuthorOp => 'OP';

  @override
  String commentTreeReplyTo(String name) {
    return 'Reply $name';
  }

  @override
  String commentTreeExpandReplies(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: 'Expand $count replies',
      one: 'Expand 1 reply',
    );
    return '$_temp0';
  }

  @override
  String get commentTreeCollapseReplies => 'Collapse';

  @override
  String get settingsLiquidGlassLayoutTitle =>
      'Liquid Glass & large-screen layout';

  @override
  String get settingsGlassClarityTitle => 'Glass clarity';

  @override
  String get settingsGlassClarityClear => 'Clear';

  @override
  String get settingsGlassClarityBalanced => 'Balanced';

  @override
  String get settingsGlassClarityFrosted => 'Frosted';

  @override
  String get settingsGlassClarityOff => 'Off';

  @override
  String get settingsGlassClarityClearDesc =>
      'High translucency with full bevel refraction for crisp depth.';

  @override
  String get settingsGlassClarityBalancedDesc =>
      'Recommended default balancing glass depth and dense-text legibility.';

  @override
  String get settingsGlassClarityFrostedDesc =>
      'Higher diffusion with refraction off for focused reading and lower power.';

  @override
  String get settingsGlassClarityOffDesc =>
      'Disables live blur and refraction in favor of high-contrast solid surfaces.';

  @override
  String settingsGlassTierLabel(String tier) {
    return 'Active optical tier: $tier';
  }

  @override
  String get settingsGlassTierADesc => 'Tier A · Full optical refraction';

  @override
  String get settingsGlassTierBDesc => 'Tier B · Refined optical frost';

  @override
  String get settingsGlassTierCDesc => 'Tier C · High-contrast solid surface';

  @override
  String settingsGlassSystemOverrideNotice(String reasons) {
    return 'System override active ($reasons). Glass intensity is adjusted automatically.';
  }

  @override
  String get settingsGlassOverrideTransparency => 'Reduce Transparency';

  @override
  String get settingsGlassOverrideHighContrast => 'Increase Contrast';

  @override
  String get settingsGlassOverrideLowPower => 'Low Power Mode';

  @override
  String get settingsGlassOverrideThermal => 'Thermal throttling';

  @override
  String get settingsGlassOverrideAssistive => 'Assistive navigation';

  @override
  String get settingsRailEdgeTitle => 'Foldable side rail edge';

  @override
  String get settingsRailEdgeAuto => 'Auto';

  @override
  String get settingsRailEdgeTrailing => 'Right';

  @override
  String get settingsRailEdgeLeading => 'Left';

  @override
  String get settingsRailEdgeDesc =>
      'Choose which edge holds the vertical thumb rail on unfolded displays. Pick Left for left-hand thumb reach, or Auto to mirror automatically in Split View.';

  @override
  String get settingsGlassPreviewBadge => 'Live preview';

  @override
  String get settingsPasskeyBiometricHint =>
      'When prompted by the system, confirm with Touch ID (including the side button), Face ID, or your device passcode.';

  @override
  String get topicRepost => 'Repost';

  @override
  String get topicUndoRepost => 'Undo repost';

  @override
  String get topicQuote => 'Quote';

  @override
  String get topicReposted => 'Reposted';

  @override
  String get topicRepostedByYou => 'You reposted';

  @override
  String topicRepostedBy(String name) {
    return '$name reposted';
  }

  @override
  String get topicQuoteUnavailable => 'This post is unavailable';

  @override
  String get topicQuoteRemove => 'Remove quote';

  @override
  String get profileReposts => 'Reposts';

  @override
  String get profileEmptyReposts => 'No reposts yet';

  @override
  String notificationRepost(String actor) {
    return '$actor reposted your post';
  }

  @override
  String notificationRepostTopic(String actor, String topic) {
    return '$actor reposted “$topic”';
  }

  @override
  String notificationQuote(String actor) {
    return '$actor quoted your post';
  }

  @override
  String notificationQuoteTopic(String actor, String topic) {
    return '$actor quoted “$topic”';
  }
}
