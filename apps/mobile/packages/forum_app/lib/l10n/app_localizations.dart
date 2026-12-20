import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:intl/intl.dart' as intl;

import 'app_localizations_de.dart';
import 'app_localizations_en.dart';
import 'app_localizations_ja.dart';
import 'app_localizations_zh.dart';

// ignore_for_file: type=lint

/// Callers can lookup localized strings with an instance of AppLocalizations
/// returned by `AppLocalizations.of(context)`.
///
/// Applications need to include `AppLocalizations.delegate()` in their app's
/// `localizationDelegates` list, and the locales they support in the app's
/// `supportedLocales` list. For example:
///
/// ```dart
/// import 'l10n/app_localizations.dart';
///
/// return MaterialApp(
///   localizationsDelegates: AppLocalizations.localizationsDelegates,
///   supportedLocales: AppLocalizations.supportedLocales,
///   home: MyApplicationHome(),
/// );
/// ```
///
/// ## Update pubspec.yaml
///
/// Please make sure to update your pubspec.yaml to include the following
/// packages:
///
/// ```yaml
/// dependencies:
///   # Internationalization support.
///   flutter_localizations:
///     sdk: flutter
///   intl: any # Use the pinned version from flutter_localizations
///
///   # Rest of dependencies
/// ```
///
/// ## iOS Applications
///
/// iOS applications define key application metadata, including supported
/// locales, in an Info.plist file that is built into the application bundle.
/// To configure the locales supported by your app, you’ll need to edit this
/// file.
///
/// First, open your project’s ios/Runner.xcworkspace Xcode workspace file.
/// Then, in the Project Navigator, open the Info.plist file under the Runner
/// project’s Runner folder.
///
/// Next, select the Information Property List item, select Add Item from the
/// Editor menu, then select Localizations from the pop-up menu.
///
/// Select and expand the newly-created Localizations item then, for each
/// locale your application supports, add a new item and select the locale
/// you wish to add from the pop-up menu in the Value field. This list should
/// be consistent with the languages listed in the AppLocalizations.supportedLocales
/// property.
abstract class AppLocalizations {
  AppLocalizations(String locale)
    : localeName = intl.Intl.canonicalizedLocale(locale.toString());

  final String localeName;

  static AppLocalizations of(BuildContext context) {
    return Localizations.of<AppLocalizations>(context, AppLocalizations)!;
  }

  static const LocalizationsDelegate<AppLocalizations> delegate =
      _AppLocalizationsDelegate();

  /// A list of this localizations delegate along with the default localizations
  /// delegates.
  ///
  /// Returns a list of localizations delegates containing this delegate along with
  /// GlobalMaterialLocalizations.delegate, GlobalCupertinoLocalizations.delegate,
  /// and GlobalWidgetsLocalizations.delegate.
  ///
  /// Additional delegates can be added by appending to this list in
  /// MaterialApp. This list does not have to be used at all if a custom list
  /// of delegates is preferred or required.
  static const List<LocalizationsDelegate<dynamic>> localizationsDelegates =
      <LocalizationsDelegate<dynamic>>[
        delegate,
        GlobalMaterialLocalizations.delegate,
        GlobalCupertinoLocalizations.delegate,
        GlobalWidgetsLocalizations.delegate,
      ];

  /// A list of this localizations delegate's supported locales.
  static const List<Locale> supportedLocales = <Locale>[
    Locale('de'),
    Locale('en'),
    Locale('ja'),
    Locale('zh'),
  ];

  /// No description provided for @inboxMailBadge.
  ///
  /// In en, this message translates to:
  /// **'Badge'**
  String get inboxMailBadge;

  /// No description provided for @inboxMailRewards.
  ///
  /// In en, this message translates to:
  /// **'Enclosed rewards'**
  String get inboxMailRewards;

  /// No description provided for @inboxMailUnsupported.
  ///
  /// In en, this message translates to:
  /// **'This version cannot display this part of the message.'**
  String get inboxMailUnsupported;

  /// No description provided for @agentRepliesDisabled.
  ///
  /// In en, this message translates to:
  /// **'The author has turned off bot replies'**
  String get agentRepliesDisabled;

  /// No description provided for @agentRepliesHelp.
  ///
  /// In en, this message translates to:
  /// **'When off, this site\'s bot accounts can\'t reply here. Existing replies stay.'**
  String get agentRepliesHelp;

  /// No description provided for @campusCourseReviews.
  ///
  /// In en, this message translates to:
  /// **'Course reviews'**
  String get campusCourseReviews;

  /// No description provided for @myCourseReviewsTitle.
  ///
  /// In en, this message translates to:
  /// **'My course reviews'**
  String get myCourseReviewsTitle;

  /// No description provided for @myCourseReviewsEmpty.
  ///
  /// In en, this message translates to:
  /// **'No reviews yet. Explore the course catalog to get started.'**
  String get myCourseReviewsEmpty;

  /// No description provided for @myCourseReviewHidden.
  ///
  /// In en, this message translates to:
  /// **'This review is hidden. You can delete it here.'**
  String get myCourseReviewHidden;

  /// No description provided for @myCourseReviewUnavailable.
  ///
  /// In en, this message translates to:
  /// **'This course is unavailable. You can still manage your review.'**
  String get myCourseReviewUnavailable;

  /// No description provided for @myCourseReviewOpen.
  ///
  /// In en, this message translates to:
  /// **'View details'**
  String get myCourseReviewOpen;

  /// No description provided for @courseReviewNetworkError.
  ///
  /// In en, this message translates to:
  /// **'Could not connect. Check your connection and retry; your review has been kept.'**
  String get courseReviewNetworkError;

  /// No description provided for @courseReviewUnknownError.
  ///
  /// In en, this message translates to:
  /// **'Your review could not be saved. The server did not provide a specific reason; please retry later.'**
  String get courseReviewUnknownError;

  /// No description provided for @commonHideKeyboard.
  ///
  /// In en, this message translates to:
  /// **'Hide keyboard'**
  String get commonHideKeyboard;

  /// No description provided for @appTitle.
  ///
  /// In en, this message translates to:
  /// **'YourTJ'**
  String get appTitle;

  /// No description provided for @navHome.
  ///
  /// In en, this message translates to:
  /// **'Home'**
  String get navHome;

  /// No description provided for @navHomeCompact.
  ///
  /// In en, this message translates to:
  /// **'Home'**
  String get navHomeCompact;

  /// No description provided for @navNotificationsCompact.
  ///
  /// In en, this message translates to:
  /// **'Alerts'**
  String get navNotificationsCompact;

  /// No description provided for @navMessagesCompact.
  ///
  /// In en, this message translates to:
  /// **'Chats'**
  String get navMessagesCompact;

  /// No description provided for @navSearch.
  ///
  /// In en, this message translates to:
  /// **'Search'**
  String get navSearch;

  /// No description provided for @navPublish.
  ///
  /// In en, this message translates to:
  /// **'Publish'**
  String get navPublish;

  /// No description provided for @navMessages.
  ///
  /// In en, this message translates to:
  /// **'Direct messages'**
  String get navMessages;

  /// No description provided for @navProfile.
  ///
  /// In en, this message translates to:
  /// **'Me'**
  String get navProfile;

  /// No description provided for @commonCancel.
  ///
  /// In en, this message translates to:
  /// **'Cancel'**
  String get commonCancel;

  /// No description provided for @commonSave.
  ///
  /// In en, this message translates to:
  /// **'Save'**
  String get commonSave;

  /// Accessible label for opening an image in the feed gallery.
  ///
  /// In en, this message translates to:
  /// **'View image {index} of {count}'**
  String imageViewPosition(int index, int count);

  /// No description provided for @imageSave.
  ///
  /// In en, this message translates to:
  /// **'Save image'**
  String get imageSave;

  /// No description provided for @imageSaved.
  ///
  /// In en, this message translates to:
  /// **'Image saved'**
  String get imageSaved;

  /// No description provided for @imageSaveFailed.
  ///
  /// In en, this message translates to:
  /// **'Couldn’t save the image. Try again later.'**
  String get imageSaveFailed;

  /// No description provided for @imageUnavailable.
  ///
  /// In en, this message translates to:
  /// **'Can’t display this image'**
  String get imageUnavailable;

  /// No description provided for @imageUnavailableNetwork.
  ///
  /// In en, this message translates to:
  /// **'The network blocked this image. Try again later.'**
  String get imageUnavailableNetwork;

  /// No description provided for @imageUnavailableFormat.
  ///
  /// In en, this message translates to:
  /// **'Unsupported image format'**
  String get imageUnavailableFormat;

  /// No description provided for @imageRetry.
  ///
  /// In en, this message translates to:
  /// **'Retry'**
  String get imageRetry;

  /// No description provided for @imageOpenInBrowser.
  ///
  /// In en, this message translates to:
  /// **'Open in browser'**
  String get imageOpenInBrowser;

  /// No description provided for @imagePermissionDenied.
  ///
  /// In en, this message translates to:
  /// **'Photo access was denied. Enable it in system settings.'**
  String get imagePermissionDenied;

  /// No description provided for @announcementLabel.
  ///
  /// In en, this message translates to:
  /// **'Announcement'**
  String get announcementLabel;

  /// No description provided for @announcementCollapse.
  ///
  /// In en, this message translates to:
  /// **'Collapse announcement'**
  String get announcementCollapse;

  /// No description provided for @announcementCollapseAction.
  ///
  /// In en, this message translates to:
  /// **'Collapse'**
  String get announcementCollapseAction;

  /// No description provided for @announcementExpand.
  ///
  /// In en, this message translates to:
  /// **'Expand announcement'**
  String get announcementExpand;

  /// No description provided for @announcementItem.
  ///
  /// In en, this message translates to:
  /// **'Announcement {index}'**
  String announcementItem(int index);

  /// No description provided for @commonLoading.
  ///
  /// In en, this message translates to:
  /// **'Loading…'**
  String get commonLoading;

  /// No description provided for @tabPageLoading.
  ///
  /// In en, this message translates to:
  /// **'Loading, just a moment…'**
  String get tabPageLoading;

  /// No description provided for @commonLoadMore.
  ///
  /// In en, this message translates to:
  /// **'Load more'**
  String get commonLoadMore;

  /// No description provided for @commonRetry.
  ///
  /// In en, this message translates to:
  /// **'Retry'**
  String get commonRetry;

  /// No description provided for @commonClose.
  ///
  /// In en, this message translates to:
  /// **'Close'**
  String get commonClose;

  /// No description provided for @commonSend.
  ///
  /// In en, this message translates to:
  /// **'Send'**
  String get commonSend;

  /// No description provided for @commonSearch.
  ///
  /// In en, this message translates to:
  /// **'Search'**
  String get commonSearch;

  /// No description provided for @commonEdit.
  ///
  /// In en, this message translates to:
  /// **'Edit'**
  String get commonEdit;

  /// No description provided for @commonCurrent.
  ///
  /// In en, this message translates to:
  /// **'Current'**
  String get commonCurrent;

  /// No description provided for @commonEmpty.
  ///
  /// In en, this message translates to:
  /// **'Nothing here'**
  String get commonEmpty;

  /// No description provided for @commonBack.
  ///
  /// In en, this message translates to:
  /// **'Back'**
  String get commonBack;

  /// No description provided for @commonBackToTop.
  ///
  /// In en, this message translates to:
  /// **'Back to top'**
  String get commonBackToTop;

  /// No description provided for @commonUseLightTheme.
  ///
  /// In en, this message translates to:
  /// **'Use light theme'**
  String get commonUseLightTheme;

  /// No description provided for @commonUseDarkTheme.
  ///
  /// In en, this message translates to:
  /// **'Use dark theme'**
  String get commonUseDarkTheme;

  /// No description provided for @timeAgoJustNow.
  ///
  /// In en, this message translates to:
  /// **'just now'**
  String get timeAgoJustNow;

  /// No description provided for @timeAgoMinutes.
  ///
  /// In en, this message translates to:
  /// **'{count} min ago'**
  String timeAgoMinutes(int count);

  /// No description provided for @timeAgoHours.
  ///
  /// In en, this message translates to:
  /// **'{count} h ago'**
  String timeAgoHours(int count);

  /// No description provided for @timeAgoDays.
  ///
  /// In en, this message translates to:
  /// **'{count} d ago'**
  String timeAgoDays(int count);

  /// No description provided for @timeAgoWeeks.
  ///
  /// In en, this message translates to:
  /// **'{count} w ago'**
  String timeAgoWeeks(int count);

  /// No description provided for @timeAgoMonths.
  ///
  /// In en, this message translates to:
  /// **'{count} mo ago'**
  String timeAgoMonths(int count);

  /// No description provided for @timeAgoYears.
  ///
  /// In en, this message translates to:
  /// **'{count} y ago'**
  String timeAgoYears(int count);

  /// No description provided for @authLoginTitle.
  ///
  /// In en, this message translates to:
  /// **'Sign in'**
  String get authLoginTitle;

  /// No description provided for @authRegisterTitle.
  ///
  /// In en, this message translates to:
  /// **'Create account'**
  String get authRegisterTitle;

  /// No description provided for @authForgotTitle.
  ///
  /// In en, this message translates to:
  /// **'Reset password'**
  String get authForgotTitle;

  /// No description provided for @authContinueAfterLogin.
  ///
  /// In en, this message translates to:
  /// **'Sign in to continue where you left off.'**
  String get authContinueAfterLogin;

  /// No description provided for @authSignInMethods.
  ///
  /// In en, this message translates to:
  /// **'Other sign-in options'**
  String get authSignInMethods;

  /// No description provided for @authMoreSignInMethods.
  ///
  /// In en, this message translates to:
  /// **'Sign-in options'**
  String get authMoreSignInMethods;

  /// No description provided for @authLoginSubtitle.
  ///
  /// In en, this message translates to:
  /// **'Welcome back. Continue your discussions and writing.'**
  String get authLoginSubtitle;

  /// No description provided for @authRegisterSubtitle.
  ///
  /// In en, this message translates to:
  /// **'Create an account and join the campus conversation.'**
  String get authRegisterSubtitle;

  /// No description provided for @authForgotSubtitle.
  ///
  /// In en, this message translates to:
  /// **'Enter your email and we will send a reset link.'**
  String get authForgotSubtitle;

  /// No description provided for @authUsernameOrEmail.
  ///
  /// In en, this message translates to:
  /// **'Username or email'**
  String get authUsernameOrEmail;

  /// No description provided for @authRegistrationUsernameRules.
  ///
  /// In en, this message translates to:
  /// **'6–32 characters: English letters, digits, underscores (_) and hyphens (-).'**
  String get authRegistrationUsernameRules;

  /// No description provided for @authRegistrationPasswordRules.
  ///
  /// In en, this message translates to:
  /// **'6–64 characters, including an English letter (A–Z/a–z) and a digit (0–9). Other characters are allowed.'**
  String get authRegistrationPasswordRules;

  /// No description provided for @authUsername.
  ///
  /// In en, this message translates to:
  /// **'Username'**
  String get authUsername;

  /// No description provided for @authEmail.
  ///
  /// In en, this message translates to:
  /// **'Email'**
  String get authEmail;

  /// No description provided for @authPassword.
  ///
  /// In en, this message translates to:
  /// **'Password'**
  String get authPassword;

  /// No description provided for @authNewPassword.
  ///
  /// In en, this message translates to:
  /// **'New password'**
  String get authNewPassword;

  /// No description provided for @authConfirmPassword.
  ///
  /// In en, this message translates to:
  /// **'Confirm password'**
  String get authConfirmPassword;

  /// No description provided for @authShowPassword.
  ///
  /// In en, this message translates to:
  /// **'Show password'**
  String get authShowPassword;

  /// No description provided for @authHidePassword.
  ///
  /// In en, this message translates to:
  /// **'Hide password'**
  String get authHidePassword;

  /// No description provided for @authCaptcha.
  ///
  /// In en, this message translates to:
  /// **'Captcha'**
  String get authCaptcha;

  /// No description provided for @authForgotPassword.
  ///
  /// In en, this message translates to:
  /// **'Forgot password?'**
  String get authForgotPassword;

  /// No description provided for @authCreateAccount.
  ///
  /// In en, this message translates to:
  /// **'Create account'**
  String get authCreateAccount;

  /// No description provided for @authSendResetEmail.
  ///
  /// In en, this message translates to:
  /// **'Send reset email'**
  String get authSendResetEmail;

  /// No description provided for @authBackToLogin.
  ///
  /// In en, this message translates to:
  /// **'Back to login'**
  String get authBackToLogin;

  /// No description provided for @authTwoFactorTitle.
  ///
  /// In en, this message translates to:
  /// **'Two-factor authentication'**
  String get authTwoFactorTitle;

  /// No description provided for @authTwoFactorCode.
  ///
  /// In en, this message translates to:
  /// **'TOTP code'**
  String get authTwoFactorCode;

  /// No description provided for @authVerify.
  ///
  /// In en, this message translates to:
  /// **'Verify'**
  String get authVerify;

  /// No description provided for @authGetCode.
  ///
  /// In en, this message translates to:
  /// **'Get code'**
  String get authGetCode;

  /// No description provided for @authRefreshCaptcha.
  ///
  /// In en, this message translates to:
  /// **'Refresh captcha'**
  String get authRefreshCaptcha;

  /// No description provided for @authCaptchaRequired.
  ///
  /// In en, this message translates to:
  /// **'Please enter the captcha'**
  String get authCaptchaRequired;

  /// No description provided for @publishCaptchaExplanation.
  ///
  /// In en, this message translates to:
  /// **'The site may require a captcha for frequent posting by newer accounts. This check lifts as recent activity subsides or the account meets the site\'s age condition.'**
  String get publishCaptchaExplanation;

  /// No description provided for @authOidcLogin.
  ///
  /// In en, this message translates to:
  /// **'Sign in with yourtj'**
  String get authOidcLogin;

  /// No description provided for @authRegisterEmailVerify.
  ///
  /// In en, this message translates to:
  /// **'Account created. Check your inbox to verify your email. If no email arrives, resend it or change the address under Account security.'**
  String get authRegisterEmailVerify;

  /// No description provided for @authActivationRequired.
  ///
  /// In en, this message translates to:
  /// **'Please activate your account from your inbox first.'**
  String get authActivationRequired;

  /// No description provided for @authResendActivationEmail.
  ///
  /// In en, this message translates to:
  /// **'Resend verification email'**
  String get authResendActivationEmail;

  /// No description provided for @authRegisterSuccess.
  ///
  /// In en, this message translates to:
  /// **'Account created.'**
  String get authRegisterSuccess;

  /// No description provided for @authResetEmailSent.
  ///
  /// In en, this message translates to:
  /// **'Reset email sent, please check your inbox'**
  String get authResetEmailSent;

  /// No description provided for @authLoading.
  ///
  /// In en, this message translates to:
  /// **'Processing…'**
  String get authLoading;

  /// No description provided for @authCacheClearFailed.
  ///
  /// In en, this message translates to:
  /// **'Failed to clear the previous account\'s offline data. Please retry.'**
  String get authCacheClearFailed;

  /// No description provided for @authSessionSaveFailed.
  ///
  /// In en, this message translates to:
  /// **'Failed to save the new session securely. Please retry.'**
  String get authSessionSaveFailed;

  /// No description provided for @loginWelcome.
  ///
  /// In en, this message translates to:
  /// **'Welcome to YourTJ'**
  String get loginWelcome;

  /// No description provided for @loginModeLogin.
  ///
  /// In en, this message translates to:
  /// **'Sign in'**
  String get loginModeLogin;

  /// No description provided for @loginModeRegister.
  ///
  /// In en, this message translates to:
  /// **'Sign up'**
  String get loginModeRegister;

  /// No description provided for @loginModeForgot.
  ///
  /// In en, this message translates to:
  /// **'Forgot password'**
  String get loginModeForgot;

  /// No description provided for @publishTitle.
  ///
  /// In en, this message translates to:
  /// **'Publish topic'**
  String get publishTitle;

  /// No description provided for @publishEditTitle.
  ///
  /// In en, this message translates to:
  /// **'Edit topic'**
  String get publishEditTitle;

  /// No description provided for @publishPublish.
  ///
  /// In en, this message translates to:
  /// **'Publish'**
  String get publishPublish;

  /// No description provided for @publishSaveDraft.
  ///
  /// In en, this message translates to:
  /// **'Save draft'**
  String get publishSaveDraft;

  /// No description provided for @publishTitleField.
  ///
  /// In en, this message translates to:
  /// **'Title'**
  String get publishTitleField;

  /// No description provided for @publishAddTitle.
  ///
  /// In en, this message translates to:
  /// **'Add title'**
  String get publishAddTitle;

  /// No description provided for @publishTitleHint.
  ///
  /// In en, this message translates to:
  /// **'Enter title (5-100 chars)'**
  String get publishTitleHint;

  /// No description provided for @publishBodyPlaceholder.
  ///
  /// In en, this message translates to:
  /// **'Content…'**
  String get publishBodyPlaceholder;

  /// No description provided for @publishTitleRequired.
  ///
  /// In en, this message translates to:
  /// **'Title is required'**
  String get publishTitleRequired;

  /// No description provided for @publishContentRequired.
  ///
  /// In en, this message translates to:
  /// **'Content is required'**
  String get publishContentRequired;

  /// No description provided for @publishSuccess.
  ///
  /// In en, this message translates to:
  /// **'Published successfully'**
  String get publishSuccess;

  /// No description provided for @publishSavedDraft.
  ///
  /// In en, this message translates to:
  /// **'Saved as draft'**
  String get publishSavedDraft;

  /// No description provided for @publishFailed.
  ///
  /// In en, this message translates to:
  /// **'Publish failed: {error}'**
  String publishFailed(String error);

  /// No description provided for @publishImageFailed.
  ///
  /// In en, this message translates to:
  /// **'Image upload failed: {error}'**
  String publishImageFailed(String error);

  /// No description provided for @composePreview.
  ///
  /// In en, this message translates to:
  /// **'Preview'**
  String get composePreview;

  /// No description provided for @composeEdit.
  ///
  /// In en, this message translates to:
  /// **'Edit'**
  String get composeEdit;

  /// No description provided for @publishBodyField.
  ///
  /// In en, this message translates to:
  /// **'Body'**
  String get publishBodyField;

  /// No description provided for @publishCategoryRequired.
  ///
  /// In en, this message translates to:
  /// **'Select at least one category'**
  String get publishCategoryRequired;

  /// No description provided for @publishPreviewEmpty.
  ///
  /// In en, this message translates to:
  /// **'Start writing to see the formatted preview here'**
  String get publishPreviewEmpty;

  /// No description provided for @publishLoadFailed.
  ///
  /// In en, this message translates to:
  /// **'Failed to load editor data: {error}'**
  String publishLoadFailed(String error);

  /// No description provided for @publishToolBold.
  ///
  /// In en, this message translates to:
  /// **'Bold'**
  String get publishToolBold;

  /// No description provided for @publishToolItalic.
  ///
  /// In en, this message translates to:
  /// **'Italic'**
  String get publishToolItalic;

  /// No description provided for @publishToolStrike.
  ///
  /// In en, this message translates to:
  /// **'Strikethrough'**
  String get publishToolStrike;

  /// No description provided for @publishToolQuote.
  ///
  /// In en, this message translates to:
  /// **'Quote'**
  String get publishToolQuote;

  /// No description provided for @publishToolCode.
  ///
  /// In en, this message translates to:
  /// **'Inline code'**
  String get publishToolCode;

  /// No description provided for @publishToolBulletList.
  ///
  /// In en, this message translates to:
  /// **'Bulleted list'**
  String get publishToolBulletList;

  /// No description provided for @publishToolOrderedList.
  ///
  /// In en, this message translates to:
  /// **'Numbered list'**
  String get publishToolOrderedList;

  /// No description provided for @publishToolImage.
  ///
  /// In en, this message translates to:
  /// **'Add image'**
  String get publishToolImage;

  /// No description provided for @publishRemoveImage.
  ///
  /// In en, this message translates to:
  /// **'Remove image'**
  String get publishRemoveImage;

  /// No description provided for @topicReplyTarget.
  ///
  /// In en, this message translates to:
  /// **'Replying to {name}'**
  String topicReplyTarget(String name);

  /// No description provided for @topicTitle.
  ///
  /// In en, this message translates to:
  /// **'Topic'**
  String get topicTitle;

  /// No description provided for @topicSelectionPrompt.
  ///
  /// In en, this message translates to:
  /// **'Select a topic to read the post and replies.'**
  String get topicSelectionPrompt;

  /// No description provided for @topicReply.
  ///
  /// In en, this message translates to:
  /// **'Reply'**
  String get topicReply;

  /// No description provided for @topicReplySuccess.
  ///
  /// In en, this message translates to:
  /// **'Reply posted'**
  String get topicReplySuccess;

  /// No description provided for @topicReplyFailed.
  ///
  /// In en, this message translates to:
  /// **'Reply failed: {error}'**
  String topicReplyFailed(String error);

  /// No description provided for @topicReplyHint.
  ///
  /// In en, this message translates to:
  /// **'Write a comment…'**
  String get topicReplyHint;

  /// No description provided for @topicReplyTargetUnavailable.
  ///
  /// In en, this message translates to:
  /// **'The original reply is unavailable'**
  String get topicReplyTargetUnavailable;

  /// No description provided for @topicReplying.
  ///
  /// In en, this message translates to:
  /// **'Replying… (tap to cancel)'**
  String get topicReplying;

  /// No description provided for @topicReport.
  ///
  /// In en, this message translates to:
  /// **'Report post'**
  String get topicReport;

  /// No description provided for @topicReportHint.
  ///
  /// In en, this message translates to:
  /// **'Describe the reason'**
  String get topicReportHint;

  /// No description provided for @topicReportSubmit.
  ///
  /// In en, this message translates to:
  /// **'Submit'**
  String get topicReportSubmit;

  /// No description provided for @topicReportSubmitted.
  ///
  /// In en, this message translates to:
  /// **'Report submitted'**
  String get topicReportSubmitted;

  /// No description provided for @topicReportFailed.
  ///
  /// In en, this message translates to:
  /// **'Report failed: {error}'**
  String topicReportFailed(String error);

  /// No description provided for @topicWatch.
  ///
  /// In en, this message translates to:
  /// **'Watch topic replies'**
  String get topicWatch;

  /// No description provided for @topicUnwatch.
  ///
  /// In en, this message translates to:
  /// **'Stop watching topic replies'**
  String get topicUnwatch;

  /// No description provided for @topicReplies.
  ///
  /// In en, this message translates to:
  /// **'{count} replies'**
  String topicReplies(int count);

  /// No description provided for @topicNoTitle.
  ///
  /// In en, this message translates to:
  /// **'Untitled'**
  String get topicNoTitle;

  /// No description provided for @profileTitle.
  ///
  /// In en, this message translates to:
  /// **'Profile'**
  String get profileTitle;

  /// No description provided for @profileFollow.
  ///
  /// In en, this message translates to:
  /// **'Follow'**
  String get profileFollow;

  /// No description provided for @profileFollowing.
  ///
  /// In en, this message translates to:
  /// **'Following'**
  String get profileFollowing;

  /// No description provided for @profileTopics.
  ///
  /// In en, this message translates to:
  /// **'Topics'**
  String get profileTopics;

  /// No description provided for @profilePosts.
  ///
  /// In en, this message translates to:
  /// **'Posts'**
  String get profilePosts;

  /// No description provided for @profileReplies.
  ///
  /// In en, this message translates to:
  /// **'Replies'**
  String get profileReplies;

  /// No description provided for @profileLikedPosts.
  ///
  /// In en, this message translates to:
  /// **'Likes'**
  String get profileLikedPosts;

  /// No description provided for @profileLikes.
  ///
  /// In en, this message translates to:
  /// **'Likes'**
  String get profileLikes;

  /// No description provided for @profileFollowers.
  ///
  /// In en, this message translates to:
  /// **'Followers'**
  String get profileFollowers;

  /// No description provided for @profileFollowingCount.
  ///
  /// In en, this message translates to:
  /// **'Following'**
  String get profileFollowingCount;

  /// No description provided for @profileBadges.
  ///
  /// In en, this message translates to:
  /// **'Badges'**
  String get profileBadges;

  /// No description provided for @profileNoBadges.
  ///
  /// In en, this message translates to:
  /// **'No badges'**
  String get profileNoBadges;

  /// No description provided for @profileEmptyActivity.
  ///
  /// In en, this message translates to:
  /// **'No activity yet'**
  String get profileEmptyActivity;

  /// No description provided for @profileEmptyTopics.
  ///
  /// In en, this message translates to:
  /// **'No topics yet'**
  String get profileEmptyTopics;

  /// No description provided for @profileEmptyReplies.
  ///
  /// In en, this message translates to:
  /// **'No replies yet'**
  String get profileEmptyReplies;

  /// No description provided for @profileEmptyLikes.
  ///
  /// In en, this message translates to:
  /// **'No likes yet'**
  String get profileEmptyLikes;

  /// No description provided for @profileEmptyBookmarks.
  ///
  /// In en, this message translates to:
  /// **'No bookmarks yet'**
  String get profileEmptyBookmarks;

  /// No description provided for @profileEmptyFollowing.
  ///
  /// In en, this message translates to:
  /// **'Not following anyone'**
  String get profileEmptyFollowing;

  /// No description provided for @profileEmptyFollowers.
  ///
  /// In en, this message translates to:
  /// **'No followers yet'**
  String get profileEmptyFollowers;

  /// No description provided for @profileNotLoggedIn.
  ///
  /// In en, this message translates to:
  /// **'Not signed in'**
  String get profileNotLoggedIn;

  /// No description provided for @messagesTitle.
  ///
  /// In en, this message translates to:
  /// **'Direct messages'**
  String get messagesTitle;

  /// No description provided for @messagesEmpty.
  ///
  /// In en, this message translates to:
  /// **'No conversations yet'**
  String get messagesEmpty;

  /// No description provided for @messagesEmptyDescription.
  ///
  /// In en, this message translates to:
  /// **'Start a conversation with someone from the community.'**
  String get messagesEmptyDescription;

  /// No description provided for @messagesSearchConversations.
  ///
  /// In en, this message translates to:
  /// **'Search conversations'**
  String get messagesSearchConversations;

  /// No description provided for @messagesConversation.
  ///
  /// In en, this message translates to:
  /// **'Private conversation'**
  String get messagesConversation;

  /// Screen-reader label for the peer avatar control that opens a user profile from a private conversation.
  ///
  /// In en, this message translates to:
  /// **'View the profile of {name}'**
  String messagesViewProfile(String name);

  /// No description provided for @messagesStartChat.
  ///
  /// In en, this message translates to:
  /// **'Start a conversation'**
  String get messagesStartChat;

  /// No description provided for @messagesFirstMessageTo.
  ///
  /// In en, this message translates to:
  /// **'Send the first message to {user}.'**
  String messagesFirstMessageTo(String user);

  /// No description provided for @messagesNoMessagesYet.
  ///
  /// In en, this message translates to:
  /// **'No messages yet'**
  String get messagesNoMessagesYet;

  /// No description provided for @messagesEmptyDetail.
  ///
  /// In en, this message translates to:
  /// **'No messages yet, say hi!'**
  String get messagesEmptyDetail;

  /// No description provided for @messagesImage.
  ///
  /// In en, this message translates to:
  /// **'Image'**
  String get messagesImage;

  /// No description provided for @messagesAttachments.
  ///
  /// In en, this message translates to:
  /// **'Attachments'**
  String get messagesAttachments;

  /// No description provided for @messagesInputHint.
  ///
  /// In en, this message translates to:
  /// **'Type a message…'**
  String get messagesInputHint;

  /// No description provided for @messagesEmoji.
  ///
  /// In en, this message translates to:
  /// **'Emoji'**
  String get messagesEmoji;

  /// No description provided for @messagesKeyboard.
  ///
  /// In en, this message translates to:
  /// **'Keyboard'**
  String get messagesKeyboard;

  /// No description provided for @messagesCopyAll.
  ///
  /// In en, this message translates to:
  /// **'Copy entire message'**
  String get messagesCopyAll;

  /// No description provided for @messagesSendFailed.
  ///
  /// In en, this message translates to:
  /// **'Send failed: {error}'**
  String messagesSendFailed(String error);

  /// No description provided for @notificationsTitle.
  ///
  /// In en, this message translates to:
  /// **'Notifications'**
  String get notificationsTitle;

  /// No description provided for @notificationsEmpty.
  ///
  /// In en, this message translates to:
  /// **'No notifications'**
  String get notificationsEmpty;

  /// No description provided for @notificationsMarkAllRead.
  ///
  /// In en, this message translates to:
  /// **'Mark all read'**
  String get notificationsMarkAllRead;

