<script setup lang="ts">
import TongjiRegistration from '@/site/components/TongjiRegistration.vue'
import { computed, onMounted, onUnmounted, reactive, ref } from 'vue'
import { LoaderCircle, RefreshCw, Languages, Mail, Moon, ShieldCheck, Sun, UserRound } from '@lucide/vue'
import { useI18n } from 'vue-i18n'
import TongjiLoginButton from '@/site/components/TongjiLoginButton.vue'
import PasswordInput from '@/site/components/PasswordInput.vue'
import SiteSelect from '@/site/components/SiteSelect.vue'
import { ApiResponseError, forgotPassword, getCaptcha, getPasskeyStatus, login, loginWithPasskey, register, verifyTotp } from '@/runtime/api'
import { resolveApiMessage } from '@/runtime/api-message'
import { queueFlashMessage } from '@/runtime/flash-message'
import { setLocale, supportedLocales, type Locale } from '@/runtime/i18n'
import { useSiteTheme, setThemePreference } from '@/runtime/site-theme'
import { safeUrl } from '@/runtime/safe-url'
import type { LayoutPayload, LoginPageProps } from '@gooseforum/client'

const page = defineProps<{
  layout: LayoutPayload
  props: LoginPageProps
}>()

type Mode = 'login' | 'register' | 'forgot'

const { t, locale } = useI18n()
const { isDark } = useSiteTheme()
const mode = ref<Mode>(page.props.initialMode || 'login')
// issue #1278：站点关闭验证码时（payload 缺省按开启处理）不渲染验证码区、
// 不做必填校验、不请求验证码，请求也不带 captchaId/captchaCode。
const captchaRequired = computed(() => page.props.captchaRequired !== false)
// issue #643：空白名单时后端（存量配置行缺键）会把 allowedDomains 序列化为
// null，setup 直接解引用曾导致整页白屏；归一化为数组后再使用。
const allowedDomains = computed(() => page.props.allowedDomains ?? [])
const selectedEmailDomain = ref(allowedDomains.value[0] || '')
const emailDomainOptions = allowedDomains.value.map((domain) => ({ value: domain, label: `@${domain}` }))
const langMenuOpen = ref(false)
let langCloseTimer: number | undefined
const twoFactorPending = ref(false)
const totpCode = ref('')
const captchaImg = ref('')
const captchaId = ref('')
const captchaLoading = ref(false)
const captchaError = ref<{ apiMessage?: string }>()
let captchaGeneration = 0
const captchaUnavailable = computed(() => captchaRequired.value && (captchaLoading.value || !captchaId.value))
const notice = ref('')
const error = ref('')
const registerErrorCode = ref('')
const passkeyEnabled = ref(false)
const loading = reactive({
  login: false,
  passkey: false,
  register: false,
  forgot: false,
  totp: false,
})

const loginForm = reactive({
  username: '',
  password: '',
  captcha: '',
})

const registerForm = reactive({
  username: '',
  email: '',
  password: '',
  confirmPassword: '',
  captcha: '',
  agree: false,
  website: '',
})

const forgotForm = reactive({
  email: '',
  captcha: '',
  website: '',
})

const passwordSignupOpen = computed(() => (page.props.passwordSignupState ?? 'open') === 'open')
const registerFieldError = computed(() => {
  if (registerErrorCode.value === 'auth.username.exists') return 'username'
  if (registerErrorCode.value === 'auth.email.exists') return 'email'
  return ''
})
const signupUnavailableMessage = computed(() => {
  const codes: Record<string, string | undefined> = { disabled: 'auth.signupDisabled', daily_limit: 'auth.register.dailyQuota', mail_unavailable: 'auth.mail.notConfigured' }
  const code = codes[page.props.passwordSignupState ?? 'unavailable']
  return code ? resolveApiMessage({ messageCode: code }, t('auth.registrationUnavailable')) : t('auth.registrationUnavailable')
})
function reloadSignupAvailability() {
  const query = new URLSearchParams({ register: 'true', redirect: homeUrl.value, lang: locale.value })
  window.location.assign(`/login?${query}`)
}

const title = computed(() => {
  if (mode.value === 'register') return t('auth.registerTitle')
  if (mode.value === 'forgot') return t('auth.forgotTitle')
  return t('auth.loginTitle')
})

const subtitle = computed(() => {
  if (mode.value === 'register') return t('auth.registerSubtitle')
  if (mode.value === 'forgot') return t('auth.forgotSubtitle')
  return t('auth.loginSubtitle')
})

const showTongji = computed(() => mode.value !== 'forgot' && page.props.tongjiReady && !!page.props.tongjiUrl)
const tongjiNotice = computed(() => {
  switch (page.props.tongjiNotice) {
    case 'unavailable': return t('auth.tongjiUnavailable')
    case 'accountExists': return t('auth.tongjiAccountExists')
    case 'signupDisabled': return t('auth.tongjiSignupDisabled')
    case 'accountUnavailable': return t('auth.tongjiAccountUnavailable')
    case 'failed': return t('auth.tongjiFailed')
    default: return ''
  }
})
// 忘记密码页与 oauthNotice 注册引导页不展示第三方登录入口：后者是被 OAuth
// 回调按 #531 明确送来密码注册的身份，再点 GitHub/Google 会原样回到本页
// （PR #552 review P2：避免「按提示注册，却再次回到同一页」的可见循环）。
const showSocial = computed(() => mode.value !== 'forgot' && !(page.props.oauthNotice && mode.value === 'register'))
// 仅允许站内相对路径跳转，拒绝 javascript:、//host 及任何含反斜杠的值
// （浏览器会将 \ 归一化为 /，/\evil.com 会被解析为跨域地址，服务端已同步校验）
const homeUrl = computed(() => {
  const target = page.props.redirectUrl || '/'
  if (!target.startsWith('/') || target.startsWith('//') || target.includes('\\')) return '/'
  if (target.length > 1 && target[1] === '/') return '/'
  return target
})
const otherLoginUrl = computed(() => `/login?redirect=${encodeURIComponent(homeUrl.value)}`)
// 与 AppShell 同一契约：仅 brandType === 'image' 且 URL 通过 safeUrl 消毒时采用
// 管理端自定义品牌图；默认字标按主题切换（浅色 Light 黑字 / 深色 Dark 白字）。
// 历史脏配置（brandType=default 但 brandImage 残留旧浅色 PNG）不再短路主题切换。
const brandImage = computed(() => {
  const custom = page.layout.site.brandType === 'image' ? safeUrl(page.layout.site.brandImage, 'image') : ''
  return custom || (isDark.value ? '/static/pic/brand-default-dark.webp' : '/static/pic/brand-default.webp')
})

