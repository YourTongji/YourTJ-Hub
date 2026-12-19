// ignore: unused_import
import 'package:intl/intl.dart' as intl;
import 'app_localizations.dart';

// ignore_for_file: type=lint

/// The translations for German (`de`).
class AppLocalizationsDe extends AppLocalizations {
  AppLocalizationsDe([String locale = 'de']) : super(locale);

  @override
  String get inboxMailBadge => 'Abzeichen';

  @override
  String get inboxMailRewards => 'Beigefügte Belohnungen';

  @override
  String get inboxMailUnsupported =>
      'Dieser Teil der Nachricht kann in dieser Version nicht angezeigt werden.';

  @override
  String get agentRepliesDisabled =>
      'Der Autor hat Bot-Antworten ausgeschaltet';

  @override
  String get agentRepliesHelp =>
      'Wenn aus, können die Bot-Konten dieser Seite hier nicht antworten. Bestehende Antworten bleiben.';

  @override
  String get campusCourseReviews => 'Kursbewertungen';

  @override
  String get myCourseReviewsTitle => 'Meine Kursbewertungen';

  @override
  String get myCourseReviewsEmpty =>
      'Noch keine Bewertungen. Entdecke den Kurskatalog.';

  @override
  String get myCourseReviewHidden =>
      'Diese Bewertung ist ausgeblendet. Du kannst sie hier löschen.';

  @override
  String get myCourseReviewUnavailable =>
      'Dieser Kurs ist nicht verfügbar. Du kannst deine Bewertung weiterhin verwalten.';

  @override
  String get myCourseReviewOpen => 'Details ansehen';

  @override
  String get courseReviewNetworkError =>
      'Verbindung fehlgeschlagen. Bitte Verbindung prüfen und erneut versuchen; deine Bewertung bleibt erhalten.';

  @override
  String get courseReviewUnknownError =>
      'Die Bewertung konnte nicht gespeichert werden. Der Server hat keinen konkreten Grund angegeben. Bitte später erneut versuchen.';

  @override
  String get commonHideKeyboard => 'Tastatur ausblenden';

  @override
  String get appTitle => 'YourTJ';

  @override
  String get navHome => 'Startseite';

  @override
  String get navHomeCompact => 'Start';

  @override
  String get navNotificationsCompact => 'Hinweise';

  @override
  String get navMessagesCompact => 'Chats';

  @override
  String get navSearch => 'Suchen';

  @override
  String get navPublish => 'Veröffentlichen';

  @override
  String get navMessages => 'Direktnachrichten';

  @override
  String get navProfile => 'Mein Profil';

  @override
  String get commonCancel => 'Abbrechen';

  @override
  String get commonSave => 'Speichern';

  @override
  String imageViewPosition(int index, int count) {
    return 'Bild $index von $count ansehen';
  }

  @override
  String get imageSave => 'Bild speichern';

  @override
  String get imageSaved => 'Bild gespeichert';

  @override
  String get imageSaveFailed =>
      'Bild konnte nicht gespeichert werden. Bitte später erneut versuchen.';

  @override
  String get imageUnavailable => 'Dieses Bild kann nicht angezeigt werden';

  @override
  String get imageUnavailableNetwork =>
      'Das Netzwerk hat das Bild blockiert. Bitte später erneut versuchen.';

  @override
  String get imageUnavailableFormat => 'Nicht unterstütztes Bildformat';

  @override
  String get imageRetry => 'Erneut versuchen';

  @override
  String get imageOpenInBrowser => 'Im Browser öffnen';

  @override
  String get imagePermissionDenied =>
      'Der Fotozugriff wurde abgelehnt. Erlaube ihn in den Systemeinstellungen.';

  @override
  String get announcementLabel => 'Ankündigung';

  @override
  String get announcementCollapse => 'Ankündigung einklappen';

  @override
  String get announcementCollapseAction => 'Einklappen';

  @override
  String get announcementExpand => 'Ankündigung ausklappen';

  @override
  String announcementItem(int index) {
    return 'Ankündigung $index';
  }

  @override
  String get commonLoading => 'Wird geladen…';

  @override
  String get tabPageLoading => 'Wird gerade geladen…';

  @override
  String get commonLoadMore => 'Mehr laden';

  @override
  String get commonRetry => 'Erneut versuchen';

  @override
  String get commonClose => 'Schließen';

  @override
  String get commonSend => 'Senden';

  @override
  String get commonSearch => 'Suchen';

  @override
  String get commonEdit => 'Bearbeiten';

  @override
  String get commonCurrent => 'Aktuell';

  @override
  String get commonEmpty => 'Keine Themen';

  @override
  String get commonBack => 'Zurück';

  @override
  String get commonBackToTop => 'Nach oben';

  @override
  String get commonUseLightTheme => 'Helles Design verwenden';

  @override
  String get commonUseDarkTheme => 'Dunkles Design verwenden';

  @override
  String get timeAgoJustNow => 'gerade eben';

  @override
  String timeAgoMinutes(int count) {
    return 'vor $count Minuten';
  }

  @override
  String timeAgoHours(int count) {
    return 'vor $count Stunden';
  }

  @override
  String timeAgoDays(int count) {
    return 'vor $count Tagen';
  }

  @override
  String timeAgoWeeks(int count) {
    return 'vor $count Wo.';
  }

  @override
  String timeAgoMonths(int count) {
    return 'vor $count Mon.';
  }

  @override
  String timeAgoYears(int count) {
    return 'vor $count J.';
  }

  @override
  String get authLoginTitle => 'Anmelden';

  @override
  String get authRegisterTitle => 'Konto erstellen';

  @override
  String get authForgotTitle => 'Passwort zurücksetzen';

  @override
  String get authContinueAfterLogin =>
      'Melde dich an, um dort weiterzumachen, wo du aufgehört hast.';

  @override
  String get authSignInMethods => 'Weitere Anmeldeoptionen';

  @override
  String get authMoreSignInMethods => 'Weitere Optionen';

  @override
  String get authLoginSubtitle =>
      'Willkommen zurück. Setze deine Diskussionen und Beiträge fort.';

  @override
  String get authRegisterSubtitle =>
      'Erstelle ein Konto und tausche dich auf dem Campus aus.';

  @override
  String get authForgotSubtitle =>
      'Gib deine E-Mail ein und wir senden dir eine Nachricht zum Zurücksetzen des Passworts.';

  @override
  String get authUsernameOrEmail => 'Nutzername/E-Mail';

  @override
  String get authRegistrationUsernameRules =>
      '6–32 Zeichen: englische Buchstaben, Ziffern, Unterstriche (_) und Bindestriche (-).';

  @override
  String get authRegistrationPasswordRules =>
      '6–64 Zeichen mit mindestens einem englischen Buchstaben (A–Z/a–z) und einer Ziffer (0–9). Weitere Zeichen sind erlaubt.';

  @override
  String get authUsername => 'Benutzername';

  @override
  String get authEmail => 'E-Mail';

  @override
  String get authPassword => 'Passwort';

  @override
  String get authNewPassword => 'Neues Passwort';

  @override
  String get authConfirmPassword => 'Passwort bestätigen';

  @override
  String get authShowPassword => 'Passwort anzeigen';

  @override
  String get authHidePassword => 'Passwort verbergen';

  @override
  String get authCaptcha => 'Captcha';

  @override
  String get authForgotPassword => 'Passwort vergessen?';

  @override
  String get authCreateAccount => 'Konto erstellen';

  @override
  String get authSendResetEmail => 'Zurücksetzungs-E-Mail senden';

  @override
  String get authBackToLogin => 'Zurück zur Anmeldung';

  @override
  String get authTwoFactorTitle => 'Zwei-Faktor-Authentifizierung';

  @override
  String get authTwoFactorCode => 'TOTP-Code';

  @override
  String get authVerify => 'Überprüfen';

  @override
  String get authGetCode => 'Code anfordern';

  @override
  String get authRefreshCaptcha => 'Captcha erneuern';

  @override
  String get authCaptchaRequired => 'Bitte Captcha eingeben';

  @override
  String get publishCaptchaExplanation =>
      'Das Forum kann bei vielen Beiträgen und Antworten von neuen Konten ein Captcha verlangen. Bei nachlassender Aktivität oder sobald das Konto das festgelegte Alter erreicht, entfällt diese Anforderung.';

  @override
  String get authOidcLogin => 'Mit YourTJ anmelden';

  @override
  String get authRegisterEmailVerify =>
      'Konto erstellt. Bestätige deine E-Mail über dein Postfach. Kommt keine Nachricht an, kannst du sie unter Kontosicherheit erneut anfordern oder die Adresse ändern.';

  @override
  String get authActivationRequired =>
      'Bitte aktiviere zuerst dein Konto über die E-Mail in deinem Postfach.';

  @override
  String get authResendActivationEmail => 'Bestätigungs-E-Mail erneut senden';

  @override
  String get authRegisterSuccess => 'Konto erstellt.';

  @override
  String get authResetEmailSent =>
      'E-Mail zum Zurücksetzen gesendet. Bitte prüfe deinen Posteingang.';

  @override
  String get authLoading => 'Wird verarbeitet …';

  @override
  String get authCacheClearFailed =>
      'Die Offline-Daten des vorherigen Kontos konnten nicht gelöscht werden. Bitte erneut versuchen.';

  @override
  String get authSessionSaveFailed =>
      'Die neue Sitzung konnte nicht sicher gespeichert werden. Bitte erneut versuchen.';

  @override
  String get loginWelcome => 'Willkommen bei YourTJ';

  @override
  String get loginModeLogin => 'Login';

  @override
  String get loginModeRegister => 'Neues Konto';

  @override
  String get loginModeForgot => 'Passwort vergessen';

  @override
  String get publishTitle => 'Thema veröffentlichen';

  @override
  String get publishEditTitle => 'Thema bearbeiten';

  @override
  String get publishPublish => 'Veröffentlichen';

  @override
  String get publishSaveDraft => 'Entwurf speichern';

  @override
  String get publishTitleField => 'Titel';

  @override
  String get publishAddTitle => 'Titel hinzufügen';

  @override
  String get publishTitleHint => 'Titel eingeben (5–100 Zeichen)';

  @override
  String get publishBodyPlaceholder => 'Inhalt …';

  @override
  String get publishTitleRequired => 'Bitte einen Titel eingeben';

  @override
  String get publishContentRequired => 'Bitte einen Inhalt eingeben';

  @override
  String get publishSuccess => 'Veröffentlicht';

  @override
  String get publishSavedDraft => 'Als Entwurf gespeichert';

  @override
  String publishFailed(String error) {
    return 'Veröffentlichung fehlgeschlagen: $error';
  }

  @override
  String publishImageFailed(String error) {
    return 'Bild-Upload fehlgeschlagen: $error';
  }

  @override
  String get composePreview => 'Vorschau';

  @override
  String get composeEdit => 'Bearbeiten';

  @override
  String get publishBodyField => 'Inhalt';

  @override
  String get publishCategoryRequired => 'Wähle mindestens eine Kategorie';

  @override
  String get publishPreviewEmpty =>
      'Beginne zu schreiben, um hier eine formatierte Vorschau zu sehen';

  @override
  String publishLoadFailed(String error) {
    return 'Editor-Daten konnten nicht geladen werden: $error';
  }

  @override
  String get publishToolBold => 'Fett';

  @override
  String get publishToolItalic => 'Kursiv';

  @override
  String get publishToolStrike => 'Durchgestrichen';

  @override
  String get publishToolQuote => 'Zitat';

  @override
  String get publishToolCode => 'Inline-Code';

  @override
  String get publishToolBulletList => 'Aufzählungsliste';

  @override
  String get publishToolOrderedList => 'Nummerierte Liste';

  @override
  String get publishToolImage => 'Bild hinzufügen';

  @override
  String get publishRemoveImage => 'Bild entfernen';

  @override
  String topicReplyTarget(String name) {
    return 'Antwort an $name';
  }

  @override
  String get topicTitle => 'Thema';

  @override
  String get topicSelectionPrompt =>
      'Wähle ein Thema, um den Beitrag und die Antworten zu lesen.';

  @override
  String get topicReply => 'Antworten';

  @override
  String get topicReplySuccess => 'Antwort veröffentlicht';

  @override
  String topicReplyFailed(String error) {
    return 'Antwort fehlgeschlagen: $error';
  }

  @override
  String get topicReplyHint => 'Kommentar schreiben …';

  @override
  String get topicReplyTargetUnavailable =>
      'Die ursprüngliche Antwort ist nicht verfügbar';

  @override
  String get topicReplying => 'Antwort verfassen … (zum Abbrechen tippen)';

  @override
  String get topicReport => 'Beitrag melden';

  @override
  String get topicReportHint => 'Grund beschreiben';

  @override
  String get topicReportSubmit => 'Senden';

  @override
  String get topicReportSubmitted => 'Meldung gesendet';

  @override
  String topicReportFailed(String error) {
    return 'Meldung fehlgeschlagen: $error';
  }

  @override
  String get topicWatch => 'Antworten auf dieses Thema verfolgen';

  @override
  String get topicUnwatch => 'Thema nicht mehr verfolgen';

  @override
  String topicReplies(int count) {
    return '$count Antworten';
  }

  @override
  String get topicNoTitle => 'Ohne Titel';

  @override
  String get profileTitle => 'Profil';

  @override
  String get profileFollow => 'Folgen';

  @override
  String get profileFollowing => 'Folgt';

  @override
  String get profileTopics => 'Themen';

  @override
  String get profilePosts => 'Beiträge';

  @override
  String get profileReplies => 'Antworten';

  @override
  String get profileLikedPosts => 'Gefällt mir';

  @override
  String get profileLikes => 'Gefällt mir';

  @override
  String get profileFollowers => 'Follower';

  @override
  String get profileFollowingCount => 'Folgt';

  @override
  String get profileBadges => 'Badges';

  @override
  String get profileNoBadges => 'Keine Abzeichen';

  @override
  String get profileEmptyActivity => 'Noch keine Aktivität';

  @override
  String get profileEmptyTopics => 'Noch keine Themen';

  @override
  String get profileEmptyReplies => 'Noch keine Antworten';

  @override
  String get profileEmptyLikes => 'Noch keine Likes';

  @override
  String get profileEmptyBookmarks => 'Noch keine Lesezeichen';

  @override
  String get profileEmptyFollowing => 'Folgt noch niemandem';

  @override
  String get profileEmptyFollowers => 'Noch keine Follower';

  @override
  String get profileNotLoggedIn => 'Nicht angemeldet';

  @override
  String get messagesTitle => 'Direktnachrichten';

  @override
  String get messagesEmpty => 'Noch keine Unterhaltungen';

  @override
  String get messagesEmptyDescription =>
      'Beginne eine Unterhaltung mit jemandem aus der Community.';

  @override
  String get messagesSearchConversations => 'Unterhaltungen suchen';

  @override
  String get messagesConversation => 'Private Unterhaltung';

  @override
  String messagesViewProfile(String name) {
    return 'Profil von $name ansehen';
  }

  @override
  String get messagesStartChat => 'Chat starten';

  @override
  String messagesFirstMessageTo(String user) {
    return 'Sende $user die erste Nachricht.';
  }

  @override
  String get messagesNoMessagesYet => 'Noch keine Nachrichten';

  @override
  String get messagesEmptyDetail => 'Noch keine Nachrichten. Sag Hallo!';

  @override
  String get messagesImage => 'Bild';

  @override
  String get messagesAttachments => 'Anhänge';

  @override
  String get messagesInputHint => 'Nachricht eingeben …';

  @override
  String get messagesEmoji => 'Emoji';

  @override
  String get messagesKeyboard => 'Tastatur';

  @override
  String get messagesCopyAll => 'Ganze Nachricht kopieren';

  @override
  String messagesSendFailed(String error) {
    return 'Senden fehlgeschlagen: $error';
  }

  @override
  String get notificationsTitle => 'Benachrichtigungen';

  @override
  String get notificationsEmpty => 'Keine Benachrichtigungen';

  @override
  String get notificationsMarkAllRead => 'Alle als gelesen markieren';

  @override
  String get notificationsAll => 'Alle';

  @override
  String get notificationsUnread => 'Ungelesen';

  @override
  String get searchHint => 'Themen, Nutzer, Kategorien suchen …';

  @override
  String get searchUnavailable => 'Suche nicht verfügbar';

  @override
  String searchResultCount(int shown, int total) {
    return '$shown angezeigt · $total Treffer';
  }

  @override
  String get searchAll => 'Alle';

  @override
  String get searchTopics => 'Themen';

  @override
  String get searchUsers => 'Benutzer';

  @override
  String get searchCategories => 'Kategorien';

  @override
  String get categoryTitle => 'Kategorie';

  @override
  String get settingsTitle => 'Einstellungen';

  @override
  String get settingsTabProfile => 'Profil';

  @override
  String get settingsTabAccount => 'Konto und Sicherheit';

  @override
  String get settingsTabPrivacy => 'Datenschutz';

  @override
  String get settingsTabBinding => 'Verknüpfungen';

  @override
  String get settingsTabSecurity => 'Sicherheit';

  @override
  String get settingsSectionProfile => 'Persönliche Angaben';

  @override
  String get settingsNickname => 'Anzeigename';

  @override
  String get settingsNicknameEdit => 'Anzeigenamen bearbeiten';

  @override
  String get settingsBio => 'Biografie';

  @override
  String get settingsBioEdit => 'Biografie bearbeiten';

  @override
  String get settingsAvatar => 'Profilbild';

  @override
  String get settingsAvatarUpload => 'Profilfoto auswählen und zuschneiden';

  @override
  String get settingsAvatarUploading => 'Wird hochgeladen …';

  @override
  String settingsAvatarUploadFailed(String error) {
    return 'Profilbild-Upload fehlgeschlagen: $error';
  }

  @override
  String get settingsEmail => 'E-Mail';

  @override
  String get settingsEmailEdit => 'Verknüpfte E-Mail-Adresse ändern';

  @override
  String get settingsEmailUpdated =>
      'E-Mail-Adresse aktualisiert. Bitte bestätigen.';

  @override
  String get settingsEmailOAuthReauthRequired =>
      'Dieses reine OAuth-Konto muss über den Anbieter erneut authentifiziert werden, bevor eine E-Mail-Adresse festgelegt werden kann. Kontaktiere bei Bedarf einen Administrator.';

  @override
  String settingsEmailFailed(String error) {
    return 'E-Mail-Änderung fehlgeschlagen: $error';
  }

  @override
  String get settingsNewEmail => 'Neue E-Mail-Adresse';