  /// No description provided for @notificationsAll.
  ///
  /// In en, this message translates to:
  /// **'All'**
  String get notificationsAll;

  /// No description provided for @notificationsUnread.
  ///
  /// In en, this message translates to:
  /// **'Unread'**
  String get notificationsUnread;

  /// No description provided for @searchHint.
  ///
  /// In en, this message translates to:
  /// **'Search topics, users, categories…'**
  String get searchHint;

  /// No description provided for @searchUnavailable.
  ///
  /// In en, this message translates to:
  /// **'Search unavailable'**
  String get searchUnavailable;

  /// No description provided for @searchResultCount.
  ///
  /// In en, this message translates to:
  /// **'{shown} shown · {total} matches'**
  String searchResultCount(int shown, int total);

  /// No description provided for @searchAll.
  ///
  /// In en, this message translates to:
  /// **'All'**
  String get searchAll;

  /// No description provided for @searchTopics.
  ///
  /// In en, this message translates to:
  /// **'Topics'**
  String get searchTopics;

  /// No description provided for @searchUsers.
  ///
  /// In en, this message translates to:
  /// **'Users'**
  String get searchUsers;

  /// No description provided for @searchCategories.
  ///
  /// In en, this message translates to:
  /// **'Categories'**
  String get searchCategories;

  /// No description provided for @categoryTitle.
  ///
  /// In en, this message translates to:
  /// **'Category'**
  String get categoryTitle;

  /// No description provided for @settingsTitle.
  ///
  /// In en, this message translates to:
  /// **'Settings'**
  String get settingsTitle;

  /// No description provided for @settingsTabProfile.
  ///
  /// In en, this message translates to:
  /// **'Profile'**
  String get settingsTabProfile;

  /// No description provided for @settingsTabAccount.
  ///
  /// In en, this message translates to:
  /// **'Account & security'**
  String get settingsTabAccount;

  /// No description provided for @settingsTabPrivacy.
  ///
  /// In en, this message translates to:
  /// **'Privacy'**
  String get settingsTabPrivacy;

  /// No description provided for @settingsTabBinding.
  ///
  /// In en, this message translates to:
  /// **'Bindings'**
  String get settingsTabBinding;

  /// No description provided for @settingsTabSecurity.
  ///
  /// In en, this message translates to:
  /// **'Security'**
  String get settingsTabSecurity;

  /// No description provided for @settingsSectionProfile.
  ///
  /// In en, this message translates to:
  /// **'Personal info'**
  String get settingsSectionProfile;

  /// No description provided for @settingsNickname.
  ///
  /// In en, this message translates to:
  /// **'Nickname'**
  String get settingsNickname;

  /// No description provided for @settingsNicknameEdit.
  ///
  /// In en, this message translates to:
  /// **'Edit display nickname'**
  String get settingsNicknameEdit;

  /// No description provided for @settingsBio.
  ///
  /// In en, this message translates to:
  /// **'Bio'**
  String get settingsBio;

  /// No description provided for @settingsBioEdit.
  ///
  /// In en, this message translates to:
  /// **'Edit your bio'**
  String get settingsBioEdit;

  /// No description provided for @settingsAvatar.
  ///
  /// In en, this message translates to:
  /// **'Avatar'**
  String get settingsAvatar;

  /// No description provided for @settingsAvatarUpload.
  ///
  /// In en, this message translates to:
  /// **'Choose and crop a profile photo'**
  String get settingsAvatarUpload;

  /// No description provided for @settingsAvatarUploading.
  ///
  /// In en, this message translates to:
  /// **'Uploading…'**
  String get settingsAvatarUploading;

  /// No description provided for @settingsAvatarUploadFailed.
  ///
  /// In en, this message translates to:
  /// **'Avatar upload failed: {error}'**
  String settingsAvatarUploadFailed(String error);

  /// No description provided for @settingsEmail.
  ///
  /// In en, this message translates to:
  /// **'Email'**
  String get settingsEmail;

  /// No description provided for @settingsEmailEdit.
  ///
  /// In en, this message translates to:
  /// **'Change bound email'**
  String get settingsEmailEdit;

  /// No description provided for @settingsEmailUpdated.
  ///
  /// In en, this message translates to:
  /// **'Email updated, please verify'**
  String get settingsEmailUpdated;

  /// No description provided for @settingsEmailOAuthReauthRequired.
  ///
  /// In en, this message translates to:
  /// **'The password could not be verified for this OAuth-linked account. Re-authenticate with your provider or contact an administrator.'**
  String get settingsEmailOAuthReauthRequired;

  /// No description provided for @settingsEmailFailed.
  ///
  /// In en, this message translates to:
  /// **'Email update failed: {error}'**
  String settingsEmailFailed(String error);

  /// No description provided for @settingsNewEmail.
  ///
  /// In en, this message translates to:
  /// **'New email'**
  String get settingsNewEmail;

  /// No description provided for @settingsChangePassword.
  ///
  /// In en, this message translates to:
  /// **'Change password'**
  String get settingsChangePassword;

  /// No description provided for @settingsChangePasswordSub.
  ///
  /// In en, this message translates to:
  /// **'Change login password'**
  String get settingsChangePasswordSub;

  /// No description provided for @settingsCurrentPassword.
  ///
  /// In en, this message translates to:
  /// **'Current password'**
  String get settingsCurrentPassword;

  /// No description provided for @settingsPasswordUpdated.
  ///
  /// In en, this message translates to:
  /// **'Password updated'**
  String get settingsPasswordUpdated;

  /// No description provided for @settingsPasswordFailed.
  ///
  /// In en, this message translates to:
  /// **'Password change failed: {error}'**
  String settingsPasswordFailed(String error);

  /// No description provided for @settingsBadge.
  ///
  /// In en, this message translates to:
  /// **'Badge'**
  String get settingsBadge;

  /// No description provided for @settingsBadgeNone.
  ///
  /// In en, this message translates to:
  /// **'Not wearing'**
  String get settingsBadgeNone;

  /// No description provided for @settingsBadgeCurrent.
  ///
  /// In en, this message translates to:
  /// **'Current: {name}'**
  String settingsBadgeCurrent(String name);

  /// No description provided for @settingsBadgePick.
  ///
  /// In en, this message translates to:
  /// **'Choose badge to wear'**
  String get settingsBadgePick;

  /// No description provided for @settingsBadgeNoOptions.
  ///
  /// In en, this message translates to:
  /// **'No wearable badges'**
  String get settingsBadgeNoOptions;

  /// No description provided for @settingsBadgeUpdated.
  ///
  /// In en, this message translates to:
  /// **'Badge updated'**
  String get settingsBadgeUpdated;

  /// No description provided for @settingsBadgeFailed.
  ///
  /// In en, this message translates to:
  /// **'Badge update failed: {error}'**
  String settingsBadgeFailed(String error);

  /// No description provided for @settingsOAuth.
  ///
  /// In en, this message translates to:
  /// **'External account connections'**
  String get settingsOAuth;

  /// No description provided for @settingsOAuthSub.
  ///
  /// In en, this message translates to:
  /// **'GitHub, Google and Apple login connections'**
  String get settingsOAuthSub;

  /// No description provided for @settingsOAuthManage.
  ///
  /// In en, this message translates to:
  /// **'Manage OAuth bindings'**
  String get settingsOAuthManage;

  /// No description provided for @settingsOAuthBindings.
  ///
  /// In en, this message translates to:
  /// **'OAuth bindings'**
  String get settingsOAuthBindings;

  /// No description provided for @settingsBound.
  ///
  /// In en, this message translates to:
  /// **'Bound'**
  String get settingsBound;

  /// No description provided for @settingsUnbound.
  ///
  /// In en, this message translates to:
  /// **'Not bound'**
  String get settingsUnbound;

  /// No description provided for @settingsUnbind.
  ///
  /// In en, this message translates to:
  /// **'Unbind'**
  String get settingsUnbind;

  /// No description provided for @settingsUnboundDone.
  ///
  /// In en, this message translates to:
  /// **'Unbound'**
  String get settingsUnboundDone;

  /// No description provided for @settingsUnbindFailed.
  ///
  /// In en, this message translates to:
  /// **'Unbind failed: {error}'**
  String settingsUnbindFailed(String error);

  /// No description provided for @settingsLoadBindingsFailed.
  ///
  /// In en, this message translates to:
  /// **'Failed to load bindings: {error}'**
  String settingsLoadBindingsFailed(String error);

  /// No description provided for @settingsPrivacyDirect.
  ///
  /// In en, this message translates to:
  /// **'Messages visible to friends only'**
  String get settingsPrivacyDirect;

  /// No description provided for @settingsPrivacyLikes.
  ///
  /// In en, this message translates to:
  /// **'Show my likes publicly'**
  String get settingsPrivacyLikes;

  /// No description provided for @settingsSessions.
  ///
  /// In en, this message translates to:
  /// **'Session management'**
  String get settingsSessions;

  /// No description provided for @settingsSessionsEmpty.
  ///
  /// In en, this message translates to:
  /// **'No sessions'**
  String get settingsSessionsEmpty;

  /// No description provided for @settingsRevokeAll.
  ///
  /// In en, this message translates to:
  /// **'Revoke all sessions'**
  String get settingsRevokeAll;

  /// No description provided for @settingsRevoked.
  ///
  /// In en, this message translates to:
  /// **'Session revoked'**
  String get settingsRevoked;

  /// No description provided for @settingsRevokeFailed.
  ///
  /// In en, this message translates to:
  /// **'Revoke failed: {error}'**
  String settingsRevokeFailed(String error);

  /// No description provided for @settingsRevokeAllDone.
  ///
  /// In en, this message translates to:
  /// **'All sessions revoked'**
  String get settingsRevokeAllDone;

  /// No description provided for @settingsOpFailed.
  ///
  /// In en, this message translates to:
  /// **'Operation failed: {error}'**
  String settingsOpFailed(String error);

  /// No description provided for @settingsDevice.
  ///
  /// In en, this message translates to:
  /// **'This device'**
  String get settingsDevice;

  /// No description provided for @settingsYourAccount.
  ///
  /// In en, this message translates to:
  /// **'Your account'**
  String get settingsYourAccount;

  /// No description provided for @settingsThemeLight.
  ///
  /// In en, this message translates to:
  /// **'Light'**
  String get settingsThemeLight;

  /// No description provided for @settingsThemeDark.
  ///
  /// In en, this message translates to:
  /// **'Dark'**
  String get settingsThemeDark;

  /// No description provided for @settingsRevokeSession.
  ///
  /// In en, this message translates to:
  /// **'Revoke this session'**
  String get settingsRevokeSession;

  /// No description provided for @settingsAppearance.
  ///
  /// In en, this message translates to:
  /// **'Appearance'**
  String get settingsAppearance;

  /// No description provided for @decorationAppearance.
  ///
  /// In en, this message translates to:
  /// **'Appearance'**
  String get decorationAppearance;

  /// No description provided for @decorationTitle.
  ///
  /// In en, this message translates to:
  /// **'Avatar frames & colorful names'**
  String get decorationTitle;

  /// No description provided for @decorationFrame.
  ///
  /// In en, this message translates to:
  /// **'Avatar frames'**
  String get decorationFrame;

  /// No description provided for @decorationNickname.
  ///
  /// In en, this message translates to:
  /// **'Colorful names'**
  String get decorationNickname;

  /// No description provided for @decorationGrant.
  ///
  /// In en, this message translates to:
  /// **'Styles are granted by administrators.'**
  String get decorationGrant;

  /// No description provided for @decorationNone.
  ///
  /// In en, this message translates to:
  /// **'None'**
  String get decorationNone;

  /// No description provided for @decorationPreview.
  ///
  /// In en, this message translates to:
  /// **'Preview'**
  String get decorationPreview;

  /// No description provided for @decorationEquip.
  ///
  /// In en, this message translates to:
  /// **'Use this style'**
  String get decorationEquip;

  /// No description provided for @decorationLocked.
  ///
  /// In en, this message translates to:
  /// **'Not owned'**
  String get decorationLocked;

  /// No description provided for @decorationEquipped.
  ///
  /// In en, this message translates to:
  /// **'Equipped'**
  String get decorationEquipped;

  /// No description provided for @decorationAvailable.
  ///
  /// In en, this message translates to:
  /// **'Available'**
  String get decorationAvailable;

  /// No description provided for @decorationCurrent.
  ///
  /// In en, this message translates to:
  /// **'Current look'**
  String get decorationCurrent;

  /// No description provided for @decorationPreviewOnly.
  ///
  /// In en, this message translates to:
  /// **'Preview only'**
  String get decorationPreviewOnly;

  /// No description provided for @decorationLockedHint.
  ///
  /// In en, this message translates to:
  /// **'Not owned. You can preview this style.'**
  String get decorationLockedHint;

  /// No description provided for @settingsDarkMode.
  ///
  /// In en, this message translates to:
  /// **'Dark mode'**
  String get settingsDarkMode;

  /// No description provided for @settingsDarkCurrent.
  ///
  /// In en, this message translates to:
  /// **'Current: dark'**
  String get settingsDarkCurrent;

  /// No description provided for @settingsLightCurrent.
  ///
  /// In en, this message translates to:
  /// **'Current: light'**
  String get settingsLightCurrent;

  /// No description provided for @settingsAbout.
  ///
  /// In en, this message translates to:
  /// **'About the community'**
  String get settingsAbout;

  /// No description provided for @settingsAboutVersion.
  ///
  /// In en, this message translates to:
  /// **'v0.1.0 · Tongji campus forum'**
  String get settingsAboutVersion;

  /// No description provided for @settingsEditProfile.
  ///
  /// In en, this message translates to:
  /// **'Edit profile'**
  String get settingsEditProfile;

  /// No description provided for @settingsSignature.
  ///
  /// In en, this message translates to:
  /// **'Signature'**
  String get settingsSignature;

  /// No description provided for @settingsSaveInfo.
  ///
  /// In en, this message translates to:
  /// **'Save'**
  String get settingsSaveInfo;

  /// No description provided for @settingsInfoSaved.
  ///
  /// In en, this message translates to:
  /// **'Profile updated'**
  String get settingsInfoSaved;

  /// No description provided for @settingsInfoFailed.
  ///
  /// In en, this message translates to:
  /// **'Profile update failed: {error}'**
  String settingsInfoFailed(String error);

  /// No description provided for @settingsUserDataLoading.
  ///
  /// In en, this message translates to:
  /// **'Account data loading…'**
  String get settingsUserDataLoading;

  /// No description provided for @settingsFillComplete.
  ///
  /// In en, this message translates to:
  /// **'Please fill in all fields'**
  String get settingsFillComplete;

  /// No description provided for @settingsSecondPhase.
  ///
  /// In en, this message translates to:
  /// **'Coming in phase 2'**
  String get settingsSecondPhase;

  /// No description provided for @settingsTotpTitle.
  ///
  /// In en, this message translates to:
  /// **'Two-factor auth (TOTP)'**
  String get settingsTotpTitle;

  /// No description provided for @settingsTotpEnable.
  ///
  /// In en, this message translates to:
  /// **'Enable'**
  String get settingsTotpEnable;

  /// No description provided for @settingsTotpDisable.
  ///
  /// In en, this message translates to:
  /// **'Disable'**
  String get settingsTotpDisable;

  /// No description provided for @settingsTotpPasswordPrompt.
  ///
  /// In en, this message translates to:
  /// **'Enter password to manage TOTP'**
  String get settingsTotpPasswordPrompt;

  /// No description provided for @settingsTotpSetupSecret.
  ///
  /// In en, this message translates to:
  /// **'Scan or enter the secret in your authenticator app'**
  String get settingsTotpSetupSecret;

  /// No description provided for @settingsTotpCode.
  ///
  /// In en, this message translates to:
  /// **'Enter the 6-digit code'**
  String get settingsTotpCode;

  /// No description provided for @settingsTotpRecoveryCodes.
  ///
  /// In en, this message translates to:
  /// **'Recovery codes (save them safely):'**
  String get settingsTotpRecoveryCodes;

  /// No description provided for @settingsTotpEnabled.
  ///
  /// In en, this message translates to:
  /// **'TOTP enabled'**
  String get settingsTotpEnabled;

  /// No description provided for @settingsTotpDisabled.
  ///
  /// In en, this message translates to:
  /// **'TOTP disabled'**
  String get settingsTotpDisabled;

  /// No description provided for @settingsTotpFailed.
  ///
  /// In en, this message translates to:
  /// **'TOTP operation failed: {error}'**
  String settingsTotpFailed(String error);

  /// No description provided for @settingsTotpDisableTitle.
  ///
  /// In en, this message translates to:
  /// **'Disable TOTP'**
  String get settingsTotpDisableTitle;

  /// No description provided for @settingsTotpEnableTitle.
  ///
  /// In en, this message translates to:
  /// **'Enable TOTP'**
  String get settingsTotpEnableTitle;

  /// No description provided for @settingsTotpPassword.
  ///
  /// In en, this message translates to:
  /// **'Password'**
  String get settingsTotpPassword;

  /// No description provided for @settingsTotpNext.
  ///
  /// In en, this message translates to:
  /// **'Next'**
  String get settingsTotpNext;

  /// No description provided for @settingsTotpScanSecret.
  ///
  /// In en, this message translates to:
  /// **'Scan or enter the secret'**
  String get settingsTotpScanSecret;

  /// No description provided for @settingsTotpDone.
  ///
  /// In en, this message translates to:
  /// **'Done'**
  String get settingsTotpDone;

  /// No description provided for @settingsTotpUnavailable.
  ///
  /// In en, this message translates to:
  /// **'TOTP unavailable'**
  String get settingsTotpUnavailable;

  /// No description provided for @draftsTitle.
  ///
  /// In en, this message translates to:
  /// **'Drafts'**
  String get draftsTitle;

  /// No description provided for @draftsEmpty.
  ///
  /// In en, this message translates to:
  /// **'No drafts'**
  String get draftsEmpty;

  /// No description provided for @draftsNew.
  ///
  /// In en, this message translates to:
  /// **'New draft'**
  String get draftsNew;

  /// No description provided for @draftsBlocked.
  ///
  /// In en, this message translates to:
  /// **'Blocked'**
  String get draftsBlocked;

  /// No description provided for @draftsMetaCreated.
  ///
  /// In en, this message translates to:
  /// **'Created {date}'**
  String draftsMetaCreated(Object date);

  /// No description provided for @draftsMetaViews.
  ///
  /// In en, this message translates to:
  /// **'{count} views'**
  String draftsMetaViews(Object count);

  /// No description provided for @draftsMetaReplies.
  ///
  /// In en, this message translates to:
  /// **'{count} replies'**
  String draftsMetaReplies(Object count);

  /// No description provided for @messagesNew.
  ///
  /// In en, this message translates to:
  /// **'New message'**
  String get messagesNew;

  /// No description provided for @messagesSearchUsers.
  ///
  /// In en, this message translates to:
  /// **'Search users'**
  String get messagesSearchUsers;

  /// No description provided for @messagesNoContactableUsers.
  ///
  /// In en, this message translates to:
  /// **'No contactable users'**
  String get messagesNoContactableUsers;

  /// No description provided for @settingsLogout.
  ///
  /// In en, this message translates to:
  /// **'Log out'**
  String get settingsLogout;

  /// No description provided for @settingsLogoutConfirm.
  ///
  /// In en, this message translates to:
  /// **'Log out of yourtj?'**
  String get settingsLogoutConfirm;

  /// No description provided for @commonParseFailed.
  ///
  /// In en, this message translates to:
  /// **'Failed to parse page data'**
  String get commonParseFailed;

  /// No description provided for @commonLoadFailed.
  ///
  /// In en, this message translates to:
  /// **'Failed to load'**
  String get commonLoadFailed;

  /// No description provided for @topicEmpty.
  ///
  /// In en, this message translates to:
  /// **'No topics yet'**
  String get topicEmpty;

  /// No description provided for @homePinnedTopics.
  ///
  /// In en, this message translates to:
  /// **'Pinned topics ({count})'**
  String homePinnedTopics(int count);

  /// No description provided for @topicPinned.
  ///
  /// In en, this message translates to:
  /// **'Pinned'**
  String get topicPinned;

  /// No description provided for @settingsAvatarUploaded.
  ///
  /// In en, this message translates to:
  /// **'Avatar uploaded: {url}'**
  String settingsAvatarUploaded(String url);

  /// No description provided for @settingsImageDecodeFailed.
  ///
  /// In en, this message translates to:
  /// **'Failed to decode image'**
  String get settingsImageDecodeFailed;

  /// No description provided for @dateToday.
  ///
  /// In en, this message translates to:
  /// **'Today'**
  String get dateToday;

  /// No description provided for @dateYesterday.
  ///
  /// In en, this message translates to:
  /// **'Yesterday'**
  String get dateYesterday;

  /// No description provided for @dateMonthDay.
  ///
  /// In en, this message translates to:
  /// **'{month}/{day}'**
  String dateMonthDay(int month, int day);

  /// No description provided for @dateYearMonthDay.
  ///
  /// In en, this message translates to:
  /// **'{year}/{month}/{day}'**
  String dateYearMonthDay(int year, int month, int day);

  /// No description provided for @dateMonthDayTime.
  ///
  /// In en, this message translates to:
  /// **'{month}/{day} {time}'**
  String dateMonthDayTime(int month, int day, String time);

  /// No description provided for @dateYearMonthDayTime.
  ///
  /// In en, this message translates to:
  /// **'{year}/{month}/{day} {time}'**
  String dateYearMonthDayTime(int year, int month, int day, String time);

  /// No description provided for @topicJumpToFloor.
  ///
  /// In en, this message translates to:
  /// **'Jump to floor'**
  String get topicJumpToFloor;

  /// No description provided for @topicFloorSelected.
  ///
  /// In en, this message translates to:
  /// **'Jumped to floor {floor}'**
  String topicFloorSelected(Object floor);

  /// No description provided for @rewardsTitle.
  ///
  /// In en, this message translates to:
  /// **'Level and credits'**
  String get rewardsTitle;

  /// No description provided for @rewardsLevel.
  ///
  /// In en, this message translates to:
  /// **'Level'**
  String get rewardsLevel;

  /// No description provided for @rewardsTea0.
  ///
  /// In en, this message translates to:
  /// **'Tea seedling'**
  String get rewardsTea0;

  /// No description provided for @rewardsTea1.
  ///
  /// In en, this message translates to:
  /// **'Green tea'**
  String get rewardsTea1;

  /// No description provided for @rewardsTea2.
  ///
  /// In en, this message translates to:
  /// **'White tea'**
  String get rewardsTea2;

  /// No description provided for @rewardsTea3.
  ///
  /// In en, this message translates to:
  /// **'Yellow tea'**
  String get rewardsTea3;

  /// No description provided for @rewardsTea4.
  ///
  /// In en, this message translates to:
  /// **'Oolong tea'**
  String get rewardsTea4;

  /// No description provided for @rewardsTea5.
  ///
  /// In en, this message translates to:
  /// **'Black tea'**
  String get rewardsTea5;

  /// No description provided for @rewardsTea6.
  ///
  /// In en, this message translates to:
  /// **'Dark tea'**
  String get rewardsTea6;

  /// No description provided for @rewardsToday.
  ///
  /// In en, this message translates to:
  /// **'Today +{n} XP'**
  String rewardsToday(Object n);

  /// No description provided for @rewardsNext.
  ///
  /// In en, this message translates to:
  /// **'{n} XP to next level'**
  String rewardsNext(Object n);

  /// No description provided for @rewardsMax.
  ///
  /// In en, this message translates to:
  /// **'Highest level reached'**
  String get rewardsMax;

  /// No description provided for @rewardsLimits.
  ///
  /// In en, this message translates to:
  /// **'Save {plans} schedules and upload {stickers} stickers'**
  String rewardsLimits(Object plans, Object stickers);

  /// No description provided for @rewardsWallet.
  ///
  /// In en, this message translates to:
  /// **'Available credits'**
  String get rewardsWallet;

  /// No description provided for @rewardsAmount.
  ///
  /// In en, this message translates to:
  /// **'{n} credits'**
  String rewardsAmount(Object n);

  /// No description provided for @rewardsRecent.
  ///
  /// In en, this message translates to:
  /// **'Recent credit activity'**
  String get rewardsRecent;

  /// No description provided for @rewardsEmpty.
  ///
  /// In en, this message translates to:
  /// **'No credit activity yet'**
  String get rewardsEmpty;

  /// No description provided for @rewardsFrames.
  ///
  /// In en, this message translates to:
  /// **'Permanent avatar frames'**
  String get rewardsFrames;

  /// No description provided for @rewardsBasic.
  ///
  /// In en, this message translates to:
  /// **'Clear stream'**
  String get rewardsBasic;

  /// No description provided for @rewardsAdvanced.
  ///
  /// In en, this message translates to:
  /// **'Milky Way'**
  String get rewardsAdvanced;

  /// No description provided for @rewardsSupporter.
  ///
  /// In en, this message translates to:
  /// **'Community supporter'**
  String get rewardsSupporter;

  /// No description provided for @rewardsGrantOnly.
  ///
  /// In en, this message translates to:
  /// **'Granted after staff verification'**
  String get rewardsGrantOnly;

  /// No description provided for @rewardsOwned.
  ///
  /// In en, this message translates to:
  /// **'Owned'**
  String get rewardsOwned;

  /// No description provided for @rewardsPending.
  ///
  /// In en, this message translates to:
  /// **'Processing'**
  String get rewardsPending;

  /// No description provided for @rewardsUnavailable.
  ///
  /// In en, this message translates to:
  /// **'Unavailable'**
  String get rewardsUnavailable;

  /// No description provided for @rewardsInactive.
  ///
  /// In en, this message translates to:
  /// **'This account is currently ineligible.'**
  String get rewardsInactive;

  /// No description provided for @rewardsPaused.
  ///
  /// In en, this message translates to:
  /// **'Credit settlement is paused. Try again later.'**
  String get rewardsPaused;

  /// No description provided for @rewardsBuy.
  ///
  /// In en, this message translates to:
  /// **'Redeem'**
  String get rewardsBuy;

  /// No description provided for @rewardsPurchaseQuestion.
  ///
  /// In en, this message translates to:
  /// **'Spend {n} credits on “{name}”?'**
  String rewardsPurchaseQuestion(Object n, Object name);

  /// No description provided for @rewardsDelivered.
  ///
  /// In en, this message translates to:
  /// **'Frame received. Equip it below.'**
  String get rewardsDelivered;

  /// No description provided for @rewardsDeclined.
  ///
  /// In en, this message translates to:
  /// **'Insufficient credits. No charge.'**
  String get rewardsDeclined;

  /// No description provided for @rewardsRefunded.
  ///
  /// In en, this message translates to:
  /// **'The action could not be completed. Credits refunded.'**
  String get rewardsRefunded;

  /// No description provided for @rewardsPromoted.
  ///
  /// In en, this message translates to:
  /// **'Promoted with credits'**
  String get rewardsPromoted;

  /// No description provided for @rewardsHeat.
  ///
  /// In en, this message translates to:
  /// **'Promote topic'**
  String get rewardsHeat;

  /// No description provided for @rewardsHeatInfo.
  ///
  /// In en, this message translates to:
  /// **'Ranked by credits for 24 hours. The author receives 10%. Likes stay unchanged.'**
  String get rewardsHeatInfo;

  /// No description provided for @rewardsHeatQuestion.
  ///
  /// In en, this message translates to:
  /// **'Spend {n} credits to promote this topic?'**
  String rewardsHeatQuestion(Object n);

  /// No description provided for @rewardsBooked.
  ///
  /// In en, this message translates to:
  /// **'Topic promoted'**
  String get rewardsBooked;

  /// No description provided for @rewardsConfirm.
  ///
  /// In en, this message translates to:
  /// **'Confirm spend'**
  String get rewardsConfirm;

  /// No description provided for @rewardsCancel.
  ///
  /// In en, this message translates to:
  /// **'Cancel'**
  String get rewardsCancel;

  /// No description provided for @rewardsRetry.
  ///
  /// In en, this message translates to:
  /// **'Retry'**
  String get rewardsRetry;

  /// No description provided for @rewardsRefresh.
  ///
  /// In en, this message translates to:
  /// **'Refresh'**
  String get rewardsRefresh;

  /// No description provided for @rewardsLoadFailed.
  ///
  /// In en, this message translates to:
  /// **'Credits are unavailable. Try again later.'**
  String get rewardsLoadFailed;

  /// No description provided for @rewardsUncertain.
  ///
  /// In en, this message translates to:
  /// **'No result yet. Retry to check the same transaction.'**
  String get rewardsUncertain;

  /// No description provided for @rewardsRegistration.
  ///
  /// In en, this message translates to:
  /// **'Registration'**
  String get rewardsRegistration;

  /// No description provided for @rewardsCheckIn.
  ///
  /// In en, this message translates to:
  /// **'Daily check-in'**
  String get rewardsCheckIn;

  /// No description provided for @rewardsTopic.
  ///
  /// In en, this message translates to:
  /// **'Topic published'**
  String get rewardsTopic;

  /// No description provided for @rewardsReply.
  ///
  /// In en, this message translates to:
  /// **'Reply posted'**
  String get rewardsReply;

  /// No description provided for @rewardsCourse.
  ///
  /// In en, this message translates to:
  /// **'Course review'**
  String get rewardsCourse;

  /// No description provided for @rewardsWiki.
  ///
  /// In en, this message translates to:
  /// **'Wiki contribution'**
  String get rewardsWiki;

  /// No description provided for @rewardsReport.
  ///
  /// In en, this message translates to:
  /// **'Confirmed report'**
  String get rewardsReport;

  /// No description provided for @rewardsOpening.
  ///
  /// In en, this message translates to:
  /// **'Opening balance'**
  String get rewardsOpening;

  /// No description provided for @rewardsCompensation.
  ///
  /// In en, this message translates to:
  /// **'Migration adjustment'**
  String get rewardsCompensation;

  /// No description provided for @rewardsAdjustment.
  ///
  /// In en, this message translates to:
  /// **'Adjustment'**
  String get rewardsAdjustment;

  /// No description provided for @rewardsHeatShare.
  ///
  /// In en, this message translates to:
  /// **'Promotion share'**
  String get rewardsHeatShare;

  /// No description provided for @rewardsPurchase.
  ///
  /// In en, this message translates to:
  /// **'Frame purchase'**
  String get rewardsPurchase;

  /// No description provided for @rewardsRefund.
  ///
  /// In en, this message translates to:
  /// **'Refund'**
  String get rewardsRefund;

  /// No description provided for @rewardsWithdraw.
  ///
  /// In en, this message translates to:
  /// **'Reward reversed'**
  String get rewardsWithdraw;

  /// No description provided for @sortLatest.
  ///
  /// In en, this message translates to:
  /// **'Latest'**
  String get sortLatest;

  /// No description provided for @sortHot.
  ///
  /// In en, this message translates to:
  /// **'Hot'**
  String get sortHot;

  /// No description provided for @sortPopular.
  ///
  /// In en, this message translates to:
  /// **'Popular'**
  String get sortPopular;

  /// No description provided for @commentSortAsc.
  ///
  /// In en, this message translates to:
  /// **'Oldest first'**
  String get commentSortAsc;

  /// No description provided for @commentSortDesc.
  ///
  /// In en, this message translates to:
  /// **'Newest first'**
  String get commentSortDesc;

  /// No description provided for @commentSortOnlyOp.
  ///
  /// In en, this message translates to:
  /// **'OP only'**
  String get commentSortOnlyOp;

  /// No description provided for @topicOpRepliesPending.
  ///
  /// In en, this message translates to:
  /// **'No author replies in the loaded window. Load more to continue.'**
  String get topicOpRepliesPending;

  /// No description provided for @topicOpRepliesEmpty.
  ///
  /// In en, this message translates to:
  /// **'No replies from the author yet'**
  String get topicOpRepliesEmpty;

  /// No description provided for @topicLaterReplies.
  ///
  /// In en, this message translates to:
  /// **'Load newer replies'**
  String get topicLaterReplies;

  /// No description provided for @topicNewTopic.
  ///
  /// In en, this message translates to:
  /// **'New topic'**
  String get topicNewTopic;

  /// No description provided for @scheduleTitle.
  ///
  /// In en, this message translates to:
  /// **'Course planner'**
  String get scheduleTitle;

  /// No description provided for @scheduleFilters.
  ///
  /// In en, this message translates to:
  /// **'Filters'**
  String get scheduleFilters;

  /// No description provided for @scheduleCandidates.
  ///
  /// In en, this message translates to:
  /// **'Candidates'**
  String get scheduleCandidates;

  /// No description provided for @scheduleTabTimetable.
  ///
  /// In en, this message translates to:
  /// **'Plan preview'**
  String get scheduleTabTimetable;

