// ignore: unused_import
import 'package:intl/intl.dart' as intl;
import 'app_localizations.dart';

// ignore_for_file: type=lint

/// The translations for Japanese (`ja`).
class AppLocalizationsJa extends AppLocalizations {
  AppLocalizationsJa([String locale = 'ja']) : super(locale);

  @override
  String get inboxMailBadge => 'バッジ';

  @override
  String get inboxMailRewards => '添付された報酬';

  @override
  String get inboxMailUnsupported => 'このバージョンではこの部分を表示できません。';

  @override
  String get agentRepliesDisabled => '投稿者がボットの返信をオフにしています';

  @override
  String get agentRepliesHelp => 'オフにすると、このサイトのボットアカウントはここに返信できません。既存の返信は残ります。';

  @override
  String get campusCourseReviews => '授業評価';

  @override
  String get myCourseReviewsTitle => '自分の授業評価';

  @override
  String get myCourseReviewsEmpty => 'まだ評価がありません。科目一覧から探してみましょう。';

  @override
  String get myCourseReviewHidden => 'この評価は非表示です。ここで削除できます。';

  @override
  String get myCourseReviewUnavailable => 'この科目は現在表示できませんが、自分の評価は管理できます。';

  @override
  String get myCourseReviewOpen => '詳細を見る';

  @override
  String get courseReviewNetworkError =>
      '接続できませんでした。通信環境を確認して再試行してください。評価内容は保持されています。';

  @override
  String get courseReviewUnknownError =>
      '評価を保存できませんでした。サーバーから具体的な理由が返されませんでした。後でもう一度お試しください。';

  @override
  String get commonHideKeyboard => 'キーボードを閉じる';

  @override
  String get appTitle => 'YourTJ';

  @override
  String get navHome => 'ホームへ';

  @override
  String get navHomeCompact => 'ホーム';

  @override
  String get navNotificationsCompact => '通知';

  @override
  String get navMessagesCompact => 'DM';

  @override
  String get navSearch => '検索';

  @override
  String get navPublish => '投稿';

  @override
  String get navMessages => 'ダイレクトメッセージ';

  @override
  String get navProfile => 'マイページ';

  @override
  String get commonCancel => 'キャンセル';

  @override
  String get commonSave => '保存';

  @override
  String imageViewPosition(int index, int count) {
    return '画像 $index / $count を表示';
  }

  @override
  String get imageSave => '画像を保存';

  @override
  String get imageSaved => '画像を保存しました';

  @override
  String get imageSaveFailed => '画像を保存できませんでした。後でもう一度お試しください。';

  @override
  String get imageUnavailable => 'この画像を表示できません';

  @override
  String get imageUnavailableNetwork => 'ネットワークの制限で画像を読み込めませんでした。';

  @override
  String get imageUnavailableFormat => '未対応の画像形式です';

  @override
  String get imageRetry => '再試行';

  @override
  String get imageOpenInBrowser => 'ブラウザで開く';

  @override
  String get imagePermissionDenied => '写真へのアクセスが拒否されました。システム設定で許可してください。';

  @override
  String get announcementLabel => 'お知らせ';

  @override
  String get announcementCollapse => 'お知らせを折りたたむ';

  @override
  String get announcementCollapseAction => '折りたたむ';

  @override
  String get announcementExpand => 'お知らせを展開';

  @override
  String announcementItem(int index) {
    return 'お知らせ $index';
  }

  @override
  String get commonLoading => '読み込み中…';

  @override
  String get tabPageLoading => '読み込み中です…';

  @override
  String get commonLoadMore => 'さらに読み込む';

  @override
  String get commonRetry => '再試行';

  @override
  String get commonClose => '閉じる';

  @override
  String get commonSend => '送信';

  @override
  String get commonSearch => '検索';

  @override
  String get commonEdit => '編集';

  @override
  String get commonCurrent => '現在';

  @override
  String get commonEmpty => 'トピックはありません';

  @override
  String get commonBack => '戻る';

  @override
  String get commonBackToTop => 'トップへ戻る';

  @override
  String get commonUseLightTheme => 'ライトモードにする';

  @override
  String get commonUseDarkTheme => 'ダークモードにする';

  @override
  String get timeAgoJustNow => 'たった今';

  @override
  String timeAgoMinutes(int count) {
    return '$count 分前';
  }

  @override
  String timeAgoHours(int count) {
    return '$count 時間前';
  }

  @override
  String timeAgoDays(int count) {
    return '$count 日前';
  }

  @override
  String timeAgoWeeks(int count) {
    return '$count週間前';
  }

  @override
  String timeAgoMonths(int count) {
    return '$countか月前';
  }

  @override
  String timeAgoYears(int count) {
    return '$count年前';
  }

  @override
  String get authLoginTitle => 'ログイン';

  @override
  String get authRegisterTitle => 'アカウント作成';

  @override
  String get authForgotTitle => 'パスワード再設定';

  @override
  String get authContinueAfterLogin => 'ログインして、先ほどのページに戻ります。';

  @override
  String get authSignInMethods => 'その他のログイン方法';

  @override
  String get authMoreSignInMethods => '別のログイン方法';

  @override
  String get authLoginSubtitle => 'おかえりなさい。議論と投稿を続けましょう。';

  @override
  String get authRegisterSubtitle => 'アカウントを作成して、キャンパスの会話に参加しましょう。';

  @override
  String get authForgotSubtitle => 'メールアドレスを入力すると、再設定メールを送信します。';

  @override
  String get authUsernameOrEmail => 'ユーザー名／メール';

  @override
  String get authRegistrationUsernameRules =>
      '6–32 文字。半角英字・数字・アンダースコア（_）・ハイフン（-）が使えます。';

  @override
  String get authRegistrationPasswordRules =>
      '6–64 文字。半角英字（A–Z／a–z）と数字（0–9）を含めてください。他の文字も使えます。';

  @override
  String get authUsername => 'ユーザー名';

  @override
  String get authEmail => 'メール';

  @override
  String get authPassword => 'パスワード';

  @override
  String get authNewPassword => '新しいパスワード';

  @override
  String get authConfirmPassword => 'パスワード確認';

  @override
  String get authShowPassword => 'パスワードを表示';

  @override
  String get authHidePassword => 'パスワードを隠す';

  @override
  String get authCaptcha => '認証コード';

  @override
  String get authForgotPassword => 'パスワードを忘れた方';

  @override
  String get authCreateAccount => 'アカウント作成';

  @override
  String get authSendResetEmail => '再設定メールを送信';

  @override
  String get authBackToLogin => 'ログインへ戻る';

  @override
  String get authTwoFactorTitle => '二段階認証';

  @override
  String get authTwoFactorCode => 'TOTPコード';

  @override
  String get authVerify => '確認';

  @override
  String get authGetCode => 'コードを取得';

  @override
  String get authRefreshCaptcha => '認証コードを更新';

  @override
  String get authCaptchaRequired => '認証コードを入力してください';

  @override
  String get publishCaptchaExplanation =>
      '新しいアカウントでは、投稿や返信が多い場合に認証コードが必要になることがあります。最近の利用が落ち着くか、アカウントがサイト所定の期間に達すると解除されます。';

  @override
  String get authOidcLogin => 'YourTJでログイン';

  @override
  String get authRegisterEmailVerify =>
      'アカウントを作成しました。受信メールから認証してください。届かない場合はアカウントのセキュリティで再送またはメールアドレスを変更できます。';

  @override
  String get authActivationRequired => '先に受信箱からアカウントを有効化してください。';

  @override
  String get authResendActivationEmail => '確認メールを再送信';

  @override
  String get authRegisterSuccess => 'アカウントを作成しました。';

  @override
  String get authResetEmailSent => '再設定メールを送信しました。受信箱をご確認ください';

  @override
  String get authLoading => '処理中…';

  @override
  String get authCacheClearFailed => '前のアカウントのオフラインデータを削除できませんでした。再試行してください。';

  @override
  String get authSessionSaveFailed => '新しいセッションを安全に保存できませんでした。再試行してください。';

  @override
  String get loginWelcome => 'YourTJへようこそ';

  @override
  String get loginModeLogin => 'ログイン';

  @override
  String get loginModeRegister => '登録';

  @override
  String get loginModeForgot => 'パスワードを忘れた場合';

  @override
  String get publishTitle => 'トピックを投稿';

  @override
  String get publishEditTitle => 'トピックを編集';

  @override
  String get publishPublish => '投稿';

  @override
  String get publishSaveDraft => '下書きを保存';

  @override
  String get publishTitleField => 'タイトル';

  @override
  String get publishAddTitle => 'タイトルを追加';

  @override
  String get publishTitleHint => 'タイトルを入力（5～100文字）';

  @override
  String get publishBodyPlaceholder => '本文…';

  @override
  String get publishTitleRequired => 'タイトルを入力してください';

  @override
  String get publishContentRequired => '本文を入力してください';

  @override
  String get publishSuccess => '投稿しました';

  @override
  String get publishSavedDraft => '下書きに保存しました';

  @override
  String publishFailed(String error) {
    return '投稿できませんでした：$error';
  }

  @override
  String publishImageFailed(String error) {
    return '画像をアップロードできませんでした：$error';
  }

  @override
  String get composePreview => 'プレビュー';

  @override
  String get composeEdit => '編集';

  @override
  String get publishBodyField => '本文';

  @override
  String get publishCategoryRequired => 'カテゴリーを少なくとも1つ選択してください';

  @override
  String get publishPreviewEmpty => '入力すると、書式付きのプレビューがここに表示されます';

  @override
  String publishLoadFailed(String error) {
    return '編集データを読み込めませんでした：$error';
  }

  @override
  String get publishToolBold => '太字';

  @override
  String get publishToolItalic => '斜体';

  @override
  String get publishToolStrike => '取り消し線';

  @override
  String get publishToolQuote => '引用';

  @override
  String get publishToolCode => 'インラインコード';

  @override
  String get publishToolBulletList => '箇条書き';

  @override
  String get publishToolOrderedList => '番号付きリスト';

  @override
  String get publishToolImage => '画像を追加';

  @override
  String get publishRemoveImage => '画像を削除';

  @override
  String topicReplyTarget(String name) {
    return '$nameに返信';
  }

  @override
  String get topicTitle => 'トピック';

  @override
  String get topicSelectionPrompt => 'トピックを選択すると、本文と返信が表示されます。';

  @override
  String get topicReply => '返信';

  @override
  String get topicReplySuccess => '返信しました';

  @override
  String topicReplyFailed(String error) {
    return '返信できませんでした：$error';
  }

  @override
  String get topicReplyHint => 'コメントを書く…';

  @override
  String get topicReplyTargetUnavailable => '元の返信は表示できません';

  @override
  String get topicReplying => '返信中…（タップでキャンセル）';

  @override
  String get topicReport => '投稿を報告';

  @override
  String get topicReportHint => '理由を入力してください';

  @override
  String get topicReportSubmit => '送信';

  @override
  String get topicReportSubmitted => '報告を送信しました';

  @override
  String topicReportFailed(String error) {
    return '報告できませんでした：$error';
  }

  @override
  String get topicWatch => 'このトピックの返信を通知';

  @override
  String get topicUnwatch => 'このトピックの通知を解除';

  @override
  String topicReplies(int count) {
    return '$count 件の返信';
  }

  @override
  String get topicNoTitle => '無題';

  @override
  String get profileTitle => 'プロフィール';

  @override
  String get profileFollow => 'フォロー';

  @override
  String get profileFollowing => 'フォロー中';

  @override
  String get profileTopics => 'トピック';

  @override
  String get profilePosts => '投稿';

  @override
  String get profileReplies => '返信';

  @override
  String get profileLikedPosts => 'いいね';

  @override
  String get profileLikes => 'いいね';

  @override
  String get profileFollowers => 'フォロワー';

  @override
  String get profileFollowingCount => 'フォロー中';

  @override
  String get profileBadges => 'バッジ';

  @override
  String get profileNoBadges => 'バッジはありません';

  @override
  String get profileEmptyActivity => '操作ログはありません';

  @override
  String get profileEmptyTopics => 'まだトピックはありません';

  @override
  String get profileEmptyReplies => 'まだ返信はありません';

  @override
  String get profileEmptyLikes => 'まだ「いいね」はありません';

  @override
  String get profileEmptyBookmarks => 'まだブックマークはありません';

  @override
  String get profileEmptyFollowing => 'まだ誰もフォローしていません';

  @override
  String get profileEmptyFollowers => 'まだフォロワーはいません';

  @override
  String get profileNotLoggedIn => 'ログインしていません';

  @override
  String get messagesTitle => 'ダイレクトメッセージ';

  @override
  String get messagesEmpty => 'まだ会話はありません';

  @override
  String get messagesEmptyDescription => 'コミュニティのメンバーと会話を始めましょう。';

  @override
  String get messagesSearchConversations => '会話を検索';

  @override
  String get messagesConversation => 'プライベート会話';

  @override
  String messagesViewProfile(String name) {
    return '$name さんのプロフィールを見る';
  }

  @override
  String get messagesStartChat => 'チャットを開始';

  @override
  String messagesFirstMessageTo(String user) {
    return '$user さんに最初のメッセージを送ります。';
  }

  @override
  String get messagesNoMessagesYet => 'まだメッセージはありません';

  @override
  String get messagesEmptyDetail => 'まだメッセージはありません。挨拶してみましょう！';

  @override
  String get messagesImage => '画像';

  @override
  String get messagesAttachments => '添付';

  @override
  String get messagesInputHint => 'メッセージを入力…';

  @override
  String get messagesEmoji => '絵文字';

  @override
  String get messagesKeyboard => 'キーボード';

  @override
  String get messagesCopyAll => 'メッセージ全体をコピー';

  @override
  String messagesSendFailed(String error) {
    return '送信できませんでした：$error';
  }

  @override
  String get notificationsTitle => '通知';

  @override
  String get notificationsEmpty => '通知はありません';

  @override
  String get notificationsMarkAllRead => 'すべて既読';

  @override
  String get notificationsAll => 'すべて';

  @override
  String get notificationsUnread => '未読';

  @override
  String get searchHint => 'トピック、ユーザー、カテゴリを検索…';

  @override
  String get searchUnavailable => '検索サービスを利用できません';

  @override
  String searchResultCount(int shown, int total) {
    return '表示 $shown 件 · 一致 $total 件';
  }

  @override
  String get searchAll => 'すべて';

  @override
  String get searchTopics => 'トピック';

  @override
  String get searchUsers => 'ユーザー';

  @override
  String get searchCategories => 'カテゴリ';

  @override
  String get categoryTitle => 'カテゴリ';

  @override
  String get settingsTitle => '設定';

  @override
  String get settingsTabProfile => 'プロフィール';

  @override
  String get settingsTabAccount => 'アカウントとセキュリティ';

  @override
  String get settingsTabPrivacy => 'プライバシー';

  @override
  String get settingsTabBinding => '連携';

  @override
  String get settingsTabSecurity => 'セキュリティ';

  @override
  String get settingsSectionProfile => 'プロフィール情報';

  @override
  String get settingsNickname => 'ニックネーム';

  @override
  String get settingsNicknameEdit => '表示名を編集';

  @override
  String get settingsBio => '自己紹介';

  @override
  String get settingsBioEdit => '自己紹介を編集';

  @override
  String get settingsAvatar => 'アバター';

  @override
  String get settingsAvatarUpload => '画像を選んでアバター用に切り抜く';

  @override
  String get settingsAvatarUploading => 'アップロード中…';

  @override
  String settingsAvatarUploadFailed(String error) {
    return 'アバターをアップロードできませんでした：$error';
  }

  @override
  String get settingsEmail => 'メール';

  @override
  String get settingsEmailEdit => '登録メールアドレスを変更';

  @override
  String get settingsEmailUpdated => 'メールアドレスを更新しました。確認を完了してください';

  @override
  String get settingsEmailOAuthReauthRequired =>
      'この OAuth 専用アカウントは、メールアドレスを設定する前に OAuth で再認証する必要があります。必要に応じて管理者に連絡してください。';