  @override
  String get settingsChangePassword => 'Passwort ändern';

  @override
  String get settingsChangePasswordSub => 'Anmeldepasswort ändern';

  @override
  String get settingsCurrentPassword => 'Aktuelles Passwort';

  @override
  String get settingsPasswordUpdated => 'Passwort aktualisiert';

  @override
  String settingsPasswordFailed(String error) {
    return 'Passwortänderung fehlgeschlagen: $error';
  }

  @override
  String get settingsBadge => 'Badges';

  @override
  String get settingsBadgeNone => 'Keines ausgewählt';

  @override
  String settingsBadgeCurrent(String name) {
    return 'Aktuell: $name';
  }

  @override
  String get settingsBadgePick => 'Abzeichen auswählen';

  @override
  String get settingsBadgeNoOptions => 'Keine tragbaren Abzeichen';

  @override
  String get settingsBadgeUpdated => 'Abzeichen aktualisiert';

  @override
  String settingsBadgeFailed(String error) {
    return 'Abzeichen konnte nicht aktualisiert werden: $error';
  }

  @override
  String get settingsOAuth => 'Verknüpfte Konten';

  @override
  String get settingsOAuthSub => 'GitHub-, Google- und Apple-Anmeldungen';

  @override
  String get settingsOAuthManage => 'Kontoverknüpfungen verwalten';

  @override
  String get settingsOAuthBindings => 'Kontoverknüpfungen';

  @override
  String get settingsBound => 'Verknüpft';

  @override
  String get settingsUnbound => 'Nicht verknüpft';

  @override
  String get settingsUnbind => 'Verknüpfung trennen';

  @override
  String get settingsUnboundDone => 'Verknüpfung getrennt';

  @override
  String settingsUnbindFailed(String error) {
    return 'Trennen fehlgeschlagen: $error';
  }

  @override
  String settingsLoadBindingsFailed(String error) {
    return 'Verknüpfungen konnten nicht geladen werden: $error';
  }

  @override
  String get settingsPrivacyDirect => 'Nachrichten nur für Freunde sichtbar';

  @override
  String get settingsPrivacyLikes => 'Meine Likes öffentlich anzeigen';

  @override
  String get settingsSessions => 'Sitzungen verwalten';

  @override
  String get settingsSessionsEmpty => 'Keine Unterhaltungen';

  @override
  String get settingsRevokeAll => 'Alle Sitzungen beenden';

  @override
  String get settingsRevoked => 'Sitzung widerrufen';

  @override
  String settingsRevokeFailed(String error) {
    return 'Beenden fehlgeschlagen: $error';
  }

  @override
  String get settingsRevokeAllDone => 'Alle Sitzungen beendet';

  @override
  String settingsOpFailed(String error) {
    return 'Aktion fehlgeschlagen: $error';
  }

  @override
  String get settingsDevice => 'Dieses Gerät';

  @override
  String get settingsYourAccount => 'Dein Konto';

  @override
  String get settingsThemeLight => 'Hell';

  @override
  String get settingsThemeDark => 'Dunkel';

  @override
  String get settingsRevokeSession => 'Diese Sitzung widerrufen';

  @override
  String get settingsAppearance => 'Darstellung';

  @override
  String get decorationAppearance => 'Aussehen';

  @override
  String get decorationTitle => 'Avatarrahmen & farbige Namen';

  @override
  String get decorationFrame => 'Avatarrahmen';

  @override
  String get decorationNickname => 'Farbige Namen';

  @override
  String get decorationGrant => 'Stile werden von Administratoren vergeben.';

  @override
  String get decorationNone => 'Keine';

  @override
  String get decorationPreview => 'Vorschau';

  @override
  String get decorationEquip => 'Diesen Stil verwenden';

  @override
  String get decorationLocked => 'Nicht erworben';

  @override
  String get decorationEquipped => 'Angelegt';

  @override
  String get decorationAvailable => 'Verfügbar';

  @override
  String get decorationCurrent => 'Aktuelles Aussehen';

  @override
  String get decorationPreviewOnly => 'Nur Vorschau';

  @override
  String get decorationLockedHint =>
      'Nicht erworben. Du kannst diesen Stil ansehen.';

  @override
  String get settingsDarkMode => 'Dunkler Modus';

  @override
  String get settingsDarkCurrent => 'Aktuell: dunkel';

  @override
  String get settingsLightCurrent => 'Aktuell: hell';

  @override
  String get settingsAbout => 'Über die Community';

  @override
  String get settingsAboutVersion =>
      'v0.1.0 · Campusforum der Tongji-Universität';

  @override
  String get settingsEditProfile => 'Profil bearbeiten';

  @override
  String get settingsSignature => 'Signatur';

  @override
  String get settingsSaveInfo => 'Speichern';

  @override
  String get settingsInfoSaved => 'Profil aktualisiert';

  @override
  String settingsInfoFailed(String error) {
    return 'Profiländerung fehlgeschlagen: $error';
  }

  @override
  String get settingsUserDataLoading => 'Kontodaten werden geladen …';

  @override
  String get settingsFillComplete => 'Bitte alle Felder ausfüllen';

  @override
  String get settingsSecondPhase => 'Für Phase 2 geplant';

  @override
  String get settingsTotpTitle => 'Zwei-Faktor-Authentifizierung (TOTP)';

  @override
  String get settingsTotpEnable => 'Aktivieren';

  @override
  String get settingsTotpDisable => 'Deaktivieren';

  @override
  String get settingsTotpPasswordPrompt =>
      'Passwort zur Verwaltung von TOTP eingeben';

  @override
  String get settingsTotpSetupSecret =>
      'In der Authenticator-App scannen oder den Schlüssel eingeben';

  @override
  String get settingsTotpCode => '6-stelligen Code eingeben';

  @override
  String get settingsTotpRecoveryCodes =>
      'Wiederherstellungscodes (sicher aufbewahren):';

  @override
  String get settingsTotpEnabled => 'TOTP aktiviert';

  @override
  String get settingsTotpDisabled => 'TOTP deaktiviert';

  @override
  String settingsTotpFailed(String error) {
    return 'TOTP-Aktion fehlgeschlagen: $error';
  }

  @override
  String get settingsTotpDisableTitle => 'TOTP deaktivieren';

  @override
  String get settingsTotpEnableTitle => 'TOTP aktivieren';

  @override
  String get settingsTotpPassword => 'Passwort';

  @override
  String get settingsTotpNext => 'Nächste';

  @override
  String get settingsTotpScanSecret => 'Scannen oder Schlüssel eingeben';

  @override
  String get settingsTotpDone => 'Fertig';

  @override
  String get settingsTotpUnavailable => 'TOTP nicht verfügbar';

  @override
  String get draftsTitle => 'Entwürfe';

  @override
  String get draftsEmpty => 'Keine Entwürfe';

  @override
  String get draftsNew => 'Neuer Entwurf';

  @override
  String get draftsBlocked => 'Gesperrt';

  @override
  String draftsMetaCreated(Object date) {
    return 'Erstellt am $date';
  }

  @override
  String draftsMetaViews(Object count) {
    return '$count Aufrufe';
  }

  @override
  String draftsMetaReplies(Object count) {
    return '$count Antworten';
  }

  @override
  String get messagesNew => 'Neue Nachricht';

  @override
  String get messagesSearchUsers => 'Benutzer suchen';

  @override
  String get messagesNoContactableUsers => 'Keine erreichbaren Nutzer';

  @override
  String get settingsLogout => 'Abmelden';

  @override
  String get settingsLogoutConfirm => 'Von YourTJ abmelden?';

  @override
  String get commonParseFailed =>
      'Seitendaten konnten nicht verarbeitet werden';

  @override
  String get commonLoadFailed => 'Laden fehlgeschlagen';

  @override
  String get topicEmpty => 'Noch keine Themen';

  @override
  String homePinnedTopics(int count) {
    return 'Angeheftete Themen ($count)';
  }

  @override
  String get topicPinned => 'Angeheftet';

  @override
  String settingsAvatarUploaded(String url) {
    return 'Profilbild hochgeladen: $url';
  }

  @override
  String get settingsImageDecodeFailed => 'Bild konnte nicht gelesen werden';

  @override
  String get dateToday => 'Heute';

  @override
  String get dateYesterday => 'Gestern';

  @override
  String dateMonthDay(int month, int day) {
    return '$day.$month.';
  }

  @override
  String dateYearMonthDay(int year, int month, int day) {
    return '$day.$month.$year';
  }

  @override
  String dateMonthDayTime(int month, int day, String time) {
    return '$day.$month $time';
  }

  @override
  String dateYearMonthDayTime(int year, int month, int day, String time) {
    return '$day.$month.$year $time';
  }

  @override
  String get topicJumpToFloor => 'Zum Beitrag springen';

  @override
  String topicFloorSelected(Object floor) {
    return 'Zu Beitrag $floor gesprungen';
  }

  @override
  String get rewardsTitle => 'Level und Punkte';

  @override
  String get rewardsLevel => 'Level';

  @override
  String get rewardsTea0 => 'Teesetzling';

  @override
  String get rewardsTea1 => 'Grüntee';

  @override
  String get rewardsTea2 => 'Weißer Tee';

  @override
  String get rewardsTea3 => 'Gelber Tee';

  @override
  String get rewardsTea4 => 'Oolong';

  @override
  String get rewardsTea5 => 'Schwarztee';

  @override
  String get rewardsTea6 => 'Fermentierter Tee';

  @override
  String rewardsToday(Object n) {
    return 'Heute +$n XP';
  }

  @override
  String rewardsNext(Object n) {
    return 'Noch $n XP bis zum nächsten Level';
  }

  @override
  String get rewardsMax => 'Höchstes Level erreicht';

  @override
  String rewardsLimits(Object plans, Object stickers) {
    return '$plans Stundenpläne speichern und $stickers Sticker hochladen';
  }

  @override
  String get rewardsWallet => 'Verfügbare Punkte';

  @override
  String rewardsAmount(Object n) {
    return '$n Punkte';
  }

  @override
  String get rewardsRecent => 'Letzte Buchungen';

  @override
  String get rewardsEmpty => 'Noch keine Buchungen';

  @override
  String get rewardsFrames => 'Dauerhafte Profilrahmen';

  @override
  String get rewardsBasic => 'Klarer Bach';

  @override
  String get rewardsAdvanced => 'Milchstraße';

  @override
  String get rewardsSupporter => 'Community-Unterstützung';

  @override
  String get rewardsGrantOnly => 'Nach Prüfung durch das Team verliehen';

  @override
  String get rewardsOwned => 'Im Besitz';

  @override
  String get rewardsPending => 'In Bearbeitung';

  @override
  String get rewardsUnavailable => 'Nicht verfügbar';

  @override
  String get rewardsInactive => 'Dieses Konto kann derzeit nicht teilnehmen.';

  @override
  String get rewardsPaused =>
      'Die Abrechnung pausiert. Bitte später erneut versuchen.';

  @override
  String get rewardsBuy => 'Einlösen';

  @override
  String rewardsPurchaseQuestion(Object n, Object name) {
    return '„$name“ für $n Punkte einlösen?';
  }

  @override
  String get rewardsDelivered => 'Rahmen erhalten. Unten anlegen.';

  @override
  String get rewardsDeclined => 'Zu wenige Punkte. Nichts abgebucht.';

  @override
  String get rewardsRefunded => 'Vorgang abgebrochen. Punkte erstattet.';

  @override
  String get rewardsPromoted => 'Mit Punkten beworben';

  @override
  String get rewardsHeat => 'Thema bewerben';

  @override
  String get rewardsHeatInfo =>
      '24 Stunden nach Punkten sortiert. 10 % gehen an den Autor. Likes bleiben unverändert.';

  @override
  String rewardsHeatQuestion(Object n) {
    return 'Dieses Thema für $n Punkte bewerben?';
  }

  @override
  String get rewardsBooked => 'Thema beworben';

  @override
  String get rewardsConfirm => 'Ausgabe bestätigen';

  @override
  String get rewardsCancel => 'Abbrechen';

  @override
  String get rewardsRetry => 'Erneut versuchen';

  @override
  String get rewardsRefresh => 'Aktualisieren';

  @override
  String get rewardsLoadFailed =>
      'Punkte derzeit nicht abrufbar. Bitte später erneut versuchen.';

  @override
  String get rewardsUncertain =>
      'Noch kein Ergebnis. Erneut versuchen prüft denselben Vorgang.';

  @override
  String get rewardsRegistration => 'Registrierung';

  @override
  String get rewardsCheckIn => 'Tägliche Anmeldung';

  @override
  String get rewardsTopic => 'Thema veröffentlicht';

  @override
  String get rewardsReply => 'Antwort veröffentlicht';

  @override
  String get rewardsCourse => 'Kursbewertung';

  @override
  String get rewardsWiki => 'Wiki-Beitrag';

  @override
  String get rewardsReport => 'Bestätigte Meldung';

  @override
  String get rewardsOpening => 'Anfangssaldo';

  @override
  String get rewardsCompensation => 'Migrationsausgleich';

  @override
  String get rewardsAdjustment => 'Korrektur';

  @override
  String get rewardsHeatShare => 'Werbeanteil';

  @override
  String get rewardsPurchase => 'Rahmeneinlösung';

  @override
  String get rewardsRefund => 'Erstattung';

  @override
  String get rewardsWithdraw => 'Prämie storniert';

  @override
  String get sortLatest => 'Neueste';

  @override
  String get sortHot => 'Trending';

  @override
  String get sortPopular => 'Beliebt';

  @override
  String get commentSortAsc => 'Älteste zuerst';

  @override
  String get commentSortDesc => 'Neueste zuerst';

  @override
  String get commentSortOnlyOp => 'Nur Autor';

  @override
  String get topicOpRepliesPending =>
      'Im geladenen Bereich gibt es keine Antworten des Autors. Lade weitere Beiträge.';

  @override
  String get topicOpRepliesEmpty => 'Noch keine Antworten des Autors';

  @override
  String get topicLaterReplies => 'Neuere Antworten laden';

  @override
  String get topicNewTopic => 'Neues Thema';

  @override
  String get scheduleTitle => 'Kursplaner';

  @override
  String get scheduleFilters => 'Filter';

  @override
  String get scheduleCandidates => 'Kurse';

  @override
  String get scheduleTabTimetable => 'Planvorschau';

  @override
  String get scheduleTabPick => 'Kurse auswählen';

  @override
  String get scheduleTerm => 'Semester';

  @override
  String get scheduleGrade => 'Jahr';

  @override
  String get scheduleMajor => 'Studiengang';

  @override
  String get scheduleSyncLatest => 'Synchronisieren';

  @override
  String get scheduleDataOutdated =>
      'Kursdaten wurden aktualisiert. Zum Synchronisieren tippen.';

  @override
  String scheduleSyncedTo(String date) {
    return 'Stand: $date';
  }

  @override
  String get scheduleSyncConflictTitle =>
      'Konflikt bei der Plan-Synchronisierung';

  @override
  String get scheduleSyncConflictBody =>
      'Cloud- und lokale Pläne unterscheiden sich. Wähle, welche Version behalten wird.';

  @override
  String get scheduleSyncUseCloud => 'Cloud verwenden';

  @override
  String get scheduleSyncKeepLocal => 'Lokal behalten';

  @override
  String get scheduleWeekAll => 'Alle Wochen';

  @override
  String scheduleWeekN(int week) {
    return 'Woche $week';
  }

  @override
  String get scheduleCurrentWeek => 'Aktuelle Woche';

  @override
  String get schedulePlanNew => 'Neuer Plan';

  @override
  String get schedulePlanRename => 'Plan umbenennen';

  @override
  String get schedulePlanDelete => 'Plan löschen';

  @override
  String get schedulePlanClear => 'Kurse entfernen';

  @override
  String schedulePlanN(int n) {
    return 'Plan $n';
  }

  @override
  String scheduleStatsCourses(int count) {
    return '$count Kurse';
  }

  @override
  String get scheduleStatsCredits => 'Credits';

  @override
  String get scheduleStatsHours => 'Stunden';

  @override
  String get scheduleStatsConflicts => 'Konflikte';

  @override
  String get scheduleConflictBadge => 'Konflikt';

  @override
  String scheduleConflictWith(String course) {
    return 'Zeitkonflikt mit \"$course\"';
  }

  @override
  String scheduleConflictsWith(String course, int count) {
    return 'Zeitkonflikt mit \"$course\" und $count weiteren Kursen';
  }

  @override
  String get scheduleConflictCanAdd => 'Kann trotzdem hinzugefügt werden';

  @override
  String get scheduleAddCustomEvent => 'Platzhalter hinzufügen';

  @override
  String get scheduleCustomEventLabel => 'Beschäftigt';

  @override
  String get scheduleExportPng => 'Bild exportieren';

  @override
  String get scheduleExportCsv => 'CSV exportieren';

  @override
  String get scheduleDegraded =>
      'Eingeschränkte Suche. Ergebnisse sind möglicherweise unvollständig.';

  @override
  String get scheduleNoReviewData => 'Noch keine Bewertungen';

  @override
  String get schedulePickClass => 'Wähle eine Klasse';

  @override
  String get scheduleCompulsory => 'Pflichtkurs';

  @override
  String get scheduleOptional => 'Wahlkurs';

  @override
  String get scheduleSearchHint => 'Kursnamen suchen';

  @override
  String get scheduleStaged => 'Ausstehend';

  @override
  String get scheduleSelected => 'Ausgewählt';

  @override
  String get scheduleRemoveCourse => 'Entfernen';

  @override
  String get scheduleParityOdd => 'Ungerade Wochen';

  @override
  String get scheduleParityEven => 'Gerade Wochen';

  @override
  String scheduleWeeksN(String range) {
    return 'Wochen $range';
  }

  @override
  String get scheduleDayMon => 'Mo';

  @override
  String get scheduleDayTue => 'Di';

  @override
  String get scheduleDayWed => 'Mi';

  @override
  String get scheduleDayThu => 'Do';

  @override
  String get scheduleDayFri => 'Fr';

  @override
  String get scheduleDaySat => 'Sa';

  @override
  String get scheduleDaySun => 'So';

  @override
  String get scheduleMorning => 'Vormittag';

  @override
  String get scheduleAfternoon => 'Nachmittag';

  @override
  String get scheduleEvening => 'Abend';

  @override
  String get coursesTitle => 'Kurskatalog';

  @override
  String get coursesSearchHint => 'Kurse suchen';

  @override
  String get coursesFilterDepartment => 'Fachbereich';

  @override
  String get coursesFilterTerm => 'Semester';

  @override
  String get coursesFilterCampus => 'Campus';