  /// No description provided for @scheduleTabPick.
  ///
  /// In en, this message translates to:
  /// **'Pick courses'**
  String get scheduleTabPick;

  /// No description provided for @scheduleTerm.
  ///
  /// In en, this message translates to:
  /// **'Term'**
  String get scheduleTerm;

  /// No description provided for @scheduleGrade.
  ///
  /// In en, this message translates to:
  /// **'Grade'**
  String get scheduleGrade;

  /// No description provided for @scheduleMajor.
  ///
  /// In en, this message translates to:
  /// **'Major'**
  String get scheduleMajor;

  /// No description provided for @scheduleSyncLatest.
  ///
  /// In en, this message translates to:
  /// **'Sync latest'**
  String get scheduleSyncLatest;

  /// No description provided for @scheduleDataOutdated.
  ///
  /// In en, this message translates to:
  /// **'Course data updated, tap to sync'**
  String get scheduleDataOutdated;

  /// No description provided for @scheduleSyncedTo.
  ///
  /// In en, this message translates to:
  /// **'Synced to {date}'**
  String scheduleSyncedTo(String date);

  /// No description provided for @scheduleSyncConflictTitle.
  ///
  /// In en, this message translates to:
  /// **'Plan sync conflict'**
  String get scheduleSyncConflictTitle;

  /// No description provided for @scheduleSyncConflictBody.
  ///
  /// In en, this message translates to:
  /// **'Your local schedule plans differ from the cloud copy. Which one should be kept?'**
  String get scheduleSyncConflictBody;

  /// No description provided for @scheduleSyncUseCloud.
  ///
  /// In en, this message translates to:
  /// **'Use cloud'**
  String get scheduleSyncUseCloud;

  /// No description provided for @scheduleSyncKeepLocal.
  ///
  /// In en, this message translates to:
  /// **'Keep local'**
  String get scheduleSyncKeepLocal;

  /// No description provided for @scheduleWeekAll.
  ///
  /// In en, this message translates to:
  /// **'All weeks'**
  String get scheduleWeekAll;

  /// No description provided for @scheduleWeekN.
  ///
  /// In en, this message translates to:
  /// **'Week {week}'**
  String scheduleWeekN(int week);

  /// No description provided for @scheduleCurrentWeek.
  ///
  /// In en, this message translates to:
  /// **'Current week'**
  String get scheduleCurrentWeek;

  /// No description provided for @schedulePlanNew.
  ///
  /// In en, this message translates to:
  /// **'New plan'**
  String get schedulePlanNew;

  /// No description provided for @schedulePlanRename.
  ///
  /// In en, this message translates to:
  /// **'Rename plan'**
  String get schedulePlanRename;

  /// No description provided for @schedulePlanDelete.
  ///
  /// In en, this message translates to:
  /// **'Delete plan'**
  String get schedulePlanDelete;

  /// No description provided for @schedulePlanClear.
  ///
  /// In en, this message translates to:
  /// **'Clear courses'**
  String get schedulePlanClear;

  /// No description provided for @schedulePlanN.
  ///
  /// In en, this message translates to:
  /// **'Plan {n}'**
  String schedulePlanN(int n);

  /// No description provided for @scheduleStatsCourses.
  ///
  /// In en, this message translates to:
  /// **'{count} courses'**
  String scheduleStatsCourses(int count);

  /// No description provided for @scheduleStatsCredits.
  ///
  /// In en, this message translates to:
  /// **'Credits'**
  String get scheduleStatsCredits;

  /// No description provided for @scheduleStatsHours.
  ///
  /// In en, this message translates to:
  /// **'Hours'**
  String get scheduleStatsHours;

  /// No description provided for @scheduleStatsConflicts.
  ///
  /// In en, this message translates to:
  /// **'Conflicts'**
  String get scheduleStatsConflicts;

  /// No description provided for @scheduleConflictBadge.
  ///
  /// In en, this message translates to:
  /// **'Conflict'**
  String get scheduleConflictBadge;

  /// No description provided for @scheduleConflictWith.
  ///
  /// In en, this message translates to:
  /// **'Conflicts with \"{course}\"'**
  String scheduleConflictWith(String course);

  /// No description provided for @scheduleConflictsWith.
  ///
  /// In en, this message translates to:
  /// **'Conflicts with \"{course}\" and {count} other courses'**
  String scheduleConflictsWith(String course, int count);

  /// No description provided for @scheduleConflictCanAdd.
  ///
  /// In en, this message translates to:
  /// **'Can still add'**
  String get scheduleConflictCanAdd;

  /// No description provided for @scheduleAddCustomEvent.
  ///
  /// In en, this message translates to:
  /// **'Add placeholder'**
  String get scheduleAddCustomEvent;

  /// No description provided for @scheduleCustomEventLabel.
  ///
  /// In en, this message translates to:
  /// **'Busy'**
  String get scheduleCustomEventLabel;

  /// No description provided for @scheduleExportPng.
  ///
  /// In en, this message translates to:
  /// **'Export image'**
  String get scheduleExportPng;

  /// No description provided for @scheduleExportCsv.
  ///
  /// In en, this message translates to:
  /// **'Export CSV'**
  String get scheduleExportCsv;

  /// No description provided for @scheduleDegraded.
  ///
  /// In en, this message translates to:
  /// **'Degraded search, results may be incomplete'**
  String get scheduleDegraded;

  /// No description provided for @scheduleNoReviewData.
  ///
  /// In en, this message translates to:
  /// **'No review data yet'**
  String get scheduleNoReviewData;

  /// No description provided for @schedulePickClass.
  ///
  /// In en, this message translates to:
  /// **'Pick class'**
  String get schedulePickClass;

  /// No description provided for @scheduleCompulsory.
  ///
  /// In en, this message translates to:
  /// **'Compulsory'**
  String get scheduleCompulsory;

  /// No description provided for @scheduleOptional.
  ///
  /// In en, this message translates to:
  /// **'Elective'**
  String get scheduleOptional;

  /// No description provided for @scheduleSearchHint.
  ///
  /// In en, this message translates to:
  /// **'Search course name'**
  String get scheduleSearchHint;

  /// No description provided for @scheduleStaged.
  ///
  /// In en, this message translates to:
  /// **'Staged'**
  String get scheduleStaged;

  /// No description provided for @scheduleSelected.
  ///
  /// In en, this message translates to:
  /// **'Selected'**
  String get scheduleSelected;

  /// No description provided for @scheduleRemoveCourse.
  ///
  /// In en, this message translates to:
  /// **'Remove'**
  String get scheduleRemoveCourse;

  /// No description provided for @scheduleParityOdd.
  ///
  /// In en, this message translates to:
  /// **'odd weeks'**
  String get scheduleParityOdd;

  /// No description provided for @scheduleParityEven.
  ///
  /// In en, this message translates to:
  /// **'even weeks'**
  String get scheduleParityEven;

  /// No description provided for @scheduleWeeksN.
  ///
  /// In en, this message translates to:
  /// **'{range} weeks'**
  String scheduleWeeksN(String range);

  /// No description provided for @scheduleDayMon.
  ///
  /// In en, this message translates to:
  /// **'Mon'**
  String get scheduleDayMon;

  /// No description provided for @scheduleDayTue.
  ///
  /// In en, this message translates to:
  /// **'Tue'**
  String get scheduleDayTue;

  /// No description provided for @scheduleDayWed.
  ///
  /// In en, this message translates to:
  /// **'Wed'**
  String get scheduleDayWed;

  /// No description provided for @scheduleDayThu.
  ///
  /// In en, this message translates to:
  /// **'Thu'**
  String get scheduleDayThu;

  /// No description provided for @scheduleDayFri.
  ///
  /// In en, this message translates to:
  /// **'Fri'**
  String get scheduleDayFri;

  /// No description provided for @scheduleDaySat.
  ///
  /// In en, this message translates to:
  /// **'Sat'**
  String get scheduleDaySat;

  /// No description provided for @scheduleDaySun.
  ///
  /// In en, this message translates to:
  /// **'Sun'**
  String get scheduleDaySun;

  /// No description provided for @scheduleMorning.
  ///
  /// In en, this message translates to:
  /// **'Morning'**
  String get scheduleMorning;

  /// No description provided for @scheduleAfternoon.
  ///
  /// In en, this message translates to:
  /// **'Afternoon'**
  String get scheduleAfternoon;

  /// No description provided for @scheduleEvening.
  ///
  /// In en, this message translates to:
  /// **'Evening'**
  String get scheduleEvening;

  /// No description provided for @coursesTitle.
  ///
  /// In en, this message translates to:
  /// **'Courses'**
  String get coursesTitle;

  /// No description provided for @coursesSearchHint.
  ///
  /// In en, this message translates to:
  /// **'Search courses'**
  String get coursesSearchHint;

  /// No description provided for @coursesFilterDepartment.
  ///
  /// In en, this message translates to:
  /// **'Department'**
  String get coursesFilterDepartment;

  /// No description provided for @coursesFilterTerm.
  ///
  /// In en, this message translates to:
  /// **'Term'**
  String get coursesFilterTerm;

  /// No description provided for @coursesFilterCampus.
  ///
  /// In en, this message translates to:
  /// **'Campus'**
  String get coursesFilterCampus;

  /// No description provided for @coursesFilterInstructor.
  ///
  /// In en, this message translates to:
  /// **'Instructor'**
  String get coursesFilterInstructor;

  /// No description provided for @coursesOnlyWithReviews.
  ///
  /// In en, this message translates to:
  /// **'With reviews only'**
  String get coursesOnlyWithReviews;

  /// No description provided for @coursesRatingCount.
  ///
  /// In en, this message translates to:
  /// **'{count} reviews'**
  String coursesRatingCount(int count);

  /// No description provided for @coursesNoRating.
  ///
  /// In en, this message translates to:
  /// **'No rating'**
  String get coursesNoRating;

  /// No description provided for @courseDetailReviews.
  ///
  /// In en, this message translates to:
  /// **'Reviews'**
  String get courseDetailReviews;

  /// No description provided for @courseShareThisReview.
  ///
  /// In en, this message translates to:
  /// **'This review'**
  String get courseShareThisReview;

  /// No description provided for @courseDetailInfo.
  ///
  /// In en, this message translates to:
  /// **'Course info'**
  String get courseDetailInfo;

  /// No description provided for @courseDetailOfferings.
  ///
  /// In en, this message translates to:
  /// **'Classes'**
  String get courseDetailOfferings;

  /// No description provided for @courseDetailLineage.
  ///
  /// In en, this message translates to:
  /// **'History'**
  String get courseDetailLineage;

  /// No description provided for @courseDetailRelated.
  ///
  /// In en, this message translates to:
  /// **'Related courses'**
  String get courseDetailRelated;

  /// No description provided for @courseDetailAiSummary.
  ///
  /// In en, this message translates to:
  /// **'AI summary'**
  String get courseDetailAiSummary;

  /// No description provided for @courseDetailAiSummaryEmpty.
  ///
  /// In en, this message translates to:
  /// **'No AI summary'**
  String get courseDetailAiSummaryEmpty;

  /// No description provided for @courseBookmark.
  ///
  /// In en, this message translates to:
  /// **'Bookmark'**
  String get courseBookmark;

  /// No description provided for @courseBookmarked.
  ///
  /// In en, this message translates to:
  /// **'Bookmarked'**
  String get courseBookmarked;

  /// No description provided for @courseWriteReview.
  ///
  /// In en, this message translates to:
  /// **'Write review'**
  String get courseWriteReview;

  /// No description provided for @reviewAnonymous.
  ///
  /// In en, this message translates to:
  /// **'Anonymous'**
  String get reviewAnonymous;

  /// No description provided for @reviewSubmit.
  ///
  /// In en, this message translates to:
  /// **'Submit'**
  String get reviewSubmit;

  /// No description provided for @reviewHelpful.
  ///
  /// In en, this message translates to:
  /// **'Helpful'**
  String get reviewHelpful;

  /// No description provided for @reviewsEmpty.
  ///
  /// In en, this message translates to:
  /// **'No reviews yet'**
  String get reviewsEmpty;

  /// No description provided for @wikiTitle.
  ///
  /// In en, this message translates to:
  /// **'Wiki'**
  String get wikiTitle;

  /// No description provided for @wikiLinkOpenFailed.
  ///
  /// In en, this message translates to:
  /// **'Could not open the link. Please try again.'**
  String get wikiLinkOpenFailed;

  /// No description provided for @wikiRecent.
  ///
  /// In en, this message translates to:
  /// **'Recently updated'**
  String get wikiRecent;

  /// No description provided for @wikiEditOnGithub.
  ///
  /// In en, this message translates to:
  /// **'Edit on GitHub'**
  String get wikiEditOnGithub;

  /// No description provided for @wikiToc.
  ///
  /// In en, this message translates to:
  /// **'Contents'**
  String get wikiToc;

  /// No description provided for @wikiNamespaces.
  ///
  /// In en, this message translates to:
  /// **'Collections'**
  String get wikiNamespaces;

  /// No description provided for @wikiViewCount.
  ///
  /// In en, this message translates to:
  /// **'{count} views'**
  String wikiViewCount(int count);

  /// No description provided for @settingsPush.
  ///
  /// In en, this message translates to:
  /// **'Push notifications'**
  String get settingsPush;

  /// No description provided for @settingsPushDenied.
  ///
  /// In en, this message translates to:
  /// **'Notification permission denied, tap to open Settings'**
  String get settingsPushDenied;

  /// No description provided for @settingsFollowSiteTheme.
  ///
  /// In en, this message translates to:
  /// **'Follow site theme'**
  String get settingsFollowSiteTheme;

  /// No description provided for @settingsFollowSiteThemeDesc.
  ///
  /// In en, this message translates to:
  /// **'Use server-issued site colors'**
  String get settingsFollowSiteThemeDesc;

  /// No description provided for @settingsNavigationStyle.
  ///
  /// In en, this message translates to:
  /// **'Navigation'**
  String get settingsNavigationStyle;

  /// No description provided for @settingsNavigationDock.
  ///
  /// In en, this message translates to:
  /// **'Floating dock'**
  String get settingsNavigationDock;

  /// No description provided for @settingsNavigationBar.
  ///
  /// In en, this message translates to:
  /// **'Classic bar'**
  String get settingsNavigationBar;

  /// No description provided for @settingsNavigationStyleDesc.
  ///
  /// In en, this message translates to:
  /// **'Wide windows keep the side rail.'**
  String get settingsNavigationStyleDesc;

  /// No description provided for @richContentCopyCode.
  ///
  /// In en, this message translates to:
  /// **'Copy code'**
  String get richContentCopyCode;

  /// No description provided for @richContentCodeCopied.
  ///
  /// In en, this message translates to:
  /// **'Code copied'**
  String get richContentCodeCopied;

  /// No description provided for @textSizeTitle.
  ///
  /// In en, this message translates to:
  /// **'Text size'**
  String get textSizeTitle;

  /// No description provided for @textSizeReset.
  ///
  /// In en, this message translates to:
  /// **'Reset to default'**
  String get textSizeReset;

  /// No description provided for @textSizeDefault.
  ///
  /// In en, this message translates to:
  /// **'Default'**
  String get textSizeDefault;

  /// No description provided for @textSizePercent.
  ///
  /// In en, this message translates to:
  /// **'{percent}%'**
  String textSizePercent(int percent);

  /// No description provided for @textSizeSummary.
  ///
  /// In en, this message translates to:
  /// **'App {appSize} · Reading {readingSize}'**
  String textSizeSummary(String appSize, String readingSize);

  /// No description provided for @textSizeGlobal.
  ///
  /// In en, this message translates to:
  /// **'App text'**
  String get textSizeGlobal;

  /// No description provided for @textSizeGlobalDesc.
  ///
  /// In en, this message translates to:
  /// **'All text in the app, including body text'**
  String get textSizeGlobalDesc;

  /// No description provided for @textSizeReading.
  ///
  /// In en, this message translates to:
  /// **'Reading text'**
  String get textSizeReading;

  /// No description provided for @textSizeReadingDesc.
  ///
  /// In en, this message translates to:
  /// **'Adjusts body text in posts, Wiki pages and course reviews on top of app text'**
  String get textSizeReadingDesc;

  /// No description provided for @textSizePreview.
  ///
  /// In en, this message translates to:
  /// **'Preview'**
  String get textSizePreview;

  /// No description provided for @textSizePreviewTime.
  ///
  /// In en, this message translates to:
  /// **'10m'**
  String get textSizePreviewTime;

  /// No description provided for @textSizePreviewTitle.
  ///
  /// In en, this message translates to:
  /// **'Drag a slider below to preview the change'**
  String get textSizePreviewTitle;

  /// No description provided for @textSizePreviewExcerpt.
  ///
  /// In en, this message translates to:
  /// **'App text changes all text in the app. Reading text adjusts only body text on top of it.'**
  String get textSizePreviewExcerpt;

  /// No description provided for @textSizePreviewCategory.
  ///
  /// In en, this message translates to:
  /// **'Guide'**
  String get textSizePreviewCategory;

  /// No description provided for @textSizePreviewBody.
  ///
  /// In en, this message translates to:
  /// **'### Body text preview\nReading text changes only this post body. Everything else follows **app text**.\n\n- The default size is adapted to your system text size and screen'**
  String get textSizePreviewBody;

  /// No description provided for @entryCourses.
  ///
  /// In en, this message translates to:
  /// **'Courses'**
  String get entryCourses;

  /// No description provided for @entrySchedule.
  ///
  /// In en, this message translates to:
  /// **'Schedule'**
  String get entrySchedule;

  /// No description provided for @entryWiki.
  ///
  /// In en, this message translates to:
  /// **'Wiki'**
  String get entryWiki;

  /// No description provided for @navCampus.
  ///
  /// In en, this message translates to:
  /// **'Campus'**
  String get navCampus;

  /// No description provided for @navShortcutsHint.
  ///
  /// In en, this message translates to:
  /// **'Long press for shortcuts'**
  String get navShortcutsHint;

  /// No description provided for @campusTitle.
  ///
  /// In en, this message translates to:
  /// **'My campus'**
  String get campusTitle;

  /// No description provided for @campusSubtitle.
  ///
  /// In en, this message translates to:
  /// **'Find courses, plan your week and share campus knowledge.'**
  String get campusSubtitle;

  /// No description provided for @campusCoursesHint.
  ///
  /// In en, this message translates to:
  /// **'Explore courses and student reviews'**
  String get campusCoursesHint;

  /// No description provided for @campusScheduleHint.
  ///
  /// In en, this message translates to:
  /// **'Plan your week, check conflicts and export'**
  String get campusScheduleHint;

  /// No description provided for @campusWikiHint.
  ///
  /// In en, this message translates to:
  /// **'A campus guide built by the community'**
  String get campusWikiHint;

  /// No description provided for @publishMoment.
  ///
  /// In en, this message translates to:
  /// **'Moment'**
  String get publishMoment;

  /// No description provided for @publishQuestion.
  ///
  /// In en, this message translates to:
  /// **'Question'**
  String get publishQuestion;

  /// No description provided for @publishArticle.
  ///
  /// In en, this message translates to:
  /// **'Article'**
  String get publishArticle;

  /// No description provided for @publishNext.
  ///
  /// In en, this message translates to:
  /// **'Next'**
  String get publishNext;

  /// No description provided for @publishGallery.
  ///
  /// In en, this message translates to:
  /// **'Choose photos, then tell your story'**
  String get publishGallery;

  /// No description provided for @publishGalleryHint.
  ///
  /// In en, this message translates to:
  /// **'Up to 9 photos. Hold and drag to reorder.'**
  String get publishGalleryHint;

  /// No description provided for @publishBodyDragHint.
  ///
  /// In en, this message translates to:
  /// **'Long-press an image in the body to drag it to any paragraph.'**
  String get publishBodyDragHint;

  /// No description provided for @publishMomentTitleHint.
  ///
  /// In en, this message translates to:
  /// **'Title (optional)'**
  String get publishMomentTitleHint;

  /// No description provided for @publishCategoryLabel.
  ///
  /// In en, this message translates to:
  /// **'Category'**
  String get publishCategoryLabel;

  /// No description provided for @publishCategoryLimit.
  ///
  /// In en, this message translates to:
  /// **'Up to {count}'**
  String publishCategoryLimit(int count);

  /// No description provided for @publishCategoryPickOne.
  ///
  /// In en, this message translates to:
  /// **'Choose a category'**
  String get publishCategoryPickOne;

  /// No description provided for @publishImageOrderTitle.
  ///
  /// In en, this message translates to:
  /// **'Image order'**
  String get publishImageOrderTitle;

  /// No description provided for @publishImageOrderHint.
  ///
  /// In en, this message translates to:
  /// **'Long-press and drag to change where each image appears'**
  String get publishImageOrderHint;

  /// No description provided for @publishImageOrderPosition.
  ///
  /// In en, this message translates to:
  /// **'Image {index}'**
  String publishImageOrderPosition(int index);

  /// No description provided for @publishStepOf.
  ///
  /// In en, this message translates to:
  /// **'Step {current} of {total}'**
  String publishStepOf(int current, int total);

  /// No description provided for @publishFormatting.
  ///
  /// In en, this message translates to:
  /// **'Formatting'**
  String get publishFormatting;

  /// No description provided for @publishClassification.
  ///
  /// In en, this message translates to:
  /// **'Choose categories'**
  String get publishClassification;

  /// No description provided for @publishLeaveTitle.
  ///
  /// In en, this message translates to:
  /// **'Keep your work?'**
  String get publishLeaveTitle;

  /// No description provided for @publishLeaveBody.
  ///
  /// In en, this message translates to:
  /// **'Save a copy on this device before leaving, or discard these changes.'**
  String get publishLeaveBody;

  /// No description provided for @publishDiscard.
  ///
  /// In en, this message translates to:
  /// **'Discard changes'**
  String get publishDiscard;

  /// No description provided for @publishContinue.
  ///
  /// In en, this message translates to:
  /// **'Keep editing'**
  String get publishContinue;

  /// No description provided for @publishImageOnlyTitle.
  ///
  /// In en, this message translates to:
  /// **'A moment to share'**
  String get publishImageOnlyTitle;

  /// No description provided for @publishTypeLocked.
  ///
  /// In en, this message translates to:
  /// **'The original type is retained when editing'**
  String get publishTypeLocked;

  /// No description provided for @profileMore.
  ///
  /// In en, this message translates to:
  /// **'More options'**
  String get profileMore;

  /// No description provided for @profileContent.
  ///
  /// In en, this message translates to:
  /// **'My content'**
  String get profileContent;

  /// No description provided for @profileTrash.
  ///
  /// In en, this message translates to:
  /// **'Recycle bin'**
  String get profileTrash;

  /// No description provided for @profileAdmin.
  ///
  /// In en, this message translates to:
  /// **'Admin workspace'**
  String get profileAdmin;

  /// No description provided for @fabDiscussion.
  ///
  /// In en, this message translates to:
  /// **'Jump to discussion'**
  String get fabDiscussion;

  /// No description provided for @fabRefresh.
  ///
  /// In en, this message translates to:
  /// **'Refresh and return to top'**
  String get fabRefresh;

  /// No description provided for @contentRestore.
  ///
  /// In en, this message translates to:
  /// **'Restore'**
  String get contentRestore;

  /// No description provided for @contentDelete.
  ///
  /// In en, this message translates to:
  /// **'Delete'**
  String get contentDelete;

  /// No description provided for @contentPurge.
  ///
  /// In en, this message translates to:
  /// **'Delete permanently'**
  String get contentPurge;

  /// No description provided for @contentDeleteConfirm.
  ///
  /// In en, this message translates to:
  /// **'Content moves to the recycle bin and can be restored within 30 days when eligible.'**
  String get contentDeleteConfirm;

  /// No description provided for @contentPurgeConfirm.
  ///
  /// In en, this message translates to:
  /// **'This cannot be undone. Text and images will be permanently erased.'**
  String get contentPurgeConfirm;

  /// No description provided for @contentPassword.
  ///
  /// In en, this message translates to:
  /// **'Enter your current password to confirm'**
  String get contentPassword;

  /// No description provided for @contentSelected.
  ///
  /// In en, this message translates to:
  /// **'Selected'**
  String get contentSelected;

  /// No description provided for @contentSelectAll.
  ///
  /// In en, this message translates to:
  /// **'Select loaded items'**
  String get contentSelectAll;

  /// No description provided for @contentEmpty.
  ///
  /// In en, this message translates to:
  /// **'No content here yet'**
  String get contentEmpty;

  /// No description provided for @contentTrashHint.
  ///
  /// In en, this message translates to:
  /// **'Eligible content can be restored for 30 days. Moderated removals cannot be restored here.'**
  String get contentTrashHint;

  /// No description provided for @commonConfirm.
  ///
  /// In en, this message translates to:
  /// **'Confirm'**
  String get commonConfirm;

  /// No description provided for @adminUnavailable.
  ///
  /// In en, this message translates to:
  /// **'The admin console is unavailable. Check your permissions, session and connection, then retry.'**
  String get adminUnavailable;

  /// No description provided for @adminDownloadFailed.
  ///
  /// In en, this message translates to:
  /// **'Could not download the export. Please try again.'**
  String get adminDownloadFailed;

  /// No description provided for @publishGalleryTooMany.
  ///
  /// In en, this message translates to:
  /// **'Up to 9 images are supported. Use fewer images and try again.'**
  String get publishGalleryTooMany;

  /// No description provided for @profileActivity.
  ///
  /// In en, this message translates to:
  /// **'Activity'**
  String get profileActivity;

  /// No description provided for @profileBookmarks.
  ///
  /// In en, this message translates to:
  /// **'Bookmarks'**
  String get profileBookmarks;

  /// No description provided for @profileModeration.
  ///
  /// In en, this message translates to:
  /// **'Moderation workspace'**
  String get profileModeration;

  /// No description provided for @settingsCloseAccount.
  ///
  /// In en, this message translates to:
  /// **'Close account'**
  String get settingsCloseAccount;

  /// No description provided for @settingsCloseAccountWarning.
  ///
  /// In en, this message translates to:
  /// **'Account closure is irreversible and signs out all devices. Keep historical content under an anonymized identity, or request deletion of your content. Retention rules may preserve some content. Enter your current password to confirm.'**
  String get settingsCloseAccountWarning;

  /// No description provided for @settingsCloseKeepContent.
  ///
  /// In en, this message translates to:
  /// **'Keep anonymized content'**
  String get settingsCloseKeepContent;

  /// No description provided for @settingsCloseDeleteContent.
  ///
  /// In en, this message translates to:
  /// **'Request content deletion'**
  String get settingsCloseDeleteContent;

  /// No description provided for @publishUndo.
  ///
  /// In en, this message translates to:
  /// **'Undo'**
  String get publishUndo;

  /// No description provided for @publishRedo.
  ///
  /// In en, this message translates to:
  /// **'Redo'**
  String get publishRedo;

  /// No description provided for @publishHeading.
  ///
  /// In en, this message translates to:
  /// **'Heading · hold to pick level'**
  String get publishHeading;

  /// No description provided for @publishHeadingLevel1.
  ///
  /// In en, this message translates to:
  /// **'Heading 1'**
  String get publishHeadingLevel1;

  /// No description provided for @publishHeadingLevel2.
  ///
  /// In en, this message translates to:
  /// **'Heading 2'**
  String get publishHeadingLevel2;

  /// No description provided for @publishHeadingLevel3.
  ///
  /// In en, this message translates to:
  /// **'Heading 3'**
  String get publishHeadingLevel3;

  /// No description provided for @publishToolLink.
  ///
  /// In en, this message translates to:
  /// **'Insert link'**
  String get publishToolLink;

  /// No description provided for @publishLinkInvalid.
  ///
  /// In en, this message translates to:
  /// **'Enter a valid http, https or email link.'**
  String get publishLinkInvalid;

  /// No description provided for @publishPhotoLibrary.
  ///
  /// In en, this message translates to:
  /// **'Choose from library'**
  String get publishPhotoLibrary;

  /// No description provided for @publishCamera.
  ///
  /// In en, this message translates to:
  /// **'Take a photo'**
  String get publishCamera;

  /// No description provided for @settingsWebsiteName.
  ///
  /// In en, this message translates to:
  /// **'Website name'**
  String get settingsWebsiteName;

  /// No description provided for @settingsWebsite.
  ///
  /// In en, this message translates to:
  /// **'Website'**
  String get settingsWebsite;

  /// No description provided for @settingsSocialLinks.
  ///
  /// In en, this message translates to:
  /// **'Social links'**
  String get settingsSocialLinks;

  /// No description provided for @settingsProfileLanguage.
  ///
  /// In en, this message translates to:
  /// **'Profile language'**
  String get settingsProfileLanguage;

  /// No description provided for @settingsInvalidLink.
  ///
  /// In en, this message translates to:
  /// **'Enter a valid http or https link'**
  String get settingsInvalidLink;

  /// No description provided for @siteInfoTitle.
  ///
  /// In en, this message translates to:
  /// **'About the community'**
  String get siteInfoTitle;

  /// No description provided for @siteInfoAnalytics.
  ///
  /// In en, this message translates to:
  /// **'App visit statistics'**
  String get siteInfoAnalytics;

  /// No description provided for @siteInfoAnalyticsDescription.
  ///
  /// In en, this message translates to:
  /// **'Official Android, iOS and HarmonyOS releases connected to https://f.yourtj.de automatically collect public-page visits for guests and signed-in users. There is no statistics switch. New installations and upgrades use this policy, including when statistics were disabled in an older version. Debug builds, other servers, Web and desktop builds do not use this native collection channel.\n\nWhile the App is in the foreground, it sends fixed public-page categories, the YourTJ App marker, OS family and phone/tablet type to YourTJ’s own Umami service at umi.yourtj.de for visit statistics and the status page. It does not send accounts, credentials, device or advertising identifiers, post/course IDs, search terms or content. Campus, schedules, messages, notifications, profiles, login, settings, writing and administration pages are excluded.\n\nThe service receives your network IP and general client headers and may derive an approximate country, region or city. No GPS location is collected. Visitor estimates are not linked to accounts.\n\nBackgrounding stops sends and discards pending visits. Requests are not retried, and the App stores no visit queue or visitor identifier on disk. The analytics cache token exists only in memory. Delivered records follow the service’s retention settings and are not removed when you leave the App. The status page shows only coarse device, OS and client categories and aggregate counts.'**
  String get siteInfoAnalyticsDescription;

  /// No description provided for @siteInfoLinks.
  ///
  /// In en, this message translates to:
  /// **'Community links'**
  String get siteInfoLinks;

  /// No description provided for @siteInfoSponsors.
  ///
  /// In en, this message translates to:
  /// **'Supporters'**
  String get siteInfoSponsors;

  /// No description provided for @siteInfoTerms.
  ///
  /// In en, this message translates to:
  /// **'Terms of service'**
  String get siteInfoTerms;

  /// No description provided for @siteInfoPrivacy.
  ///
  /// In en, this message translates to:
  /// **'Privacy policy'**
  String get siteInfoPrivacy;

  /// No description provided for @siteInfoEmpty.
  ///
  /// In en, this message translates to:
  /// **'No public content yet'**
  String get siteInfoEmpty;

  /// No description provided for @settingsUsernameHint.
  ///
  /// In en, this message translates to:
  /// **'This is your sign-in name. Site naming rules apply.'**
  String get settingsUsernameHint;

  /// No description provided for @settingsUsernameUpdated.
  ///
  /// In en, this message translates to:
  /// **'Username updated'**
  String get settingsUsernameUpdated;

  /// No description provided for @settingsPresetAvatar.
  ///
  /// In en, this message translates to:
  /// **'Choose a preset avatar'**
  String get settingsPresetAvatar;

  /// No description provided for @coursesManagement.
  ///
  /// In en, this message translates to:
  /// **'Manage courses'**
  String get coursesManagement;

  /// No description provided for @coursesReviewModeration.
  ///
  /// In en, this message translates to:
  /// **'Review moderation'**
  String get coursesReviewModeration;

  /// No description provided for @settingsCover.
  ///
  /// In en, this message translates to:
  /// **'Profile cover'**
  String get settingsCover;

  /// No description provided for @settingsCoverDescription.
  ///
  /// In en, this message translates to:
  /// **'Choose an image and adjust the crop'**
  String get settingsCoverDescription;

  /// No description provided for @settingsCoverRemove.
  ///
  /// In en, this message translates to:
  /// **'Remove cover'**
  String get settingsCoverRemove;

  /// No description provided for @settingsCoverRemoveConfirm.
  ///
  /// In en, this message translates to:
  /// **'Your profile will use the default background.'**
  String get settingsCoverRemoveConfirm;

