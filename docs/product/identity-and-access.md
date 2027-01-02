# Identity, Login & Account Lifecycle

> Doc type: product spec
>
> Status: Active (auth chain `Partial`; built-in OIDC Provider + password/TOTP/GitHub OAuth/Google OAuth implemented; passkeys are opt-in and device acceptance remains `Partial`)
>
> Owner: Platform maintainers, Security reviewer
>
> Last verified: 2026-11-12

## Identity model

- **Identity source = the forum's own `users` table** (uint64 numeric ID). The forum built-in OIDC
  Provider issues standard OIDC tokens with `sub` = the user's numeric ID for a small set of
  first-party clients (e.g. the course-selection site and the mobile app). Password login, TOTP 2FA
  GitHub OAuth and Google OAuth (goth) remain available when their provider credentials and absolute
  site callback URL are configured.
- **Numeric ID is a hard constraint**: credit's `GetID()` parses sub with `strconv.ParseUint`. A UUID
  fails to parse and falls back to 0, making all users collide. The OIDC provider enforces this
  server-side (the `sub` claim is always the numeric `users.id`).
- The forum JWT is only a **session credential** (HS256, self-signed, 30-day sliding idle TTL with
  24-hour refresh throttling and a 180-day absolute session cap, carries a `jti`); it
  is not identity truth and is never issued to external OIDC clients — those receive opaque access
  tokens scoped to the built-in provider.
## Forum anonymous personas

`Current`: numeric accounts privately own one persistent anonymous forum persona. It is a display
identity with no separate login, OIDC subject or credentials. Public authors and profiles hide the
owner; a separately granted, audited permission reveals the binding. Account closure retains the
private binding and restricted audits indefinitely and prevents subsequent persona writes. See
[anonymous identity](anonymous-identity.md) for the supported naming, publishing and governance rules.

## Login flows

### Web

- Password login: RSA-OAEP encrypted password → forum `users.Verify` → if the user enabled TOTP 2FA,
  the server issues a 5-minute `totp_challenge` token instead of a session token; the client posts the
  code (or a one-time recovery code) to `/api/auth/totp/verify`, which issues the real session token.
  A missing or explicitly disabled TOTP record permits ordinary password login; if its state cannot
  be read, login fails without issuing either a challenge or a session.
  A challenge token can mint at most one session: it is atomically consumed on successful verification
  (`totpservice.ConsumeChallenge`), so replaying it cannot create a second session.
- Passkey login (`Partial`, deployment opt-in): the forum acts as the WebAuthn relying party and
  starts a discoverable credential ceremony requiring authenticator user verification. A successful
  assertion creates the same revocable `jti` + `user_sessions` session as other forum logins. Passkey
  login is an independent passwordless sign-in path, including for accounts with TOTP enabled; TOTP
  remains required on password login. Registration is available only to an existing signed-in
  account. Adding, renaming or revoking a credential requires a fresh password check and, when TOTP
  is enabled, a current TOTP code. Account closure removes credentials and pending ceremonies.
  Email/password recovery does not depend on passkeys.
  The implementation decision is recorded in [MADR 0091](../decisions/0091-forum-owned-cross-platform-passkeys.md).