  @override
  String settingsEmailFailed(String error) {
    return 'メールアドレスを更新できませんでした：$error';
  }

  @override
  String get settingsNewEmail => '新しいメールアドレス';

  @override
  String get settingsChangePassword => 'パスワードを変更';

  @override
  String get settingsChangePasswordSub => 'ログインパスワードを変更';

  @override
  String get settingsCurrentPassword => '現在のパスワード';

  @override
  String get settingsPasswordUpdated => 'パスワードを更新しました';

  @override
  String settingsPasswordFailed(String error) {
    return 'パスワードを変更できませんでした：$error';
  }

  @override
  String get settingsBadge => 'バッジ';

  @override
  String get settingsBadgeNone => '未着用';

  @override
  String settingsBadgeCurrent(String name) {
    return '着用中：$name';
  }

  @override
  String get settingsBadgePick => '着用するバッジを選択';

  @override
  String get settingsBadgeNoOptions => '着用できるバッジはありません';

  @override
  String get settingsBadgeUpdated => 'バッジを更新しました';

  @override
  String settingsBadgeFailed(String error) {
    return 'バッジを更新できませんでした：$error';
  }

  @override
  String get settingsOAuth => '外部アカウント連携';

  @override
  String get settingsOAuthSub => 'GitHub・Google・Apple のログイン連携';

  @override
  String get settingsOAuthManage => 'アカウント連携を管理';

  @override
  String get settingsOAuthBindings => 'アカウント連携';

  @override
  String get settingsBound => '連携済み';

  @override
  String get settingsUnbound => '未連携';

  @override
  String get settingsUnbind => '連携を解除';

  @override
  String get settingsUnboundDone => '連携を解除しました';

  @override
  String settingsUnbindFailed(String error) {
    return '連携を解除できませんでした：$error';
  }

  @override
  String settingsLoadBindingsFailed(String error) {
    return '連携情報を読み込めませんでした：$error';
  }

  @override
  String get settingsPrivacyDirect => '友達のみにメッセージを公開';

  @override
  String get settingsPrivacyLikes => '自分の「いいね」を公開';

  @override
  String get settingsSessions => 'セッション管理';

  @override
  String get settingsSessionsEmpty => '会話はありません';

  @override
  String get settingsRevokeAll => 'すべてのセッションを終了';

  @override
  String get settingsRevoked => 'セッションを失効しました';

  @override
  String settingsRevokeFailed(String error) {
    return 'セッションを終了できませんでした：$error';
  }

  @override
  String get settingsRevokeAllDone => 'すべてのセッションを終了しました';

  @override
  String settingsOpFailed(String error) {
    return '操作に失敗しました：$error';
  }

  @override
  String get settingsDevice => 'この端末';

  @override
  String get settingsYourAccount => 'アカウント';

  @override
  String get settingsThemeLight => 'ライト';

  @override
  String get settingsThemeDark => 'ダーク';

  @override
  String get settingsRevokeSession => 'このセッションを無効化';

  @override
  String get settingsAppearance => '外観';

  @override
  String get decorationAppearance => '外観';

  @override
  String get decorationTitle => 'アバターフレームとカラーネーム';

  @override
  String get decorationFrame => 'アバターフレーム';

  @override
  String get decorationNickname => 'カラーネーム';

  @override
  String get decorationGrant => '装飾は管理者が付与します。';

  @override
  String get decorationNone => '装備しない';

  @override
  String get decorationPreview => 'プレビュー';

  @override
  String get decorationEquip => 'このスタイルを使う';

  @override
  String get decorationLocked => '未所有';

  @override
  String get decorationEquipped => '装備中';

  @override
  String get decorationAvailable => '使用可能';

  @override
  String get decorationCurrent => '現在の外観';

  @override
  String get decorationPreviewOnly => 'プレビューのみ';

  @override
  String get decorationLockedHint => '未所有です。見た目をプレビューできます。';

  @override
  String get settingsDarkMode => 'ダークモード';

  @override
  String get settingsDarkCurrent => '現在：ダーク';

  @override
  String get settingsLightCurrent => '現在：ライト';

  @override
  String get settingsAbout => 'コミュニティについて';

  @override
  String get settingsAboutVersion => 'v0.1.0 · 同済大学キャンパスフォーラム';

  @override
  String get settingsEditProfile => 'プロフィール編集';

  @override
  String get settingsSignature => '署名';

  @override
  String get settingsSaveInfo => '保存';

  @override
  String get settingsInfoSaved => 'プロフィールを更新しました';

  @override
  String settingsInfoFailed(String error) {
    return 'プロフィールを更新できませんでした：$error';
  }

  @override
  String get settingsUserDataLoading => 'アカウント情報を読み込み中…';

  @override
  String get settingsFillComplete => 'すべての項目を入力してください';

  @override
  String get settingsSecondPhase => '第2フェーズで対応予定';

  @override
  String get settingsTotpTitle => '2段階認証（TOTP）';

  @override
  String get settingsTotpEnable => '有効化';

  @override
  String get settingsTotpDisable => '無効にする';

  @override
  String get settingsTotpPasswordPrompt => 'TOTPの管理にはパスワードを入力してください';

  @override
  String get settingsTotpSetupSecret => '認証アプリでスキャンするか、秘密鍵を入力してください';

  @override
  String get settingsTotpCode => '6桁のコードを入力';

  @override
  String get settingsTotpRecoveryCodes => 'リカバリーコード（安全な場所に保存してください）：';

  @override
  String get settingsTotpEnabled => 'TOTPを有効にしました';

  @override
  String get settingsTotpDisabled => 'TOTPを無効にしました';

  @override
  String settingsTotpFailed(String error) {
    return 'TOTPの操作に失敗しました：$error';
  }

  @override
  String get settingsTotpDisableTitle => 'TOTPを無効にする';

  @override
  String get settingsTotpEnableTitle => 'TOTPを有効にする';

  @override
  String get settingsTotpPassword => 'パスワード';

  @override
  String get settingsTotpNext => '次へ';

  @override
  String get settingsTotpScanSecret => 'スキャンするか秘密鍵を入力';

  @override
  String get settingsTotpDone => '完了';

  @override
  String get settingsTotpUnavailable => 'TOTPを利用できません';

  @override
  String get draftsTitle => '下書き';

  @override
  String get draftsEmpty => '下書きはありません';

  @override
  String get draftsNew => '下書きを作成';

  @override
  String get draftsBlocked => 'ブロック済み';

  @override
  String draftsMetaCreated(Object date) {
    return '$dateに作成';
  }

  @override
  String draftsMetaViews(Object count) {
    return '$count回閲覧';
  }

  @override
  String draftsMetaReplies(Object count) {
    return '$count 件の返信';
  }

  @override
  String get messagesNew => '新規メッセージ';

  @override
  String get messagesSearchUsers => 'ユーザーを検索';

  @override
  String get messagesNoContactableUsers => 'メッセージを送信できるユーザーはいません';

  @override
  String get settingsLogout => 'ログアウト';

  @override
  String get settingsLogoutConfirm => 'YourTJからログアウトしますか？';

  @override
  String get commonParseFailed => 'ページデータを解析できませんでした';

  @override
  String get commonLoadFailed => '読み込みに失敗しました';

  @override
  String get topicEmpty => 'まだトピックはありません';

  @override
  String homePinnedTopics(int count) {
    return '固定トピック（$count）';
  }

  @override
  String get topicPinned => '固定';

  @override
  String settingsAvatarUploaded(String url) {
    return 'アバターをアップロードしました：$url';
  }

  @override
  String get settingsImageDecodeFailed => '画像を読み込めませんでした';

  @override
  String get dateToday => '今日';

  @override
  String get dateYesterday => '昨日';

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
  String get topicJumpToFloor => '階へ移動';

  @override
  String topicFloorSelected(Object floor) {
    return '$floor階へ移動しました';
  }

  @override
  String get rewardsTitle => 'レベルとポイント';

  @override
  String get rewardsLevel => 'レベル';

  @override
  String get rewardsTea0 => '茶の苗';

  @override
  String get rewardsTea1 => '緑茶';

  @override
  String get rewardsTea2 => '白茶';

  @override
  String get rewardsTea3 => '黄茶';

  @override
  String get rewardsTea4 => '青茶';

  @override
  String get rewardsTea5 => '紅茶';

  @override
  String get rewardsTea6 => '黒茶';

  @override
  String rewardsToday(Object n) {
    return '本日 +$n XP';
  }

  @override
  String rewardsNext(Object n) {
    return '次のレベルまであと $n XP';
  }

  @override
  String get rewardsMax => '最高レベルに到達';

  @override
  String rewardsLimits(Object plans, Object stickers) {
    return '時間割は $plans 件、スタンプは $stickers 個まで';
  }

  @override
  String get rewardsWallet => '利用可能ポイント';

  @override
  String rewardsAmount(Object n) {
    return '$n ポイント';
  }

  @override
  String get rewardsRecent => '最近のポイント履歴';

  @override
  String get rewardsEmpty => 'まだ履歴がありません';

  @override
  String get rewardsFrames => '無期限のアイコンフレーム';

  @override
  String get rewardsBasic => '清流';

  @override
  String get rewardsAdvanced => '銀河';

  @override
  String get rewardsSupporter => 'コミュニティ支援記念';

  @override
  String get rewardsGrantOnly => '運営の確認後に付与';

  @override
  String get rewardsOwned => '取得済み';

  @override
  String get rewardsPending => '処理中';

  @override
  String get rewardsUnavailable => '利用不可';

  @override
  String get rewardsInactive => 'このアカウントは現在対象外です';

  @override
  String get rewardsPaused => 'ポイント精算は一時停止中です。しばらくしてからお試しください';

  @override
  String get rewardsBuy => '交換';

  @override
  String rewardsPurchaseQuestion(Object n, Object name) {
    return '$n ポイントで「$name」と交換しますか？';
  }

  @override
  String get rewardsDelivered => '取得しました。下で装着できます';

  @override
  String get rewardsDeclined => 'ポイントが不足しています。引き落としはありません';

  @override
  String get rewardsRefunded => '処理できなかったためポイントを返還しました';

  @override
  String get rewardsPromoted => 'ポイントで掲載中';

  @override
  String get rewardsHeat => 'トピックを宣伝';

  @override
  String get rewardsHeatInfo => '24 時間、ポイント順で掲載。投稿者に 10% を還元します。いいね数は変わりません。';

  @override
  String rewardsHeatQuestion(Object n) {
    return 'このトピックの宣伝に $n ポイント使いますか？';
  }

  @override
  String get rewardsBooked => '宣伝を開始しました';

  @override
  String get rewardsConfirm => '使用を確定';

  @override
  String get rewardsCancel => 'キャンセル';

  @override
  String get rewardsRetry => '再試行';

  @override
  String get rewardsRefresh => '更新';

  @override
  String get rewardsLoadFailed => 'ポイントを読み込めません。しばらくしてから再試行してください';

  @override
  String get rewardsUncertain => '処理結果を確認できません。再試行すると同じ取引を照会します';

  @override
  String get rewardsRegistration => '新規登録';

  @override
  String get rewardsCheckIn => '自動チェックイン';

  @override
  String get rewardsTopic => 'トピック投稿';

  @override
  String get rewardsReply => '返信投稿';

  @override
  String get rewardsCourse => '授業評価';

  @override
  String get rewardsWiki => 'Wiki への貢献';

  @override
  String get rewardsReport => '確認済みの報告';

  @override
  String get rewardsOpening => '移行時の残高';

  @override
  String get rewardsCompensation => '移行時の補填';

  @override
  String get rewardsAdjustment => 'ポイント調整';

  @override
  String get rewardsHeatShare => '宣伝の分配';

  @override
  String get rewardsPurchase => 'フレーム交換';

  @override
  String get rewardsRefund => '返還';

  @override
  String get rewardsWithdraw => '報酬の取り消し';

  @override
  String get sortLatest => '最新';

  @override
  String get sortHot => '人気';

  @override
  String get sortPopular => '注目';

  @override
  String get commentSortAsc => '古い順';

  @override
  String get commentSortDesc => '新しい順';

  @override
  String get commentSortOnlyOp => '投稿者のみ';

  @override
  String get topicOpRepliesPending => '読み込み済みの範囲に投稿者の返信はありません。続きを読み込めます。';

  @override
  String get topicOpRepliesEmpty => '投稿者の返信はまだありません';

  @override
  String get topicLaterReplies => '新しい返信を読み込む';

  @override
  String get topicNewTopic => '新規トピック';

  @override
  String get scheduleTitle => '履修プランナー';

  @override
  String get scheduleFilters => '条件';

  @override
  String get scheduleCandidates => '候補';

  @override
  String get scheduleTabTimetable => 'プランのプレビュー';

  @override
  String get scheduleTabPick => '授業を選ぶ';

  @override
  String get scheduleTerm => '学期';

  @override
  String get scheduleGrade => '学年';

  @override
  String get scheduleMajor => '専攻';

  @override
  String get scheduleSyncLatest => '最新に同期';

  @override
  String get scheduleDataOutdated => '授業データが更新されました。タップで同期';

  @override
  String scheduleSyncedTo(String date) {
    return '$dateまで同期済み';
  }

  @override
  String get scheduleSyncConflictTitle => 'プラン同期の競合';

  @override
  String get scheduleSyncConflictBody => 'クラウドとローカルのプランが一致しません。残す方を選択してください。';

  @override
  String get scheduleSyncUseCloud => 'クラウドを使用';

  @override
  String get scheduleSyncKeepLocal => 'ローカルを保持';

  @override
  String get scheduleWeekAll => '全週';

  @override
  String scheduleWeekN(int week) {
    return '第$week週';
  }

  @override
  String get scheduleCurrentWeek => '現在の週';

  @override
  String get schedulePlanNew => '新しいプラン';

  @override
  String get schedulePlanRename => 'プラン名を変更';

  @override
  String get schedulePlanDelete => 'プランを削除';

  @override
  String get schedulePlanClear => '授業をクリア';

  @override
  String schedulePlanN(int n) {
    return 'プラン $n';
  }

  @override
  String scheduleStatsCourses(int count) {
    return '$count 件のコース';
  }

  @override
  String get scheduleStatsCredits => '単位';

  @override
  String get scheduleStatsHours => '合計時限';

  @override
  String get scheduleStatsConflicts => '重複';

  @override
  String get scheduleConflictBadge => '時間重複';

  @override
  String scheduleConflictWith(String course) {
    return '「$course」と時間重複';
  }

  @override
  String scheduleConflictsWith(String course, int count) {
    return '「$course」など$count件と時間重複';
  }

  @override
  String get scheduleConflictCanAdd => '追加可能';

  @override
  String get scheduleAddCustomEvent => '予定枠を追加';

  @override
  String get scheduleCustomEventLabel => '予定あり';

  @override
  String get scheduleExportPng => '画像を出力';

  @override
  String get scheduleExportCsv => 'CSVに書き出す';

  @override
  String get scheduleDegraded => '簡易検索中です。結果が不完全な場合があります';

  @override
  String get scheduleNoReviewData => 'まだ評価はありません';

  @override
  String get schedulePickClass => 'クラスを選択';

  @override
  String get scheduleCompulsory => '必修';

  @override
  String get scheduleOptional => '選択';

  @override
  String get scheduleSearchHint => '授業名を検索';

  @override
  String get scheduleStaged => '候補';

  @override
  String get scheduleSelected => '選択済み';

  @override
  String get scheduleRemoveCourse => '削除';

  @override
  String get scheduleParityOdd => '奇数週';

  @override
  String get scheduleParityEven => '偶数週';

  @override
  String scheduleWeeksN(String range) {
    return '第$range週';
  }

  @override
  String get scheduleDayMon => '月';

  @override
  String get scheduleDayTue => '火';

  @override
  String get scheduleDayWed => '水';

  @override
  String get scheduleDayThu => '木';

  @override
  String get scheduleDayFri => '金';