  /// No description provided for @settingsCoverMinSize.
  ///
  /// In en, this message translates to:
  /// **'Choose an image at least 1200 × 240 pixels'**
  String get settingsCoverMinSize;

  /// No description provided for @settingsCoverSafeArea.
  ///
  /// In en, this message translates to:
  /// **'The bright center is the main mobile view. The full width is preserved for wider screens.'**
  String get settingsCoverSafeArea;

  /// No description provided for @settingsCropHint.
  ///
  /// In en, this message translates to:
  /// **'Drag to reposition. Pinch to zoom.'**
  String get settingsCropHint;

  /// No description provided for @settingsCropPreview.
  ///
  /// In en, this message translates to:
  /// **'Image crop preview'**
  String get settingsCropPreview;

  /// No description provided for @settingsCropZoom.
  ///
  /// In en, this message translates to:
  /// **'Zoom'**
  String get settingsCropZoom;

  /// No description provided for @settingsCropReset.
  ///
  /// In en, this message translates to:
  /// **'Reset position'**
  String get settingsCropReset;

  /// No description provided for @settingsImageSaved.
  ///
  /// In en, this message translates to:
  /// **'Image updated'**
  String get settingsImageSaved;

  /// No description provided for @settingsImageTooLarge.
  ///
  /// In en, this message translates to:
  /// **'Image must be no larger than {maxMb} MB'**
  String settingsImageTooLarge(int maxMb);

  /// No description provided for @settingsOAuthUnavailable.
  ///
  /// In en, this message translates to:
  /// **'Not enabled on this site'**
  String get settingsOAuthUnavailable;

  /// No description provided for @settingsOAuthOpenBrowser.
  ///
  /// In en, this message translates to:
  /// **'Manage connections in browser'**
  String get settingsOAuthOpenBrowser;

  /// No description provided for @settingsOAuthBrowserHint.
  ///
  /// In en, this message translates to:
  /// **'Sign in as @{username} in the browser to connect an account. Connections refresh when you return to the app.'**
  String settingsOAuthBrowserHint(String username);

  /// No description provided for @commonRefresh.
  ///
  /// In en, this message translates to:
  /// **'Refresh'**
  String get commonRefresh;

  /// No description provided for @topicEarliest.
  ///
  /// In en, this message translates to:
  /// **'Earliest'**
  String get topicEarliest;

  /// No description provided for @topicLatest.
  ///
  /// In en, this message translates to:
  /// **'Latest'**
  String get topicLatest;

  /// No description provided for @topicEarlierReplies.
  ///
  /// In en, this message translates to:
  /// **'Load earlier replies'**
  String get topicEarlierReplies;

  /// No description provided for @topicHistory.
  ///
  /// In en, this message translates to:
  /// **'Revision history'**
  String get topicHistory;

  /// No description provided for @topicHistoryUnavailable.
  ///
  /// In en, this message translates to:
  /// **'This version is unavailable'**
  String get topicHistoryUnavailable;

  /// No description provided for @topicHistoryEmpty.
  ///
  /// In en, this message translates to:
  /// **'No revisions yet'**
  String get topicHistoryEmpty;

  /// No description provided for @topicDeleteConfirm.
  ///
  /// In en, this message translates to:
  /// **'Delete this content? Recoverable items can be found in the recycle bin.'**
  String get topicDeleteConfirm;

  /// No description provided for @topicModerateBan.
  ///
  /// In en, this message translates to:
  /// **'Hide content'**
  String get topicModerateBan;

  /// No description provided for @topicModerateUnban.
  ///
  /// In en, this message translates to:
  /// **'Restore visibility'**
  String get topicModerateUnban;

  /// No description provided for @topicModerateConfirm.
  ///
  /// In en, this message translates to:
  /// **'Change the visibility of this content?'**
  String get topicModerateConfirm;

  /// No description provided for @topicShare.
  ///
  /// In en, this message translates to:
  /// **'Share'**
  String get topicShare;

  /// No description provided for @topicEditReply.
  ///
  /// In en, this message translates to:
  /// **'Edit reply'**
  String get topicEditReply;

  /// No description provided for @topicOriginalReply.
  ///
  /// In en, this message translates to:
  /// **'Original reply'**
  String get topicOriginalReply;

  /// No description provided for @topicRemoved.
  ///
  /// In en, this message translates to:
  /// **'This content has been deleted or removed'**
  String get topicRemoved;

  /// No description provided for @topicBookmark.
  ///
  /// In en, this message translates to:
  /// **'Bookmark'**
  String get topicBookmark;

  /// No description provided for @topicBookmarked.
  ///
  /// In en, this message translates to:
  /// **'Remove bookmark'**
  String get topicBookmarked;

  /// No description provided for @topicLike.
  ///
  /// In en, this message translates to:
  /// **'Like'**
  String get topicLike;

  /// No description provided for @authEmailPrefix.
  ///
  /// In en, this message translates to:
  /// **'Email username'**
  String get authEmailPrefix;

  /// No description provided for @authEmailDomain.
  ///
  /// In en, this message translates to:
  /// **'Email domain'**
  String get authEmailDomain;

  /// No description provided for @authAgreePolicies.
  ///
  /// In en, this message translates to:
  /// **'I have read and agree to the published policies'**
  String get authAgreePolicies;

  /// No description provided for @authPasswordMismatch.
  ///
  /// In en, this message translates to:
  /// **'The passwords do not match'**
  String get authPasswordMismatch;

  /// No description provided for @schedulerWebTitle.
  ///
  /// In en, this message translates to:
  /// **'Explore the full course planner on the Web'**
  String get schedulerWebTitle;

  /// No description provided for @schedulerWebAction.
  ///
  /// In en, this message translates to:
  /// **'Open f.yourtj.de'**
  String get schedulerWebAction;

  /// No description provided for @schedulerPlanDisclaimer.
  ///
  /// In en, this message translates to:
  /// **'This is a course plan. Final enrolment is determined by the university.'**
  String get schedulerPlanDisclaimer;

  /// No description provided for @campusExploreCourses.
  ///
  /// In en, this message translates to:
  /// **'Find your next course through student reviews'**
  String get campusExploreCourses;

  /// No description provided for @campusPlanTitle.
  ///
  /// In en, this message translates to:
  /// **'Turn your course shortlist into a plan'**
  String get campusPlanTitle;

  /// No description provided for @campusPlanDescription.
  ///
  /// In en, this message translates to:
  /// **'Compare offerings and check conflicts before choosing.'**
  String get campusPlanDescription;

  /// No description provided for @loginGoogle.
  ///
  /// In en, this message translates to:
  /// **'Continue with Google'**
  String get loginGoogle;

  /// No description provided for @loginGithub.
  ///
  /// In en, this message translates to:
  /// **'Continue with GitHub'**
  String get loginGithub;

  /// No description provided for @wikiSearchUnavailable.
  ///
  /// In en, this message translates to:
  /// **'Search is unavailable. You can still browse the directory.'**
  String get wikiSearchUnavailable;

  /// No description provided for @wikiSearchHint.
  ///
  /// In en, this message translates to:
  /// **'Search campus knowledge'**
  String get wikiSearchHint;

  /// No description provided for @wikiExploreTitle.
  ///
  /// In en, this message translates to:
  /// **'Your campus companion'**
  String get wikiExploreTitle;

  /// No description provided for @notificationComment.
  ///
  /// In en, this message translates to:
  /// **'{actor} commented on your topic'**
  String notificationComment(String actor);

  /// No description provided for @notificationMention.
  ///
  /// In en, this message translates to:
  /// **'{actor} mentioned you'**
  String notificationMention(String actor);

  /// No description provided for @mentionListboxLabel.
  ///
  /// In en, this message translates to:
  /// **'Mention users'**
  String get mentionListboxLabel;

  /// No description provided for @mentionLoading.
  ///
  /// In en, this message translates to:
  /// **'Searching users…'**
  String get mentionLoading;

  /// No description provided for @mentionNoResults.
  ///
  /// In en, this message translates to:
  /// **'No matching users'**
  String get mentionNoResults;

  /// No description provided for @mentionSearchFailed.
  ///
  /// In en, this message translates to:
  /// **'User search failed, keep typing'**
  String get mentionSearchFailed;

  /// No description provided for @mentionKeepTyping.
  ///
  /// In en, this message translates to:
  /// **'Keep typing to search users'**
  String get mentionKeepTyping;

  /// No description provided for @mentionTagReplyTarget.
  ///
  /// In en, this message translates to:
  /// **'Replying to'**
  String get mentionTagReplyTarget;

  /// No description provided for @mentionTagTopicAuthor.
  ///
  /// In en, this message translates to:
  /// **'Topic author'**
  String get mentionTagTopicAuthor;

  /// No description provided for @mentionTagParticipant.
  ///
  /// In en, this message translates to:
  /// **'Participant'**
  String get mentionTagParticipant;

  /// No description provided for @mentionAgentLabel.
  ///
  /// In en, this message translates to:
  /// **'Bot'**
  String get mentionAgentLabel;

  /// No description provided for @notificationPostReply.
  ///
  /// In en, this message translates to:
  /// **'{actor} replied to you'**
  String notificationPostReply(String actor);

  /// No description provided for @notificationTopicPost.
  ///
  /// In en, this message translates to:
  /// **'{actor} posted a reply in a topic you follow'**
  String notificationTopicPost(String actor);

  /// No description provided for @notificationFollow.
  ///
  /// In en, this message translates to:
  /// **'{actor} followed you'**
  String notificationFollow(String actor);

  /// No description provided for @notificationLike.
  ///
  /// In en, this message translates to:
  /// **'{actor} liked your reply'**
  String notificationLike(String actor);

  /// No description provided for @notificationWikiUpdated.
  ///
  /// In en, this message translates to:
  /// **'A Wiki page you follow was updated'**
  String get notificationWikiUpdated;

  /// No description provided for @notificationBadge.
  ///
  /// In en, this message translates to:
  /// **'You earned the “{badge}” badge'**
  String notificationBadge(String badge);

  /// No description provided for @notificationNew.
  ///
  /// In en, this message translates to:
  /// **'You have a new system notification'**
  String get notificationNew;

  /// No description provided for @notificationSomeone.
  ///
  /// In en, this message translates to:
  /// **'Someone'**
  String get notificationSomeone;

  /// No description provided for @profileRoleAdmin.
  ///
  /// In en, this message translates to:
  /// **'Admin'**
  String get profileRoleAdmin;

  /// No description provided for @profileOnline.
  ///
  /// In en, this message translates to:
  /// **'Online'**
  String get profileOnline;

  /// No description provided for @profileAccountClosedBadge.
  ///
  /// In en, this message translates to:
  /// **'Deactivated'**
  String get profileAccountClosedBadge;

  /// No description provided for @profileAccountClosedTitle.
  ///
  /// In en, this message translates to:
  /// **'Account deactivated'**
  String get profileAccountClosedTitle;

  /// No description provided for @profileAccountClosedDescription.
  ///
  /// In en, this message translates to:
  /// **'This account has been deactivated. Historical content stays visible, but the profile is no longer accessible.'**
  String get profileAccountClosedDescription;

  /// No description provided for @profileJoinedAt.
  ///
  /// In en, this message translates to:
  /// **'Joined {date}'**
  String profileJoinedAt(String date);

  /// No description provided for @profileLastActive.
  ///
  /// In en, this message translates to:
  /// **'Last active {time}'**
  String profileLastActive(String time);

  /// No description provided for @profileActionSignup.
  ///
  /// In en, this message translates to:
  /// **'Joined the community'**
  String get profileActionSignup;

  /// No description provided for @profileActionPost.
  ///
  /// In en, this message translates to:
  /// **'Published a topic'**
  String get profileActionPost;

  /// No description provided for @profileActionLike.
  ///
  /// In en, this message translates to:
  /// **'Liked'**
  String get profileActionLike;

  /// No description provided for @profileActionFollow.
  ///
  /// In en, this message translates to:
  /// **'Followed'**
  String get profileActionFollow;

  /// No description provided for @profileActionComment.
  ///
  /// In en, this message translates to:
  /// **'Replied'**
  String get profileActionComment;

  /// No description provided for @replyQuoteExpand.
  ///
  /// In en, this message translates to:
  /// **'Show full quote'**
  String get replyQuoteExpand;

  /// No description provided for @replyQuoteCollapse.
  ///
  /// In en, this message translates to:
  /// **'Collapse quote'**
  String get replyQuoteCollapse;

  /// No description provided for @notificationBadgeUnnamed.
  ///
  /// In en, this message translates to:
  /// **'You earned a new badge'**
  String get notificationBadgeUnnamed;

  /// No description provided for @settingsAppLanguage.
  ///
  /// In en, this message translates to:
  /// **'App language'**
  String get settingsAppLanguage;

  /// No description provided for @settingsLanguageSystem.
  ///
  /// In en, this message translates to:
  /// **'Follow system'**
  String get settingsLanguageSystem;

  /// No description provided for @scheduleGradeYear.
  ///
  /// In en, this message translates to:
  /// **'Class of {year}'**
  String scheduleGradeYear(String year);

  /// No description provided for @schedulePeriods.
  ///
  /// In en, this message translates to:
  /// **'Periods'**
  String get schedulePeriods;

  /// No description provided for @scheduleWeeksLabel.
  ///
  /// In en, this message translates to:
  /// **'Weeks'**
  String get scheduleWeeksLabel;

  /// No description provided for @schedulePeriodRange.
  ///
  /// In en, this message translates to:
  /// **'Periods {range}'**
  String schedulePeriodRange(String range);

  /// No description provided for @courseCopyCreditUnit.
  ///
  /// In en, this message translates to:
  /// **'Credits'**
  String get courseCopyCreditUnit;

  /// No description provided for @courseCopyNoTeacher.
  ///
  /// In en, this message translates to:
  /// **'No teacher'**
  String get courseCopyNoTeacher;

  /// No description provided for @courseCopyCatalogEmptyTitle.
  ///
  /// In en, this message translates to:
  /// **'No courses yet'**
  String get courseCopyCatalogEmptyTitle;

  /// No description provided for @courseCopyCatalogEmptyDescription.
  ///
  /// In en, this message translates to:
  /// **'The course catalog has not been imported yet.'**
  String get courseCopyCatalogEmptyDescription;

  /// No description provided for @courseCopyNoFilterResults.
  ///
  /// In en, this message translates to:
  /// **'No courses match these filters.'**
  String get courseCopyNoFilterResults;

  /// No description provided for @courseCopyNoFilterResultsDescription.
  ///
  /// In en, this message translates to:
  /// **'Try adjusting or clearing filters to see more courses.'**
  String get courseCopyNoFilterResultsDescription;

  /// No description provided for @courseCopyClearSearch.
  ///
  /// In en, this message translates to:
  /// **'Clear search'**
  String get courseCopyClearSearch;

  /// No description provided for @courseCopyDone.
  ///
  /// In en, this message translates to:
  /// **'Done'**
  String get courseCopyDone;

  /// No description provided for @courseCopyNoOptions.
  ///
  /// In en, this message translates to:
  /// **'No options available'**
  String get courseCopyNoOptions;

  /// No description provided for @courseCopySelectedCount.
  ///
  /// In en, this message translates to:
  /// **'{count} selected'**
  String courseCopySelectedCount(int count);

  /// No description provided for @courseCopyInstructorInputHint.
  ///
  /// In en, this message translates to:
  /// **'Enter an instructor name and press enter'**
  String get courseCopyInstructorInputHint;

  /// No description provided for @courseCopyInstructorAdd.
  ///
  /// In en, this message translates to:
  /// **'Add'**
  String get courseCopyInstructorAdd;

  /// No description provided for @courseCopyInstructorEmptyHint.
  ///
  /// In en, this message translates to:
  /// **'Add instructors with the field above'**
  String get courseCopyInstructorEmptyHint;

  /// No description provided for @courseCopyAliasesLabel.
  ///
  /// In en, this message translates to:
  /// **'Aliases: '**
  String get courseCopyAliasesLabel;

  /// No description provided for @courseCopyLegacyNamesLabel.
  ///
  /// In en, this message translates to:
  /// **'Former name: '**
  String get courseCopyLegacyNamesLabel;

  /// No description provided for @courseCopyReviewScopeTeam.
  ///
  /// In en, this message translates to:
  /// **'Teaching Team'**
  String get courseCopyReviewScopeTeam;

  /// No description provided for @courseCopyReviewScopeCourse.
  ///
  /// In en, this message translates to:
  /// **'Course-level Reviews'**
  String get courseCopyReviewScopeCourse;

  /// No description provided for @courseCopyTeamInstructorsPrefix.
  ///
  /// In en, this message translates to:
  /// **'Teaching team · '**
  String get courseCopyTeamInstructorsPrefix;

  /// No description provided for @courseCopyTeamInstructorsSuffix.
  ///
  /// In en, this message translates to:
  /// **' ({count} teachers)'**
  String courseCopyTeamInstructorsSuffix(int count);

  /// No description provided for @courseCopyRatingTitle.
  ///
  /// In en, this message translates to:
  /// **'Course rating'**
  String get courseCopyRatingTitle;

  /// No description provided for @courseCopyRatingOutOf.
  ///
  /// In en, this message translates to:
  /// **'/ 5.0'**
  String get courseCopyRatingOutOf;

  /// No description provided for @courseCopyNoRatingQuiet.
  ///
  /// In en, this message translates to:
  /// **'No rating yet'**
  String get courseCopyNoRatingQuiet;

  /// No description provided for @courseCopyOfferingsEmpty.
  ///
  /// In en, this message translates to:
  /// **'No offerings yet.'**
  String get courseCopyOfferingsEmpty;

  /// No description provided for @courseCopyOfferingFocusLabel.
  ///
  /// In en, this message translates to:
  /// **'Showing reviews for this class only'**
  String get courseCopyOfferingFocusLabel;

  /// No description provided for @courseCopyOfferingFocusClear.
  ///
  /// In en, this message translates to:
  /// **'Show all reviews'**
  String get courseCopyOfferingFocusClear;

  /// No description provided for @courseCopySummaryGenerated.
  ///
  /// In en, this message translates to:
  /// **'Generated'**
  String get courseCopySummaryGenerated;

  /// No description provided for @courseCopySummaryKeywords.
  ///
  /// In en, this message translates to:
  /// **'Keywords'**
  String get courseCopySummaryKeywords;

  /// No description provided for @courseCopySummaryPros.
  ///
  /// In en, this message translates to:
  /// **'Pros'**
  String get courseCopySummaryPros;

  /// No description provided for @courseCopySummaryCons.
  ///
  /// In en, this message translates to:
  /// **'Cons'**
  String get courseCopySummaryCons;

  /// No description provided for @courseCopySummaryRepresentativeReviews.
  ///
  /// In en, this message translates to:
  /// **'Representative reviews'**
  String get courseCopySummaryRepresentativeReviews;

  /// No description provided for @courseCopySummarySentimentPositive.
  ///
  /// In en, this message translates to:
  /// **'Positive'**
  String get courseCopySummarySentimentPositive;

  /// No description provided for @courseCopySummarySentimentNeutral.
  ///
  /// In en, this message translates to:
  /// **'Neutral'**
  String get courseCopySummarySentimentNeutral;

  /// No description provided for @courseCopySummarySentimentNegative.
  ///
  /// In en, this message translates to:
  /// **'Negative'**
  String get courseCopySummarySentimentNegative;

  /// No description provided for @courseCopySummaryRefresh.
  ///
  /// In en, this message translates to:
  /// **'Refresh'**
  String get courseCopySummaryRefresh;

  /// No description provided for @courseCopySummaryExpand.
  ///
  /// In en, this message translates to:
  /// **'Expand'**
  String get courseCopySummaryExpand;

  /// No description provided for @courseCopySummaryCollapse.
  ///
  /// In en, this message translates to:
  /// **'Collapse'**
  String get courseCopySummaryCollapse;

  /// No description provided for @courseCopySummaryDisclaimer.
  ///
  /// In en, this message translates to:
  /// **'Generated by AI from student reviews. For reference only; not a course recommendation.'**
  String get courseCopySummaryDisclaimer;

  /// No description provided for @courseCopySummaryInsufficient.
  ///
  /// In en, this message translates to:
  /// **'Not enough reviews to generate an AI summary yet.'**
  String get courseCopySummaryInsufficient;

  /// No description provided for @courseCopySummaryLoadFailed.
  ///
  /// In en, this message translates to:
  /// **'Failed to generate the AI summary. Please try again later.'**
  String get courseCopySummaryLoadFailed;

  /// No description provided for @courseCopyWriteReviewTitle.
  ///
  /// In en, this message translates to:
  /// **'Write a review'**
  String get courseCopyWriteReviewTitle;

  /// No description provided for @courseCopyEditReviewTitle.
  ///
  /// In en, this message translates to:
  /// **'Edit review'**
  String get courseCopyEditReviewTitle;

  /// No description provided for @courseCopySelectOffering.
  ///
  /// In en, this message translates to:
  /// **'Select offering'**
  String get courseCopySelectOffering;

  /// No description provided for @courseCopyRatingLabel.
  ///
  /// In en, this message translates to:
  /// **'Rating'**
  String get courseCopyRatingLabel;

  /// No description provided for @courseCopyContentLabel.
  ///
  /// In en, this message translates to:
  /// **'Review'**
  String get courseCopyContentLabel;

  /// No description provided for @courseCopyContentPlaceholder.
  ///
  /// In en, this message translates to:
  /// **'Share your experience with the course, teaching quality, or grading…'**
  String get courseCopyContentPlaceholder;

  /// No description provided for @courseCopyRatingRequired.
  ///
  /// In en, this message translates to:
  /// **'Please choose a 1–5 star rating.'**
  String get courseCopyRatingRequired;

  /// No description provided for @courseCopyContentRequired.
  ///
  /// In en, this message translates to:
  /// **'Review content cannot be empty.'**
  String get courseCopyContentRequired;

  /// No description provided for @courseCopyAnonymousLabel.
  ///
  /// In en, this message translates to:
  /// **'Post anonymously (identity hidden from the public)'**
  String get courseCopyAnonymousLabel;

  /// No description provided for @courseCopyAnonymousTitle.
  ///
  /// In en, this message translates to:
  /// **'Post anonymously'**
  String get courseCopyAnonymousTitle;

  /// No description provided for @courseCopyAnonymousHint.
  ///
  /// In en, this message translates to:
  /// **'Your identity stays hidden'**
  String get courseCopyAnonymousHint;

  /// No description provided for @courseCopyPublishAs.
  ///
  /// In en, this message translates to:
  /// **'Posting as {name}'**
  String courseCopyPublishAs(String name);

  /// No description provided for @courseCopyPublishPublic.
  ///
  /// In en, this message translates to:
  /// **'Public identity'**
  String get courseCopyPublishPublic;

  /// No description provided for @courseCopySubmitSuccess.
  ///
  /// In en, this message translates to:
  /// **'Submitted'**
  String get courseCopySubmitSuccess;

  /// No description provided for @courseCopyUpdateSuccess.
  ///
  /// In en, this message translates to:
  /// **'Updated'**
  String get courseCopyUpdateSuccess;

  /// No description provided for @courseCopyDelete.
  ///
  /// In en, this message translates to:
  /// **'Delete'**
  String get courseCopyDelete;

  /// No description provided for @courseCopyDeleteReviewTitle.
  ///
  /// In en, this message translates to:
  /// **'Delete review'**
  String get courseCopyDeleteReviewTitle;

  /// No description provided for @courseCopyConfirmDeleteReview.
  ///
  /// In en, this message translates to:
  /// **'Delete this review? This cannot be undone.'**
  String get courseCopyConfirmDeleteReview;

  /// No description provided for @courseCopyReviewDeleted.
  ///
  /// In en, this message translates to:
  /// **'Review deleted'**
  String get courseCopyReviewDeleted;

  /// No description provided for @courseCopyOperationFailed.
  ///
  /// In en, this message translates to:
  /// **'Operation failed. Please try again later.'**
  String get courseCopyOperationFailed;

  /// No description provided for @courseCopyReviewsLoadFailed.
  ///
  /// In en, this message translates to:
  /// **'Failed to load reviews. Please try again later.'**
  String get courseCopyReviewsLoadFailed;

  /// No description provided for @courseCopyAuthorAnonymousLabel.
  ///
  /// In en, this message translates to:
  /// **'Anonymous'**
  String get courseCopyAuthorAnonymousLabel;

  /// No description provided for @courseCopyAuthorLegacyLabel.
  ///
  /// In en, this message translates to:
  /// **'Legacy anonymous review'**
  String get courseCopyAuthorLegacyLabel;

  /// No description provided for @courseCopyRelatedTeacherCoursesTitle.
  ///
  /// In en, this message translates to:
  /// **'Other courses by the same teachers'**
  String get courseCopyRelatedTeacherCoursesTitle;

  /// No description provided for @courseCopyRelatedOtherTeachersTitle.
  ///
  /// In en, this message translates to:
  /// **'Other teachers of this course'**
  String get courseCopyRelatedOtherTeachersTitle;

  /// No description provided for @courseCopyRelatedEmpty.
  ///
  /// In en, this message translates to:
  /// **'No related content'**
  String get courseCopyRelatedEmpty;

  /// No description provided for @courseCopyRelationEquivalent.
  ///
  /// In en, this message translates to:
  /// **'Equivalent'**
  String get courseCopyRelationEquivalent;

  /// No description provided for @courseCopyRelationRenamed.
  ///
  /// In en, this message translates to:
  /// **'Renamed'**
  String get courseCopyRelationRenamed;

  /// No description provided for @courseCopyRelationSplit.
  ///
  /// In en, this message translates to:
  /// **'Split'**
  String get courseCopyRelationSplit;

  /// No description provided for @courseCopyRelationMerged.
  ///
  /// In en, this message translates to:
  /// **'Merged'**
  String get courseCopyRelationMerged;

  /// No description provided for @courseCopyRelationRelated.
  ///
  /// In en, this message translates to:
  /// **'Related'**
  String get courseCopyRelationRelated;

  /// No description provided for @courseCopySummaryConsensusStrongRecommend.
  ///
  /// In en, this message translates to:
  /// **'Strongly recommended'**
  String get courseCopySummaryConsensusStrongRecommend;

  /// No description provided for @courseCopySummaryConsensusRecommend.
  ///
  /// In en, this message translates to:
  /// **'Recommended'**
  String get courseCopySummaryConsensusRecommend;

  /// No description provided for @courseCopySummaryConsensusNeutral.
  ///
  /// In en, this message translates to:
  /// **'Mixed'**
  String get courseCopySummaryConsensusNeutral;

  /// No description provided for @courseCopySummaryConsensusCautious.
  ///
  /// In en, this message translates to:
  /// **'Caution advised'**
  String get courseCopySummaryConsensusCautious;

  /// No description provided for @courseCopySummaryConsensusNotRecommend.
  ///
  /// In en, this message translates to:
  /// **'Not recommended'**
  String get courseCopySummaryConsensusNotRecommend;

  /// No description provided for @courseCopySummaryConsensusTextStrongRecommend.
  ///
  /// In en, this message translates to:
  /// **'Most students strongly recommend this course.'**
  String get courseCopySummaryConsensusTextStrongRecommend;

  /// No description provided for @courseCopySummaryConsensusTextRecommend.
  ///
  /// In en, this message translates to:
  /// **'Most students recommend this course.'**
  String get courseCopySummaryConsensusTextRecommend;

  /// No description provided for @courseCopySummaryConsensusTextNeutral.
  ///
  /// In en, this message translates to:
  /// **'Students have mixed opinions about this course.'**
  String get courseCopySummaryConsensusTextNeutral;

  /// No description provided for @courseCopySummaryConsensusTextCautious.
  ///
  /// In en, this message translates to:
  /// **'Most students advise caution before choosing this course.'**
  String get courseCopySummaryConsensusTextCautious;

  /// No description provided for @courseCopySummaryConsensusTextNotRecommend.
  ///
  /// In en, this message translates to:
  /// **'Most students do not recommend this course.'**
  String get courseCopySummaryConsensusTextNotRecommend;

  /// No description provided for @topicJoinDiscussion.
  ///
  /// In en, this message translates to:
  /// **'Join discussion'**
  String get topicJoinDiscussion;

  /// No description provided for @updateCheck.
  ///
  /// In en, this message translates to:
  /// **'Check for updates'**
  String get updateCheck;

  /// No description provided for @updateAvailable.
  ///
  /// In en, this message translates to:
  /// **'Update available'**
  String get updateAvailable;

  /// No description provided for @updateLatest.
  ///
  /// In en, this message translates to:
  /// **'You’re up to date'**
  String get updateLatest;

  /// No description provided for @updateFailed.
  ///
  /// In en, this message translates to:
  /// **'Unable to check or download updates. Please try again later.'**
  String get updateFailed;

  /// No description provided for @updateDownload.
  ///
  /// In en, this message translates to:
  /// **'Download update'**
  String get updateDownload;

  /// No description provided for @updateSkip.
  ///
  /// In en, this message translates to:
  /// **'Skip this version'**
  String get updateSkip;

  /// No description provided for @updateLater.
  ///
  /// In en, this message translates to:
  /// **'Later'**
  String get updateLater;

  /// No description provided for @updatePreparing.
  ///
  /// In en, this message translates to:
  /// **'Choosing the fastest download source…'**
  String get updatePreparing;

  /// No description provided for @updateDownloading.
  ///
  /// In en, this message translates to:
  /// **'Downloading…'**
  String get updateDownloading;

  /// No description provided for @updateReady.
  ///
  /// In en, this message translates to:
  /// **'Update verified and ready to install.'**
  String get updateReady;

  /// No description provided for @updateInstall.
  ///
  /// In en, this message translates to:
  /// **'Install update'**
  String get updateInstall;

  /// No description provided for @updatePermission.
  ///
  /// In en, this message translates to:
  /// **'Allow YourTJ to install apps, then return and tap Install again.'**
  String get updatePermission;

  /// No description provided for @updateRetry.
  ///
  /// In en, this message translates to:
  /// **'Retry'**
  String get updateRetry;

  /// No description provided for @updateCancelDownload.
  ///
  /// In en, this message translates to:
  /// **'Cancel download'**
  String get updateCancelDownload;

  /// No description provided for @updateIncomplete.
  ///
  /// In en, this message translates to:
  /// **'The update didn’t finish. Check your connection and try again.'**
  String get updateIncomplete;

  /// No description provided for @updateOpenAppStore.
  ///
  /// In en, this message translates to:
  /// **'View on App Store'**
  String get updateOpenAppStore;

  /// No description provided for @updateOpenTestFlight.
  ///
  /// In en, this message translates to:
  /// **'View TestFlight in App Store'**
  String get updateOpenTestFlight;

  /// No description provided for @updateTestFlightInstructions.
  ///
  /// In en, this message translates to:
  /// **'This opens TestFlight\'s App Store page. If TestFlight is installed, open it and check YourTJ for the beta update.'**
  String get updateTestFlightInstructions;

  /// No description provided for @updateOpenPermissionSettings.
  ///
  /// In en, this message translates to:
  /// **'Open install permission settings'**
  String get updateOpenPermissionSettings;

  /// No description provided for @updateChannelUnknown.
  ///
  /// In en, this message translates to:
  /// **'Update channel could not be verified. You can still view release history in About.'**
  String get updateChannelUnknown;

  /// No description provided for @releaseNotes.
  ///
  /// In en, this message translates to:
  /// **'What’s new'**
  String get releaseNotes;

  /// No description provided for @releaseNotesHistory.
  ///
  /// In en, this message translates to:
  /// **'Release history'**
  String get releaseNotesHistory;

  /// No description provided for @releaseNotesEmpty.
  ///
  /// In en, this message translates to:
  /// **'No release notes are available right now.'**
  String get releaseNotesEmpty;

  /// No description provided for @releaseNotesEarlier.
  ///
  /// In en, this message translates to:
  /// **'Includes other improvements from earlier versions.'**
  String get releaseNotesEarlier;

  /// No description provided for @releaseNotesIncomplete.
  ///
  /// In en, this message translates to:
  /// **'Earlier release notes are incomplete. This prompt shows notes for the target release only.'**
  String get releaseNotesIncomplete;

  /// No description provided for @releaseHistoryIncomplete.
  ///
  /// In en, this message translates to:
  /// **'The available history is incomplete for this release channel.'**
  String get releaseHistoryIncomplete;

  /// No description provided for @releaseNotesMore.
  ///
  /// In en, this message translates to:
  /// **'Show all updates'**
  String get releaseNotesMore;

  /// No description provided for @releaseNotesFewer.
  ///
  /// In en, this message translates to:
  /// **'Show fewer'**
  String get releaseNotesFewer;