- GitHub OAuth and Google OAuth (goth): callbacks bind or sign in and issue a session token. Google
  requests only `openid`, `email`, and `profile` scopes; its email is treated as trusted for account
  binding only when the Google userinfo response contains `verified_email=true`. GitHub/Google OAuth callbacks
  never create accounts (issue #531): an identity without an existing provider binding or a
  bindable same-email account is redirected to the register page with an explanatory notice
  (`/login?register=true&oauthNotice=1`). The notice includes a link to ordinary login that clears
  the registration mode and preserves the validated local continuation. Account creation happens
  only through password registration, where the `allowedDomains` allowlist is enforced. Provider credential changes
  require a process restart; saving a new site callback URL in the admin console refreshes the
  providers immediately.
- The Web login page derives GitHub and Google availability from the providers registered in the
  running server. A missing provider is shown as a disabled, localized control without a login link;
  a direct request to its OAuth start route or a callback for an unavailable provider returns the shared localized error page with HTTP 503.
  Configured providers continue through the existing Goth state, callback and session flow.

### Tongji unified sign-in

`Current`: Web and Flutter login/registration expose Tongji SSO when campus configuration is valid.
The existing school callback verifies signature, issuer/audience, nonce, PKCE and student identity.
Login-purpose state is bound to a separate HttpOnly browser cookie, consumed once and expires after
ten minutes; campus binding-purpose state remains tied to the original forum session and confirmation.
The original safe local destination is retained server-side, including the mobile OIDC bridge.

An existing campus binding signs into its available human account and renews encrypted campus
credentials without changing its email, activation, password or roles. Only an identity that has never
been bound can register automatically; otherwise recover/sign into an existing account and bind
explicitly. For a first-time identity the server redirects to `/register/tongji` to choose a
username and password. Only final submission creates an ordinary activated user with
`student-ID@tongji.edu.cn`, the chosen password hash and a unique campus binding.
The callback creates no account or forum session. Email activation is unnecessary for this school-verified
registration; signup/domain/daily-limit policy still applies. Password and school self-registration
share a transaction-scoped daily-quota lock; closed accounts still count for their creation day. A current or freshly staged email claim
never auto-links an existing account: recover/sign into that account and bind from Campus instead.
First-user administrator provisioning is not available through this flow. Unlinking releases the
school sign-in identity; the existing email and activation remain, and email password recovery can
establish a password. Closing an account keeps the ordinary retained-email reservation. A separate, permanent HMAC-only
identity reservation survives unlink, replacement and closure to prevent repeat signup and initial-point
claims; it contains no user ID, email, school ID or credentials and cannot authenticate a user.
Registration completion uses a ten-minute HttpOnly browser proof and independent CSRF token,
with no school credentials in the browser. School-verified registration distinguishes occupied,
reserved and banned usernames, prompting the user to choose another name. Signup closure and daily
quota retain their dedicated messages; unexpected failures remain generic. Failed submissions create
no partial account or campus binding and keep the proof usable until its original deadline.
Validation failures allow retry; success consumes the
proof and resumes the original safe destination, including App OIDC. Restart or expiration requires
fresh school authentication. If account creation succeeds but the session cannot be
stored, `auth.tongji.retryLogin` explicitly confirms creation and offers a fresh
school sign-in through the local `params.restartUrl`, preserving the validated
continuation. The consumed proof and registration form cannot be reused; username
validation failures before creation still permit correction with the current proof.
No session token or internal storage error is returned on this failure. See [the decision](../decisions/0034-tongji-registration-completion.md).

### Built-in OIDC Provider (first-party clients)

- Discovery: `/.well-known/openid-configuration` under the issuer path `/api/oauth`; endpoints:
  `/authorize`, `/authorize/callback` (login bridge), `/token`, `/userinfo`, `/keys`.
- Authorization code + PKCE S256 only; `state`, `nonce`, exact redirect-URI matching and code
  single-use are enforced. The login bridge requires an authenticated forum session and never
  follows a client-supplied redirect target (open-redirect safe).
- ID tokens are RS256-signed with a persistent provider key (inline PEM or key file, auto-generated
  otherwise); `sub` = numeric `users.id`. Opaque access tokens are stored as token-ID rows only.

`Current`: Web password registration accepts either an email prefix with the published domain
selector or a complete address at one of the allowed domains. Matching ignores domain case;
full-address paste selects its matching suffix instead of appending another one. Malformed or
unlisted addresses remain on the form. The backend remains the admission authority.

### Mobile (Flutter)

`Current`: password registration accepts only its newly issued forum session through the existing
cache-clearing and secure-storage boundary, then restores a validated native destination.
Missing session headers cannot reuse a prior challenge. Pending email verification remains a
server-enforced write restriction; Account security shows the current owner's pending status and
email from the existing settings response, with resend and change-email recovery.

`Current`: the native login form exposes password, Google, GitHub and Tongji sign-in, plus configured Apple sign-in on iOS; Tongji is also available on registration. Password login retains
captcha and TOTP. Provider choices follow the server's explicit readiness flags; GitHub uses
`githubReady` (defaulting to false when absent), not the presence of its Web login URL.
Social sign-in supplies
`login_hint=google|github|tongji` to the existing authorization endpoint. After the OIDC provider validates
and persists the request, the server may redirect its own login bridge to the selected existing
OAuth route. Unknown hints and already-authenticated redirects retain the standard flow; browser
binding, exact redirect matching, nonce and PKCE requirements are unchanged.
The GitHub/Google OAuth hop retains only the fixed `/api/oauth/authorize/callback?id=…` destination
in a signed HttpOnly, SameSite=Lax cookie (10-minute lifetime), bound to a fresh OAuth state
and the selected provider. The callback clears that continuation, validates it and completes
upstream authentication before resuming OIDC. Callback-supplied redirects are ignored. Ordinary
Web login returns home; account binding returns to settings. A continuation started as login
cannot become an account-binding operation if another forum session appears in the browser. Tongji
retains the continuation in its server-side login transaction and resumes the same OIDC bridge; school
credentials are never returned to Dart.

`Partial`: when the deployment enables passkeys, iOS and Android can sign in with a discoverable
passkey through the platform credential provider. Existing accounts can add, rename and revoke
credentials from account security after password reauthentication and TOTP when enabled. Passkey
sign-in requires user verification and issues the ordinary forum session; email/password recovery
remains available. Device acceptance, including Android OEM credential-provider behavior, has not
been completed.

The mobile login page distinguishes a disabled or unsupported passkey option from a failed
availability check. A failed server/device probe shows a localized retry hint; retrying checks only
that option and does not disable password or other sign-in methods. Successful negative probes keep
the passkey button hidden without an error. Retries are serialized and late results after leaving
the page are ignored.

On Android, Google, GitHub and Tongji use one RFC 8252 external-system-browser path. The app builds
the authorization request itself with PKCE S256, independent `state` and `nonce`, and the provider
hint, then launches the exact HTTPS authorization URI with `url_launcher` in
`LaunchMode.externalApplication`. A small MainActivity MethodChannel/EventChannel bridge receives
only the exact `yourtj://callback` URI; Dart revalidates the redirect endpoint and state before
exchanging. No Android OAuth provider uses an embedded WebView.

On non-Android platforms, the existing AppAuth + PKCE path opens the forum built-in OIDC
authorization page and receives the callback authorization code; the app retains the matching PKCE
verifier and nonce in memory. Both paths then:

1. post `{code, codeVerifier, nonce, redirectUri}` to `POST /api/auth/oidc/exchange`;
2. the forum backend requires an exact redirect-URI match against the registered mobile client,
   redeems the code atomically (single-use, PKCE verified), checks the bound nonce and numeric `sub`,
   then issues a forum JWT session;
3. the returned forum JWT is stored in Keychain/Keystore (`flutter_secure_storage`); OIDC tokens are
   verified server-side and are never persisted by the app.

`Partial`: a real-device #744 follow-up shows Android Google, GitHub and Tongji all hard-crash before
the browser appears. This identifies the common flutter_appauth/AppAuth/CustomTabs launch layer as
the repair surface; the exact root stack remains unproven without logcat. Android therefore bypasses
AppAuth and its AppAuth-Android 0.11.1 callback receiver for all three providers. The dependency and
AppAuth login path remain for non-Android builds. Physical-device validation of the new external
browser/callback APK is still required.

The App's embedded management browser uses `GET /api/auth/mobile-web-session` with an explicit
Bearer session. `target=admin|moderation|courseManagement|courseReviews` selects a fixed workspace and checks its
existing permission; course workspaces require CourseManager or Admin, independently of forum
moderator access; cookie-only authentication and arbitrary targets are rejected. The endpoint installs
the same session as an HttpOnly SameSite=Lax cookie and sends a no-store redirect. No token is
included in the URL, page body or JavaScript. See [mobile experience](mobile-experience.md).

## Two-factor authentication

- **Password login** is protected by forum-side TOTP (RFC 6238, optional, opt-in). Secrets are stored
  AES-256-GCM encrypted (key derived from `app.signingKey`); recovery codes are stored hashed and are
  single-use; verification attempts are rate-limited per user (10 failures / 15 min).
- Passkey login requires WebAuthn user verification and signs in independently of password/TOTP.
  TOTP remains an additional step only for password login; credential-management changes still
  require password and enabled TOTP reauthentication.
- **GitHub/Google/Tongji and built-in OIDC logins** do not run forum TOTP; MFA for those paths is a
  `Decision needed` (the built-in provider reuses the authenticated forum session, so a future phase
  may enforce forum TOTP there as well).

## Profile visibility

`Current`: Web settings separate public profile fields from private account details. Username,
display name and profile links belong to the public profile. Email, verification notices and pending
email-change confirmation appear in a separate private section. Email supports sign-in, verification
and account recovery; it is not included in the public user card or profile.

`Current`: members choose who can see five profile sections — topics, activity, liked topics,
following list and followers list — from Web Settings → Privacy → Profile visibility and the
app's account settings (Account, security & privacy) → Privacy → Profile visibility. Audiences
are everyone, signed-in members,
your followers, mutual follows and only you; liked topics offer everyone, followers and only you;
follow lists omit signed-in members. Every account starts with everyone. The server enforces the
choice for profile HTML, page JSON and the app: hidden sections return no rows or pagination
cursor, and timeline posts, likes and follows also obey their own sections. The owner always sees
everything: Web adds a note above a restricted list naming who else can see it, and the app puts
that on the tab lock instead. Other members and guests see
a "not public" state that names the owner and the reason; guests get a sign-in action only when
signing in could reveal the section. Blocked viewers and failed reads see the section as hidden.
Web and app profile tabs carry a small lock on hidden sections for visitors and on restricted ones
for the owner. When a section
is hidden for followers or mutual follows, following from the profile re-reads it so it opens in
place; unfollowing keeps what was already shown until the next load.
Changes apply on the next request; profile pages are `private, no-store`. Widening an audience asks
for confirmation because older activity becomes visible again. Old Web switches that were stored only
in the browser are offered once for migration and never applied silently. See
[0088](../decisions/0088-profile-section-privacy.md).

`Current`: profile visibility controls profile aggregation only. Topics and replies stay visible in
categories, search and their discussions; user cards keep follower, topic and like counts; bookmarks
remain owner-only. Settings copy states this scope, and Web and app settings list bookmarks as a
fixed "only you" row with no picker; the owner's bookmarks tab carries the lock too.

`Decision needed`: private accounts with follow approval, message and mention permissions, hiding
social counts and badges, and moderator access rules beyond today's public profile.

## Account lifecycle

- Password registration availability (`Current`): the existing public login-page
  payload includes `passwordSignupState`: `open`, `disabled`, `daily_limit`,
  `mail_unavailable` or `unavailable`. It exposes no exact creation count or limit
  and reserves no quota. Web and App explain unavailable states before collecting
  registration fields and offer a fresh configuration read; Web retains the selected
  registration mode and safe return destination. Login remains usable, and App
  provider failures stay visible with a deliberate retry while password signup is unavailable.
  A count failure is unavailable, never an empty-day assumption. The payload uses
  the existing no-store page response. Older clients remain protected by POST,
  and older servers omitting the field retain the existing client form behavior.
  Every submission still rechecks signup/mail gates and the transactional quota;
  a stale open page cannot authorize an account after registration closes or fills.
- Registration: forum self-service password registration (with email verification when enabled) is
  one account-creation path. Tongji SSO also creates school-verified activated accounts; GitHub/Google OAuth never provisions accounts (issue #531). The built-in
  OIDC provider also never creates accounts — it authenticates existing users.
- Email verification (`enableEmailVerification`): password registration stores the account as
  `pending` but still issues a session. Registration requires a usable mail configuration:
  when the setting is on and the SMTP settings are incomplete or disabled, `POST /api/register`
  is refused up front with `auth.mail.notConfigured` — a dedicated code whose user-facing copy
  states that the mail service is missing — instead of accepting the request and leaving an
  account that can never receive its activation mail (issue #1284). The refusal is logged for
  operators as `注册被拒绝：站点启用了邮箱验证但邮件服务未配置`; it is distinct from
  `auth.signupDisabled`, which still means self-service registration itself is closed. While the setting is on, authenticated **write**
  endpoints reject pending accounts before the controller runs with HTTP 403 and the
  structured `permission.emailRequired` envelope (params actionCode=write) — the same
  envelope is returned by every `CheckWritableAccount` write endpoint and is parsed by the
  web client into an actionable activation message. The gate covers content writes and
  account-security writes (profile, password, OAuth unbind, TOTP setup/enable/disable);
  recovery writes (resend-activation-email, set-user-email) stay allowed, as do the
  self-service account-close lifecycle endpoints (the controllers
  keep their ownership, password, and rate-limit checks) and unread cleanup
  (notification/chat mark-read only mutates the user's own read state, no content write).
  Pending accounts can re-login by password or OAuth — a session itself grants no write
  capability, so re-login only restores the recovery path (resend-activation-email) after
  the original session expires. Enabling the setting backfills pending manage-role accounts
  (admin/site/user/… permissions) and activates them immediately through the user-cache
  refresh path, so the admin console cannot lock itself out; ordinary pending users are left
  untouched and must still complete the activation email.

  `Current`: when verification is off, registration does not enqueue an activation email or
  mark an ordinary account verified. Enabling verification later also gates existing ordinary
  pending accounts. Successful account creation still emits the existing `user.signup` HTTP
  notification, independently of this switch; administrators can subscribe the same notification
  endpoint used for reports. No endpoint is enabled or subscribed automatically.
- Registration outcomes (`Current`): account creation, activation-mail scheduling
  and session creation are distinct. If mail preparation or queue acknowledgement
  fails after creation, `auth.register.emailRetry` preserves the new pending account
  and issued session and directs its owner to retry or change the address in email
  settings. It does not claim rejection or SMTP delivery. Session-creation failure
  instead returns `auth.register.retryLogin` without credentials, explaining that
  the account exists and sign-in can recover it. Neither outcome rolls back or
  repeats registration. An occupied username returns `auth.username.exists`; an
  occupied email, including a fresh pending email-change address, returns
  `auth.email.exists`. When both are taken, the response is `auth.username.exists`.
  Account-creation failures that are not occupancy stay `auth.register.failed`.
  Pending sessions retain the existing write gates, and asynchronous
  delivery failure is not inferred from an accepted queue acknowledgement.
- Activation-link recovery (`Current`): missing, invalid and genuinely expired
  links have separate localized explanations. Invalid signatures, unavailable
  accounts and stale targets do not disclose another account's state. Failures
  offer the fixed same-origin email-settings destination; anonymous users pass
  through the existing login guard, then may resend or change their own address.
  The result never adopts a redirect query parameter or automatically sends mail.
  Contact support uses the configured valid site email; unset, invalid and shipped
  example addresses are omitted, with the site homepage still available. Result
  responses are private/no-store and suppress referrers carrying the token URL.
- Activation continuation (`Current`): a successful email link names the verified
  account. It leaves browser/App login credentials and account freezes unchanged;
  verification is not sign-in and does not grant unrestricted writes. The result
  offers explicit browser continuation to an allowed forum page, sign-in with that
  destination, or `yourtj://account/email-verified`. API/auth/activation destinations
  and external redirects fall back to account settings. Token-bearing result pages
  use private/no-store and no-referrer. No unfinished operation is replayed.
  The App return carries no identity, token or verification proof: it pushes current
  account settings over the existing page, fetches that session's state, and leaves
  drafts and credentials intact. Repeated valid native returns refresh an already
  open account page without stacking routes or trusting the hint as proof.
  Browser and manual App-switch fallbacks remain
  available if no App handler is installed.
- Activation resend status (`Current`): authenticated owners read
  `GET /api/resend-activation-email` with `private, no-store`. It returns current,
  fresh staged and actual target addresses, availability, remaining daily quota
  and a relative wait rounded up using server time. Reading never reserves quota
  or queues mail; query parameters cannot select another account. Web and App
  refresh after attempts, on return and at wait expiry. They do not automatically
  resend. Failed status reads keep sending unavailable and expose a refresh action;
  successful email edits immediately refresh the target and cancel the previous
  read; stale responses are isolated from account changes. Write permissions and the
  shared daily/interval limits are still checked by POST.
- Activation-email resend (`Current`): current and staged addresses share one account's
  three-per-day quota and 60-second interval. A request reserves its slot atomically before
  token generation and queue insertion; a token-preparation failure or a queue rejection before
  COMMIT releases only that request's slot and preserves other charged sends and their cooldown.
  An uncertain COMMIT acknowledgement retains its charge, as do a lost HTTP response or a later
  SMTP failure after enqueueing. Existing records retain their count and cooldown. Refunds use
  the original day and expiry instead of extending quota-state retention. A process crash or unavailable quota store during
  compensation can leave the reservation charged until the daily key expires; compensation
  errors are logged rather than treating an unknown outcome as a successful refund.
- `Current`: before dispatch, the email worker checks the signature-validated expiry of queued
  activation and password-reset links. A link already expired at that point is retained as a terminal
  failed delivery, without SMTP dispatch, retry or automatic token renewal. The existing lease fence
  still owns the final status write. The owner can manually request a fresh link through the existing
  activation recovery or password-recovery flow; queue acceptance does not guarantee delivery before expiry.
- Web authentication CAPTCHA refresh (`Current`): refreshes are single flight;
  changing forms or leaving the page invalidates older reads. A successful new
  challenge clears all form answers, while a failed refresh preserves the usable
  image and answer. Password login, registration and recovery cannot submit while
  the challenge is loading or missing. Refresh buttons and fields have explicit
  accessible names, and load errors describe the fields without marking a still
  usable answer invalid.
- `Current`: password registration shows username and password rules before input on Web and App,
  associated with their fields. Usernames allow 6–32 ASCII letters/digits/underscores/hyphens;
  passwords allow 6–64 Unicode characters and require an ASCII letter and digit. Hints do not expose
  account availability or replace server validation. Login and recovery do not show registration rules.
  The mobile-width Web brand header places decorative figures below its copy when available
  width is too small relative to text size, preserving readable words at 200% text. The registration
  email prefix and its fixed/selected domain also stack when necessary so the prefix retains editable space.
- Username/nickname policy: `reservedUsernames` / `bannedUsernames` are enforced at
  password registration/rename and at Agent account creation with **normalized whole-string
  equality** (case folding, NFKC full-width, zero-width stripping, ASCII leetspeak folding):
  `Admin`, `ａｄｍｉｎ`, `adm1n` all collide with a reserved `admin` while `myadmin` does not.
  Nicknames edited through the profile share the same lists and equality rule. Reserved entries
  only block new/renamed accounts and never freeze existing ones; banned entries additionally
  freeze matching existing accounts (idempotent) when first added by an admin. Agent creation
  rejects reserved/banned usernames outright; GitHub/Google OAuth never provisions accounts (issue #531),
  so the former GitHub username backoff has no remaining caller. Course reviews
  and profile free text (bio/signature/website/websiteName) are scanned against `sensitiveWords`
  (normalized substring scan, block action with a dedicated `course.review.sensitiveBlocked`
  message for reviews). Built-in defaults ship with an empty banned list and a curated
  reserved/sensitive bank (see `docs/architecture/contracts-and-data.md`).
- A temporary failure reading forum session or account data returns HTTP 503 on
  the request authentication path without admitting the request. Mobile clients
  keep credentials on this response. A 401 or stream invalidation for an older
  token does not remove the newer stored token; writes are never replayed just
  because an earlier token was rejected.
- Session: forum JWT defaults to a 30-day sliding idle lifetime (`jwtopt.validTime`), renewed at
  most once every 24 hours (`jwtopt.refreshInterval`) on authenticated activity and bounded by a
  180-day absolute session cap (`jwtopt.maxSessionLifetime`, measured from `user_sessions.created_at`;
  `0` disables the cap). Every session-scoped token carries a `jti` that maps to a row in
  `user_sessions`; the auth middleware and SSE stream reject tokens whose session row is missing,
  idle-expired, or past the absolute cap, so revocation is immediate. Expired rows are cleaned up
  at startup and in the daily cron job.
- Revocation: users can list sessions (IP masked, device/UA) in Settings → Security, revoke a single
  session, or sign out of all devices. "Sign out of all devices" also bumps `TokenVersion`, which
  invalidates every previously issued token as a second line of defense (this also invalidates OIDC
  opaque access tokens at the userinfo endpoint). Ordinary logout deletes the current session row as
  well, and fails loudly when the revoke errors (no silently surviving token).
- Password change: `TokenVersion` bumps, invalidating old tokens and OIDC access tokens.
- Password reset (forgot/reset password): `Current`. The reset link is a short-lived
  signed JWT whose claims bind `userId + email + TokenVersion` at issue time; the reset
  endpoint re-checks all three against the live user row, so a link stops working the
  moment the account is reset, recovered, or revoked (`TokenVersion` bumps). Reset links
  are scoped to their purpose: they are signed with a dedicated derived key, carry the
  `password-reset` audience, use HS256 with a required expiry, and parsing requires a
  nonzero account ID and a nonempty email, so session, TOTP challenge and activation
  tokens cannot reset a password and empty-email accounts cannot be recovered through
  this path (they use the signed-in password setup or the administrator recovery flow
  instead). Links issued with the previous unscoped format are rejected, including links
  still queued for delivery: the upgrade neither rewrites nor purges the mail queue, so
  a queued legacy link may still arrive but the reset endpoint refuses it, and requesting
  a new recovery email is the path forward (no queue migration or signing-key rotation is
  required for this change). Both
  `forgot-password` (token issuance) and `reset-password` (token confirmation) are
  IP-rate-limited; `forgot-password` additionally enforces captcha and a 24-hour
  email-change cooldown, and a link minted under a previous signing key cannot validate
  after a key rotation. The signing key is fail-closed: `serve` refuses to boot with an
  empty, built-in default, or `REPLACE_SIGNING_KEY` value, and password-reset/activation
  tokens refuse to sign or parse under such a key (issue #106). Key rotation is not
  hot-reloadable: the signing key is captured at different points across surfaces, so
  rotating it **requires a process restart** for the invalidation to apply consistently
  (see `docs/operations/deployment.md`).
- Password setup for OAuth-linked accounts (`POST /api/set-password`): `Current`
  (issue #530). An account with no stored email address and at least one OAuth
  provider binding can set an initial password without the old-password check;
  every other caller (email-bound OAuth accounts, password accounts, accounts
  without bindings, bots) fails with `auth.password.setNotAllowed`. Email-bound
  OAuth accounts keep the forgot-password email flow deliberately — the old
  password verification there remains the session-hijack defense line. Setup
  reuses the password-change rate limit (`password.change`), bumps
  `TokenVersion` on success (all sessions revoked, including the current one),
  and unlocks the password-gated operations that previously dead-locked
  email-less OAuth accounts (email change, account close, batch delete, TOTP).
  The settings page exposes the branch through a server-computed
  `canSetPassword` prop (same gate, no password-state disclosure); the contract,
  generated TS types, and the Dart mirror shipped in the same change.
- Email change: `Current` for password accounts; the current password is verified before any write,
  and email occupancy checks cover both current addresses and in-window staged addresses. When email
  verification is enabled the change is **two-phase** (issue #678,
  [MADR-0029](../decisions/0029-two-phase-email-change.md)): the new address is
  staged in `pending_email` (7-day window) without touching the current email, activation state, or
  write permissions; the current address keeps working for sign-in, password recovery, and holds its
  registration slot until the new address confirms the emailed link (24h token TTL). The switch is a
  single atomic conditional update — email replaced, account activated, and the 24-hour reset
  cooldown starting from the switch itself; the old address receives a change-request notice at
  staging and a final change notice at switch time, and activating the current address instead (or
  completing a password reset) cancels the staged switch. When the confirmation queue receipt is
  missing or uncertain, staging succeeds with `user.emailChange.emailRetry`; Web and App direct the
  account owner to email settings to resend if needed. An accepted queue task does not prove delivery.
  When verification is disabled the legacy
  immediate switch applies (email replaced, activation reset). Mobile email-change UX is `Partial`:
  settings refreshes and displays the current and pending addresses; activation-email resend is
  available in both Web and App settings. A pending address alone does not prove that the
  confirmation email was queued or delivered; the persistent settings status states that
  confirmation is pending and offers the existing resend action. OAuth-only self-service email change
  is `Partial`: the API and the Web client return
  a dedicated re-authentication-required message pointing at `POST /api/set-password`
  (issue #530), and the Web settings page offers that recovery branch through the
  `canSetPassword` prop. The mobile settings flow does not yet expose set-password (its
  change-password form still requires the old password), so email-less OAuth users on mobile
  need the Web settings page or an administrator; administrators retain the console command
  for recovery.
- Account closure and contribution statistics: `Current`. Closure soft-deletes the `users` row; a
  closed account is excluded from contributor counts, user ranking and per-user detail, and rebuilding
  the aggregates never recreates the closed author's identity. Its already-published content keeps
  counting toward category and site content totals under the ordinary publication rules. Anonymous
  content never carries user attribution, and per-user figures resolve only public human ownership;
  counting definitions live in [forum](forum.md#content-contribution-statistics).
- Ban/freeze: the forum `users.is_frozen` flag is authoritative; the OIDC userinfo endpoint and
  exchange path reject frozen accounts.
- Content deletion/export: `Current` for the implemented forum and admin flows. Users can list,
  restore, batch-delete, and purge their own content; account closure applies the
  content lifecycle rules, and administrators can export/import supported forum data. The
  deletion final state is data retention (MADR-0021, issue #555): purge/expiry sets PURGED
  (irreversible for the user, invisible on every user-side read path) but keeps bodies, titles,
  and attachment bytes for moderator forensics via the audited `view-deleted-content` view;
  recovery-window, audit, and evidence-hold behavior remain governed by the corresponding domain
  services and operations documentation.

### Activation-token purpose boundary

`Current`: email activation uses its own HMAC-SHA256-derived signing key and the
`email-activation` audience. The parser requires HS256, an expiration time, a
nonzero account ID and a nonblank target email. Session, TOTP challenge,
password-reset and moderation credentials cannot serve as email proof. The
handler still matches the current or fresh nonempty staged address and applies
the existing conditional update; verifying the current address cancels a staged
switch. Activation does not issue a session, change passwords or remove freezes.

Legacy shared-key activation links are rejected without a compatibility fallback,
including links already delivered or queued before this token format was enabled.
Owners must sign in through their known site address and explicitly request a new
link from email settings. No signing-key rotation, configuration change or database
migration is needed. The queue checks only signature-validated expiry: legacy
links fail signature validation, retain the ordinary delivery/retry path and can
still arrive as unusable links. There is no automatic queue purge or renewal.

### Account email content and recovery

`Current`: the existing activation, password-reset, completed-email-change and pending-email-change
SMTP emails include the configured site name in the subject and carry both UTF-8 plain-text and HTML
alternatives. Both use the account email task's normalized zh/en/ja/de locale, the same recipient,
action URL and security guidance. Missing locale retains Chinese body fallback and omits `lang` from
action links; unknown non-empty locale normalizes to Chinese. These are outbound account emails,
not the forum's internal messages.

Activation emails explain that an unsolicited registration, verification or email-change request can
be ignored without opening or sharing the activation link. The 24-hour activation lifetime starts at
token issuance, before queueing; delayed delivery does not restart it. Expired-link recovery uses the
existing `/settings?tab=profile` page: sign in to the intended account, then explicitly request another
email or correct the address. Opening settings neither sends mail nor changes account sessions by
itself. The queue, token validity, resend limits and account permissions are unchanged.

`Partial`: external delivery and mail-client rendering depend on the provider/client. Message
serialization tests do not establish inbox delivery. Email URLs use site settings `siteUrl`, falling
back to `server.url` only when the former is blank. They are not inferred from an incoming request.
If a link points to the wrong site or cannot open, recipients should independently open their known
site address and use email settings rather than register again. Operators must correct the public
URL configuration before asking owners to resend; see [deployment](../operations/deployment.md#account-email-public-urls).

## Bot personas (Agents)

- An Agent is exactly one bot persona: a `users` row with `actor_type = bot` plus one `agents` row
  keyed by the same user id. Bot rows are created by admins; they have no email, no usable password,
  and no role. Usernames are globally unique across human and bot accounts at the database layer; the
  admin flow maps uniqueness conflicts to the same username-exists response used by its pre-check.
- Authentication for Agents is a unique bearer token (`agt_…`) issued at create/rotate time and
  shown exactly once. The database stores only a SHA-256 hash plus a non-secret 8-char prefix used
  for efficient lookup; the plaintext token is never logged or stored. The admin UI cannot dismiss an
  in-flight rotation and resets copy state for every newly issued one-time token.
- Each Agent has zero or one configurable webhook endpoint. Only public HTTPS endpoints on port 443 are accepted;
  loopback, private/link-local IPs, IPv6 zone identifiers, credentials, fragments, and legacy numeric IP
  spellings are rejected. Rotating the token invalidates the old one immediately. Disabling an Agent
  **revokes** its credential: the stored token hash is cleared, so a leaked token can never validate
  again, and re-enabling requires an explicit rotation first (the admin UI prompts for it). Token
  rotation uses a compare-and-swap on the current token prefix so concurrent rotations fail loudly
  instead of silently dropping one new token. Rotation, disablement, and profile edits update only
  their owned columns so concurrent security changes cannot be reverted by a stale full-row save.
  Agent deletion is not supported.
- `Current`: activated, unfrozen human creators manage only Agents whose `created_by` matches
  their account; station administrators (`role_id = 1` or a role with `Admin` permission) manage all Agents. This includes profile,
  credential, event subscription and Webhook recovery operations. Agent creation and the global
  comment policy retain their administrator permission gates. The management shell does not grant
  other administrator capabilities.
- `Current`: the bot's public profile offers an editor to its human creator and station administrators
  for nickname, avatar, cover, bio, signature and website. Custom avatars use the operator's upload
  permission and quota, then update the bot's avatar; the operator remains signed in as themselves.
  Avatar uploads apply immediately, while the other profile fields apply on Save.
- `Current`: creators and station administrators correct eligible Agent topics and replies directly
  through the management editor. The bot remains the author, while revisions and the audit record
  identify the real human operator. Only active, published, nonanonymous forum content is eligible;
  edits reuse moderation and keep the last approved version public while review is pending.
  A revision conflict preserves the local draft and requires an explicit reload. This creates no
  bot login, impersonation session or ability to publish new content as the bot. See
  [the direct-correction decision](../decisions/0087-agent-owner-content-maintenance.md) and
  [the Agent runbook](../operations/agents.md#human-management-and-content-correction).
- Human-auth isolation: bot rows are rejected by password login, forgot/reset password, OAuth
  (goth) login/binding, password change, TOTP setup/enable/disable, and
  human session creation/listing (the JWT session middleware never resolves a bot user). Admin
  surfaces cannot grant bot rows roles or moderator grants. Bot personas are excluded from the
  public user search index; they remain identifiable in forum content and admin surfaces.
- Agent public API: the six read/write operations (`/api/v1/agent/me`, topic list/create,
  post list/create, search) are `Current` and covered by the OpenAPI contract; they authenticate
  only through the opaque `agt_…` bearer token — cookies, human JWTs, session credentials, OAuth,
  and fallback credentials are never accepted, and every failed credential resolves to the same
  `auth.required` 401 envelope. Agent writes reuse the human topic/post rate limits (IP + bot
  userId) and skip only browser-specific honeypot, captcha, and new-user cooldown gates. Topic
  creation requests publication (`topicStatus=1`); moderation can return a pending result.
  Topic authors can prohibit robot replies through the immediate
  [topic policy](forum.md#robot-reply-control), enforced at reply entry, transactional submission, and first public approval for REST and MCP.
- `Current`: new Agents atomically receive and wear the `robot` badge. Upgrade backfill grants/wears
  it for bots with no selected badge, preserves other selections, and does not notify twice or change
  human accounts. Bot identities remain separated from ordinary human login/search/role assignment.
- `Current`: public human mentions, direct replies and comments on Agent topics produce durable,
  recipient-isolated events. Priority is direct reply, then mention, then topic comment; one logical
  event per occurrence/Agent. Bot, anonymous, non-forum, draft, pending, deleted and blocked sources
  cannot authorize directed delivery. Separately subscribed `forum.topic_created` and
  `forum.post_created` broadcasts include public human and bot posts, exclude self-delivery, and
  bound bot chains. Public edits notify only new mentions relative to the last public
  revision, including approved pending edits. Web and Flutter editors use dedicated public mention
  candidates and identify bots. Flutter device acceptance remains `Partial` pending runtime checks.
- `Current`: pull/ACK, signed Webhooks, independent subscription/destination generations, bounded
  workers/retries, admin diagnostics/replay, source-linked idempotent writes, REST/MCP contracts and
  development-snapshot isolation are implemented. Local protocol and database validation is separate
  from deployment or external-runner acceptance. Read/receiver success does not acknowledge handling.
  Token rotation/disablement revalidates open MCP sessions; content-write tools keep their own gates.
- `Current`: administrators can disable new Agent comments globally or per topic. Already committed
  idempotent writes still replay; topic creation, event delivery and ACK keep their existing gates.
  The [Agent runbook](../operations/agents.md) owns the broadcast bounds and policy controls.
- `Current`: the admin content contribution statistics keep the two populations apart — category
  summaries report human (`contributorCount`) and Agent (`agentContributorCount`) contributors in
  separate fields, and user ranking/detail select exactly one actor type through `actorType` (human
  by default), so bot contributions never inflate a human figure or the reverse. Agent accounts stay
  visible by their real identity to administrators; counting definitions live in
  [forum](forum.md#content-contribution-statistics).
- `Partial`: external model execution/daily scheduling and Synergy Clarus/Holos processing depend on
  the operator's runner. The [runtime tutorial](../../examples/agent-runtime/README.md) supplies durable
  intake, daily keys and remote MCP configuration; live Synergy and production receivers need external
  acceptance. OAuth/session/scopes for Agents remain `Planned`. The discovery documents
  `/.well-known/oauth-authorization-server` and `/.well-known/oauth-protected-resource` are not
  published. The MCP server card describes the existing static Bearer endpoint only. The
  [Agent runbook](../operations/agents.md) owns activation, limits, secrets and recovery.

## Credential transport & CSRF boundary

Auth contract for state-changing API requests (issue #406):

- **Browser pages (site + admin SPA, GoHTML SSR views)** authenticate solely with the HttpOnly
  `access_token` cookie that login flows set (password/TOTP, GitHub/Google OAuth callbacks, OIDC
  exchange). They issue same-origin relative `fetch()` calls and never send an `Authorization`
  header. The cookie is `SameSite=Lax` + `Secure` (per `server.cookieSecure`, default
  `auto`: https or loopback `server.url` → `Secure`, an unset or unparsable URL →
  `Secure`, plain-http non-loopback hosts → no `Secure` so LAN/IP login works;
  explicit `on`/`off` overrides) and is
  host-only, so it is only sent to the exact domain that set it.
- **Non-browser clients** authenticate with an `Authorization: Bearer` header: the mobile app
  (forum JWT from `POST /api/auth/oidc/exchange`, stored in Keychain/Keystore), Agent `agt_`
  tokens (`/api/v1/agent/*`, MCP), and curl/scripting API clients. A browser cannot attach these
  headers cross-site, so bearer-authenticated requests carry no CSRF risk.
- **Exempt flows**: top-level navigation and `Set-Cookie` flows (login/register/reset, OAuth and
  OIDC callbacks, `/api/auth/oidc/exchange`) are GET/state-creating entry points that cannot be
  CSRF'd against an existing session (they create rather than mutate a session). The wiki GitHub
  webhook authenticates by HMAC signature, not by cookie. `/api/auth/totp/verify` consumes a
  short-lived challenge cookie that is only issued as the response to a successful password
  verification, so a cross-site attacker cannot obtain it.

CSRF enforcement (`middleware.CSRFProtection`, mounted per write-route group in `route4api.go`
before the stateful authentication middleware — never in the global chain):

- Only **state-changing methods (POST/PUT/PATCH/DELETE) that carry the `access_token` cookie**
  are checked; GET/HEAD/OPTIONS and cookie-less requests (anonymous writes, server-to-server)
  pass.
- The gate runs **before `JWTAuthCheck`** on every cookie-write group (`logout`; the
  `login`/`forum`/`chat`/`admin`/`file` groups), so a rejected cross-site write never reaches the
  authentication middleware: it cannot refresh a near-expiry JWT, extend its `user_sessions`
  row, or publish activity events (issue #406 follow-up). Anonymous writes carry no cookie, pass
  the gate, and keep their usual semantics (`JWTAuthCheck` still answers 401).
- A request with an `Authorization` header is always exempt (Bearer clients, even when a cookie
  happens to ride along).
- The remaining cookie-authenticated writes must present an `Origin` that matches the request's
  `Host`-derived origin (scheme from TLS or the first `X-Forwarded-Proto` hop so TLS-terminating
  proxies work; default ports normalized). The host-derived rule keeps multi-domain, LAN-IP,
  and `localhost` dev deployments working without enumerating origins, because a browser Origin
  is always the domain the host-only session cookie is scoped to.
- When `Origin` is missing (legacy browsers that omit it on same-origin POSTs), the `Referer`
  origin is checked instead; otherwise the request is rejected with HTTP 403 and message code
  `auth.csrf.rejected`. curl/scripting clients that carry a cookie but no Origin/Referer are
  rejected fail-closed — they should send `Authorization` instead.
- **Contract note**: every cookie-authenticated state-changing operation (including read-only
  operations implemented with POST) declares the HTTP 403 `auth.csrf.rejected` response
  (`csrfRejected` example) in its OpenAPI operation contract under `paths/`, with one shared
  response shape: `ApiFailure` envelope, session cookie left untouched. Consumers handle it per
  operation as documented; an operation that declares `accessTokenCookie` in its security but
  lacks the 403 is a contract omission. The sole exception is `verifyTotp`
  (`paths/auth-security.yaml`): it authenticates a short-lived `totp_challenge` token through
  `TOTPChallengeAuth`, not the session chain, so the CSRF gate is not mounted and no 403 is
  declared (see the login-flow rationale above).

Rationale for Origin checking instead of a double-submit CSRF token: both web frontends run on
modern browsers that send `Origin` on every state-changing request, and the host-only +
`SameSite=Lax` cookie already stops the classic cross-site POST. A double-submit token would add
a JS-readable cookie surface and frontend plumbing to every write call while contributing almost
no additional protection for this deployment shape. SameSite alone is not relied on: the Origin
check additionally covers same-site cross-origin (subdomain) hosts and browsers without SameSite
support.

`Current`: Web registration, password recovery/reset and other message-only API calls
read structured failure codes and parameters even on non-2xx responses. Rate limits
retain the server's retry duration (`Retry-After` takes precedence); messages use the
current client locale. Unknown codes, non-JSON errors and raw server `message`/`result`
text do not reveal internal/provider errors. Published validation, occupancy, and
recovery guidance stay localized. Login and password recovery keep their uniform
responses.

## Security notes

- PKCE S256 required on authorize; nonce prevents replay; state prevents CSRF on the callback; the
  authorization code is single-use (atomic conditional update) and the login bridge cannot be used as
  an open redirect.
- The forum HS256 JWT is never accepted at the OIDC userinfo endpoint (opaque access tokens only).
- Client secrets are configured server-side and never logged.
- id_token / access token never persisted by clients; forum JWT goes into an HttpOnly cookie
  (`Secure` + SameSite=Lax resolved by `setting.CookieSecure()` from `server.cookieSecure`,
  default `auto`: https or loopback `server.url` → `Secure`, unset/unparsable URL → `Secure`,
  plain-http non-loopback host → no `Secure`, explicit `on`/`off` overriding — issues #113 and
  #1277).
- Enumeration resistance: login errors do not distinguish "user not found / wrong password", and
  unknown accounts run the same-cost PBKDF2 verification as real ones so response time does not
  reveal whether a username/email is registered. Password login and recovery normalize email input to
  the lowercase, trimmed form used at registration; username matching retains its existing case rules.
  This lookup does not merge or rewrite legacy accounts. Password registration reports an occupied
  username as `auth.username.exists` and an occupied email, including a fresh pending email-change
  address, as `auth.email.exists`. When both are taken, the response is `auth.username.exists`.
  Account-creation failures that are not occupancy stay `auth.register.failed`. The registration
  protocol itself (immediate account creation + session vs. failure) still distinguishes an
  already-registered email from a fresh one. Forgot-password answers unknown emails, bots, and the
  24-hour email-change cooldown with the same success message after the same class of work as the
  registered path (one
  HMAC token signing plus a synchronous `email.noop` task, silently consumed and dropped by the
  mail worker so it never accumulates), so probing an email's registration status via response
  time is not reliable (issue #124).
- Session revocation is implemented as `jti` + `user_sessions` table
  (decision: [0002](../decisions/0002-jwt-session-revocation-user-sessions.md));
  TokenVersion remains as a global invalidation fallback.
- TOTP secrets and recovery codes never leave the server in plaintext (secret encrypted at rest,
  recovery codes hashed, codes shown exactly once during setup).

## Official campus connection

`Current`: [My campus](campus.md) supports a private, bidirectionally unique Tongji identity binding with explicit confirmation, unbind and atomic replacement. This is separate from forum OAuth login. School access/refresh tokens are server-side encrypted credentials; expired refresh authorization reserves the identity and prompts reauthorization. Forum account closure clears campus credentials before invalidating the account.

## Private user notes

`Current`: A signed-in user can edit a private note from another user's Web profile/card or App
profile. The note is visible only to its author and displays as `note(display name)` across user-name
surfaces, including topic/reply authors, reply references, profiles, connections, search results,
conversation peers, notification actors, mention candidates, revision editors, moderation reports and
logs, and Web moderation/admin lists. Those actor-shaped payloads carry the current nickname as an
optional field, so the overlay resolves the same display name on Web and App. The display name is the
current nickname, falling back to the username. Usernames used as identifiers, editor mention text,
existing Markdown, exports and public payloads remain canonical. Clearing the note restores the
existing nickname/username fallback. Wiki page contributors are git authors without a forum account,
so notes never apply to them.

Notes are trimmed plain text, up to 64 Unicode characters, without control/formatting characters;
each account can keep up to 1000 notes. Writes are throttled like other write endpoints: exceeding
the `user.note` quota returns HTTP 429 with `Retry-After`. Notes follow numeric user IDs, so
renaming an account does not detach the note. Closing either account erases the relationship.
Clients retrieve notes through
an authenticated, `private, no-store` API, keep them in memory for the current session only, and
refresh on re-entry/focus/resume. Session changes clear the display state and reject old read/write
responses; the feature does not add notes to search indexes, notifications sent to others, public
user caches or offline storage.

Private-note editing waits for a successful read of the current owner’s notes. Loading or failed reads keep editing disabled and offer retry, preventing an unseen existing note from being cleared or overwritten.

## Avatar frames and nickname styles

`Current`: administrator-granted avatar frames and nickname styles can be independently previewed,
equipped and removed in Web and Flutter settings. Hub is the entitlement/equipment source, and
anonymous identities never inherit their owner's cosmetics. See [profile decorations](profile-decorations.md)
for selection, administration, recovery and business-integration boundaries.

## Profile badge display

`Current` — Site managers can upload SVG, PNG, WebP or GIF artwork from `/admin/badges`.
Existing embedded `/static/badges/` paths and image links remain editable. Uploads create
unique `/static/badges/normalized/<uuid>` paths through `/api/admin/badge-asset`; saving binds the asset to the badge, while
unsaved previews expire after 24 hours and unreferenced replaced/deleted artwork is reclaimed.
SVG is rendered to PNG using the same bounded, self-contained vector policy as avatar frames;
New badge uploads are centered and uniformly scaled by visible alpha content to the system
artwork's ink radius of 10/24. Transparent margins and rectangular source canvases do not
shrink the visible logo. Static artwork is stored as a 512 px transparent PNG. GIFs use one
shared viewport across all composited frames, retain frame delays and loop count, and render
at up to 256 px subject to the composited-canvas pixel budget. This prevents per-frame scale or position
jumps; GIF palette quantization reserves transparency for the normalized padding. Completely
transparent badges are rejected. Badge artwork has no square or transparent-center requirement.
The editor previews avatar wear and the profile badge on light and dark backgrounds; uploading
blocks save/close and an upload failure preserves the existing draft for retry.


`Current` — Users independently choose one avatar badge and zero to five public
profile-card badges in an explicit order. Unconfigured profiles retain their first
five earned badges; saving an empty selection hides the card badges. Only active,
owned badges can be selected, and revoked or disabled badges disappear from the
selection. Web settings show each badge once with its enabled checkbox; selected
badges can be dragged to change their order. The complete earned-badge collection
remains available separately.
Avatar badge chips use each badge's preset background in light and dark themes.
System badge artwork is normalized to one optical size, and the icon area is a fixed
share of the chip, so every system icon keeps the same even margin inside the circular
chip at every avatar size instead of reaching its rim. Legacy custom badges (un-normalized UUID assets under `/static/badges/` and any icon URL
outside that directory) keep their original framing: a 2px inset in the web chip
and a 60% artwork box in the mobile medallion, since their artwork often fills its
canvas edge to edge. New `normalized/` uploads carry the same optical margin as system artwork
and use the same 88% Web avatar-chip area and 70% mobile medallion artwork box. Existing
URLs are never overwritten; re-upload legacy artwork to apply normalization. Badge responses append an artwork version
(`?v=<n>`) to built-in `/static/badges/` icon URLs, so redrawn artwork reaches
users despite the long `/static` browser cache.


### Native Apple sign-in

`Current`: iOS uses AuthenticationServices and Apple's native sign-in button. Password, Google,
GitHub and Tongji remain available. Apple requests no name or email scope. A user first signs in
using an existing method and connects Apple in account settings; an unbound Apple identity cannot
register or merge a forum account. The stable Apple subject binds to exactly one numeric forum user,
with at most one Apple identity per owner. Frozen, closed and agent accounts are rejected.

`POST /api/auth/apple/exchange` validates the Apple signature, issuer, bundle audience, expiry and
hashed nonce, consumes the native one-use code, verifies its exchange identity, and issues the forum
session. `POST /api/auth/apple/bind` additionally requires the owner's authenticated writable session
and CSRF protection. Neither endpoint returns Apple tokens. Unlink uses the existing provider endpoint.

Apple is an explicit exception to the no-unused-provider-credentials rule: its refresh grant is
stored encrypted under an account-scoped purpose solely for revocation. GitHub/Google credentials
remain discarded. Unlink and account closure revoke Apple authorization and remove the grant; a
provider failure leaves the local state retryable. Apple subject plus the forum session jti are stored
in device Keychain to check native credential revocation at startup/foreground and system notices.
Revocation invalidates only that Apple-authenticated session, not a subsequent password or social session.

`Partial`: production credentials, physical-device login/bind/cancel/revoke/delete acceptance and
Apple review must be verified for the delivered candidate. See [release operations](../operations/mobile-releases.md)
and [the Apple login decision](../decisions/0041-native-apple-login-and-revocation.md).
