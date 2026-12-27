# Campus map

> Doc type: product contract
>
> Status: Active
>
> Owner: Platform maintainers
>
> Last verified: 2026-10-05

The campus map helps people find a building or sports facility and understand its
position among nearby paths and landmarks. It is available to anonymous visitors
at `/map`, with an entry in the community navigation.

## Supported behavior

| Capability | Status | Contract |
|---|---|---|
| Web map | Current | A standalone responsive Vue page with pan, zoom, north/reset controls, a collapsible search/detail panel and 2D/2.5D views. |
| Place discovery | Current | Search source names, aliases, raw activity tags and activity names in the selected language; filter academic, library, food, living and sports places. Unnamed outdoor sports polygons remain discoverable. Golf grounds and sports centres are included even when their source has no explicit activity tag; 嘉定高尔夫练习场 is searchable with 高尔夫 or 高尔夫球 and appears in the golf filter. |
| Map labels | Current | Named buildings participate in label placement at campus overview scale; screen-space collision avoidance controls density. Overview labels omit redundant campus prefixes and parenthesized department suffixes, while hover, selection and search retain full names. Selected places, campus landmarks and libraries take precedence. |
| Place selection | Current | A map label, building polygon or result opens a detail card and moves the map to the selected feature. Closing restores the place list. |
| Building navigation | Current | Calibrated campus buildings with finite in-range WGS84 centers link to an external walking route using the building name and center. Apple devices use Apple Maps; Android uses a native geo destination with a separate Baidu web route fallback, and other browsers use that web route. The web route declares WGS84 coordinates. The route opens separately so the selected place remains available; Zhangjiang schematic coordinates and non-building places are excluded. Destination data is sent to the map provider only when the visitor follows the link. |
| Place links | Current | `?campus=<campus ID>#place=<source feature ID>` restores a selected place. Copying a link falls back to a selectable URL if clipboard access fails. |
| Map loading failure | Current | Missing WebGL2 and map initialization errors stop loading and release the canvas/resize lifecycle; the place list remains usable. Cleanup also clears partial host DOM when construction throws before returning a map instance. After loading, source-scoped HTTP resource errors retain the working map. Other renderer, style or worker errors release the map and show its retry state; source/tile metadata alone does not establish recoverability. Catalog data/network failures also show an explicit retry state. |
| Campus switching | Current | Siping, Jiading, Huxi, Hubei, Zhangjiang and Lingang each have an independent dataset. Switching cancels obsolete loads and clears the previous search/selection. |
| Sports drawing | Current | Siping, Jiading and Huxi athletics tracks have red running surfaces, green infields, lanes and football markings. Hubei follows the official straight-track layout. Individual supported court footprints receive markings; aggregated court polygons do not imply a court count. |
| Current location | Current | Explicit button press requests one browser WGS84 fix. A blue point and geodesic accuracy circle show it; a nearby calibrated campus is selected automatically. Outside-campus, denial, unsupported, timeout and unavailable states are explicit. A fix received before the renderer is ready is focused after loading. The uncalibrated Zhangjiang plan reports an outside-campus fix without promising a position overlay. No navigation or continuous tracking. |
| Coverage and facility detail | Partial | Hubei and Lingang have approximately aligned official-plan building traces. Zhangjiang has the four named buildings and paths in an explicitly uncalibrated local plan: location may be obtained but is not drawn on that plan. Indoor rooms, entrances, court counts and live venue information are not fully verified. |
| Personal timetable on map | Partial | The `/campus` Today section header has one generic “view my courses on the map” link beside “View Week”; it opens the existing map with the timetable tab selected. The map menu switches between place browsing, the private personal timetable, and a course-module schedule search while keeping the same map, campus selector, and map controls. The private view verifies the forum session and campus binding, then reads the existing personal timetable APIs into an in-memory searchable list. The schedule search composes the existing PK `courses-by-time` and batched `course-details` APIs, supporting term, weekday, period group and teaching-week filters. Both views retain original campus/room text and show parsed or explicitly overridden members with their original conditions. Pending overrides display a review notice. The PK view supplies the selected calendar ID; the private view supplies the current school-calendar name for term-scoped exceptions, not as a prerequisite for stable buildings. A single uniquely matched destination can be pinned; multiple destinations require an explicit choice. Unmatched destinations remain visible without a pin. The intent URL contains no course identity or location; canonical links stay `/map`. |
| Timetable-to-map place matching | Partial | A campus-scoped stable building/alias catalog supports conservative simple building/room parsing across semesters, including new classroom numbers and numeric same-building continuations. Explicit JSON overrides match campus and original text before parsing; genuinely faculty/semester-dependent overrides additionally require the source calendar ID or registered school-calendar name. Blocking or flagged overrides prohibit parser fallback. Unknown buildings, ambiguous names/continuations, nonphysical members and conflicting campuses remain unlocated. Source extraction and migrated overrides retain pending review. Catalog identities require independent evidence; model-extracted names are not automatically promoted to aliases. Detail fields retain rooms and floors without indoor coordinates. These matches are project-level name matches, not school-verified building IDs or `towerCode` mappings. |
| Place and classroom schedules | Partial | Academic building and sports-place details open a schedule query scoped to that destination. It filters the PK course module's teaching arrangements by term, date (when a term start date is available) or teaching week plus weekday, and period group. The period group remains visible and editable in either date or teaching-week mode. A multi-location arrangement participates only when a matching destination's conditions can be confirmed for the selected week and weekday; unspecified alternatives and unresolved conditions are excluded from the scoped query. It displays the original location text, arrangement period, course, teacher, selected course date/week, source and latest successful PK-module sync date when available. Changing query filters clears prior results and the selected map pin; obsolete in-flight responses cannot populate the new query. An empty result means no matching arrangement was returned; request failure is shown separately. Coverage and freshness follow the module's synchronized data, which does not establish complete classroom schedules or live occupancy. No result may be called a free, open or reservable room. |
| Native mobile | Partial | The shared page-component identifier is mirrored in Dart; the Flutter app has no native campus-map screen. Mobile browsers use the responsive Web page. |

