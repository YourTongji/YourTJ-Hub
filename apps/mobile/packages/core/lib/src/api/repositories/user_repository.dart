import '../../gen/decoration.dart';
import '../../gen/rewards.dart';
import '../../gen/auth.dart';
import '../../gen/user.dart';
import '../gf_api_client.dart';

/// 用户资料、会话、TOTP、徽章接口。
class UserRepository {
  UserRepository(this._client);

  final GfApiClient _client;

  Future<RewardWallet> getRewards() => _client.get<RewardWallet>(
    '/api/user/rewards',
    parser: (json) => RewardWallet.fromJson(json as Map<String, dynamic>),
  );

  Future<RewardReceipt> _rewardAction(String path, Map<String, dynamic> body) =>
      _client.post<RewardReceipt>(
        path,
        body: body,
        parser: (json) => RewardReceipt.fromJson(json as Map<String, dynamic>),
      );

  Future<RewardReceipt> rewardActivity() =>
      _rewardAction('/api/user/rewards/activity', const {});

  Future<RewardReceipt> orderFrame(String sku, String requestId) =>
      _rewardAction('/api/user/rewards/order', {
        'sku': sku,
        'requestId': requestId,
      });

  Future<RewardReceipt> heatTopic(int topicId, int amount, String requestId) =>
      _rewardAction('/api/forum/topics/heat', {
        'topicId': topicId,
        'amount': amount,
        'requestId': requestId,
      });

  Future<DecorationState> getDecorations() => _client.get<DecorationState>(
    '/api/user/decorations',
    parser: (json) => DecorationState.fromJson(json as Map<String, dynamic>),
  );
  Future<DecorationState> equipDecorations({
    required String avatarFrame,
    required String nicknameStyle,
  }) => _client.post<DecorationState>(
    '/api/user/decorations/equip',
    body: {'avatarFrame': avatarFrame, 'nicknameStyle': nicknameStyle},
    parser: (json) => DecorationState.fromJson(json as Map<String, dynamic>),
  );

  Future<UserBlocksPayload> getUserBlocks() => _client.get<UserBlocksPayload>(
    '/api/user-blocks',
    parser: (json) => UserBlocksPayload.fromJson(json as Map<String, dynamic>),
  );
  Future<void> setUserBlock(int targetUserId, bool blocked) async {
    await _client.post<bool>(
      '/api/user-block',
      body: {'targetUserId': targetUserId, 'blocked': blocked},
    );
  }

  /// Profile privacy (issue #1124). The owner-only settings decide what the
  /// profile page returns to everyone else.
  Future<UserPrivacySettingsPayload> getPrivacySettings() =>
      _client.get<UserPrivacySettingsPayload>(
        '/api/user/privacy-settings',
        parser: (json) =>
            UserPrivacySettingsPayload.fromJson(json as Map<String, dynamic>),
      );

  /// Saves one section's audience and returns the confirmed settings.
  Future<UserPrivacySettingsPayload> updatePrivacySetting(
    String section,
    String audience,
  ) => _client.patch<UserPrivacySettingsPayload>(
    '/api/user/privacy-settings',
    body: {section: audience},
    parser: (json) =>
        UserPrivacySettingsPayload.fromJson(json as Map<String, dynamic>),
  );

  Future<PrivateNotesPayload> getPrivateNotes() =>
      _client.get<PrivateNotesPayload>(
        '/api/user-notes',
        parser: (json) =>
            PrivateNotesPayload.fromJson(json as Map<String, dynamic>),
      );
  Future<void> setPrivateNote(int targetUserId, String note) async {
    await _client.post<bool>(
      '/api/user-note',
      body: {'targetUserId': targetUserId, 'note': note},
    );
  }

  Future<UserCardPayload> getUserCard(int userId) {
    return _client.get<UserCardPayload>(
      '/api/user-card',
      queryParameters: {'userId': userId},
      parser: (json) => UserCardPayload.fromJson(json as Map<String, dynamic>),
    );
  }

