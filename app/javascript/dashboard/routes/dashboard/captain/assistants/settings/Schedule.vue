<script setup>
import { useI18n } from 'vue-i18n';
import { useAssistantSettings } from './useAssistantSettings';
import SettingsPageLayout from 'dashboard/components-next/captain/pageComponents/assistant/settings/SettingsPageLayout.vue';
import AssistantScheduleForm from 'dashboard/components-next/captain/pageComponents/assistant/settings/AssistantScheduleForm.vue';
import AssistantReplyModeForm from 'dashboard/components-next/captain/pageComponents/assistant/settings/AssistantReplyModeForm.vue';

const { t } = useI18n();
const { assistant, updateAssistant } = useAssistantSettings();
</script>

<template>
  <SettingsPageLayout
    :heading="t('CAPTAIN.ASSISTANTS.SETTINGS.SCHEDULE.TITLE')"
    :description="t('CAPTAIN.ASSISTANTS.SETTINGS.SCHEDULE.DESCRIPTION')"
  >
    <div class="flex flex-col gap-8">
      <section class="flex flex-col gap-3">
        <div class="flex flex-col gap-1">
          <h3 class="text-base font-medium text-n-slate-12">
            {{ t('CAPTAIN.ASSISTANTS.SETTINGS.REPLY_MODE.TITLE') }}
          </h3>
          <p class="text-sm text-n-slate-11">
            {{ t('CAPTAIN.ASSISTANTS.SETTINGS.REPLY_MODE.DESCRIPTION') }}
          </p>
        </div>
        <AssistantReplyModeForm
          :assistant="assistant"
          @submit="updateAssistant"
        />
      </section>
      <section class="flex flex-col gap-3">
        <h3 class="text-base font-medium text-n-slate-12">
          {{ t('CAPTAIN.ASSISTANTS.SETTINGS.SCHEDULE.WHEN_TITLE') }}
        </h3>
        <AssistantScheduleForm
          :assistant="assistant"
          @submit="updateAssistant"
        />
      </section>
    </div>
  </SettingsPageLayout>
</template>
