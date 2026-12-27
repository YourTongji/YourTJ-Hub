<script setup lang="ts">
import { computed, onBeforeUnmount, onMounted, ref, watch } from 'vue'
import { useI18n } from 'vue-i18n'
import {
  getPkCalendars,
  getPkCourseDetails,
  getPkCoursesByTime,
  getPkLatestUpdate,
} from '@/runtime/pk-api'
import type { PkCalendar, PkCourse } from '@/site/types/pk'
import { hasTwelfthSection } from '@/site/utils/sectionTimes'
import { officialLocationApplies, type CampusMapTarget, type OfficialMapLocation, type LocationLookupContext } from '@/site/campus-map/official-location'
import CampusMapLocationChoices from './CampusMapLocationChoices.vue'

interface ScheduleEntry {
  key: string
  courseName: string
  courseCode: string
  campus: string
  room: string
  teacher: string
  arrangementText: string
}

const props = defineProps<{
  resolveLocation: (campus: string, room: string, context?: LocationLookupContext) => Promise<OfficialMapLocation[]>
  matchLocation?: (campus: string, room: string, context?: LocationLookupContext) => OfficialMapLocation[]
  building?: { campusId: string; featureId: string; name: string }
}>()
const emit = defineEmits<{ select: [target: CampusMapTarget | null] }>()
const { t } = useI18n()
const calendars = ref<PkCalendar[]>([])
const calendarId = ref<number>()
const latestSyncDate = ref<string | null>(null)
const day = ref(1)
const section = ref(1)
const week = ref(1)
const dateMode = ref(false)
const search = ref('')
const state = ref<'loading-calendar' | 'ready' | 'loading' | 'error'>('loading-calendar')
const entries = ref<ScheduleEntry[]>([])
const selected = ref<ScheduleEntry | null>(null)
const locationResolved = ref(false)
const selectedLocations = ref<OfficialMapLocation[]>([])
const selectedLocationIndex = ref<number | null>(null)
let requestVersion = 0
let selectionVersion = 0

const filteredEntries = computed(() => {
  const query = search.value.trim().toLocaleLowerCase()
  if (!query) return entries.value
  return entries.value.filter((entry) =>
    `${entry.courseName} ${entry.courseCode} ${entry.campus} ${entry.room} ${entry.teacher}`
      .toLocaleLowerCase().includes(query),
  )
})
const periods = computed(() => {
  const legacy = hasTwelfthSection(calendarId.value)
  return [
    [1, 2], [3, 4], [5, 6], [7, 8], [9, 9], [10, legacy ? 12 : 11],
  ]
})
const queryDate = ref(new Intl.DateTimeFormat('en-CA', { timeZone: 'Asia/Shanghai' }).format(new Date()))
const selectedCalendar = computed(() => (calendars.value ?? []).find((calendar) => calendar.calendarId === calendarId.value))
const dateSelection = computed(() => {
  const startDate = selectedCalendar.value?.startDate
  if (!dateMode.value || !startDate) return undefined
  const start = Date.parse(`${startDate}T00:00:00Z`)
  const target = Date.parse(`${queryDate.value}T00:00:00Z`)
  const offset = Math.floor((target - start) / 86_400_000)
  const targetWeek = Math.floor(offset / 7) + 1
  const targetDay = new Date(target).getUTCDay() || 7
  if (!Number.isFinite(start) || !Number.isFinite(target) || offset < 0 || targetWeek > 20 ||
    (selectedCalendar.value?.endDate && queryDate.value > selectedCalendar.value.endDate)) return undefined
  return { day: targetDay, week: targetWeek }
})
const displayedScheduleDate = computed(() => {
  if (dateMode.value) return queryDate.value
  const startDate = selectedCalendar.value?.startDate
  if (!startDate) return null
  const target = Date.parse(`${startDate}T00:00:00Z`) + ((week.value - 1) * 7 + day.value - 1) * 86_400_000
  return new Date(target).toISOString().slice(0, 10)
})