onMounted(() => {
  if (page.props.tongjiRegistration) return
  refreshCaptcha()
  void getPasskeyStatus().then((status) => {
    passkeyEnabled.value = status.enabled
      && window.isSecureContext
      && !!navigator.credentials
      && typeof PublicKeyCredential !== 'undefined'
  }).catch(() => {
    passkeyEnabled.value = false
  })
})

function switchMode(next: Mode) {
  if (next === mode.value) return
  captchaGeneration++
  captchaLoading.value = false
  captchaError.value = undefined
  mode.value = next
  error.value = ''
  registerErrorCode.value = ''
  notice.value = ''
  void refreshCaptcha()
}

onUnmounted(() => { captchaGeneration++ })

async function refreshCaptcha() {
  if (!captchaRequired.value || captchaLoading.value) return
  const generation = ++captchaGeneration
  captchaLoading.value = true
  try {
    const captcha = await getCaptcha()
    if (generation !== captchaGeneration) return
    if (!captcha.captchaId || !captcha.captchaImg) throw new Error(t('auth.validation.captchaLoadFailed'))
    if (captcha.captchaId !== captchaId.value) {
      loginForm.captcha = ''
      registerForm.captcha = ''
      forgotForm.captcha = ''
    }
    captchaId.value = captcha.captchaId
    captchaImg.value = captcha.captchaImg
    captchaError.value = undefined
  } catch (err) {
    if (generation !== captchaGeneration) return
    captchaError.value = err instanceof ApiResponseError ? { apiMessage: err.message } : {}
  } finally {
    if (generation === captchaGeneration) captchaLoading.value = false
  }
}

async function handleLogin() {
  if (twoFactorPending.value) {
    await handleTotpVerify()
    return
  }
  if (captchaUnavailable.value) return
  if (!loginForm.username || !loginForm.password || (captchaRequired.value && !loginForm.captcha)) {
    error.value = t('auth.validation.loginRequired')
    return
  }
  loading.login = true
  error.value = ''
  try {
    const result = await login(loginForm.username, loginForm.password, captchaId.value, loginForm.captcha)
    if (result.twoFactorRequired) {
      twoFactorPending.value = true
      notice.value = t('auth.validation.twoFactorRequired')
      return
    }
    window.location.href = homeUrl.value
  } catch (err) {
    error.value = errorMessage(err, t('auth.validation.loginFailed'))
    loginForm.captcha = ''
    refreshCaptcha()
  } finally {
    loading.login = false
  }
}

async function handlePasskeyLogin() {
  if (loading.passkey) return
  loading.passkey = true
  error.value = ''
  try {
    await loginWithPasskey()
    window.location.href = homeUrl.value
  } catch (err) {
    error.value = errorMessage(err, t('auth.passkeyError'))
  } finally {
    loading.passkey = false
  }
}

async function handleTotpVerify() {
  if (!totpCode.value) {
    error.value = t('auth.validation.twoFactorRequired')
    return
  }
  loading.totp = true
  error.value = ''
  try {
    await verifyTotp(totpCode.value)
    window.location.href = homeUrl.value
  } catch (err) {
    error.value = errorMessage(err, t('api.totpVerifyFailed'))
    totpCode.value = ''
  } finally {
    loading.totp = false
  }
}

function backToPasswordLogin() {
  twoFactorPending.value = false
  totpCode.value = ''
  notice.value = ''
  error.value = ''
}

async function handleRegister() {
  if (captchaUnavailable.value) return
  if (!passwordSignupOpen.value) return
  if (!registerForm.username || !registerForm.email || !registerForm.password || (captchaRequired.value && !registerForm.captcha)) {
    error.value = t('auth.validation.registerRequired')
    return
  }
  const enteredEmail = registerForm.email.trim()
  let email = enteredEmail
  if (allowedDomains.value.length) {
    const parts = enteredEmail.split('@')
    const prefix = parts[0]
    if (!prefix || parts.length > 2 || /\s/.test(enteredEmail) || (parts.length === 2 && !parts[1])) {
      error.value = t('server.auth.emailDomain.invalid')
      return
    }
    const requestedDomain = parts.length === 2 ? parts[1] : selectedEmailDomain.value
    const domain = allowedDomains.value.find(candidate => candidate.toLowerCase() === requestedDomain.toLowerCase())
    if (!domain) {
      error.value = t('server.auth.emailDomain.notAllowed')
      return
    }
    // Keep the prefix + selector consistent even when a full address was pasted.
    // The server still owns domain admission and complete email validation.
    selectedEmailDomain.value = domain
    registerForm.email = prefix
    email = `${prefix}@${domain.toLowerCase()}`
  }
  if (registerForm.password !== registerForm.confirmPassword) {
    error.value = t('auth.validation.passwordMismatch')
    return
  }
  if ((page.props.termsOfServiceEnabled || page.props.privacyPolicyEnabled) && !registerForm.agree) {
    error.value = page.props.termsOfServiceEnabled && page.props.privacyPolicyEnabled
      ? t('auth.validation.termsRequired')
      : page.props.termsOfServiceEnabled
        ? t('auth.validation.termsOnlyRequired')
        : t('auth.validation.privacyOnlyRequired')
    return
  }
  loading.register = true
  error.value = ''
  registerErrorCode.value = ''
  try {
    const message = await register(registerForm.username, email, registerForm.password, captchaId.value, registerForm.captcha, String(locale.value), registerForm.website)
    queueFlashMessage(message || t('auth.validation.registerSuccess'), 'success')
    window.location.href = homeUrl.value
  } catch (err) {
    error.value = errorMessage(err, t('auth.validation.registerFailed'))
    registerErrorCode.value = messageCodeOf(err)
    registerForm.captcha = ''
    refreshCaptcha()
  } finally {
    loading.register = false
  }
}