  @override
  String get coursesFilterInstructor => 'Dozent';

  @override
  String get coursesOnlyWithReviews => 'Nur mit Bewertungen';

  @override
  String coursesRatingCount(int count) {
    return '$count Bewertungen';
  }

  @override
  String get coursesNoRating => 'Keine Bewertung';

  @override
  String get courseDetailReviews => 'Bewertungen';

  @override
  String get courseShareThisReview => 'Diese Bewertung';

  @override
  String get courseDetailInfo => 'Kursinfo';

  @override
  String get courseDetailOfferings => 'Lehrveranstaltungen';

  @override
  String get courseDetailLineage => 'Verlauf';

  @override
  String get courseDetailRelated => 'Verwandte Kurse';

  @override
  String get courseDetailAiSummary => 'KI-Zusammenfassung';

  @override
  String get courseDetailAiSummaryEmpty => 'Keine KI-Zusammenfassung';

  @override
  String get courseBookmark => 'Speichern';

  @override
  String get courseBookmarked => 'Gespeichert';

  @override
  String get courseWriteReview => 'Bewertung schreiben';

  @override
  String get reviewAnonymous => 'Anonym';

  @override
  String get reviewSubmit => 'Senden';

  @override
  String get reviewHelpful => 'Hilfreich';

  @override
  String get reviewsEmpty => 'Noch keine Bewertungen';

  @override
  String get wikiTitle => 'Wiki';

  @override
  String get wikiLinkOpenFailed =>
      'Der Link konnte nicht geöffnet werden. Bitte versuche es erneut.';

  @override
  String get wikiRecent => 'Zuletzt aktualisiert';

  @override
  String get wikiEditOnGithub => 'Auf GitHub bearbeiten';

  @override
  String get wikiToc => 'Inhaltsverzeichnis';

  @override
  String get wikiNamespaces => 'Sammlungen';

  @override
  String wikiViewCount(int count) {
    return '$count Aufrufe';
  }

  @override
  String get settingsPush => 'Push-Benachrichtigungen';

  @override
  String get settingsPushDenied =>
      'Benachrichtigungen nicht erlaubt. Tippen, um die Einstellungen zu öffnen.';

  @override
  String get settingsFollowSiteTheme => 'Website-Design übernehmen';

  @override
  String get settingsFollowSiteThemeDesc => 'Farben der Website verwenden';

  @override
  String get settingsNavigationStyle => 'Navigation';

  @override
  String get settingsNavigationDock => 'Schwebendes Dock';

  @override
  String get settingsNavigationBar => 'Klassische Leiste';

  @override
  String get settingsNavigationStyleDesc =>
      'Breite Fenster behalten die Seitenleiste.';

  @override
  String get richContentCopyCode => 'Code kopieren';

  @override
  String get richContentCodeCopied => 'Code kopiert';

  @override
  String get textSizeTitle => 'Textgröße';

  @override
  String get textSizeReset => 'Zurücksetzen';

  @override
  String get textSizeDefault => 'Standard';

  @override
  String textSizePercent(int percent) {
    return '$percent %';
  }

  @override
  String textSizeSummary(String appSize, String readingSize) {
    return 'App $appSize · Lesen $readingSize';
  }

  @override
  String get textSizeGlobal => 'App-Text';

  @override
  String get textSizeGlobalDesc =>
      'Alle Texte der App, einschließlich Fließtext';

  @override
  String get textSizeReading => 'Lesetext';

  @override
  String get textSizeReadingDesc =>
      'Passt darauf aufbauend nur den Fließtext in Beiträgen, Wiki-Seiten und Kursbewertungen an';

  @override
  String get textSizePreview => 'Vorschau';

  @override
  String get textSizePreviewTime => 'vor 10 Min.';

  @override
  String get textSizePreviewTitle =>
      'Bewege einen Regler unten, um die Änderung hier zu sehen';

  @override
  String get textSizePreviewExcerpt =>
      'App-Text ändert alle Texte der App. Lesetext passt darauf aufbauend nur den Fließtext an.';

  @override
  String get textSizePreviewCategory => 'Anleitung';

  @override
  String get textSizePreviewBody =>
      '### Vorschau des Fließtexts\nLesetext ändert nur diesen Beitragstext. Alles andere folgt dem **App-Text**.\n\n- Die Standardgröße ist an die Textgröße deines Systems und deinen Bildschirm angepasst';

  @override
  String get entryCourses => 'Kurse';

  @override
  String get entrySchedule => 'Stundenplan';

  @override
  String get entryWiki => 'Wiki';

  @override
  String get navCampus => 'Campus';

  @override
  String get navShortcutsHint => 'Gedrückt halten für Schnellzugriffe';

  @override
  String get campusTitle => 'Mein Campus';

  @override
  String get campusSubtitle =>
      'Finde Kurse, plane deine Woche und teile Campuswissen.';

  @override
  String get campusCoursesHint =>
      'Kurse und studentische Bewertungen entdecken';

  @override
  String get campusScheduleHint =>
      'Woche planen, Überschneidungen prüfen und exportieren';

  @override
  String get campusWikiHint => 'Ein Campusführer von der Community';

  @override
  String get publishMoment => 'Moment';

  @override
  String get publishQuestion => 'Frage';

  @override
  String get publishArticle => 'Artikel';

  @override
  String get publishNext => 'Nächste';

  @override
  String get publishGallery => 'Wähle Fotos und erzähle deine Geschichte';

  @override
  String get publishGalleryHint =>
      'Bis zu 9 Fotos. Zum Sortieren gedrückt halten und ziehen.';

  @override
  String get publishBodyDragHint =>
      'Bild im Text gedrückt halten und in einen beliebigen Absatz ziehen.';

  @override
  String get publishMomentTitleHint => 'Titel (optional)';

  @override
  String get publishCategoryLabel => 'Kategorie';

  @override
  String publishCategoryLimit(int count) {
    return 'Bis zu $count';
  }

  @override
  String get publishCategoryPickOne => 'Eine Kategorie auswählen';

  @override
  String get publishImageOrderTitle => 'Bildreihenfolge';

  @override
  String get publishImageOrderHint =>
      'Lange drücken und ziehen, um die Reihenfolge der Bilder im Text zu ändern';

  @override
  String publishImageOrderPosition(int index) {
    return 'Bild $index';
  }

  @override
  String publishStepOf(int current, int total) {
    return 'Schritt $current von $total';
  }

  @override
  String get publishFormatting => 'Formatierung';

  @override
  String get publishClassification => 'Kategorien auswählen';

  @override
  String get publishLeaveTitle => 'Änderungen behalten?';

  @override
  String get publishLeaveBody =>
      'Speichere den Entwurf auf diesem Gerät, bevor du gehst, oder verwirf die Änderungen.';

  @override
  String get publishDiscard => 'Änderungen verwerfen';

  @override
  String get publishContinue => 'Weiter bearbeiten';

  @override
  String get publishImageOnlyTitle => 'Ein Moment zum Teilen';

  @override
  String get publishTypeLocked =>
      'Beim Bearbeiten bleibt der ursprüngliche Typ erhalten';

  @override
  String get profileMore => 'Weitere Optionen';

  @override
  String get profileContent => 'Meine Inhalte';

  @override
  String get profileTrash => 'Papierkorb';

  @override
  String get profileAdmin => 'Administration';

  @override
  String get fabDiscussion => 'Zur Diskussion';

  @override
  String get fabRefresh => 'Aktualisieren und nach oben';

  @override
  String get contentRestore => 'Wiederherstellen';

  @override
  String get contentDelete => 'Löschen';

  @override
  String get contentPurge => 'Endgültig löschen';

  @override
  String get contentDeleteConfirm =>
      'Der Inhalt wird in den Papierkorb verschoben und kann, sofern zulässig, innerhalb von 30 Tagen wiederhergestellt werden.';

  @override
  String get contentPurgeConfirm =>
      'Dies kann nicht rückgängig gemacht werden. Text und Bilder werden endgültig gelöscht.';

  @override
  String get contentPassword => 'Zur Bestätigung aktuelles Passwort eingeben';

  @override
  String get contentSelected => 'Ausgewählt';

  @override
  String get contentSelectAll => 'Geladene Einträge auswählen';

  @override
  String get contentEmpty => 'Noch keine Inhalte';

  @override
  String get contentTrashHint =>
      'Zulässige Inhalte können 30 Tage lang wiederhergestellt werden. Von der Moderation entfernte Inhalte lassen sich hier nicht wiederherstellen.';

  @override
  String get commonConfirm => 'Bestätigen';

  @override
  String get adminUnavailable =>
      'Die Verwaltung ist nicht verfügbar. Bitte Berechtigungen, Sitzung und Verbindung prüfen und erneut versuchen.';

  @override
  String get adminDownloadFailed =>
      'Export konnte nicht heruntergeladen werden. Bitte erneut versuchen.';

  @override
  String get publishGalleryTooMany =>
      'Bis zu 9 Bilder sind möglich. Verwende weniger Bilder und versuche es erneut.';

  @override
  String get profileActivity => 'Aktivität';

  @override
  String get profileBookmarks => 'Favoriten';

  @override
  String get profileModeration => 'Moderation';

  @override
  String get settingsCloseAccount => 'Konto schließen';

  @override
  String get settingsCloseAccountWarning =>
      'Die Kontoschließung ist endgültig und meldet alle Geräte ab. Du kannst bisherige Inhalte anonymisiert behalten oder ihre Löschung beantragen. Aufbewahrungsregeln können bestimmte Inhalte erhalten. Gib zur Bestätigung dein aktuelles Passwort ein.';

  @override
  String get settingsCloseKeepContent => 'Anonymisierte Inhalte behalten';

  @override
  String get settingsCloseDeleteContent => 'Löschung der Inhalte beantragen';

  @override
  String get publishUndo => 'Rückgängig';

  @override
  String get publishRedo => 'Wiederholen';

  @override
  String get publishHeading => 'Überschrift · Ebene durch Halten wählen';

  @override
  String get publishHeadingLevel1 => 'Überschrift 1';

  @override
  String get publishHeadingLevel2 => 'Überschrift 2';

  @override
  String get publishHeadingLevel3 => 'Überschrift 3';

  @override
  String get publishToolLink => 'Link einfügen';

  @override
  String get publishLinkInvalid =>
      'Gültigen HTTP-, HTTPS- oder E-Mail-Link eingeben.';

  @override
  String get publishPhotoLibrary => 'Aus Mediathek wählen';

  @override
  String get publishCamera => 'Foto aufnehmen';

  @override
  String get settingsWebsiteName => 'Name der Website';

  @override
  String get settingsWebsite => 'Persönliche Website';

  @override
  String get settingsSocialLinks => 'Social-Media-Links';

  @override
  String get settingsProfileLanguage => 'Profilsprache';

  @override
  String get settingsInvalidLink => 'Gültigen HTTP- oder HTTPS-Link eingeben';

  @override
  String get siteInfoTitle => 'Über die Community';

  @override
  String get siteInfoAnalytics => 'App-Besuchsstatistik';

  @override
  String get siteInfoAnalyticsDescription =>
      'Offizielle Android-, iOS- und HarmonyOS-Versionen mit Verbindung zu https://f.yourtj.de erfassen Besuche öffentlicher Seiten automatisch, auch für Gäste. Es gibt keinen Statistikschalter. Das gilt für neue Installationen und nach Updates, auch wenn die Statistik in einer älteren Version deaktiviert wurde. Debug-, Web- und Desktop-Versionen sowie andere Server nutzen diesen nativen Statistikkanal nicht.\n\nIm Vordergrund sendet die App feste Kategorien öffentlicher Seiten, die YourTJ-App-Kennung, die Betriebssystemfamilie und den Gerätetyp (Telefon/Tablet) an YourTJs eigenen Umami-Dienst unter umi.yourtj.de für Besuchsstatistiken und die Statusseite. Konten, Zugangsdaten, Geräte- oder Werbekennungen, Beitrags-/Kurs-IDs, Suchbegriffe und Inhalte werden nicht gesendet. Campus, Stundenpläne, Nachrichten, Benachrichtigungen, Profile, Anmeldung, Einstellungen, Beitragserstellung und Verwaltung sind ausgeschlossen.\n\nDer Dienst empfängt die Netzwerk-IP und allgemeine Client-Header und kann daraus ein ungefähres Land, eine Region oder Stadt ableiten. GPS-Daten werden nicht erfasst. Geschätzte Besucherzahlen werden nicht mit Konten verknüpft.\n\nIm Hintergrund endet die Übertragung; ausstehende Einträge werden verworfen. Fehlgeschlagene Anfragen werden nicht wiederholt. Warteschlangen und Besucherkennungen werden nicht auf dem Gerät gespeichert; das Statistik-Cache-Token bleibt nur im Arbeitsspeicher. Bereits übermittelte Daten unterliegen den Aufbewahrungseinstellungen des Dienstes und werden beim Verlassen der App nicht zurückgezogen. Die Statusseite zeigt nur grobe Geräte-, Betriebssystem- und Client-Kategorien sowie Gesamtzahlen.';

  @override
  String get siteInfoLinks => 'Community-Links';

  @override
  String get siteInfoSponsors => 'Unterstützer';

  @override
  String get siteInfoTerms => 'Nutzungsbedingungen';

  @override
  String get siteInfoPrivacy => 'Datenschutzerklärung';

  @override
  String get siteInfoEmpty => 'Keine öffentlichen Inhalte';

  @override
  String get settingsUsernameHint =>
      'Dies ist dein Anmeldename. Es gelten die Namensregeln der Website.';

  @override
  String get settingsUsernameUpdated => 'Benutzername aktualisiert';

  @override
  String get settingsPresetAvatar => 'Standard-Avatar auswählen';

  @override
  String get coursesManagement => 'Kurse verwalten';

  @override
  String get coursesReviewModeration => 'Bewertungen moderieren';

  @override
  String get settingsCover => 'Profil-Titelbild';

  @override
  String get settingsCoverDescription => 'Bild wählen und Ausschnitt anpassen';

  @override
  String get settingsCoverRemove => 'Titelbild entfernen';

  @override
  String get settingsCoverRemoveConfirm =>
      'Dein Profil verwendet dann den Standardhintergrund.';

  @override
  String get settingsCoverMinSize =>
      'Bitte ein Bild mit mindestens 1200 × 240 Pixeln wählen';

  @override
  String get settingsCoverSafeArea =>
      'Die helle Mitte ist der mobile Bildausschnitt. Für breitere Bildschirme bleibt die volle Breite erhalten.';

  @override
  String get settingsCropHint =>
      'Zum Verschieben ziehen, zum Zoomen zwei Finger verwenden.';

  @override
  String get settingsCropPreview => 'Zuschnitt-Vorschau';

  @override
  String get settingsCropZoom => 'Zoom';

  @override
  String get settingsCropReset => 'Position zurücksetzen';

  @override
  String get settingsImageSaved => 'Bild aktualisiert';

  @override
  String settingsImageTooLarge(int maxMb) {
    return 'Das Bild darf höchstens $maxMb MB groß sein';
  }

  @override
  String get settingsOAuthUnavailable => 'Auf dieser Website nicht aktiviert';

  @override
  String get settingsOAuthOpenBrowser => 'Verknüpfungen im Browser verwalten';

  @override
  String settingsOAuthBrowserHint(String username) {
    return 'Melde dich im Browser als @$username an, um ein Konto zu verknüpfen. Bei der Rückkehr zur App werden die Verknüpfungen aktualisiert.';
  }

  @override
  String get commonRefresh => 'Aktualisieren';

  @override
  String get topicEarliest => 'Erster Beitrag';

  @override
  String get topicLatest => 'Neueste';

  @override
  String get topicEarlierReplies => 'Frühere Antworten laden';

  @override
  String get topicHistory => 'Versionsverlauf';

  @override
  String get topicHistoryUnavailable => 'Diese Version ist nicht verfügbar';

  @override
  String get topicHistoryEmpty => 'Noch keine Versionen';

  @override
  String get topicDeleteConfirm =>
      'Diesen Inhalt löschen? Wiederherstellbare Einträge findest du im Papierkorb.';

  @override
  String get topicModerateBan => 'Inhalt ausblenden';

  @override
  String get topicModerateUnban => 'Anzeigen';

  @override
  String get topicModerateConfirm => 'Sichtbarkeit dieses Inhalts ändern?';

  @override
  String get topicShare => 'Teilen';

  @override
  String get topicEditReply => 'Antwort bearbeiten';

  @override
  String get topicOriginalReply => 'Ursprüngliche Antwort';

  @override
  String get topicRemoved => 'Dieser Inhalt wurde gelöscht oder entfernt';

  @override
  String get topicBookmark => 'Speichern';

  @override
  String get topicBookmarked => 'Lesezeichen entfernen';

  @override
  String get topicLike => 'Gefällt mir';

  @override
  String get authEmailPrefix => 'E-Mail-Präfix';

  @override
  String get authEmailDomain => 'E-Mail-Domain';

  @override
  String get authAgreePolicies =>
      'Ich habe die veröffentlichten Richtlinien gelesen und stimme ihnen zu';

  @override
  String get authPasswordMismatch =>
      'Die beiden Passwörter stimmen nicht überein';

  @override
  String get schedulerWebTitle => 'Vollständigen Kursplaner im Web nutzen';

  @override
  String get schedulerWebAction => 'f.yourtj.de öffnen';

  @override
  String get schedulerPlanDisclaimer =>
      'Dies ist ein Kursplan. Die endgültige Einschreibung erfolgt über die Universität.';

  @override
  String get campusExploreCourses =>
      'Finde deinen nächsten Kurs anhand studentischer Bewertungen';

  @override
  String get campusPlanTitle => 'Aus deiner Kursauswahl wird ein Plan';

  @override
  String get campusPlanDescription =>
      'Vergleiche Lehrveranstaltungen und prüfe Überschneidungen vor der Auswahl.';

  @override
  String get loginGoogle => 'Mit Google fortfahren';

  @override
  String get loginGithub => 'Mit GitHub fortfahren';

  @override
  String get wikiSearchUnavailable =>
      'Die Suche ist nicht verfügbar. Du kannst weiterhin das Verzeichnis durchsuchen.';

  @override
  String get wikiSearchHint => 'Campuswissen suchen';

  @override
  String get wikiExploreTitle => 'Dein Campusbegleiter';

  @override
  String notificationComment(String actor) {
    return '$actor hat dein Thema kommentiert';
  }

  @override
  String notificationMention(String actor) {
    return '$actor hat dich erwähnt';
  }

  @override
  String get mentionListboxLabel => 'Benutzer erwähnen';