  @override
  String get scheduleDaySat => '土';

  @override
  String get scheduleDaySun => '日';

  @override
  String get scheduleMorning => '午前';

  @override
  String get scheduleAfternoon => '午後';

  @override
  String get scheduleEvening => '夜間';

  @override
  String get coursesTitle => 'コースカタログ';

  @override
  String get coursesSearchHint => '授業を検索';

  @override
  String get coursesFilterDepartment => '学部・学科';

  @override
  String get coursesFilterTerm => '学期';

  @override
  String get coursesFilterCampus => 'キャンパス';

  @override
  String get coursesFilterInstructor => '教員';

  @override
  String get coursesOnlyWithReviews => '評価のある授業のみ';

  @override
  String coursesRatingCount(int count) {
    return '$count件の評価';
  }

  @override
  String get coursesNoRating => '評価なし';

  @override
  String get courseDetailReviews => '評価';

  @override
  String get courseShareThisReview => 'このレビュー';

  @override
  String get courseDetailInfo => 'コース情報';

  @override
  String get courseDetailOfferings => 'クラス';

  @override
  String get courseDetailLineage => '履歴';

  @override
  String get courseDetailRelated => '関連コース';

  @override
  String get courseDetailAiSummary => 'AIによる要約';

  @override
  String get courseDetailAiSummaryEmpty => 'AI要約はありません';

  @override
  String get courseBookmark => 'ブックマーク';

  @override
  String get courseBookmarked => 'ブックマーク済み';

  @override
  String get courseWriteReview => '評価を書く';

  @override
  String get reviewAnonymous => '匿名';

  @override
  String get reviewSubmit => '送信';

  @override
  String get reviewHelpful => '参考になった';

  @override
  String get reviewsEmpty => 'まだ評価はありません';

  @override
  String get wikiTitle => 'Wiki';

  @override
  String get wikiLinkOpenFailed => 'リンクを開けませんでした。もう一度お試しください。';

  @override
  String get wikiRecent => '最近の更新';

  @override
  String get wikiEditOnGithub => 'GitHubで編集';

  @override
  String get wikiToc => '目次';

  @override
  String get wikiNamespaces => 'コンテンツ分類';

  @override
  String wikiViewCount(int count) {
    return '$count回閲覧';
  }

  @override
  String get settingsPush => 'プッシュ通知';

  @override
  String get settingsPushDenied => '通知が許可されていません。タップして設定を開く';

  @override
  String get settingsFollowSiteTheme => 'サイトのテーマに合わせる';

  @override
  String get settingsFollowSiteThemeDesc => 'サイトで設定された配色を使用';

  @override
  String get settingsNavigationStyle => 'ナビゲーション';

  @override
  String get settingsNavigationDock => 'フローティングドック';

  @override
  String get settingsNavigationBar => 'クラシックバー';

  @override
  String get settingsNavigationStyleDesc => 'ワイドウィンドウでは常にサイドレールを使用します。';

  @override
  String get richContentCopyCode => 'コードをコピー';

  @override
  String get richContentCodeCopied => 'コードをコピーしました';

  @override
  String get textSizeTitle => '文字サイズ';

  @override
  String get textSizeReset => 'デフォルトに戻す';

  @override
  String get textSizeDefault => '標準';

  @override
  String textSizePercent(int percent) {
    return '$percent%';
  }

  @override
  String textSizeSummary(String appSize, String readingSize) {
    return '全体 $appSize・本文 $readingSize';
  }

  @override
  String get textSizeGlobal => '全体の文字';

  @override
  String get textSizeGlobalDesc => 'アプリ内のすべての文字（本文を含む）';

  @override
  String get textSizeReading => '本文の文字';

  @override
  String get textSizeReadingDesc => '全体の文字をもとに、投稿・Wiki・授業レビューの本文だけを調整します';

  @override
  String get textSizePreview => 'プレビュー';

  @override
  String get textSizePreviewTime => '10分前';

  @override
  String get textSizePreviewTitle => '下のスライダーを動かすと、ここにすぐ反映されます';

  @override
  String get textSizePreviewExcerpt =>
      '全体の文字はアプリ内のすべての文字に、本文の文字はそのうえで本文だけに反映されます。';

  @override
  String get textSizePreviewCategory => 'ガイド';

  @override
  String get textSizePreviewBody =>
      '### 本文のプレビュー\n本文の文字はこの投稿本文だけを変更します。ほかの文字は**全体の文字**に従います。\n\n- 標準サイズは端末の文字サイズ設定と画面幅に合わせて調整済みです';

  @override
  String get entryCourses => 'コース';

  @override
  String get entrySchedule => '時間割';

  @override
  String get entryWiki => 'Wiki';

  @override
  String get navCampus => 'キャンパス';

  @override
  String get navShortcutsHint => '長押しでショートカットを表示';

  @override
  String get campusTitle => 'マイキャンパス';

  @override
  String get campusSubtitle => '授業を探し、時間割を組み、キャンパスの知識を共有しましょう。';

  @override
  String get campusCoursesHint => '授業と学生の評価を見る';

  @override
  String get campusScheduleHint => '時間割を作成し、重複を確認して書き出す';

  @override
  String get campusWikiHint => 'コミュニティで作るキャンパスガイド';

  @override
  String get publishMoment => 'モーメント';

  @override
  String get publishQuestion => '質問';

  @override
  String get publishArticle => '記事';

  @override
  String get publishNext => '次へ';

  @override
  String get publishGallery => '写真を選んで、ストーリーを添えましょう';

  @override
  String get publishGalleryHint => '最大9枚。長押しして並べ替えられます。';

  @override
  String get publishBodyDragHint => '本文の画像を長押しして、任意の段落位置へドラッグできます';

  @override
  String get publishMomentTitleHint => 'タイトル（任意）';

  @override
  String get publishCategoryLabel => 'カテゴリ';

  @override
  String publishCategoryLimit(int count) {
    return '$count 個まで';
  }

  @override
  String get publishCategoryPickOne => 'カテゴリを1つ選択';

  @override
  String get publishImageOrderTitle => '画像の順序';

  @override
  String get publishImageOrderHint => '長押ししてドラッグすると、本文中の画像の順序を変更できます';

  @override
  String publishImageOrderPosition(int index) {
    return '$index 枚目の画像';
  }

  @override
  String publishStepOf(int current, int total) {
    return 'ステップ $current/$total';
  }

  @override
  String get publishFormatting => '書式設定';

  @override
  String get publishClassification => 'カテゴリを選択';

  @override
  String get publishLeaveTitle => '編集内容を残しますか？';

  @override
  String get publishLeaveBody => 'この端末に保存して終了するか、今回の変更を破棄できます。';

  @override
  String get publishDiscard => '変更を破棄';

  @override
  String get publishContinue => '編集を続ける';

  @override
  String get publishImageOnlyTitle => '共有したい瞬間';

  @override
  String get publishTypeLocked => '編集時は元の投稿形式が維持されます';

  @override
  String get profileMore => 'その他の操作';

  @override
  String get profileContent => '自分のコンテンツ';

  @override
  String get profileTrash => 'ごみ箱';

  @override
  String get profileAdmin => '管理ワークスペース';

  @override
  String get fabDiscussion => 'ディスカッションへ';

  @override
  String get fabRefresh => '更新してトップへ戻る';

  @override
  String get contentRestore => '復元';

  @override
  String get contentDelete => '削除';

  @override
  String get contentPurge => '完全削除';

  @override
  String get contentDeleteConfirm => 'ごみ箱に移動します。対象のコンテンツは30日以内であれば復元できます。';

  @override
  String get contentPurgeConfirm => '取り消せません。文章と画像は完全に消去されます。';

  @override
  String get contentPassword => '確認のため現在のパスワードを入力';

  @override
  String get contentSelected => '選択済み';

  @override
  String get contentSelectAll => '読み込み済みの項目を選択';

  @override
  String get contentEmpty => 'まだコンテンツはありません';

  @override
  String get contentTrashHint =>
      '対象のコンテンツは30日間復元できます。モデレーターが削除したものはここでは復元できません。';

  @override
  String get commonConfirm => '確認';

  @override
  String get adminUnavailable => '管理画面を利用できません。権限、セッション、接続を確認して再試行してください。';

  @override
  String get adminDownloadFailed => 'エクスポートをダウンロードできませんでした。再試行してください。';

  @override
  String get publishGalleryTooMany => '画像は最大9枚です。枚数を減らしてもう一度お試しください。';

  @override
  String get profileActivity => 'アクティビティ';

  @override
  String get profileBookmarks => 'ブックマーク';

  @override
  String get profileModeration => 'モデレーション';

  @override
  String get settingsCloseAccount => 'アカウントを削除';

  @override
  String get settingsCloseAccountWarning =>
      'アカウントの閉鎖は取り消せず、すべての端末からログアウトします。過去の投稿を匿名で残すか、削除を申請できます。保存規則により一部の内容が残る場合があります。確認のため現在のパスワードを入力してください。';

  @override
  String get settingsCloseKeepContent => '匿名化した投稿を残す';

  @override
  String get settingsCloseDeleteContent => '投稿の削除を申請';

  @override
  String get publishUndo => '元に戻す';

  @override
  String get publishRedo => 'やり直し';

  @override
  String get publishHeading => '見出し · 長押しでレベルを選択';

  @override
  String get publishHeadingLevel1 => '見出し1';

  @override
  String get publishHeadingLevel2 => '見出し2';

  @override
  String get publishHeadingLevel3 => '見出し3';

  @override
  String get publishToolLink => 'リンクを挿入';

  @override
  String get publishLinkInvalid => '有効なHTTP・HTTPSまたはメールリンクを入力してください。';

  @override
  String get publishPhotoLibrary => 'ライブラリから選択';

  @override
  String get publishCamera => '写真を撮る';

  @override
  String get settingsWebsiteName => 'サイト名';

  @override
  String get settingsWebsite => '個人サイト';

  @override
  String get settingsSocialLinks => 'ソーシャルリンク';

  @override
  String get settingsProfileLanguage => 'プロフィールの言語';

  @override
  String get settingsInvalidLink => '有効なHTTPまたはHTTPSリンクを入力してください';

  @override
  String get siteInfoTitle => 'コミュニティについて';

  @override
  String get siteInfoAnalytics => 'App アクセス統計';

  @override
  String get siteInfoAnalyticsDescription =>
      'https://f.yourtj.de に接続する正式な Android/iOS/HarmonyOS 版は、ゲストとログイン済みユーザーの公開ページへのアクセスを自動的に集計します。統計の切り替えスイッチはありません。旧版で無効にしていた場合も、新規インストールと更新後にはこの方針が適用されます。デバッグ版、別のサーバー、Web 版、デスクトップ版はこのネイティブ統計経路を利用しません。\n\nApp が前面にある間、公開ページの固定カテゴリ、YourTJ App マーク、OS、スマートフォン／タブレットの種類を YourTJ の自己ホスト型 Umami サービス（umi.yourtj.de）へ送信し、アクセス統計とステータスページに使用します。アカウント、認証情報、端末・広告識別子、投稿・科目 ID、検索語や内容は送信しません。キャンパス、時間割、メッセージ、通知、プロフィール、ログイン、設定、投稿作成、管理ページは対象外です。\n\nサービスはネットワーク IP と一般的なクライアントヘッダーを受信し、おおよその国・地域・都市を推定する場合があります。GPS 位置情報は取得しません。訪問者数は推定値であり、アカウントには結び付けません。\n\nバックグラウンドでは送信を停止し、未送信データを破棄します。失敗した送信は再試行せず、アクセス待ち行列や訪問者識別子をディスクに保存しません。統計キャッシュのトークンはメモリ内だけに保持します。送信済みデータはサービスの保存設定に従い、App を終了しても撤回されません。ステータスページには大まかな端末・OS・クライアントの分類と集計数のみを表示します。';

  @override
  String get siteInfoLinks => 'コミュニティリンク';

  @override
  String get siteInfoSponsors => '支援者';

  @override
  String get siteInfoTerms => '利用規約';

  @override
  String get siteInfoPrivacy => 'プライバシーポリシー';

  @override
  String get siteInfoEmpty => '公開コンテンツはありません';

  @override
  String get settingsUsernameHint => 'ログインに使用する名前です。サイトの命名規則が適用されます。';

  @override
  String get settingsUsernameUpdated => 'ユーザー名を更新しました';

  @override
  String get settingsPresetAvatar => 'プリセットアバターを選択';

  @override
  String get coursesManagement => '授業を管理';

  @override
  String get coursesReviewModeration => '授業評価の管理';

  @override
  String get settingsCover => 'プロフィールのカバー';

  @override
  String get settingsCoverDescription => '画像を選び、切り抜きを調整';

  @override
  String get settingsCoverRemove => 'カバーを削除';

  @override
  String get settingsCoverRemoveConfirm => 'プロフィールに標準の背景が表示されます。';

  @override
  String get settingsCoverMinSize => '1200 × 240ピクセル以上の画像を選択してください';

  @override
  String get settingsCoverSafeArea => '明るい中央部分がモバイルでの主な表示範囲です。広い画面では全幅が表示されます。';

  @override
  String get settingsCropHint => 'ドラッグで移動、ピンチで拡大縮小';

  @override
  String get settingsCropPreview => '切り抜きのプレビュー';

  @override
  String get settingsCropZoom => 'ズーム';

  @override
  String get settingsCropReset => '位置をリセット';

  @override
  String get settingsImageSaved => '画像を更新しました';

  @override
  String settingsImageTooLarge(int maxMb) {
    return '画像は$maxMb MB以下にしてください';
  }

  @override
  String get settingsOAuthUnavailable => 'このサイトでは利用できません';

  @override
  String get settingsOAuthOpenBrowser => 'ブラウザーで連携を管理';

  @override
  String settingsOAuthBrowserHint(String username) {
    return 'ブラウザーで@$usernameとしてログインして連携してください。アプリに戻ると連携情報を更新します。';
  }

  @override
  String get commonRefresh => '更新';

  @override
  String get topicEarliest => '最初の投稿';

  @override
  String get topicLatest => '最新';

  @override
  String get topicEarlierReplies => '以前の返信を読み込む';

  @override
  String get topicHistory => '編集履歴';

  @override
  String get topicHistoryUnavailable => 'この版は表示できません';

  @override
  String get topicHistoryEmpty => 'まだ編集履歴はありません';

  @override
  String get topicDeleteConfirm => 'この内容を削除しますか？復元可能な項目はごみ箱にあります。';

  @override
  String get topicModerateBan => '内容を非表示';

  @override
  String get topicModerateUnban => '再表示';

  @override
  String get topicModerateConfirm => 'この内容の公開状態を変更しますか？';

  @override
  String get topicShare => '共有';

  @override
  String get topicEditReply => '返信を編集';

  @override
  String get topicOriginalReply => '元の返信';

  @override
  String get topicRemoved => 'この内容は削除または非公開にされました';

  @override
  String get topicBookmark => 'ブックマーク';

  @override
  String get topicBookmarked => 'ブックマークを解除';

  @override
  String get topicLike => 'いいね';

  @override
  String get authEmailPrefix => '@より前の部分';

  @override
  String get authEmailDomain => 'メールドメイン';

  @override
  String get authAgreePolicies => '公開されている規約を読み、同意します';

  @override
  String get authPasswordMismatch => '2つのパスワードが一致しません';

  @override
  String get schedulerWebTitle => 'Webで履修プランナーの全機能を使う';

  @override
  String get schedulerWebAction => 'f.yourtj.deを開く';

  @override
  String get schedulerPlanDisclaimer => 'これは履修計画です。正式な履修登録は大学の手続きに従ってください。';

  @override
  String get campusExploreCourses => '学生の評価から次の授業を見つける';

  @override
  String get campusPlanTitle => '気になる授業を時間割にまとめる';

  @override
  String get campusPlanDescription => 'クラスを比較して、選択前に重複を確認しましょう。';

  @override
  String get loginGoogle => 'Googleで続行';

