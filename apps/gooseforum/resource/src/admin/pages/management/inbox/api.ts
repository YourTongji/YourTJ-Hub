import type {
  InboxAudiencePreview, InboxAudienceSpec, InboxCampaignAction, InboxCampaignPage,
  InboxCampaignReceipt, InboxCampaignRecord, InboxCampaignSpec, InboxEditorOptions,
  InboxMessageInput, InboxMessageView, InboxTestReceipt, InboxPrepare, InboxConfirmation, InboxDecision, InboxReport, InboxPublisherReport, InboxRecipientQuery, InboxRecipientReport,
} from '@gooseforum/client'
import { postJson } from '@/admin/runtime/api'

const base = '/api/admin/inbox-mail'
export const campaigns = {
  report: (id: number, cursor = 0) => postJson<InboxReport | InboxPublisherReport>(`${base}/campaigns/report`, { id, cursor }),
  recipient: (query: InboxRecipientQuery) => postJson<InboxRecipientReport>(`${base}/campaigns/recipient`, query),
  list: (cursor = 0) => postJson<InboxCampaignPage>(`${base}/campaigns/list`, { cursor }),
  detail: (id: number) => postJson<InboxCampaignRecord>(`${base}/campaigns/detail`, { id }),
  options: () => postJson<InboxEditorOptions>(`${base}/campaigns/options`),
  create: (requestId: string, spec: InboxCampaignSpec) =>
    postJson<InboxCampaignReceipt>(`${base}/campaigns/create`, { requestId, spec }),
  update: (id: number, revision: number, spec: InboxCampaignSpec) =>
    postJson<InboxCampaignReceipt>(`${base}/campaigns/update`, { id, revision, spec }),
  audience: (audience: InboxAudienceSpec) => postJson<InboxAudiencePreview>(`${base}/audience-preview`, audience),
  message: (input: InboxMessageInput) => postJson<InboxMessageView>(`${base}/message-preview`, input),
  test: (input: InboxCampaignAction) => postJson<InboxTestReceipt>(`${base}/campaigns/test-send`, input),
  prepare: (input: InboxPrepare) => postJson<InboxConfirmation>(`${base}/campaigns/prepare`, input),
  decide: (action: InboxPrepare['action'], input: InboxDecision) =>
    postJson<InboxCampaignReceipt>(`${base}/campaigns/${action}`, input),
}