// A result and its map pin belong to the exact submitted filters.
watch([calendarId, day, section, week, dateMode, queryDate, () => props.building], () => {
  requestVersion++
  selectionVersion++
  entries.value = []
  selected.value = null
  clearLocation()
  if (state.value === 'loading') state.value = 'ready'
  emit('select', null)
}, { flush: 'sync' })

async function loadCalendars() {
  state.value = 'loading-calendar'
  try {
    calendars.value = (await getPkCalendars()) ?? []
    calendarId.value = calendars.value[0]?.calendarId
    state.value = calendars.value.length ? 'ready' : 'error'
    void getPkLatestUpdate().then((value) => { latestSyncDate.value = value.latestSyncAt }).catch(() => {})
  } catch {
    state.value = 'error'
  }
}

async function searchSchedule() {
  const selection = dateMode.value ? dateSelection.value : { day: day.value, week: week.value }
  if (!calendarId.value || !selection || !Number.isInteger(selection.week) || selection.week < 1 || selection.week > 20) return
  const version = ++requestVersion
  const term = calendarId.value
  const period = section.value
  selected.value = null
  clearLocation()
  emit('select', null)
  state.value = 'loading'
  try {
    const result = await getPkCoursesByTime(term, selection.day, period, true)
    if (version !== requestVersion) return
    const courses = result.courses
    const codes = [...new Set(courses.map((course) => course.courseCode).filter(Boolean))]
    const detailMap: Record<string, Awaited<ReturnType<typeof getPkCourseDetails>>[string]> = {}
    for (let i = 0; i < codes.length; i += 500) {
      Object.assign(detailMap, await getPkCourseDetails(term, codes.slice(i, i + 500)))
      if (version !== requestVersion) return
    }
    if (version !== requestVersion) return
    const slots = period === 6
      ? [10, 11, ...(hasTwelfthSection(term) ? [12] : [])]
      : periods.value[period - 1] ?? []
    const matched = courses.flatMap((course: PkCourse) =>
      (detailMap[course.courseCode] ?? []).flatMap((detail) =>
        (detail.arrangementInfo ?? [])
          .filter((arrangement) => arrangement.occupyDay === selection.day &&
            arrangement.occupyWeek?.includes(selection.week) &&
            arrangement.occupyTime?.some((period) => slots.includes(period)))
          .map((arrangement, index) => ({
            key: `${course.courseCode}:${detail.teachingClassId}:${arrangement.arrangementText}:${index}`,
            courseName: course.courseName,
            courseCode: course.courseCode,
            campus: detail.campus || course.campus?.[0] || '',
            room: arrangement.occupyRoom ?? '',
            teacher: arrangement.teacherAndCode ?? '',
            arrangementText: arrangement.arrangementText,
          })),
      ),
    )
    const building = props.building
    const matchLocation = props.matchLocation
    entries.value = building && matchLocation
      ? matched.filter((entry) => {
          return matchLocation(entry.campus, entry.room, { calendarId: term }).some((location) =>
            location.target?.campusId === building.campusId &&
            location.target.featureId === building.featureId &&
            officialLocationApplies(location, selection),
          )
        })
      : matched
    state.value = 'ready'
  } catch {
    if (version === requestVersion) state.value = 'error'
  }
}

function clearLocation() {
  selectedLocations.value = []
  selectedLocationIndex.value = null
  locationResolved.value = false
}

function chooseLocation(location: OfficialMapLocation, index: number) {
  if (!location.target) return
  selectedLocationIndex.value = selectedLocationIndex.value === index ? null : index
  emit('select', selectedLocationIndex.value !== null ? location.target : null)
}