  @override
  String get loginGithub => 'GitHubで続行';

  @override
  String get wikiSearchUnavailable => '検索を利用できません。目次から引き続き閲覧できます。';

  @override
  String get wikiSearchHint => 'キャンパスの知識を検索';

  @override
  String get wikiExploreTitle => 'キャンパスの案内役';

  @override
  String notificationComment(String actor) {
    return '$actor があなたのトピックにコメントしました';
  }

  @override
  String notificationMention(String actor) {
    return '$actor があなたに言及しました';
  }

  @override
  String get mentionListboxLabel => 'ユーザーをメンション';

  @override
  String get mentionLoading => 'ユーザーを検索中…';

  @override
  String get mentionNoResults => '一致するユーザーがいません';

  @override
  String get mentionSearchFailed => 'ユーザー検索に失敗しました。入力を続けてください';

  @override
  String get mentionKeepTyping => '入力を続けてユーザーを検索';

  @override
  String get mentionTagReplyTarget => '返信先';

  @override
  String get mentionTagTopicAuthor => 'トピック作成者';

  @override
  String get mentionTagParticipant => '参加者';

  @override
  String get mentionAgentLabel => 'ボット';

  @override
  String notificationPostReply(String actor) {
    return '$actor があなたに返信しました';
  }

  @override
  String notificationTopicPost(String actor) {
    return '$actor がフォロー中のトピックに返信しました';
  }

  @override
  String notificationFollow(String actor) {
    return '$actor があなたをフォローしました';
  }

  @override
  String notificationLike(String actor) {
    return '$actor があなたの返信にいいねしました';
  }

  @override
  String get notificationWikiUpdated => '購読中の Wiki ページが更新されました';

  @override
  String notificationBadge(String badge) {
    return '「$badge」バッジを獲得しました';
  }

  @override
  String get notificationNew => '新しいシステム通知があります';

  @override
  String get notificationSomeone => '誰か';

  @override
  String get profileRoleAdmin => '管理者';

  @override
  String get profileOnline => 'オンライン';

  @override
  String get profileAccountClosedBadge => '退会済み';

  @override
  String get profileAccountClosedTitle => '退会済みアカウント';

  @override
  String get profileAccountClosedDescription =>
      'このアカウントは退会済みです。過去の投稿は表示されますが、プロフィールは利用できません。';

  @override
  String profileJoinedAt(String date) {
    return '$date に参加';
  }

  @override
  String profileLastActive(String time) {
    return '最終アクティブ $time';
  }

  @override
  String get profileActionSignup => 'コミュニティに参加';

  @override
  String get profileActionPost => 'トピックを投稿しました';

  @override
  String get profileActionLike => 'いいね済み';

  @override
  String get profileActionFollow => 'ユーザーをフォローしました';

  @override
  String get profileActionComment => '返信';

  @override
  String get replyQuoteExpand => '引用をすべて表示';

  @override
  String get replyQuoteCollapse => '引用を折りたたむ';

  @override
  String get notificationBadgeUnnamed => '新しいバッジを獲得しました';

  @override
  String get settingsAppLanguage => 'アプリの言語';

  @override
  String get settingsLanguageSystem => 'システムに合わせる';

  @override
  String scheduleGradeYear(String year) {
    return '$year年度入学';
  }

  @override
  String get schedulePeriods => '時限';

  @override
  String get scheduleWeeksLabel => '週';

  @override
  String schedulePeriodRange(String range) {
    return '$range限目';
  }

  @override
  String get courseCopyCreditUnit => '単位';

  @override
  String get courseCopyNoTeacher => '教員なし';

  @override
  String get courseCopyCatalogEmptyTitle => 'コースはまだありません';

  @override
  String get courseCopyCatalogEmptyDescription => 'コースカタログはまだインポートされていません。';

  @override
  String get courseCopyNoFilterResults => '絞り込み条件に一致するコースが見つかりません。';

  @override
  String get courseCopyNoFilterResultsDescription =>
      '絞り込みを調整または解除して、より広い範囲のコースを表示してください。';

  @override
  String get courseCopyClearSearch => '検索をクリア';

  @override
  String get courseCopyDone => '完了';

  @override
  String get courseCopyNoOptions => '選択肢はありません';

  @override
  String courseCopySelectedCount(int count) {
    return '$count 件選択中';
  }

  @override
  String get courseCopyInstructorInputHint => '教員名を入力し、Enter で追加';

  @override
  String get courseCopyInstructorAdd => '追加';

  @override
  String get courseCopyInstructorEmptyHint => '上の入力欄から教員を追加';

  @override
  String get courseCopyAliasesLabel => '別名：';

  @override
  String get courseCopyLegacyNamesLabel => '旧名称：';

  @override
  String get courseCopyReviewScopeTeam => 'チーム授業';

  @override
  String get courseCopyReviewScopeCourse => 'コース単位の評価';

  @override
  String get courseCopyTeamInstructorsPrefix => 'チーム授業 · ';

  @override
  String courseCopyTeamInstructorsSuffix(int count) {
    return ' など $count 名の先生';
  }

  @override
  String get courseCopyRatingTitle => 'コース評価';

  @override
  String get courseCopyRatingOutOf => '/ 5.0';

  @override
  String get courseCopyNoRatingQuiet => '評価なし';

  @override
  String get courseCopyOfferingsEmpty => '開講記録はまだありません。';

  @override
  String get courseCopyOfferingFocusLabel => 'このクラスの評価のみ表示';

  @override
  String get courseCopyOfferingFocusClear => 'すべての評価を表示';

  @override
  String get courseCopySummaryGenerated => '生成済み';

  @override
  String get courseCopySummaryKeywords => 'キーワード';

  @override
  String get courseCopySummaryPros => '良い点';

  @override
  String get courseCopySummaryCons => '気になる点';

  @override
  String get courseCopySummaryRepresentativeReviews => '代表的な評価';

  @override
  String get courseCopySummarySentimentPositive => '良い';

  @override
  String get courseCopySummarySentimentNeutral => '中立';

  @override
  String get courseCopySummarySentimentNegative => '悪い';

  @override
  String get courseCopySummaryRefresh => '更新';

  @override
  String get courseCopySummaryExpand => '関連コースを表示';

  @override
  String get courseCopySummaryCollapse => '折りたたむ';

  @override
  String get courseCopySummaryDisclaimer =>
      'この内容は学生の評価をもとに AI が自動生成したもので、参考用です。履修の推奨を意味するものではありません。';

  @override
  String get courseCopySummaryInsufficient => '評価が不足しているため、AI まとめを生成できません。';

  @override
  String get courseCopySummaryLoadFailed => 'AI まとめの生成に失敗しました。しばらくしてからお試しください。';

  @override
  String get courseCopyWriteReviewTitle => '評価を書く';

  @override
  String get courseCopyEditReviewTitle => 'レビューを編集';

  @override
  String get courseCopySelectOffering => '開講記録を選択';

  @override
  String get courseCopyRatingLabel => '評価';

  @override
  String get courseCopyContentLabel => '評価内容';

  @override
  String get courseCopyContentPlaceholder => '講義の内容、授業の質、成績評価などを書きましょう…';

  @override
  String get courseCopyRatingRequired => '1〜5 の星評価を選択してください。';

  @override
  String get courseCopyContentRequired => 'レビュー内容を入力してください。';

  @override
  String get courseCopyAnonymousLabel => '匿名で投稿（一般公開では身元を隠す）';

  @override
  String get courseCopyAnonymousTitle => '匿名で投稿';

  @override
  String get courseCopyAnonymousHint => '身元は公開されません';

  @override
  String courseCopyPublishAs(String name) {
    return '$name として投稿';
  }

  @override
  String get courseCopyPublishPublic => '公開プロフィール';

  @override
  String get courseCopySubmitSuccess => '送信しました';

  @override
  String get courseCopyUpdateSuccess => '更新しました';

  @override
  String get courseCopyDelete => '削除';

  @override
  String get courseCopyDeleteReviewTitle => 'レビューを削除';

  @override
  String get courseCopyConfirmDeleteReview => 'この評価を削除しますか？削除すると元に戻せません。';

  @override
  String get courseCopyReviewDeleted => 'レビューを削除しました';

  @override
  String get courseCopyOperationFailed => '操作に失敗しました。あとでもう一度お試しください。';

  @override
  String get courseCopyReviewsLoadFailed => '評価の読み込みに失敗しました。あとでもう一度お試しください。';

  @override
  String get courseCopyAuthorAnonymousLabel => '匿名';

  @override
  String get courseCopyAuthorLegacyLabel => '過去の匿名評価';

  @override
  String get courseCopyRelatedTeacherCoursesTitle => '同じ先生の他の授業';

  @override
  String get courseCopyRelatedOtherTeachersTitle => 'この授業の他の先生';

  @override
  String get courseCopyRelatedEmpty => '関連するコンテンツはありません';

  @override
  String get courseCopyRelationEquivalent => '等価';

  @override
  String get courseCopyRelationRenamed => '改名';

  @override
  String get courseCopyRelationSplit => '分割';

  @override
  String get courseCopyRelationMerged => '統合';

  @override
  String get courseCopyRelationRelated => '関連';

  @override
  String get courseCopySummaryConsensusStrongRecommend => '強くおすすめ';

  @override
  String get courseCopySummaryConsensusRecommend => 'おすすめ';

  @override
  String get courseCopySummaryConsensusNeutral => '賛否両論';

  @override
  String get courseCopySummaryConsensusCautious => '慎重に検討';

  @override
  String get courseCopySummaryConsensusNotRecommend => 'おすすめしない';

  @override
  String get courseCopySummaryConsensusTextStrongRecommend =>
      '多くの学生がこのコースを強くおすすめしています。';

  @override
  String get courseCopySummaryConsensusTextRecommend =>
      '多くの学生がこのコースをおすすめしています。';

  @override
  String get courseCopySummaryConsensusTextNeutral => '学生の評価は賛否両論です。';

  @override
  String get courseCopySummaryConsensusTextCautious =>
      '多くの学生が履修前に慎重な検討をすすめています。';

  @override
  String get courseCopySummaryConsensusTextNotRecommend =>
      '多くの学生がこのコースをおすすめしていません。';

  @override
  String get topicJoinDiscussion => 'ディスカッションに参加';

  @override
  String get updateCheck => 'アップデートを確認';

  @override
  String get updateAvailable => '新しいバージョンがあります';

  @override
  String get updateLatest => '最新バージョンです';

  @override
  String get updateFailed => '更新の確認またはダウンロードに失敗しました。しばらくしてから再試行してください。';

  @override
  String get updateDownload => '更新をダウンロード';

  @override
  String get updateSkip => 'このバージョンをスキップ';

  @override
  String get updateLater => '後で';

  @override
  String get updatePreparing => '最速のダウンロード元を選択中…';

  @override
  String get updateDownloading => 'ダウンロード中…';

  @override
  String get updateReady => '更新の検証が完了しました。インストールできます。';

  @override
  String get updateInstall => '更新をインストール';

  @override
  String get updatePermission =>
      'YourTJ にアプリのインストールを許可し、戻ってもう一度インストールを押してください。';

  @override
  String get updateRetry => '再試行';

  @override
  String get updateCancelDownload => 'ダウンロードをキャンセル';

  @override
  String get updateIncomplete => 'アップデートを完了できませんでした。接続を確認して、もう一度お試しください。';

  @override
  String get updateOpenAppStore => 'App Store で表示';

  @override
  String get updateOpenTestFlight => 'App Store で TestFlight を表示';

  @override
  String get updateTestFlightInstructions =>
      'このリンクは TestFlight の App Store ページを開きます。インストール済みの場合は TestFlight を開き、YourTJ のベータ版更新を確認してください。';

  @override
  String get updateOpenPermissionSettings => 'インストール権限の設定を開く';

  @override
  String get updateChannelUnknown => '現在の配信経路を確認できません。「アプリ情報」から更新履歴を確認できます。';

  @override
  String get releaseNotes => '今回の更新';

  @override
  String get releaseNotesHistory => '更新履歴';

  @override
  String get releaseNotesEmpty => '現在、更新内容はありません。';

  @override
  String get releaseNotesEarlier => '以前のバージョンの改善も含まれます。';

  @override
  String get releaseNotesIncomplete =>
      '以前の更新履歴は不完全なため、この案内には対象バージョンの内容のみ表示します。';

  @override
  String get releaseHistoryIncomplete => 'この配信経路で確認できる更新履歴は不完全です。';

  @override
  String get releaseNotesMore => 'すべての更新内容を表示';

  @override
  String get releaseNotesFewer => '折りたたむ';

  @override
  String releaseNotesShowRemaining(int count) {
    return '残り $count 件の更新を表示';
  }

  @override
  String get releaseNotesRequired => '重要';

  @override
  String get releaseNotesHistoryError => '更新履歴を読み込めません。';

  @override
  String get releaseNotesKindFeature => '新機能';

  @override
  String get releaseNotesKindImprovement => '改善';

  @override
  String get releaseNotesKindFix => '修正';

  @override
  String get releaseNotesKindSecurity => 'セキュリティ';

  @override
  String get settingsPushConsent =>
      '有効にすると Apple（iOS）または JPush・端末メーカー（Android）が端末の通知識別子と通知内容を処理します。';

  @override
  String get settingsPushUnsupported => 'このビルドではプッシュ通知が未設定です';

  @override
  String get settingsPushServerDisabled => 'サーバーでこの通知経路が無効です。タップして再試行。';

  @override
  String get settingsPushFailed => '通知の登録に失敗しました。接続を確認して再試行してください。';

  @override
  String get settingsPushPrivacy => 'JPush プライバシーポリシー（Android）';

  @override
  String get accountFollowing => 'フォロー中';

  @override
  String get accountFollowers => 'フォロワー';

  @override
  String get publishMomentHint => 'キャンパスの日常をシェア';

  @override
  String get publishArticleHint => '経験や物語、考えを書きましょう';

  @override
  String get publishQuestionHint => '疑問を書いて、みんなで考えましょう';

  @override
  String get accountContent => '自分のコンテンツ';

  @override
  String get commonEndOfList => '最後まで読みました';

  @override
  String get campusTools => 'キャンパスツール';

  @override
  String get campusCoursesTitle => '授業を見つける';

  @override
  String get campusCoursesEmpty => '授業レビューはまだありません。授業一覧を見てみましょう。';

  @override
  String get notificationsEmptyDescription =>
      '返信・メンション・フォローがここに表示されます。キャンパスの新着情報を見てみましょう。';

  @override
  String get draftsEmptyDescription => '書きかけのアイデアを下書きに保存して、いつでも続きを書けます。';

  @override
  String get messagesSending => '送信中…';

  @override
  String get messagesSent => '送信済み';

  @override
  String get messagesFailed => '送信できませんでした';

  @override
  String get messagesRetry => '再送信';

  @override
  String get draftLocalSaved => 'この端末に保存済み';

  @override
  String get draftLocalSaving => '保存中…';

  @override
  String get draftLocalSaveFailed => '端末に保存できませんでした。再試行してください。';

  @override
  String get draftLocalRestored => '前回の下書きを復元しました';

  @override
  String get draftLocalSection => 'この端末の下書き';

  @override
  String get draftCloudSection => 'クラウドの下書き';

  @override
  String get draftKeepAndLeave => '保存して閉じる';

  @override
  String get draftDeleteLocal => '端末の下書きを削除';

  @override
  String get draftLocalOnly => 'この端末にのみ保存';

  @override
  String get searchRecent => '最近の検索';

  @override
  String get searchClearRecent => '履歴を消去';

  @override
  String get searchCourses => '授業を検索';

  @override
  String get searchWiki => 'Wiki を検索';

  @override
  String get searchIdleHint => 'トピック、ユーザー、カテゴリを検索できます。最近の検索はここに表示されます。';

  @override
  String searchFor(String query) {
    return '「$query」を検索';
  }

  @override
  String searchCoursesFor(String query) {
    return '授業で「$query」を検索';
  }

