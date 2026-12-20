import { watch } from 'vue'
import { rewardActivity } from './api'

// Only visible, focused clients send observations. The server measures elapsed
// time and shares one allowance across tabs, sessions and anonymous personas.
export function useRewardActivity(owner: () => number) {
  watch(owner, (id, _, cleanup) => {
    if (!id || typeof document === 'undefined') return
    let completeDay = -1
    let busy = false
    const observe = async () => {
      const day = Math.floor((Date.now() + 8 * 3600000) / 86400000)
      if (busy || day === completeDay || document.hidden || !document.hasFocus()) return
      busy = true
      try {
        if ((await rewardActivity()).status === 'complete') completeDay = day
      } catch {
        // Optional observations never interrupt composing, navigation or login.
      } finally {
        busy = false
      }
    }
    const timer = window.setInterval(observe, 15000)
    window.addEventListener('focus', observe)
    document.addEventListener('visibilitychange', observe)
    cleanup(() => {
      window.clearInterval(timer)
      window.removeEventListener('focus', observe)
      document.removeEventListener('visibilitychange', observe)
    })
    void observe()
  }, { immediate: true })
}
