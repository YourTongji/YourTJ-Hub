// ignore_for_file: prefer_initializing_formals — 私有字段不能作为库外命名参数,
// 故用公开参数名 + 初始化列表(见 AuthController 构造函数)。

import 'package:core/core.dart';
import 'package:flutter/foundation.dart';

import 'rsa/rsa_encryptor.dart';

/// 登录状态机阶段。
enum LoginPhase {
  /// 未开始。
  idle,

  /// 需要图片验证码(登录接口返回 captchaRequired)。
  needsCaptcha,

  /// 需要 TOTP 二次验证(登录接口返回 twoFactorRequired)。
  needsTotp,

  /// 已登录。
  authenticated,

  /// 登录失败(携带错误消息)。
  failed,
}

/// 登录流程控制器:公钥加密 → 密码登录 → (验证码/TOTP)→ 会话持久化。
///
/// 对齐后端链路(已核实):
/// 1. `GET /api/login-public-key` → RSA-OAEP-256 公钥 + serverTs;
/// 2. `POST /api/login` body `{username, encryptedPassword, captchaId?, captchaCode?}`;
/// 3. 响应 `twoFactorRequired=true` → `POST /api/auth/totp/verify`(challenge token
///    通过 GfApiClient 的 New-Token 头自动注入,移动端无需 cookie 管理);
/// 4. 成功 token 写入 TokenStorage;滑动续期由 GfApiClient 回调处理。
class AuthController extends ChangeNotifier {
  AuthController({
    required AuthRepository authRepository,
    required GfApiClient apiClient,
    required TokenStorage tokenStorage,
    RsaEncryptor? rsaEncryptor,
    this.passwordLoginMessage,
    this.registrationErrorMessage,
  }) : _auth = authRepository,
       _client = apiClient,
       _tokenStorage = tokenStorage,
       _rsa = rsaEncryptor ?? RsaEncryptor();

  final AuthRepository _auth;
  final GfApiClient _client;
  final TokenStorage _tokenStorage;
  final RsaEncryptor _rsa;

  /// Localized display text for the password form's generic retry and credential errors.
  final String? Function(String code)? passwordLoginMessage;

  static const _invalidCredentialsText = 'Invalid username or password';

  /// Presentation-layer localization of registration failures. The controller
  /// still owns captcha/failed phase transitions; the resolver receives the
  /// server code and parameters without exposing account occupancy details.
  /// Returning null falls back to [_resolveAuthError]'s built-in mapping.
  final String? Function(ApiException)? registrationErrorMessage;

  LoginPhase _phase = LoginPhase.idle;
  String _error = '';

  /// 当前验证码挑战(需要时加载)。
  CaptchaPayload? _captcha;

  /// 当前验证码请求;焦点回弹或多个兜底路径同时触发时共享同一请求。
  Future<void>? _captchaLoadFuture;
  int _challengeGeneration = 0;
  bool _disposed = false;

  /// 当前登录用户名(跨 TOTP 阶段保留)。
  String _pendingUsername = '';

  /// 登录是否进行中(防重复提交)。
  bool _busy = false;

  LoginPhase get phase => _phase;
  String get error => _error;
  CaptchaPayload? get captcha => _captcha;
  bool get busy => _busy;
  bool get isAuthenticated => _phase == LoginPhase.authenticated;

  /// 验证码加载失败的展示文案;加载成功后清除,避免手动刷新重试成功后
  /// 仍残留失败提示。
  static const String _captchaLoadError = 'Failed to load captcha';

  /// 加载验证码图片。
  ///
  /// 预取失败时保留当前登录 phase,避免网络抖动把尚未提交的登录变成
  /// [LoginPhase.failed];后端要求验证码后的显式加载仍保留原有语义。
  Future<void> loadCaptcha({
    bool preservePhaseOnError = false,
    bool silentOnError = false,
  }) {
    final Future<void>? inFlight = _captchaLoadFuture;
    if (inFlight != null) return inFlight;

    final Future<void> future = _loadCaptcha(
      preservePhaseOnError: preservePhaseOnError,
      silentOnError: silentOnError,
    );
    _captchaLoadFuture = future;
    return future.whenComplete(() {
      if (identical(_captchaLoadFuture, future)) {
        _captchaLoadFuture = null;
      }
    });
  }

