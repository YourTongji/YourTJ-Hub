# Mobile interaction and layout standard

> Doc type: product specification
>
> Status: Active
>
> Owner: Platform maintainers
>
> Last verified: 2026-12-11

This standard applies the five-posture adaptive layout, unified Liquid Glass overlay and in-house
Impeller optical design decisions in [0136](../decisions/0136-unified-liquid-glass-overlay-surfaces.md),
[0137](../decisions/0137-five-posture-adaptive-duo-layout.md) and
[0138](../decisions/0138-in-house-impeller-liquid-glass-engine.md) (extending
[0037](../decisions/0037-adaptive-mobile-reading-window.md) and
[0112](../decisions/0112-mobile-component-geometry-and-color-roles.md)) to the Flutter app.
[Mobile experience](mobile-experience.md) records implemented behavior. Rules marked `Planned`
below are acceptance requirements, not a claim that every screen already conforms.

## Mobile component roles

`Current`: `ui_kit` owns a mobile geometry and emphasis layer in `gf_design.dart`, above the unchanged
Web/mobile palette mirror (`apps/gooseforum/resource/src/styles/tokens.css` ↔
`apps/mobile/packages/ui_kit/lib/src/theme/tokens.json`, gated by `check_token_mirror.mjs`). A 4dp
spacing grid uses 16dp page gutters and 24dp between groups. Radius roles are 6/10/14/20/28dp, with
continuous-curvature superellipses (`GfRadius.concentric(outer, inset)` / `gfConcentricRadius`, floor
8dp) for nested floating controls and capsules for buttons, chips, search and segmented choices.
`gfHairline` remains 2 physical pixels for content dividers, while `gfPhysicalHairline` provides a
strict 1-physical-pixel rule for Liquid Glass Fresnel specular rims and split-pane hairlines. UI body
text uses 16/24; the 12 named typography roles cover display titles through metadata. Rich reading
retains its separate reading-size preference. Compact/regular/large controls paint at 32/40/48dp,
fields use 52dp, and interactive controls retain at least 44dp targets independently of their painted
size.

`Current`: `GfColors` extends `ThemeExtension<GfColors>` and is registered in `gfThemeData(...)`, so
`GfTheme.colorsOf(context)` respects runtime site-theme overrides (`GfRuntimeTheme`) across all `Gf*`
and glass controls. Primary/secondary/placeholder/disabled text, neutral fill, grouped canvas, grouped
card, raised surface, borderless tonal surfaces (`surfaceTonal`, `surfaceTonalStrong`), section
divider band (`surfaceBand`), whisper `separator` hairlines and subtle rounded media rings
(`mediaBorder`) are derived from the active palette. Semantic labels derive a foreground with at least
4.5:1 contrast on supported neutral surfaces (including `surfaceTonal`); export cards retain their own
theme-specific contrast rules. Destructive actions use the error role. `GfListSection` provides inset
groups and whisper separators aligned via `iconRowIndent` so Settings dividers align to text labels
rather than crossing leading icons; settings symbols share a 24dp icon column; custom avatars retain
their intrinsic square dimensions. Source rationale is recorded in
[0112](../decisions/0112-mobile-component-geometry-and-color-roles.md).

`Current`: mobile-only Liquid Glass optical tokens live in `GfGlassThemeExtension`
(`gf_glass_theme_extension.dart`, accessed via `GfTheme.glassOf(context)`), keeping `tokens.json`
strictly untouched. Liquid Glass is restricted to floating chrome and transient overlays (`< 12%` of
viewport area); feed cards, reply threads, chat bubbles, Wiki prose and timetable cells stay 100%
opaque. `GfGlassSurface` provides four variants — `regular` (standard chrome, bars, menus, sheets,
composers), `clear` (media HUD orbs over photos, profile covers and maps with an integrated contrast
scrim), `tinted` (brand-colored primary CTA such as compose `+`, send and confirm) and `bar`
(full-width edge-anchored classic bar) — backed by `GfGlassGroup` (hoisted `BackdropGroup`),
`GfGlassLens` (reusable interactive active-tab pill), `GfScrollEdgeBlur` (`soft` progressive fade for
reading streams, `hard` crisp separation for structured timetables) and the in-house Impeller shader
`gf_liquid_glass.frag`. Overlapping scroll edges and foreground controls sample separate
backdrops. Only non-overlapping siblings can reuse a capture. External shadows extend beyond
the control's clip
(`GfExternalGlassShadowPainter`), OLED dark surfaces (`#070707` / `#101010`) use smoked lift
(`#18181C`–`#202026`) plus 1-physical-pixel Fresnel specular rims, and `GfGlassSurfaceNestingGuard`
enforces Zero Glass-on-Glass by suppressing redundant nested `BackdropFilter`s. Capability resolution
follows a three-tier ladder (`Tier A` Impeller shader bevel refraction + grouped backdrop, `Tier B`
grouped fixed-sigma blur + 2D Fresnel rim, `Tier C` zero-blur high-contrast surface) combined with
user-selectable 4-mode `Glass Clarity` (`clear`, `balanced` default, `frosted`, `off`) and orthogonal
accessibility controls (`usesOpticalBlur` vs `usesFluidMotion`). Automated `ui_kit` contrast tests
assert `>= 4.5:1` text and `>= 3.0:1` icon contrast across variants, clarity modes, themes and site
accents; see [0138](../decisions/0138-in-house-impeller-liquid-glass-engine.md).