async function handleForgot() {
  if (captchaUnavailable.value) return
  if (!forgotForm.email || (captchaRequired.value && !forgotForm.captcha)) {
    error.value = t('auth.validation.forgotRequired')
    return
  }
  loading.forgot = true
  error.value = ''
  try {
    notice.value = await forgotPassword(forgotForm.email, captchaId.value, forgotForm.captcha, forgotForm.website)
    forgotForm.captcha = ''
    refreshCaptcha()
  } catch (err) {
    error.value = err instanceof TypeError
      ? t('auth.validation.resetEmailNetworkRetry')
      : errorMessage(err, t('auth.validation.resetEmailFailed'))
    forgotForm.captcha = ''
    refreshCaptcha()
  } finally {
    loading.forgot = false
  }
}

function setLangMenu(open: boolean) {
  window.clearTimeout(langCloseTimer)
  langCloseTimer = undefined
  langMenuOpen.value = open
}

function closeLangMenuSoon() {
  window.clearTimeout(langCloseTimer)
  langCloseTimer = window.setTimeout(() => {
    langMenuOpen.value = false
  }, 120)
}

function setLang(lang: Locale) {
  setLocale(lang)
  langMenuOpen.value = false
}

function errorMessage(err: unknown, fallback: string) {
  return err instanceof Error && err.message ? err.message : fallback
}

function messageCodeOf(err: unknown) {
  if (!err || typeof err !== 'object' || !('messageCode' in err)) return ''
  return typeof err.messageCode === 'string' ? err.messageCode : ''
}

function onToggleTheme() {
  // Toggle between light and dark (manual mode)
  setThemePreference(isDark.value ? 'light' : 'dark')
}
</script>