  @override
  String searchWikiFor(String query) {
    return 'Wiki で「$query」を検索';
  }

  @override
  String get searchRemoveRecent => '最近の検索から削除';

  @override
  String get searchSeeAll => 'すべて表示';

  @override
  String searchNoResults(String query) {
    return '「$query」に一致する結果はありません';
  }

  @override
  String get searchNoResultsHint => '別のキーワードを試すか、授業や Wiki で検索してください。';

  @override
  String get refreshFailedRetained => '更新できませんでした。現在の内容を表示しています。';

  @override
  String get scheduleOpenWebShort => 'Web 版';

  @override
  String get settingsProfileLinks => 'ウェブサイトとSNS';

  @override
  String get settingsAvatarSources => 'プリセットを選択、または写真をアップロード';

  @override
  String get settingsEmailChangeStaged =>
      '新しいメールアドレスに有効化メールを送りました。メールを確認してください。';

  @override
  String settingsEmailPending(String email) {
    return '確認待ち：$email';
  }

  @override
  String get campusOfficialTitle => 'マイキャンパス・公式認証';

  @override
  String get campusOfficialSubtitle => '同済アカウントを連携して、時間割・成績・大学のお知らせを確認';

  @override
  String get campusToday => '今日';

  @override
  String get campusTimetable => '学校の時間割';

  @override
  String get campusAcademics => '学業記録';

  @override
  String get campusMessages => '学校のお知らせ';

  @override
  String get campusCalendars => '学年暦';

  @override
  String get campusConnection => '連携';

  @override
  String get campusExplore => 'キャンパスを探索';

  @override
  String get campusTodayCourses => '今日の授業';

  @override
  String get campusNoClasses => '今日は授業がありません。よい一日を。';

  @override
  String get campusNoNotices => 'お知らせはありません';

  @override
  String get campusAllNotices => 'すべてのお知らせ';

  @override
  String get campusBind => '同済のアカウントを連携';

  @override
  String get campusReauthorize => '大学の認証を更新';

  @override
  String get campusReplace => '連携アカウントを変更';

  @override
  String get campusUnbind => '連携解除';

  @override
  String get campusUnbindBody =>
      'キャンパス認証情報を削除し、この同済大学IDでのログインを無効にします。メールと投稿は残ります。メールでパスワードを再設定するか、再度IDを連携できます。';

  @override
  String get campusConfirmBinding => '連携を確定';

  @override
  String get campusConfirmUpdate => '認証の更新を確定';

  @override
  String get campusConfirmBody =>
      '大学のIDをご確認ください。確認後はログインに使われ、変更時は以前のIDを置き換えます。メールは変わりません。';

  @override
  String get campusPrivacy =>
      '一つのアカウントに一つの大学アカウントを連携できます。氏名・学年暦・時間割はオフライン閲覧のため端末に保存されます。下から削除できます。';

  @override
  String get campusDisabled => 'このサイトでは大学連携が有効になっていません';

  @override
  String get campusUnavailable => '大学のデータを取得できません。後でもう一度お試しください。';

  @override
  String get campusUpstreamUnavailable => '大学のサービスを一時的に利用できません。後でもう一度お試しください。';

  @override
  String get campusRulesAIUnavailable =>
      'AI を利用できません。「AI 授業要約」のモデル設定を確認するか、手動で規則を追加してください。';

  @override
  String get campusRulesAIOutput =>
      'AI が有効な規則を生成できませんでした。日付と振替先を明記して再試行するか、手動で編集してください。';

  @override
  String get campusRulesLimited => 'AI リクエストが多すぎます。後で再試行してください。';

  @override
  String get campusNoData => '記録はありません';

  @override
  String get campusAuthRequired => '大学の認証を更新してください。連携は保持されています。';

  @override
  String get campusIdentityConflict =>
      'すでに連携されているか、連携状態が変更されました。更新して再試行してください。';

  @override
  String get campusAuthExpired => '認証の有効期限が切れました。もう一度開始してください。';

  @override
  String get campusMessageUnavailable => 'このお知らせは利用できません。一覧を更新してください。';

  @override
  String get campusMorning => 'おはようございます';

  @override
  String get campusNoon => 'こんにちは';

  @override
  String get campusAfternoon => 'こんにちは';

  @override
  String get campusEvening => 'こんばんは';

  @override
  String get campusNight => '夜も更けました';

  @override
  String get campusWish1 => 'ひらめきが学内 Wi-Fi より安定しますように。';

  @override
  String get campusWish2 => '幸運は向かっています。今は信号待ちかもしれません。';

  @override
  String get campusWish3 => '数学の本が悲しい理由？問題が多すぎるから。';

  @override
  String get campusWish4 => 'ゆっくりでも大丈夫。木も一日では大きくなりません。';

  @override
  String get campusAnotherWish => '別のひとこと';

  @override
  String get campusWeekUnknown => '授業週を取得できません';

  @override
  String get campusCreditProgress => '単位の進捗';

  @override
  String get campusGradeTrend => '学期別 GPA';

  @override
  String get campusCet => 'CET 成績';

  @override
  String get campusCourses => '授業成績';

  @override
  String get campusSchoolLogin => '大学の公式ログイン';

  @override
  String get campusUpstreamGaps =>
      '体力測定・健康・授業変更のデータは現在利用できません。このアプリは試験情報へのアクセス権限がありません。';

  @override
  String get campusExportCalendar => '授業カレンダーを書き出す';

  @override
  String get campusExportingCalendar => '書き出し中…';

  @override
  String get campusExportCalendarHint =>
      '学期全体を .ics ファイルとして保存し、カレンダーアプリで共有できます。時間割の変更は自動同期されません。授業名と場所が含まれます。';

  @override
  String get campusCalendarIncomplete =>
      '学期の日付、授業週または時限の情報が不足しています。更新して再試行してください。';

  @override
  String get campusCalendarEmpty => 'この学期に書き出せる授業予定はありません。';

  @override
  String get campusApplyAdjustments => '振替授業を適用';

  @override
  String get campusApplyAdjustmentsHint =>
      '管理者が確認した休講日・振替日を使用します。未設定の場合は元の時間割を使用します。';

  @override
  String get campusCalendarRules => '公開中の振替ルールを表示';

  @override
  String get campusCalendarRulesHint =>
      '今日の授業と規則を有効にしたカレンダー出力に公開規則を適用します。週間表は元の時間割を表示します。更新または出力時に最新規則を読み込みます。';

  @override
  String get campusNoCalendarRules => '振替ルールは未設定です。元の時間割を出力します。';

  @override
  String campusMakeupDate(String original, String actual) {
    return '$original の授業を $actual に振替';
  }

  @override
  String get loginTongji => '同済大学の統合認証でログイン';

  @override
  String get loginTongjiHint =>
      '初回認証後、ユーザー名とパスワードを設定して登録します。学籍番号@tongji.edu.cnとキャンパス接続が自動設定され、メールの再確認は不要です。';

  @override
  String get loginTongjiPolicies => '続行すると、公開されている規約に同意したものとみなされます：';

  @override
  String get linkPreviewExternalTitle => 'YourTJ を離れます';

  @override
  String linkPreviewExternalBody(String domain) {
    return '$domain に移動します。アカウント情報、認証コード、支払い情報を入力する前に URL を確認してください。';
  }

  @override
  String get linkPreviewRememberDomain => 'このセッション中は、このドメインについて確認しない';

  @override
  String get linkPreviewContinue => '続ける';

  @override
  String linkPreviewAuthorArtist(String author) {
    return 'アーティスト：$author';
  }

  @override
  String linkPreviewAuthorUploader(String author) {
    return 'UP主：$author';
  }

  @override
  String get linkPreviewCampusFallbackTitle => '学内ネットワーク';

  @override
  String get linkPreviewCampusFallbackDescription => '学内ネットワークからのみアクセスできます';

  @override
  String get linkPreviewPlatformAppleMusic => 'Apple Music';

  @override
  String get linkPreviewPlatformBilibili => 'ビリビリ';

  @override
  String get linkPreviewResourceTypeAlbum => 'アルバム';

  @override
  String get linkPreviewResourceTypeSong => '楽曲';

  @override
  String get linkPreviewResourceTypeVideo => '動画';

  @override
  String campusTodayMakeup(String name, String date) {
    return '$name：今日は $date の時間割で授業を行います。';
  }

  @override
  String campusTodayHoliday(String name) {
    return '$name：今日は休講です。';
  }

  @override
  String campusTodayMoved(String name) {
    return '$name：今日の授業は別の日に移動しました。';
  }

  @override
  String get campusRulesUnavailable =>
      '休講・振替規則を取得できません。再試行するか、規則を無効にして元の時間割を出力してください。';

  @override
  String get planSyncTitle => 'プランの競合を解決';

  @override
  String get planSyncBody =>
      '別の端末でもこれらの項目が変更されました。残す値を選択してください。他の変更は自動的に統合されます。';

  @override
  String get planSyncLocal => 'ローカルを保持';

  @override
  String get planSyncRemote => 'クラウドを使用';

  @override
  String get planSyncDeleted => '削除済み';

  @override
  String get planSyncPlan => 'プラン';

  @override
  String get planSyncName => '名前';

  @override
  String get planSyncCreatedAt => '作成日時';

  @override
  String get planSyncCourse => '科目';

  @override
  String get planSyncEvent => '予定';

  @override
  String get planSyncLabel => '予定名';

  @override
  String get planSyncDay => '曜日';

  @override
  String get planSyncSections => '時限';

  @override
  String get planSyncWeeks => '週';

  @override
  String get planSyncApply => '統合して保存';

  @override
  String get planSyncDrafts => '復元用の下書き';

  @override
  String get planSyncDraftHint =>
      '下書きはこの端末のみに保存され、クラウドのプラン数に含まれません。復元すると新しいプランを作成します。';

  @override
  String get planSyncRestore => '新しいプランとして復元';

  @override
  String get planSyncAdopt => 'この端末のプランを現在のアカウントに同期';

  @override
  String get planSyncAdoptHint => 'ローカルプランはまだこのアカウントに属していません。確認後にアップロードします。';

  @override
  String get planSyncCapacity => 'クラウドには最大10件のプランを保存できます。空きを作って再試行してください。';

  @override
  String get planSyncRejected => '保存できませんでした。アカウントが書き込み不可、またはプランデータが検証に失敗しました。';

  @override
  String get planSyncArchived => 'ローカルの変更を復元用の下書きに保存しました。';

  @override
  String get privateNoteEdit => 'メモを編集';

  @override
  String get privateNoteLabel => '非公開メモ';

  @override
  String get privateNoteHint => '自分だけに表示されます。64文字以内。空欄で保存すると削除されます。';

  @override
  String get badgeDisplayTitle => 'プロフィールのバッジ';

  @override
  String get badgeDisplayHint => '最大5個まで表示できます。すべて解除も可能です。アバターのバッジとは別です。';

  @override
  String get badgeDisplayUp => '上へ';

  @override
  String get badgeDisplayDown => '下へ';

  @override
  String get notificationsMarkRead => '既読にする';

  @override
  String get scheduleWidgetSettingsTitle => 'ホーム画面の時間割';

  @override
  String get scheduleWidgetPrivacyDescription =>
      'ウィジェットには、この端末に保存された時間割の授業名、時刻、教員、場所に加え、自分で作成した予定の名前と場所も表示されます（メモは含まれません）。同意すると、時間割の更新時にホーム画面にも反映されます。';

  @override
  String get scheduleWidgetRefresh => 'オフライン時間割から更新';

  @override
  String get scheduleWidgetClear => 'ホーム画面データを消去';

  @override
  String get scheduleWidgetCleared => 'ホーム画面の時間割データを消去しました';

  @override
  String get scheduleWidgetDiagnostics => '更新診断';

  @override
  String get scheduleWidgetDiagnosticsDescription =>
      '日付や授業状態の更新が遅い場合は、YourTJ のバックグラウンド動作とバッテリー設定を確認してください。設定項目の名前は端末によって異なります。';

  @override
  String get scheduleWidgetTransparencyTitle => 'ウィジェットの背景の透明度';

  @override
  String get scheduleWidgetTransparencyDescription =>
      '値を上げると、ホーム画面の背景がより透けて見えます。授業情報の読みやすさを保つため、範囲は 0%～15% です。';

  @override
  String campusSnapshotUpdated(String time) {
    return '端末のスナップショット更新：$time';
  }

  @override
  String get campusSnapshotStale => 'このスナップショットは古い可能性があります。更新してください。';

  @override
  String get campusSnapshotOffline => '接続を確認できません。端末のスナップショットを表示しています。';

  @override
  String get campusSnapshotRefreshFailed => '一部のデータを更新できませんでした。以前の内容を保持しています。';

  @override
  String get campusDataNeedsRefresh => 'この内容は未更新です。手動で更新してください。';

  @override
  String get campusCacheClear => 'キャンパスのキャッシュを削除';

  @override
  String get campusCacheClearDescription =>
      'この端末のキャンパスデータとホーム画面の時間割を削除します。下書き、履修計画、大学との連携は保持されます。';

  @override
  String get campusCacheCleared => 'キャンパスのキャッシュを削除しました';

  @override
  String get campusCacheClearFailed => '一部のキャッシュを削除できませんでした。再試行してください。';

  @override
  String get scheduleTimeAxis => '時限';

  @override
  String scheduleEmptyCell(String day, int section) {
    return '$day、$section 時限目、授業を選択';
  }

  @override
  String scheduleSectionsN(String range) {
    return '$range 時限';
  }

  @override
  String get scheduleGridScrollHint => '左右にスワイプして週全体を表示';

  @override
  String get coursesFilterSearchHint => '絞り込み項目を検索';

  @override
  String get coursesFilterNoMatches => '一致する絞り込み項目がありません';

  @override
  String get coursesClearSelection => '選択を解除';

  @override
  String get coursesResetSearch => '検索と絞り込みをリセット';

  @override
  String get coursesFilterLoadFailed => '絞り込み項目を読み込めませんでした。';

  @override
  String get coursesPaginationStalled => '追加のコースを取得できませんでした。もう一度お試しください。';

  @override
  String get messagesNewMessages => '新着メッセージ・最新へ';

  @override
  String get messagesReadSyncFailed => '既読状態を同期できませんでした。未読は保持されます。';

  @override
  String get messagesReadUnavailable => 'このサーバーは個別の既読通知に対応していません。未読は保持されます。';

  @override
  String get messagesDraftLabel => '下書き';

  @override
  String get messagesDraftStorageFailed => 'この端末のメッセージ下書きを読み書きできません。再試行してください。';

  @override
  String get draftCollapse => '折りたたむ';

  @override
  String get draftKindNew => '新しいトピック';

  @override
  String get draftKindServer => 'クラウド下書きの復元用コピー';

  @override
  String get draftKindEdit => 'トピックの編集';

  @override
  String get draftKindReply => '返信';

  @override
  String get draftLocalEmpty => '書きかけの内容はこの端末に保存され、ここに表示されます。';

  @override
  String get draftReplyLeaveUnsaved =>
      '返信の最新の変更を保存できませんでした。編集を続けて再試行するか、この変更を破棄して離れます。保存済みの端末コピーは保持されます。';

  @override
  String get publishMediaQueueTitle => '写真のアップロード';

  @override
  String get publishMediaPendingWarning =>
      '未アップロードの写真があります。保存・投稿・種類の変更・終了の前に、アップロードするか削除してください。';

  @override
  String get publishMediaTemporary =>
      '待機中の写真は今回の編集中のみ保持されます。アプリを閉じた場合は再選択してください。';

  @override
  String get publishMediaUploading => 'アップロード中';

  @override
  String get publishMediaWaiting => '前の写真を待機中';

  @override
  String get publishMediaSavedPartial => '文章とアップロード済みの写真を端末に保存しました';

  @override
  String get draftSearchHint => 'タイトルと本文を検索';

  @override
  String get draftSearchScope => '端末の下書きと現在のクラウド一覧を検索します。';