  @override
  String get mentionLoading => 'Benutzer werden gesucht…';

  @override
  String get mentionNoResults => 'Keine passenden Benutzer';

  @override
  String get mentionSearchFailed =>
      'Benutzersuche fehlgeschlagen, weiter tippen';

  @override
  String get mentionKeepTyping => 'Weiter tippen, um Benutzer zu suchen';

  @override
  String get mentionTagReplyTarget => 'Antworte auf';

  @override
  String get mentionTagTopicAuthor => 'Themenersteller';

  @override
  String get mentionTagParticipant => 'Teilnehmer';

  @override
  String get mentionAgentLabel => 'Bot';

  @override
  String notificationPostReply(String actor) {
    return '$actor hat dir geantwortet';
  }

  @override
  String notificationTopicPost(String actor) {
    return '$actor hat in einem abonnierten Thema geantwortet';
  }

  @override
  String notificationFollow(String actor) {
    return '$actor folgt dir';
  }

  @override
  String notificationLike(String actor) {
    return '$actor gefällt deine Antwort';
  }

  @override
  String get notificationWikiUpdated =>
      'Eine abonnierte Wiki-Seite wurde aktualisiert';

  @override
  String notificationBadge(String badge) {
    return 'Du hast das Abzeichen „$badge“ erhalten';
  }

  @override
  String get notificationNew => 'Du hast eine neue Systembenachrichtigung';

  @override
  String get notificationSomeone => 'Jemand';

  @override
  String get profileRoleAdmin => 'Administrator';

  @override
  String get profileOnline => 'Online';

  @override
  String get profileAccountClosedBadge => 'Deaktiviert';

  @override
  String get profileAccountClosedTitle => 'Konto deaktiviert';

  @override
  String get profileAccountClosedDescription =>
      'Dieses Konto wurde deaktiviert. Historische Inhalte bleiben sichtbar, aber das Profil ist nicht mehr zugänglich.';

  @override
  String profileJoinedAt(String date) {
    return 'Beigetreten $date';
  }

  @override
  String profileLastActive(String time) {
    return 'Zuletzt aktiv $time';
  }

  @override
  String get profileActionSignup => 'Der Community beigetreten';

  @override
  String get profileActionPost => 'Hat ein Thema veröffentlicht';

  @override
  String get profileActionLike => 'Vergebene \"Gefällt mir\"';

  @override
  String get profileActionFollow => 'Folgt einem Benutzer';

  @override
  String get profileActionComment => 'Geantwortet';

  @override
  String get replyQuoteExpand => 'Zitat vollständig anzeigen';

  @override
  String get replyQuoteCollapse => 'Zitat einklappen';

  @override
  String get notificationBadgeUnnamed => 'Du hast ein neues Abzeichen erhalten';

  @override
  String get settingsAppLanguage => 'App-Sprache';

  @override
  String get settingsLanguageSystem => 'Systemsprache verwenden';

  @override
  String scheduleGradeYear(String year) {
    return 'Jahrgang $year';
  }

  @override
  String get schedulePeriods => 'Unterrichtsstunden';

  @override
  String get scheduleWeeksLabel => 'Wochen';

  @override
  String schedulePeriodRange(String range) {
    return 'Stunden $range';
  }

  @override
  String get courseCopyCreditUnit => 'Credits';

  @override
  String get courseCopyNoTeacher => 'Kein Dozent';

  @override
  String get courseCopyCatalogEmptyTitle => 'Noch keine Kurse';

  @override
  String get courseCopyCatalogEmptyDescription =>
      'Der Kurskatalog wurde noch nicht importiert.';

  @override
  String get courseCopyNoFilterResults => 'Kein Kurs entspricht den Filtern.';

  @override
  String get courseCopyNoFilterResultsDescription =>
      'Ändere oder entferne die Filter, um mehr Kurse zu sehen.';

  @override
  String get courseCopyClearSearch => 'Suche löschen';

  @override
  String get courseCopyDone => 'Fertig';

  @override
  String get courseCopyNoOptions => 'Keine Optionen verfügbar';

  @override
  String courseCopySelectedCount(int count) {
    return '$count ausgewählt';
  }

  @override
  String get courseCopyInstructorInputHint =>
      'Lehrperson eingeben und mit Enter hinzufügen';

  @override
  String get courseCopyInstructorAdd => 'Hinzufügen';

  @override
  String get courseCopyInstructorEmptyHint =>
      'Lehrpersonen über das Feld oben hinzufügen';

  @override
  String get courseCopyAliasesLabel => 'Alternative Namen: ';

  @override
  String get courseCopyLegacyNamesLabel => 'Früherer Name: ';

  @override
  String get courseCopyReviewScopeTeam => 'Lehrteam';

  @override
  String get courseCopyReviewScopeCourse => 'Bewertung auf Kursebene';

  @override
  String get courseCopyTeamInstructorsPrefix => 'Lehrteam · ';

  @override
  String courseCopyTeamInstructorsSuffix(int count) {
    return ' und $count weitere Dozenten';
  }

  @override
  String get courseCopyRatingTitle => 'Kursbewertung';

  @override
  String get courseCopyRatingOutOf => '/ 5.0';

  @override
  String get courseCopyNoRatingQuiet => 'Keine Bewertung';

  @override
  String get courseCopyOfferingsEmpty => 'Noch keine Angebote.';

  @override
  String get courseCopyOfferingFocusLabel =>
      'Nur Bewertungen dieser Klasse anzeigen';

  @override
  String get courseCopyOfferingFocusClear => 'Alle Bewertungen anzeigen';

  @override
  String get courseCopySummaryGenerated => 'Generiert';

  @override
  String get courseCopySummaryKeywords => 'Schlüsselwörter';

  @override
  String get courseCopySummaryPros => 'Stärken';

  @override
  String get courseCopySummaryCons => 'Schwächen';

  @override
  String get courseCopySummaryRepresentativeReviews =>
      'Repräsentative Bewertungen';

  @override
  String get courseCopySummarySentimentPositive => 'Positiv';

  @override
  String get courseCopySummarySentimentNeutral => 'Neutral';

  @override
  String get courseCopySummarySentimentNegative => 'Negativ';

  @override
  String get courseCopySummaryRefresh => 'Aktualisieren';

  @override
  String get courseCopySummaryExpand => 'Verwandte Kurse anzeigen';

  @override
  String get courseCopySummaryCollapse => 'Einklappen';

  @override
  String get courseCopySummaryDisclaimer =>
      'Automatisch generierter KI-Inhalt auf der Grundlage der Studierendenbewertungen. Nur zu Informationszwecken; keine Auswahlberatung.';

  @override
  String get courseCopySummaryInsufficient =>
      'Zu wenige Bewertungen, um eine KI-Zusammenfassung zu generieren.';

  @override
  String get courseCopySummaryLoadFailed =>
      'KI-Zusammenfassung konnte nicht generiert werden. Versuche es später erneut.';

  @override
  String get courseCopyWriteReviewTitle => 'Eine Bewertung schreiben';

  @override
  String get courseCopyEditReviewTitle => 'Bewertung bearbeiten';

  @override
  String get courseCopySelectOffering => 'Angebot auswählen';

  @override
  String get courseCopyRatingLabel => 'Bewertung';

  @override
  String get courseCopyContentLabel => 'Bewertung';

  @override
  String get courseCopyContentPlaceholder =>
      'Teile deine Erfahrungen mit dem Kurs, der Lehrqualität oder den Noten…';

  @override
  String get courseCopyRatingRequired =>
      'Wähle eine Bewertung von 1 bis 5 Sternen.';

  @override
  String get courseCopyContentRequired =>
      'Der Inhalt der Bewertung darf nicht leer sein.';

  @override
  String get courseCopyAnonymousLabel =>
      'Anonym veröffentlichen (Identität der Öffentlichkeit verborgen)';

  @override
  String get courseCopyAnonymousTitle => 'Anonym posten';

  @override
  String get courseCopyAnonymousHint => 'Deine Identität bleibt verborgen';

  @override
  String courseCopyPublishAs(String name) {
    return 'Posten als $name';
  }

  @override
  String get courseCopyPublishPublic => 'Öffentliche Identität';

  @override
  String get courseCopySubmitSuccess => 'Gesendet';

  @override
  String get courseCopyUpdateSuccess => 'Aktualisiert';

  @override
  String get courseCopyDelete => 'Löschen';

  @override
  String get courseCopyDeleteReviewTitle => 'Bewertung löschen';

  @override
  String get courseCopyConfirmDeleteReview =>
      'Diese Bewertung löschen? Dieser Vorgang kann nicht rückgängig gemacht werden.';

  @override
  String get courseCopyReviewDeleted => 'Bewertung gelöscht';

  @override
  String get courseCopyOperationFailed =>
      'Vorgang fehlgeschlagen. Versuche es später erneut.';

  @override
  String get courseCopyReviewsLoadFailed =>
      'Bewertungen konnten nicht geladen werden. Versuche es später erneut.';

  @override
  String get courseCopyAuthorAnonymousLabel => 'Anonym';

  @override
  String get courseCopyAuthorLegacyLabel => 'Historische anonyme Bewertung';

  @override
  String get courseCopyRelatedTeacherCoursesTitle =>
      'Weitere Kurse derselben Dozenten';

  @override
  String get courseCopyRelatedOtherTeachersTitle =>
      'Weitere Dozenten dieses Kurses';

  @override
  String get courseCopyRelatedEmpty => 'Keine verwandten Inhalte';

  @override
  String get courseCopyRelationEquivalent => 'Äquivalent';

  @override
  String get courseCopyRelationRenamed => 'Umbenannt';

  @override
  String get courseCopyRelationSplit => 'Aufgeteilt';

  @override
  String get courseCopyRelationMerged => 'Zusammengeführt';

  @override
  String get courseCopyRelationRelated => 'Verwandt';

  @override
  String get courseCopySummaryConsensusStrongRecommend => 'Stark empfohlen';

  @override
  String get courseCopySummaryConsensusRecommend => 'Empfohlen';

  @override
  String get courseCopySummaryConsensusNeutral => 'Gemischte Meinungen';

  @override
  String get courseCopySummaryConsensusCautious => 'Mit Vorsicht abwägen';

  @override
  String get courseCopySummaryConsensusNotRecommend => 'Nicht empfohlen';

  @override
  String get courseCopySummaryConsensusTextStrongRecommend =>
      'Die meisten Studierenden empfehlen diesen Kurs stark.';

  @override
  String get courseCopySummaryConsensusTextRecommend =>
      'Die meisten Studierenden empfehlen diesen Kurs.';

  @override
  String get courseCopySummaryConsensusTextNeutral =>
      'Die Meinungen der Studierenden zu diesem Kurs sind gemischt.';

  @override
  String get courseCopySummaryConsensusTextCautious =>
      'Die meisten Studierenden empfehlen, diesen Kurs vor der Wahl mit Vorsicht abzuwägen.';

  @override
  String get courseCopySummaryConsensusTextNotRecommend =>
      'Die meisten Studierenden empfehlen diesen Kurs nicht.';

  @override
  String get topicJoinDiscussion => 'An Diskussion teilnehmen';

  @override
  String get updateCheck => 'Nach Updates suchen';

  @override
  String get updateAvailable => 'Update verfügbar';

  @override
  String get updateLatest => 'Du bist auf dem neuesten Stand';

  @override
  String get updateFailed =>
      'Updates konnten nicht geprüft oder heruntergeladen werden. Bitte später erneut versuchen.';

  @override
  String get updateDownload => 'Update herunterladen';

  @override
  String get updateSkip => 'Diese Version überspringen';

  @override
  String get updateLater => 'Später';

  @override
  String get updatePreparing => 'Schnellste Downloadquelle wird ausgewählt…';

  @override
  String get updateDownloading => 'Wird heruntergeladen…';

  @override
  String get updateReady => 'Update geprüft und bereit zur Installation.';

  @override
  String get updateInstall => 'Update installieren';

  @override
  String get updatePermission =>
      'Erlaube YourTJ die Installation von Apps. Kehre dann zurück und tippe erneut auf Installieren.';

  @override
  String get updateRetry => 'Erneut versuchen';

  @override
  String get updateCancelDownload => 'Download abbrechen';

  @override
  String get updateIncomplete =>
      'Das Update wurde nicht abgeschlossen. Bitte Verbindung prüfen und erneut versuchen.';

  @override
  String get updateOpenAppStore => 'Im App Store ansehen';

  @override
  String get updateOpenTestFlight => 'TestFlight im App Store ansehen';

  @override
  String get updateTestFlightInstructions =>
      'Dieser Link öffnet die App-Store-Seite von TestFlight. Wenn TestFlight installiert ist, öffne die App und prüfe das YourTJ-Beta-Update.';

  @override
  String get updateOpenPermissionSettings =>
      'Einstellungen zur Installationsberechtigung öffnen';

  @override
  String get updateChannelUnknown =>
      'Der Update-Kanal konnte nicht bestätigt werden. Der Versionsverlauf ist weiterhin unter Info verfügbar.';

  @override
  String get releaseNotes => 'Neu in dieser Version';

  @override
  String get releaseNotesHistory => 'Versionsverlauf';

  @override
  String get releaseNotesEmpty =>
      'Derzeit sind keine Versionshinweise verfügbar.';

  @override
  String get releaseNotesEarlier =>
      'Enthält weitere Verbesserungen aus früheren Versionen.';

  @override
  String get releaseNotesIncomplete =>
      'Der frühere Versionsverlauf ist unvollständig. Dieser Hinweis zeigt nur Änderungen der Zielversion.';

  @override
  String get releaseHistoryIncomplete =>
      'Der verfügbare Verlauf dieses Release-Kanals ist unvollständig.';

  @override
  String get releaseNotesMore => 'Alle Änderungen anzeigen';

  @override
  String get releaseNotesFewer => 'Weniger anzeigen';

