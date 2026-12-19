import type {
  AnonymousProfileProps,
  CategoryPageProps,
  CourseCatalogPageProps,
  CourseDetailPageProps,
  CourseManagementPageProps,
  CourseReviewModerationPageProps,
  DraftsPageProps,
  ErrorPageProps,
  HomeProps,
  LinksPageProps,
  SkillsPageProps,
  LoginPageProps,
  MessagesPageProps,
  ModerationActionPageProps,
  ModerationPageProps,
  NotificationsPageProps,
  PublishPageProps,
  ResetPasswordPageProps,
  SchedulePageProps,
  SearchPageProps,
  SettingsPageProps,
  SponsorsPageProps,
  TermsPageProps,
  PrivacyPageProps,
  ThemePreviewProps,
  TopicDetailProps,
  UserProfileProps,
  WikiDetailProps,
  WikiHomeProps,
  PagePayload,
} from './payload.js'

export const pageComponents = [
  'home.index',
  'topic.detail',
  'user.profile',
  'anonymous.profile',
  'category.index',
  'links.index',
  'sponsors.index',
  'skills.index',
  'notifications.index',
  'terms.index',
  'privacy.index',
  'messages.index',
  'drafts.index',
  'moderation.index',
  'moderation.action',
  'settings.index',
  'theme.preview',
  'publish.index',
  'search.index',
  'campus.home',
  'campus.map',
  'course.index',
  'course.detail',
  'course.reviewModeration',
  'course.management',
  'course.schedule',
  'auth.login',
  'auth.resetPassword',
  'error.index',
  'wiki.home',
  'wiki.detail',
] as const

export type PageComponent = typeof pageComponents[number]

export interface PagePayloadMap {
  'home.index': HomeProps
  'topic.detail': TopicDetailProps
  'user.profile': UserProfileProps
  'anonymous.profile': AnonymousProfileProps
  'category.index': CategoryPageProps
  'links.index': LinksPageProps
  'skills.index': SkillsPageProps
  'sponsors.index': SponsorsPageProps
  'notifications.index': NotificationsPageProps
  'terms.index': TermsPageProps
  'privacy.index': PrivacyPageProps
  'messages.index': MessagesPageProps
  'drafts.index': DraftsPageProps
  'moderation.index': ModerationPageProps
  'moderation.action': ModerationActionPageProps
  'settings.index': SettingsPageProps
  'theme.preview': ThemePreviewProps
  'publish.index': PublishPageProps
  'search.index': SearchPageProps
  'campus.map': Record<string, never>
  'campus.home': Record<string, never>
  'course.index': CourseCatalogPageProps
  'course.detail': CourseDetailPageProps
  'course.reviewModeration': CourseReviewModerationPageProps
  'course.management': CourseManagementPageProps
  'course.schedule': SchedulePageProps
  'wiki.home': WikiHomeProps
  'wiki.detail': WikiDetailProps
  'auth.login': LoginPageProps
  'auth.resetPassword': ResetPasswordPageProps
  'error.index': ErrorPageProps
}

export type PageProps<TComponent extends PageComponent> = PagePayloadMap[TComponent]

export type AnyPagePayload = {
  [TComponent in PageComponent]: PagePayload<PagePayloadMap[TComponent], TComponent>
}[PageComponent]