  @override
  String draftMatchCount(int count) {
    return '$count 件の下書きを表示';
  }

  @override
  String get draftNoMatches => '条件に合う下書きがありません。';

  @override
  String get draftClearFilters => '検索と絞り込みを解除';

  @override
  String get draftDeleteDone => '端末の下書きを削除しました。直前の削除を取り消せます。';

  @override
  String get draftDeleteRestored => '端末の下書きを復元しました';

  @override
  String get draftRestoreConflict => '既存のコピーがあるため、その内容を保持しました。';

  @override
  String get draftRestoreFailed => '復元できませんでした。もう一度取り消してください。';

  @override
  String get settingsDataStorage => 'データとストレージ';

  @override
  String get settingsProfileDisplay => 'プロフィールと表示';

  @override
  String get settingsNotSet => '未設定';

  @override
  String get settingsUnsavedTitle => '変更を破棄しますか？';

  @override
  String get settingsUnsavedBody => '変更は保存されていません。戻ると失われます。';

  @override
  String get settingsKeepEditing => '編集を続ける';

  @override
  String get settingsDiscardChanges => '変更を破棄';

  @override
  String get settingsPushPreference => 'プッシュ通知を許可';

  @override
  String get settingsPushDelivery => 'この端末への配信状況';

  @override
  String get settingsPushReady => '通知を受信できます';

  @override
  String get settingsPushOff => '未設定';

  @override
  String get settingsPushIOSConsent =>
      'Apple Push Notificationサービスは、通知の配信のために端末のプッシュ識別子と通知内容を処理します。';

  @override
  String get settingsPushAndroidConsent =>
      'JPushと端末メーカーは、通知の配信のために端末のプッシュ識別子と通知内容を処理します。';

  @override
  String get settingsDeviceUnknown => 'その他の端末';

  @override
  String get settingsDeviceCurrent => 'この端末';

  @override
  String get badgeDisplayReorder => 'ドラッグして並べ替え';

  @override
  String badgeDisplaySelectedCount(int count) {
    return '表示中 $count/5';
  }

  @override
  String get sortFollowing => 'フォロー中';

  @override
  String get notificationsUnreadEmpty => '未読の通知はありません';

  @override
  String get notificationsUnreadEmptyDescription => 'すべての通知を確認しました。';

  @override
  String get homeAllCategories => 'すべてのカテゴリ';

  @override
  String get sortNew => '新しい投稿';

  @override
  String get profileRoleAdminDescription => 'コミュニティを管理し、フォーラムの運営を支えます。';

  @override
  String profileBadgeEarnedOn(String date) {
    return '$date に獲得';
  }

  @override
  String settingsProfilePartialSave(String saved) {
    return '保存済み：$saved。残りの変更は保持されています。もう一度保存してください。';
  }

  @override
  String get userBlock => 'ユーザーをブロック';

  @override
  String get userUnblock => 'ブロック解除';

  @override
  String get userBlocks => 'ブロックしたユーザー';

  @override
  String get userBlockExplanation =>
      'ブロックすると、双方の新しいメッセージと交流通知が停止します。確認や報告のため、公開コンテンツと過去のメッセージは残ります。';

  @override
  String get userBlocksEmpty => 'ブロックしたユーザーはいません';

  @override
  String get messageCopied => 'コピーしました';

  @override
  String get messageReply => '返信';

  @override
  String get messagesJumpToQuotedMessage => '引用元のメッセージへ移動';

  @override
  String get messagesReturnToReplySource => '元の位置に戻る';

  @override
  String get messageReplyCancel => '返信をキャンセル';

  @override
  String get messageReplySelf => '自分';

  @override
  String get messageReport => 'メッセージを報告';

  @override
  String get messageReportPrivacy =>
      '送信すると、このメッセージと説明をサイト管理者が確認できます。会話全体は送信されません。';

  @override
  String get contentReport => 'コンテンツを報告';

  @override
  String get reportSpam => '迷惑情報';

  @override
  String get reportAbuse => '嫌がらせ';

  @override
  String get reportIllegal => '違法な内容';

  @override
  String get reportIrrelevant => '無関係な内容';

  @override
  String get reportOther => 'その他';

  @override
  String get messageActions => 'メッセージ操作';

  @override
  String get messageForwardIndividualLimit => '10 件を超える場合はまとめて転送します。';

  @override
  String get messageForward => '転送';

  @override
  String get messageSelect => '複数選択';

  @override
  String messagesSelected(int count) {
    return '$count 件選択';
  }

  @override
  String get messageForwardTitle => 'メッセージを転送';

  @override
  String get messageForwardIndividual => '個別に転送';

  @override
  String get messageForwardMerged => 'まとめて転送';

  @override
  String get messageForwardExplanation =>
      '選択したメッセージを受信者にコピーします。まとめた履歴には元の送信者名と日時が含まれます。';

  @override
  String messageForwardTargets(int count) {
    return '$count 人に転送';
  }

  @override
  String get messageForwardConfirm => '転送の確認';

  @override
  String get messageForwardSuccess => '送信済み';

  @override
  String get messageForwardFailed => '未送信';

  @override
  String get messageForwardPending => '送信待ち';

  @override
  String get messageForwardSending => '送信中';

  @override
  String get messageForwardRetry => '未完了の転送を再試行';

  @override
  String get messageForwardResume => '転送を続ける';

  @override
  String messageForwardLimit(int count) {
    return '最大 $count 件選択できます';
  }

  @override
  String messageForwardRecipientLimit(int count) {
    return '最大 $count 人選択できます';
  }

  @override
  String get messageForwardHistory => 'チャット履歴';

  @override
  String messageForwardCount(int count) {
    return '$count 件のメッセージ';
  }

  @override
  String get messageForwardEmptyRecipients => '転送先の会話や連絡先がありません';

  @override
  String get messageForwardCancelRemaining => '残りの転送を破棄';

  @override
  String get messageForwardAbandonNotice =>
      '送信済みのメッセージは残ります。未確認のメッセージも届いている可能性があり、新しい転送では重複する場合があります。';

  @override
  String get messageForwardSearch => '会話や連絡先を検索';

  @override
  String get messageForwardChooseTargets => '受信者を選択';

  @override
  String get draftDeleteCloud => 'クラウドの下書きを削除';

  @override
  String get draftDeleteLocalConfirm =>
      'この端末のコピーだけを削除します。クラウドの下書きと公開済みの内容は変更されません。このページを開いている間は元に戻せます。';

  @override
  String get draftDeleteCloudConfirm =>
      'クラウドの内容をゴミ箱へ移動します。条件を満たせば30日以内に復元できます。端末の復元用コピーは保持されます。';

  @override
  String get draftDeleteCloudFailed =>
      'クラウドの下書きを削除できませんでした。一覧に残っています。再試行してください。';

  @override
  String get draftDeleteCloudDone => 'クラウドの下書きをゴミ箱へ移動しました。端末のコピーは保持されます。';

  @override
  String get draftOpenRecycleBin => 'ゴミ箱を開く';

  @override
  String get draftCloudLimit =>
      'このページは更新日時が新しいクラウドの下書きを最大100件読み込みます。削除後に一覧を更新し、次の下書きを表示します。';

  @override
  String get topicShareImage => '共有画像を作成';

  @override
  String get shareImageTitle => '画像を共有';

  @override
  String get shareImageTheme => 'テーマ';

  @override
  String get shareImageThemePaper => 'ペーパー';

  @override
  String get shareImageThemeSand => 'サンド';

  @override
  String get shareImageThemeBlue => 'ブルー';

  @override
  String get shareImageThemeMint => 'ミント';

  @override
  String get shareImageThemeDark => 'ダーク';

  @override
  String get shareImageGenerating => '画像を作成中…';

  @override
  String get reviewDislike => '役に立たない';

  @override
  String get courseReviewShare => '共有';

  @override
  String get courseReviewShareImage => '共有画像を作成';

  @override
  String get courseReviewReportReasonHint => '通報理由を選択してください';

  @override
  String get courseReviewReportNoteLabel => '補足説明';

  @override
  String get courseReviewTemplates => '評価テンプレート';

  @override
  String get courseReviewTemplateApply => '適用';

  @override
  String get courseReviewTemplateReplaceTitle => '既存の内容を置き換えますか？';

  @override
  String get courseReviewTemplateReplaceBody => '現在のレビュー内容はテンプレートに置き換えられます。';

  @override
  String get courseReviewTemplateKeepEditing => '編集を続ける';

  @override
  String get courseReviewTemplateComprehensiveName => '総合評価';

  @override
  String get courseReviewTemplateComprehensiveDescription =>
      '授業、教員、課題量、評価方法、アドバイスを評価します。';

  @override
  String get courseReviewTemplateQuickName => '簡易レビュー';

  @override
  String get courseReviewTemplateQuickDescription => '授業全体の感想を短くまとめます。';

  @override
  String get courseReviewTemplateTeacherFocusedName => '教員について';

  @override
  String get courseReviewTemplateTeacherFocusedDescription =>
      '教え方、進度、コミュニケーションを中心に評価します。';

  @override
  String get courseReviewTemplateExamFocusedName => '評価方法について';

  @override
  String get courseReviewTemplateExamFocusedDescription => '試験、課題、採点について説明します。';

  @override
  String get courseReviewTemplateWorkloadName => '課題量について';

  @override
  String get courseReviewTemplateWorkloadDescription => '毎週の課題量と必要な時間を説明します。';

  @override
  String get courseReviewTemplateBlankName => '空白テンプレート';

  @override
  String get courseReviewTemplateBlankDescription => '空のレビューから始めます。';

  @override
  String get courseReviewContentLimitError => 'レビューは2,000文字までです。';

  @override
  String courseReviewCharacterCount(Object count) {
    return '$count/2000';
  }

  @override
  String get shareImageTooLong => '投稿が長すぎるため共有画像を作成できません。';

  @override
  String get shareImageFailed => '画像を共有できませんでした。後でもう一度お試しください。';

  @override
  String get moderationBlockedTitle => '公開されませんでした';

  @override
  String get moderationBlockedPolicyHint =>
      '画像と文章がコミュニティガイドラインに沿っているか確認し、不適切な可能性がある部分を削除または差し替えてから再度公開してください。判定に誤りがあると思われる場合は管理者にお問い合わせください。';

  @override
  String get moderationBlockedExternalHint =>
      'このサイトでは外部画像を表示しません。画像を保存してエディターからアップロードし、再度公開してください。';

  @override
  String get moderationBlockedDraftKept => '文章と画像はエディターに残っています。';

  @override
  String get moderationBlockedBack => '投稿を編集';

  @override
  String get notificationReviewApproved => '投稿が承認され、すべての人に表示されるようになりました';

  @override
  String get notificationReviewRejected => '投稿は承認されなかったため、公開されません';

  @override
  String get topicPendingReviewBanner =>
      'この投稿は審査中です。承認されるまで、表示されるのはあなたと審査担当者だけです。';

  @override
  String get topicPendingReviewBannerModerator =>
      'この投稿は審査待ちです。ほかの読者にはまだ表示されません。';

  @override
  String get topicPendingReviewReply =>
      '審査中 · 承認されるまで、この返信はあなたと審査担当者だけに表示されます。';

  @override
  String get contentReviewBlocked => '承認されませんでした';

  @override
  String get contentReviewRetry => '編集して再送信';

  @override
  String get contentReviewLive => '以前に公開した版は引き続き表示されています。今回の編集は公開されていません。';

  @override
  String get contentReviewView => '内容を見る';

  @override
  String get contentReviewPending => '審査中';

  @override
  String get notificationReviewPending => '投稿は手動確認を待っています';

  @override
  String get notificationReviewPendingDetail =>
      '確認結果をお知らせします。待っている間も内容を確認・編集できます。';

  @override
  String get notificationReviewRejectedDetail =>
      '今回の投稿は公開されません。コンテンツ管理で編集して再送信できます。判断が誤っていると思う場合、対象の項目には「異議を申し立てる」ボタンが表示されます（Wiki の最初の投稿と凍結中のアカウントは対象外）。';

  @override
  String get contentReviewReasonLabel => '審査の理由';

  @override
  String get contentReviewSheetTitle => '審査結果';

  @override
  String get appealAction => '異議を申し立てる';

  @override
  String get appealFormTitle => 'この審査結果に異議を申し立てる';

  @override
  String get appealFormIntro =>
      '判断が誤っていると思う場合、モデレーターが元の内容を確認し直します。申し立てで内容は変わりません。内容を変えるには「編集して再送信」を使ってください。';

  @override
  String get appealReasonLabel => '申し立ての理由';

  @override
  String get appealReasonPlaceholder => '例：授業資料の引用で、特定の人に向けたものではありません。';

  @override
  String get appealOncePerVersion => '各バージョンにつき申し立ては1回までです。';

  @override
  String get appealSubmit => '申し立てを送信';

  @override
  String get appealSubmitted => '申し立てを送信しました。結果は通知でお知らせします。';

  @override
  String get appealSubmitFailed =>
      '申し立てを送信できませんでした。接続を確認してもう一度お試しください。入力した理由は残っています。';

  @override
  String get appealYourReason => 'あなたの申し立て理由';

  @override
  String get appealReviewerNote => 'モデレーターの説明';

  @override
  String get appealNoReviewerNote => 'モデレーターの説明はありません。';

  @override
  String appealSubmittedAt(String time) {
    return '$time に送信';
  }

  @override
  String appealDecidedAt(String time) {
    return '$time に判断';
  }

  @override
  String get appealStatePendingTitle => '異議申し立てを確認中';

  @override
  String get appealStatePendingBody =>
      'モデレーターが元の内容を確認し、結果をお知らせします。その前に編集して再送信すると、この申し立ては無効になります。';

  @override
  String get appealStateApprovedTitle => '異議が認められました';

  @override
  String get appealStateApprovedBody => '投稿は公開され、すべての人に表示されています。';

  @override
  String get appealStateRejectedTitle => '異議は認められませんでした';

  @override
  String get appealStateRejectedBody =>
      'このバージョンにはもう申し立てできません。編集して再送信すると、新しい審査が始まります。';

  @override
  String get appealStateStaleTitle => '申し立ては無効になりました';

  @override
  String get appealStateStaleBody => '確認前に投稿が変更されたか表示できなくなったため、この申し立ては処理されません。';

  @override
  String get appealEditWarning => '編集して再送信すると、確認中の申し立ては無効になります。';

  @override
  String get appealEditAnyway => '編集を続ける';

  @override
  String get notificationAppealSubmitted => '異議申し立てを受け付けました';

  @override
  String get notificationAppealApproved => '異議が認められ、投稿が公開されました';

  @override
  String get notificationAppealRejected => '異議は認められませんでした';

  @override
  String get notificationAppealStale => '異議申し立ては無効になりました';

  @override
  String get notificationAppealSubmittedDetail =>
      '結果は通知でお知らせします。その前に編集して再送信すると、申し立ては無効になります。';

  @override
  String get notificationAppealApprovedDetail => 'すべての人に表示されるようになりました。';

  @override
  String get notificationAppealRejectedDetail =>
      'モデレーターの説明はコンテンツ管理で確認できます。編集して再送信することもできます。';

  @override
  String get notificationAppealStaleDetail =>
      '確認前に投稿が変更されたか表示できなくなったため、この申し立ては処理されません。';

  @override
  String get anonymousIdentity => '匿名ID';

  @override
  String get anonymousBoundary =>
      '匿名IDは1アカウントにつき1つで、確定した名前は1年間変更できません。ログイン、メッセージ送信、フォローはできません。いいねや投票は、どの ID を使ってもアカウントごとに1回です。';

  @override
  String get anonymousRetry => '再試行';

  @override
  String get anonymousUnavailable => '匿名IDは現在利用できません';

  @override
  String get anonymousPublishAs => '投稿者';

  @override
  String get anonymousMember => 'メインアカウント';

  @override
  String get anonymousSetup => '匿名IDを設定';

  @override
  String get anonymousNext => '次のページ';

