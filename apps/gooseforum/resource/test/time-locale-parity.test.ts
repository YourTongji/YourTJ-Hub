// @vitest-environment happy-dom
import { readFileSync } from 'node:fs'
import { resolve } from 'node:path'
import { afterEach, describe, expect, test, vi } from 'vitest'
import de from '../src/locales/de'
import en from '../src/locales/en'
import ja from '../src/locales/ja'
import zh from '../src/locales/zh'
import { timeAgo } from '../src/runtime/format'
import { i18n, setLocale, supportedLocales, type Locale } from '../src/runtime/i18n'

const locales: Record<Locale, { time: Record<string, string> }> = { zh, en, ja, de }

function goTimeMessages(locale: Locale) {
  const path = resolve(__dirname, '../../app/bundles/i18n/locales', `${locale}.json`)
  const messages = JSON.parse(readFileSync(path, 'utf8')) as Record<string, string>
  return Object.fromEntries(
    Object.entries(messages)
      .filter(([key]) => key.startsWith('time.'))
      .map(([key, value]) => [key.slice('time.'.length), value]),
  )
}

describe('relative time copy stays aligned between Go SSR and Web locales', () => {
  test.each([...supportedLocales])('%s time.* keys and values match', (locale) => {
    expect(goTimeMessages(locale)).toEqual(locales[locale].time)
  })
})

describe('timeAgo singular and plural forms', () => {
  const priorLocale = i18n.global.locale.value
  afterEach(() => {
    vi.useRealTimers()
    i18n.global.locale.value = priorLocale
  })

  test.each([
    ['en', '1 minute ago', '2 minutes ago', '1 hour ago', '2 hours ago', '1 day ago', '2 days ago'],
    ['de', 'vor 1 Minute', 'vor 2 Minuten', 'vor 1 Stunde', 'vor 2 Stunden', 'vor 1 Tag', 'vor 2 Tagen'],
    ['zh', '1 分钟前', '2 分钟前', '1 小时前', '2 小时前', '1 天前', '2 天前'],
    ['ja', '1 分前', '2 分前', '1 時間前', '2 時間前', '1 日前', '2 日前'],
  ] as const)('%s', async (locale, minuteOne, minuteMany, hourOne, hourMany, dayOne, dayMany) => {
    await setLocale(locale)
    vi.useFakeTimers()
    const now = new Date('2026-12-19T12:00:00Z')
    vi.setSystemTime(now)
    const ago = (ms: number) => new Date(now.getTime() - ms).toISOString()
    expect(timeAgo(ago(60 * 1000))).toBe(minuteOne)
    expect(timeAgo(ago(2 * 60 * 1000))).toBe(minuteMany)
    expect(timeAgo(ago(60 * 60 * 1000))).toBe(hourOne)
    expect(timeAgo(ago(2 * 60 * 60 * 1000))).toBe(hourMany)
    expect(timeAgo(ago(24 * 60 * 60 * 1000))).toBe(dayOne)
    expect(timeAgo(ago(2 * 24 * 60 * 60 * 1000))).toBe(dayMany)
  })
})