`Current`: the standalone `ui_kit/example` gallery previews real components and synthetic screens in
both themes, without a forum account. It supplements production-page workflow checks; it does not
replace them. Acceptance captures remain outside Git under the existing
[visual verification policy](../development/testing.md).

## Content and visual hierarchy

`Current`: the first viewport prioritizes readable posts. Home uses one compact identity/search header
and persistent sort tabs with an immediately visible horizontal category row. Category buttons are
borderless capsule pills (`surfaceTonal` idle, `primarySoft` with check mark when selected, 28dp visual
height inside ≥48dp touch targets), with full single-line labels and touch targets that grow with system
text. Announcements and collapsed Home pins remain reachable through compact borderless `surfaceTonal`
strips; category selection filters Home in place, with a visible current filter and a clear-to-all action.
Feed cards use a high-density two-column layout with a 40px avatar aligned to the top of the
author line, compact category pills and media, and a five-column action bar for replies, reposts,
likes, views, and bookmarks. Quotes display one level of preview or an unavailable placeholder.
Full-bleed separators preserve non-overlapping touch targets of at least 44 × 44. Returning to a stream
restores its items, cursor and reading position. Latest, popular, trending and following are distinct
streams; following contains posts from followed authors in `created_at DESC, id DESC` order, with
pagination cursors based on that tuple. Latest retains its existing
server ordering unless the product explicitly changes that ordering.

`Current`: compact topic lists share a metadata band with the category rail and keep the category
hit areas at least 44 × 44 logical pixels. Row separators are painted without extra layout height.
Type labels distinguish question, moment and article. Narrow widths and enlarged system text increase
row height as needed; Home pins, in list and card mode, fold into a one-line strip that matches the
collapsed announcement bar.