  @override
  String get anonymousPersonaLabel => '匿名の身分';

  @override
  String get anonymousManage => '匿名IDを管理';

  @override
  String get sortForYou => 'おすすめ';

  @override
  String get feedReasonFollowing => 'フォロー中のユーザー';

  @override
  String get feedReasonCategory => '参加したカテゴリ';

  @override
  String get feedReasonNewReply => '新しい返信';

  @override
  String get feedReasonRecent => '最近の投稿';

  @override
  String get sortDaily => '今日の人気';

  @override
  String get anonymousPurpose => '固定の名前で投稿・返信できます。メインアカウントは他の人に表示されません。';

  @override
  String get anonymousSettingsHint => 'メインアカウントを出さずに固定の名前で投稿';

  @override
  String get anonymousIntroTitle => 'まず名前を選びましょう';

  @override
  String get anonymousConfirmHint => '匿名IDは1アカウントにつき1つです。確定すると1年間名前を変更できません。';

  @override
  String get anonymousPrivacySummary =>
      '他のユーザーや一般のモデレーターはメインアカウントを見られません。違反対応のため権限を持つ一部の管理者は確認できますが、毎回理由の入力と記録が必要です。アカウントを削除しても対応関係は保持されます。';

  @override
  String get anonymousRules => 'ルールをすべて表示';

  @override
  String get anonymousChooseName => '名前を選ぶ';

  @override
  String get anonymousRefreshNames => '別の候補';

  @override
  String anonymousDrawsRemaining(int remaining) {
    return '今日はあと $remaining 回';
  }

  @override
  String anonymousBatchNumber(int number) {
    return '第$number回';
  }

  @override
  String get anonymousPreviousBatches => '生成済みの候補';

  @override
  String get anonymousNamePreview => '使用する名前';

  @override
  String get anonymousConfirmName => 'この名前を使う';

  @override
  String get anonymousInactive => '停止中';

  @override
  String get anonymousReady => '利用可能';

  @override
  String anonymousLockedUntil(String date) {
    return '$date 以降に名前を変更できます';
  }

  @override
  String get anonymousNameLockHint => '確定後 1 年間は変更できません。';

  @override
  String get anonymousShowContent => 'プロフィールに投稿を表示';

  @override
  String get anonymousShowContentDescription =>
      'オフにすると、プロフィールには名前とアバターだけが表示されます。トピックや返信は元の場所に表示されます。';

  @override
  String get anonymousProfileContentHidden => 'このメンバーの投稿はこのページに表示されません';

  @override
  String get agentRepliesAllow => 'ボットの返信を許可';

  @override
  String get agentRepliesOff => 'ボットの返信はオフ';

  @override
  String get anonymousTag => '匿名';

  @override
  String get anonymousTagOwn => 'あなたの匿名ID';

  @override
  String get anonymousIntroBody => '投稿や返信には、メインアカウントの代わりにこの名前とアバターが表示されます。';

  @override
  String get anonymousGenerateNames => '名前を生成';

  @override
  String anonymousBatchOf(int number, int total) {
    return '第$number回（全$total回）';
  }

  @override
  String get anonymousPreviewCaption => 'ほかの人からはこう見えます';

  @override
  String get anonymousPreviewPlaceholder => '下から名前を選んでください';

  @override
  String get anonymousRestricted => '制限中';

  @override
  String anonymousQuota(String date) {
    return '本日の回数を使い切りました。$date に回復します。生成済みの名前は選べます。';
  }

  @override
  String get anonymousProfileContentHiddenOwn => 'このプロフィールの投稿は非表示です';

  @override
  String get anonymousProfileContentHiddenOwnDescription =>
      'あなたを含め、誰もここで投稿一覧を見ることはできません。トピックや返信は元の場所に通常どおり表示されます。';

  @override
  String get anonymousProfileOwnerHint =>
      'これはあなたの匿名IDです。他の人に見えるのは名前・アバター・公開された投稿だけで、メインアカウントは表示されません。';

  @override
  String get anonymousProfileMemberHint =>
      'このメンバーは匿名で投稿しています。メインアカウントは公開されていません。';

  @override
  String get anonymousProfileGuestHint => 'フォーラムメンバーの匿名IDです。メインアカウントは非公開です。';

  @override
  String get anonymousActiveLabel => '匿名IDを使う';

  @override
  String get anonymousDisabledHint => '停止中は投稿できません。公開済みの内容はそのままです。';

  @override
  String get anonymousStatusRestricted => '管理者により制限されているため、現在投稿できません';

  @override
  String get anonymousStatusDisabled => '停止中のため、現在この ID では投稿できません';

  @override
  String get anonymousLinkabilityHint =>
      'この ID の投稿は 1 つのプロフィールにまとまるため、関連付けられる可能性があります。内容から本人が推測されることもあります。';

  @override
  String get anonymousViewProfile => '匿名プロフィールを見る';

  @override
  String get profilePrivacyTitle => 'プロフィールの公開範囲';

  @override
  String get profilePrivacyDescription => 'プロフィールの各項目を誰に見せるかを選びます。';

  @override
  String get profilePrivacyScope =>
      'ここで変わるのはプロフィール上の表示だけです。投稿したトピックや返信はカテゴリ・検索・元のスレッドに引き続き表示され、フォロワー数などの数値も表示されたままです。';

  @override
  String get profilePrivacyViewProfile => '自分のプロフィールを見る';

  @override
  String get profilePrivacyTopics => '投稿';

  @override
  String get profilePrivacyTopicsDescription => 'あなたの投稿の一覧';

  @override
  String get profilePrivacyActivity => 'アクティビティ';

  @override
  String get profilePrivacyActivityDescription =>
      '返信などの記録。投稿・いいね・フォローの記録はそれぞれの設定にも従います';

  @override
  String get profilePrivacyLikes => 'いいねした投稿';

  @override
  String get profilePrivacyLikesDescription => 'いいねした投稿の一覧';

  @override
  String get profilePrivacyFollowing => 'フォロー中のリスト';

  @override
  String get profilePrivacyFollowingDescription => 'あなたがフォローしている人';

  @override
  String get profilePrivacyFollowers => 'フォロワーのリスト';

  @override
  String get profilePrivacyFollowersDescription => 'あなたをフォローしている人';

  @override
  String get profilePrivacyBookmarksDescription => 'ブックマークした投稿。常にあなただけが見られます';

  @override
  String get profilePrivacyEveryone => '全員';

  @override
  String get profilePrivacyMembers => 'ログイン中のユーザー';

  @override
  String get profilePrivacyFollowersOnly => 'フォロワー';

  @override
  String get profilePrivacyMutual => '相互フォロー';

  @override
  String get profilePrivacySelf => '自分のみ';

  @override
  String profilePrivacyAudienceTitle(String section) {
    return '$sectionを見られる人';
  }

  @override
  String get profilePrivacyLoadFailed => 'プロフィールの公開範囲を読み込めませんでした。';

  @override
  String get profilePrivacySaved => '公開範囲をアカウントに保存しました';

  @override
  String get profilePrivacySaveFailed =>
      '保存できなかったため、設定は変わっていません。接続を確認してもう一度お試しください。';

  @override
  String get profilePrivacyWidenTitle => '公開範囲を広げますか？';

  @override
  String profilePrivacyWidenDescription(String section, String audience) {
    return '「$section」が「$audience」に公開されます。非公開にしていた間の記録も表示されます。';
  }

  @override
  String get profilePrivacyWidenConfirm => '公開範囲を広げる';

  @override
  String get profileHiddenTitle => 'この項目は公開されていません';

  @override
  String profileHiddenPrivate(String name) {
    return '$name さんはこの項目をプロフィールに表示していません。';
  }

  @override
  String profileHiddenSignin(String name) {
    return '$name さんはこの項目をログイン中のユーザーにだけ表示しています。';
  }

  @override
  String profileHiddenFollowers(String name) {
    return '$name さんはこの項目をフォロワーにだけ表示しています。フォローすると見られます。';
  }

  @override
  String profileHiddenFollowersGuest(String name) {
    return '$name さんはこの項目をフォロワーにだけ表示しています。ログインしてフォローすると見られます。';
  }

  @override
  String profileHiddenMutual(String name) {
    return '$name さんはこの項目を相互フォローの人にだけ表示しています。';
  }

  @override
  String get profileHiddenSignIn => 'ログイン';

  @override
  String get profileOwnerMembers => 'ログイン中のユーザーだけがこの項目を見られます。';

  @override
  String get profileOwnerFollowers => 'フォロワーだけがこの項目を見られます。';

  @override
  String get profileOwnerMutual => '相互フォローの人だけがこの項目を見られます。';

  @override
  String get profileOwnerSelf => 'この項目を見られるのはあなただけです。';

  @override
  String get notificationsMentions => 'メンション';

  @override
  String get notificationsReplies => '返信';

  @override
  String get notificationsLikes => 'いいね';

  @override
  String get notificationsFollowing => 'フォロー';

  @override
  String get notificationsSystem => 'システム';

  @override
  String get pushChat => 'ダイレクトメッセージ';

  @override
  String get pushMentionsAndReplies => 'メンションと返信';

  @override
  String get pushActivity => 'いいね';

  @override
  String get pushFollowing => 'フォローの更新';

  @override
  String get pushSystem => 'システムと審査';

  @override
  String notificationMentionTopic(String actor, String topic) {
    return '$actor が「$topic」であなたに言及しました';
  }

  @override
  String notificationCommentTopic(String actor, String topic) {
    return '$actor が「$topic」にコメントしました';
  }

  @override
  String notificationTopicPostTopic(String actor, String topic) {
    return '$actor がフォロー中の「$topic」に返信しました';
  }

  @override
  String notificationWikiTopic(String topic) {
    return '「$topic」が更新されました';
  }

  @override
  String get authPasskey => 'パスキーでログイン';

  @override
  String get authPasskeyUnavailable => 'この端末ではパスキーを利用できません。';

  @override
  String get authPasskeyAvailabilityFailed =>
      'パスキーを利用できるか確認できませんでした。再試行するか、パスワードでログインしてください。';

  @override
  String get authPasskeyFailed => 'パスキーでログインできませんでした。再試行するか、パスワードをお使いください。';

  @override
  String get authPasskeyCancelled =>
      'パスキーが選択されていないか、利用できません。再試行するか、パスワードでログインしてください。';

  @override
  String get settingsPasskeyTitle => 'パスキー';

  @override
  String get settingsPasskeyManage => 'パスキーを管理';

  @override
  String get settingsPasskeyDescription =>
      '端末のパスキーを使ってパスワードなしでログインできます。二段階認証が有効でもパスキーでログインできます。';

  @override
  String get settingsPasskeyReauthHint =>
      'パスキーの追加、名前変更、削除にはログインパスワードが必要です。二段階認証が有効な場合は現在のコードも必要です。';

  @override
  String get settingsPasskeyName => 'パスキー名';

  @override
  String get settingsPasskeyPassword => 'ログインパスワード';

  @override
  String get settingsPasskeyAdd => 'パスキーを追加';

  @override
  String get settingsPasskeyAddedAt => '追加日';

  @override
  String get settingsPasskeyLastUsed => '最終使用';

  @override
  String get settingsPasskeyNeverUsed => '未使用';

  @override
  String get settingsPasskeySyncCapable => '同期可能';

  @override
  String get settingsPasskeyDeviceBound => 'このデバイスのみ';

  @override
  String get settingsPasskeyBackedUp => '同期済み';

  @override
  String get settingsPasskeyRevokedHint =>
      'YourTJ から削除しても、パスワードマネージャーに保存されたパスキーは削除されません。';

  @override
  String get settingsPasskeyRename => '名前を変更';

  @override
  String get settingsPasskeyRevoke => '削除';

  @override
  String get settingsPasskeyAdded => 'パスキーを追加しました';

  @override
  String get settingsPasskeyRevoked => 'パスキーを削除しました';

  @override
  String get settingsPasskeyEmpty => '登録済みのパスキーはありません。';

  @override
  String get settingsPasskeyUnavailable => 'このサーバーではパスキーが有効になっていません。';

  @override
  String get previewUpdateInstructions =>
      '開発ビルドは dev に合わせて自動配布されます。開発版の配布ページまたは内部テストから最新版を入手してください。';

  @override
  String get previewStale => '新しい開発ビルドがあります。dev の配布状況から最新版を確認してください。';

  @override
  String get previewStatusUnknown => 'dev の配布状況を取得できません。この開発ビルドは引き続き使用できます。';

  @override
  String get previewCurrentLabel => '最新です';

  @override
  String get previewBuildingLabel => 'ビルド中';

  @override
  String get previewStaleLabel => '更新あり';

  @override
  String get previewUnknownLabel => '状態不明';

  @override
  String get previewStatusLink => '開発ビルド';

  @override
  String get timetableOptions => '時間割の設定';

  @override
  String get timetableWeekPicker => '週を選択';

  @override
  String timetableDateRange(String start, String end) {
    return '$start – $end';
  }

  @override
  String timetableUpdatedAt(String time) {
    return '$time に更新';
  }

  @override
  String get timetableShowingSnapshot => '保存済みのデータを表示中';

  @override
  String get timetablePartlyUpdated => '一部のみ更新';

  @override
  String get timetableMayBeOutdated => '最新でない可能性';

  @override
  String get timetableFocusDay => 'この日にフォーカス';

  @override
  String get timetableUnfocusDay => '週全体を表示';

  @override
  String get timetableAddBlockHere => 'ここにブロックを追加';

  @override
  String get timetableOtherWeek => '他の週';

  @override
  String get timetableBlock => 'カスタムブロック';

  @override
  String get timetableInProgress => '授業中';

  @override
  String get timetableEmptyWeek => '今週は授業がありません。空いているマスをタップすると予定を追加できます。';

  @override
  String get timetableDayFree => '予定はありません。空いているマスをタップするとブロックを追加できます。';

  @override
  String get timetableGestureTip =>
      '曜日をタップするとその日にフォーカスします。空いているマスをタップするとブロックを追加でき、長押ししてドラッグすると複数コマを選べます。';

  @override
  String get timetableDisplay => '表示';

  @override
  String get settingsDisplay => '表示';

  @override
  String get timetableAlwaysShowWeekend => '週末を常に表示';

  @override
  String get timetableAlwaysShowWeekendHint => 'オフのときは、予定のない週末を折りたたみます。';

  @override
  String get timetableShowOtherWeeks => '他の週の授業を表示';

  @override
  String get timetableShowOtherWeeksHint => '空いているマスに薄く表示します。';

  @override
  String get timetableShowSectionTimes => '授業時間を表示';

  @override
  String get timetableFocusToday => '開いたときに今日にフォーカス';

  @override
  String get timetableMemos => 'ブロックとメモ';

  @override
  String get timetableNoMemos => 'ブロックやメモはまだありません。サークル活動や自習、リマインダーを追加できます。';

  @override
  String get timetableAddBlock => 'ブロックを追加';

  @override
  String get timetableEditBlock => 'ブロックを編集';

  @override
  String get timetableBlockTitle => 'タイトル';

  @override
  String get timetableBlockTitleHint => 'サークルの集まり';

  @override
  String get timetableBlockPlace => '場所';

  @override
  String get timetableBlockPlaceHint => '図書館3階';

  @override
  String get timetableBlockNote => 'メモ';

  @override
  String get timetableBlockDays => '曜日';

  @override
  String get timetableBlockStart => '開始コマ';

  @override
  String get timetableBlockEnd => '終了コマ';

  @override
  String timetableWeeksOnly(int week) {
    return '第$week週のみ';
  }

  @override
  String get timetableWeeksEvery => '毎週';

  @override
  String get timetableWeeksOdd => '奇数週';

  @override
  String get timetableWeeksEven => '偶数週';

  @override
  String get timetableBlockColor => '色';

  @override
  String timetableColorN(int number) {
    return '色 $number';
  }

  @override
  String get timetableSaveBlock => '保存';

  @override
  String get timetableDeleteBlock => 'ブロックを削除';