  /// No description provided for @releaseNotesShowRemaining.
  ///
  /// In en, this message translates to:
  /// **'{count, plural, =1{Show 1 more update} other{Show {count} more updates}}'**
  String releaseNotesShowRemaining(int count);

  /// No description provided for @releaseNotesRequired.
  ///
  /// In en, this message translates to:
  /// **'Required'**
  String get releaseNotesRequired;

  /// No description provided for @releaseNotesHistoryError.
  ///
  /// In en, this message translates to:
  /// **'Release history is temporarily unavailable.'**
  String get releaseNotesHistoryError;

  /// No description provided for @releaseNotesKindFeature.
  ///
  /// In en, this message translates to:
  /// **'New'**
  String get releaseNotesKindFeature;

  /// No description provided for @releaseNotesKindImprovement.
  ///
  /// In en, this message translates to:
  /// **'Improved'**
  String get releaseNotesKindImprovement;

  /// No description provided for @releaseNotesKindFix.
  ///
  /// In en, this message translates to:
  /// **'Fixed'**
  String get releaseNotesKindFix;

  /// No description provided for @releaseNotesKindSecurity.
  ///
  /// In en, this message translates to:
  /// **'Security'**
  String get releaseNotesKindSecurity;

  /// No description provided for @settingsPushConsent.
  ///
  /// In en, this message translates to:
  /// **'Enable system notifications via Apple (iOS) or JPush and device vendors (Android). These services process push identifiers and notification content.'**
  String get settingsPushConsent;

  /// No description provided for @settingsPushUnsupported.
  ///
  /// In en, this message translates to:
  /// **'Push is not configured in this build'**
  String get settingsPushUnsupported;

  /// No description provided for @settingsPushServerDisabled.
  ///
  /// In en, this message translates to:
  /// **'The server has not enabled this delivery channel. Tap to retry.'**
  String get settingsPushServerDisabled;

  /// No description provided for @settingsPushFailed.
  ///
  /// In en, this message translates to:
  /// **'Push registration failed. Check your connection and tap to retry.'**
  String get settingsPushFailed;

  /// No description provided for @settingsPushPrivacy.
  ///
  /// In en, this message translates to:
  /// **'JPush privacy policy (Android)'**
  String get settingsPushPrivacy;

  /// No description provided for @accountFollowing.
  ///
  /// In en, this message translates to:
  /// **'Following'**
  String get accountFollowing;

  /// No description provided for @accountFollowers.
  ///
  /// In en, this message translates to:
  /// **'Followers'**
  String get accountFollowers;

  /// No description provided for @publishMomentHint.
  ///
  /// In en, this message translates to:
  /// **'Share a moment from campus life'**
  String get publishMomentHint;

  /// No description provided for @publishArticleHint.
  ///
  /// In en, this message translates to:
  /// **'Share your experience, stories and ideas'**
  String get publishArticleHint;

  /// No description provided for @publishQuestionHint.
  ///
  /// In en, this message translates to:
  /// **'Ask a question and explore it together'**
  String get publishQuestionHint;

  /// No description provided for @accountContent.
  ///
  /// In en, this message translates to:
  /// **'My content'**
  String get accountContent;

  /// No description provided for @commonEndOfList.
  ///
  /// In en, this message translates to:
  /// **'You’re all caught up'**
  String get commonEndOfList;

  /// No description provided for @campusTools.
  ///
  /// In en, this message translates to:
  /// **'Campus tools'**
  String get campusTools;

  /// No description provided for @campusCoursesTitle.
  ///
  /// In en, this message translates to:
  /// **'Discover courses'**
  String get campusCoursesTitle;

  /// No description provided for @campusCoursesEmpty.
  ///
  /// In en, this message translates to:
  /// **'No course reviews yet. Explore the course catalog.'**
  String get campusCoursesEmpty;

  /// No description provided for @notificationsEmptyDescription.
  ///
  /// In en, this message translates to:
  /// **'Replies, mentions and follows will appear here. Explore what’s new on campus.'**
  String get notificationsEmptyDescription;

  /// No description provided for @draftsEmptyDescription.
  ///
  /// In en, this message translates to:
  /// **'Save unfinished ideas as drafts and come back when you’re ready.'**
  String get draftsEmptyDescription;

  /// No description provided for @messagesSending.
  ///
  /// In en, this message translates to:
  /// **'Sending…'**
  String get messagesSending;

  /// No description provided for @messagesSent.
  ///
  /// In en, this message translates to:
  /// **'Sent'**
  String get messagesSent;

  /// No description provided for @messagesFailed.
  ///
  /// In en, this message translates to:
  /// **'Not sent'**
  String get messagesFailed;

  /// No description provided for @messagesRetry.
  ///
  /// In en, this message translates to:
  /// **'Retry sending'**
  String get messagesRetry;

  /// No description provided for @draftLocalSaved.
  ///
  /// In en, this message translates to:
  /// **'Saved on this device'**
  String get draftLocalSaved;

  /// No description provided for @draftLocalSaving.
  ///
  /// In en, this message translates to:
  /// **'Saving…'**
  String get draftLocalSaving;

  /// No description provided for @draftLocalSaveFailed.
  ///
  /// In en, this message translates to:
  /// **'Could not save locally. Try again.'**
  String get draftLocalSaveFailed;

  /// No description provided for @draftLocalRestored.
  ///
  /// In en, this message translates to:
  /// **'Your unfinished draft has been restored'**
  String get draftLocalRestored;

  /// No description provided for @draftLocalSection.
  ///
  /// In en, this message translates to:
  /// **'On this device'**
  String get draftLocalSection;

  /// No description provided for @draftCloudSection.
  ///
  /// In en, this message translates to:
  /// **'Cloud drafts'**
  String get draftCloudSection;

  /// No description provided for @draftKeepAndLeave.
  ///
  /// In en, this message translates to:
  /// **'Save and leave'**
  String get draftKeepAndLeave;

  /// No description provided for @draftDeleteLocal.
  ///
  /// In en, this message translates to:
  /// **'Delete local draft'**
  String get draftDeleteLocal;

  /// No description provided for @draftLocalOnly.
  ///
  /// In en, this message translates to:
  /// **'Stored only on this device'**
  String get draftLocalOnly;

  /// No description provided for @searchRecent.
  ///
  /// In en, this message translates to:
  /// **'Recent searches'**
  String get searchRecent;

  /// No description provided for @searchClearRecent.
  ///
  /// In en, this message translates to:
  /// **'Clear history'**
  String get searchClearRecent;

  /// No description provided for @searchCourses.
  ///
  /// In en, this message translates to:
  /// **'Search courses'**
  String get searchCourses;

  /// No description provided for @searchWiki.
  ///
  /// In en, this message translates to:
  /// **'Search Wiki'**
  String get searchWiki;

  /// No description provided for @searchIdleHint.
  ///
  /// In en, this message translates to:
  /// **'Search topics, users and categories. Your recent searches will appear here.'**
  String get searchIdleHint;

  /// No description provided for @searchFor.
  ///
  /// In en, this message translates to:
  /// **'Search for “{query}”'**
  String searchFor(String query);

  /// No description provided for @searchCoursesFor.
  ///
  /// In en, this message translates to:
  /// **'Search courses for “{query}”'**
  String searchCoursesFor(String query);

  /// No description provided for @searchWikiFor.
  ///
  /// In en, this message translates to:
  /// **'Search the Wiki for “{query}”'**
  String searchWikiFor(String query);

  /// No description provided for @searchRemoveRecent.
  ///
  /// In en, this message translates to:
  /// **'Remove from recent searches'**
  String get searchRemoveRecent;

  /// No description provided for @searchSeeAll.
  ///
  /// In en, this message translates to:
  /// **'See all'**
  String get searchSeeAll;

  /// No description provided for @searchNoResults.
  ///
  /// In en, this message translates to:
  /// **'No results for “{query}”'**
  String searchNoResults(String query);

  /// No description provided for @searchNoResultsHint.
  ///
  /// In en, this message translates to:
  /// **'Try different keywords, or search courses and the Wiki.'**
  String get searchNoResultsHint;

  /// No description provided for @refreshFailedRetained.
  ///
  /// In en, this message translates to:
  /// **'Refresh failed. Your current content is still here.'**
  String get refreshFailedRetained;

  /// No description provided for @scheduleOpenWebShort.
  ///
  /// In en, this message translates to:
  /// **'Web version'**
  String get scheduleOpenWebShort;

  /// No description provided for @settingsProfileLinks.
  ///
  /// In en, this message translates to:
  /// **'Website and social links'**
  String get settingsProfileLinks;

  /// No description provided for @settingsAvatarSources.
  ///
  /// In en, this message translates to:
  /// **'Choose a preset or upload a photo'**
  String get settingsAvatarSources;

  /// No description provided for @settingsEmailChangeStaged.
  ///
  /// In en, this message translates to:
  /// **'An activation email was sent to your new address. Check your inbox to activate it.'**
  String get settingsEmailChangeStaged;

  /// No description provided for @settingsEmailPending.
  ///
  /// In en, this message translates to:
  /// **'Awaiting confirmation: {email}'**
  String settingsEmailPending(String email);

  /// No description provided for @campusOfficialTitle.
  ///
  /// In en, this message translates to:
  /// **'My campus · official identity'**
  String get campusOfficialTitle;

  /// No description provided for @campusOfficialSubtitle.
  ///
  /// In en, this message translates to:
  /// **'Connect Tongji for your timetable, grades and campus notices'**
  String get campusOfficialSubtitle;

  /// No description provided for @campusToday.
  ///
  /// In en, this message translates to:
  /// **'Today'**
  String get campusToday;

  /// No description provided for @campusTimetable.
  ///
  /// In en, this message translates to:
  /// **'School timetable'**
  String get campusTimetable;

  /// No description provided for @campusAcademics.
  ///
  /// In en, this message translates to:
  /// **'Academic records'**
  String get campusAcademics;

  /// No description provided for @campusMessages.
  ///
  /// In en, this message translates to:
  /// **'School notices'**
  String get campusMessages;

  /// No description provided for @campusCalendars.
  ///
  /// In en, this message translates to:
  /// **'Calendars'**
  String get campusCalendars;

  /// No description provided for @campusConnection.
  ///
  /// In en, this message translates to:
  /// **'Connection'**
  String get campusConnection;

  /// No description provided for @campusExplore.
  ///
  /// In en, this message translates to:
  /// **'Explore campus'**
  String get campusExplore;

  /// No description provided for @campusTodayCourses.
  ///
  /// In en, this message translates to:
  /// **'Today’s classes'**
  String get campusTodayCourses;

  /// No description provided for @campusNoClasses.
  ///
  /// In en, this message translates to:
  /// **'No classes today. Enjoy your day.'**
  String get campusNoClasses;

  /// No description provided for @campusNoNotices.
  ///
  /// In en, this message translates to:
  /// **'No campus notices yet'**
  String get campusNoNotices;

  /// No description provided for @campusAllNotices.
  ///
  /// In en, this message translates to:
  /// **'All notices'**
  String get campusAllNotices;

  /// No description provided for @campusBind.
  ///
  /// In en, this message translates to:
  /// **'Connect Tongji identity'**
  String get campusBind;

  /// No description provided for @campusReauthorize.
  ///
  /// In en, this message translates to:
  /// **'Update school authorization'**
  String get campusReauthorize;

  /// No description provided for @campusReplace.
  ///
  /// In en, this message translates to:
  /// **'Change linked identity'**
  String get campusReplace;

  /// No description provided for @campusUnbind.
  ///
  /// In en, this message translates to:
  /// **'Unlink identity'**
  String get campusUnbind;

  /// No description provided for @campusUnbindBody.
  ///
  /// In en, this message translates to:
  /// **'This removes campus credentials and disables sign-in with this Tongji identity. Your email and forum content remain. Use email password recovery to set a password, or link an identity again.'**
  String get campusUnbindBody;

  /// No description provided for @campusConfirmBinding.
  ///
  /// In en, this message translates to:
  /// **'Confirm connection'**
  String get campusConfirmBinding;

  /// No description provided for @campusConfirmUpdate.
  ///
  /// In en, this message translates to:
  /// **'Confirm authorization update'**
  String get campusConfirmUpdate;

  /// No description provided for @campusConfirmBody.
  ///
  /// In en, this message translates to:
  /// **'Verify the school identity before confirming. It will be usable for sign-in, replacing any previous linked identity. Your account email stays unchanged.'**
  String get campusConfirmBody;

  /// No description provided for @campusPrivacy.
  ///
  /// In en, this message translates to:
  /// **'One account, one school identity. Name, calendar and timetable snapshots are stored on this device for offline use. You can clear them below.'**
  String get campusPrivacy;

  /// No description provided for @campusDisabled.
  ///
  /// In en, this message translates to:
  /// **'Campus connection is not enabled on this site'**
  String get campusDisabled;

  /// No description provided for @campusUnavailable.
  ///
  /// In en, this message translates to:
  /// **'School data is temporarily unavailable. Try again later.'**
  String get campusUnavailable;

  /// No description provided for @campusUpstreamUnavailable.
  ///
  /// In en, this message translates to:
  /// **'School services are temporarily unavailable. Try again later.'**
  String get campusUpstreamUnavailable;

  /// No description provided for @campusRulesAIUnavailable.
  ///
  /// In en, this message translates to:
  /// **'AI is unavailable. Check the model connection in AI course summaries, or add rules manually.'**
  String get campusRulesAIUnavailable;

  /// No description provided for @campusRulesAIOutput.
  ///
  /// In en, this message translates to:
  /// **'AI did not return valid rules. Add complete dates and explicit makeup mappings, or edit manually.'**
  String get campusRulesAIOutput;

  /// No description provided for @campusRulesLimited.
  ///
  /// In en, this message translates to:
  /// **'Too many AI requests. Try again later.'**
  String get campusRulesLimited;

  /// No description provided for @campusNoData.
  ///
  /// In en, this message translates to:
  /// **'No records yet'**
  String get campusNoData;

  /// No description provided for @campusAuthRequired.
  ///
  /// In en, this message translates to:
  /// **'School authorization needs updating. Your identity remains linked.'**
  String get campusAuthRequired;

  /// No description provided for @campusIdentityConflict.
  ///
  /// In en, this message translates to:
  /// **'This identity is already linked, or the connection changed. Refresh and retry.'**
  String get campusIdentityConflict;

  /// No description provided for @campusAuthExpired.
  ///
  /// In en, this message translates to:
  /// **'This authorization attempt expired. Please start again.'**
  String get campusAuthExpired;

  /// No description provided for @campusMessageUnavailable.
  ///
  /// In en, this message translates to:
  /// **'This notice is unavailable. Refresh the list.'**
  String get campusMessageUnavailable;

  /// No description provided for @campusMorning.
  ///
  /// In en, this message translates to:
  /// **'Good morning'**
  String get campusMorning;

  /// No description provided for @campusNoon.
  ///
  /// In en, this message translates to:
  /// **'Good afternoon'**
  String get campusNoon;

  /// No description provided for @campusAfternoon.
  ///
  /// In en, this message translates to:
  /// **'Good afternoon'**
  String get campusAfternoon;

  /// No description provided for @campusEvening.
  ///
  /// In en, this message translates to:
  /// **'Good evening'**
  String get campusEvening;

  /// No description provided for @campusNight.
  ///
  /// In en, this message translates to:
  /// **'Up late?'**
  String get campusNight;

  /// No description provided for @campusWish1.
  ///
  /// In en, this message translates to:
  /// **'May your inspiration be more reliable than campus Wi-Fi.'**
  String get campusWish1;

  /// No description provided for @campusWish2.
  ///
  /// In en, this message translates to:
  /// **'Good luck is on its way. It might be waiting at a red light.'**
  String get campusWish2;

  /// No description provided for @campusWish3.
  ///
  /// In en, this message translates to:
  /// **'Why was the maths book sad? It had too many problems.'**
  String get campusWish3;

  /// No description provided for @campusWish4.
  ///
  /// In en, this message translates to:
  /// **'Take your time. Trees don’t grow tall in a day either.'**
  String get campusWish4;

  /// No description provided for @campusAnotherWish.
  ///
  /// In en, this message translates to:
  /// **'Another thought'**
  String get campusAnotherWish;

  /// No description provided for @campusWeekUnknown.
  ///
  /// In en, this message translates to:
  /// **'Teaching week unavailable'**
  String get campusWeekUnknown;

  /// No description provided for @campusCreditProgress.
  ///
  /// In en, this message translates to:
  /// **'Credit progress'**
  String get campusCreditProgress;

  /// No description provided for @campusGradeTrend.
  ///
  /// In en, this message translates to:
  /// **'GPA by semester'**
  String get campusGradeTrend;

  /// No description provided for @campusCet.
  ///
  /// In en, this message translates to:
  /// **'CET results'**
  String get campusCet;

  /// No description provided for @campusCourses.
  ///
  /// In en, this message translates to:
  /// **'Course results'**
  String get campusCourses;

  /// No description provided for @campusSchoolLogin.
  ///
  /// In en, this message translates to:
  /// **'School sign-in'**
  String get campusSchoolLogin;

  /// No description provided for @campusUpstreamGaps.
  ///
  /// In en, this message translates to:
  /// **'Sports, health and course changes are not available. This client has no exam permission.'**
  String get campusUpstreamGaps;

  /// No description provided for @campusExportCalendar.
  ///
  /// In en, this message translates to:
  /// **'Export course calendar'**
  String get campusExportCalendar;

  /// No description provided for @campusExportingCalendar.
  ///
  /// In en, this message translates to:
  /// **'Exporting…'**
  String get campusExportingCalendar;

  /// No description provided for @campusExportCalendarHint.
  ///
  /// In en, this message translates to:
  /// **'Export the whole term as an .ics file to save or share with a calendar app. This snapshot does not sync timetable changes. The file contains courses and locations.'**
  String get campusExportCalendarHint;

  /// No description provided for @campusCalendarIncomplete.
  ///
  /// In en, this message translates to:
  /// **'Term dates, teaching weeks or class times are incomplete. Refresh and try again.'**
  String get campusCalendarIncomplete;

  /// No description provided for @campusCalendarEmpty.
  ///
  /// In en, this message translates to:
  /// **'There are no scheduled classes to export this term.'**
  String get campusCalendarEmpty;

  /// No description provided for @campusApplyAdjustments.
  ///
  /// In en, this message translates to:
  /// **'Apply holiday adjustments'**
  String get campusApplyAdjustments;

  /// No description provided for @campusApplyAdjustmentsHint.
  ///
  /// In en, this message translates to:
  /// **'Use administrator-confirmed holidays and makeup dates; otherwise use the original timetable.'**
  String get campusApplyAdjustmentsHint;

  /// No description provided for @campusCalendarRules.
  ///
  /// In en, this message translates to:
  /// **'View published adjustments'**
  String get campusCalendarRules;

  /// No description provided for @campusCalendarRulesHint.
  ///
  /// In en, this message translates to:
  /// **'Today’s classes and exports with adjustments enabled use published rules. The weekly grid keeps the original timetable. Refresh or export to read the latest rules.'**
  String get campusCalendarRulesHint;

  /// No description provided for @campusNoCalendarRules.
  ///
  /// In en, this message translates to:
  /// **'No adjustments are published. The original timetable will be exported.'**
  String get campusNoCalendarRules;

  /// No description provided for @campusMakeupDate.
  ///
  /// In en, this message translates to:
  /// **'Classes from {original} move to {actual}'**
  String campusMakeupDate(String original, String actual);

  /// No description provided for @loginTongji.
  ///
  /// In en, this message translates to:
  /// **'Continue with Tongji SSO'**
  String get loginTongji;

  /// No description provided for @loginTongjiHint.
  ///
  /// In en, this message translates to:
  /// **'After your first school verification, choose a username and password to register. Your student-ID@tongji.edu.cn and campus connection are verified without another email challenge.'**
  String get loginTongjiHint;

  /// No description provided for @loginTongjiPolicies.
  ///
  /// In en, this message translates to:
  /// **'By continuing, you agree to the published policies:'**
  String get loginTongjiPolicies;

  /// No description provided for @linkPreviewExternalTitle.
  ///
  /// In en, this message translates to:
  /// **'Leaving YourTJ'**
  String get linkPreviewExternalTitle;

  /// No description provided for @linkPreviewExternalBody.
  ///
  /// In en, this message translates to:
  /// **'You are going to {domain}. Check the address before entering account, verification, or payment details.'**
  String linkPreviewExternalBody(String domain);

  /// No description provided for @linkPreviewRememberDomain.
  ///
  /// In en, this message translates to:
  /// **'Do not ask again for this domain during this session'**
  String get linkPreviewRememberDomain;

  /// No description provided for @linkPreviewContinue.
  ///
  /// In en, this message translates to:
  /// **'Continue'**
  String get linkPreviewContinue;

  /// No description provided for @linkPreviewAuthorArtist.
  ///
  /// In en, this message translates to:
  /// **'Artist: {author}'**
  String linkPreviewAuthorArtist(String author);

  /// No description provided for @linkPreviewAuthorUploader.
  ///
  /// In en, this message translates to:
  /// **'Uploader: {author}'**
  String linkPreviewAuthorUploader(String author);

  /// No description provided for @linkPreviewCampusFallbackTitle.
  ///
  /// In en, this message translates to:
  /// **'Campus network'**
  String get linkPreviewCampusFallbackTitle;

  /// No description provided for @linkPreviewCampusFallbackDescription.
  ///
  /// In en, this message translates to:
  /// **'Requires campus network access'**
  String get linkPreviewCampusFallbackDescription;

  /// No description provided for @linkPreviewPlatformAppleMusic.
  ///
  /// In en, this message translates to:
  /// **'Apple Music'**
  String get linkPreviewPlatformAppleMusic;

  /// No description provided for @linkPreviewPlatformBilibili.
  ///
  /// In en, this message translates to:
  /// **'Bilibili'**
  String get linkPreviewPlatformBilibili;

  /// No description provided for @linkPreviewResourceTypeAlbum.
  ///
  /// In en, this message translates to:
  /// **'Album'**
  String get linkPreviewResourceTypeAlbum;

  /// No description provided for @linkPreviewResourceTypeSong.
  ///
  /// In en, this message translates to:
  /// **'Song'**
  String get linkPreviewResourceTypeSong;

  /// No description provided for @linkPreviewResourceTypeVideo.
  ///
  /// In en, this message translates to:
  /// **'Video'**
  String get linkPreviewResourceTypeVideo;

  /// No description provided for @campusTodayMakeup.
  ///
  /// In en, this message translates to:
  /// **'{name}: today follows the timetable for {date}.'**
  String campusTodayMakeup(String name, String date);

  /// No description provided for @campusTodayHoliday.
  ///
  /// In en, this message translates to:
  /// **'{name}: no classes today.'**
  String campusTodayHoliday(String name);

  /// No description provided for @campusTodayMoved.
  ///
  /// In en, this message translates to:
  /// **'{name}: today’s classes have moved to another date.'**
  String campusTodayMoved(String name);

  /// No description provided for @campusRulesUnavailable.
  ///
  /// In en, this message translates to:
  /// **'Holiday rules could not be loaded. Retry later, or disable adjustments to export the original timetable.'**
  String get campusRulesUnavailable;

  /// No description provided for @planSyncTitle.
  ///
  /// In en, this message translates to:
  /// **'Resolve plan conflicts'**
  String get planSyncTitle;

  /// No description provided for @planSyncBody.
  ///
  /// In en, this message translates to:
  /// **'Another device changed these items too. Choose each value to keep; other changes merge automatically.'**
  String get planSyncBody;

  /// No description provided for @planSyncLocal.
  ///
  /// In en, this message translates to:
  /// **'Keep local'**
  String get planSyncLocal;

  /// No description provided for @planSyncRemote.
  ///
  /// In en, this message translates to:
  /// **'Use cloud'**
  String get planSyncRemote;

  /// No description provided for @planSyncDeleted.
  ///
  /// In en, this message translates to:
  /// **'Deleted'**
  String get planSyncDeleted;

  /// No description provided for @planSyncPlan.
  ///
  /// In en, this message translates to:
  /// **'Plan'**
  String get planSyncPlan;

  /// No description provided for @planSyncName.
  ///
  /// In en, this message translates to:
  /// **'Name'**
  String get planSyncName;

  /// No description provided for @planSyncCreatedAt.
  ///
  /// In en, this message translates to:
  /// **'Created'**
  String get planSyncCreatedAt;

  /// No description provided for @planSyncCourse.
  ///
  /// In en, this message translates to:
  /// **'Course'**
  String get planSyncCourse;

  /// No description provided for @planSyncEvent.
  ///
  /// In en, this message translates to:
  /// **'Custom event'**
  String get planSyncEvent;

  /// No description provided for @planSyncLabel.
  ///
  /// In en, this message translates to:
  /// **'Event name'**
  String get planSyncLabel;

  /// No description provided for @planSyncDay.
  ///
  /// In en, this message translates to:
  /// **'Day'**
  String get planSyncDay;

  /// No description provided for @planSyncSections.
  ///
  /// In en, this message translates to:
  /// **'Periods'**
  String get planSyncSections;

  /// No description provided for @planSyncWeeks.
  ///
  /// In en, this message translates to:
  /// **'Weeks'**
  String get planSyncWeeks;

  /// No description provided for @planSyncApply.
  ///
  /// In en, this message translates to:
  /// **'Merge and save'**
  String get planSyncApply;

  /// No description provided for @planSyncDrafts.
  ///
  /// In en, this message translates to:
  /// **'Recovery drafts'**
  String get planSyncDrafts;

  /// No description provided for @planSyncDraftHint.
  ///
  /// In en, this message translates to:
  /// **'These drafts stay on this device and do not use cloud plan slots. Restoring creates a new plan.'**
  String get planSyncDraftHint;

  /// No description provided for @planSyncRestore.
  ///
  /// In en, this message translates to:
  /// **'Restore as new plan'**
  String get planSyncRestore;

  /// No description provided for @planSyncAdopt.
  ///
  /// In en, this message translates to:
  /// **'Sync this device’s local plans to this account'**
  String get planSyncAdopt;

  /// No description provided for @planSyncAdoptHint.
  ///
  /// In en, this message translates to:
  /// **'These local plans do not yet belong to this account. Confirm before uploading.'**
  String get planSyncAdoptHint;

  /// No description provided for @planSyncCapacity.
  ///
  /// In en, this message translates to:
  /// **'The cloud holds at most ten plans. Free a slot and retry.'**
  String get planSyncCapacity;

  /// No description provided for @planSyncRejected.
  ///
  /// In en, this message translates to:
  /// **'Saving was rejected. The account cannot write or the plan data failed validation.'**
  String get planSyncRejected;

  /// No description provided for @planSyncArchived.
  ///
  /// In en, this message translates to:
  /// **'Local changes were saved as a recovery draft.'**
  String get planSyncArchived;

  /// No description provided for @privateNoteEdit.
  ///
  /// In en, this message translates to:
  /// **'Edit note'**
  String get privateNoteEdit;

  /// No description provided for @privateNoteLabel.
  ///
  /// In en, this message translates to:
  /// **'Private note'**
  String get privateNoteLabel;

  /// No description provided for @privateNoteHint.
  ///
  /// In en, this message translates to:
  /// **'Only you can see this. Up to 64 characters; save empty to clear.'**
  String get privateNoteHint;

  /// No description provided for @badgeDisplayTitle.
  ///
  /// In en, this message translates to:
  /// **'Profile badges'**
  String get badgeDisplayTitle;

  /// No description provided for @badgeDisplayHint.
  ///
  /// In en, this message translates to:
  /// **'Display up to 5 badges, or clear all. Separate from your avatar badge.'**
  String get badgeDisplayHint;

  /// No description provided for @badgeDisplayUp.
  ///
  /// In en, this message translates to:
  /// **'Move up'**
  String get badgeDisplayUp;

  /// No description provided for @badgeDisplayDown.
  ///
  /// In en, this message translates to:
  /// **'Move down'**
  String get badgeDisplayDown;

  /// No description provided for @notificationsMarkRead.
  ///
  /// In en, this message translates to:
  /// **'Mark as read'**
  String get notificationsMarkRead;

  /// No description provided for @scheduleWidgetSettingsTitle.
  ///
  /// In en, this message translates to:
  /// **'Home screen schedule'**
  String get scheduleWidgetSettingsTitle;

  /// No description provided for @scheduleWidgetPrivacyDescription.
  ///
  /// In en, this message translates to:
  /// **'Widgets show course names, times, teachers and locations from the schedule saved on this device, plus the titles and locations of blocks you create (notes are excluded). If you agree, refreshing the schedule updates the home-screen view.'**
  String get scheduleWidgetPrivacyDescription;

  /// No description provided for @scheduleWidgetRefresh.
  ///
  /// In en, this message translates to:
  /// **'Refresh from offline schedule'**
  String get scheduleWidgetRefresh;

  /// No description provided for @scheduleWidgetClear.
  ///
  /// In en, this message translates to:
  /// **'Clear home screen data'**
  String get scheduleWidgetClear;

  /// No description provided for @scheduleWidgetCleared.
  ///
  /// In en, this message translates to:
  /// **'Home screen schedule data cleared'**
  String get scheduleWidgetCleared;

  /// No description provided for @scheduleWidgetDiagnostics.
  ///
  /// In en, this message translates to:
  /// **'Refresh diagnostics'**
  String get scheduleWidgetDiagnostics;

  /// No description provided for @scheduleWidgetDiagnosticsDescription.
  ///
  /// In en, this message translates to:
  /// **'If the date or class status is slow to update, check YourTJ\'s background activity and battery settings. Menu names vary by device.'**
  String get scheduleWidgetDiagnosticsDescription;

  /// No description provided for @scheduleWidgetTransparencyTitle.
  ///
  /// In en, this message translates to:
  /// **'Widget background transparency'**
  String get scheduleWidgetTransparencyTitle;

  /// No description provided for @scheduleWidgetTransparencyDescription.
  ///
  /// In en, this message translates to:
  /// **'Higher values reveal more of your wallpaper. The 0%–15% range balances the background effect with readable course text.'**
  String get scheduleWidgetTransparencyDescription;

  /// No description provided for @campusSnapshotUpdated.
  ///
  /// In en, this message translates to:
  /// **'Device snapshot updated {time}'**
  String campusSnapshotUpdated(String time);

  /// No description provided for @campusSnapshotStale.
  ///
  /// In en, this message translates to:
  /// **'This snapshot may be outdated. Refresh for the latest data.'**
  String get campusSnapshotStale;

  /// No description provided for @campusSnapshotOffline.
  ///
  /// In en, this message translates to:
  /// **'Connection verification failed. Showing this device’s snapshot.'**
  String get campusSnapshotOffline;

  /// No description provided for @campusSnapshotRefreshFailed.
  ///
  /// In en, this message translates to:
  /// **'Some data could not be updated. Previous content is retained.'**
  String get campusSnapshotRefreshFailed;

  /// No description provided for @campusDataNeedsRefresh.
  ///
  /// In en, this message translates to:
  /// **'This content has not been updated. Refresh to load it.'**
  String get campusDataNeedsRefresh;

  /// No description provided for @campusCacheClear.
  ///
  /// In en, this message translates to:
  /// **'Clear campus cache'**
  String get campusCacheClear;

  /// No description provided for @campusCacheClearDescription.
  ///
  /// In en, this message translates to:
  /// **'Remove campus snapshots and home-screen schedules from this device. Drafts, schedule plans and the school connection are kept.'**
  String get campusCacheClearDescription;

  /// No description provided for @campusCacheCleared.
  ///
  /// In en, this message translates to:
  /// **'Campus cache cleared'**
  String get campusCacheCleared;

  /// No description provided for @campusCacheClearFailed.
  ///
  /// In en, this message translates to:
  /// **'Some cached data could not be cleared. Please retry.'**
  String get campusCacheClearFailed;

  /// No description provided for @scheduleTimeAxis.
  ///
  /// In en, this message translates to:
  /// **'Sections'**
  String get scheduleTimeAxis;

  /// No description provided for @scheduleEmptyCell.
  ///
  /// In en, this message translates to:
  /// **'{day}, section {section}, choose a course'**
  String scheduleEmptyCell(String day, int section);

  /// No description provided for @scheduleSectionsN.
  ///
  /// In en, this message translates to:
  /// **'Sections {range}'**
  String scheduleSectionsN(String range);

  /// No description provided for @scheduleGridScrollHint.
  ///
  /// In en, this message translates to:
  /// **'Swipe sideways to view the full week'**
  String get scheduleGridScrollHint;

  /// No description provided for @coursesFilterSearchHint.
  ///
  /// In en, this message translates to:
  /// **'Search filter options'**
  String get coursesFilterSearchHint;