<template>
  <TongjiRegistration v-if="props.tongjiRegistration" :terms="props.termsOfServiceEnabled" :privacy="props.privacyPolicyEnabled" />
  <main v-else class="login-main relative min-h-screen [overflow-wrap:anywhere] overflow-hidden bg-base-100 text-base-content sm:bg-base-200 sm:px-6 sm:py-8 lg:px-8">
    <!-- 波点静态背景：纯 CSS 点阵，无动画，零 GPU 开销 -->
    <div class="pointer-events-none absolute inset-0 z-0" aria-hidden="true">
      <div class="gf-dot-grid absolute inset-0" />
    </div>

    <div class="absolute right-3 top-3 z-30 flex items-center gap-1 sm:right-4 sm:top-4">
      <div
        class="relative"
        @mouseenter="setLangMenu(true)"
        @mouseleave="closeLangMenuSoon()"
        @focusin="setLangMenu(true)"
        @focusout="closeLangMenuSoon()"
      >
        <button
          type="button"
          class="inline-flex h-9 w-9 items-center justify-center rounded-full text-icon-muted transition-colors duration-150 hover:bg-base-300 hover:text-base-content"
          :aria-label="t('shell.switchLanguage')"
          :title="t('shell.switchLanguage')"
          :aria-expanded="langMenuOpen"
          @click="langMenuOpen = !langMenuOpen"
        >
          <Languages class="h-5 w-5" />
        </button>
        <Transition name="gf-menu">
          <div v-if="langMenuOpen" class="absolute right-0 top-full z-[70] w-36 pt-2">
            <div class="gf-menu-surface overflow-hidden py-1">
              <button
                v-for="item in supportedLocales"
                :key="item"
                class="block w-full px-3 py-1.5 text-left text-sm transition-colors duration-150 hover:bg-base-200"
                :class="locale === item ? 'font-semibold text-primary' : 'text-base-content/75'"
                type="button"
                @click="setLang(item)"
              >
                {{ t(`locale.${item}`) }}
              </button>
            </div>
          </div>
        </Transition>
      </div>
      <button
        type="button"
        class="inline-flex h-9 w-9 items-center justify-center rounded-full text-icon-muted transition-colors duration-150 hover:bg-base-300 hover:text-base-content"
        :aria-label="t(isDark ? 'auth.switchToLight' : 'auth.switchToDark')"
        :title="t(isDark ? 'auth.switchToLight' : 'auth.switchToDark')"
        @click="onToggleTheme"
      >
        <Sun v-if="isDark" class="h-5 w-5" />
        <Moon v-else class="h-5 w-5" />
      </button>
    </div>

    <section class="relative z-10 mx-auto flex min-h-screen w-full max-w-[880px] flex-col items-center justify-center sm:min-h-[calc(100vh-4rem)]">
      <div class="login-card gf-card grid w-full grid-cols-1 overflow-hidden border-0 shadow-none sm:border sm:shadow-[0_8px_40px_-24px_rgb(0_0_0/calc(var(--gf-depth)*0.35))] md:grid-cols-2">
        <div class="login-column flex min-w-0 flex-col [overflow-wrap:anywhere] justify-center px-4 py-8 sm:min-h-[470px] sm:px-8 sm:py-6">
          <!-- 移动端品牌区：桌面双栏的右栏品牌内容以顶部品牌头呈现（白龙茶/乌龙茶缩放后置于标语两侧） -->
          <div v-if="showSocial" class="mobile-auth-brand mb-8 md:hidden">
            <div class="mobile-auth-brand-row flex items-center justify-center gap-2">
              <figure class="mt-8 shrink-0">
                <img src="/static/pic/tea-white.webp" :alt="t('auth.teaWhite')" class="mx-auto h-20 w-auto -scale-x-100" />
                <figcaption class="mt-1.5 text-center text-xs font-semibold text-base-content/55">{{ t('auth.teaWhite') }}</figcaption>
              </figure>
              <div class="mobile-auth-brand-copy flex min-w-0 flex-col items-center text-center">
                <img :src="brandImage" :alt="page.layout.site.name" class="h-10 w-auto object-contain" />
                <p class="mt-3 text-xl font-bold leading-snug tracking-tight text-base-content">{{ t('auth.panelTagline') }}</p>
                <p class="mt-1 text-xs leading-5 text-base-content/45">{{ t('auth.panelTaglineSource') }}</p>
              </div>
              <figure class="mt-8 shrink-0">
                <img src="/static/pic/tea-dark.webp" :alt="t('auth.teaDark')" class="mx-auto h-20 w-auto" />
                <figcaption class="mt-1.5 text-center text-xs font-semibold text-base-content/55">{{ t('auth.teaDark') }}</figcaption>
              </figure>
            </div>
          </div>

          <div class="mb-4">
            <h1 class="text-[27px] font-bold leading-tight tracking-tight text-base-content">{{ title }}</h1>
            <p class="mt-1.5 text-sm leading-6 text-base-content/55">{{ subtitle }}</p>
          </div>

          <div v-if="mode !== 'forgot'" class="gf-segmented mb-6 grid-cols-2">
            <button type="button" class="gf-segmented-item h-auto min-h-8 whitespace-normal py-1 text-center" :class="mode === 'login' ? 'gf-segmented-item-active' : 'gf-segmented-item-idle'" @click="switchMode('login')">{{ t('shell.login') }}</button>
            <button type="button" class="gf-segmented-item h-auto min-h-8 whitespace-normal py-1 text-center" :class="mode === 'register' ? 'gf-segmented-item-active' : 'gf-segmented-item-idle'" @click="switchMode('register')">{{ t('shell.register') }}</button>
          </div>

          <p v-if="tongjiNotice" class="gf-status-message gf-status-message-error mb-4">{{ tongjiNotice }}</p>
          <p v-if="error && !registerFieldError" id="auth-form-error" role="alert" class="gf-status-message gf-status-message-error mb-4">{{ error }}</p>
          <p v-if="captchaError" id="auth-captcha-error" role="alert" class="gf-status-message gf-status-message-error mb-4">
            {{ captchaError.apiMessage || t('auth.validation.captchaLoadFailed') }}
            <button type="button" class="font-semibold underline" :disabled="captchaLoading" @click="refreshCaptcha">
              {{ t('auth.refreshCaptcha') }}
            </button>
          </p>
          <p v-if="notice" class="gf-status-message gf-status-message-success mb-4">{{ notice }}</p>
          <div v-if="page.props.oauthNotice && mode === 'register'" class="gf-status-message gf-status-message-info mb-4">
            <p>{{ t('auth.oauthNoAccount') }}</p>
            <a data-oauth-other-login :href="otherLoginUrl" class="mt-2 inline-block font-semibold underline">{{ t('auth.oauthOtherLogin') }}</a>
          </div>

          <form v-if="mode === 'login' && twoFactorPending" class="space-y-3" @submit.prevent="handleTotpVerify">
            <div class="flex items-center gap-2 text-sm font-semibold text-base-content">
              <ShieldCheck class="h-4 w-4 text-primary" />
              {{ t('auth.twoFactorTitle') }}
            </div>
            <p class="text-sm text-base-content/55">{{ t('auth.twoFactorDescription') }}</p>
            <label class="block">
              <span class="sr-only">{{ t('auth.twoFactorCode') }}</span>
              <input
                v-model="totpCode"
                class="gf-input text-center text-lg tracking-[0.4em]"
                :placeholder="t('auth.twoFactorCode')"
                inputmode="text"
                autocomplete="one-time-code"
                autocapitalize="characters"
              />
            </label>
            <button type="submit" class="gf-button gf-button-xl gf-button-primary w-full" :disabled="loading.totp">
              <LoaderCircle v-if="loading.totp" class="h-4 w-4 animate-spin" />
              {{ t('auth.twoFactorVerify') }}
            </button>
            <button type="button" class="w-full text-sm font-medium text-base-content/55 hover:text-base-content" @click="backToPasswordLogin">
              {{ t('auth.twoFactorBack') }}
            </button>
          </form>

          <form v-else-if="mode === 'login'" class="space-y-3" @submit.prevent="handleLogin">
            <label class="block">
              <span class="sr-only">{{ t('auth.usernameOrEmail') }}</span>
              <span class="relative block">
                <UserRound class="pointer-events-none absolute left-3 top-1/2 h-4 w-4 -translate-y-1/2 text-base-content/55" />
                <input v-model.trim="loginForm.username" class="gf-input pl-10" :placeholder="t('auth.usernameOrEmail')" autocomplete="username" />
              </span>
            </label>
            <label class="block">
              <span class="sr-only">{{ t('auth.password') }}</span>
              <PasswordInput v-model="loginForm.password" :placeholder="t('auth.password')" autocomplete="current-password" :label="t('auth.password')" />
            </label>
            <div v-if="captchaRequired" class="flex gap-3">
              <input v-model.trim="loginForm.captcha" class="gf-input min-w-0 flex-1" :placeholder="t('auth.captcha')" :aria-label="t('auth.captcha')" :aria-describedby="captchaError ? 'auth-captcha-error' : error ? 'auth-form-error' : undefined" />
              <button type="button" class="relative h-10 w-28 overflow-hidden gf-panel" :disabled="captchaLoading" :aria-busy="captchaLoading" :aria-label="t('auth.refreshCaptcha')" @click="refreshCaptcha">
                <LoaderCircle v-if="captchaLoading" class="mx-auto h-5 w-5 animate-spin text-base-content/55" />
                <img v-else-if="captchaImg" :src="captchaImg" :alt="t('auth.captchaAlt')" class="gf-captcha-image h-full w-full object-cover" />
                <RefreshCw v-else class="mx-auto h-5 w-5 text-base-content/55" />
              </button>
            </div>
            <div class="flex justify-end">
              <button type="button" class="text-sm font-medium text-primary hover:text-primary" @click="switchMode('forgot')">{{ t('auth.forgotPassword') }}</button>
            </div>
            <button type="submit" class="gf-button gf-button-xl gf-button-primary w-full" :disabled="loading.login || captchaUnavailable">
              <LoaderCircle v-if="loading.login" class="h-4 w-4 animate-spin" />
              {{ t('shell.login') }}
            </button>
            <button
              v-if="passkeyEnabled"
              type="button"
              class="gf-button gf-button-xl gf-button-muted w-full"
              :disabled="loading.passkey || loading.login"
              @click="handlePasskeyLogin"
            >
              <LoaderCircle v-if="loading.passkey" class="h-4 w-4 animate-spin" />
              <ShieldCheck v-else class="h-4 w-4" />
              {{ t(loading.passkey ? 'auth.passkeyWorking' : 'auth.passkeyLogin') }}
            </button>
          </form>

          <div v-else-if="mode === 'register' && !passwordSignupOpen" data-testid="signup-availability" class="space-y-3">
            <p role="status" class="gf-status-message gf-status-message-info">{{ signupUnavailableMessage }}</p>
            <button type="button" class="gf-button gf-button-lg gf-button-secondary w-full" @click="reloadSignupAvailability">{{ t('auth.checkSignupAvailability') }}</button>
          </div>
          <form v-else-if="mode === 'register'" class="space-y-3" @submit.prevent="handleRegister">
            <label class="block">
              <span class="sr-only">{{ t('auth.username') }}</span>
              <span class="relative block">
                <UserRound class="pointer-events-none absolute left-3 top-1/2 h-4 w-4 -translate-y-1/2 text-base-content/55" />
                <input v-model.trim="registerForm.username" required :aria-invalid="registerFieldError === 'username' || undefined" :aria-describedby="registerFieldError === 'username' ? 'register-username-error register-username-rules' : 'register-username-rules'" class="gf-input pl-10" :placeholder="t('auth.username')" autocomplete="username" />
              </span>
            </label>
            <p v-if="registerFieldError === 'username'" id="register-username-error" role="alert" class="text-xs font-medium leading-relaxed text-error [overflow-wrap:anywhere]">{{ error }}</p>
            <p id="register-username-rules" class="text-xs leading-relaxed text-base-content/65 [overflow-wrap:anywhere]">{{ t('auth.registrationUsernameRules') }}</p>
            <div class="registration-email">
              <label for="register-email" class="sr-only">{{ t('auth.email') }}</label>
              <span v-if="allowedDomains.length > 0" class="registration-email-control gf-input flex overflow-hidden !p-0 focus-within:border-primary focus-within:ring-4 focus-within:ring-primary/20">
                <span class="relative min-w-0 flex-1">
                  <Mail class="pointer-events-none absolute left-3 top-1/2 h-4 w-4 -translate-y-1/2 text-base-content/55" />
                  <input id="register-email" v-model.trim="registerForm.email" required type="text" inputmode="email" class="h-full w-full bg-transparent pl-10 pr-2 text-base outline-none sm:text-sm" :placeholder="t('auth.emailPrefix')" :aria-invalid="registerFieldError === 'email' || undefined" :aria-describedby="registerFieldError === 'email' ? 'register-email-error' : undefined" />
                </span>
                <span v-if="allowedDomains.length === 1" class="registration-email-domain flex shrink-0 items-center border-l border-line bg-base-200/70 px-3 text-sm font-medium text-base-content/70">
                  @{{ allowedDomains[0] }}
                </span>
                <SiteSelect
                  v-else
                  v-model="selectedEmailDomain"
                  :options="emailDomainOptions"
                  :label="t('auth.emailDomain')"
                  align="end"
                  class="registration-email-domain !h-full !w-auto min-w-[8.5rem] max-w-[55%] shrink-0 !rounded-none !border-0 !border-l !bg-base-200/70 !px-2.5 font-medium !ring-0"
                />
              </span>
              <span v-else class="relative block">
                <Mail class="pointer-events-none absolute left-3 top-1/2 h-4 w-4 -translate-y-1/2 text-base-content/55" />
                <input id="register-email" v-model.trim="registerForm.email" required type="email" class="gf-input pl-10" :placeholder="t('auth.email')" autocomplete="email" :aria-invalid="registerFieldError === 'email' || undefined" :aria-describedby="registerFieldError === 'email' ? 'register-email-error' : undefined" />
              </span>
            </div>
            <p v-if="registerFieldError === 'email'" id="register-email-error" role="alert" class="text-xs font-medium leading-relaxed text-error [overflow-wrap:anywhere]">{{ error }}</p>
            <label class="block">
              <span class="sr-only">{{ t('auth.password') }}</span>
              <PasswordInput v-model="registerForm.password" required description-id="register-password-rules" :placeholder="t('auth.password')" autocomplete="new-password" :label="t('auth.password')" />
            </label>
            <p id="register-password-rules" class="text-xs leading-relaxed text-base-content/65 [overflow-wrap:anywhere]">{{ t('auth.registrationPasswordRules') }}</p>
            <label class="block">
              <span class="sr-only">{{ t('auth.confirmPassword') }}</span>
              <PasswordInput v-model="registerForm.confirmPassword" :placeholder="t('auth.confirmPassword')" autocomplete="new-password" :label="t('auth.confirmPassword')" />
            </label>
            <div v-if="captchaRequired" class="flex gap-3">
              <span class="relative min-w-0 flex-1">
                <input v-model.trim="registerForm.captcha" required class="gf-input" :placeholder="t('auth.captcha')" :aria-label="t('auth.captcha')" :aria-describedby="captchaError ? 'auth-captcha-error' : error && !registerFieldError ? 'auth-form-error' : undefined" />
              </span>
              <button type="button" class="relative h-10 w-28 overflow-hidden gf-panel" :disabled="captchaLoading" :aria-busy="captchaLoading" :aria-label="t('auth.refreshCaptcha')" @click="refreshCaptcha">
                <LoaderCircle v-if="captchaLoading" class="mx-auto h-5 w-5 animate-spin text-base-content/55" />
                <img v-else-if="captchaImg" :src="captchaImg" :alt="t('auth.captchaAlt')" class="gf-captcha-image h-full w-full object-cover" />
                <RefreshCw v-else class="mx-auto h-5 w-5 text-base-content/55" />
              </button>
            </div>
            <label v-if="page.props.termsOfServiceEnabled || page.props.privacyPolicyEnabled" class="flex items-start gap-2 text-sm leading-5 text-base-content/55">
              <input v-model="registerForm.agree" type="checkbox" class="mt-1 h-4 w-4 rounded border-line text-primary focus:ring-primary" />
              <span>
                {{ page.props.termsOfServiceEnabled && page.props.privacyPolicyEnabled ? t('auth.agreeTerms') : page.props.termsOfServiceEnabled ? t('auth.agreeTermsOnly') : t('auth.agreePrivacyOnly') }}
                <a v-if="page.props.termsOfServiceEnabled" href="/terms" target="_blank" rel="noopener noreferrer" class="font-medium text-primary hover:text-primary">{{ t('auth.termsLink') }}</a>
                <template v-if="page.props.termsOfServiceEnabled && page.props.privacyPolicyEnabled">
                  <span class="mx-1 text-base-content/40">·</span>
                </template>
                <a v-if="page.props.privacyPolicyEnabled" href="/privacy" target="_blank" rel="noopener noreferrer" class="font-medium text-primary hover:text-primary">{{ t('auth.privacyLink') }}</a>
              </span>
            </label>
            <input v-model="registerForm.website" type="text" class="hidden" tabindex="-1" autocomplete="off" aria-hidden="true" />
            <button type="submit" class="gf-button gf-button-xl gf-button-neutral w-full" :disabled="loading.register || captchaUnavailable">
              <LoaderCircle v-if="loading.register" class="h-4 w-4 animate-spin" />
              {{ t('auth.createAccount') }}
            </button>
          </form>

          <form v-else class="space-y-3.5" @submit.prevent="handleForgot">
            <label class="block">
              <span class="relative block">
                <Mail class="pointer-events-none absolute left-3 top-1/2 h-4 w-4 -translate-y-1/2 text-base-content/55" />
                <input v-model.trim="forgotForm.email" type="email" class="gf-input pl-10" :placeholder="t('auth.registeredEmail')" autocomplete="email" />
              </span>
            </label>
            <div v-if="captchaRequired" class="flex gap-3">
              <input v-model.trim="forgotForm.captcha" class="gf-input min-w-0 flex-1" :placeholder="t('auth.captcha')" :aria-label="t('auth.captcha')" :aria-describedby="captchaError ? 'auth-captcha-error' : error ? 'auth-form-error' : undefined" />
              <button type="button" class="relative h-10 w-28 overflow-hidden gf-panel" :disabled="captchaLoading" :aria-busy="captchaLoading" :aria-label="t('auth.refreshCaptcha')" @click="refreshCaptcha">
                <LoaderCircle v-if="captchaLoading" class="mx-auto h-5 w-5 animate-spin text-base-content/55" />
                <img v-else-if="captchaImg" :src="captchaImg" :alt="t('auth.captchaAlt')" class="gf-captcha-image h-full w-full object-cover" />
                <RefreshCw v-else class="mx-auto h-5 w-5 text-base-content/55" />
              </button>
            </div>
            <input v-model="forgotForm.website" type="text" class="hidden" tabindex="-1" autocomplete="off" aria-hidden="true" />
            <button type="submit" class="gf-button gf-button-xl gf-button-primary w-full" :disabled="loading.forgot || captchaUnavailable">
              <LoaderCircle v-if="loading.forgot" class="h-4 w-4 animate-spin" />
              {{ t('auth.sendResetEmail') }}
            </button>
            <button type="button" class="w-full text-sm font-medium text-primary hover:text-primary" @click="switchMode('login')">{{ t('auth.backToLogin') }}</button>
          </form>
        </div>

        <aside class="relative hidden overflow-hidden border-t border-line md:block md:border-l md:border-t-0">
          <div class="absolute inset-0 bg-gradient-to-br from-primary/20 via-info/5 to-base-100" />
          <div class="pointer-events-none absolute -right-24 -top-24 h-72 w-72 rounded-full bg-primary/15 blur-3xl" />
          <div class="pointer-events-none absolute -bottom-32 -left-20 h-80 w-80 rounded-full bg-info/15 blur-3xl" />

          <div class="relative flex h-full min-h-[470px] flex-col justify-between gap-8 p-8">
            <div>
              <img :src="brandImage" :alt="page.layout.site.name" class="h-10 w-auto object-contain" />
              <p class="mt-6 text-2xl font-bold leading-snug tracking-tight text-base-content">{{ t('auth.panelTagline') }}</p>
              <p class="mt-1.5 text-xs leading-5 text-base-content/45">{{ t('auth.panelTaglineSource') }}</p>
            </div>

            <div class="flex items-start justify-center gap-6">
              <figure class="min-w-0">
                <img src="/static/pic/tea-white.webp" :alt="t('auth.teaWhite')" class="mx-auto h-36 w-auto sm:h-44" />
                <figcaption class="mt-2 text-center text-xs font-semibold text-base-content/55">{{ t('auth.teaWhite') }}</figcaption>
              </figure>
              <figure class="min-w-0">
                <img src="/static/pic/tea-dark.webp" :alt="t('auth.teaDark')" class="mx-auto h-36 w-auto sm:h-44" />
                <figcaption class="mt-2 text-center text-xs font-semibold text-base-content/55">{{ t('auth.teaDark') }}</figcaption>
              </figure>
            </div>

            <div v-if="showSocial || showTongji">
              <h2 class="text-xs font-bold uppercase tracking-wide text-base-content/45">{{ t('auth.continueWith') }}</h2>
              <div class="mt-3 space-y-2.5">
                <TongjiLoginButton v-if="showTongji" :href="page.props.tongjiUrl!" :terms="page.props.termsOfServiceEnabled" :privacy="page.props.privacyPolicyEnabled" />
                <template v-if="showSocial">
                  <a v-if="page.props.githubReady === true && page.props.githubUrl" :href="page.props.githubUrl" data-oauth-provider="github" class="gf-button gf-button-lg gf-button-secondary w-full">
                    <svg class="h-5 w-5" viewBox="0 0 24 24" fill="currentColor" aria-hidden="true">
                      <path d="M12 0C5.37 0 0 5.37 0 12c0 5.3 3.44 9.8 8.21 11.39.6.11.79-.26.79-.58v-2.03c-3.34.73-4.04-1.42-4.04-1.42-.55-1.39-1.34-1.76-1.34-1.76-1.09-.75.08-.73.08-.73 1.21.08 1.85 1.24 1.85 1.24 1.07 1.83 2.81 1.3 3.49 1 .11-.78.42-1.3.76-1.6-2.67-.31-5.47-1.34-5.47-5.93 0-1.31.47-2.38 1.24-3.22-.12-.3-.54-1.52.12-3.18 0 0 1.01-.32 3.3 1.23A11.5 11.5 0 0 1 12 6c1.02 0 2.05.14 3.01.4 2.29-1.55 3.3-1.23 3.3-1.23.65 1.66.24 2.88.12 3.18.77.84 1.24 1.91 1.24 3.22 0 4.61-2.81 5.62-5.48 5.92.43.37.81 1.1.81 2.22v3.29c0 .32.19.69.8.58A12.01 12.01 0 0 0 24 12c0-6.63-5.37-12-12-12Z" />
                    </svg>
                    GitHub
                  </a>
                  <button v-else type="button" data-oauth-provider="github" class="gf-button gf-button-lg gf-button-secondary w-full cursor-not-allowed whitespace-normal text-center opacity-70" disabled>
                    {{ t('auth.githubUnavailable') }}
                  </button>

                  <a v-if="page.props.googleReady === true && page.props.googleUrl" :href="page.props.googleUrl" data-oauth-provider="google" class="gf-button gf-button-lg gf-button-secondary w-full">
                    <svg class="h-5 w-5" viewBox="0 0 24 24" aria-hidden="true">
                      <path fill="#4285F4" d="M21.35 12.27c0-.71-.06-1.4-.18-2.05H12v3.88h5.24a4.48 4.48 0 0 1-1.94 2.94v2.45h3.14c1.84-1.7 2.91-4.2 2.91-7.22Z" />
                      <path fill="#34A853" d="M12 21.72c2.64 0 4.86-.87 6.48-2.36l-3.14-2.45c-.87.58-1.98.92-3.34.92-2.56 0-4.73-1.73-5.51-4.06H3.24v2.53A9.79 9.79 0 0 0 12 21.72Z" />
                      <path fill="#FBBC05" d="M6.49 13.77A5.88 5.88 0 0 1 6.18 12c0-.61.11-1.2.31-1.77V7.7H3.24A9.77 9.77 0 0 0 2.2 12c0 1.56.37 3.04 1.04 4.3l3.25-2.53Z" />
                      <path fill="#EA4335" d="M12 6.17c1.44 0 2.73.5 3.75 1.49l2.81-2.81C16.86 3.28 14.64 2.28 12 2.28a9.79 9.79 0 0 0-8.76 5.42l3.25 2.53C7.27 7.9 9.44 6.17 12 6.17Z" />
                    </svg>
                    Google
                  </a>
                  <button v-else type="button" data-oauth-provider="google" class="gf-button gf-button-lg gf-button-secondary w-full cursor-not-allowed whitespace-normal text-center opacity-70" disabled>
                    {{ t('auth.googleUnavailable') }}
                  </button>
                </template>
              </div>
            </div>
          </div>
        </aside>
      </div>

      <div v-if="showSocial || showTongji" class="mb-6 w-full px-4 md:hidden">
        <h2 class="mb-2 text-center text-xs font-bold uppercase tracking-wide text-base-content/45">{{ t('auth.continueWith') }}</h2>
        <TongjiLoginButton v-if="showTongji" :href="page.props.tongjiUrl!" :terms="page.props.termsOfServiceEnabled" :privacy="page.props.privacyPolicyEnabled" class="mb-3" />
        <div v-if="showSocial" class="grid grid-cols-2 gap-2">
          <a v-if="page.props.githubReady === true && page.props.githubUrl" :href="page.props.githubUrl" data-oauth-provider="github" class="gf-button gf-button-md gf-button-secondary w-full">
            <svg class="h-4 w-4" viewBox="0 0 24 24" fill="currentColor" aria-hidden="true">
              <path d="M12 0C5.37 0 0 5.37 0 12c0 5.3 3.44 9.8 8.21 11.39.6.11.79-.26.79-.58v-2.03c-3.34.73-4.04-1.42-4.04-1.42-.55-1.39-1.34-1.76-1.34-1.76-1.09-.75.08-.73.08-.73 1.21.08 1.85 1.24 1.85 1.24 1.07 1.83 2.81 1.3 3.49 1 .11-.78.42-1.3.76-1.6-2.67-.31-5.47-1.34-5.47-5.93 0-1.31.47-2.38 1.24-3.22-.12-.3-.54-1.52.12-3.18 0 0 1.01-.32 3.3 1.23A11.5 11.5 0 0 1 12 6c1.02 0 2.05.14 3.01.4 2.29-1.55 3.3-1.23 3.3-1.23.65 1.66.24 2.88.12 3.18.77.84 1.24 1.91 1.24 3.22 0 4.61-2.81 5.62-5.48 5.92.43.37.81 1.1.81 2.22v3.29c0 .32.19.69.8.58A12.01 12.01 0 0 0 24 12c0-6.63-5.37-12-12-12Z" />
            </svg>
            GitHub
          </a>
          <button v-else type="button" data-oauth-provider="github" class="gf-button gf-button-md gf-button-secondary w-full cursor-not-allowed whitespace-normal text-center opacity-70" disabled>
            {{ t('auth.githubUnavailable') }}
          </button>

          <a v-if="page.props.googleReady === true && page.props.googleUrl" :href="page.props.googleUrl" data-oauth-provider="google" class="gf-button gf-button-md gf-button-secondary w-full">
            <svg class="h-4 w-4" viewBox="0 0 24 24" aria-hidden="true">
              <path fill="#4285F4" d="M21.35 12.27c0-.71-.06-1.4-.18-2.05H12v3.88h5.24a4.48 4.48 0 0 1-1.94 2.94v2.45h3.14c1.84-1.7 2.91-4.2 2.91-7.22Z" />
              <path fill="#34A853" d="M12 21.72c2.64 0 4.86-.87 6.48-2.36l-3.14-2.45c-.87.58-1.98.92-3.34.92-2.56 0-4.73-1.73-5.51-4.06H3.24v2.53A9.79 9.79 0 0 0 12 21.72Z" />
              <path fill="#FBBC05" d="M6.49 13.77A5.88 5.88 0 0 1 6.18 12c0-.61.11-1.2.31-1.77V7.7H3.24A9.77 9.77 0 0 0 2.2 12c0 1.56.37 3.04 1.04 4.3l3.25-2.53Z" />
              <path fill="#EA4335" d="M12 6.17c1.44 0 2.73.5 3.75 1.49l2.81-2.81C16.86 3.28 14.64 2.28 12 2.28a9.79 9.79 0 0 0-8.76 5.42l3.25 2.53C7.27 7.9 9.44 6.17 12 6.17Z" />
            </svg>
            Google
          </a>
          <button v-else type="button" data-oauth-provider="google" class="gf-button gf-button-md gf-button-secondary w-full cursor-not-allowed whitespace-normal text-center opacity-70" disabled>
            {{ t('auth.googleUnavailable') }}
          </button>
        </div>
      </div>
    </section>
  </main>