  Future<void> _loadCaptcha({
    required bool preservePhaseOnError,
    required bool silentOnError,
  }) async {
    final generation = _challengeGeneration;
    try {
      final captcha = await _auth.getCaptcha();
      if (generation != _challengeGeneration) return;
      _captcha = captcha;
      // 仅清除本方法写入的验证码提示,不覆盖登录流程自身的错误文案。
      if (_error == _captchaLoadError) _error = '';
      notifyListeners();
    } catch (_) {
      if (generation != _challengeGeneration) return;
      if (silentOnError) return;
      _error = _captchaLoadError;
      if (!preservePhaseOnError) _phase = LoginPhase.failed;
      notifyListeners();
    }
  }

  /// Leave the current form without carrying its challenge into another mode.
  /// Clearing staged credentials completes before the next form can submit.
  Future<void> cancelChallenge() async {
    if (_busy) return;
    _busy = true;
    _challengeGeneration++;
    _captchaLoadFuture = null;
    _captcha = null;
    _pendingUsername = '';
    _phase = LoginPhase.idle;
    _error = '';
    notifyListeners();
    try {
      await _tokenStorage.clear();
    } finally {
      _busy = false;
      if (!_disposed) notifyListeners();
    }
  }

  @override
  void dispose() {
    _disposed = true;
    _challengeGeneration++;
    super.dispose();
  }

  /// 密码登录。传 captchaId/captchaCode 时携带验证码。
  Future<void> login({
    required String username,
    required String password,
    String? captchaId,
    String? captchaCode,
  }) async {
    _busy = true;
    _error = '';
    notifyListeners();
    try {
      final key = await _auth.getLoginPublicKey();
      final encrypted = _rsa.encryptPassword(
        publicKeyPem: key.publicKey,
        password: password,
        serverTs: key.serverTs,
      );
      final result = await _auth.login(
        username: username,
        encryptedPassword: encrypted,
        captchaId: captchaId,
        captchaCode: captchaCode,
      );
      _pendingUsername = username;
      if (result.twoFactorRequired) {
        _phase = LoginPhase.needsTotp;
      } else {
        await _completeLogin(username: username);
      }
    } on UnauthorizedException {
      _phase = LoginPhase.failed;
      _error =
          passwordLoginMessage?.call('auth.credentials.invalid') ??
          _invalidCredentialsText;
    } on ApiException catch (e) {
      final resolved = _resolveAuthError(
        e,
        fallback:
            passwordLoginMessage?.call('auth.login.failed') ??
            'Unable to sign in, please retry',
        invalidCredentialsText: passwordLoginMessage?.call(
          'auth.credentials.invalid',
        ),
      );
      _phase = resolved.phase;
      _error = resolved.message;
    } catch (e) {
      _phase = LoginPhase.failed;
      _error = 'Login failed: $e';
    } finally {
      _busy = false;
      notifyListeners();
    }
  }

  /// TOTP 二次验证。
  ///
  /// 错误语义(对齐后端 `totpController.go`、`middleware/totpChallenge.go`
  /// 与 message_code.go):
  /// - `totp.code.invalid` / `totp.rateLimited`:challenge 未消费,保留
  ///   [LoginPhase.needsTotp],用户可继续重试;
  /// - HTTP 401 `auth.required`:challenge token 已过期/被消费,回到
  ///   [LoginPhase.failed] 并提示重新登录;
  /// - HTTP 403 `auth.account.frozen`:账号已冻结,回到 [LoginPhase.failed]
  ///   并展示冻结文案(契约:challenge 不消费,解冻后可重试);
  /// - `auth.login.failed`(200,challenge 已消费后会话签发失败):终止性错误,
  ///   回到 [LoginPhase.failed](重试无意义,下一次提交必然 401);
  /// - 其他未知业务错误与网络抖动:防御性保留 needsTotp,避免一次抖动
  ///   丢失有效 challenge。
  Future<void> submitTotp(String code) async {
    _busy = true;
    _error = '';
    notifyListeners();
    try {
      final ok = await _auth.totpVerify(code: code);
      if (ok) {
        await _completeLogin(username: _pendingUsername);
      } else {
        // 契约上 totpVerify 只有 throw 与 true 两种结果;防御性保留挑战。
        _error = 'Invalid two-factor code';
      }
    } on UnauthorizedException {
      // 401:challenge 已过期或失效,必须重新开始密码登录。
      _phase = LoginPhase.failed;
      _error = 'Two-factor challenge expired, please sign in again';
    } on ApiException catch (e) {
      if (e.messageCode == 'auth.account.frozen') {
        // 403 冻结:退出挑战并展示冻结文案,避免困在 TOTP 表单
        // 误报"网络连接失败"(契约:解冻后重新走密码登录即可重试)。
        _phase = LoginPhase.failed;
        _error = 'Account is frozen';
        return;
      }
      if (e.messageCode == 'auth.login.failed') {
        // challenge 已被服务端消费后的会话签发失败:终止性错误,
        // 保留挑战只会让用户看到"先失败、下一次又 401"的割裂体验。
        _phase = LoginPhase.failed;
        _error = 'Sign-in failed, please try again';
        return;
      }
      // 其余未知业务错误:保留 needsTotp 挑战,可重试;仅展示错误消息。
      _error = _mapTotpError(e);
    } catch (e) {
      // 网络抖动等:保留挑战,可重试。
      _error = 'TOTP verification failed: $e';
    } finally {
      _busy = false;
      notifyListeners();
    }
  }

