# YourTJ Course Selection API Reference

All endpoints are `GET`, public, and read-only, under `<root>/api/v1/skills/course-selection`. They
share the course-catalog rate limit. Responses are compact JSON; optional fields are omitted when empty.

## Contents

- [Common rules](#common-rules)
- [`/meta`](#meta)
- [`/majors`](#majors)
- [`/plan`](#plan)
- [`/electives`](#electives)
- [`/reviews`](#reviews)
- [Slot format](#slot-format)
- [Import payload](#import-payload)

## Common rules

| Rule | Value |
|---|---|
| Auth | None. Do not send cookies or tokens. |
| `calendarId` | Optional everywhere; omitted or `0` means the active undergraduate semester |
| Paging | `limit` default 20, max 50; `offset` default 0. Read `total`, `returned`, `hasMore`. |
| Errors | `{"error": "<message>"}` with `400` (bad parameters), `404` (`/reviews` course not found), `429` (rate limited), `500` |
| Caching | `meta`/`majors` 120 s, other lists 60 s |

## /meta

No parameters besides `calendarId`.

| Field | Meaning |
|---|---|
| `activeCalendarId` | Semester used when `calendarId` is omitted |
| `calendars[]` | `{id, name, start?, end?}` with ISO dates when known |
| `optionalTypes[]` | `{id, name}` general-elective categories for `/electives?typeIds=` |

## /majors

| Parameter | Notes |
|---|---|
| `grade` | Enrollment year, e.g. `2024`. Omit to receive only the available `grades`. |
| `q` | Keyword matched against major code and name |

Returns `calendarId`, `grade`, `grades[]`, `total`, and `majors[]` as `{code, name}`.

## /plan

The major's curriculum for one grade, grouped by course nature.

| Parameter | Notes |
|---|---|
| `grade`, `majorCode` | Required (`400` otherwise) |
| `nature` | `all` (default), `required`, `selective`, `other`, or a fine value: `major_required`, `major_selective`, `general_required`, `general_selective` |
| `q` | Keyword on course code or name |
| `campus` | Keep only classes on this campus; courses with no such class are dropped |
| `includeClasses` | Default `true`; `false` drops `classes` for a cheaper overview |
| `includeReviews` | Default `false`; `true` adds `review` to at most 20 courses per request |

Response: `calendarId`, `grade`, `majorCode`, `counts {required, selective, other}`, paging fields, and
`courses[]`:

| Field | Meaning |
|---|---|
| `code`, `name`, `credit` | Course identity and credits |
| `nature`, `category` | Fine nature and its `required`/`selective`/`other` group, from the first non-empty label |
| `labels[]` | Original nature labels |
| `review` | `{courseId?, rating?, count, ai?}`; `ai` is a cached summary `{consensus, keywords?, pros?, cons?}` |
| `classes[]` | `{code, teachers?, campus?, lang?, excl?, slots?}`; `code` is the class code for the import payload; `excl` marks a class reserved for this major |

## /electives

| Parameter | Notes |
|---|---|
| `typeIds` | Comma-separated `optionalTypes` IDs (up to 20). Without it, results are limited to elective labels. |
| `day`, `section` | Free-slot search: `day` 1-7 (Mon-Sun) and big section `section` 1-6, always together |
| `q`, `campus`, `faculty` | Keyword, campus name, faculty name |
| `includeReviews` | As in `/plan` |

Returns paging fields and `courses[]` as `{code, name, credit?, faculty?, labels?, campus?, teachers?,
slots?, review?}`. Electives are course-level: there is no class list, so import them with `course` only.

## /reviews

| Parameter | Notes |
|---|---|
| `courseId` or `courseCode` | One is required (`400` otherwise) |
| `teacherName` | Narrows to one teacher; an explicit name with no match returns `404` |
| `limit` | Reviews to return, default 5, max 20 |
| `maxChars` | Characters per review, default 280, max 1000 |

Returns `courseId`, `code?`, `name`, `teacher?`, `rating?`, `count`, `dist?` (rating distribution),
`ai?`, and `reviews[]` as `{rating?, text, helpful?, date?}`. Review text is plain text with markup
removed. The AI summary is read from cache only; requesting it never triggers generation.

## Slot format

```text
<Day> <sections> (<weeks>) <room>
Mon 1-2 (1-16w) A101
Wed 3-4 (2-16w(even)) B202
Fri 5-6 (1,3,5-9w)
```

- `Day`: `Mon` … `Sun`. Sections are the class periods of that day.
- Weeks: ranges and lists with a trailing `w`; `(odd)` / `(even)` marks a regular every-other-week range.
- The room is omitted when unknown.

## Import payload

```json
{
  "v": 1,
  "calendarId": 123,
  "name": "Plan from my assistant",
  "items": [
    {"course": "CCE3404", "class": "CCE340401"},
    {"course": "AFD0007"}
  ]
}
```

| Field | Rule |
|---|---|
| `v` | Always `1` |
| `calendarId` | The semester all items belong to; the scheduler refuses a mismatch |
| `name` | Optional plan name, up to 40 characters |
| `items` | 1-40 entries; `course` is required, `class` is optional and must be one of that course's class codes |

Link form: `<root>/schedule#import=` followed by the base64url encoding (UTF-8, no padding) of the
JSON. The fragment never reaches the server. The scheduler shows the plan and saves it as a new plan
only after the student confirms; unknown courses or classes are listed and skipped, never guessed.
