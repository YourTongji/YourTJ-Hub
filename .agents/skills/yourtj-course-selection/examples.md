# YourTJ Course Selection Examples

Replace `<root>` with the site origin. Quote URLs in the shell; `&` otherwise starts a background job.

## Request templates

```bash
ROOT='<root>'
API="$ROOT/api/v1/skills/course-selection"

curl -fsS "$API/meta"
curl -fsS "$API/majors?calendarId=123&grade=2024&q=土木"
curl -fsS "$API/plan?calendarId=123&grade=2024&majorCode=03014&nature=required&includeClasses=true&limit=20"
curl -fsS "$API/plan?calendarId=123&grade=2024&majorCode=03014&nature=selective&includeClasses=false"
curl -fsS "$API/electives?calendarId=123&typeIds=4,5&day=3&section=5&limit=10"
curl -fsS "$API/reviews?courseCode=CCE3412&teacherName=梁发云&limit=5&maxChars=200"
```

Non-ASCII query values must be URL-encoded when your HTTP client does not do it for you.

## Worked session

Student: "I'm a 2024 civil engineering student. Plan next semester's required courses and add one
general elective on Wednesday evening. Fridays should stay free if possible."

1. `/meta` → `activeCalendarId: 123` ("2026-2027学年第2学期"); `optionalTypes` lists the elective
   categories. Tell the student which semester you are planning.
2. `/majors?calendarId=123&grade=2024&q=土木` → `{"code":"03014","name":"2024(03014 土木工程)"}`.
3. `/plan?...&majorCode=03014&nature=required` → for each course, pick one class whose slots avoid
   Friday and do not conflict with classes already chosen. When every class of a required course
   falls on Friday, say so and keep the best option instead of dropping the course silently.
4. `/electives?calendarId=123&day=3&section=5&limit=10` → shortlist two or three electives; fetch
   `/reviews` only for those.
5. Present the plan:

   | Course | Class | Slots | Teacher | Credits |
   |---|---|---|---|---|
   | 建筑结构设计 CCE3404 | CCE340401 | Mon 1-2 (1-16w) 南312; Wed 3-4 (1-16w) 南312 | 郭小农、高向玲 | 3.5 |
   | 土木工程结构 CCE3412 | CCE341201 | Thu 3-4 (1-12w) 北322 | 李建中 et al. | 1.5 |
   | 世界大战与局部战争 AFD0007 | (pick in scheduler) | Wed 7-10 (1-12w) 一教324 | 郑义炜 | 1.5 |

6. After the student agrees, build the import payload and link.

## Build the import link

Python:

```python
import base64, json

payload = {
    "v": 1,
    "calendarId": 123,
    "name": "2024 土木 · draft",
    "items": [
        {"course": "CCE3404", "class": "CCE340401"},
        {"course": "CCE3412", "class": "CCE341201"},
        {"course": "AFD0007"},
    ],
}
raw = json.dumps(payload, ensure_ascii=False, separators=(",", ":")).encode("utf-8")
token = base64.urlsafe_b64encode(raw).decode("ascii").rstrip("=")
print(f"<root>/schedule#import={token}")
```

JavaScript:

```js
const raw = new TextEncoder().encode(JSON.stringify(payload))
const token = btoa(String.fromCharCode(...raw)).replaceAll('+', '-').replaceAll('/', '_').replace(/=+$/, '')
console.log(`<root>/schedule#import=${token}`)
```

Give the student both the link and the raw JSON. If the link is cut off by their chat app, they can
paste the JSON into the scheduler's "Use an agent" dialog instead.