  /// No description provided for @coursesFilterNoMatches.
  ///
  /// In en, this message translates to:
  /// **'No matching filter options'**
  String get coursesFilterNoMatches;

  /// No description provided for @coursesClearSelection.
  ///
  /// In en, this message translates to:
  /// **'Clear selection'**
  String get coursesClearSelection;

  /// No description provided for @coursesResetSearch.
  ///
  /// In en, this message translates to:
  /// **'Reset search and filters'**
  String get coursesResetSearch;

  /// No description provided for @coursesFilterLoadFailed.
  ///
  /// In en, this message translates to:
  /// **'Filter options could not be loaded.'**
  String get coursesFilterLoadFailed;

  /// No description provided for @coursesPaginationStalled.
  ///
  /// In en, this message translates to:
  /// **'No additional courses arrived. Try loading this page again.'**
  String get coursesPaginationStalled;

  /// No description provided for @messagesNewMessages.
  ///
  /// In en, this message translates to:
  /// **'New messages · Jump to latest'**
  String get messagesNewMessages;

  /// No description provided for @messagesReadSyncFailed.
  ///
  /// In en, this message translates to:
  /// **'Read status could not sync. Unread messages are preserved.'**
  String get messagesReadSyncFailed;

  /// No description provided for @messagesReadUnavailable.
  ///
  /// In en, this message translates to:
  /// **'This server does not support individual read receipts. Unread messages are preserved.'**
  String get messagesReadUnavailable;

  /// No description provided for @messagesDraftLabel.
  ///
  /// In en, this message translates to:
  /// **'Draft'**
  String get messagesDraftLabel;

  /// No description provided for @messagesDraftStorageFailed.
  ///
  /// In en, this message translates to:
  /// **'Could not read or save message drafts on this device. Try again.'**
  String get messagesDraftStorageFailed;

  /// No description provided for @draftCollapse.
  ///
  /// In en, this message translates to:
  /// **'Collapse'**
  String get draftCollapse;

  /// No description provided for @draftKindNew.
  ///
  /// In en, this message translates to:
  /// **'New topic'**
  String get draftKindNew;

  /// No description provided for @draftKindServer.
  ///
  /// In en, this message translates to:
  /// **'Cloud draft recovery'**
  String get draftKindServer;

  /// No description provided for @draftKindEdit.
  ///
  /// In en, this message translates to:
  /// **'Topic edit'**
  String get draftKindEdit;

  /// No description provided for @draftKindReply.
  ///
  /// In en, this message translates to:
  /// **'Reply'**
  String get draftKindReply;

  /// No description provided for @draftLocalEmpty.
  ///
  /// In en, this message translates to:
  /// **'Unfinished writing is saved here on this device.'**
  String get draftLocalEmpty;

  /// No description provided for @draftReplyLeaveUnsaved.
  ///
  /// In en, this message translates to:
  /// **'The latest reply changes could not be saved. Continue editing to retry, or leave without these changes. Any previously saved local copy will remain.'**
  String get draftReplyLeaveUnsaved;

  /// No description provided for @publishMediaQueueTitle.
  ///
  /// In en, this message translates to:
  /// **'Photo uploads'**
  String get publishMediaQueueTitle;

  /// No description provided for @publishMediaPendingWarning.
  ///
  /// In en, this message translates to:
  /// **'Some photos have not uploaded. Finish uploading or remove them before saving, publishing, switching type or leaving.'**
  String get publishMediaPendingWarning;

  /// No description provided for @publishMediaTemporary.
  ///
  /// In en, this message translates to:
  /// **'Photos waiting to upload are kept only during this edit. Select them again if the app closes.'**
  String get publishMediaTemporary;

  /// No description provided for @publishMediaUploading.
  ///
  /// In en, this message translates to:
  /// **'Uploading'**
  String get publishMediaUploading;

  /// No description provided for @publishMediaWaiting.
  ///
  /// In en, this message translates to:
  /// **'Waiting for the previous photo'**
  String get publishMediaWaiting;

  /// No description provided for @publishMediaSavedPartial.
  ///
  /// In en, this message translates to:
  /// **'Text and uploaded photos saved on this device'**
  String get publishMediaSavedPartial;

  /// No description provided for @draftSearchHint.
  ///
  /// In en, this message translates to:
  /// **'Search titles and text'**
  String get draftSearchHint;

  /// No description provided for @draftSearchScope.
  ///
  /// In en, this message translates to:
  /// **'Search device drafts and the current cloud list.'**
  String get draftSearchScope;

  /// No description provided for @draftMatchCount.
  ///
  /// In en, this message translates to:
  /// **'Drafts shown: {count}'**
  String draftMatchCount(int count);

  /// No description provided for @draftNoMatches.
  ///
  /// In en, this message translates to:
  /// **'No drafts match these conditions.'**
  String get draftNoMatches;

  /// No description provided for @draftClearFilters.
  ///
  /// In en, this message translates to:
  /// **'Clear search and filters'**
  String get draftClearFilters;

  /// No description provided for @draftDeleteDone.
  ///
  /// In en, this message translates to:
  /// **'Local draft deleted. You can undo the latest deletion.'**
  String get draftDeleteDone;

  /// No description provided for @draftDeleteRestored.
  ///
  /// In en, this message translates to:
  /// **'Draft restored on this device'**
  String get draftDeleteRestored;

  /// No description provided for @draftRestoreConflict.
  ///
  /// In en, this message translates to:
  /// **'An existing copy was kept without changes.'**
  String get draftRestoreConflict;

  /// No description provided for @draftRestoreFailed.
  ///
  /// In en, this message translates to:
  /// **'Could not restore the draft. Try Undo again.'**
  String get draftRestoreFailed;

  /// No description provided for @settingsDataStorage.
  ///
  /// In en, this message translates to:
  /// **'Data and storage'**
  String get settingsDataStorage;

  /// No description provided for @settingsProfileDisplay.
  ///
  /// In en, this message translates to:
  /// **'Profile and display'**
  String get settingsProfileDisplay;

  /// No description provided for @settingsNotSet.
  ///
  /// In en, this message translates to:
  /// **'Not set'**
  String get settingsNotSet;

  /// No description provided for @settingsUnsavedTitle.
  ///
  /// In en, this message translates to:
  /// **'Discard unsaved changes?'**
  String get settingsUnsavedTitle;

  /// No description provided for @settingsUnsavedBody.
  ///
  /// In en, this message translates to:
  /// **'Your changes have not been saved. Leaving will discard them.'**
  String get settingsUnsavedBody;

  /// No description provided for @settingsKeepEditing.
  ///
  /// In en, this message translates to:
  /// **'Keep editing'**
  String get settingsKeepEditing;

  /// No description provided for @settingsDiscardChanges.
  ///
  /// In en, this message translates to:
  /// **'Discard changes'**
  String get settingsDiscardChanges;

  /// No description provided for @settingsPushPreference.
  ///
  /// In en, this message translates to:
  /// **'Allow push notifications'**
  String get settingsPushPreference;

  /// No description provided for @settingsPushDelivery.
  ///
  /// In en, this message translates to:
  /// **'Delivery on this device'**
  String get settingsPushDelivery;

  /// No description provided for @settingsPushReady.
  ///
  /// In en, this message translates to:
  /// **'Ready to receive notifications'**
  String get settingsPushReady;

  /// No description provided for @settingsPushOff.
  ///
  /// In en, this message translates to:
  /// **'Not enabled'**
  String get settingsPushOff;

  /// No description provided for @settingsPushIOSConsent.
  ///
  /// In en, this message translates to:
  /// **'Apple Push Notification service processes your device push identifier and notification content to deliver notifications.'**
  String get settingsPushIOSConsent;

  /// No description provided for @settingsPushAndroidConsent.
  ///
  /// In en, this message translates to:
  /// **'JPush and your device manufacturer process your device push identifier and notification content to deliver notifications.'**
  String get settingsPushAndroidConsent;

  /// No description provided for @settingsDeviceUnknown.
  ///
  /// In en, this message translates to:
  /// **'Other device'**
  String get settingsDeviceUnknown;

  /// No description provided for @settingsDeviceCurrent.
  ///
  /// In en, this message translates to:
  /// **'This device'**
  String get settingsDeviceCurrent;

  /// No description provided for @badgeDisplayReorder.
  ///
  /// In en, this message translates to:
  /// **'Drag to reorder'**
  String get badgeDisplayReorder;

  /// No description provided for @badgeDisplaySelectedCount.
  ///
  /// In en, this message translates to:
  /// **'Displayed {count}/5'**
  String badgeDisplaySelectedCount(int count);

  /// No description provided for @sortFollowing.
  ///
  /// In en, this message translates to:
  /// **'Following'**
  String get sortFollowing;

  /// No description provided for @notificationsUnreadEmpty.
  ///
  /// In en, this message translates to:
  /// **'You’re all caught up'**
  String get notificationsUnreadEmpty;

  /// No description provided for @notificationsUnreadEmptyDescription.
  ///
  /// In en, this message translates to:
  /// **'You have read all your notifications.'**
  String get notificationsUnreadEmptyDescription;

  /// No description provided for @homeAllCategories.
  ///
  /// In en, this message translates to:
  /// **'All categories'**
  String get homeAllCategories;

  /// No description provided for @sortNew.
  ///
  /// In en, this message translates to:
  /// **'Newest posts'**
  String get sortNew;

  /// No description provided for @profileRoleAdminDescription.
  ///
  /// In en, this message translates to:
  /// **'Helps maintain the community and keep the forum running.'**
  String get profileRoleAdminDescription;

  /// No description provided for @profileBadgeEarnedOn.
  ///
  /// In en, this message translates to:
  /// **'Earned on {date}'**
  String profileBadgeEarnedOn(String date);

  /// No description provided for @settingsProfilePartialSave.
  ///
  /// In en, this message translates to:
  /// **'Saved: {saved}. Your remaining changes are still here. Try saving again.'**
  String settingsProfilePartialSave(String saved);

  /// No description provided for @userBlock.
  ///
  /// In en, this message translates to:
  /// **'Block user'**
  String get userBlock;

  /// No description provided for @userUnblock.
  ///
  /// In en, this message translates to:
  /// **'Unblock user'**
  String get userUnblock;

  /// No description provided for @userBlocks.
  ///
  /// In en, this message translates to:
  /// **'Blocked users'**
  String get userBlocks;

  /// No description provided for @userBlockExplanation.
  ///
  /// In en, this message translates to:
  /// **'Blocking stops new direct messages and interaction notifications in both directions. Public content and existing messages remain available for context and reporting.'**
  String get userBlockExplanation;

  /// No description provided for @userBlocksEmpty.
  ///
  /// In en, this message translates to:
  /// **'No blocked users'**
  String get userBlocksEmpty;

  /// No description provided for @messageCopied.
  ///
  /// In en, this message translates to:
  /// **'Copied'**
  String get messageCopied;

  /// No description provided for @messageReply.
  ///
  /// In en, this message translates to:
  /// **'Reply'**
  String get messageReply;

  /// No description provided for @messagesJumpToQuotedMessage.
  ///
  /// In en, this message translates to:
  /// **'Jump to quoted message'**
  String get messagesJumpToQuotedMessage;

  /// No description provided for @messagesReturnToReplySource.
  ///
  /// In en, this message translates to:
  /// **'Back to where you were'**
  String get messagesReturnToReplySource;

  /// No description provided for @messageReplyCancel.
  ///
  /// In en, this message translates to:
  /// **'Cancel reply'**
  String get messageReplyCancel;

  /// No description provided for @messageReplySelf.
  ///
  /// In en, this message translates to:
  /// **'You'**
  String get messageReplySelf;

  /// No description provided for @messageReport.
  ///
  /// In en, this message translates to:
  /// **'Report message'**
  String get messageReport;

  /// No description provided for @messageReportPrivacy.
  ///
  /// In en, this message translates to:
  /// **'Submitting shares this message and your explanation with site administrators for review. The rest of the conversation is not submitted.'**
  String get messageReportPrivacy;

  /// No description provided for @contentReport.
  ///
  /// In en, this message translates to:
  /// **'Report content'**
  String get contentReport;

  /// No description provided for @reportSpam.
  ///
  /// In en, this message translates to:
  /// **'Spam'**
  String get reportSpam;

  /// No description provided for @reportAbuse.
  ///
  /// In en, this message translates to:
  /// **'Abuse or harassment'**
  String get reportAbuse;

  /// No description provided for @reportIllegal.
  ///
  /// In en, this message translates to:
  /// **'Illegal content'**
  String get reportIllegal;

  /// No description provided for @reportIrrelevant.
  ///
  /// In en, this message translates to:
  /// **'Off-topic content'**
  String get reportIrrelevant;

  /// No description provided for @reportOther.
  ///
  /// In en, this message translates to:
  /// **'Other'**
  String get reportOther;

  /// No description provided for @messageActions.
  ///
  /// In en, this message translates to:
  /// **'Message actions'**
  String get messageActions;

  /// No description provided for @messageForwardIndividualLimit.
  ///
  /// In en, this message translates to:
  /// **'Use merged history for more than 10 messages.'**
  String get messageForwardIndividualLimit;

  /// No description provided for @messageForward.
  ///
  /// In en, this message translates to:
  /// **'Forward'**
  String get messageForward;

  /// No description provided for @messageSelect.
  ///
  /// In en, this message translates to:
  /// **'Select messages'**
  String get messageSelect;

  /// No description provided for @messagesSelected.
  ///
  /// In en, this message translates to:
  /// **'{count} selected'**
  String messagesSelected(int count);

  /// No description provided for @messageForwardTitle.
  ///
  /// In en, this message translates to:
  /// **'Forward messages'**
  String get messageForwardTitle;

  /// No description provided for @messageForwardIndividual.
  ///
  /// In en, this message translates to:
  /// **'Individually'**
  String get messageForwardIndividual;

  /// No description provided for @messageForwardMerged.
  ///
  /// In en, this message translates to:
  /// **'As chat history'**
  String get messageForwardMerged;

  /// No description provided for @messageForwardExplanation.
  ///
  /// In en, this message translates to:
  /// **'Selected messages are copied to recipients. Merged history includes original sender names and times.'**
  String get messageForwardExplanation;

  /// No description provided for @messageForwardTargets.
  ///
  /// In en, this message translates to:
  /// **'Forward to {count} people'**
  String messageForwardTargets(int count);

  /// No description provided for @messageForwardConfirm.
  ///
  /// In en, this message translates to:
  /// **'Confirm forwarding'**
  String get messageForwardConfirm;

  /// No description provided for @messageForwardSuccess.
  ///
  /// In en, this message translates to:
  /// **'Sent'**
  String get messageForwardSuccess;

  /// No description provided for @messageForwardFailed.
  ///
  /// In en, this message translates to:
  /// **'Not sent'**
  String get messageForwardFailed;

  /// No description provided for @messageForwardPending.
  ///
  /// In en, this message translates to:
  /// **'Pending'**
  String get messageForwardPending;

  /// No description provided for @messageForwardSending.
  ///
  /// In en, this message translates to:
  /// **'Sending'**
  String get messageForwardSending;

  /// No description provided for @messageForwardRetry.
  ///
  /// In en, this message translates to:
  /// **'Retry unfinished deliveries'**
  String get messageForwardRetry;

  /// No description provided for @messageForwardResume.
  ///
  /// In en, this message translates to:
  /// **'Continue forwarding'**
  String get messageForwardResume;

  /// No description provided for @messageForwardLimit.
  ///
  /// In en, this message translates to:
  /// **'Select up to {count} messages'**
  String messageForwardLimit(int count);

  /// No description provided for @messageForwardRecipientLimit.
  ///
  /// In en, this message translates to:
  /// **'Select up to {count} recipients'**
  String messageForwardRecipientLimit(int count);

  /// No description provided for @messageForwardHistory.
  ///
  /// In en, this message translates to:
  /// **'Chat history'**
  String get messageForwardHistory;

  /// No description provided for @messageForwardCount.
  ///
  /// In en, this message translates to:
  /// **'{count} messages'**
  String messageForwardCount(int count);

  /// No description provided for @messageForwardEmptyRecipients.
  ///
  /// In en, this message translates to:
  /// **'No conversations or contacts available'**
  String get messageForwardEmptyRecipients;

  /// No description provided for @messageForwardCancelRemaining.
  ///
  /// In en, this message translates to:
  /// **'Discard remaining deliveries'**
  String get messageForwardCancelRemaining;

  /// No description provided for @messageForwardAbandonNotice.
  ///
  /// In en, this message translates to:
  /// **'Sent messages remain. Unacknowledged messages may already be delivered; starting a new forward can duplicate them.'**
  String get messageForwardAbandonNotice;

  /// No description provided for @messageForwardSearch.
  ///
  /// In en, this message translates to:
  /// **'Search conversations or contacts'**
  String get messageForwardSearch;

  /// No description provided for @messageForwardChooseTargets.
  ///
  /// In en, this message translates to:
  /// **'Choose recipients'**
  String get messageForwardChooseTargets;

  /// No description provided for @draftDeleteCloud.
  ///
  /// In en, this message translates to:
  /// **'Delete cloud draft'**
  String get draftDeleteCloud;

  /// No description provided for @draftDeleteLocalConfirm.
  ///
  /// In en, this message translates to:
  /// **'Only this device copy will be deleted. The cloud draft and published content will stay unchanged. You can undo this deletion while this page stays open.'**
  String get draftDeleteLocalConfirm;

  /// No description provided for @draftDeleteCloudConfirm.
  ///
  /// In en, this message translates to:
  /// **'The cloud content will move to the recycle bin and may be restored there within 30 days if eligible. Device recovery copies will be kept.'**
  String get draftDeleteCloudConfirm;

  /// No description provided for @draftDeleteCloudFailed.
  ///
  /// In en, this message translates to:
  /// **'Could not delete this cloud draft. It is still in the list; try again.'**
  String get draftDeleteCloudFailed;

  /// No description provided for @draftDeleteCloudDone.
  ///
  /// In en, this message translates to:
  /// **'Cloud draft moved to the recycle bin. Device copies were kept.'**
  String get draftDeleteCloudDone;

  /// No description provided for @draftOpenRecycleBin.
  ///
  /// In en, this message translates to:
  /// **'Open recycle bin'**
  String get draftOpenRecycleBin;

  /// No description provided for @draftCloudLimit.
  ///
  /// In en, this message translates to:
  /// **'This page loads the 100 most recently updated cloud drafts. Deleting a draft refreshes the list to show the next one.'**
  String get draftCloudLimit;

  /// No description provided for @topicShareImage.
  ///
  /// In en, this message translates to:
  /// **'Generate share image'**
  String get topicShareImage;

  /// No description provided for @shareImageTitle.
  ///
  /// In en, this message translates to:
  /// **'Share image'**
  String get shareImageTitle;

  /// No description provided for @shareImageTheme.
  ///
  /// In en, this message translates to:
  /// **'Theme'**
  String get shareImageTheme;

  /// No description provided for @shareImageThemePaper.
  ///
  /// In en, this message translates to:
  /// **'Paper'**
  String get shareImageThemePaper;

  /// No description provided for @shareImageThemeSand.
  ///
  /// In en, this message translates to:
  /// **'Sand'**
  String get shareImageThemeSand;

  /// No description provided for @shareImageThemeBlue.
  ///
  /// In en, this message translates to:
  /// **'Blue'**
  String get shareImageThemeBlue;

  /// No description provided for @shareImageThemeMint.
  ///
  /// In en, this message translates to:
  /// **'Mint'**
  String get shareImageThemeMint;

  /// No description provided for @shareImageThemeDark.
  ///
  /// In en, this message translates to:
  /// **'Dark'**
  String get shareImageThemeDark;

  /// No description provided for @shareImageGenerating.
  ///
  /// In en, this message translates to:
  /// **'Preparing image…'**
  String get shareImageGenerating;

  /// No description provided for @reviewDislike.
  ///
  /// In en, this message translates to:
  /// **'Not useful'**
  String get reviewDislike;

  /// No description provided for @courseReviewShare.
  ///
  /// In en, this message translates to:
  /// **'Share'**
  String get courseReviewShare;

  /// No description provided for @courseReviewShareImage.
  ///
  /// In en, this message translates to:
  /// **'Generate share image'**
  String get courseReviewShareImage;

  /// No description provided for @courseReviewReportReasonHint.
  ///
  /// In en, this message translates to:
  /// **'Select a reason'**
  String get courseReviewReportReasonHint;

  /// No description provided for @courseReviewReportNoteLabel.
  ///
  /// In en, this message translates to:
  /// **'Additional details'**
  String get courseReviewReportNoteLabel;

  /// No description provided for @courseReviewTemplates.
  ///
  /// In en, this message translates to:
  /// **'Review templates'**
  String get courseReviewTemplates;

  /// No description provided for @courseReviewTemplateApply.
  ///
  /// In en, this message translates to:
  /// **'Apply'**
  String get courseReviewTemplateApply;

  /// No description provided for @courseReviewTemplateReplaceTitle.
  ///
  /// In en, this message translates to:
  /// **'Replace existing content?'**
  String get courseReviewTemplateReplaceTitle;

  /// No description provided for @courseReviewTemplateReplaceBody.
  ///
  /// In en, this message translates to:
  /// **'The current review content will be replaced by the template.'**
  String get courseReviewTemplateReplaceBody;

  /// No description provided for @courseReviewTemplateKeepEditing.
  ///
  /// In en, this message translates to:
  /// **'Keep editing'**
  String get courseReviewTemplateKeepEditing;

  /// No description provided for @courseReviewTemplateComprehensiveName.
  ///
  /// In en, this message translates to:
  /// **'Comprehensive'**
  String get courseReviewTemplateComprehensiveName;

  /// No description provided for @courseReviewTemplateComprehensiveDescription.
  ///
  /// In en, this message translates to:
  /// **'Cover the course, instructor, workload, assessment and advice.'**
  String get courseReviewTemplateComprehensiveDescription;

  /// No description provided for @courseReviewTemplateQuickName.
  ///
  /// In en, this message translates to:
  /// **'Quick review'**
  String get courseReviewTemplateQuickName;

  /// No description provided for @courseReviewTemplateQuickDescription.
  ///
  /// In en, this message translates to:
  /// **'A short summary of your overall experience.'**
  String get courseReviewTemplateQuickDescription;

  /// No description provided for @courseReviewTemplateTeacherFocusedName.
  ///
  /// In en, this message translates to:
  /// **'Instructor focused'**
  String get courseReviewTemplateTeacherFocusedName;

  /// No description provided for @courseReviewTemplateTeacherFocusedDescription.
  ///
  /// In en, this message translates to:
  /// **'Focus on teaching style, pace and communication.'**
  String get courseReviewTemplateTeacherFocusedDescription;

  /// No description provided for @courseReviewTemplateExamFocusedName.
  ///
  /// In en, this message translates to:
  /// **'Assessment focused'**
  String get courseReviewTemplateExamFocusedName;

  /// No description provided for @courseReviewTemplateExamFocusedDescription.
  ///
  /// In en, this message translates to:
  /// **'Describe exams, assignments and grading.'**
  String get courseReviewTemplateExamFocusedDescription;

  /// No description provided for @courseReviewTemplateWorkloadName.
  ///
  /// In en, this message translates to:
  /// **'Workload focused'**
  String get courseReviewTemplateWorkloadName;

  /// No description provided for @courseReviewTemplateWorkloadDescription.
  ///
  /// In en, this message translates to:
  /// **'Describe weekly workload and time commitment.'**
  String get courseReviewTemplateWorkloadDescription;

  /// No description provided for @courseReviewTemplateBlankName.
  ///
  /// In en, this message translates to:
  /// **'Blank'**
  String get courseReviewTemplateBlankName;

  /// No description provided for @courseReviewTemplateBlankDescription.
  ///
  /// In en, this message translates to:
  /// **'Start with an empty review.'**
  String get courseReviewTemplateBlankDescription;

  /// No description provided for @courseReviewContentLimitError.
  ///
  /// In en, this message translates to:
  /// **'Reviews can contain up to 2,000 characters.'**
  String get courseReviewContentLimitError;

  /// No description provided for @courseReviewCharacterCount.
  ///
  /// In en, this message translates to:
  /// **'{count}/2000'**
  String courseReviewCharacterCount(Object count);

  /// No description provided for @shareImageTooLong.
  ///
  /// In en, this message translates to:
  /// **'This post is too long to turn into one image.'**
  String get shareImageTooLong;

  /// No description provided for @shareImageFailed.
  ///
  /// In en, this message translates to:
  /// **'Couldn’t share the image. Try again later.'**
  String get shareImageFailed;

  /// No description provided for @moderationBlockedTitle.
  ///
  /// In en, this message translates to:
  /// **'Not published'**
  String get moderationBlockedTitle;

  /// No description provided for @moderationBlockedPolicyHint.
  ///
  /// In en, this message translates to:
  /// **'Check that your images and text follow the community guidelines. Remove or replace anything that may be inappropriate, then publish again. If you think this is a mistake, contact an administrator.'**
  String get moderationBlockedPolicyHint;

  /// No description provided for @moderationBlockedExternalHint.
  ///
  /// In en, this message translates to:
  /// **'This site doesn’t show external images. Save the image, upload it through the editor, then publish again.'**
  String get moderationBlockedExternalHint;

  /// No description provided for @moderationBlockedDraftKept.
  ///
  /// In en, this message translates to:
  /// **'Your text and images are still in the editor.'**
  String get moderationBlockedDraftKept;

  /// No description provided for @moderationBlockedBack.
  ///
  /// In en, this message translates to:
  /// **'Edit post'**
  String get moderationBlockedBack;

  /// No description provided for @notificationReviewApproved.
  ///
  /// In en, this message translates to:
  /// **'Your post was approved and is now visible to everyone'**
  String get notificationReviewApproved;

  /// No description provided for @notificationReviewRejected.
  ///
  /// In en, this message translates to:
  /// **'Your post wasn’t approved and won’t be shown publicly'**
  String get notificationReviewRejected;

  /// No description provided for @topicPendingReviewBanner.
  ///
  /// In en, this message translates to:
  /// **'This post is under review. Only you and reviewers can see it until it’s approved.'**
  String get topicPendingReviewBanner;

  /// No description provided for @topicPendingReviewBannerModerator.
  ///
  /// In en, this message translates to:
  /// **'This post is awaiting review. Other readers can’t see it yet.'**
  String get topicPendingReviewBannerModerator;

  /// No description provided for @topicPendingReviewReply.
  ///
  /// In en, this message translates to:
  /// **'Under review · Only you and reviewers can see this reply until it’s approved.'**
  String get topicPendingReviewReply;

  /// No description provided for @contentReviewBlocked.
  ///
  /// In en, this message translates to:
  /// **'Not approved'**
  String get contentReviewBlocked;

  /// No description provided for @contentReviewRetry.
  ///
  /// In en, this message translates to:
  /// **'Edit and resubmit'**
  String get contentReviewRetry;

  /// No description provided for @contentReviewLive.
  ///
  /// In en, this message translates to:
  /// **'Your previously published version is still public; this edit isn’t.'**
  String get contentReviewLive;

  /// No description provided for @contentReviewView.
  ///
  /// In en, this message translates to:
  /// **'View content'**
  String get contentReviewView;

  /// No description provided for @contentReviewPending.
  ///
  /// In en, this message translates to:
  /// **'Under review'**
  String get contentReviewPending;

  /// No description provided for @notificationReviewPending.
  ///
  /// In en, this message translates to:
  /// **'Your post is awaiting manual review'**
  String get notificationReviewPending;

  /// No description provided for @notificationReviewPendingDetail.
  ///
  /// In en, this message translates to:
  /// **'We’ll review it soon and notify you of the result. You can view or edit it while you wait.'**
  String get notificationReviewPendingDetail;

  /// No description provided for @notificationReviewRejectedDetail.
  ///
  /// In en, this message translates to:
  /// **'This submission won’t be shown publicly. Edit and resubmit it from content management. If you think the decision was wrong, eligible items show an “Appeal” button there; Wiki first posts and frozen accounts can’t be appealed.'**
  String get notificationReviewRejectedDetail;

  /// No description provided for @contentReviewReasonLabel.
  ///
  /// In en, this message translates to:
  /// **'Reviewer’s reason'**
  String get contentReviewReasonLabel;

  /// No description provided for @contentReviewSheetTitle.
  ///
  /// In en, this message translates to:
  /// **'Review result'**
  String get contentReviewSheetTitle;

  /// No description provided for @appealAction.
  ///
  /// In en, this message translates to:
  /// **'Appeal'**
  String get appealAction;

  /// No description provided for @appealFormTitle.
  ///
  /// In en, this message translates to:
  /// **'Appeal this decision'**
  String get appealFormTitle;

  /// No description provided for @appealFormIntro.
  ///
  /// In en, this message translates to:
  /// **'Think the decision was wrong? A moderator will re-check the original post. An appeal doesn’t change your post — to change it, use “Edit and resubmit”.'**
  String get appealFormIntro;

  /// No description provided for @appealReasonLabel.
  ///
  /// In en, this message translates to:
  /// **'Reason for appeal'**
  String get appealReasonLabel;

  /// No description provided for @appealReasonPlaceholder.
  ///
  /// In en, this message translates to:
  /// **'For example: this quotes the course handout and isn’t aimed at anyone.'**
  String get appealReasonPlaceholder;

  /// No description provided for @appealOncePerVersion.
  ///
  /// In en, this message translates to:
  /// **'Each version can be appealed once.'**
  String get appealOncePerVersion;

  /// No description provided for @appealSubmit.
  ///
  /// In en, this message translates to:
  /// **'Submit appeal'**
  String get appealSubmit;

  /// No description provided for @appealSubmitted.
  ///
  /// In en, this message translates to:
  /// **'Appeal submitted. We’ll notify you of the decision.'**
  String get appealSubmitted;

  /// No description provided for @appealSubmitFailed.
  ///
  /// In en, this message translates to:
  /// **'Couldn’t submit the appeal. Check your connection and try again — your reason is still here.'**
  String get appealSubmitFailed;

  /// No description provided for @appealYourReason.
  ///
  /// In en, this message translates to:
  /// **'Your reason'**
  String get appealYourReason;

  /// No description provided for @appealReviewerNote.
  ///
  /// In en, this message translates to:
  /// **'Moderator’s note'**
  String get appealReviewerNote;

  /// No description provided for @appealNoReviewerNote.
  ///
  /// In en, this message translates to:
  /// **'The moderator didn’t leave a note.'**
  String get appealNoReviewerNote;

  /// No description provided for @appealSubmittedAt.
  ///
  /// In en, this message translates to:
  /// **'Submitted {time}'**
  String appealSubmittedAt(String time);

  /// No description provided for @appealDecidedAt.
  ///
  /// In en, this message translates to:
  /// **'Decided {time}'**
  String appealDecidedAt(String time);

  /// No description provided for @appealStatePendingTitle.
  ///
  /// In en, this message translates to:
  /// **'Appeal under review'**
  String get appealStatePendingTitle;

  /// No description provided for @appealStatePendingBody.
  ///
  /// In en, this message translates to:
  /// **'A moderator will re-check the original post and notify you. If you edit and resubmit before then, this appeal closes.'**
  String get appealStatePendingBody;

  /// No description provided for @appealStateApprovedTitle.
  ///
  /// In en, this message translates to:
  /// **'Appeal approved'**
  String get appealStateApprovedTitle;

  /// No description provided for @appealStateApprovedBody.
  ///
  /// In en, this message translates to:
  /// **'Your post is public and everyone can see it.'**
  String get appealStateApprovedBody;

  /// No description provided for @appealStateRejectedTitle.
  ///
  /// In en, this message translates to:
  /// **'Appeal not approved'**
  String get appealStateRejectedTitle;

  /// No description provided for @appealStateRejectedBody.
  ///
  /// In en, this message translates to:
  /// **'This version can’t be appealed again. Edit and resubmit to start a new review.'**
  String get appealStateRejectedBody;

  /// No description provided for @appealStateStaleTitle.
  ///
  /// In en, this message translates to:
  /// **'Appeal closed'**
  String get appealStateStaleTitle;

  /// No description provided for @appealStateStaleBody.
  ///
  /// In en, this message translates to:
  /// **'The post changed or became unavailable before review, so this appeal won’t be decided.'**
  String get appealStateStaleBody;

  /// No description provided for @appealEditWarning.
  ///
  /// In en, this message translates to:
  /// **'Editing and resubmitting will close the appeal under review.'**
  String get appealEditWarning;

  /// No description provided for @appealEditAnyway.
  ///
  /// In en, this message translates to:
  /// **'Edit anyway'**
  String get appealEditAnyway;

  /// No description provided for @notificationAppealSubmitted.
  ///
  /// In en, this message translates to:
  /// **'Appeal submitted — awaiting a moderator'**
  String get notificationAppealSubmitted;

