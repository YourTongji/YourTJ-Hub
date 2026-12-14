<script setup lang="ts">
import { Pencil, Trash2 } from '@lucide/vue'
import { adminText } from '@/admin/runtime/i18n-text'

defineProps<{ label: string }>()
defineEmits<{ edit: [], remove: [] }>()
</script>

<template>
  <span class="inline-flex shrink-0 items-center gap-0.5 font-normal text-muted-foreground">
    <button
      type="button"
      class="inline-flex size-7 items-center justify-center rounded-md hover:bg-accent hover:text-foreground pointer-coarse:size-11"
      :aria-label="adminText('k005j') + ' ' + label"
      @click.stop="$emit('edit')"
    >
      <Pencil class="size-3.5" />
    </button>
    <button
      type="button"
      class="inline-flex size-7 items-center justify-center rounded-md hover:bg-destructive/10 hover:text-destructive pointer-coarse:size-11"
      :aria-label="adminText('k005i') + ' ' + label"
      @click.stop="$emit('remove')"
    >
      <Trash2 class="size-3.5" />
    </button>
  </span>
</template>
