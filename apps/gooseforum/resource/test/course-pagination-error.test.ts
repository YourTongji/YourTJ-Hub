// @vitest-environment happy-dom
import { afterEach, beforeEach, describe, expect, it, vi } from 'vitest'
import { ApiResponseError, listCourses } from '@/runtime/api'
import { setLocale } from '@/runtime/i18n'

describe('课程目录翻页失败提示', () => {
  const fetchPage = vi.fn<typeof fetch>()
  const retryMessage = '暂时无法加载更多课程，请稍后重试。'

  beforeEach(async () => {
    await setLocale('zh')
    vi.stubGlobal('fetch', fetchPage)
  })

  afterEach(() => vi.unstubAllGlobals())

  it('断网时提示可重试', async () => {
    fetchPage.mockRejectedValueOnce(new TypeError('Failed to fetch'))
    await expect(listCourses({ page: 2 })).rejects.toThrow(retryMessage)
  })

  it.each([502, 503, 504])('无业务错误的 HTTP %i 提示可重试', async (status) => {
    fetchPage.mockResolvedValueOnce(new Response('', { status }))
    await expect(listCourses({ page: 2 })).rejects.toThrow(retryMessage)
  })

  it('临时错误状态码下仍优先展示已知业务错误', async () => {
    fetchPage.mockResolvedValueOnce(Response.json({ code: 1, messageCode: 'course.notFound' }, { status: 503 }))
    await expect(listCourses({ page: 2 })).rejects.toMatchObject({
      name: ApiResponseError.name,
      message: '课程不存在或已被删除。',
      messageCode: 'course.notFound',
    })
  })

  it('普通请求错误保留原有提示', async () => {
    fetchPage.mockResolvedValueOnce(new Response('', { status: 400 }))
    await expect(listCourses({ page: 2 })).rejects.toThrow('HTTP 400')
  })
})