</template>

<style scoped>
/* Keep the central brand copy readable when text growth makes the two
   decorative figures too wide. At ordinary mobile text sizes it stays inline. */
.mobile-auth-brand,
.registration-email {
  container-type: inline-size;
}
@container (width < 17rem) {
  .mobile-auth-brand-row {
    display: grid;
    grid-template-columns: repeat(2, minmax(0, 1fr));
  }
  .mobile-auth-brand-copy {
    grid-column: 1 / -1;
    grid-row: 1;
  }
  .mobile-auth-brand-row figure {
    margin-top: 1rem;
  }
  .registration-email-control {
    height: auto;
    flex-wrap: wrap;
  }
  .registration-email-control > span:first-child {
    flex-basis: 100%;
    height: 2.75rem;
  }
  .registration-email-control :deep(.registration-email-domain) {
    width: 100% !important;
    min-width: 0;
    max-width: 100%;
    min-height: 2.75rem;
    height: auto !important;
    border-left: 0 !important;
    border-top: var(--gf-border) solid var(--gf-color-line);
  }
}
/* Form actions grow with their translated label at large text sizes. */
.login-main :deep(.gf-button) {
  height: auto;
  min-height: 2.75rem;
  padding-block: 0.5rem;
  white-space: normal;
  overflow-wrap: anywhere;
  text-align: center;
}