async function locate(entry: ScheduleEntry) {
  if (selected.value === entry) {
    selected.value = null
    clearLocation()
    emit('select', null)
    return
  }
  const version = ++selectionVersion
  selected.value = entry
  clearLocation()
  emit('select', null)
  const locations = await props.resolveLocation(entry.campus, entry.room, { calendarId: calendarId.value })
  if (version !== selectionVersion || selected.value !== entry) return
  selectedLocations.value = locations
  const target = locations.length === 1 ? locations[0]?.target : undefined
  selectedLocationIndex.value = target ? 0 : null
  locationResolved.value = true
  emit('select', target ?? null)
}

onMounted(() => { void loadCalendars() })
onBeforeUnmount(() => {
  requestVersion++
  selectionVersion++
})
</script>

<template>
  <div class="atlas-schedule">
    <p class="atlas-schedule__note">{{ t('campusMap.schedule.note') }}</p>
    <p v-if="building" class="atlas-schedule__scope">{{ t('campusMap.schedule.buildingScope', { building: building.name }) }}</p>
    <label>
      <span>{{ t('campusMap.schedule.term') }}</span>
      <select v-model.number="calendarId" :disabled="state === 'loading-calendar'">
        <option v-for="calendar in calendars" :key="calendar.calendarId" :value="calendar.calendarId">{{ calendar.calendarName }}</option>
      </select>
    </label>
    <label>
      <span>{{ t('campusMap.schedule.queryMode') }}</span>
      <select v-model="dateMode">
        <option :value="false">{{ t('campusMap.schedule.weekMode') }}</option>
        <option :value="true">{{ t('campusMap.schedule.dateMode') }}</option>
      </select>
    </label>
    <div class="atlas-schedule__filters" :class="{ 'atlas-schedule__filters--date': dateMode }">
      <label v-if="!dateMode">
        <span>{{ t('campusMap.schedule.day') }}</span>
        <select v-model.number="day">
          <option v-for="(key, index) in ['mon', 'tue', 'wed', 'thu', 'fri', 'sat', 'sun']" :key="key" :value="index + 1">{{ t(`common.weekdays.${key}`) }}</option>
        </select>
      </label>
      <label>
        <span>{{ t('campusMap.schedule.period') }}</span>
        <select v-model.number="section">
          <option v-for="(period, index) in periods" :key="index" :value="index + 1">{{ t('campusMap.schedule.periodRange', { start: period[0], end: period[1] }) }}</option>
        </select>
      </label>
      <label v-if="dateMode">
        <span>{{ t('campusMap.schedule.date') }}</span>
        <input v-model="queryDate" type="date" :min="selectedCalendar?.startDate ?? undefined" :max="selectedCalendar?.endDate ?? undefined" />
      </label>
      <label v-else>
        <span>{{ t('campusMap.schedule.week') }}</span>
        <input v-model.number="week" type="number" min="1" max="20" inputmode="numeric" />
      </label>
    </div>
    <p v-if="dateMode && !selectedCalendar?.startDate" class="atlas-schedule__status" role="status">{{ t('campusMap.schedule.dateNeedsStart') }}</p>
    <p v-else-if="dateMode && !dateSelection" class="atlas-schedule__status" role="status">{{ t('campusMap.schedule.dateOutOfRange') }}</p>
    <button class="atlas-schedule__submit" type="button" :disabled="state === 'loading' || state === 'loading-calendar' || !calendarId || (dateMode && !dateSelection)" @click="searchSchedule">
      {{ t('campusMap.schedule.search') }}
    </button>
    <label class="atlas-schedule__search">
      <span class="sr-only">{{ t('campusMap.schedule.filter') }}</span>
      <input v-model="search" type="search" :placeholder="t('campusMap.schedule.filter')" />
    </label>
    <p v-if="state === 'loading-calendar' || state === 'loading'" class="atlas-schedule__status" role="status">{{ t('campusMap.schedule.loading') }}</p>
    <p v-else-if="state === 'error'" class="atlas-schedule__status" role="alert">{{ t('campusMap.schedule.unavailable') }} <button type="button" @click="calendars.length ? searchSchedule() : loadCalendars()">{{ t('campus.retry') }}</button></p>
    <p v-else-if="!filteredEntries.length" class="atlas-schedule__status" role="status">{{ search ? t('campusMap.schedule.noMatches') : t('campusMap.schedule.noCourses') }}</p>
    <div v-else class="atlas-schedule__list" aria-live="polite">
      <button v-for="entry in filteredEntries" :key="entry.key" type="button" :aria-pressed="selected === entry" @click="locate(entry)">
        <strong>{{ entry.courseName }}</strong>
        <span>{{ entry.courseCode }} · {{ entry.campus }} · {{ entry.room || t('campus.roomPending') }}</span>
        <small>{{ entry.arrangementText }}<template v-if="entry.teacher"> · {{ entry.teacher }}</template></small>
      </button>
    </div>
    <CampusMapLocationChoices
      v-if="selected && locationResolved"
      :locations="selectedLocations"
      :selected-index="selectedLocationIndex"
      @select="chooseLocation"
    />
    <p v-if="selected && locationResolved && !selectedLocations.some(location => location.target)" class="atlas-schedule__unmapped" role="status">{{ t('campusMap.mine.locationUnverified') }}</p>
    <p class="atlas-schedule__provenance"><template v-if="displayedScheduleDate">{{ t('campusMap.schedule.scheduleDate', { date: displayedScheduleDate }) }}</template><template v-else>{{ t('campusMap.schedule.weekAndDay', { week, day: t(`common.weekdays.${['mon', 'tue', 'wed', 'thu', 'fri', 'sat', 'sun'][day - 1]}`) }) }}</template><br>{{ t('campusMap.schedule.source') }}<template v-if="latestSyncDate"> · {{ t('campusMap.schedule.lastSynced', { date: latestSyncDate }) }}</template><template v-else> · {{ t('campusMap.schedule.syncUnknown') }}</template></p>
  </div>
