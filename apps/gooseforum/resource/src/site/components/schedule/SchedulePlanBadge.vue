<script setup lang="ts">
defineProps<{ name: string }>()
</script>

<template>
  <span class="flex min-w-0 shrink-0 items-center gap-1.5 rounded-full bg-primary/10 px-2.5 py-1 text-xs font-semibold text-primary">
    <span class="h-1.5 w-1.5 shrink-0 rounded-full bg-emerald-500" aria-hidden="true" />
    <span class="truncate">{{ name }}</span>
  </span>
</template>