  @override
  String releaseNotesShowRemaining(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count weitere Updates anzeigen',
      one: '1 weiteres Update anzeigen',
    );
    return '$_temp0';
  }

  @override
  String get releaseNotesRequired => 'Wichtig';

  @override
  String get releaseNotesHistoryError =>
      'Der Versionsverlauf ist vorübergehend nicht verfügbar.';

  @override
  String get releaseNotesKindFeature => 'Neu';

  @override
  String get releaseNotesKindImprovement => 'Verbessert';

  @override
  String get releaseNotesKindFix => 'Behoben';

  @override
  String get releaseNotesKindSecurity => 'Sicherheit';

  @override
  String get settingsPushConsent =>
      'Systemmitteilungen über Apple (iOS) oder JPush und Gerätehersteller (Android) aktivieren. Diese Dienste verarbeiten Push-Kennungen und Mitteilungsinhalte.';

  @override
  String get settingsPushUnsupported =>
      'Push ist in diesem Build nicht konfiguriert';

  @override
  String get settingsPushServerDisabled =>
      'Der Server hat diesen Kanal nicht aktiviert. Zum Wiederholen tippen.';

  @override
  String get settingsPushFailed =>
      'Push-Registrierung fehlgeschlagen. Verbindung prüfen und erneut tippen.';

  @override
  String get settingsPushPrivacy => 'JPush-Datenschutz (Android)';

  @override
  String get accountFollowing => 'Folge ich';

  @override
  String get accountFollowers => 'Follower';

  @override
  String get publishMomentHint => 'Teile einen Moment vom Campus';

  @override
  String get publishArticleHint =>
      'Teile Erfahrungen, Geschichten und Gedanken';

  @override
  String get publishQuestionHint => 'Stelle deine Frage an die Community';

  @override
  String get accountContent => 'Meine Inhalte';

  @override
  String get commonEndOfList => 'Alles gelesen';

  @override
  String get campusTools => 'Campus-Werkzeuge';

  @override
  String get campusCoursesTitle => 'Kurse entdecken';

  @override
  String get campusCoursesEmpty =>
      'Noch keine Kursbewertungen. Entdecke den Kurskatalog.';

  @override
  String get notificationsEmptyDescription =>
      'Antworten, Erwähnungen und neue Follower erscheinen hier. Entdecke Neues auf dem Campus.';

  @override
  String get draftsEmptyDescription =>
      'Speichere unfertige Ideen als Entwürfe und schreibe später weiter.';

  @override
  String get messagesSending => 'Wird gesendet…';

  @override
  String get messagesSent => 'Gesendet';

  @override
  String get messagesFailed => 'Nicht gesendet';

  @override
  String get messagesRetry => 'Erneut senden';

  @override
  String get draftLocalSaved => 'Auf diesem Gerät gespeichert';

  @override
  String get draftLocalSaving => 'Wird gespeichert…';

  @override
  String get draftLocalSaveFailed =>
      'Lokales Speichern fehlgeschlagen. Bitte erneut versuchen.';

  @override
  String get draftLocalRestored =>
      'Dein letzter Entwurf wurde wiederhergestellt';

  @override
  String get draftLocalSection => 'Auf diesem Gerät';

  @override
  String get draftCloudSection => 'Cloud-Entwürfe';

  @override
  String get draftKeepAndLeave => 'Speichern und schließen';

  @override
  String get draftDeleteLocal => 'Lokalen Entwurf löschen';

  @override
  String get draftLocalOnly => 'Nur auf diesem Gerät gespeichert';

  @override
  String get searchRecent => 'Letzte Suchanfragen';

  @override
  String get searchClearRecent => 'Verlauf löschen';

  @override
  String get searchCourses => 'Kurse suchen';

  @override
  String get searchWiki => 'Wiki durchsuchen';

  @override
  String get searchIdleHint =>
      'Suche nach Themen, Nutzern und Kategorien. Deine letzten Suchanfragen erscheinen hier.';

  @override
  String searchFor(String query) {
    return 'Nach „$query“ suchen';
  }

  @override
  String searchCoursesFor(String query) {
    return '„$query“ in Kursen suchen';
  }

  @override
  String searchWikiFor(String query) {
    return '„$query“ im Wiki suchen';
  }

  @override
  String get searchRemoveRecent => 'Aus letzten Suchanfragen entfernen';

  @override
  String get searchSeeAll => 'Alle anzeigen';

  @override
  String searchNoResults(String query) {
    return 'Keine Ergebnisse für „$query“';
  }

  @override
  String get searchNoResultsHint =>
      'Versuche andere Suchbegriffe oder durchsuche Kurse und das Wiki.';

  @override
  String get refreshFailedRetained =>
      'Aktualisierung fehlgeschlagen. Die bisherigen Inhalte bleiben sichtbar.';

  @override
  String get scheduleOpenWebShort => 'Webversion';

  @override
  String get settingsProfileLinks => 'Website und soziale Links';

  @override
  String get settingsAvatarSources => 'Vorlage wählen oder Foto hochladen';

  @override
  String get settingsEmailChangeStaged =>
      'Eine Aktivierungs-E-Mail wurde an deine neue Adresse gesendet. Bitte prüfe dein Postfach.';

  @override
  String settingsEmailPending(String email) {
    return 'Bestätigung ausstehend: $email';
  }

  @override
  String get campusOfficialTitle => 'Mein Campus · offizielle Identität';

  @override
  String get campusOfficialSubtitle =>
      'Tongji verbinden: Stundenplan, Noten und Mitteilungen';

  @override
  String get campusToday => 'Heute';

  @override
  String get campusTimetable => 'Schulstundenplan';

  @override
  String get campusAcademics => 'Studienleistungen';

  @override
  String get campusMessages => 'Hochschulmitteilungen';

  @override
  String get campusCalendars => 'Semesterkalender';

  @override
  String get campusConnection => 'Verbindung';

  @override
  String get campusExplore => 'Campus entdecken';

  @override
  String get campusTodayCourses => 'Heutige Kurse';

  @override
  String get campusNoClasses => 'Heute keine Kurse. Genieße den Tag.';

  @override
  String get campusNoNotices => 'Noch keine Mitteilungen';

  @override
  String get campusAllNotices => 'Alle Mitteilungen';

  @override
  String get campusBind => 'Tongji-Identität verbinden';

  @override
  String get campusReauthorize => 'Hochschulzugriff erneuern';

  @override
  String get campusReplace => 'Verknüpfte Identität ändern';

  @override
  String get campusUnbind => 'Verknüpfung aufheben';

  @override
  String get campusUnbindBody =>
      'Dies löscht die Campus-Zugangsdaten und deaktiviert die Anmeldung mit dieser Tongji-Identität. E-Mail und Beiträge bleiben erhalten. Sie können ein Passwort per E-Mail-Wiederherstellung festlegen oder erneut eine Identität verknüpfen.';

  @override
  String get campusConfirmBinding => 'Verbindung bestätigen';

  @override
  String get campusConfirmUpdate => 'Erneuerten Zugriff bestätigen';

  @override
  String get campusConfirmBody =>
      'Prüfen Sie die Hochschulidentität. Nach der Bestätigung dient sie zur Anmeldung und ersetzt eine zuvor verknüpfte Identität. Die E-Mail-Adresse bleibt unverändert.';

  @override
  String get campusPrivacy =>
      'Ein Konto, eine Hochschulidentität. Name, Kalender und Stundenplan werden für die Offline-Nutzung auf diesem Gerät gespeichert. Unten können Sie diese Daten löschen.';

  @override
  String get campusDisabled => 'Die Campus-Verbindung ist hier nicht aktiviert';

  @override
  String get campusUnavailable =>
      'Hochschuldaten sind derzeit nicht verfügbar. Bitte später erneut versuchen.';

  @override
  String get campusUpstreamUnavailable =>
      'Hochschuldienste sind vorübergehend nicht verfügbar. Bitte später erneut versuchen.';

  @override
  String get campusRulesAIUnavailable =>
      'KI nicht verfügbar. Modellverbindung unter „KI-Kurszusammenfassungen“ prüfen oder Regeln manuell hinzufügen.';

  @override
  String get campusRulesAIOutput =>
      'Die KI hat keine gültigen Regeln erzeugt. Vollständige Daten und eindeutige Nachholtermine ergänzen oder manuell bearbeiten.';

  @override
  String get campusRulesLimited =>
      'Zu viele KI-Anfragen. Bitte später erneut versuchen.';

  @override
  String get campusNoData => 'Noch keine Einträge';

  @override
  String get campusAuthRequired =>
      'Bitte den Hochschulzugriff erneuern. Die Identität bleibt verknüpft.';

  @override
  String get campusIdentityConflict =>
      'Diese Identität ist bereits verknüpft oder die Verbindung wurde geändert. Bitte aktualisieren.';

  @override
  String get campusAuthExpired =>
      'Dieser Anmeldeversuch ist abgelaufen. Bitte erneut starten.';

  @override
  String get campusMessageUnavailable =>
      'Diese Mitteilung ist nicht verfügbar. Bitte die Liste aktualisieren.';

  @override
  String get campusMorning => 'Guten Morgen';

  @override
  String get campusNoon => 'Guten Tag';

  @override
  String get campusAfternoon => 'Guten Nachmittag';

  @override
  String get campusEvening => 'Guten Abend';

  @override
  String get campusNight => 'Noch wach?';

  @override
  String get campusWish1 =>
      'Möge deine Inspiration stabiler sein als das Campus-WLAN.';

  @override
  String get campusWish2 =>
      'Das Glück ist unterwegs. Vielleicht steht es gerade an einer roten Ampel.';

  @override
  String get campusWish3 =>
      'Warum war das Mathebuch traurig? Es hatte zu viele Probleme.';

  @override
  String get campusWish4 =>
      'Lass dir Zeit. Auch Bäume wachsen nicht an einem Tag.';

  @override
  String get campusAnotherWish => 'Ein anderer Gedanke';

  @override
  String get campusWeekUnknown => 'Semesterwoche nicht verfügbar';

  @override
  String get campusCreditProgress => 'Studienfortschritt';

  @override
  String get campusGradeTrend => 'Notendurchschnitt je Semester';

  @override
  String get campusCet => 'CET-Ergebnisse';

  @override
  String get campusCourses => 'Kursleistungen';

  @override
  String get campusSchoolLogin => 'Hochschulanmeldung';

  @override
  String get campusUpstreamGaps =>
      'Sport-, Gesundheits- und Kursänderungsdaten sind nicht verfügbar. Diese App hat keinen Zugriff auf Prüfungsdaten.';

  @override
  String get campusExportCalendar => 'Kurskalender exportieren';

  @override
  String get campusExportingCalendar => 'Wird exportiert…';

  @override
  String get campusExportCalendarHint =>
      'Das ganze Semester als .ics-Datei speichern oder mit einer Kalender-App teilen. Änderungen werden nicht automatisch synchronisiert. Die Datei enthält Kurse und Orte.';

  @override
  String get campusCalendarIncomplete =>
      'Semestertermine, Unterrichtswochen oder Kurszeiten sind unvollständig. Bitte aktualisieren und erneut versuchen.';

  @override
  String get campusCalendarEmpty =>
      'Für dieses Semester sind keine Kurstermine zum Exportieren vorhanden.';

  @override
  String get campusApplyAdjustments => 'Terminänderungen anwenden';

  @override
  String get campusApplyAdjustmentsHint =>
      'Bestätigte Feiertage und Ersatztermine verwenden; sonst gilt der ursprüngliche Stundenplan.';

  @override
  String get campusCalendarRules => 'Veröffentlichte Änderungen ansehen';

  @override
  String get campusCalendarRulesHint =>
      'Die heutigen Kurse und Exporte mit aktivierten Anpassungen nutzen veröffentlichte Regeln. Die Wochenansicht bleibt unverändert. Beim Aktualisieren oder Exportieren werden die neuesten Regeln geladen.';

  @override
  String get campusNoCalendarRules =>
      'Keine Änderungen hinterlegt. Der ursprüngliche Stundenplan wird exportiert.';

  @override
  String campusMakeupDate(String original, String actual) {
    return 'Unterricht vom $original findet am $actual statt';
  }

  @override
  String get loginTongji => 'Mit Tongji-SSO anmelden';

  @override
  String get loginTongjiHint =>
      'Nach der ersten Hochschulprüfung Benutzername und Passwort wählen. Matrikelnummer@tongji.edu.cn und Campus-Verbindung werden ohne erneute E-Mail-Prüfung bestätigt.';

  @override
  String get loginTongjiPolicies =>
      'Mit dem Fortfahren stimmen Sie den veröffentlichten Richtlinien zu:';

  @override
  String get linkPreviewExternalTitle => 'YourTJ verlassen';

  @override
  String linkPreviewExternalBody(String domain) {
    return 'Du wechselst zu $domain. Prüfe die Adresse, bevor du Konto-, Bestätigungs- oder Zahlungsdaten eingibst.';
  }

  @override
  String get linkPreviewRememberDomain =>
      'Für diese Domain in dieser Sitzung nicht erneut fragen';

  @override
  String get linkPreviewContinue => 'Weiter';

  @override
  String linkPreviewAuthorArtist(String author) {
    return 'Künstler: $author';
  }

  @override
  String linkPreviewAuthorUploader(String author) {
    return 'Uploader: $author';
  }

  @override
  String get linkPreviewCampusFallbackTitle => 'Campusnetz';

  @override
  String get linkPreviewCampusFallbackDescription =>
      'Zugriff nur aus dem Campusnetz';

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
    return '$name: Heute gilt der Stundenplan vom $date.';
  }

  @override
  String campusTodayHoliday(String name) {
    return '$name: Heute finden keine Lehrveranstaltungen statt.';
  }

  @override
  String campusTodayMoved(String name) {
    return '$name: Die heutigen Lehrveranstaltungen wurden auf einen anderen Tag verlegt.';
  }

  @override
  String get campusRulesUnavailable =>
      'Feiertagsregeln konnten nicht geladen werden. Später erneut versuchen oder Anpassungen deaktivieren, um den Originalstundenplan zu exportieren.';

  @override
  String get planSyncTitle => 'Plankonflikte lösen';

  @override
  String get planSyncBody =>
      'Ein anderes Gerät hat diese Einträge ebenfalls geändert. Wähle die Werte, die bleiben sollen. Andere Änderungen werden automatisch zusammengeführt.';

  @override
  String get planSyncLocal => 'Lokal behalten';

  @override
  String get planSyncRemote => 'Cloud verwenden';

  @override
  String get planSyncDeleted => 'Gelöscht';

  @override
  String get planSyncPlan => 'Plan';

  @override
  String get planSyncName => 'Name';

  @override
  String get planSyncCreatedAt => 'Erstellt';

  @override
  String get planSyncCourse => 'Kurs';

  @override
  String get planSyncEvent => 'Eigener Termin';

  @override
  String get planSyncLabel => 'Terminname';

  @override
  String get planSyncDay => 'Tag';

  @override
  String get planSyncSections => 'Stunden';

  @override
  String get planSyncWeeks => 'Wochen';

  @override
  String get planSyncApply => 'Zusammenführen und speichern';

  @override
  String get planSyncDrafts => 'Wiederherstellungsentwürfe';

  @override
  String get planSyncDraftHint =>
      'Diese Entwürfe bleiben auf diesem Gerät und belegen keinen Cloud-Platz. Beim Wiederherstellen entsteht ein neuer Plan.';

  @override
  String get planSyncRestore => 'Als neuen Plan wiederherstellen';

  @override
  String get planSyncAdopt =>
      'Lokale Pläne dieses Geräts mit diesem Konto synchronisieren';

  @override
  String get planSyncAdoptHint =>
      'Diese lokalen Pläne gehören noch nicht zu diesem Konto. Bitte vor dem Hochladen bestätigen.';

  @override
  String get planSyncCapacity =>
      'Die Cloud speichert höchstens zehn Pläne. Schaffe Platz und versuche es erneut.';

  @override
  String get planSyncRejected =>
      'Speichern wurde abgelehnt. Das Konto kann nicht schreiben oder die Plandaten waren ungültig.';

  @override
  String get planSyncArchived =>
      'Lokale Änderungen wurden als Entwurf gesichert.';

  @override
  String get privateNoteEdit => 'Notiz bearbeiten';

  @override
  String get privateNoteLabel => 'Private Notiz';

  @override
  String get privateNoteHint =>
      'Nur für dich sichtbar. Bis zu 64 Zeichen; leer speichern zum Entfernen.';

  @override
  String get badgeDisplayTitle => 'Profilabzeichen';

  @override
  String get badgeDisplayHint =>
      'Bis zu 5 Abzeichen anzeigen oder alle abwählen. Unabhängig vom Avatar-Abzeichen.';

  @override
  String get badgeDisplayUp => 'Nach oben';

  @override
  String get badgeDisplayDown => 'Nach unten';

  @override
  String get notificationsMarkRead => 'Als gelesen markieren';

  @override
  String get scheduleWidgetSettingsTitle => 'Startbildschirm-Stundenplan';

  @override
  String get scheduleWidgetPrivacyDescription =>
      'Widgets zeigen Kursnamen, Zeiten, Lehrkräfte und Orte aus dem auf diesem Gerät gespeicherten Stundenplan sowie Titel und Orte selbst erstellter Blöcke (Notizen bleiben verborgen). Wenn du zustimmst, wird der Startbildschirm beim Aktualisieren des Stundenplans ebenfalls aktualisiert.';

  @override
  String get scheduleWidgetRefresh => 'Aus Offline-Stundenplan aktualisieren';

  @override
  String get scheduleWidgetClear => 'Startbildschirmdaten löschen';

  @override
  String get scheduleWidgetCleared => 'Startbildschirm-Stundenplan gelöscht';

  @override
  String get scheduleWidgetDiagnostics => 'Aktualisierungsdiagnose';

  @override
  String get scheduleWidgetDiagnosticsDescription =>
      'Wenn sich Datum oder Kursstatus verzögert aktualisieren, prüfe die Hintergrundaktivität und Akkueinstellungen für YourTJ. Die Menünamen unterscheiden sich je nach Gerät.';

  @override
  String get scheduleWidgetTransparencyTitle => 'Widget-Hintergrundtransparenz';

  @override
  String get scheduleWidgetTransparencyDescription =>
      'Bei höheren Werten scheint mehr vom Hintergrund durch. Der Bereich von 0 % bis 15 % verbindet den Hintergrundeffekt mit gut lesbarem Kurstext.';

  @override
  String campusSnapshotUpdated(String time) {
    return 'Geräte-Snapshot aktualisiert: $time';
  }

  @override
  String get campusSnapshotStale =>
      'Dieser Snapshot ist möglicherweise veraltet. Bitte aktualisieren.';

  @override
  String get campusSnapshotOffline =>
      'Verbindung konnte nicht geprüft werden. Der Geräte-Snapshot wird angezeigt.';

  @override
  String get campusSnapshotRefreshFailed =>
      'Einige Daten konnten nicht aktualisiert werden. Bisherige Inhalte bleiben erhalten.';

  @override
  String get campusDataNeedsRefresh =>
      'Dieser Inhalt wurde noch nicht aktualisiert. Bitte manuell laden.';

  @override
  String get campusCacheClear => 'Campus-Cache leeren';

  @override
  String get campusCacheClearDescription =>
      'Campus-Snapshots und Stundenplan-Widgets auf diesem Gerät entfernen. Entwürfe, Stundenplanentwürfe und die Hochschulverknüpfung bleiben erhalten.';

  @override
  String get campusCacheCleared => 'Campus-Cache geleert';

  @override
  String get campusCacheClearFailed =>
      'Einige Cache-Daten konnten nicht gelöscht werden. Bitte erneut versuchen.';

  @override
  String get scheduleTimeAxis => 'Stunden';

  @override
  String scheduleEmptyCell(String day, int section) {
    return '$day, Stunde $section, Kurs auswählen';
  }

  @override
  String scheduleSectionsN(String range) {
    return 'Stunden $range';
  }

  @override
  String get scheduleGridScrollHint =>
      'Seitlich wischen, um die ganze Woche zu sehen';

  @override
  String get coursesFilterSearchHint => 'Filteroptionen suchen';

  @override
  String get coursesFilterNoMatches => 'Keine passenden Filteroptionen';

  @override
  String get coursesClearSelection => 'Auswahl löschen';

  @override
  String get coursesResetSearch => 'Suche und Filter zurücksetzen';

  @override
  String get coursesFilterLoadFailed =>
      'Filteroptionen konnten nicht geladen werden.';

  @override
  String get coursesPaginationStalled =>
      'Keine weiteren Kurse erhalten. Laden Sie diese Seite erneut.';

  @override
  String get messagesNewMessages => 'Neue Nachrichten · Zum Ende';

  @override
  String get messagesReadSyncFailed =>
      'Lesestatus konnte nicht synchronisiert werden. Ungelesene Nachrichten bleiben erhalten.';

  @override
  String get messagesReadUnavailable =>
      'Dieser Server unterstützt noch keine einzelnen Lesebestätigungen. Ungelesene Nachrichten bleiben erhalten.';

  @override
  String get messagesDraftLabel => 'Entwurf';

  @override
  String get messagesDraftStorageFailed =>
      'Nachrichtenentwürfe konnten auf diesem Gerät nicht gelesen oder gespeichert werden. Erneut versuchen.';

  @override
  String get draftCollapse => 'Einklappen';

  @override
  String get draftKindNew => 'Neues Thema';

  @override
  String get draftKindServer => 'Lokale Kopie eines Cloud-Entwurfs';

  @override
  String get draftKindEdit => 'Themenbearbeitung';

  @override
  String get draftKindReply => 'Antwort';

  @override
  String get draftLocalEmpty =>
      'Unfertige Beiträge werden auf diesem Gerät gespeichert und hier angezeigt.';

  @override
  String get draftReplyLeaveUnsaved =>
      'Die letzten Änderungen an der Antwort konnten nicht gespeichert werden. Weiterbearbeiten und erneut versuchen oder diese Änderungen verwerfen und die Seite verlassen. Eine zuvor gespeicherte lokale Kopie bleibt erhalten.';

  @override
  String get publishMediaQueueTitle => 'Fotos hochladen';

  @override
  String get publishMediaPendingWarning =>
      'Einige Fotos sind noch nicht hochgeladen. Laden Sie sie hoch oder entfernen Sie sie, bevor Sie speichern, veröffentlichen, den Typ wechseln oder die Seite verlassen.';

  @override
  String get publishMediaTemporary =>
      'Ausstehende Fotos bleiben nur während dieser Bearbeitung erhalten. Nach dem Schließen der App müssen Sie sie erneut auswählen.';

  @override
  String get publishMediaUploading => 'Wird hochgeladen';

  @override
  String get publishMediaWaiting => 'Warten auf das vorherige Foto';

  @override
  String get publishMediaSavedPartial =>
      'Text und hochgeladene Fotos auf diesem Gerät gespeichert';

  @override
  String get draftSearchHint => 'Titel und Text durchsuchen';

  @override
  String get draftSearchScope =>
      'Durchsucht lokale Entwürfe und die aktuelle Cloud-Liste.';

  @override
  String draftMatchCount(int count) {
    return 'Angezeigte Entwürfe: $count';
  }

  @override
  String get draftNoMatches => 'Keine Entwürfe entsprechen diesen Bedingungen.';

  @override
  String get draftClearFilters => 'Suche und Filter zurücksetzen';

  @override
  String get draftDeleteDone =>
      'Lokaler Entwurf gelöscht. Die letzte Löschung kann rückgängig gemacht werden.';

  @override
  String get draftDeleteRestored =>
      'Entwurf auf diesem Gerät wiederhergestellt';

  @override
  String get draftRestoreConflict =>
      'Eine vorhandene Kopie wurde unverändert beibehalten.';

  @override
  String get draftRestoreFailed =>
      'Wiederherstellung fehlgeschlagen. Erneut rückgängig machen.';

  @override
  String get settingsDataStorage => 'Daten und Speicher';

  @override
  String get settingsProfileDisplay => 'Profil und Darstellung';

  @override
  String get settingsNotSet => 'Nicht festgelegt';

  @override
  String get settingsUnsavedTitle => 'Ungespeicherte Änderungen verwerfen?';

  @override
  String get settingsUnsavedBody =>
      'Deine Änderungen wurden noch nicht gespeichert und gehen beim Verlassen verloren.';

  @override
  String get settingsKeepEditing => 'Weiter bearbeiten';

  @override
  String get settingsDiscardChanges => 'Änderungen verwerfen';

  @override
  String get settingsPushPreference => 'Push-Mitteilungen erlauben';

  @override
  String get settingsPushDelivery => 'Zustellung auf diesem Gerät';

  @override
  String get settingsPushReady => 'Bereit zum Empfang';

  @override
  String get settingsPushOff => 'Nicht aktiviert';

  @override
  String get settingsPushIOSConsent =>
      'Der Apple Push Notification Service verarbeitet die Push-Kennung deines Geräts und den Mitteilungsinhalt zur Zustellung.';

  @override
  String get settingsPushAndroidConsent =>
      'JPush und dein Gerätehersteller verarbeiten die Push-Kennung deines Geräts und den Mitteilungsinhalt zur Zustellung.';

  @override
  String get settingsDeviceUnknown => 'Anderes Gerät';

  @override
  String get settingsDeviceCurrent => 'Dieses Gerät';

  @override
  String get badgeDisplayReorder => 'Zum Sortieren ziehen';

  @override
  String badgeDisplaySelectedCount(int count) {
    return 'Angezeigt $count/5';
  }

  @override
  String get sortFollowing => 'Gefolgt';

  @override
  String get notificationsUnreadEmpty => 'Alles gelesen';

  @override
  String get notificationsUnreadEmptyDescription =>
      'Du hast alle Mitteilungen gelesen.';

  @override
  String get homeAllCategories => 'Alle Kategorien';

  @override
  String get sortNew => 'Neue Beiträge';

  @override
  String get profileRoleAdminDescription =>
      'Betreut die Community und sorgt für den Betrieb des Forums.';

  @override
  String profileBadgeEarnedOn(String date) {
    return 'Erhalten am $date';
  }

  @override
  String settingsProfilePartialSave(String saved) {
    return 'Gespeichert: $saved. Die übrigen Änderungen bleiben erhalten. Bitte erneut speichern.';
  }

  @override
  String get userBlock => 'Nutzer blockieren';

  @override
  String get userUnblock => 'Blockierung aufheben';

  @override
  String get userBlocks => 'Blockierte Nutzer';

  @override
  String get userBlockExplanation =>
      'Eine Blockierung stoppt neue Direktnachrichten und Interaktionsbenachrichtigungen in beide Richtungen. Öffentliche Inhalte und bisherige Nachrichten bleiben zur Einordnung und Meldung verfügbar.';

  @override
  String get userBlocksEmpty => 'Keine blockierten Nutzer';

  @override
  String get messageCopied => 'Kopiert';

  @override
  String get messageReply => 'Antworten';

  @override
  String get messagesJumpToQuotedMessage => 'Zur zitierten Nachricht springen';

  @override
  String get messagesReturnToReplySource => 'Zur letzten Position';

  @override
  String get messageReplyCancel => 'Antwort abbrechen';

  @override
  String get messageReplySelf => 'Ich';

  @override
  String get messageReport => 'Nachricht melden';

  @override
  String get messageReportPrivacy =>
      'Mit dem Absenden können Website-Administratoren diese Nachricht und Ihre Erklärung prüfen. Der restliche Gesprächsverlauf wird nicht übermittelt.';

  @override
  String get contentReport => 'Inhalt melden';

  @override
  String get reportSpam => 'Spam';

  @override
  String get reportAbuse => 'Beleidigung oder Belästigung';

  @override
  String get reportIllegal => 'Rechtswidrige Inhalte';

  @override
  String get reportIrrelevant => 'Themenfremde Inhalte';

  @override
  String get reportOther => 'Sonstiges';

  @override
  String get messageActions => 'Nachrichtenaktionen';

  @override
  String get messageForwardIndividualLimit =>
      'Mehr als 10 Nachrichten werden als Verlauf weitergeleitet.';

  @override
  String get messageForward => 'Weiterleiten';

  @override
  String get messageSelect => 'Nachrichten auswählen';

  @override
  String messagesSelected(int count) {
    return '$count ausgewählt';
  }

  @override
  String get messageForwardTitle => 'Nachrichten weiterleiten';

  @override
  String get messageForwardIndividual => 'Einzeln';

  @override
  String get messageForwardMerged => 'Als Chatverlauf';

  @override
  String get messageForwardExplanation =>
      'Ausgewählte Nachrichten werden kopiert. Zusammengefasste Verläufe enthalten ursprüngliche Absendernamen und Zeiten.';

  @override
  String messageForwardTargets(int count) {
    return 'An $count Personen weiterleiten';
  }

  @override
  String get messageForwardConfirm => 'Weiterleitung bestätigen';

  @override
  String get messageForwardSuccess => 'Gesendet';

  @override
  String get messageForwardFailed => 'Nicht gesendet';

  @override
  String get messageForwardPending => 'Ausstehend';

  @override
  String get messageForwardSending => 'Wird gesendet';

  @override
  String get messageForwardRetry => 'Offene Weiterleitungen wiederholen';

  @override
  String get messageForwardResume => 'Weiterleitung fortsetzen';

  @override
  String messageForwardLimit(int count) {
    return 'Bis zu $count Nachrichten auswählen';
  }

  @override
  String messageForwardRecipientLimit(int count) {
    return 'Bis zu $count Empfänger auswählen';
  }

  @override
  String get messageForwardHistory => 'Chatverlauf';

  @override
  String messageForwardCount(int count) {
    return '$count Nachrichten';
  }

  @override
  String get messageForwardEmptyRecipients =>
      'Keine Gespräche oder Kontakte verfügbar';

  @override
  String get messageForwardCancelRemaining =>
      'Übrige Weiterleitungen verwerfen';

  @override
  String get messageForwardAbandonNotice =>
      'Gesendete Nachrichten bleiben bestehen. Unbestätigte Nachrichten können bereits zugestellt sein; eine neue Weiterleitung kann Duplikate erzeugen.';

  @override
  String get messageForwardSearch => 'Gespräche oder Kontakte suchen';

  @override
  String get messageForwardChooseTargets => 'Empfänger auswählen';

  @override
  String get draftDeleteCloud => 'Cloud-Entwurf löschen';

  @override
  String get draftDeleteLocalConfirm =>
      'Nur diese Gerätekopie wird gelöscht. Der Cloud-Entwurf und veröffentlichte Inhalte bleiben erhalten. Solange diese Seite offen bleibt, kann das Löschen rückgängig gemacht werden.';

  @override
  String get draftDeleteCloudConfirm =>
      'Der Cloud-Inhalt wird in den Papierkorb verschoben. Sofern zulässig, kann er dort innerhalb von 30 Tagen wiederhergestellt werden. Lokale Wiederherstellungskopien bleiben erhalten.';

  @override
  String get draftDeleteCloudFailed =>
      'Dieser Cloud-Entwurf konnte nicht gelöscht werden. Er bleibt in der Liste. Bitte erneut versuchen.';

  @override
  String get draftDeleteCloudDone =>
      'Cloud-Entwurf in den Papierkorb verschoben. Gerätekopien bleiben erhalten.';

  @override
  String get draftOpenRecycleBin => 'Papierkorb öffnen';

  @override
  String get draftCloudLimit =>
      'Diese Seite lädt die 100 zuletzt bearbeiteten Cloud-Entwürfe. Nach dem Löschen wird die Liste aktualisiert und der nächste Entwurf angezeigt.';

  @override
  String get topicShareImage => 'Bild zum Teilen erstellen';

  @override
  String get shareImageTitle => 'Bild teilen';

  @override
  String get shareImageTheme => 'Design';

  @override
  String get shareImageThemePaper => 'Papier';

  @override
  String get shareImageThemeSand => 'Sand';

  @override
  String get shareImageThemeBlue => 'Blau';

  @override
  String get shareImageThemeMint => 'Mint';

  @override
  String get shareImageThemeDark => 'Dunkel';

  @override
  String get shareImageGenerating => 'Bild wird erstellt…';

  @override
  String get reviewDislike => 'Nicht hilfreich';

  @override
  String get courseReviewShare => 'Teilen';

  @override
  String get courseReviewShareImage => 'Bild zum Teilen erstellen';

  @override
  String get courseReviewReportReasonHint => 'Bitte einen Meldegrund auswählen';

  @override
  String get courseReviewReportNoteLabel => 'Zusätzliche Angaben';

  @override
  String get courseReviewTemplates => 'Bewertungsvorlagen';

  @override
  String get courseReviewTemplateApply => 'Anwenden';

  @override
  String get courseReviewTemplateReplaceTitle => 'Vorhandenen Inhalt ersetzen?';

  @override
  String get courseReviewTemplateReplaceBody =>
      'Der aktuelle Bewertungstext wird durch die Vorlage ersetzt.';

  @override
  String get courseReviewTemplateKeepEditing => 'Weiter bearbeiten';

  @override
  String get courseReviewTemplateComprehensiveName => 'Umfassend';

  @override
  String get courseReviewTemplateComprehensiveDescription =>
      'Behandelt Kurs, Lehrperson, Aufwand, Bewertung und Tipps.';

  @override
  String get courseReviewTemplateQuickName => 'Kurze Bewertung';

  @override
  String get courseReviewTemplateQuickDescription =>
      'Fasst den Gesamteindruck kurz zusammen.';

  @override
  String get courseReviewTemplateTeacherFocusedName => 'Lehrperson';

  @override
  String get courseReviewTemplateTeacherFocusedDescription =>
      'Behandelt Lehrstil, Tempo und Kommunikation.';

  @override
  String get courseReviewTemplateExamFocusedName => 'Prüfungen und Bewertung';

  @override
  String get courseReviewTemplateExamFocusedDescription =>
      'Beschreibt Prüfungen, Aufgaben und Benotung.';

  @override
  String get courseReviewTemplateWorkloadName => 'Arbeitsaufwand';

  @override
  String get courseReviewTemplateWorkloadDescription =>
      'Beschreibt den wöchentlichen Aufwand und Zeitbedarf.';

  @override
  String get courseReviewTemplateBlankName => 'Leer';

  @override
  String get courseReviewTemplateBlankDescription =>
      'Mit einer leeren Bewertung beginnen.';

  @override
  String get courseReviewContentLimitError =>
      'Bewertungen dürfen höchstens 2.000 Zeichen enthalten.';

  @override
  String courseReviewCharacterCount(Object count) {
    return '$count/2000';
  }

  @override
  String get shareImageTooLong =>
      'Der Beitrag ist zu lang, um ein einzelnes Bild zu erstellen.';

  @override
  String get shareImageFailed =>
      'Das Bild konnte nicht geteilt werden. Bitte später erneut versuchen.';

  @override
  String get moderationBlockedTitle => 'Nicht veröffentlicht';

  @override
  String get moderationBlockedPolicyHint =>
      'Prüfe, ob Bilder und Text den Community-Richtlinien entsprechen. Entferne oder ersetze möglicherweise Unpassendes und veröffentliche erneut. Hältst du das für einen Fehler, wende dich an die Administration.';

  @override
  String get moderationBlockedExternalHint =>
      'Diese Website zeigt keine externen Bilder an. Speichere das Bild, lade es über den Editor hoch und veröffentliche erneut.';

  @override
  String get moderationBlockedDraftKept =>
      'Text und Bilder sind weiterhin im Editor.';

  @override
  String get moderationBlockedBack => 'Beitrag bearbeiten';

  @override
  String get notificationReviewApproved =>
      'Dein Beitrag wurde freigegeben und ist jetzt für alle sichtbar';

  @override
  String get notificationReviewRejected =>
      'Dein Beitrag wurde nicht freigegeben und wird nicht öffentlich angezeigt';

  @override
  String get topicPendingReviewBanner =>
      'Dieser Beitrag wird geprüft. Bis zur Freigabe sehen ihn nur du und die Prüfenden.';

  @override
  String get topicPendingReviewBannerModerator =>
      'Dieser Beitrag wartet auf Prüfung. Andere Lesende sehen ihn noch nicht.';

  @override
  String get topicPendingReviewReply =>
      'In Prüfung · Bis zur Freigabe sehen diese Antwort nur du und die Prüfenden.';

  @override
  String get contentReviewBlocked => 'Nicht freigegeben';

  @override
  String get contentReviewRetry => 'Bearbeiten und erneut senden';

  @override
  String get contentReviewLive =>
      'Deine zuvor veröffentlichte Version ist weiterhin öffentlich, diese Änderung nicht.';

  @override
  String get contentReviewView => 'Inhalt ansehen';

  @override
  String get contentReviewPending => 'In Prüfung';

  @override
  String get notificationReviewPending =>
      'Dein Beitrag wartet auf manuelle Prüfung';

  @override
  String get notificationReviewPendingDetail =>
      'Wir prüfen ihn bald und informieren dich über das Ergebnis. Bis dahin kannst du ihn ansehen oder bearbeiten.';

  @override
  String get notificationReviewRejectedDetail =>
      'Diese Einreichung wird nicht öffentlich angezeigt. Bearbeite sie in der Inhaltsverwaltung und sende sie erneut. Hältst du die Entscheidung für falsch, zeigen berechtigte Einträge dort „Einspruch einlegen“ an; erste Wiki-Beiträge und gesperrte Konten sind ausgenommen.';

  @override
  String get contentReviewReasonLabel => 'Begründung der Prüfung';

  @override
  String get contentReviewSheetTitle => 'Prüfergebnis';

  @override
  String get appealAction => 'Einspruch einlegen';

  @override
  String get appealFormTitle => 'Gegen diese Entscheidung Einspruch einlegen';

  @override
  String get appealFormIntro =>
      'Hältst du die Entscheidung für falsch? Die Moderation prüft den ursprünglichen Beitrag erneut. Ein Einspruch ändert deinen Beitrag nicht – zum Ändern nutze „Bearbeiten und erneut senden“.';

  @override
  String get appealReasonLabel => 'Begründung';

  @override
  String get appealReasonPlaceholder =>
      'Zum Beispiel: Das ist ein Zitat aus den Kursunterlagen und richtet sich gegen niemanden.';

  @override
  String get appealOncePerVersion => 'Pro Version ist ein Einspruch möglich.';

  @override
  String get appealSubmit => 'Einspruch senden';

  @override
  String get appealSubmitted =>
      'Einspruch gesendet. Wir benachrichtigen dich über die Entscheidung.';

  @override
  String get appealSubmitFailed =>
      'Der Einspruch konnte nicht gesendet werden. Prüfe deine Verbindung und versuche es erneut – deine Begründung bleibt erhalten.';

  @override
  String get appealYourReason => 'Deine Begründung';

  @override
  String get appealReviewerNote => 'Hinweis der Moderation';

  @override
  String get appealNoReviewerNote =>
      'Die Moderation hat keinen Hinweis hinterlassen.';

  @override
  String appealSubmittedAt(String time) {
    return 'Gesendet $time';
  }

  @override
  String appealDecidedAt(String time) {
    return 'Entschieden $time';
  }

  @override
  String get appealStatePendingTitle => 'Einspruch wird geprüft';

  @override
  String get appealStatePendingBody =>
      'Die Moderation prüft den ursprünglichen Beitrag und benachrichtigt dich. Wenn du vorher bearbeitest und erneut sendest, wird dieser Einspruch hinfällig.';

  @override
  String get appealStateApprovedTitle => 'Einspruch angenommen';

  @override
  String get appealStateApprovedBody =>
      'Dein Beitrag ist öffentlich und für alle sichtbar.';

  @override
  String get appealStateRejectedTitle => 'Einspruch abgelehnt';

  @override
  String get appealStateRejectedBody =>
      'Gegen diese Version ist kein weiterer Einspruch möglich. Bearbeite sie und sende sie erneut, um eine neue Prüfung zu starten.';

  @override
  String get appealStateStaleTitle => 'Einspruch hinfällig';

  @override
  String get appealStateStaleBody =>
      'Der Beitrag wurde vor der Prüfung geändert oder ist nicht mehr sichtbar, daher wird nicht mehr entschieden.';

  @override
  String get appealEditWarning =>
      'Wenn du bearbeitest und erneut sendest, wird der laufende Einspruch hinfällig.';

  @override
  String get appealEditAnyway => 'Trotzdem bearbeiten';

  @override
  String get notificationAppealSubmitted =>
      'Einspruch eingereicht – wartet auf Prüfung';

  @override
  String get notificationAppealApproved =>
      'Einspruch angenommen – dein Beitrag ist öffentlich';

  @override
  String get notificationAppealRejected => 'Einspruch abgelehnt';

  @override
  String get notificationAppealStale => 'Einspruch hinfällig';

  @override
  String get notificationAppealSubmittedDetail =>
      'Wir benachrichtigen dich über die Entscheidung. Wenn du vorher bearbeitest und erneut sendest, wird der Einspruch hinfällig.';

  @override
  String get notificationAppealApprovedDetail =>
      'Er ist jetzt für alle sichtbar.';

  @override
  String get notificationAppealRejectedDetail =>
      'Die Begründung findest du in der Inhaltsverwaltung. Du kannst den Beitrag bearbeiten und erneut senden.';

  @override
  String get notificationAppealStaleDetail =>
      'Der Beitrag wurde vor der Prüfung geändert oder ist nicht mehr sichtbar, daher wird nicht entschieden.';

  @override
  String get anonymousIdentity => 'Anonyme Identität';

  @override
  String get anonymousBoundary =>
      'Jedes Konto hat eine anonyme Identität; ein bestätigter Name bleibt ein Jahr lang fest. Sie kann sich nicht anmelden, keine Nachrichten senden und niemandem folgen. Likes und Stimmen zählen pro Konto nur einmal, egal mit welcher Identität.';

  @override
  String get anonymousRetry => 'Erneut versuchen';

  @override
  String get anonymousUnavailable =>
      'Anonyme Identität ist gerade nicht verfügbar';

  @override
  String get anonymousPublishAs => 'Posten als';

  @override
  String get anonymousMember => 'Hauptkonto';

  @override
  String get anonymousSetup => 'Anonyme Identität einrichten';

  @override
  String get anonymousNext => 'Nächste Seite';

  @override
  String get anonymousPersonaLabel => 'Anonyme Identität';

  @override
  String get anonymousManage => 'Anonyme Identität verwalten';

  @override
  String get sortForYou => 'Für dich';

  @override
  String get feedReasonFollowing => 'Von jemandem, dem du folgst';

  @override
  String get feedReasonCategory => 'Eine Kategorie, in der du schreibst';

  @override
  String get feedReasonNewReply => 'Neue Antworten';

  @override
  String get feedReasonRecent => 'Kürzlich veröffentlicht';

  @override
  String get sortDaily => 'Top-Themen heute';

  @override
  String get anonymousPurpose =>
      'Poste und antworte unter einem festen Namen. Andere sehen dein Hauptkonto nicht.';

  @override
  String get anonymousSettingsHint =>
      'Unter festem Namen posten, ohne das Hauptkonto zu zeigen';

  @override
  String get anonymousIntroTitle => 'Wähle zuerst einen Namen';

  @override
  String get anonymousConfirmHint =>
      'Jedes Konto hat eine anonyme Identität. Nach der Bestätigung lässt sich der Name ein Jahr lang nicht ändern.';

  @override
  String get anonymousPrivacySummary =>
      'Andere Mitglieder und normale Moderatoren sehen dein Hauptkonto nicht. Wenige berechtigte Admins können es bei Verstößen einsehen – jedes Mal mit Begründung und Protokoll. Die Zuordnung bleibt auch nach Kontoschließung erhalten.';

  @override
  String get anonymousRules => 'Alle Regeln lesen';

  @override
  String get anonymousChooseName => 'Namen wählen';

  @override
  String get anonymousRefreshNames => 'Neue Auswahl';

  @override
  String anonymousDrawsRemaining(int remaining) {
    return 'Heute noch $remaining Runden';
  }

  @override
  String anonymousBatchNumber(int number) {
    return 'Runde $number';
  }

  @override
  String get anonymousPreviousBatches => 'Erzeugte Runden';

  @override
  String get anonymousNamePreview => 'Ihr gewählter Name';

  @override
  String get anonymousConfirmName => 'Diesen Namen verwenden';

  @override
  String get anonymousInactive => 'Deaktiviert';

  @override
  String get anonymousReady => 'Verfügbar';

  @override
  String anonymousLockedUntil(String date) {
    return 'Name ab $date änderbar';
  }

  @override
  String get anonymousNameLockHint =>
      'Nach dem Bestätigen ein Jahr lang nicht änderbar.';

  @override
  String get anonymousShowContent => 'Meine Beiträge auf diesem Profil zeigen';

  @override
  String get anonymousShowContentDescription =>
      'Wenn aus, zeigt das Profil nur Name und Avatar. Themen und Antworten bleiben dort sichtbar, wo du sie gepostet hast.';

  @override
  String get anonymousProfileContentHidden =>
      'Die Beiträge dieses Mitglieds werden hier nicht angezeigt';

  @override
  String get agentRepliesAllow => 'Bot-Antworten erlauben';

  @override
  String get agentRepliesOff => 'Bot-Antworten aus';

  @override
  String get anonymousTag => 'Anonym';

  @override
  String get anonymousTagOwn => 'Deine anonyme Identität';

  @override
  String get anonymousIntroBody =>
      'Name und Avatar erscheinen statt deines Hauptkontos bei Beiträgen und Antworten.';

  @override
  String get anonymousGenerateNames => 'Namen erzeugen';

  @override
  String anonymousBatchOf(int number, int total) {
    return 'Runde $number von $total';
  }

  @override
  String get anonymousPreviewCaption => 'So sehen dich andere';

  @override
  String get anonymousPreviewPlaceholder => 'Wähle unten einen Namen';

  @override
  String get anonymousRestricted => 'Eingeschränkt';

  @override
  String anonymousQuota(String date) {
    return 'Heute keine Runden mehr. Ab $date wieder; frühere Namen bleiben wählbar.';
  }

  @override
  String get anonymousProfileContentHiddenOwn =>
      'Beiträge sind auf diesem Profil ausgeblendet';

  @override
  String get anonymousProfileContentHiddenOwnDescription =>
      'Niemand, auch du nicht, sieht hier die Beitragsliste. Themen und Antworten erscheinen weiterhin dort, wo du sie gepostet hast.';

  @override
  String get anonymousProfileOwnerHint =>
      'Das ist deine anonyme Identität. Andere sehen nur Name, Avatar und öffentliche Beiträge – nie dein Hauptkonto.';

  @override
  String get anonymousProfileMemberHint =>
      'Dieses Mitglied schreibt anonym. Das Hauptkonto wird nicht angezeigt.';

  @override
  String get anonymousProfileGuestHint =>
      'Anonyme Identität eines Forummitglieds. Das Hauptkonto bleibt privat.';

  @override
  String get anonymousActiveLabel => 'Anonyme Identität nutzen';

  @override
  String get anonymousDisabledHint =>
      'Solange sie aus ist, kannst du damit nicht posten. Bestehende Beiträge bleiben.';

  @override
  String get anonymousStatusRestricted =>
      'Von einem Admin eingeschränkt – du kannst damit gerade nicht posten';

  @override
  String get anonymousStatusDisabled =>
      'Deaktiviert – du kannst damit gerade nicht posten';

  @override
  String get anonymousLinkabilityHint =>
      'Alles, was du damit postest, landet auf einem Profil und kann verknüpft werden. Auch der Inhalt kann verraten, wer du bist.';

  @override
  String get anonymousViewProfile => 'Anonymes Profil ansehen';

  @override
  String get profilePrivacyTitle => 'Profilsichtbarkeit';

  @override
  String get profilePrivacyDescription =>
      'Lege fest, wer welche Teile deines Profils sehen kann.';

  @override
  String get profilePrivacyScope =>
      'Das ändert nur, was dein Profil anzeigt. Deine Themen und Antworten erscheinen weiterhin in Kategorien, in der Suche und in den ursprünglichen Diskussionen, und Zahlen wie Follower bleiben sichtbar.';

  @override
  String get profilePrivacyViewProfile => 'Mein Profil ansehen';

  @override
  String get profilePrivacyTopics => 'Beiträge';

  @override
  String get profilePrivacyTopicsDescription =>
      'Deine veröffentlichten Beiträge';

  @override
  String get profilePrivacyActivity => 'Aktivität';

  @override
  String get profilePrivacyActivityDescription =>
      'Antworten und andere Aktivitäten. Beiträge, Likes und Follows darin folgen zusätzlich ihren eigenen Einstellungen';

  @override
  String get profilePrivacyLikes => 'Gelikte Beiträge';

  @override
  String get profilePrivacyLikesDescription => 'Beiträge, die dir gefallen';

  @override
  String get profilePrivacyFollowing => 'Liste „Folgt“';

  @override
  String get profilePrivacyFollowingDescription => 'Personen, denen du folgst';

  @override
  String get profilePrivacyFollowers => 'Follower-Liste';

  @override
  String get profilePrivacyFollowersDescription => 'Personen, die dir folgen';

  @override
  String get profilePrivacyBookmarksDescription =>
      'Deine gespeicherten Beiträge. Immer nur für dich sichtbar';

  @override
  String get profilePrivacyEveryone => 'Alle';

  @override
  String get profilePrivacyMembers => 'Angemeldete Mitglieder';

  @override
  String get profilePrivacyFollowersOnly => 'Deine Follower';

  @override
  String get profilePrivacyMutual => 'Gegenseitige Follows';

  @override
  String get profilePrivacySelf => 'Nur du';

  @override
  String profilePrivacyAudienceTitle(String section) {
    return 'Wer $section sehen kann';
  }

  @override
  String get profilePrivacyLoadFailed =>
      'Profilsichtbarkeit konnte nicht geladen werden.';

  @override
  String get profilePrivacySaved => 'Sichtbarkeit in deinem Konto gespeichert';

  @override
  String get profilePrivacySaveFailed =>
      'Speichern fehlgeschlagen. Deine Einstellung bleibt unverändert. Prüfe deine Verbindung und versuche es erneut.';

  @override
  String get profilePrivacyWidenTitle => 'Für mehr Personen sichtbar machen?';

  @override
  String profilePrivacyWidenDescription(String section, String audience) {
    return '„$section“ wird für „$audience“ sichtbar, einschließlich allem, was während der Ausblendung entstanden ist.';
  }

  @override
  String get profilePrivacyWidenConfirm => 'Sichtbarkeit erweitern';

  @override
  String get profileHiddenTitle => 'Dieser Bereich ist nicht öffentlich';

  @override
  String profileHiddenPrivate(String name) {
    return '$name zeigt diesen Bereich nicht im Profil.';
  }

  @override
  String profileHiddenSignin(String name) {
    return '$name zeigt diesen Bereich nur angemeldeten Mitgliedern.';
  }

  @override
  String profileHiddenFollowers(String name) {
    return '$name zeigt diesen Bereich nur Followern. Folge, um ihn zu sehen.';
  }

  @override
  String profileHiddenFollowersGuest(String name) {
    return '$name zeigt diesen Bereich nur Followern. Melde dich an und folge, um ihn zu sehen.';
  }

  @override
  String profileHiddenMutual(String name) {
    return '$name zeigt diesen Bereich nur gegenseitigen Follows.';
  }

  @override
  String get profileHiddenSignIn => 'Anmelden';

  @override
  String get profileOwnerMembers =>
      'Nur angemeldete Mitglieder können das sehen.';

  @override
  String get profileOwnerFollowers => 'Nur deine Follower können das sehen.';

  @override
  String get profileOwnerMutual => 'Nur gegenseitige Follows können das sehen.';

  @override
  String get profileOwnerSelf => 'Nur du kannst das sehen.';

  @override
  String get notificationsMentions => 'Erwähnungen';

  @override
  String get notificationsReplies => 'Antworten';

  @override
  String get notificationsLikes => 'Likes';

  @override
  String get notificationsFollowing => 'Abonniert';

  @override
  String get notificationsSystem => 'System';

  @override
  String get pushChat => 'Direktnachrichten';

  @override
  String get pushMentionsAndReplies => 'Erwähnungen und Antworten';

  @override
  String get pushActivity => 'Likes';

  @override
  String get pushFollowing => 'Abonnierte Aktivitäten';

  @override
  String get pushSystem => 'System und Moderation';

  @override
  String notificationMentionTopic(String actor, String topic) {
    return '$actor hat dich in „$topic“ erwähnt';
  }

  @override
  String notificationCommentTopic(String actor, String topic) {
    return '$actor hat „$topic“ kommentiert';
  }

  @override
  String notificationTopicPostTopic(String actor, String topic) {
    return '$actor hat im abonnierten Thema „$topic“ geantwortet';
  }

  @override
  String notificationWikiTopic(String topic) {
    return '„$topic“ wurde aktualisiert';
  }

  @override
  String get authPasskey => 'Mit Passkey anmelden';

  @override
  String get authPasskeyUnavailable =>
      'Passkeys sind auf diesem Gerät nicht verfügbar.';

  @override
  String get authPasskeyAvailabilityFailed =>
      'Die Verfügbarkeit von Passkeys konnte nicht geprüft werden. Versuche es erneut oder melde dich mit deinem Passwort an.';

  @override
  String get authPasskeyFailed =>
      'Passkey-Anmeldung fehlgeschlagen. Versuche es erneut oder melde dich mit deinem Passwort an.';

  @override
  String get authPasskeyCancelled =>
      'Kein Passkey ausgewählt oder verfügbar. Versuche es erneut oder melde dich mit deinem Passwort an.';

  @override
  String get settingsPasskeyTitle => 'Passkeys';

  @override
  String get settingsPasskeyManage => 'Passkeys verwalten';

  @override
  String get settingsPasskeyDescription =>
      'Melde dich ohne Passwort mit einem Passkey auf deinem Gerät an. Die Passkey-Anmeldung funktioniert auch bei aktivierter Zwei-Faktor-Authentifizierung.';

  @override
  String get settingsPasskeyReauthHint =>
      'Zum Hinzufügen, Umbenennen oder Entfernen eines Passkeys brauchst du dein Passwort und bei aktivierter Zwei-Faktor-Authentifizierung einen aktuellen Code.';

  @override
  String get settingsPasskeyName => 'Passkey-Name';

  @override
  String get settingsPasskeyPassword => 'Anmeldepasswort';

  @override
  String get settingsPasskeyAdd => 'Passkey hinzufügen';

  @override
  String get settingsPasskeyAddedAt => 'Hinzugefügt';

  @override
  String get settingsPasskeyLastUsed => 'Zuletzt verwendet';

  @override
  String get settingsPasskeyNeverUsed => 'Noch nicht verwendet';

  @override
  String get settingsPasskeySyncCapable => 'Synchronisierbar';

  @override
  String get settingsPasskeyDeviceBound => 'Gerätegebunden';

  @override
  String get settingsPasskeyBackedUp => 'Synchronisiert';

  @override
  String get settingsPasskeyRevokedHint =>
      'Das Entfernen bei YourTJ löscht den Passkey nicht aus deinem Passwortmanager.';

  @override
  String get settingsPasskeyRename => 'Umbenennen';

  @override
  String get settingsPasskeyRevoke => 'Entfernen';

  @override
  String get settingsPasskeyAdded => 'Passkey hinzugefügt';

  @override
  String get settingsPasskeyRevoked => 'Passkey entfernt';

  @override
  String get settingsPasskeyEmpty => 'Es sind keine Passkeys registriert.';

  @override
  String get settingsPasskeyUnavailable =>
      'Passkeys sind auf diesem Server nicht aktiviert.';

  @override
  String get previewUpdateInstructions =>
      'Entwicklungsbuilds folgen dev automatisch. Neue Builds sind über die Dev-Verteilung oder interne Tests verfügbar.';

  @override
  String get previewStale =>
      'Ein neuerer Entwicklungsbuild ist verfügbar. Sieh in der Dev-Verteilung nach.';

  @override
  String get previewStatusUnknown =>
      'Der Dev-Verteilungsstatus ist nicht erreichbar. Du kannst diesen Build weiter verwenden.';

  @override
  String get previewCurrentLabel => 'Aktuell';

  @override
  String get previewBuildingLabel => 'Im Aufbau';

  @override
  String get previewStaleLabel => 'Update bereit';

  @override
  String get previewUnknownLabel => 'Status unbekannt';

  @override
  String get previewStatusLink => 'Dev-Builds';

  @override
  String get timetableOptions => 'Stundenplan-Optionen';

  @override
  String get timetableWeekPicker => 'Woche wählen';

  @override
  String timetableDateRange(String start, String end) {
    return '$start – $end';
  }

  @override
  String timetableUpdatedAt(String time) {
    return 'Aktualisiert $time';
  }

  @override
  String get timetableShowingSnapshot => 'Gespeicherte Kopie';

  @override
  String get timetablePartlyUpdated => 'Teilweise aktualisiert';

  @override
  String get timetableMayBeOutdated => 'Evtl. veraltet';

  @override
  String get timetableFocusDay => 'Diesen Tag hervorheben';

  @override
  String get timetableUnfocusDay => 'Ganze Woche anzeigen';

  @override
  String get timetableAddBlockHere => 'Hier einen Block hinzufügen';

  @override
  String get timetableOtherWeek => 'Andere Woche';

  @override
  String get timetableBlock => 'Eigener Block';

  @override
  String get timetableInProgress => 'Läuft gerade';

  @override
  String get timetableEmptyWeek =>
      'Diese Woche keine Kurse. Tippe auf eine leere Zelle, um einen Block hinzuzufügen.';

  @override
  String get timetableDayFree =>
      'Nichts geplant. Tippe auf eine leere Zelle, um einen Block hinzuzufügen.';

  @override
  String get timetableGestureTip =>
      'Tippe auf einen Wochentag, um ihn hervorzuheben. Tippe auf eine leere Zelle, um einen Block hinzuzufügen, oder halte gedrückt und ziehe über mehrere Stunden.';

  @override
  String get timetableDisplay => 'Anzeige';

  @override
  String get settingsDisplay => 'Anzeige';

  @override
  String get timetableAlwaysShowWeekend => 'Wochenenden immer anzeigen';

  @override
  String get timetableAlwaysShowWeekendHint =>
      'Wenn aus, werden Wochenenden ohne Termine ausgeblendet.';

  @override
  String get timetableShowOtherWeeks => 'Kurse anderer Wochen anzeigen';

  @override
  String get timetableShowOtherWeeksHint =>
      'Sie erscheinen blass in freien Zellen.';

  @override
  String get timetableShowSectionTimes => 'Unterrichtszeiten anzeigen';

  @override
  String get timetableFocusToday => 'Beim Öffnen heute hervorheben';

  @override
  String get timetableMemos => 'Blöcke und Notizen';

  @override
  String get timetableNoMemos =>
      'Noch keine Blöcke oder Notizen. Füge Blöcke für Treffen, Lernzeit oder Erinnerungen hinzu.';

  @override
  String get timetableAddBlock => 'Block hinzufügen';

  @override
  String get timetableEditBlock => 'Block bearbeiten';

  @override
  String get timetableBlockTitle => 'Titel';

  @override
  String get timetableBlockTitleHint => 'Vereinstreffen';

  @override
  String get timetableBlockPlace => 'Ort';

  @override
  String get timetableBlockPlaceHint => 'Bibliothek, 3. OG';

  @override
  String get timetableBlockNote => 'Notiz';

  @override
  String get timetableBlockDays => 'Tage';

  @override
  String get timetableBlockStart => 'Erste Stunde';

  @override
  String get timetableBlockEnd => 'Letzte Stunde';

  @override
  String timetableWeeksOnly(int week) {
    return 'Nur Woche $week';
  }

  @override
  String get timetableWeeksEvery => 'Jede Woche';

  @override
  String get timetableWeeksOdd => 'Ungerade Wochen';

  @override
  String get timetableWeeksEven => 'Gerade Wochen';

  @override
  String get timetableBlockColor => 'Farbe';

  @override
  String timetableColorN(int number) {
    return 'Farbe $number';
  }

  @override
  String get timetableSaveBlock => 'Speichern';

  @override
  String get timetableDeleteBlock => 'Block löschen';

  @override
  String get timetableDeleteNote => 'Notiz löschen';

  @override
  String timetableCredits(String credits) {
    return '$credits Credits';
  }

  @override
  String get timetableCourseNote => 'Notiz für jede Woche';

  @override
  String get timetableCourseNoteHint => 'Taschenrechner mitbringen';

  @override
  String timetableWeekNote(int week) {
    return 'Notiz für Woche $week';
  }

  @override
  String get timetableWeekNoteHint => 'Test, Abgabe';

  @override
  String get timetableNotesLocal => 'Notizen bleiben auf diesem Gerät.';

  @override
  String get timetableNotesSaved => 'Auf diesem Gerät gespeichert.';

  @override
  String get timetableNotesUnsaved =>
      'Speichern auf diesem Gerät nicht möglich. Bearbeite die Notiz, um es erneut zu versuchen.';

  @override
  String get timetableWidgets => 'Homescreen-Widgets';

  @override
  String get timetableWidgetNext => 'Nächster Kurs';

  @override
  String get timetableWidgetNextHint => 'Der nächste Kurs mit Zeit und Raum';

  @override
  String get timetableWidgetToday => 'Kurse heute';

  @override
  String get timetableWidgetTodayHint => 'Alle heutigen Kurse in einer Liste';

  @override
  String get timetableWidgetTimeline => 'Kurs-Zeitleiste';

  @override
  String get timetableWidgetTimelineHint =>
      'Heutige Kurse auf einer Zeitleiste';

  @override
  String get timetableWidgetAdd => 'Hinzufügen';

  @override
  String timetableWidgetAddNamed(String name) {
    return 'Widget „$name“ hinzufügen';
  }

  @override
  String get timetableWidgetRequested =>
      'Bestätige im Systemdialog, um das Widget abzulegen.';

  @override
  String get timetableWidgetManual =>
      'Um ein Widget hinzuzufügen, halte eine leere Stelle des Startbildschirms gedrückt, öffne „Widgets“ und wähle YourTJ.';

  @override
  String get timetableWidgetIosSteps =>
      'Um ein Widget hinzuzufügen, halte eine leere Stelle des Home-Bildschirms gedrückt, tippe auf +, suche nach YourTJ und wähle eine Größe.';

  @override
  String get timetableCalendarSection => 'Kurskalender';

  @override
  String get timetableMore => 'Mehr';

  @override
  String get timetableMemosNone => 'Noch keine Blöcke oder Notizen';

  @override
  String timetableMemoSummary(int blocks, int notes) {
    String _temp0 = intl.Intl.pluralLogic(
      blocks,
      locale: localeName,
      other: '$blocks Blöcke',
      one: '1 Block',
    );
    String _temp1 = intl.Intl.pluralLogic(
      notes,
      locale: localeName,
      other: '$notes Notizen',
      one: '1 Notiz',
    );
    return '$_temp0 · $_temp1';
  }

  @override
  String get timetableMemosIntro =>
      'Blöcke und Notizen bleiben auf diesem Gerät. Tippe auf einen Kurs, um eine Notiz hinzuzufügen.';

  @override
  String get timetableBlocksHeading => 'Blöcke';

  @override
  String get timetableNotesHeading => 'Kursnotizen';

  @override
  String get timetableWidgetsHint =>
      'Lege den nächsten Kurs oder die heutigen Kurse auf den Startbildschirm.';

  @override
  String get timetableExportHint =>
      'Als .ics-Datei für deine Kalender-App speichern.';

  @override
  String get timetableBlockWhen => 'Wann';

  @override
  String get timetableAddNote => 'Notiz hinzufügen';

  @override
  String timetableWeeksRange(String range) {
    return 'Wochen $range';
  }

  @override
  String get timetableListSeparator => ', ';

  @override
  String get timetableConfirmDelete => 'Zum Löschen erneut tippen';

  @override
  String get profileMutualFollowing => 'Gegenseitig';

  @override
  String get homeFeedSwitchToList => 'Als Liste anzeigen';

  @override
  String get homeFeedSwitchToCard => 'Als Karten anzeigen';

  @override
  String get profileStreamManage => 'Verwalten';

  @override
  String get searchFilterInCatalog => 'Im Kurskatalog filtern';

  @override
  String get profileEditAddCover => 'Titelbild hinzufügen';

  @override
  String get profileEditAddSocialLinks => 'Soziale Links hinzufügen';

  @override
  String get profileEditAddWebsite => 'Website hinzufügen';

  @override
  String get profileEditBasics => 'Grundinformationen';

  @override
  String get profileEditBioHint => 'Erzähle etwas über dich';

  @override
  String get profileEditChangeAvatar => 'Profilbild ändern';

  @override
  String get profileEditChangeCover => 'Titelbild ändern';

  @override
  String get profileEditDisplay => 'Darstellung';

  @override
  String get profileEditDone => 'Fertig';

  @override
  String get profileEditFromPhotos => 'Aus Fotos auswählen';

  @override
  String get profileEditLinks => 'Links';

  @override
  String get profileEditNicknameHint => 'Dein Anzeigename';

  @override
  String get profileEditSignatureHint => 'Kurze Signatur hinzufügen';

  @override
  String get profileEditSocialHint => 'Benutzername oder HTTPS-Link';

  @override
  String get profileEditTakePhoto => 'Foto aufnehmen';

  @override
  String get profileEditWebsiteUrl => 'Website-URL';

  @override
  String get profileLanguageHint =>
      'Sprache deines öffentlichen Profils, unabhängig von der App-Sprache.';

  @override
  String profileEditBadgeSummary(String name, int count) {
    return 'Getragen: $name · $count angezeigt';
  }

  @override
  String get contentMineTitle => 'Meine Inhalte';

  @override
  String get settingsManageBadges => 'Abzeichen verwalten';

  @override
  String get campusSettings => 'Campus-Einstellungen';

  @override
  String get scheduleStatusHelp => 'Planstatus und Hilfe';

  @override
  String get courseAddToPlanner => 'Zum Kursplaner hinzufügen';

  @override
  String get coursePlannerSelectTerm =>
      'Vor der Bestätigung dasselbe Semester und dein Fach wählen. Bestehende Pläne bleiben unverändert.';

  @override
  String get coursePlannerUnavailable =>
      'Dieser Kurs ist im Semester nicht verfügbar. Wähle ein anderes Angebot in den Kursdetails.';

  @override
  String get coursePlannerCalendarsFailed =>
      'Fehler beim Laden der Semesterliste. Prüfe deine Netzwerkverbindung und versuche es erneut.';

  @override
  String get authCheckEmailVerification => 'E-Mail-Bestätigung prüfen';

  @override
  String get authWriteRecoveryHint =>
      'Eingaben bleiben erhalten. Kehre nach der Bestätigung zurück und fahre manuell fort.';

  @override
  String get activationStatusRefresh => 'Status aktualisieren';

  @override
  String scheduleSearchNoMatch(String query) {
    return 'Keine Kursnamen passen zu „$query“';
  }

  @override
  String get scheduleNoOptional =>
      'Keine Wahlkurse für dieses Semester zurückgegeben';

  @override
  String get scheduleMajorSearchHint => 'Studiengang oder Code suchen';

  @override
  String get chatMessagePolicyLabel => 'Wer darf ein Gespräch beginnen';

  @override
  String get activationStatusMailUnavailable =>
      'E-Mail-Dienst nicht verfügbar. Später aktualisieren.';

  @override
  String get activationStatusMissingEmail =>
      'Zuerst in den Kontoeinstellungen eine E-Mail hinzufügen';

  @override
  String get chatMessagePolicyTitle => 'Private Nachrichten';

  @override
  String get campusTimetableNotConnected =>
      'Tongji-Identität noch nicht verbunden';

  @override
  String scheduleSearchScope(String term) {
    return 'Kursnamen suchen in $term';
  }

  @override
  String get scheduleConfigureScope => 'Kursbereich festlegen';

  @override
  String get chatMessagePolicySaved =>
      'Nachrichtenberechtigungen im Konto gespeichert';

  @override
  String scheduleChangeMajorBody(
    int planCount,
    int courseCount,
    int eventCount,
  ) {
    return 'Beim Ändern werden $planCount Pläne mit $courseCount Kursen und $eventCount eigenen Terminen geleert. Abbrechen behält die bisherige Konfiguration und alle Pläne.';
  }

  @override
  String get activationStatusDailyLimit =>
      'Tageslimit erreicht. Morgen erneut versuchen.';

  @override
  String get activationStatusDisabled =>
      'E-Mail-Bestätigung ist derzeit deaktiviert';

  @override
  String get authVerificationPendingHint =>
      'Nutze den Link in deinem Postfach und aktualisiere diese Seite. Kommt keine Nachricht an, fordere sie erneut an oder ändere die Adresse. Einige Aktionen bleiben bis zur Bestätigung gesperrt.';

  @override
  String get scheduleChangeMajorUpdated =>
      'Die Pläne wurden geändert. Bitte wähle den Studiengang erneut.';

  @override
  String activationStatusCooldown(int seconds) {
    return 'In $seconds Sekunden erneut senden';
  }

  @override
  String get authVerificationPending => 'E-Mail-Bestätigung ausstehend';

  @override
  String get activationStatusFrozen =>
      'Dieses Konto kann keine E-Mail erneut senden';

  @override
  String get authRegistrationUnavailable =>
      'Registrierung ist derzeit nicht verfügbar. Bitte später erneut versuchen.';

  @override
  String get imageViewerThumbnails => 'Bildminiaturen';

  @override
  String activationStatusTarget(String email) {
    return 'Empfänger: $email';
  }

  @override
  String activationStatusRemaining(int count, int limit) {
    return 'Heute verbleibend: $count / $limit';
  }

  @override
  String get chatMessagePolicyNobody => 'Keine neuen Gespräche';

  @override
  String scheduleCourseScope(String scope) {
    return 'Aktueller Bereich: $scope';
  }

  @override
  String get activationStatusVerified =>
      'E-Mail bestätigt. Erneutes Senden ist nicht nötig.';

  @override
  String get authCheckSignupAvailability => 'Registrierung erneut prüfen';

  @override
  String scheduleSetupMissing(String fields) {
    return 'Wähle $fields, bevor du Kurse oder Lehrveranstaltungen suchst.';
  }

  @override
  String get imageViewerOriginalSize => 'Originalgröße';

  @override
  String get imageViewerFitPreview => 'Vorschau einpassen';

  @override
  String get scheduleChangeMajorConfirm => 'Ändern und leeren';

  @override
  String get campusTimetableConnectBody =>
      'Verbinde deine Tongji-Identität, um hier deinen persönlichen Hochschulstundenplan zu sehen. Kurskatalog und Stundenplaner kannst du auch ohne Verbindung nutzen.';

  @override
  String get chatMessagePolicyHint =>
      'Gespräche mit vorhandenen Nachrichten können fortgesetzt werden; leere Gespräche zählen nicht. Sperren haben Vorrang, auch für Bots.';

  @override
  String get scheduleSearchReady => 'Gib einen Kursnamen ein';

  @override
  String get scheduleNoCompulsory =>
      'Keine Pflichtkurse für diesen Bereich zurückgegeben';

  @override
  String get scheduleMajorNoMatch => 'Keine passenden Studiengänge';

  @override
  String get scheduleChangeMajorTitle => 'Studiengang ändern und Pläne leeren?';

  @override
  String get scheduleEmptyCourseHint =>
      'Ändere den Kursbereich oder suche nach Kursnamen.';

  @override
  String get scheduleSetupTitle => 'Zuerst den Kursbereich festlegen';

  @override
  String get scheduleConfigChangeTitle => 'Planung ändern?';

  @override
  String scheduleConfigChangeBody(
    int planCount,
    int courseCount,
    int eventCount,
  ) {
    return 'Kurse und eigene Termine werden aus allen Plänen entfernt. $planCount Pläne enthalten $courseCount Kurse und $eventCount Termine. Die Plannamen bleiben erhalten.';
  }

  @override
  String scheduleConfigChangePlan(
    String name,
    int courseCount,
    int eventCount,
  ) {
    return '$name: $courseCount Kurse, $eventCount Termine';
  }

  @override
  String get scheduleConfigChangeSync =>
      'Bei bereits synchronisierten Plänen wird das Leeren auch auf andere Geräte übertragen.';

  @override
  String get scheduleConfigChangeConfirm => 'Leeren und wechseln';

  @override
  String get scheduleConfigChangeUpdated =>
      'Die Pläne wurden geändert. Bitte erneut auswählen und die Auswirkungen prüfen.';

  @override
  String get unreadStyleTitle => 'Ungelesen-Anzeige';

  @override
  String get unreadStyleNumbers => 'Anzahl anzeigen';

  @override
  String get unreadStyleHint =>
      'Ausgeschaltet erscheinen nur Punkte. Die Einstellung gilt für dieses Konto im Web und in der App. Lesestatus und Push-Mitteilungen bleiben gleich.';

  @override
  String get unreadStyleSaving => 'Anzeige wird gespeichert…';

  @override
  String get previewBuildPending =>
      'Ein neuer Dev-Build wird erstellt. Dies ist noch der neueste verfügbare Build für diese Plattform.';

  @override
  String get unreadBadgeCategoriesTitle =>
      'Kategorien für Benachrichtigungsabzeichen';

  @override
  String get unreadBadgeCategoriesHint =>
      'Nur ausgewählte Kategorien zählen zum Abzeichen. Antworten mit direkter @-Erwähnung zählen als Erwähnungen. Lesestatus, Push-Mitteilungen und Abzeichen privater Nachrichten bleiben unverändert.';

  @override
  String get settingsCommentView => 'Kommentaransicht';

  @override
  String get settingsCommentViewTreeDesc =>
      'Antworten unter jedem Kommentar gruppieren';

  @override
  String get settingsCommentViewFlatDesc =>
      'Antworten chronologisch mit Zitat anzeigen';

  @override
  String get commentViewTree => 'Baum';

  @override
  String get commentViewFlat => 'Flach';

  @override
  String get commentAuthorOp => 'Autor';

  @override
  String commentTreeReplyTo(String name) {
    return 'Antwort an $name';
  }

  @override
  String commentTreeExpandReplies(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count Antworten anzeigen',
      one: '1 Antwort anzeigen',
    );
    return '$_temp0';
  }

  @override
  String get commentTreeCollapseReplies => 'Einklappen';

  @override
  String get settingsLiquidGlassLayoutTitle => 'Liquid Glass & Großbild-Layout';

  @override
  String get settingsGlassClarityTitle => 'Glasklarheit';

  @override
  String get settingsGlassClarityClear => 'Klar';

  @override
  String get settingsGlassClarityBalanced => 'Standard';

  @override
  String get settingsGlassClarityFrosted => 'Matt';

  @override
  String get settingsGlassClarityOff => 'Aus';

  @override
  String get settingsGlassClarityClearDesc =>
      'Hohe Transparenz mit voller Kantenbrechung für klare Tiefe.';

  @override
  String get settingsGlassClarityBalancedDesc =>
      'Empfohlener Standard für ausgewogene Tiefe und Lesbarkeit.';

  @override
  String get settingsGlassClarityFrostedDesc =>
      'Stärkere Streuung ohne Brechung für fokussiertes Lesen und weniger Stromverbrauch.';

  @override
  String get settingsGlassClarityOffDesc =>
      'Deaktiviert Echtzeit-Unschärfe und nutzt kontrastreiche Vollflächen.';

  @override
  String settingsGlassTierLabel(String tier) {
    return 'Aktive Optikstufe: $tier';
  }

  @override
  String get settingsGlassTierADesc => 'Tier A · Volle optische Brechung';

  @override
  String get settingsGlassTierBDesc => 'Tier B · Feiner optischer Frost';

  @override
  String get settingsGlassTierCDesc => 'Tier C · Kontrastreiche Vollfläche';

  @override
  String settingsGlassSystemOverrideNotice(String reasons) {
    return 'Systemsteuerung aktiv ($reasons). Der Glaseffekt wird automatisch angepasst.';
  }

  @override
  String get settingsGlassOverrideTransparency => 'Transparenz reduzieren';

  @override
  String get settingsGlassOverrideHighContrast => 'Kontrast erhöhen';

  @override
  String get settingsGlassOverrideLowPower => 'Stromsparmodus';

  @override
  String get settingsGlassOverrideThermal => 'Wärmeschutz';

  @override
  String get settingsGlassOverrideAssistive => 'Bedienungshilfe';

  @override
  String get settingsRailEdgeTitle => 'Position der Seitenleiste';

  @override
  String get settingsRailEdgeAuto => 'Automatisch';

  @override
  String get settingsRailEdgeTrailing => 'Rechts';

  @override
  String get settingsRailEdgeLeading => 'Links';

  @override
  String get settingsRailEdgeDesc =>
      'Wähle die Kante der vertikalen Daumenleiste auf aufgeklappten Displays. „Links“ erleichtert die Bedienung mit der linken Hand; „Automatisch“ spiegelt im Split View.';

  @override
  String get settingsGlassPreviewBadge => 'Live-Vorschau';

  @override
  String get settingsPasskeyBiometricHint =>
      'Bestätige bei der Systemabfrage mit Touch ID (einschließlich Seitentaste), Face ID oder deinem Gerätecode.';

  @override
  String get topicRepost => 'Reposten';

  @override
  String get topicUndoRepost => 'Repost rückgängig machen';

  @override
  String get topicQuote => 'Zitieren';

  @override
  String get topicReposted => 'Repostet';

  @override
  String get topicRepostedByYou => 'Du hast repostet';

  @override
  String topicRepostedBy(String name) {
    return '$name hat repostet';
  }

  @override
  String get topicQuoteUnavailable => 'Dieser Beitrag ist nicht verfügbar';

  @override
  String get topicQuoteRemove => 'Zitat entfernen';

  @override
  String get profileReposts => 'Reposts';

  @override
  String get profileEmptyReposts => 'Noch keine Reposts';

  @override
  String notificationRepost(String actor) {
    return '$actor hat deinen Beitrag repostet';
  }

  @override
  String notificationRepostTopic(String actor, String topic) {
    return '$actor hat „$topic“ repostet';
  }

  @override
  String notificationQuote(String actor) {
    return '$actor hat deinen Beitrag zitiert';
  }

  @override
  String notificationQuoteTopic(String actor, String topic) {
    return '$actor hat „$topic“ zitiert';
  }
}