  /// 注册。locale 由调用方提供当前界面语言,省略时保留服务端兜底。
  Future<String?> register({
    required String username,
    required String email,
    required String password,
    String? captchaId,
    String? captchaCode,
    String? locale,
  }) async {
    _busy = true;
    _error = '';
    notifyListeners();
    String? messageCode;
    try {
      // Only this request's New-Token may authenticate the new account.
      await _tokenStorage.clear();
      _pendingUsername = '';
      messageCode = (await _auth.register(
        username: username,
        email: email,
        password: password,
        captchaId: captchaId,
        captchaCode: captchaCode,
        locale: locale,
      )).messageCode;
      final token = await _tokenStorage.read();
      if (token == null || token.isEmpty) {
        throw const ApiException(
          fallbackMessage: 'Account created. Please sign in to continue.',
          messageCode: 'auth.register.retryLogin',
        );
      }
      await _completeLogin(username: username);
    } on ApiException catch (e) {
      final resolved = _resolveAuthError(
        e,
        fallback: 'Unable to register, please retry',
      );
      _phase = resolved.phase;
      _error = registrationErrorMessage?.call(e) ?? resolved.message;
    } catch (e) {
      _phase = LoginPhase.failed;
      _error = 'Registration failed: $e';
    } finally {
      _busy = false;
      notifyListeners();
    }
    return messageCode;
  }

  /// 找回密码:提交邮箱,服务端发送重置邮件。
  Future<void> forgotPassword({
    required String email,
    String? captchaId,
    String? captchaCode,
  }) async {
    _busy = true;
    _error = '';
    notifyListeners();
    try {
      await _auth.forgotPassword(
        email: email,
        captchaId: captchaId,
        captchaCode: captchaCode,
      );
      _phase = LoginPhase.idle;
    } on ApiException catch (e) {
      final resolved = _resolveAuthError(
        e,
        fallback: 'Unable to request a password reset, please retry',
      );
      _phase = resolved.phase;
      _error = resolved.message;
    } catch (e) {
      _phase = LoginPhase.failed;
      _error = 'Password reset failed: $e';
    } finally {
      _busy = false;
      notifyListeners();
    }
  }

  /// 启动时从 TokenStorage 恢复会话。
  Future<bool> init() async {
    final token = await _tokenStorage.read();
    if (token != null && token.isNotEmpty) {
      _phase = LoginPhase.authenticated;
      notifyListeners();
      return true;
    }
    return false;
  }

  /// 登出:尽力通知后端吊销会话 + 清本地。
  Future<void> logout() async {
    try {
      // 尽力调用;网络失败不阻塞登出。路径必须与后端
      // `POST /api/logout`(route4api.go baseApi.POST("logout"))一致,
      // 否则服务端会话/jti 不会吊销。
      await _client.post<Object?>('/api/logout');
    } catch (_) {
      // 忽略。
    }
    await _tokenStorage.clear();
    _phase = LoginPhase.idle;
    _pendingUsername = '';
    notifyListeners();
  }