  @override
  String get timetableDeleteNote => 'メモを削除';

  @override
  String timetableCredits(String credits) {
    return '$credits 単位';
  }

  @override
  String get timetableCourseNote => '毎週のメモ';

  @override
  String get timetableCourseNoteHint => '電卓を持参';

  @override
  String timetableWeekNote(int week) {
    return '第$week週のメモ';
  }

  @override
  String get timetableWeekNoteHint => '小テスト、課題提出';

  @override
  String get timetableNotesLocal => 'メモはこの端末にのみ保存されます。';

  @override
  String get timetableNotesSaved => 'この端末に保存しました。';

  @override
  String get timetableNotesUnsaved => 'この端末に保存できません。メモを編集すると再試行します。';

  @override
  String get timetableWidgets => 'ホーム画面ウィジェット';

  @override
  String get timetableWidgetNext => '次の授業';

  @override
  String get timetableWidgetNextHint => '次の授業と時間・教室';

  @override
  String get timetableWidgetToday => '今日の授業';

  @override
  String get timetableWidgetTodayHint => '今日の授業を一覧表示';

  @override
  String get timetableWidgetTimeline => '授業タイムライン';

  @override
  String get timetableWidgetTimelineHint => '今日の授業を時間軸で表示';

  @override
  String get timetableWidgetAdd => '追加';

  @override
  String timetableWidgetAddNamed(String name) {
    return '「$name」ウィジェットを追加';
  }

  @override
  String get timetableWidgetRequested => 'システムのダイアログで確認すると、ウィジェットが配置されます。';

  @override
  String get timetableWidgetManual =>
      'ウィジェットを追加するには、ホーム画面の空いている場所を長押しし、「ウィジェット」を開いて YourTJ を選びます。';

  @override
  String get timetableWidgetIosSteps =>
      'ウィジェットを追加するには、ホーム画面の空いている場所を長押しして＋をタップし、YourTJ を検索してサイズを選びます。';

  @override
  String get timetableCalendarSection => '授業カレンダー';

  @override
  String get timetableMore => 'その他';

  @override
  String get timetableMemosNone => 'ブロックやメモはまだありません';

  @override
  String timetableMemoSummary(int blocks, int notes) {
    return 'ブロック $blocks 件 · メモ $notes 件';
  }

  @override
  String get timetableMemosIntro => 'ブロックとメモはこの端末にだけ保存されます。授業をタップするとメモを書けます。';

  @override
  String get timetableBlocksHeading => 'ブロック';

  @override
  String get timetableNotesHeading => '授業メモ';

  @override
  String get timetableWidgetsHint => '次の授業や今日の授業をホーム画面に置けます。';

  @override
  String get timetableExportHint => '.ics ファイルとして保存し、カレンダーアプリに取り込めます。';

  @override
  String get timetableBlockWhen => '日時';

  @override
  String get timetableAddNote => 'メモを追加';

  @override
  String timetableWeeksRange(String range) {
    return '第$range週';
  }

  @override
  String get timetableListSeparator => '、';

  @override
  String get timetableConfirmDelete => 'もう一度タップで削除';

  @override
  String get profileMutualFollowing => '相互フォロー';

  @override
  String get homeFeedSwitchToList => 'リスト表示に切り替え';

  @override
  String get homeFeedSwitchToCard => 'カード表示に切り替え';

  @override
  String get profileStreamManage => '管理';

  @override
  String get searchFilterInCatalog => '講義一覧で絞り込む';

  @override
  String get profileEditAddCover => 'カバーを追加';

  @override
  String get profileEditAddSocialLinks => 'SNS リンクを追加';

  @override
  String get profileEditAddWebsite => 'ウェブサイトを追加';

  @override
  String get profileEditBasics => '基本情報';

  @override
  String get profileEditBioHint => '自己紹介を入力';

  @override
  String get profileEditChangeAvatar => 'アバターを変更';

  @override
  String get profileEditChangeCover => 'カバーを変更';

  @override
  String get profileEditDisplay => '表示';

  @override
  String get profileEditDone => '完了';

  @override
  String get profileEditFromPhotos => '写真から選ぶ';

  @override
  String get profileEditLinks => 'リンク';

  @override
  String get profileEditNicknameHint => '表示名を入力';

  @override
  String get profileEditSignatureHint => 'ひとことを追加';

  @override
  String get profileEditSocialHint => 'ユーザー名または HTTPS リンク';

  @override
  String get profileEditTakePhoto => '写真を撮る';

  @override
  String get profileEditWebsiteUrl => 'サイト URL';

  @override
  String get profileLanguageHint => '公開プロフィールの言語です。アプリの言語とは別に設定します。';

  @override
  String profileEditBadgeSummary(String name, int count) {
    return '着用：$name · $count 個を表示';
  }

  @override
  String get contentMineTitle => '自分のコンテンツ';

  @override
  String get settingsManageBadges => 'バッジを管理';

  @override
  String get campusSettings => 'キャンパス設定';

  @override
  String get scheduleStatusHelp => 'プランの状態とヘルプ';

  @override
  String get courseAddToPlanner => '履修プランナーに追加';

  @override
  String get coursePlannerSelectTerm =>
      '同じ学期と専攻を選択してからクラスを確認してください。既存プランは自動変更されません。';

  @override
  String get coursePlannerUnavailable =>
      'この学期のクラスは利用できません。講義詳細から別の開講記録を選択してください。';

  @override
  String get coursePlannerCalendarsFailed =>
      '学期一覧の読み込みに失敗しました。ネットワークを確認して再試行してください。';

  @override
  String get authCheckEmailVerification => 'メール確認の状態を確認';

  @override
  String get authWriteRecoveryHint => '入力内容は残ります。確認後に戻り、手動で続けてください。';

  @override
  String get activationStatusRefresh => '状態を更新';

  @override
  String scheduleSearchNoMatch(String query) {
    return '「$query」に一致する授業名はありません';
  }

  @override
  String get scheduleNoOptional => 'この学期の選択科目は返されませんでした';

  @override
  String get scheduleMajorSearchHint => '専攻名またはコードを検索';

  @override
  String get chatMessagePolicyLabel => '新しい会話を開始できる人';

  @override
  String get activationStatusMailUnavailable => 'メールを利用できません。後で更新してください';

  @override
  String get activationStatusMissingEmail => '先にアカウント設定でメールを追加してください';

  @override
  String get chatMessagePolicyTitle => '私信の許可';

  @override
  String get campusTimetableNotConnected => '同済大学の本人認証が未接続です';

  @override
  String scheduleSearchScope(String term) {
    return '授業名の検索範囲：$term';
  }

  @override
  String get scheduleConfigureScope => '履修範囲を設定';

  @override
  String get chatMessagePolicySaved => 'メッセージの権限をアカウントに保存しました';

  @override
  String scheduleChangeMajorBody(
    int planCount,
    int courseCount,
    int eventCount,
  ) {
    return '専攻を変更すると、$planCount 件の計画にある $courseCount 科目と $eventCount 件の予定が消去されます。キャンセルすると元の設定と計画を保持します。';
  }

  @override
  String get activationStatusDailyLimit => '本日の上限に達しました。明日お試しください';

  @override
  String get activationStatusDisabled => 'メール確認は現在無効です';

  @override
  String get authVerificationPendingHint =>
      '受信メールのリンクで認証し、このページを更新してください。届かない場合は再送またはアドレスを変更できます。認証前は一部の操作が利用できません。';

  @override
  String get scheduleChangeMajorUpdated => '計画の内容が更新されました。専攻を選び直してください。';

  @override
  String activationStatusCooldown(int seconds) {
    return '$seconds 秒後に再送できます';
  }

  @override
  String get authVerificationPending => 'メールアドレスの認証待ち';

  @override
  String get activationStatusFrozen => 'このアカウントでは再送できません';

  @override
  String get authRegistrationUnavailable => '現在登録できません。しばらくしてからお試しください。';

  @override
  String get imageViewerThumbnails => '画像のサムネイル';

  @override
  String activationStatusTarget(String email) {
    return '送信先：$email';
  }

  @override
  String activationStatusRemaining(int count, int limit) {
    return '本日の再送可能回数：$count / $limit';
  }

  @override
  String get chatMessagePolicyNobody => '新しい私信を受け付けない';

  @override
  String scheduleCourseScope(String scope) {
    return '現在の範囲：$scope';
  }

  @override
  String get activationStatusVerified => 'メールは確認済みです。再送は不要です';

  @override
  String get authCheckSignupAvailability => '登録状況を再確認';

  @override
  String scheduleSetupMissing(String fields) {
    return '$fields を選択してから科目や授業クラスを探してください。';
  }

  @override
  String get imageViewerOriginalSize => '元のサイズ';

  @override
  String get imageViewerFitPreview => '画面に合わせる';

  @override
  String get scheduleChangeMajorConfirm => '変更して消去';

  @override
  String get campusTimetableConnectBody =>
      '本人認証を接続すると、大学から提供される個人の時間割を表示できます。接続しなくても、科目一覧と時間割シミュレーターを利用できます。';

  @override
  String get chatMessagePolicyHint =>
      '実際のメッセージがある会話は継続できます。空の会話は対象外です。ボットにも同じ設定が適用され、ブロックが優先されます。';

  @override
  String get scheduleSearchReady => '授業名を入力して検索';

  @override
  String get scheduleNoCompulsory => 'この範囲の必修科目は返されませんでした';

  @override
  String get scheduleMajorNoMatch => '一致する専攻はありません';

  @override
  String get scheduleChangeMajorTitle => '専攻を変更して計画を消去しますか？';

  @override
  String get scheduleEmptyCourseHint => '履修範囲を変更するか、授業名で検索してください。';

  @override
  String get scheduleSetupTitle => '先に履修範囲を設定してください';

  @override
  String get scheduleConfigChangeTitle => '時間割の設定を切り替えますか？';

  @override
  String scheduleConfigChangeBody(
    int planCount,
    int courseCount,
    int eventCount,
  ) {
    return 'すべてのプランの科目と予定を空にします。内容のある $planCount 件のプランに、科目 $courseCount 件と予定 $eventCount 件があります。プラン名は残ります。';
  }

  @override
  String scheduleConfigChangePlan(
    String name,
    int courseCount,
    int eventCount,
  ) {
    return '$name：科目 $courseCount 件、予定 $eventCount 件';
  }

  @override
  String get scheduleConfigChangeSync => '同期済みのプランでは、内容の消去も他の端末に同期されます。';

  @override
  String get scheduleConfigChangeConfirm => 'プランを空にして切り替える';

  @override
  String get scheduleConfigChangeUpdated => 'プランが変更されました。再度選択して影響を確認してください。';

  @override
  String get unreadStyleTitle => '未読の表示';

  @override
  String get unreadStyleNumbers => '未読件数を表示';

  @override
  String get unreadStyleHint =>
      'オフにすると点のみを表示します。このアカウントの Web と App で同期し、既読状態やプッシュ通知は変更しません。';

  @override
  String get unreadStyleSaving => '表示方法を保存中…';

  @override
  String get previewBuildPending =>
      '新しい dev ビルドを作成中です。この端末では現在のビルドが最新の利用可能な開発版です。';

  @override
  String get unreadBadgeCategoriesTitle => 'バッジに含める通知';

  @override
  String get unreadBadgeCategoriesHint =>
      '選択した種類のみ通知バッジに含めます。直接 @ を含む返信は「メンション」に分類されます。既読状態、プッシュ通知、個別メッセージのバッジは変わりません。';

  @override
  String get settingsCommentView => 'コメント表示';

  @override
  String get settingsCommentViewTreeDesc => '各コメントの下に返信をまとめて表示';

  @override
  String get settingsCommentViewFlatDesc => '返信を引用付きで時系列に並べて表示';

  @override
  String get commentViewTree => 'ツリー';

  @override
  String get commentViewFlat => 'フラット';

  @override
  String get commentAuthorOp => '投稿者';

  @override
  String commentTreeReplyTo(String name) {
    return '$nameへ返信';
  }

  @override
  String commentTreeExpandReplies(int count) {
    return '$count 件の返信を表示';
  }

  @override
  String get commentTreeCollapseReplies => '折りたたむ';

  @override
  String get settingsLiquidGlassLayoutTitle => 'Liquid Glass と大画面レイアウト';

  @override
  String get settingsGlassClarityTitle => 'ガラスの透明度';

  @override
  String get settingsGlassClarityClear => 'クリア';

  @override
  String get settingsGlassClarityBalanced => '標準';

  @override
  String get settingsGlassClarityFrosted => 'すりガラス';

  @override
  String get settingsGlassClarityOff => 'オフ';

  @override
  String get settingsGlassClarityClearDesc => '高い透明感とエッジ屈折で浮遊感を際立たせます。';

  @override
  String get settingsGlassClarityBalancedDesc =>
      '推奨デフォルト。質感と高密度テキストの視認性を両立します。';

  @override
  String get settingsGlassClarityFrostedDesc => '屈折を抑えて拡散を強め、長文の閲覧と省電力に適します。';

  @override
  String get settingsGlassClarityOffDesc =>
      'リアルタイムぼかしと屈折を無効にし、高コントラストの不透明表示にします。';

  @override
  String settingsGlassTierLabel(String tier) {
    return '現在の光学ティア：$tier';
  }

  @override
  String get settingsGlassTierADesc => 'Tier A · フル光学屈折';

  @override
  String get settingsGlassTierBDesc => 'Tier B · 高精細光学フロスト';

  @override
  String get settingsGlassTierCDesc => 'Tier C · 高コントラスト不透明';

  @override
  String settingsGlassSystemOverrideNotice(String reasons) {
    return 'システム優先制御が有効です（$reasons）。アクセシビリティまたは温度・省電力設定に合わせて自動調整されています。';
  }

  @override
  String get settingsGlassOverrideTransparency => '透明度を下げる';

  @override
  String get settingsGlassOverrideHighContrast => 'コントラストを上げる';

  @override
  String get settingsGlassOverrideLowPower => '低電力モード';

  @override
  String get settingsGlassOverrideThermal => '温度制御';

  @override
  String get settingsGlassOverrideAssistive => '支援ナビゲーション';

  @override
  String get settingsRailEdgeTitle => '折りたたみ画面のサイドレール位置';

  @override
  String get settingsRailEdgeAuto => '自動';

  @override
  String get settingsRailEdgeTrailing => '右側';

  @override
  String get settingsRailEdgeLeading => '左側';

  @override
  String get settingsRailEdgeDesc =>
      '展開横画面で縦型サムレールを配置する端を選びます。「左側」は左手親指での操作に最適、「自動」は分割表示に合わせて自動反転します。';

  @override
  String get settingsGlassPreviewBadge => 'ライブプレビュー';

  @override
  String get settingsPasskeyBiometricHint =>
      'システム確認が表示されたら、Touch ID（サイドボタン含む）、Face ID、またはデバイスのパスコードで認証してください。';

  @override
  String get topicRepost => 'リポスト';

  @override
  String get topicUndoRepost => 'リポストを取り消す';

  @override
  String get topicQuote => '引用';

  @override
  String get topicReposted => 'リポスト済み';

  @override
  String get topicRepostedByYou => 'リポスト済み';

  @override
  String topicRepostedBy(String name) {
    return '$name さんがリポストしました';
  }

  @override
  String get topicQuoteUnavailable => 'この投稿は表示できません';

  @override
  String get topicQuoteRemove => '引用を削除';

  @override
  String get profileReposts => 'リポスト';

  @override
  String get profileEmptyReposts => 'リポストはまだありません';

  @override
  String notificationRepost(String actor) {
    return '$actor があなたの投稿をリポストしました';
  }

  @override
  String notificationRepostTopic(String actor, String topic) {
    return '$actor が「$topic」をリポストしました';
  }

  @override
  String notificationQuote(String actor) {
    return '$actor があなたの投稿を引用しました';
  }

  @override
  String notificationQuoteTopic(String actor, String topic) {
    return '$actor が「$topic」を引用しました';
  }
}
