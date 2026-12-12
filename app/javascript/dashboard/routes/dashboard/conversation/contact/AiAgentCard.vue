<script setup>
import { computed, ref, watch } from 'vue';
import { useI18n } from 'vue-i18n';
import { useStore, useMapGetter } from 'dashboard/composables/store';
import { useAlert } from 'dashboard/composables';
import Button from 'dashboard/components-next/button/Button.vue';
import InboxesAPI from 'dashboard/api/inboxes';

const props = defineProps({
  contact: { type: Object, default: () => ({}) },
});

const { t } = useI18n();
const store = useStore();
const currentChat = useMapGetter('getSelectedChat');
const currentUser = useMapGetter('getCurrentUser');

// Loaded fresh, not from the cached inbox list: linking an assistant does not refresh that cache.
const inboxCache = {};
const inbox = ref({});
watch(
  () => currentChat.value.inbox_id,
  async inboxId => {
    inbox.value = {};
    if (!inboxId) return;
    try {
      inboxCache[inboxId] ||= InboxesAPI.show(inboxId).then(r => r.data);
      const data = await inboxCache[inboxId];
      if (currentChat.value.inbox_id === inboxId) inbox.value = data;
    } catch {
      delete inboxCache[inboxId];
    }
  },
  { immediate: true }
);
// '' follows the assistant's mode; 'auto' / 'draft' is this person's own setting.
const contactMode = computed(
  () => props.contact.additional_attributes?.captain_reply_mode || ''
);
const effectiveMode = computed(
  () => contactMode.value || inbox.value.captain_reply_mode || 'draft'
);
// replying: AI answers by itself right now; team: AI is allowed but a person has the chat; drafting: AI only drafts.
const state = computed(() => {
  if (effectiveMode.value !== 'auto') return 'drafting';
  return currentChat.value.status === 'pending' ? 'replying' : 'team';
});

const takeOver = async () => {
  const conversationId = currentChat.value.id;
  await store.dispatch('toggleStatus', { conversationId, status: 'open' });
  await store.dispatch('assignAgent', {
    conversationId,
    agentId: currentUser.value.id,
    assigneeType: 'User',
  });
  useAlert(t('CONTACT_PANEL.AI_AGENT.TAKEN_OVER'));
};

const letAiReply = async () => {
  await store.dispatch('toggleStatus', {
    conversationId: currentChat.value.id,
    status: 'pending',
  });
  useAlert(t('CONTACT_PANEL.AI_AGENT.HANDED_BACK'));
};

const onModeChange = async event => {
  await store.dispatch('contacts/update', {
    id: props.contact.id,
    additional_attributes: { captain_reply_mode: event.target.value || null },
  });
  useAlert(t('CONTACT_PANEL.AI_AGENT.SAVED'));
};
</script>

<template>
  <div
    v-if="inbox.captain_active"
    class="mx-4 mb-3 p-3 rounded-xl outline outline-1 outline-n-weak"
  >
    <div class="flex items-center gap-3">
      <span
        class="flex items-center justify-center rounded-lg size-8 bg-n-amber-3 text-n-amber-11"
      >
        <span class="i-lucide-sparkles size-4" />
      </span>
      <div class="flex flex-col flex-1 min-w-0">
        <span class="text-sm font-medium text-n-slate-12">
          {{ t(`CONTACT_PANEL.AI_AGENT.STATE.${state.toUpperCase()}`) }}
        </span>
        <span class="flex items-center gap-1.5 text-xs text-n-slate-11">
          <span
            class="rounded-full size-1.5"
            :class="state === 'replying' ? 'bg-n-teal-9' : 'bg-n-slate-8'"
          />
          {{ t(`CONTACT_PANEL.AI_AGENT.STATE_HINT.${state.toUpperCase()}`) }}
        </span>
      </div>
    </div>
    <Button
      v-if="state === 'replying'"
      class="w-full mt-3"
      :label="t('CONTACT_PANEL.AI_AGENT.TAKE_OVER')"
      amber
      faded
      sm
      @click="takeOver"
    />
    <Button
      v-else-if="state === 'team'"
      class="w-full mt-3"
      :label="t('CONTACT_PANEL.AI_AGENT.LET_AI_REPLY')"
      slate
      faded
      sm
      @click="letAiReply"
    />
    <label
      class="flex items-center justify-between gap-2 mt-3 text-xs text-n-slate-11"
      :title="t('CONTACT_PANEL.AI_REPLY.HINT')"
    >
      {{ t('CONTACT_PANEL.AI_REPLY.LABEL') }}
      <select
        :value="contactMode"
        class="!mb-0 !w-auto !h-7 !py-0 text-xs"
        @change="onModeChange"
      >
        <option value="">{{ t('CONTACT_PANEL.AI_REPLY.DEFAULT') }}</option>
        <option value="auto">{{ t('CONTACT_PANEL.AI_REPLY.ON') }}</option>
        <option value="draft">{{ t('CONTACT_PANEL.AI_REPLY.OFF') }}</option>
      </select>
    </label>
  </div>
</template>