  /// No description provided for @notificationAppealApproved.
  ///
  /// In en, this message translates to:
  /// **'Appeal approved — your post is public'**
  String get notificationAppealApproved;

  /// No description provided for @notificationAppealRejected.
  ///
  /// In en, this message translates to:
  /// **'Appeal not approved'**
  String get notificationAppealRejected;

  /// No description provided for @notificationAppealStale.
  ///
  /// In en, this message translates to:
  /// **'Appeal closed'**
  String get notificationAppealStale;

  /// No description provided for @notificationAppealSubmittedDetail.
  ///
  /// In en, this message translates to:
  /// **'We’ll notify you of the decision. Editing and resubmitting before then closes the appeal.'**
  String get notificationAppealSubmittedDetail;

  /// No description provided for @notificationAppealApprovedDetail.
  ///
  /// In en, this message translates to:
  /// **'Everyone can see it now.'**
  String get notificationAppealApprovedDetail;

  /// No description provided for @notificationAppealRejectedDetail.
  ///
  /// In en, this message translates to:
  /// **'See the moderator’s note in content management. You can edit and resubmit.'**
  String get notificationAppealRejectedDetail;

  /// No description provided for @notificationAppealStaleDetail.
  ///
  /// In en, this message translates to:
  /// **'The post changed or became unavailable before review, so this appeal won’t be decided.'**
  String get notificationAppealStaleDetail;

  /// No description provided for @anonymousIdentity.
  ///
  /// In en, this message translates to:
  /// **'Anonymous identity'**
  String get anonymousIdentity;

  /// No description provided for @anonymousBoundary.
  ///
  /// In en, this message translates to:
  /// **'Each account has one anonymous identity, and a confirmed name can\'t change for a year. It can\'t sign in, send messages or follow people. Likes and votes still count once per account, whichever identity you use.'**
  String get anonymousBoundary;

  /// No description provided for @anonymousRetry.
  ///
  /// In en, this message translates to:
  /// **'Try again'**
  String get anonymousRetry;

  /// No description provided for @anonymousUnavailable.
  ///
  /// In en, this message translates to:
  /// **'Anonymous identity is unavailable right now'**
  String get anonymousUnavailable;

  /// No description provided for @anonymousPublishAs.
  ///
  /// In en, this message translates to:
  /// **'Post as'**
  String get anonymousPublishAs;

  /// No description provided for @anonymousMember.
  ///
  /// In en, this message translates to:
  /// **'Main account'**
  String get anonymousMember;

  /// No description provided for @anonymousSetup.
  ///
  /// In en, this message translates to:
  /// **'Set up anonymous identity'**
  String get anonymousSetup;

  /// No description provided for @anonymousNext.
  ///
  /// In en, this message translates to:
  /// **'Next page'**
  String get anonymousNext;

  /// No description provided for @anonymousPersonaLabel.
  ///
  /// In en, this message translates to:
  /// **'Anonymous identity'**
  String get anonymousPersonaLabel;

  /// No description provided for @anonymousManage.
  ///
  /// In en, this message translates to:
  /// **'Manage anonymous identity'**
  String get anonymousManage;

  /// No description provided for @sortForYou.
  ///
  /// In en, this message translates to:
  /// **'For you'**
  String get sortForYou;

  /// No description provided for @feedReasonFollowing.
  ///
  /// In en, this message translates to:
  /// **'From someone you follow'**
  String get feedReasonFollowing;

  /// No description provided for @feedReasonCategory.
  ///
  /// In en, this message translates to:
  /// **'A category you\'ve posted in'**
  String get feedReasonCategory;

  /// No description provided for @feedReasonNewReply.
  ///
  /// In en, this message translates to:
  /// **'New replies'**
  String get feedReasonNewReply;

  /// No description provided for @feedReasonRecent.
  ///
  /// In en, this message translates to:
  /// **'Recently posted'**
  String get feedReasonRecent;

  /// No description provided for @sortDaily.
  ///
  /// In en, this message translates to:
  /// **'Today\'s top'**
  String get sortDaily;

  /// No description provided for @anonymousPurpose.
  ///
  /// In en, this message translates to:
  /// **'Post and reply under a fixed name. Others can\'t see your main account.'**
  String get anonymousPurpose;

  /// No description provided for @anonymousSettingsHint.
  ///
  /// In en, this message translates to:
  /// **'Post under a fixed name without showing your main account'**
  String get anonymousSettingsHint;

  /// No description provided for @anonymousIntroTitle.
  ///
  /// In en, this message translates to:
  /// **'Pick a name first'**
  String get anonymousIntroTitle;

  /// No description provided for @anonymousConfirmHint.
  ///
  /// In en, this message translates to:
  /// **'Each account has one anonymous identity. Once confirmed, the name can\'t be changed for a year.'**
  String get anonymousConfirmHint;

  /// No description provided for @anonymousPrivacySummary.
  ///
  /// In en, this message translates to:
  /// **'Other members and regular moderators can\'t see your main account. A few authorized admins can look it up when handling violations; each lookup needs a reason and is logged. The link is kept even after you close your account.'**
  String get anonymousPrivacySummary;

  /// No description provided for @anonymousRules.
  ///
  /// In en, this message translates to:
  /// **'Read the full rules'**
  String get anonymousRules;

  /// No description provided for @anonymousChooseName.
  ///
  /// In en, this message translates to:
  /// **'Pick a name'**
  String get anonymousChooseName;

  /// No description provided for @anonymousRefreshNames.
  ///
  /// In en, this message translates to:
  /// **'New batch'**
  String get anonymousRefreshNames;

  /// No description provided for @anonymousDrawsRemaining.
  ///
  /// In en, this message translates to:
  /// **'{remaining} batches left today'**
  String anonymousDrawsRemaining(int remaining);

  /// No description provided for @anonymousBatchNumber.
  ///
  /// In en, this message translates to:
  /// **'Batch {number}'**
  String anonymousBatchNumber(int number);

  /// No description provided for @anonymousPreviousBatches.
  ///
  /// In en, this message translates to:
  /// **'Generated batches'**
  String get anonymousPreviousBatches;

  /// No description provided for @anonymousNamePreview.
  ///
  /// In en, this message translates to:
  /// **'Your chosen name'**
  String get anonymousNamePreview;

  /// No description provided for @anonymousConfirmName.
  ///
  /// In en, this message translates to:
  /// **'Use this name'**
  String get anonymousConfirmName;

  /// No description provided for @anonymousInactive.
  ///
  /// In en, this message translates to:
  /// **'Turned off'**
  String get anonymousInactive;

  /// No description provided for @anonymousReady.
  ///
  /// In en, this message translates to:
  /// **'Available'**
  String get anonymousReady;

  /// No description provided for @anonymousLockedUntil.
  ///
  /// In en, this message translates to:
  /// **'You can change the name after {date}'**
  String anonymousLockedUntil(String date);

  /// No description provided for @anonymousNameLockHint.
  ///
  /// In en, this message translates to:
  /// **'You can\'t change the name for a year after confirming.'**
  String get anonymousNameLockHint;

  /// No description provided for @anonymousShowContent.
  ///
  /// In en, this message translates to:
  /// **'Show my posts on this profile'**
  String get anonymousShowContent;

  /// No description provided for @anonymousShowContentDescription.
  ///
  /// In en, this message translates to:
  /// **'When off, the profile shows only the name and avatar. Topics and replies still appear where you posted them.'**
  String get anonymousShowContentDescription;

  /// No description provided for @anonymousProfileContentHidden.
  ///
  /// In en, this message translates to:
  /// **'This member\'s posts aren\'t shown on this page'**
  String get anonymousProfileContentHidden;

  /// No description provided for @agentRepliesAllow.
  ///
  /// In en, this message translates to:
  /// **'Allow bot replies'**
  String get agentRepliesAllow;

  /// No description provided for @agentRepliesOff.
  ///
  /// In en, this message translates to:
  /// **'Bot replies off'**
  String get agentRepliesOff;

  /// No description provided for @anonymousTag.
  ///
  /// In en, this message translates to:
  /// **'Anonymous'**
  String get anonymousTag;

  /// No description provided for @anonymousTagOwn.
  ///
  /// In en, this message translates to:
  /// **'Your anonymous identity'**
  String get anonymousTagOwn;

  /// No description provided for @anonymousIntroBody.
  ///
  /// In en, this message translates to:
  /// **'The name and avatar appear on your posts and replies instead of your main account.'**
  String get anonymousIntroBody;

  /// No description provided for @anonymousGenerateNames.
  ///
  /// In en, this message translates to:
  /// **'Generate names'**
  String get anonymousGenerateNames;

  /// No description provided for @anonymousBatchOf.
  ///
  /// In en, this message translates to:
  /// **'Batch {number} of {total}'**
  String anonymousBatchOf(int number, int total);

  /// No description provided for @anonymousPreviewCaption.
  ///
  /// In en, this message translates to:
  /// **'How others will see you'**
  String get anonymousPreviewCaption;

  /// No description provided for @anonymousPreviewPlaceholder.
  ///
  /// In en, this message translates to:
  /// **'Pick a name below'**
  String get anonymousPreviewPlaceholder;

  /// No description provided for @anonymousRestricted.
  ///
  /// In en, this message translates to:
  /// **'Restricted'**
  String get anonymousRestricted;

  /// No description provided for @anonymousQuota.
  ///
  /// In en, this message translates to:
  /// **'No batches left today. More on {date}; you can still pick from earlier batches.'**
  String anonymousQuota(String date);

  /// No description provided for @anonymousProfileContentHiddenOwn.
  ///
  /// In en, this message translates to:
  /// **'Posts are hidden on this profile'**
  String get anonymousProfileContentHiddenOwn;

  /// No description provided for @anonymousProfileContentHiddenOwnDescription.
  ///
  /// In en, this message translates to:
  /// **'Nobody, including you, sees the post list here. Your topics and replies still appear where you posted them.'**
  String get anonymousProfileContentHiddenOwnDescription;

  /// No description provided for @anonymousProfileOwnerHint.
  ///
  /// In en, this message translates to:
  /// **'This is your anonymous identity. Others see only its name, avatar and public posts — never your main account.'**
  String get anonymousProfileOwnerHint;

  /// No description provided for @anonymousProfileMemberHint.
  ///
  /// In en, this message translates to:
  /// **'This member posts anonymously. Their main account isn\'t shown.'**
  String get anonymousProfileMemberHint;

  /// No description provided for @anonymousProfileGuestHint.
  ///
  /// In en, this message translates to:
  /// **'An anonymous identity of a forum member. The main account is kept private.'**
  String get anonymousProfileGuestHint;

  /// No description provided for @anonymousActiveLabel.
  ///
  /// In en, this message translates to:
  /// **'Use anonymous identity'**
  String get anonymousActiveLabel;

  /// No description provided for @anonymousDisabledHint.
  ///
  /// In en, this message translates to:
  /// **'While it\'s off you can\'t post with it. Existing posts stay as they are.'**
  String get anonymousDisabledHint;

  /// No description provided for @anonymousStatusRestricted.
  ///
  /// In en, this message translates to:
  /// **'Restricted by an admin — you can\'t post with it right now'**
  String get anonymousStatusRestricted;

  /// No description provided for @anonymousStatusDisabled.
  ///
  /// In en, this message translates to:
  /// **'Turned off — you can\'t post with it right now'**
  String get anonymousStatusDisabled;

  /// No description provided for @anonymousLinkabilityHint.
  ///
  /// In en, this message translates to:
  /// **'Everything you post with it is gathered on one profile, so people may connect it. The content itself can still reveal who you are.'**
  String get anonymousLinkabilityHint;

  /// No description provided for @anonymousViewProfile.
  ///
  /// In en, this message translates to:
  /// **'View anonymous profile'**
  String get anonymousViewProfile;

  /// No description provided for @profilePrivacyTitle.
  ///
  /// In en, this message translates to:
  /// **'Profile visibility'**
  String get profilePrivacyTitle;

  /// No description provided for @profilePrivacyDescription.
  ///
  /// In en, this message translates to:
  /// **'Choose who can see each part of your profile.'**
  String get profilePrivacyDescription;

  /// No description provided for @profilePrivacyScope.
  ///
  /// In en, this message translates to:
  /// **'This only changes what your profile shows. Your topics and replies still appear in categories, search and their original discussions, and counts such as followers stay visible.'**
  String get profilePrivacyScope;

  /// No description provided for @profilePrivacyViewProfile.
  ///
  /// In en, this message translates to:
  /// **'View my profile'**
  String get profilePrivacyViewProfile;

  /// No description provided for @profilePrivacyTopics.
  ///
  /// In en, this message translates to:
  /// **'Posts'**
  String get profilePrivacyTopics;

  /// No description provided for @profilePrivacyTopicsDescription.
  ///
  /// In en, this message translates to:
  /// **'Posts you published'**
  String get profilePrivacyTopicsDescription;

  /// No description provided for @profilePrivacyActivity.
  ///
  /// In en, this message translates to:
  /// **'Activity'**
  String get profilePrivacyActivity;

  /// No description provided for @profilePrivacyActivityDescription.
  ///
  /// In en, this message translates to:
  /// **'Replies and other activity. Posts, likes and follows in it also follow their own settings'**
  String get profilePrivacyActivityDescription;

  /// No description provided for @profilePrivacyLikes.
  ///
  /// In en, this message translates to:
  /// **'Liked posts'**
  String get profilePrivacyLikes;

  /// No description provided for @profilePrivacyLikesDescription.
  ///
  /// In en, this message translates to:
  /// **'Posts you liked'**
  String get profilePrivacyLikesDescription;

  /// No description provided for @profilePrivacyFollowing.
  ///
  /// In en, this message translates to:
  /// **'Following list'**
  String get profilePrivacyFollowing;

  /// No description provided for @profilePrivacyFollowingDescription.
  ///
  /// In en, this message translates to:
  /// **'People you follow'**
  String get profilePrivacyFollowingDescription;

  /// No description provided for @profilePrivacyFollowers.
  ///
  /// In en, this message translates to:
  /// **'Followers list'**
  String get profilePrivacyFollowers;

  /// No description provided for @profilePrivacyFollowersDescription.
  ///
  /// In en, this message translates to:
  /// **'People who follow you'**
  String get profilePrivacyFollowersDescription;

  /// No description provided for @profilePrivacyBookmarksDescription.
  ///
  /// In en, this message translates to:
  /// **'Posts you bookmarked. Always visible only to you'**
  String get profilePrivacyBookmarksDescription;

  /// No description provided for @profilePrivacyEveryone.
  ///
  /// In en, this message translates to:
  /// **'Everyone'**
  String get profilePrivacyEveryone;

  /// No description provided for @profilePrivacyMembers.
  ///
  /// In en, this message translates to:
  /// **'Signed-in members'**
  String get profilePrivacyMembers;

  /// No description provided for @profilePrivacyFollowersOnly.
  ///
  /// In en, this message translates to:
  /// **'Your followers'**
  String get profilePrivacyFollowersOnly;

  /// No description provided for @profilePrivacyMutual.
  ///
  /// In en, this message translates to:
  /// **'Mutual follows'**
  String get profilePrivacyMutual;

  /// No description provided for @profilePrivacySelf.
  ///
  /// In en, this message translates to:
  /// **'Only you'**
  String get profilePrivacySelf;

  /// Title of the audience picker for one profile section.
  ///
  /// In en, this message translates to:
  /// **'Who can see {section}'**
  String profilePrivacyAudienceTitle(String section);

  /// No description provided for @profilePrivacyLoadFailed.
  ///
  /// In en, this message translates to:
  /// **'Unable to load profile visibility.'**
  String get profilePrivacyLoadFailed;

  /// No description provided for @profilePrivacySaved.
  ///
  /// In en, this message translates to:
  /// **'Visibility saved to your account'**
  String get profilePrivacySaved;

  /// No description provided for @profilePrivacySaveFailed.
  ///
  /// In en, this message translates to:
  /// **'Unable to save. Your setting hasn’t changed. Check your connection and try again.'**
  String get profilePrivacySaveFailed;

  /// No description provided for @profilePrivacyWidenTitle.
  ///
  /// In en, this message translates to:
  /// **'Show to more people?'**
  String get profilePrivacyWidenTitle;

  /// Confirmation before a profile section becomes visible to more people.
  ///
  /// In en, this message translates to:
  /// **'“{section}” will be visible to “{audience}”, including anything recorded while it was hidden.'**
  String profilePrivacyWidenDescription(String section, String audience);

  /// No description provided for @profilePrivacyWidenConfirm.
  ///
  /// In en, this message translates to:
  /// **'Show to more people'**
  String get profilePrivacyWidenConfirm;

  /// No description provided for @profileHiddenTitle.
  ///
  /// In en, this message translates to:
  /// **'This section isn’t public'**
  String get profileHiddenTitle;

  /// Shown to other viewers; name is the profile owner.
  ///
  /// In en, this message translates to:
  /// **'{name} chose not to show this on their profile.'**
  String profileHiddenPrivate(String name);

  /// Shown to guests; name is the profile owner.
  ///
  /// In en, this message translates to:
  /// **'{name} shows this only to signed-in members.'**
  String profileHiddenSignin(String name);

  /// Shown to signed-in non-followers; name is the profile owner.
  ///
  /// In en, this message translates to:
  /// **'{name} shows this only to followers. Follow to see it.'**
  String profileHiddenFollowers(String name);

  /// Shown to guests; name is the profile owner.
  ///
  /// In en, this message translates to:
  /// **'{name} shows this only to followers. Sign in and follow to see it.'**
  String profileHiddenFollowersGuest(String name);

  /// Shown to viewers who are not mutual follows; name is the profile owner.
  ///
  /// In en, this message translates to:
  /// **'{name} shows this only to mutual follows.'**
  String profileHiddenMutual(String name);

  /// No description provided for @profileHiddenSignIn.
  ///
  /// In en, this message translates to:
  /// **'Sign in'**
  String get profileHiddenSignIn;

  /// No description provided for @profileOwnerMembers.
  ///
  /// In en, this message translates to:
  /// **'Only signed-in members can see this.'**
  String get profileOwnerMembers;

  /// No description provided for @profileOwnerFollowers.
  ///
  /// In en, this message translates to:
  /// **'Only your followers can see this.'**
  String get profileOwnerFollowers;

  /// No description provided for @profileOwnerMutual.
  ///
  /// In en, this message translates to:
  /// **'Only mutual follows can see this.'**
  String get profileOwnerMutual;

  /// No description provided for @profileOwnerSelf.
  ///
  /// In en, this message translates to:
  /// **'Only you can see this.'**
  String get profileOwnerSelf;

  /// No description provided for @notificationsMentions.
  ///
  /// In en, this message translates to:
  /// **'Mentions'**
  String get notificationsMentions;

  /// No description provided for @notificationsReplies.
  ///
  /// In en, this message translates to:
  /// **'Replies'**
  String get notificationsReplies;

  /// No description provided for @notificationsLikes.
  ///
  /// In en, this message translates to:
  /// **'Likes'**
  String get notificationsLikes;

  /// No description provided for @notificationsFollowing.
  ///
  /// In en, this message translates to:
  /// **'Following'**
  String get notificationsFollowing;

  /// No description provided for @notificationsSystem.
  ///
  /// In en, this message translates to:
  /// **'System'**
  String get notificationsSystem;

  /// No description provided for @pushChat.
  ///
  /// In en, this message translates to:
  /// **'Direct messages'**
  String get pushChat;

  /// No description provided for @pushMentionsAndReplies.
  ///
  /// In en, this message translates to:
  /// **'Mentions and replies'**
  String get pushMentionsAndReplies;

  /// No description provided for @pushActivity.
  ///
  /// In en, this message translates to:
  /// **'Likes'**
  String get pushActivity;

  /// No description provided for @pushFollowing.
  ///
  /// In en, this message translates to:
  /// **'Following activity'**
  String get pushFollowing;

  /// No description provided for @pushSystem.
  ///
  /// In en, this message translates to:
  /// **'System and moderation'**
  String get pushSystem;

  /// No description provided for @notificationMentionTopic.
  ///
  /// In en, this message translates to:
  /// **'{actor} mentioned you in “{topic}”'**
  String notificationMentionTopic(String actor, String topic);

  /// No description provided for @notificationCommentTopic.
  ///
  /// In en, this message translates to:
  /// **'{actor} commented on “{topic}”'**
  String notificationCommentTopic(String actor, String topic);

  /// No description provided for @notificationTopicPostTopic.
  ///
  /// In en, this message translates to:
  /// **'{actor} posted a reply in “{topic}”, which you follow'**
  String notificationTopicPostTopic(String actor, String topic);

  /// No description provided for @notificationWikiTopic.
  ///
  /// In en, this message translates to:
  /// **'“{topic}” was updated'**
  String notificationWikiTopic(String topic);

  /// No description provided for @authPasskey.
  ///
  /// In en, this message translates to:
  /// **'Sign in with a passkey'**
  String get authPasskey;

  /// No description provided for @authPasskeyUnavailable.
  ///
  /// In en, this message translates to:
  /// **'Passkeys are not available on this device.'**
  String get authPasskeyUnavailable;

  /// No description provided for @authPasskeyAvailabilityFailed.
  ///
  /// In en, this message translates to:
  /// **'Could not check passkey availability. Retry or use your password.'**
  String get authPasskeyAvailabilityFailed;

  /// No description provided for @authPasskeyFailed.
  ///
  /// In en, this message translates to:
  /// **'Passkey sign-in failed. Try again or use your password.'**
  String get authPasskeyFailed;

  /// No description provided for @authPasskeyCancelled.
  ///
  /// In en, this message translates to:
  /// **'No passkey was selected or available. Try again or use your password.'**
  String get authPasskeyCancelled;

  /// No description provided for @settingsPasskeyTitle.
  ///
  /// In en, this message translates to:
  /// **'Passkeys'**
  String get settingsPasskeyTitle;

  /// No description provided for @settingsPasskeyManage.
  ///
  /// In en, this message translates to:
  /// **'Manage passkeys'**
  String get settingsPasskeyManage;

  /// No description provided for @settingsPasskeyDescription.
  ///
  /// In en, this message translates to:
  /// **'Use a device passkey to sign in without your password. Passkey sign-in still works when two-factor authentication is enabled.'**
  String get settingsPasskeyDescription;

  /// No description provided for @settingsPasskeyReauthHint.
  ///
  /// In en, this message translates to:
  /// **'Adding, renaming, or removing a passkey requires your password and, when enabled, a current authenticator code.'**
  String get settingsPasskeyReauthHint;

  /// No description provided for @settingsPasskeyName.
  ///
  /// In en, this message translates to:
  /// **'Passkey name'**
  String get settingsPasskeyName;

  /// No description provided for @settingsPasskeyPassword.
  ///
  /// In en, this message translates to:
  /// **'Login password'**
  String get settingsPasskeyPassword;

  /// No description provided for @settingsPasskeyAdd.
  ///
  /// In en, this message translates to:
  /// **'Add a passkey'**
  String get settingsPasskeyAdd;

  /// No description provided for @settingsPasskeyAddedAt.
  ///
  /// In en, this message translates to:
  /// **'Added'**
  String get settingsPasskeyAddedAt;

  /// No description provided for @settingsPasskeyLastUsed.
  ///
  /// In en, this message translates to:
  /// **'Last used'**
  String get settingsPasskeyLastUsed;

  /// No description provided for @settingsPasskeyNeverUsed.
  ///
  /// In en, this message translates to:
  /// **'Not used yet'**
  String get settingsPasskeyNeverUsed;

  /// No description provided for @settingsPasskeySyncCapable.
  ///
  /// In en, this message translates to:
  /// **'Sync-capable'**
  String get settingsPasskeySyncCapable;

  /// No description provided for @settingsPasskeyDeviceBound.
  ///
  /// In en, this message translates to:
  /// **'Device-bound'**
  String get settingsPasskeyDeviceBound;

  /// No description provided for @settingsPasskeyBackedUp.
  ///
  /// In en, this message translates to:
  /// **'Synced'**
  String get settingsPasskeyBackedUp;

  /// No description provided for @settingsPasskeyRevokedHint.
  ///
  /// In en, this message translates to:
  /// **'Removing a passkey from YourTJ does not delete it from your password manager.'**
  String get settingsPasskeyRevokedHint;

  /// No description provided for @settingsPasskeyRename.
  ///
  /// In en, this message translates to:
  /// **'Rename'**
  String get settingsPasskeyRename;

  /// No description provided for @settingsPasskeyRevoke.
  ///
  /// In en, this message translates to:
  /// **'Remove'**
  String get settingsPasskeyRevoke;

  /// No description provided for @settingsPasskeyAdded.
  ///
  /// In en, this message translates to:
  /// **'Passkey added'**
  String get settingsPasskeyAdded;

  /// No description provided for @settingsPasskeyRevoked.
  ///
  /// In en, this message translates to:
  /// **'Passkey removed'**
  String get settingsPasskeyRevoked;

  /// No description provided for @settingsPasskeyEmpty.
  ///
  /// In en, this message translates to:
  /// **'No passkeys are registered.'**
  String get settingsPasskeyEmpty;

  /// No description provided for @settingsPasskeyUnavailable.
  ///
  /// In en, this message translates to:
  /// **'Passkeys are not enabled on this server.'**
  String get settingsPasskeyUnavailable;

  /// No description provided for @previewUpdateInstructions.
  ///
  /// In en, this message translates to:
  /// **'Development builds follow dev automatically. Get the latest build from dev distribution or internal testing.'**
  String get previewUpdateInstructions;

  /// No description provided for @previewStale.
  ///
  /// In en, this message translates to:
  /// **'A newer development build is available. Check dev distribution for the latest version.'**
  String get previewStale;

  /// No description provided for @previewStatusUnknown.
  ///
  /// In en, this message translates to:
  /// **'Cannot read dev distribution status. You can keep using this development build.'**
  String get previewStatusUnknown;

  /// No description provided for @previewCurrentLabel.
  ///
  /// In en, this message translates to:
  /// **'Up to date'**
  String get previewCurrentLabel;

  /// No description provided for @previewBuildingLabel.
  ///
  /// In en, this message translates to:
  /// **'Building'**
  String get previewBuildingLabel;

  /// No description provided for @previewStaleLabel.
  ///
  /// In en, this message translates to:
  /// **'Update ready'**
  String get previewStaleLabel;

  /// No description provided for @previewUnknownLabel.
  ///
  /// In en, this message translates to:
  /// **'Status unknown'**
  String get previewUnknownLabel;

  /// No description provided for @previewStatusLink.
  ///
  /// In en, this message translates to:
  /// **'Dev builds'**
  String get previewStatusLink;

  /// No description provided for @timetableOptions.
  ///
  /// In en, this message translates to:
  /// **'Timetable options'**
  String get timetableOptions;

  /// No description provided for @timetableWeekPicker.
  ///
  /// In en, this message translates to:
  /// **'Choose a week'**
  String get timetableWeekPicker;

  /// No description provided for @timetableDateRange.
  ///
  /// In en, this message translates to:
  /// **'{start} – {end}'**
  String timetableDateRange(String start, String end);

  /// No description provided for @timetableUpdatedAt.
  ///
  /// In en, this message translates to:
  /// **'Updated {time}'**
  String timetableUpdatedAt(String time);

  /// No description provided for @timetableShowingSnapshot.
  ///
  /// In en, this message translates to:
  /// **'Showing saved copy'**
  String get timetableShowingSnapshot;

  /// No description provided for @timetablePartlyUpdated.
  ///
  /// In en, this message translates to:
  /// **'Partly updated'**
  String get timetablePartlyUpdated;

  /// No description provided for @timetableMayBeOutdated.
  ///
  /// In en, this message translates to:
  /// **'May be outdated'**
  String get timetableMayBeOutdated;

  /// No description provided for @timetableFocusDay.
  ///
  /// In en, this message translates to:
  /// **'Focus this day'**
  String get timetableFocusDay;

  /// No description provided for @timetableUnfocusDay.
  ///
  /// In en, this message translates to:
  /// **'Show the whole week'**
  String get timetableUnfocusDay;

  /// No description provided for @timetableAddBlockHere.
  ///
  /// In en, this message translates to:
  /// **'Add a block here'**
  String get timetableAddBlockHere;

  /// No description provided for @timetableOtherWeek.
  ///
  /// In en, this message translates to:
  /// **'Other week'**
  String get timetableOtherWeek;

  /// No description provided for @timetableBlock.
  ///
  /// In en, this message translates to:
  /// **'Your block'**
  String get timetableBlock;

  /// No description provided for @timetableInProgress.
  ///
  /// In en, this message translates to:
  /// **'In progress'**
  String get timetableInProgress;

  /// No description provided for @timetableEmptyWeek.
  ///
  /// In en, this message translates to:
  /// **'No classes this week. Tap an empty cell to add a block.'**
  String get timetableEmptyWeek;

  /// No description provided for @timetableDayFree.
  ///
  /// In en, this message translates to:
  /// **'Nothing scheduled. Tap an empty cell to add a block.'**
  String get timetableDayFree;

  /// No description provided for @timetableGestureTip.
  ///
  /// In en, this message translates to:
  /// **'Tap a weekday to focus it. Tap an empty cell to add a block, or long-press and drag to cover several sections.'**
  String get timetableGestureTip;

  /// No description provided for @timetableDisplay.
  ///
  /// In en, this message translates to:
  /// **'Display'**
  String get timetableDisplay;

  /// No description provided for @settingsDisplay.
  ///
  /// In en, this message translates to:
  /// **'Display'**
  String get settingsDisplay;

  /// No description provided for @timetableAlwaysShowWeekend.
  ///
  /// In en, this message translates to:
  /// **'Always show weekends'**
  String get timetableAlwaysShowWeekend;

  /// No description provided for @timetableAlwaysShowWeekendHint.
  ///
  /// In en, this message translates to:
  /// **'When off, weekends without classes fold away.'**
  String get timetableAlwaysShowWeekendHint;

  /// No description provided for @timetableShowOtherWeeks.
  ///
  /// In en, this message translates to:
  /// **'Show classes from other weeks'**
  String get timetableShowOtherWeeks;

  /// No description provided for @timetableShowOtherWeeksHint.
  ///
  /// In en, this message translates to:
  /// **'They appear faded in free cells.'**
  String get timetableShowOtherWeeksHint;

  /// No description provided for @timetableShowSectionTimes.
  ///
  /// In en, this message translates to:
  /// **'Show class times'**
  String get timetableShowSectionTimes;

  /// No description provided for @timetableFocusToday.
  ///
  /// In en, this message translates to:
  /// **'Focus today when opened'**
  String get timetableFocusToday;

  /// No description provided for @timetableMemos.
  ///
  /// In en, this message translates to:
  /// **'Blocks and notes'**
  String get timetableMemos;

  /// No description provided for @timetableNoMemos.
  ///
  /// In en, this message translates to:
  /// **'No blocks or notes yet. Add blocks for club meetings, study time or reminders.'**
  String get timetableNoMemos;

  /// No description provided for @timetableAddBlock.
  ///
  /// In en, this message translates to:
  /// **'Add block'**
  String get timetableAddBlock;

  /// No description provided for @timetableEditBlock.
  ///
  /// In en, this message translates to:
  /// **'Edit block'**
  String get timetableEditBlock;

  /// No description provided for @timetableBlockTitle.
  ///
  /// In en, this message translates to:
  /// **'Title'**
  String get timetableBlockTitle;

  /// No description provided for @timetableBlockTitleHint.
  ///
  /// In en, this message translates to:
  /// **'Club meeting'**
  String get timetableBlockTitleHint;

  /// No description provided for @timetableBlockPlace.
  ///
  /// In en, this message translates to:
  /// **'Place'**
  String get timetableBlockPlace;

  /// No description provided for @timetableBlockPlaceHint.
  ///
  /// In en, this message translates to:
  /// **'Library, 3rd floor'**
  String get timetableBlockPlaceHint;

  /// No description provided for @timetableBlockNote.
  ///
  /// In en, this message translates to:
  /// **'Note'**
  String get timetableBlockNote;

  /// No description provided for @timetableBlockDays.
  ///
  /// In en, this message translates to:
  /// **'Days'**
  String get timetableBlockDays;

  /// No description provided for @timetableBlockStart.
  ///
  /// In en, this message translates to:
  /// **'First section'**
  String get timetableBlockStart;

  /// No description provided for @timetableBlockEnd.
  ///
  /// In en, this message translates to:
  /// **'Last section'**
  String get timetableBlockEnd;

  /// No description provided for @timetableWeeksOnly.
  ///
  /// In en, this message translates to:
  /// **'Week {week} only'**
  String timetableWeeksOnly(int week);