  Future<void> _completeLogin({required String username}) async {
    final token = await _tokenStorage.read();
    if (token == null || token.isEmpty) {
      // GfApiClient 会等待 New-Token 回调完成后才返回；这里仍保留
      // 协议兜底，防止服务端成功响应遗漏会话令牌。
      _phase = LoginPhase.failed;
      _error = 'Session token missing';
      return;
    }
    _phase = LoginPhase.authenticated;
    _pendingUsername = username;
  }

  /// TOTP 错误消息映射。除 [submitTotp] 已显式处理的终止性错误
  /// (`auth.account.frozen` / `auth.login.failed`)外,其余分支都保留
  /// [LoginPhase.needsTotp],由调用方(login_page 的 `_submit`)决定
  /// 是否清理挑战。
  String _mapTotpError(ApiException e) {
    switch (e.messageCode) {
      case 'totp.code.invalid':
        return 'Invalid two-factor code, please try again';
      case 'totp.rateLimited':
        return 'Too many attempts, please try again later';
      default:
        // 未知业务错误:与 _resolveAuthError 一致的策略——认证页尚无
        // server.* l10n 表,返回面向用户的操作级 fallback,不泄露
        // messageKey(如 `server.auth.login.failed`)字面量。
        return 'Two-factor verification failed, please try again';
    }
  }

  /// 纯函数:只做 messageCode → (phase, message) 解析,不迁移状态,
  /// phase 由调用点显式赋值,与 [_mapTotpError] 一致;单一 switch,
  /// 避免文案表与 phase 表漂移。
  ///
  /// 按后端原始 messageCode 匹配(见 message_code.go),不用 `server.`
  /// 前缀的 messageKey;认证页尚无 server.* l10n 表,未知错误返回
  /// 面向用户的操作级 fallback,不泄露 raw key。
  ({LoginPhase phase, String message}) _resolveAuthError(
    ApiException e, {
    required String fallback,
    String? invalidCredentialsText,
  }) {
    switch (e.messageCode) {
      case 'common.captchaRequired':
        return (phase: LoginPhase.needsCaptcha, message: 'Captcha required');
      case 'auth.captcha.invalid':
        return (
          phase: LoginPhase.needsCaptcha,
          message: 'Invalid or expired captcha',
        );
      case 'auth.login.invalidRequest':
        return (
          phase: LoginPhase.failed,
          message: 'Invalid login request, please retry',
        );
      case 'auth.password.invalidFormat':
      case 'auth.credentials.invalid':
        return (
          phase: LoginPhase.failed,
          message: invalidCredentialsText ?? _invalidCredentialsText,
        );
      case 'auth.account.frozen':
        return (phase: LoginPhase.failed, message: 'Account is frozen');
      case 'auth.email.unverified':
        return (
          phase: LoginPhase.failed,
          message: 'Please verify your email before signing in',
        );
      case 'auth.signupDisabled':
        return (
          phase: LoginPhase.failed,
          message: 'Registration is currently disabled',
        );
      case 'auth.username.invalid':
        return (
          phase: LoginPhase.failed,
          message: 'Username format is invalid',
        );
      case 'auth.username.exists':
        return (
          phase: LoginPhase.failed,
          message: 'Username is already in use',
        );
      case 'auth.email.exists':
        return (phase: LoginPhase.failed, message: 'Email is already in use');
      case 'auth.emailDomain.invalid':
        return (phase: LoginPhase.failed, message: 'Email address is invalid');
      case 'auth.emailDomain.notAllowed':
        return (
          phase: LoginPhase.failed,
          message: 'This email domain is not allowed',
        );
      case 'auth.password.tooShort':
        return (phase: LoginPhase.failed, message: 'Password is too short');
      case 'auth.password.tooLong':
        return (phase: LoginPhase.failed, message: 'Password is too long');
      case 'auth.password.needsLetterNumber':
        return (
          phase: LoginPhase.failed,
          message: 'Password must contain both letters and numbers',
        );
      case 'auth.passwordReset.mailFailed':
        return (
          phase: LoginPhase.failed,
          message: 'Unable to send the password reset email',
        );
      default:
        return (phase: LoginPhase.failed, message: fallback);
    }
  }
}