/* 波点静态背景：
   - 纯 CSS radial-gradient 点阵（无图片请求，无动画）
   - 径向遮罩边缘淡出，视觉柔和
   - 静态渲染，零 GPU 开销 */
.gf-dot-grid {
  background-image: radial-gradient(
    circle,
    color-mix(in oklch, var(--gf-color-primary) 35%, transparent) 2px,
    transparent 2px
  );
  background-size: 24px 24px;
  mask-image: radial-gradient(ellipse at center, black 20%, transparent 78%);
  -webkit-mask-image: radial-gradient(ellipse at center, black 20%, transparent 78%);
}

/* 移动端（<640px）：表单区以圆角卡片呈现，与波点背景区分；
   卡片上下留白露出波点，白底保证浅色文字清晰可读（Tailwind max-* 变体不可用，用原生媒体查询） */
@media (max-width: 639.98px) {
  .login-main {
    background: var(--gf-color-base-200);
  }

  /* 卡片高度贴合内容，由内容决定；上下留白由 flex 居中自然产生，波点大面积可见 */
  .login-card {
    background: var(--gf-color-base-100);
    border: var(--gf-border) solid var(--gf-color-line);
    border-radius: var(--gf-radius-box);
    box-shadow: 0 8px 32px -24px rgb(15 23 42 / calc(var(--gf-depth) * 0.4));
    margin-block: 1.5rem;
  }
}
</style>
