const levels = [
  'rewards.tea0', 'rewards.tea1', 'rewards.tea2', 'rewards.tea3',
  'rewards.tea4', 'rewards.tea5', 'rewards.tea6',
]
export const levelLabel = (level: number) => levels[level] ?? levels[0]

const outcomes: Record<string, string> = {
  booked: 'rewards.booked',
  delivered: 'rewards.delivered',
  declined: 'rewards.declined',
  refunded: 'rewards.refunded',
}
export const receiptLabel = (status: string) => outcomes[status] ?? 'rewards.pending'