  /// No description provided for @timetableWeeksEvery.
  ///
  /// In en, this message translates to:
  /// **'Every week'**
  String get timetableWeeksEvery;

  /// No description provided for @timetableWeeksOdd.
  ///
  /// In en, this message translates to:
  /// **'Odd weeks'**
  String get timetableWeeksOdd;

  /// No description provided for @timetableWeeksEven.
  ///
  /// In en, this message translates to:
  /// **'Even weeks'**
  String get timetableWeeksEven;

  /// No description provided for @timetableBlockColor.
  ///
  /// In en, this message translates to:
  /// **'Color'**
  String get timetableBlockColor;

  /// No description provided for @timetableColorN.
  ///
  /// In en, this message translates to:
  /// **'Color {number}'**
  String timetableColorN(int number);

  /// No description provided for @timetableSaveBlock.
  ///
  /// In en, this message translates to:
  /// **'Save'**
  String get timetableSaveBlock;

  /// No description provided for @timetableDeleteBlock.
  ///
  /// In en, this message translates to:
  /// **'Delete block'**
  String get timetableDeleteBlock;

  /// No description provided for @timetableDeleteNote.
  ///
  /// In en, this message translates to:
  /// **'Delete note'**
  String get timetableDeleteNote;

  /// No description provided for @timetableCredits.
  ///
  /// In en, this message translates to:
  /// **'{credits} credits'**
  String timetableCredits(String credits);

  /// No description provided for @timetableCourseNote.
  ///
  /// In en, this message translates to:
  /// **'Note for every week'**
  String get timetableCourseNote;

  /// No description provided for @timetableCourseNoteHint.
  ///
  /// In en, this message translates to:
  /// **'Bring a calculator'**
  String get timetableCourseNoteHint;

  /// No description provided for @timetableWeekNote.
  ///
  /// In en, this message translates to:
  /// **'Note for week {week}'**
  String timetableWeekNote(int week);

  /// No description provided for @timetableWeekNoteHint.
  ///
  /// In en, this message translates to:
  /// **'Quiz, homework due'**
  String get timetableWeekNoteHint;

  /// No description provided for @timetableNotesLocal.
  ///
  /// In en, this message translates to:
  /// **'Notes stay on this device.'**
  String get timetableNotesLocal;

  /// No description provided for @timetableNotesSaved.
  ///
  /// In en, this message translates to:
  /// **'Saved on this device.'**
  String get timetableNotesSaved;

  /// No description provided for @timetableNotesUnsaved.
  ///
  /// In en, this message translates to:
  /// **'Unable to save on this device. Edit the note to try again.'**
  String get timetableNotesUnsaved;

  /// No description provided for @timetableWidgets.
  ///
  /// In en, this message translates to:
  /// **'Home screen widgets'**
  String get timetableWidgets;

  /// No description provided for @timetableWidgetNext.
  ///
  /// In en, this message translates to:
  /// **'Next class'**
  String get timetableWidgetNext;

  /// No description provided for @timetableWidgetNextHint.
  ///
  /// In en, this message translates to:
  /// **'The upcoming class with its time and room'**
  String get timetableWidgetNextHint;

  /// No description provided for @timetableWidgetToday.
  ///
  /// In en, this message translates to:
  /// **'Today’s classes'**
  String get timetableWidgetToday;

  /// No description provided for @timetableWidgetTodayHint.
  ///
  /// In en, this message translates to:
  /// **'Every class today in one list'**
  String get timetableWidgetTodayHint;

  /// No description provided for @timetableWidgetTimeline.
  ///
  /// In en, this message translates to:
  /// **'Class timeline'**
  String get timetableWidgetTimeline;

  /// No description provided for @timetableWidgetTimelineHint.
  ///
  /// In en, this message translates to:
  /// **'Today’s classes along a timeline'**
  String get timetableWidgetTimelineHint;

  /// No description provided for @timetableWidgetAdd.
  ///
  /// In en, this message translates to:
  /// **'Add'**
  String get timetableWidgetAdd;

  /// No description provided for @timetableWidgetAddNamed.
  ///
  /// In en, this message translates to:
  /// **'Add {name} widget'**
  String timetableWidgetAddNamed(String name);

  /// No description provided for @timetableWidgetRequested.
  ///
  /// In en, this message translates to:
  /// **'Confirm in the system dialog to place the widget.'**
  String get timetableWidgetRequested;

  /// No description provided for @timetableWidgetManual.
  ///
  /// In en, this message translates to:
  /// **'To add a widget, long-press an empty area of your home screen, open Widgets and choose YourTJ.'**
  String get timetableWidgetManual;

  /// No description provided for @timetableWidgetIosSteps.
  ///
  /// In en, this message translates to:
  /// **'To add a widget, long-press an empty area of the Home Screen, tap +, then search for YourTJ and choose a size.'**
  String get timetableWidgetIosSteps;

  /// No description provided for @timetableCalendarSection.
  ///
  /// In en, this message translates to:
  /// **'Course calendar'**
  String get timetableCalendarSection;

  /// No description provided for @timetableMore.
  ///
  /// In en, this message translates to:
  /// **'More'**
  String get timetableMore;

  /// No description provided for @timetableMemosNone.
  ///
  /// In en, this message translates to:
  /// **'No blocks or notes yet'**
  String get timetableMemosNone;

  /// No description provided for @timetableMemoSummary.
  ///
  /// In en, this message translates to:
  /// **'{blocks, plural, =1{1 block} other{{blocks} blocks}} · {notes, plural, =1{1 note} other{{notes} notes}}'**
  String timetableMemoSummary(int blocks, int notes);

  /// No description provided for @timetableMemosIntro.
  ///
  /// In en, this message translates to:
  /// **'Blocks and notes stay on this device. Tap a class to add a note.'**
  String get timetableMemosIntro;

  /// No description provided for @timetableBlocksHeading.
  ///
  /// In en, this message translates to:
  /// **'Blocks'**
  String get timetableBlocksHeading;

  /// No description provided for @timetableNotesHeading.
  ///
  /// In en, this message translates to:
  /// **'Class notes'**
  String get timetableNotesHeading;

  /// No description provided for @timetableWidgetsHint.
  ///
  /// In en, this message translates to:
  /// **'Put your next class or today’s classes on the home screen.'**
  String get timetableWidgetsHint;

  /// No description provided for @timetableExportHint.
  ///
  /// In en, this message translates to:
  /// **'Save as an .ics file for your calendar app.'**
  String get timetableExportHint;

  /// No description provided for @timetableBlockWhen.
  ///
  /// In en, this message translates to:
  /// **'When'**
  String get timetableBlockWhen;

  /// No description provided for @timetableAddNote.
  ///
  /// In en, this message translates to:
  /// **'Add note'**
  String get timetableAddNote;

  /// No description provided for @timetableWeeksRange.
  ///
  /// In en, this message translates to:
  /// **'Weeks {range}'**
  String timetableWeeksRange(String range);

  /// No description provided for @timetableListSeparator.
  ///
  /// In en, this message translates to:
  /// **', '**
  String get timetableListSeparator;

  /// No description provided for @timetableConfirmDelete.
  ///
  /// In en, this message translates to:
  /// **'Tap again to delete'**
  String get timetableConfirmDelete;

  /// No description provided for @profileMutualFollowing.
  ///
  /// In en, this message translates to:
  /// **'Mutual'**
  String get profileMutualFollowing;

  /// No description provided for @homeFeedSwitchToList.
  ///
  /// In en, this message translates to:
  /// **'Switch to list'**
  String get homeFeedSwitchToList;

  /// No description provided for @homeFeedSwitchToCard.
  ///
  /// In en, this message translates to:
  /// **'Switch to cards'**
  String get homeFeedSwitchToCard;

  /// No description provided for @profileStreamManage.
  ///
  /// In en, this message translates to:
  /// **'Manage'**
  String get profileStreamManage;

  /// No description provided for @searchFilterInCatalog.
  ///
  /// In en, this message translates to:
  /// **'Filter in the course catalog'**
  String get searchFilterInCatalog;

  /// No description provided for @profileEditAddCover.
  ///
  /// In en, this message translates to:
  /// **'Add a cover'**
  String get profileEditAddCover;

  /// No description provided for @profileEditAddSocialLinks.
  ///
  /// In en, this message translates to:
  /// **'Add social links'**
  String get profileEditAddSocialLinks;

  /// No description provided for @profileEditAddWebsite.
  ///
  /// In en, this message translates to:
  /// **'Add a website'**
  String get profileEditAddWebsite;

  /// No description provided for @profileEditBasics.
  ///
  /// In en, this message translates to:
  /// **'Basic information'**
  String get profileEditBasics;

  /// No description provided for @profileEditBioHint.
  ///
  /// In en, this message translates to:
  /// **'Tell people a little about yourself'**
  String get profileEditBioHint;

  /// No description provided for @profileEditChangeAvatar.
  ///
  /// In en, this message translates to:
  /// **'Change avatar'**
  String get profileEditChangeAvatar;

  /// No description provided for @profileEditChangeCover.
  ///
  /// In en, this message translates to:
  /// **'Change cover'**
  String get profileEditChangeCover;

  /// No description provided for @profileEditDisplay.
  ///
  /// In en, this message translates to:
  /// **'Display'**
  String get profileEditDisplay;

  /// No description provided for @profileEditDone.
  ///
  /// In en, this message translates to:
  /// **'Done'**
  String get profileEditDone;

  /// No description provided for @profileEditFromPhotos.
  ///
  /// In en, this message translates to:
  /// **'Choose from photos'**
  String get profileEditFromPhotos;

  /// No description provided for @profileEditLinks.
  ///
  /// In en, this message translates to:
  /// **'Links'**
  String get profileEditLinks;

  /// No description provided for @profileEditNicknameHint.
  ///
  /// In en, this message translates to:
  /// **'Your display name'**
  String get profileEditNicknameHint;

  /// No description provided for @profileEditSignatureHint.
  ///
  /// In en, this message translates to:
  /// **'Add a short signature'**
  String get profileEditSignatureHint;

  /// No description provided for @profileEditSocialHint.
  ///
  /// In en, this message translates to:
  /// **'Username or HTTPS link'**
  String get profileEditSocialHint;

  /// No description provided for @profileEditTakePhoto.
  ///
  /// In en, this message translates to:
  /// **'Take a photo'**
  String get profileEditTakePhoto;

  /// No description provided for @profileEditWebsiteUrl.
  ///
  /// In en, this message translates to:
  /// **'Website URL'**
  String get profileEditWebsiteUrl;

  /// No description provided for @profileLanguageHint.
  ///
  /// In en, this message translates to:
  /// **'Language of your public profile, separate from the app language.'**
  String get profileLanguageHint;

  /// No description provided for @profileEditBadgeSummary.
  ///
  /// In en, this message translates to:
  /// **'Wearing: {name} · {count} displayed'**
  String profileEditBadgeSummary(String name, int count);

  /// No description provided for @contentMineTitle.
  ///
  /// In en, this message translates to:
  /// **'My content'**
  String get contentMineTitle;

  /// No description provided for @settingsManageBadges.
  ///
  /// In en, this message translates to:
  /// **'Manage badges'**
  String get settingsManageBadges;

  /// No description provided for @campusSettings.
  ///
  /// In en, this message translates to:
  /// **'Campus settings'**
  String get campusSettings;

  /// No description provided for @scheduleStatusHelp.
  ///
  /// In en, this message translates to:
  /// **'Plan status and help'**
  String get scheduleStatusHelp;

  /// No description provided for @courseAddToPlanner.
  ///
  /// In en, this message translates to:
  /// **'Add to course planner'**
  String get courseAddToPlanner;

  /// No description provided for @coursePlannerSelectTerm.
  ///
  /// In en, this message translates to:
  /// **'Select the same term and your major before confirming the class. Existing plans stay unchanged.'**
  String get coursePlannerSelectTerm;

  /// No description provided for @coursePlannerUnavailable.
  ///
  /// In en, this message translates to:
  /// **'This class is unavailable for the term. Choose another offering from course details.'**
  String get coursePlannerUnavailable;

  /// No description provided for @coursePlannerCalendarsFailed.
  ///
  /// In en, this message translates to:
  /// **'Failed to load the term list. Check your network and try again.'**
  String get coursePlannerCalendarsFailed;

  /// No description provided for @authCheckEmailVerification.
  ///
  /// In en, this message translates to:
  /// **'Check email verification'**
  String get authCheckEmailVerification;

  /// No description provided for @authWriteRecoveryHint.
  ///
  /// In en, this message translates to:
  /// **'Your input stays here. Return after verification and continue manually.'**
  String get authWriteRecoveryHint;

  /// No description provided for @activationStatusRefresh.
  ///
  /// In en, this message translates to:
  /// **'Refresh status'**
  String get activationStatusRefresh;

  /// No description provided for @scheduleSearchNoMatch.
  ///
  /// In en, this message translates to:
  /// **'No course names match “{query}”'**
  String scheduleSearchNoMatch(String query);

  /// No description provided for @scheduleNoOptional.
  ///
  /// In en, this message translates to:
  /// **'No optional courses returned for this term'**
  String get scheduleNoOptional;

  /// No description provided for @scheduleMajorSearchHint.
  ///
  /// In en, this message translates to:
  /// **'Search major name or code'**
  String get scheduleMajorSearchHint;

  /// No description provided for @chatMessagePolicyLabel.
  ///
  /// In en, this message translates to:
  /// **'Who can start a conversation'**
  String get chatMessagePolicyLabel;

  /// No description provided for @activationStatusMailUnavailable.
  ///
  /// In en, this message translates to:
  /// **'Mail is unavailable. Refresh later.'**
  String get activationStatusMailUnavailable;

  /// No description provided for @activationStatusMissingEmail.
  ///
  /// In en, this message translates to:
  /// **'Add an email address in account settings first'**
  String get activationStatusMissingEmail;

  /// No description provided for @chatMessagePolicyTitle.
  ///
  /// In en, this message translates to:
  /// **'Private messages'**
  String get chatMessagePolicyTitle;

  /// No description provided for @campusTimetableNotConnected.
  ///
  /// In en, this message translates to:
  /// **'Tongji identity not connected'**
  String get campusTimetableNotConnected;

  /// No description provided for @scheduleSearchScope.
  ///
  /// In en, this message translates to:
  /// **'Search course names in {term}'**
  String scheduleSearchScope(String term);

  /// No description provided for @scheduleConfigureScope.
  ///
  /// In en, this message translates to:
  /// **'Configure course scope'**
  String get scheduleConfigureScope;

  /// No description provided for @chatMessagePolicySaved.
  ///
  /// In en, this message translates to:
  /// **'Message permissions saved to your account'**
  String get chatMessagePolicySaved;

  /// No description provided for @scheduleChangeMajorBody.
  ///
  /// In en, this message translates to:
  /// **'Changing the major clears {planCount} plans containing {courseCount} courses and {eventCount} custom events. Cancel to keep your current configuration and plans.'**
  String scheduleChangeMajorBody(
    int planCount,
    int courseCount,
    int eventCount,
  );

  /// No description provided for @activationStatusDailyLimit.
  ///
  /// In en, this message translates to:
  /// **'Daily limit reached. Try again tomorrow.'**
  String get activationStatusDailyLimit;

  /// No description provided for @activationStatusDisabled.
  ///
  /// In en, this message translates to:
  /// **'Email verification is currently disabled'**
  String get activationStatusDisabled;

  /// No description provided for @authVerificationPendingHint.
  ///
  /// In en, this message translates to:
  /// **'Use the link in your inbox, then refresh this page. If no email arrives, resend it or change the address. Some actions remain unavailable until verification.'**
  String get authVerificationPendingHint;

  /// No description provided for @scheduleChangeMajorUpdated.
  ///
  /// In en, this message translates to:
  /// **'Plan content changed. Please select the major again.'**
  String get scheduleChangeMajorUpdated;

  /// No description provided for @activationStatusCooldown.
  ///
  /// In en, this message translates to:
  /// **'Resend in {seconds} seconds'**
  String activationStatusCooldown(int seconds);

  /// No description provided for @authVerificationPending.
  ///
  /// In en, this message translates to:
  /// **'Email verification pending'**
  String get authVerificationPending;

  /// No description provided for @activationStatusFrozen.
  ///
  /// In en, this message translates to:
  /// **'This account cannot resend email'**
  String get activationStatusFrozen;

  /// No description provided for @authRegistrationUnavailable.
  ///
  /// In en, this message translates to:
  /// **'Registration is unavailable. Please try again later.'**
  String get authRegistrationUnavailable;

  /// No description provided for @imageViewerThumbnails.
  ///
  /// In en, this message translates to:
  /// **'Image thumbnails'**
  String get imageViewerThumbnails;

  /// No description provided for @activationStatusTarget.
  ///
  /// In en, this message translates to:
  /// **'Send to: {email}'**
  String activationStatusTarget(String email);

  /// No description provided for @activationStatusRemaining.
  ///
  /// In en, this message translates to:
  /// **'Resends left today: {count} / {limit}'**
  String activationStatusRemaining(int count, int limit);

  /// No description provided for @chatMessagePolicyNobody.
  ///
  /// In en, this message translates to:
  /// **'No new conversations'**
  String get chatMessagePolicyNobody;

  /// No description provided for @scheduleCourseScope.
  ///
  /// In en, this message translates to:
  /// **'Current scope: {scope}'**
  String scheduleCourseScope(String scope);

  /// No description provided for @activationStatusVerified.
  ///
  /// In en, this message translates to:
  /// **'Email verified. No resend needed.'**
  String get activationStatusVerified;

  /// No description provided for @authCheckSignupAvailability.
  ///
  /// In en, this message translates to:
  /// **'Check registration again'**
  String get authCheckSignupAvailability;

  /// No description provided for @scheduleSetupMissing.
  ///
  /// In en, this message translates to:
  /// **'Select {fields} before finding courses or classes.'**
  String scheduleSetupMissing(String fields);

  /// No description provided for @imageViewerOriginalSize.
  ///
  /// In en, this message translates to:
  /// **'Original size'**
  String get imageViewerOriginalSize;

  /// No description provided for @imageViewerFitPreview.
  ///
  /// In en, this message translates to:
  /// **'Fit preview'**
  String get imageViewerFitPreview;

  /// No description provided for @scheduleChangeMajorConfirm.
  ///
  /// In en, this message translates to:
  /// **'Change and clear'**
  String get scheduleChangeMajorConfirm;

  /// No description provided for @campusTimetableConnectBody.
  ///
  /// In en, this message translates to:
  /// **'Connect your Tongji identity to see your personal school timetable here. You can use the course catalog and schedule planner without connecting.'**
  String get campusTimetableConnectBody;

  /// No description provided for @chatMessagePolicyHint.
  ///
  /// In en, this message translates to:
  /// **'Conversations with actual messages can continue; empty conversations do not count. Blocks take precedence, including for bots.'**
  String get chatMessagePolicyHint;

  /// No description provided for @scheduleSearchReady.
  ///
  /// In en, this message translates to:
  /// **'Enter a course name to start'**
  String get scheduleSearchReady;

  /// No description provided for @scheduleNoCompulsory.
  ///
  /// In en, this message translates to:
  /// **'No compulsory courses returned for this scope'**
  String get scheduleNoCompulsory;

  /// No description provided for @scheduleMajorNoMatch.
  ///
  /// In en, this message translates to:
  /// **'No matching majors'**
  String get scheduleMajorNoMatch;

  /// No description provided for @scheduleChangeMajorTitle.
  ///
  /// In en, this message translates to:
  /// **'Change major and clear plans?'**
  String get scheduleChangeMajorTitle;

  /// No description provided for @scheduleEmptyCourseHint.
  ///
  /// In en, this message translates to:
  /// **'Adjust the course scope or search by course name.'**
  String get scheduleEmptyCourseHint;

  /// No description provided for @scheduleSetupTitle.
  ///
  /// In en, this message translates to:
  /// **'Set your course scope first'**
  String get scheduleSetupTitle;

  /// No description provided for @scheduleConfigChangeTitle.
  ///
  /// In en, this message translates to:
  /// **'Change setup?'**
  String get scheduleConfigChangeTitle;

  /// No description provided for @scheduleConfigChangeBody.
  ///
  /// In en, this message translates to:
  /// **'This clears courses and custom blocks from every plan. {planCount} plans contain {courseCount} courses and {eventCount} blocks. Plan names are kept.'**
  String scheduleConfigChangeBody(
    int planCount,
    int courseCount,
    int eventCount,
  );

  /// No description provided for @scheduleConfigChangePlan.
  ///
  /// In en, this message translates to:
  /// **'{name}: {courseCount} courses, {eventCount} blocks'**
  String scheduleConfigChangePlan(String name, int courseCount, int eventCount);

  /// No description provided for @scheduleConfigChangeSync.
  ///
  /// In en, this message translates to:
  /// **'If these plans are already synced, the cleared contents also sync to other devices.'**
  String get scheduleConfigChangeSync;

  /// No description provided for @scheduleConfigChangeConfirm.
  ///
  /// In en, this message translates to:
  /// **'Clear plans and switch'**
  String get scheduleConfigChangeConfirm;

  /// No description provided for @scheduleConfigChangeUpdated.
  ///
  /// In en, this message translates to:
  /// **'Plans changed. Choose again and review the current impact.'**
  String get scheduleConfigChangeUpdated;

  /// No description provided for @unreadStyleTitle.
  ///
  /// In en, this message translates to:
  /// **'Unread indicators'**
  String get unreadStyleTitle;

  /// No description provided for @unreadStyleNumbers.
  ///
  /// In en, this message translates to:
  /// **'Show unread counts'**
  String get unreadStyleNumbers;

  /// No description provided for @unreadStyleHint.
  ///
  /// In en, this message translates to:
  /// **'Turn off to show dots. This setting syncs between Web and App for this account without marking anything read or changing push delivery.'**
  String get unreadStyleHint;

  /// No description provided for @unreadStyleSaving.
  ///
  /// In en, this message translates to:
  /// **'Saving indicator style…'**
  String get unreadStyleSaving;

  /// No description provided for @previewBuildPending.
  ///
  /// In en, this message translates to:
  /// **'A newer dev build is in progress. This is still the latest available build for this platform.'**
  String get previewBuildPending;

  /// No description provided for @unreadBadgeCategoriesTitle.
  ///
  /// In en, this message translates to:
  /// **'Categories included in badges'**
  String get unreadBadgeCategoriesTitle;

  /// No description provided for @unreadBadgeCategoriesHint.
  ///
  /// In en, this message translates to:
  /// **'Only selected categories count toward notification badges. Replies containing a direct @ mention count as Mentions. This does not mark notifications read or change push or private message badges.'**
  String get unreadBadgeCategoriesHint;

  /// No description provided for @settingsCommentView.
  ///
  /// In en, this message translates to:
  /// **'Comment view'**
  String get settingsCommentView;

  /// No description provided for @settingsCommentViewTreeDesc.
  ///
  /// In en, this message translates to:
  /// **'Group replies under each comment'**
  String get settingsCommentViewTreeDesc;

  /// No description provided for @settingsCommentViewFlatDesc.
  ///
  /// In en, this message translates to:
  /// **'List replies chronologically with quoted parents'**
  String get settingsCommentViewFlatDesc;

  /// No description provided for @commentViewTree.
  ///
  /// In en, this message translates to:
  /// **'Tree'**
  String get commentViewTree;

  /// No description provided for @commentViewFlat.
  ///
  /// In en, this message translates to:
  /// **'Flat'**
  String get commentViewFlat;

  /// No description provided for @commentAuthorOp.
  ///
  /// In en, this message translates to:
  /// **'OP'**
  String get commentAuthorOp;

  /// No description provided for @commentTreeReplyTo.
  ///
  /// In en, this message translates to:
  /// **'Reply {name}'**
  String commentTreeReplyTo(String name);

  /// No description provided for @commentTreeExpandReplies.
  ///
  /// In en, this message translates to:
  /// **'{count, plural, =1{Expand 1 reply} other{Expand {count} replies}}'**
  String commentTreeExpandReplies(int count);

  /// No description provided for @commentTreeCollapseReplies.
  ///
  /// In en, this message translates to:
  /// **'Collapse'**
  String get commentTreeCollapseReplies;

  /// No description provided for @settingsLiquidGlassLayoutTitle.
  ///
  /// In en, this message translates to:
  /// **'Liquid Glass & large-screen layout'**
  String get settingsLiquidGlassLayoutTitle;

  /// No description provided for @settingsGlassClarityTitle.
  ///
  /// In en, this message translates to:
  /// **'Glass clarity'**
  String get settingsGlassClarityTitle;

  /// No description provided for @settingsGlassClarityClear.
  ///
  /// In en, this message translates to:
  /// **'Clear'**
  String get settingsGlassClarityClear;

  /// No description provided for @settingsGlassClarityBalanced.
  ///
  /// In en, this message translates to:
  /// **'Balanced'**
  String get settingsGlassClarityBalanced;

  /// No description provided for @settingsGlassClarityFrosted.
  ///
  /// In en, this message translates to:
  /// **'Frosted'**
  String get settingsGlassClarityFrosted;

  /// No description provided for @settingsGlassClarityOff.
  ///
  /// In en, this message translates to:
  /// **'Off'**
  String get settingsGlassClarityOff;

  /// No description provided for @settingsGlassClarityClearDesc.
  ///
  /// In en, this message translates to:
  /// **'High translucency with full bevel refraction for crisp depth.'**
  String get settingsGlassClarityClearDesc;

  /// No description provided for @settingsGlassClarityBalancedDesc.
  ///
  /// In en, this message translates to:
  /// **'Recommended default balancing glass depth and dense-text legibility.'**
  String get settingsGlassClarityBalancedDesc;

  /// No description provided for @settingsGlassClarityFrostedDesc.
  ///
  /// In en, this message translates to:
  /// **'Higher diffusion with refraction off for focused reading and lower power.'**
  String get settingsGlassClarityFrostedDesc;

  /// No description provided for @settingsGlassClarityOffDesc.
  ///
  /// In en, this message translates to:
  /// **'Disables live blur and refraction in favor of high-contrast solid surfaces.'**
  String get settingsGlassClarityOffDesc;

  /// No description provided for @settingsGlassTierLabel.
  ///
  /// In en, this message translates to:
  /// **'Active optical tier: {tier}'**
  String settingsGlassTierLabel(String tier);

  /// No description provided for @settingsGlassTierADesc.
  ///
  /// In en, this message translates to:
  /// **'Tier A · Full optical refraction'**
  String get settingsGlassTierADesc;

  /// No description provided for @settingsGlassTierBDesc.
  ///
  /// In en, this message translates to:
  /// **'Tier B · Refined optical frost'**
  String get settingsGlassTierBDesc;

  /// No description provided for @settingsGlassTierCDesc.
  ///
  /// In en, this message translates to:
  /// **'Tier C · High-contrast solid surface'**
  String get settingsGlassTierCDesc;

  /// No description provided for @settingsGlassSystemOverrideNotice.
  ///
  /// In en, this message translates to:
  /// **'System override active ({reasons}). Glass intensity is adjusted automatically.'**
  String settingsGlassSystemOverrideNotice(String reasons);

  /// No description provided for @settingsGlassOverrideTransparency.
  ///
  /// In en, this message translates to:
  /// **'Reduce Transparency'**
  String get settingsGlassOverrideTransparency;

  /// No description provided for @settingsGlassOverrideHighContrast.
  ///
  /// In en, this message translates to:
  /// **'Increase Contrast'**
  String get settingsGlassOverrideHighContrast;

  /// No description provided for @settingsGlassOverrideLowPower.
  ///
  /// In en, this message translates to:
  /// **'Low Power Mode'**
  String get settingsGlassOverrideLowPower;

  /// No description provided for @settingsGlassOverrideThermal.
  ///
  /// In en, this message translates to:
  /// **'Thermal throttling'**
  String get settingsGlassOverrideThermal;

  /// No description provided for @settingsGlassOverrideAssistive.
  ///
  /// In en, this message translates to:
  /// **'Assistive navigation'**
  String get settingsGlassOverrideAssistive;

  /// No description provided for @settingsRailEdgeTitle.
  ///
  /// In en, this message translates to:
  /// **'Foldable side rail edge'**
  String get settingsRailEdgeTitle;

  /// No description provided for @settingsRailEdgeAuto.
  ///
  /// In en, this message translates to:
  /// **'Auto'**
  String get settingsRailEdgeAuto;

  /// No description provided for @settingsRailEdgeTrailing.
  ///
  /// In en, this message translates to:
  /// **'Right'**
  String get settingsRailEdgeTrailing;

  /// No description provided for @settingsRailEdgeLeading.
  ///
  /// In en, this message translates to:
  /// **'Left'**
  String get settingsRailEdgeLeading;

  /// No description provided for @settingsRailEdgeDesc.
  ///
  /// In en, this message translates to:
  /// **'Choose which edge holds the vertical thumb rail on unfolded displays. Pick Left for left-hand thumb reach, or Auto to mirror automatically in Split View.'**
  String get settingsRailEdgeDesc;

  /// No description provided for @settingsGlassPreviewBadge.
  ///
  /// In en, this message translates to:
  /// **'Live preview'**
  String get settingsGlassPreviewBadge;

  /// No description provided for @settingsPasskeyBiometricHint.
  ///
  /// In en, this message translates to:
  /// **'When prompted by the system, confirm with Touch ID (including the side button), Face ID, or your device passcode.'**
  String get settingsPasskeyBiometricHint;

  /// No description provided for @topicRepost.
  ///
  /// In en, this message translates to:
  /// **'Repost'**
  String get topicRepost;

  /// No description provided for @topicUndoRepost.
  ///
  /// In en, this message translates to:
  /// **'Undo repost'**
  String get topicUndoRepost;

  /// No description provided for @topicQuote.
  ///
  /// In en, this message translates to:
  /// **'Quote'**
  String get topicQuote;

  /// No description provided for @topicReposted.
  ///
  /// In en, this message translates to:
  /// **'Reposted'**
  String get topicReposted;

  /// No description provided for @topicRepostedByYou.
  ///
  /// In en, this message translates to:
  /// **'You reposted'**
  String get topicRepostedByYou;

  /// No description provided for @topicRepostedBy.
  ///
  /// In en, this message translates to:
  /// **'{name} reposted'**
  String topicRepostedBy(String name);

  /// No description provided for @topicQuoteUnavailable.
  ///
  /// In en, this message translates to:
  /// **'This post is unavailable'**
  String get topicQuoteUnavailable;

  /// No description provided for @topicQuoteRemove.
  ///
  /// In en, this message translates to:
  /// **'Remove quote'**
  String get topicQuoteRemove;

  /// No description provided for @profileReposts.
  ///
  /// In en, this message translates to:
  /// **'Reposts'**
  String get profileReposts;

  /// No description provided for @profileEmptyReposts.
  ///
  /// In en, this message translates to:
  /// **'No reposts yet'**
  String get profileEmptyReposts;

  /// No description provided for @notificationRepost.
  ///
  /// In en, this message translates to:
  /// **'{actor} reposted your post'**
  String notificationRepost(String actor);

  /// No description provided for @notificationRepostTopic.
  ///
  /// In en, this message translates to:
  /// **'{actor} reposted “{topic}”'**
  String notificationRepostTopic(String actor, String topic);

  /// No description provided for @notificationQuote.
  ///
  /// In en, this message translates to:
  /// **'{actor} quoted your post'**
  String notificationQuote(String actor);

  /// No description provided for @notificationQuoteTopic.
  ///
  /// In en, this message translates to:
  /// **'{actor} quoted “{topic}”'**
  String notificationQuoteTopic(String actor, String topic);
}

class _AppLocalizationsDelegate
    extends LocalizationsDelegate<AppLocalizations> {
  const _AppLocalizationsDelegate();

  @override
  Future<AppLocalizations> load(Locale locale) {
    return SynchronousFuture<AppLocalizations>(lookupAppLocalizations(locale));
  }

  @override
  bool isSupported(Locale locale) =>
      <String>['de', 'en', 'ja', 'zh'].contains(locale.languageCode);

  @override
  bool shouldReload(_AppLocalizationsDelegate old) => false;
}

AppLocalizations lookupAppLocalizations(Locale locale) {
  // Lookup logic when only language code is specified.
  switch (locale.languageCode) {
    case 'de':
      return AppLocalizationsDe();
    case 'en':
      return AppLocalizationsEn();
    case 'ja':
      return AppLocalizationsJa();
    case 'zh':
      return AppLocalizationsZh();
  }

  throw FlutterError(
    'AppLocalizations.delegate failed to load unsupported locale "$locale". This is likely '
    'an issue with the localizations generation tool. Please file an issue '
    'on GitHub with a reproducible sample app and the gen-l10n configuration '
    'that was used.',
  );
}