</template>

<style scoped>
.atlas-schedule { display: grid; grid-auto-rows: max-content; align-content: start; gap: 12px; min-height: 0; overflow: auto; padding-bottom: 18px; color: #24342f; font-size: 12px; }
.atlas-schedule label { display: grid; gap: 5px; color: #62746d; }
.atlas-schedule select, .atlas-schedule input { min-width: 0; width: 100%; border: 1px solid #dce4de; border-radius: 9px; background: white; padding: 9px 10px; color: inherit; font: inherit; }
.atlas-schedule__filters { display: grid; grid-template-columns: 1fr 1.15fr .7fr; gap: 7px; }
.atlas-schedule__filters--date { grid-template-columns: minmax(0, 1fr) minmax(0, 1.15fr); }
.atlas-schedule__submit { min-height: 36px; border: 0; border-radius: 9px; background: #e7f1eb; color: #24543d; font: inherit; font-weight: 650; cursor: pointer; }
.atlas-schedule__submit:disabled { opacity: .55; cursor: wait; }
.atlas-schedule__note, .atlas-schedule__status, .atlas-schedule__unmapped { margin: 0; color: #62746d; line-height: 1.5; }
.atlas-schedule__scope, .atlas-schedule__provenance { margin: 0; color: #62746d; font-size: 11px; line-height: 1.5; }
.atlas-schedule__list { display: grid; gap: 7px; }
.atlas-schedule__list button { display: grid; gap: 4px; border: 1px solid #e1e8e3; border-radius: 10px; background: white; padding: 10px; color: inherit; text-align: left; cursor: pointer; }
.atlas-schedule__list button[aria-pressed='true'] { border-color: #58846b; box-shadow: 0 0 0 2px #58846b22; }
.atlas-schedule__list span, .atlas-schedule__list small { color: #62746d; line-height: 1.4; }
.atlas-schedule__unmapped { color: #8a5522; font-weight: 600; }
</style>