  /// 资料接口全字段覆盖；website 在这里是个人网站，必须与社交链接一起保留。
  Future<bool> saveUserInfo({
    required String nickname,
    required String bio,
    required String signature,
    required String websiteName,
    required String website,
    String? locale,
    required Map<String, ExternalLinkPayload> externalInformation,
  }) async {
    await _client.post<Object?>(
      '/api/set-user-info',
      body: {
        'nickname': nickname,
        'bio': bio,
        'signature': signature,
        'websiteName': websiteName,
        'website': website,
        if (locale != null && locale.isNotEmpty) 'locale': locale,
        'externalInformation': externalInformation.map(
          (key, value) => MapEntry(key, {'link': value.link}),
        ),
      },
    );
    return true;
  }

  /// 修改绑定邮箱(后端 set-user-email 需登录密码 re-auth,改后需重新验证)。
  Future<bool> setUserEmail(String email, String password) async {
    await _client.post<Object?>(
      '/api/set-user-email',
      body: {'email': email, 'password': password},
    );
    return true;
  }

  Future<void> saveUserName(String username) async {
    await _client.post<Object?>(
      '/api/set-user-name',
      body: {'username': username},
    );
  }

  Future<bool> saveUserProfileCover(String profileCoverUrl) async {
    await _client.post<Object?>(
      '/api/set-user-profile-cover',
      body: {'profileCoverUrl': profileCoverUrl},
    );
    return true;
  }

  Future<bool> savePresetAvatar(String avatarUrl) async {
    await _client.post<Object?>(
      '/api/set-preset-avatar',
      body: {'avatarUrl': avatarUrl},
    );
    return true;
  }

  Future<bool> displayBadges(List<String> badgeCodes) async {
    await _client.post<Object?>(
      '/api/display-badges',
      body: {'badgeCodes': badgeCodes},
    );
    return true;
  }

  Future<bool> wearBadge(String badgeCode) async {
    await _client.post<Object?>(
      '/api/wear-badge',
      body: {'badgeCode': badgeCode},
    );
    return true;
  }

  Future<bool> changePassword({
    required String oldPassword,
    required String newPassword,
  }) async {
    await _client.post<Object?>(
      '/api/change-password',
      body: {'oldPassword': oldPassword, 'newPassword': newPassword},
    );
    return true;
  }

  Future<List<UserSessionPayload>> listSessions() {
    return _client.get<List<UserSessionPayload>>(
      '/api/user/sessions',
      parser: (json) => (json as List<dynamic>)
          .map((e) => UserSessionPayload.fromJson(e as Map<String, dynamic>))
          .toList(),
    );
  }

  Future<bool> revokeSession(int id) async {
    await _client.post<Object?>('/api/user/sessions/revoke', body: {'id': id});
    return true;
  }

  Future<bool> revokeAllSessions() async {
    await _client.post<Object?>('/api/user/sessions/revoke-all');
    return true;
  }

  Future<TotpSetupPayload> getTotpSetup({required String password}) {
    return _client.post<TotpSetupPayload>(
      '/api/user/totp/setup',
      body: {'password': password},
      parser: (json) => TotpSetupPayload.fromJson(json as Map<String, dynamic>),
    );
  }

  Future<TotpEnablePayload> enableTotp({required String code}) {
    return _client.post<TotpEnablePayload>(
      '/api/user/totp/enable',
      body: {'code': code},
      parser: (json) =>
          TotpEnablePayload.fromJson(json as Map<String, dynamic>),
    );
  }

  Future<bool> disableTotp({required String code}) async {
    await _client.post<Object?>('/api/user/totp/disable', body: {'code': code});
    return true;
  }

  Future<TotpStatusPayload> getTotpStatus() {
    return _client.get<TotpStatusPayload>(
      '/api/user/totp/status',
      parser: (json) =>
          TotpStatusPayload.fromJson(json as Map<String, dynamic>),
    );
  }

  Future<Map<String, OAuthBindingPayload>> getOAuthBindings() {
    return _client.get<Map<String, OAuthBindingPayload>>(
      '/api/oauth/bindings',
      parser: (json) => (json as Map<String, dynamic>).map(
        (key, value) => MapEntry(
          key,
          OAuthBindingPayload.fromJson(value as Map<String, dynamic>),
        ),
      ),
    );
  }

  Future<bool> unbindOAuth(String provider) async {
    await _client.post<Object?>('/api/auth/$provider/unbind');
    return true;
  }
}