The implemented reading scale is defined in [mobile experience](mobile-experience.md#navigation-and-reading).
`Current`: long-form rich content (post Markdown, server-rendered Wiki HTML, course-review HTML) uses a
single `GfRichContentTypography` profile in the UI kit instead of per-surface font sizes. The profile
uses a 17-point body with 27-point line spacing for posts and Wiki, and a compact 15.5-point
baseline for course reviews. Headings scale relative to the body. Inline code and code blocks are
one point smaller. Quotes and tables use the body size. The profile also sets paragraph spacing,
list indentation, the quote rule and code and table padding. Markdown bullet indentation shrinks
from 32 to 16 points as text size doubles. Numbered items reserve at least 24 points for their
marker and trailing space, including when ordered and unordered lists are nested. The reader
preference (80%–140%) multiplies that baseline; the system `TextScaler` is never replaced, so large
system fonts keep reflowing instead of being clamped away. Heading ratios apply in full at the design
size and narrow as the painted body grows, so large text keeps the hierarchy without banner-sized
headings. App-wide text goes through `GfAppTextScaler` at the app root: the system scaler
receives `size × device default × app text preference` for every text, rich content included, so
the reading preference is relative to the app text size. Code blocks own their highlighting, copy
action and horizontal scrolling, and tables keep natural column widths while scrolling inside their
own viewport — a page or card must never scroll sideways.
`Planned`: all surfaces use that shared type hierarchy instead of shrinking text to fit controls.
Names and action labels remain legible; timestamps and secondary metadata are subordinate. A post
uses one author line, one body/media region and one action row, with subtle separators rather than
stacked decorative cards. Color communicates selection and status, not merely decoration.

`Planned`: likes consistently use an outlined/filled heart. Bookmark, reply and subscription retain
their own meanings and icons. Counts share alignment and formatting; counts are not duplicated in a
second action region. The visible icon may be 20–24 pixels, but its focusable hit region is at least
44 × 44 logical pixels, preferably 48 × 48 on touch surfaces. Adjacent hit regions must not overlap.
Pressed, selected, pending, failed and disabled states are distinguishable without color alone.

`Current`: Disabled glass pill actions keep their labels and icons at secondary emphasis on an
opaque, neutral surface without elevation. This applies to course reviews with no available
class and to pending message and notification actions. They retain their layout and disabled
semantics without accepting taps or producing haptics.

`Current`: Home cards, topic posts and notifications open a profile preview from the avatar and the
full profile from the author name. Chat headers and user-search rows open the full profile directly;
anonymous identities retain their existing privacy rules. Images open the shared gallery at the
selected image, and the body opens the discussion. Child actions consume their own gestures. A
guest/offline identity uses the brand mark or a deliberate person glyph, never a broken-image placeholder.

## Navigation and windows

Navigation uses the same destinations, icons and unread meaning at every window width. A wide
rail stays reachable independently of reading scroll; compact controls reclaim vertical reading
space. Compose menus follow their source column and consume system insets once. Implemented
breakpoints and bounds live in [mobile experience](mobile-experience.md#navigation-and-reading).
`Current`: holding a destination reveals a larger glyph, localized title and unread mark above
a bottom dock or beside a rail. Available shortcuts share that panel. The preview follows the
finger across destinations and keeps the previous selection until release. This Flutter interaction
draws on the [large content viewer](https://developer.apple.com/documentation/uikit/uilargecontentviewerinteraction)
and also supports ordinary text sizes. Window, safe-area and keyboard changes dismiss the panel
before a held pointer can select at stale coordinates.
`Current`: `FoldableLayoutMetrics` (`foldable_layout_metrics.dart`, distributed via
`FoldableLayoutScope` inside `AppFoldableGlassScope`) classifies every container into five canonical
postures (`GfWindowClass`) from local `LayoutBuilder` dimensions, clamped text scale
(`textScale.clamp(1.0, 1.4)`), safe areas and native geometry signals (`yourtj/window_reserved_regions`
`.occlusion`/`.division`/`verticalBarEdge`/size classes on iOS 27.1+ and `MediaQuery.displayFeatures`
on Android): `compactSlab`, `duoCover` (`466×678` cover / 50/50 split halves, auto-compact `52dp`
dock), `duoInnerPortrait` (tall portrait with dynamic top-right radial HUD clearance),
`duoInnerLandscape` (asymmetric 3-zone split + `GfSideThumbRail` vertical `56dp` glass capsule in an
`88dp` corridor with vertical `GfGlassLens` scrubbing and `trailing`/`leading` edge mirroring), and
`largeTablet` (`width >= 1100 && textScale <= 1.4`, persistent `220dp` left glass sidebar). Layout
follows container geometry, as required by
[Apple's Duo resizing guidance](https://developer.apple.com/iphone-duo/prepare/), rather than device
names or `userInterfaceIdiom == .pad`. See
[0137](../decisions/0137-five-posture-adaptive-duo-layout.md).

`Current`: pushed reading pages use `ReadingPageWindow` (omitting vertical borders when no gutter
exists and deferring to `GfAdaptiveSplitPaneScope` inside split panes) or full-bleed multi-pane
workspaces; the page receives its actual pane width and retains scroll and draft state across window
changes. Image viewer, management and login retain full-viewport canvases. The login form occupies
the same detail slot in both layouts, capped at 460 logical pixels beside the brand pane or
520 in a single column. The back, language and theme controls stay outside its scroll view.
In a single column below 440 points of usable height or in tabletop posture, the controls
stay in the top corners when the space between them fits a 320-point card with margins.
With less space and a keyboard, the controls can move beside the form if the available
width is at least 480 points and the height is below 160 points (220 points for text
scales above 1.5). A vertical fold keeps the controls above the form.
After focus or window changes the form keeps the active field visible, including the
submit button after the final field when both fit. With enough room, the visible group
extends upward to the username, mode selector or compact sign-in heading.
With controls in both corners and text up to 1.2×, a short login form puts password
recovery beside the mode selector and omits the repeated heading. In tabletop
posture this applies below 380 points of form height. Passkeys and the other
sign-in options can share a row in the form. On a full 520-point card, the
loaded captcha and primary action also share a row. Narrower cards, errors and
two-factor prompts keep the action below the fields. Short login forms use a
48-point minimum for fields and actions, 8 points between credential rows and
12 points before the alternative providers. During password confirmation, the
registration form keeps both password fields, their rules and the actions together
when they fit. It adds the email row if space permits and scrolls any preceding
multiline hint out of view. Manual scrolling preserves focus and the user's position.
The login and registration segments use equal widths when both labels fit. If one
needs more space, the pair can share spare width to keep both labels on one line.
The layout measures both labels at the selected weight so the targets stay still
when switching modes. When the pair needs more than the available width, it returns
to equal widths and allows wrapping. The English sign-in options label stays short
to leave room above the keyboard. Above 2× text size, field labels float even when
the field is empty. When the captcha no longer fits inline, the challenge stacks
above the same input and preserves the current text selection.
A full-width status strip contributes no horizontal toolbar inset, even alongside a radial HUD.
The portrait HUD fallback requires a taller-than-wide window. A rotated cover in the same width
class uses its actual side inset and any intersecting system regions.
`GfAppBar` defaults to
`GfAppBarStyle.floatingGlass` (transparent chrome over progressive `GfScrollEdgeBlur.soft`, circular
glass back/action orbs and clearance for a status display intersecting the toolbar) with
`GfAppBarStyle.hardEdge` for structured grids such as the 7-day timetable. The build notice owns
the top inset when present. Split panes clip at the divider and inherit only their outside safe
edges. The navigation rail, page action rail or safe area consumes a side inset once. A change
in window width, rail edge or split state uses the new geometry on the first frame. Preset
changes within a stable split can animate.

`Current`: during `isLandscapeKeyboardCrunch` (`viewInsets.bottom > 120` on `duoInnerLandscape`),
`GfSideThumbRail` dims (`opacity: 0.36`) and applies `IgnorePointer` without altering split column
widths or falling back to a left rail, while `GfFloatingComposer` and `GfChatInput` compact inside
the detail pane to preserve readable context above the floating keyboard. Closing the keyboard restores
interactive rail navigation without resetting drafts or selection.

`Current`: `GfAdaptiveSplitView` arranges unfolded `duoInnerLandscape` and `largeTablet` workspaces
into asymmetric master-detail splits (`base100` vs `canvasGrouped` luminance separation + 1-physical-px
`gfPhysicalHairline`, automatically nudged clear of active vertical hinges via `GfSplitGeometry.resolve`):
Home and Category feeds (`GfSplitPreset.forum`, `35.5% / 55.0% / 9.5%`) pair the single active feed
with an embedded live `TopicPage` detail (falling back cleanly to a single centered `720dp` column on
compact, portrait and `> 1.4×` enlarged-text windows without double gutters or a competing second Hot
list); Messages and Notifications (`GfSplitPreset.chat`, `35.5% / 55.0% / 9.5%`) pair list and live
chat/preview; Schedule PK (`GfSplitPreset.schedule`, `56.0% / 34.5% / 9.5%`) pairs the 7-day
`ScheduleTimeGrid` with the candidate/conflict inspector; Wiki (`GfSplitPreset.wiki`,
`28.0% / 62.5% / 9.5%`) pairs collapsible TOC/namespaces with `680pt` prose; Search
(`GfSplitPreset.search`, `32.0% / 58.5% / 9.5%`) pairs filters/results with live preview; Publish
(`GfSplitPreset.publish`, `46.0% / 44.5% / 9.5%`) pairs editor and full-height preview; Campus
(`24%`), Settings (`33%`), Profile (`35.5%`), Courses (`35.5%`) and Decorations (`38%`) use matching
master-detail panes. Topic details retain their independent post-and-comments split (`>= 840` scaled
width, `42%` capped at `420dp`) with unified glass `TopicSideActions` and scroll-offset mapping across
folding; see [0111](../decisions/0111-topic-content-and-comments-panes.md). Multi-scene iOS support
remains `Planned` (`UIApplicationSupportsMultipleScenes = false`).

Resizing, rotating or opening the keyboard must not recreate a draft, reset the selected tab, navigate
away or lose scroll position. No product operation depends solely on hover. Keyboard users can reach
all controls, see focus, dismiss a transient panel with Escape and use standard editing shortcuts.
When both list and detail are visible, back first closes the detail context; narrow windows use a
normal pushed route. System safe areas and keyboard insets are consumed exactly once.

`Current`: public profile headers use an X-aligned layout: a 3:1 cover banner that collapses into a
blurred-cover scrim bar (displaying pure white name and topic count over the cover), a 76-pixel
overlapping avatar with a 3-pixel canvas ring, a quiet feather-led signature without a decorative wave,
and inline social statistics (`Following` / `Followers` / `Likes`) whose follow counts open the matching
lists. In short landscape windows at least 520 points wide and under 500 points tall, the
single-column member and anonymous profile headers reserve space for navigation and the full
avatar. A shallower cover leaves room for the tabs above the home indicator. Counts sit next
to the name when they fit, wrapping to their own line for large text or long names. The loading
placeholder uses the same cover height. On member profiles a 44-point minimum disclosure
shows the first line of the bio and opens the full details inline. Separate identity panes
retain their full header and statistics layout. Public profile tabs form a continuous pinned
row defaulting to `topics`, with exact streams
`topics / replies / reposts / likes / [bookmarks] / badges` (no mixed Activity tab). The Replies stream renders
X-style vertical-connector thread cards (`GfReplyThreadCard`, backed by `/u/:id/activity/replies` and
`UserReplyPayload` with old-server fallback). The active tab expands its icon and localized
label; other items retain accessible icon controls. During a held swipe, the outgoing and incoming
icons and labels move together with the segment widths, using a slight scale and fade. The selected
underline moves with the changing cell widths, with reduced-motion support. Loading affects only the content stream; the identity and
tab row remain stable. Direct selection by tap animates the same icon, label and underline transition
with the 180 ms content motion. Loaded pages and scroll positions are independent per stream, while obsolete
requests are cancelled or ignored.
Device preferences are separate from account editing, account security and privacy. The settings
directory and compact index share the same reorganized groups (`Your account`, `Display`, `This device`,
and `About`) with an avatar-left profile header, live right-aligned preference values on compact widths,
one profile editor and a separate combined badge editor. All settings sub-pages (Account & Security,
Appearance, Text Size, Notifications, Data & Storage, and Home Screen Schedule Widget) share
`canvasGrouped` with inset `GfListSection` cards and native `GfAlertDialog`/`GfBottomSheet`/`GfInput`/`GfButton`
forms. Standard setting-row icons use a 24-pixel slot; custom avatars and artwork preserve
their dimensions, with a 24-pixel minimum column for smaller marks;
destructive rows use error text and omit navigation chevrons. Appearance offers System,
Light and Dark inside grouped radio rows with inset hairlines and a framed navigation-style preview,
and an already open choice sheet updates with the selected theme. Device
preferences also include Comment view (Tree default or Flat, persisted on-device), so Topic
Detail's replies header keeps the reply count on the left and the right-aligned sort capsule
on one row at standard phone widths. The left account drawer keeps focused core account links
(Profile, Bookmarks, Drafts, My Content, Sticker Library, and permission-gated workspaces) above a
pinned bottom `Settings` and theme quick-toggle footer; Recycle Bin lives directly in Content
Management's AppBar and My Course Reviews lives directly in Course Catalog's AppBar.

`Current`: the profile editor's single-line nickname input, label and trailing length counter share
the row's vertical center. The counter updates by grapheme cluster without reserving a second line
inside the input. Multiline fields keep their counters below their content. Decoration artwork bounds
reserve the configured scale so frames cannot overlap a neighbouring name or row.

## Transient surfaces and input

`Current`: repository-owned Flutter components define filled 14-pixel form fields, capsule search/chat,
pill buttons, 28-pixel dialogs and consistent outline symbols. Native text selection, autofill,
input purposes and focus remain intact. Search, short reply and long-form writing use distinct
surfaces with shared colors and state treatment; the component model is recorded in
[0039](../decisions/0039-native-gf-component-foundation.md).
Touch input uses a faint pressed-state tint without a spreading ink splash; keyboard focus remains
more visible for accessibility.

Focusing an editor is not an edit. Keyboard layouts prioritize the active writing surface over
introductory guidance, retain focus, and keep the primary action reachable. Implemented behavior
lives in [mobile experience](mobile-experience.md#publishing).

`Current`: profile and password editing use pages and preserve input on failed saves. Transient
overlays across every platform use the unified Liquid Glass overlay family (`GfBottomSheet`,
`GfActionSheet`, `GfContextMenu`, `GfPopoverMenu`, `GfMenuSurface`, `GfAlertDialog`, `GfModal`,
`GfToast` and `GfFloatingStatusPill`) backed by `GfGlassGroup(isolated: true)`,
`GfGlassSurface.regular`, lightweight non-blurring barrier scrims (`12%` light / `38%` dark) and
`GfOverlayAnchorGeometry` 4-quadrant and hinge-safe positioning (keeping menus and modals clear of
active `.division` / `FoldingFeature` creases, top-right radial HUDs and `466×678` cover keyboards).
Alerts account for overlapping keyboard and system insets once. The dialog follows the keyboard
without a second padding animation. It keeps at least 16 logical pixels at the sides, reduces
vertical margins while the keyboard is visible and lets oversized groups of actions scroll
separately. When the dialog has less than 360 logical
pixels of height, it also reduces field spacing and shows two lines of report text at a time.
Narrow dialogs keep actions below the fields. This leaves room for the privacy notice, text
field and character count on the portrait Duo cover with the development notice visible.
At widths of at least 464 logical pixels, short dialogs place actions beside the form so the
first field is reachable even before typing. When the title fits above the actions, the fields
use the entire other column. Account dialogs and private notes use the same keyboard clearance. The account
closure warning and the privacy notice for message reports stay above their controls,
which share one row in short wide alerts. Longer translations, larger text and validation
errors remain scrollable without replacing the active editor. The heading gets a wider
action column when the alert uses one. The passkey setup and course review link
dialogs own their input state until the controls leave the tree. On short screens the
empty passkey list uses an inline symbol beside its label to leave the add action
visible below the account security guidance.
All overlays automatically follow the user's 4-mode `Glass Clarity` setting and system accessibility
fallbacks, while Material form primitives (dropdowns, radio rows, switches, sliders) remain intact;
see [0136](../decisions/0136-unified-liquid-glass-overlay-surfaces.md).
`Partial`: legacy forms still use bounded scrollable sheets; profile, password and course
review editing confirm discarding changed input.
Transient feedback uses `GfToast` floating glass capsules; field-specific errors stay beside the field.
Retry belongs beside the failed operation. A success banner must not precede server acknowledgement
or a confirmed local write.

Only one input accessory is active: software keyboard, emoji/sticker panel, or collapsed state. Panel
switches preserve focus intent, text selection and composition. Insertion replaces the current
selection at the caret; it does not append to the end. Selection is clamped after document changes.
Hardware keyboards retain editing shortcuts and do not force a large empty software-keyboard gap.
One accessory slot below the editor owns the keyboard inset and bottom safe area; the page does not
also resize for the keyboard. A panel takes the last settled keyboard height for the orientation,
and a switch keeps the outgoing surface until the incoming one covers it, so the editor holds its
position or moves once in one direction. Switching changes neither the editor's surface nor its
multiline input semantics. A sheet that briefly borrows the editor's focus, such as the identity
choice, reserves the keyboard's space and hands focus back, so the editor does not drop and rise.

`Planned`: moment/question publishing retains type selection and the edit/preview/classification
sequence. Articles use the existing rich editor with a focused writing canvas, selection-aware
formatting, undo/redo, visible save state and an accessible command surface. Preview preserves editor
selection and scroll. Media uploads appear in a queue with thumbnail, progress, retry/cancel/remove and
ordering; one failed attachment must not erase successful attachments or typed content. Publishing
waits for required uploads and never occurs as an upload side effect.

`Planned`: every local creation has an independent draft identity. Resuming edits the same draft;
creating another draft never silently replaces it. Local drafts, server drafts and topic edits are
visibly distinct. Reply drafts retain their topic and reply target across collapse and navigation.
Unsaved text remains available after validation, network or storage failure. Discard is explicit;
successful acknowledgement clears only the submitted revision. Drafts are user work, not disposable
cache. A draft row presents type, title or text excerpt, media count, updated time and save state.

## Feedback, freshness and reading

`Planned`: refresh keeps existing content and position while showing progress. Failure retains that
content with retry and a freshness indication. Initial failure, refreshing with data, pagination
failure, empty result and end of results are separate states. New query/scope/account generations
invalidate old responses. Lists use lazy construction and automatic pagination with a manual retry
after failure or no progress; pagination does not repeatedly retry itself.

Topic interactions share account-scoped state across home, search, profile and detail. Optimistic
updates are serialized per action; failure rolls back only that action's own revision. Like, bookmark
and subscribe failures use the same feedback rules. Topic floor indicators follow the visible reply,
and a successfully posted reply becomes visible without discarding the surrounding discussion.

`Planned`: guest prompts use a shared visual treatment, explain the specific benefit and offer one
clear sign-in action. Login returns to a validated internal destination and restores the safe action
context. It does not silently publish, follow, send or perform a destructive action. Forms support
native autofill, password managers, input purposes and submit/next behavior. Tongji SSO is prominent
when available; legal and account-creation details remain reachable without a wall of small print.

`Planned`: foreground message/notification updates use a session-scoped event connection. When reading
older messages, incoming messages preserve the viewport and show a localized “new messages” control
near the bottom edge. Downloading, caching or receiving a message is not reading it. Only incoming
messages that actually enter the active conversation's visible area are acknowledged as read.
Message text supports selection, copying and the shared link-opening policy. Unsent input is stored
per conversation and indicated in the conversation list.

## Campus, courses and local storage

`Current`: the device snapshot for name, calendar and official timetable shows the last successful
update time and manual refresh. Revisiting Campus or advancing its local clock does not repeatedly
request school data. Identity changes invalidate the snapshot; offline display identifies snapshot
age. Accepted decision 0035 defines this retention model. The lifecycle and data boundaries belong
in the [state and cache model](../architecture/mobile-state-and-cache.md).

Course results support clear query/filter semantics, searchable long option lists, preserved filter
state and automatic pagination. Applying a filter is atomic. Course rows keep the course name and
teacher/department as the readable identity, while code, rating, credits and terms remain wrapping
secondary metadata; long names and teacher lines grow naturally at enlarged text. The scheduler and official timetable
share the web product's time axis, course colors and merged blocks. On phones, course cards prioritize
course name and location; readable day/period headers and optional horizontal navigation take
precedence over squeezing a desktop week into tiny text. Selection, week and plan survive tool
navigation. Wiki retains query/anchor/context and has an explicit empty, unavailable and retry state.

`Planned`: Settings exposes cache categories and manual clearing with visible progress, result and
failure. Cached reading data, media and campus snapshots may be cleared independently. Drafts,
unsent message text and unsynced plans must not be included in “clear cache”. Clearing is fenced against
in-flight responses so the just-cleared data cannot immediately reappear.

## Motion

`Current`: the [mobile motion policy](mobile-experience.md#motion-and-continuity) owns custom
animation cadence, curves and reduced-motion behavior. Related elements share one timeline;
small local changes do not translate an entire reading surface. Motion does not delay commands,
recreate retained pages or alter drafts, focus, selection and reading position. Direct manipulation
continues to use platform/gesture progress. Brand startup timing has its own bounded sequence.

## Accessibility and localization

`Current`: shared icon buttons merge their localized label, button role, enabled state and action
into one accessibility node. SVG glyphs keep their declared size inside larger input/button slots;
interaction targets do not stretch the artwork. Native page actions, notification marks, course
ratings and image controls use ReIcon SVGs on a 24-pixel grid. Compact inline marks commonly render
at 16 pixels, actions at 20–24 pixels, and navigation at 24 pixels inside independent touch targets.
The bottom bar and wide rail switch each active destination from Outline to the matching Filled
ReIcon glyph. The compact shell bottom bar is a floating dock by default, or a full-width classic
bar chosen in Appearance (frosted chrome under a hairline, with a selection pill per destination;
the two morph into each other) — either is icon-only at a fixed compact
height with 44-pixel targets. Destination names appear in the accessibility label and the
long-press preview. The floating shape, glass material, lens selection, drag gestures and
accessibility fallbacks follow the
[shell navigation entry](mobile-experience.md#navigation-and-reading). The root
header keeps a one-physical-pixel whisper `separator` hairline instead of a logical-pixel rule; the floating
dock separates from content by subtle ambient elevation and a single one-physical-pixel `separator` edge.
The floating dock (`GfFloatingTabDock`), side thumb rail (`GfSideThumbRail`), extended tablet sidebar,
search pills (`GfGlassSearchPill`), segmented controls (`GfGlassSegmentedControl`) and floating
composers (`GfFloatingComposer` / `GfChatInput`) share the unified `GfGlassSurface` + `GfGlassGroup`
Liquid Glass pipeline (`gf_liquid_glass.frag` bevel refraction on `Tier A`, grouped blur + 1-physical-px
Fresnel rim on `Tier B`, zero-blur high-contrast surface on `Tier C`, without adopting a native UIKit
PlatformView glass bridge; see [0138](../decisions/0138-in-house-impeller-liquid-glass-engine.md)).
`usesOpticalBlur` and `usesFluidMotion` are orthogonal: `Reduce Transparency`, `Increase Contrast`,
high-contrast mode, Low Power mode and serious/critical thermal states force opaque `Tier C` surfaces
with structural borders, `Accessible Navigation` raises `clear`/`balanced` clarity to `frosted`, while
`Reduce Motion` replaces spring overshoot and lens travel with instant or `150–180 ms` fade transitions
without stripping static blur unless transparency is also reduced. The root compose action uses a
`tinted` glass control. A header trigger opens a menu below the button. The floating fallback opens
its choices above the trigger with a close button in its place. Selecting or scrubbing a destination moves `GfGlassLens` horizontally on the
dock or vertically on `GfSideThumbRail` with `HapticFeedback.selectionClick()`. Selected ratings use a filled counterpart. Brand marks and functional radio and
strikethrough glyphs retain their source artwork, as recorded in the
[UI Kit asset inventory](../../apps/mobile/packages/ui_kit/assets/README.md).
Pinned topic markers use `thumbtack` Filled in the theme's red at 16 pixels on both list rows
and cards; report actions use `flag4` Outline at 20 pixels.
Comment and conversation marks use ReIcon `chat` Outline; the new-message FAB uses
`message-favorite` Outline.
The login wordmark uses the matching light and dark brand assets; the Tongji SSO seal keeps its
official blue in light mode and uses the theme's lighter blue in dark mode for contrast.
Disabled button labels and icons dim together to `textDisabled` in both themes. The login theme switch
announces the theme it will select. Campus connection explains which snapshots remain on-device
and provides the same confirmed cache-clearing control as Settings; the control preserves drafts,
schedule plans and the school binding.

`Planned`: every icon-only control has a localized semantic label and toggle state where applicable.
Traversal follows reading order; sheet opening/closing restores focus sensibly. Dynamic changes such
as send failure or refresh failure are announced without repeatedly announcing the whole list.
Meaning does not rely only on color, motion, hover or a gesture. Reduced motion suppresses decorative
transitions and automatic rotation. Text contrast targets WCAG AA; focus and essential non-text
controls remain visible in both themes.

Chinese, English, Japanese and German share layout rules: labels wrap or move into a second row rather
than shrink; tabs can scroll without hiding their names. Feed author metadata stays on one row:
long display names use ellipsis with their full accessible label, and categories scroll horizontally.
Other metadata can wrap before primary content.
Pluralization and numbers use locale-aware messages. User content retains its language. Relative
directional padding supports future right-to-left layouts even though no RTL locale is currently
shipped. Avoid fixed-height text containers, substring-based truncation and concatenated sentences.

Acceptance includes widths 320, 390, 600, 768 and 1024; portrait/landscape and window resizing; both
themes and system theme changes; text scale 1.0 and 2.0; four locales; screen-reader/keyboard traversal;
keyboard open, slow/offline network, stale responses and account changes.
The rich-content renderers are covered by a fixture matrix of 320/360/390/600/840 logical pixels ×
system text scale 1.0/1.3/2.0 × light/dark across post Markdown, Wiki-style server HTML and
course-review HTML, plus a nonlinear `TextScaler` case. The matrix asserts there is no `RenderFlex`
overflow, that the page never becomes horizontally scrollable, and that horizontal scrolling only
exists inside code blocks and wide tables; list indentation shrinks with the system font scale so
nested items keep a readable width instead of being squeezed into a single character column. Widget tests validate state
and layout; platform screenshots, gestures, IME behavior and frame timing need runtime evidence.

## References

- [X timeline choices and navigation](https://help.x.com/en/using-x/x-timeline).
- [X following and follower navigation](https://help.x.com/en/using-x/following-faqs).
- [Apple layout and interaction tips](https://developer.apple.com/design/tips/).
- [Apple undo and redo](https://developer.apple.com/design/human-interface-guidelines/undo-and-redo).
- [Flutter adaptive layout practices](https://docs.flutter.dev/ui/adaptive-responsive/best-practices).
- [Flutter input and accessibility](https://docs.flutter.dev/ui/adaptive-responsive/input).