The UI uses a fixed cartographic palette, with green grounds, blue water, warm
building roofs and distinct sports surfaces. 2.5D building heights and sports markings are illustrative.
The decorative campus-name/English-name/coordinate caption is absent; campus
identity is controlled by the header selector.
Place details retain source-derived names; activity controls and descriptions follow the selected
interface language. Coverage notes appear in the
map information dialog. They do not advertise live venue status.

Explicit overrides preserve each extracted member's kind, place, detail,
explicit campus, address and relationship. Stable catalog matching preserves simple
room/floor detail separately from map identity. In Siping, 南/北 followed by numeric
room text means 南教学楼/北教学楼; a bare direction is not that shorthand. Verified
letter aliases resolve before continuation, so `A101、B201` does not collapse into
one building. Unknown letters never inherit a previous building. Online classes, pending arrangements,
no-room records, generic descriptions and unknown locations have distinct visible
hints. A named place still needs a unique independent map match. Faculty-derived
names remain bound to the source semester; ambiguous cross-faculty records stay
flagged. Nearby external campuses retain their names and cannot resolve to a
similarly named Tongji feature.

Explicit project mappings connect Jiading's `体育中心游泳馆`, `体育中心篮球馆`
and `体育中心乒乓馆` to the indoor sports-hall feature that records those
activities. This remains a building-level destination without indoor room or
entrance coordinates.

The source extraction and migrated override rules remain pending review even when
an individual result has no extraction concern. Independently parsed catalog matches
do not inherit the model candidate's whole-asset review state. A visible notice refers visitors to the original course
arrangement; flagged results remain visible and cannot be pinned. Multiple members,
including different rooms in one building, require an explicit choice.

Place-scoped schedules evaluate each member's original `time` conditions together.
For example, `单周致臻楼414，双周致臻楼416` retains two independently constrained
rooms. `time` is null when absent. Known week ranges, first-N weeks, parity and
weekdays can confirm a member; last-N weeks, dates, clock times, unresolved scope
and other unsupported conditions cannot confirm an arrangement from week and
weekday alone. Alternative or unclear relationships and flagged results are also
excluded. The original arrangement and all extracted members stay visible in the
unscoped course list.

## Data and deployment boundary

The page uses MapLibre GL JS, versioned GeoJSON, a stable place catalog and bundled JSON exception overrides. The offline extraction dictionary is a maintenance/regression source, not a runtime lookup prerequisite. Browsing makes no model calls and does not send private course locations to an extraction provider. Both the renderer and
data load only when visiting the map. A same-origin CSP worker avoids changing the
forum's script policy. Labels use the local DOM/font stack instead of remote glyph
services. No map API token, external tile service, additional database, PMTiles
service, or Cloudflare Worker is required.

The personal timetable menu tab is requested with `?mine=1`; this is only an intent
flag, not a shareable course URL or a separate map page. It keeps the original map
and switches the explorer menu between places and courses. Its response is `private, no-store`, props contain
no timetable data, and the canonical URL omits the flag. Course records are fetched
from the existing private campus APIs after session and binding checks, kept in page
memory, and cleared when the page is left or its binding changes. The course search
uses the existing PK scheduler's public read APIs; it is an additional mode inside
the same map menu and does not expose personal timetable records. Dataset
`updatedAt` is the server time when the normalized response is generated, not the
school's last-change timestamp; the timetable menu does not display it as a freshness
claim.

The Go handler returns `campus.map` through the existing HTML/page-payload renderer.
Vite includes map assets in `resource/static/dist`, which the forum embeds in its
single binary. There is no new JSON API or authentication system. Current-location coordinates stay in Vue memory, are never put in links, browser storage,
analytics events or application requests, and are discarded on document exit. Building destinations are transferred to the external map provider only after the visitor activates the navigation link; this does not request browser location permission.
Browser/OS positioning services retain their own permission and provider behavior.
The page does not publish collaborative annotations.

Only the `GET /map` document permits same-origin geolocation through
`Permissions-Policy`; camera and microphone remain denied. Other documents and
maintenance responses retain the deny-all policy. Entering or leaving the atlas
uses a full document navigation, including programmatic router navigation, because
SPA payload changes cannot change a document permission policy. Native browser
permission is still required; HTTPS or localhost is necessary. A manual campus
switch invalidates a pending fix so its late callback cannot override the user.

The source and transformation contract, including ODbL attribution and reproducible
import instructions, is in the [data README](../../apps/gooseforum/resource/src/site/campus-map/data/README.md).
The importer marks feature centers inside the supplied campus boundary as
campus destinations. Surrounding buildings remain visual context. University
facilities outside that boundary are not guaranteed to appear in search.

## Verification

- `resource/test/campus-map.test.ts` covers unnamed sports discovery, alias search,
  stable place IDs, campus-boundary filtering, geometry bounds, all six datasets, sports geometry, location/error handling and data privacy.
- `resource/test/campus-map-page.test.ts` covers translated sports discovery, cached fixes before
  canvas readiness, selected-building navigation, sports-place schedules, the uncalibrated-plan location notice and data/renderer failure recovery.
- `resource/test/official-location.test.ts` covers source-member preservation through parsing/overrides, multiple destinations, unique map identities, campus conflicts and per-member conditions. `resource/test/offline-location.test.ts` retains the original review counterexamples. `resource/test/stable-location.test.ts` covers cross-term simple rooms, conservative continuation and suffix conditions; `resource/test/runtime-location-config.test.ts` covers schemas, override priority/scope and blocking. `resource/test/place-text-match.test.ts` audits candidate-name recognition separately from map coverage, including all 143 source north/south numeric shorthands. `resource/test/location-dictionary.test.ts` validates prompt/schema/types, bounded preparation, source IDs and conflict-preserving assembly/merge. The personal and schedule panel
  tests cover explicit destination choices, clearing private records and scoped query conditions.
- `resource/test/campus-map-location.browser.mjs` uses synthetic public course responses with
  the production page, renderer and campus data to verify unknown text, review/online hints, cross-semester stable matching, condition filtering and multiple-member
  choices at desktop and 375px widths. CI retains its screenshots and receipt as a temporary artifact;
  these checks do not establish dev deployment acceptance.
- `app/http/controllers/forum/campus_map_test.go` covers anonymous HTML and page
  payload responses.
- `app/http/middleware/securityHeaders_test.go` verifies the map-only location policy.
- Web type checking, the shared client tests, the production asset build, and
  desktop/mobile browser checks validate the page integration.

See [decision 0022](../decisions/0022-campus-map-native-atlas.md) for the map reuse boundary and [decision 0073](../decisions/0073-stable-campus-places-and-overrides.md) for stable matching and offline exception maintenance. The [maintenance reference](../../apps/gooseforum/resource/scripts/campus-locations/README.md) owns prompts, schema, source fingerprints and dictionary updates.
