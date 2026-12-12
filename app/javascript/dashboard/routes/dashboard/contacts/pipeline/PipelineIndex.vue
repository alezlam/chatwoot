<script setup>
import { computed, onMounted, ref } from 'vue';
import { useI18n } from 'vue-i18n';
import { useRouter } from 'vue-router';
import Draggable from 'vuedraggable';
import { useAlert } from 'dashboard/composables';
import { useMapGetter, useStore } from 'dashboard/composables/store';
import { dynamicTime } from 'shared/helpers/timeHelper';
import PipelineAPI from 'dashboard/api/pipeline';
import Avatar from 'dashboard/components-next/avatar/Avatar.vue';
import Button from 'dashboard/components-next/button/Button.vue';
import Spinner from 'dashboard/components-next/spinner/Spinner.vue';

const { t } = useI18n();
const router = useRouter();
const store = useStore();
const accountId = useMapGetter('getCurrentAccountId');
const agents = useMapGetter('agents/getAgents');

// '' = everyone, 'me' = my customers, or a user id.
const picFilter = ref('');
const agentName = id =>
  agents.value.find(agent => agent.id === Number(id))?.available_name ||
  agents.value.find(agent => agent.id === Number(id))?.name;

const followUp = contact => {
  const at = contact.additional_attributes?.follow_up_at;
  if (!at) return null;
  return {
    label: new Date(at).toLocaleString([], {
      day: 'numeric',
      month: 'short',
      hour: 'numeric',
      minute: '2-digit',
    }),
    overdue: new Date(at) < new Date(),
  };
};

const stages = ref([]);
const isLoading = ref(true);

const total = computed(() =>
  stages.value.reduce((sum, stage) => sum + stage.count, 0)
);

const fetchBoard = async () => {
  try {
    const { data } = await PipelineAPI.get(
      picFilter.value ? { pic: picFilter.value } : {}
    );
    stages.value = data.stages;
  } catch {
    useAlert(t('PIPELINE.LOAD_ERROR'));
  } finally {
    isLoading.value = false;
  }
};

const moveContact = async (contact, stage) => {
  try {
    await PipelineAPI.move(contact.id, stage);
  } catch {
    useAlert(t('PIPELINE.MOVE_ERROR'));
    await fetchBoard();
  }
};

// vuedraggable fires `removed` on the column a card left and `added` on the one it was dropped into.
const onChange = (stage, event) => {
  if (event.removed) stage.count = Math.max(0, stage.count - 1);
  if (event.added) {
    stage.count += 1;
    moveContact(event.added.element, stage.key);
  }
};

const removeContact = (stage, contact) => {
  stage.contacts = stage.contacts.filter(c => c.id !== contact.id);
  stage.count = Math.max(0, stage.count - 1);
  moveContact(contact, 'removed');
};

const openContact = contact => {
  const conversation = contact.last_conversation;
  if (conversation) {
    router.push(
      `/app/accounts/${accountId.value}/conversations/${conversation.display_id}`
    );
  } else {
    router.push(`/app/accounts/${accountId.value}/contacts/${contact.id}`);
  }
};

onMounted(() => {
  fetchBoard();
  if (!agents.value.length) store.dispatch('agents/get');
});
</script>

<template>
  <section class="flex flex-col w-full h-full overflow-hidden bg-n-surface-1">
    <header class="flex items-start justify-between gap-4 px-6 pt-6 pb-4">
      <div class="flex flex-col gap-1">
        <h1 class="text-xl font-medium text-n-slate-12">
          {{ t('PIPELINE.HEADER') }}
        </h1>
        <p class="text-sm text-n-slate-11">
          {{ t('PIPELINE.DESCRIPTION', { count: total }, total) }}
        </p>
      </div>
      <div class="flex items-center gap-2">
        <select
          v-model="picFilter"
          class="!mb-0 !w-auto !h-8 !py-0 text-sm"
          @change="fetchBoard"
        >
          <option value="">{{ t('PIPELINE.PIC_ALL') }}</option>
          <option value="me">{{ t('PIPELINE.PIC_ME') }}</option>
          <option v-for="agent in agents" :key="agent.id" :value="agent.id">
            {{ agent.available_name || agent.name }}
          </option>
        </select>
        <Button
          icon="i-lucide-refresh-cw"
          :label="t('PIPELINE.REFRESH')"
          slate
          faded
          sm
          @click="fetchBoard"
        />
      </div>
    </header>
    <div v-if="isLoading" class="flex items-center justify-center flex-1">
      <Spinner :size="24" />
    </div>
    <main v-else class="flex flex-1 gap-3 px-6 pb-6 overflow-x-auto">
      <div
        v-for="stage in stages"
        :key="stage.key"
        class="flex flex-col shrink-0 w-72 rounded-xl bg-n-alpha-1 outline outline-1 outline-n-weak"
      >
        <div class="flex items-center justify-between px-3 py-2.5">
          <span class="text-sm font-medium text-n-slate-12">
            {{ t(`PIPELINE.STAGES.${stage.key.toUpperCase()}`) }}
          </span>
          <span
            class="px-2 text-xs rounded-full bg-n-alpha-2 text-n-slate-11 tabular-nums"
          >
            {{ stage.count }}
          </span>
        </div>
        <Draggable
          v-model="stage.contacts"
          group="pipeline"
          item-key="id"
          animation="150"
          ghost-class="opacity-40"
          class="flex flex-col flex-1 gap-2 px-2 pb-2 overflow-y-auto min-h-24"
          @change="onChange(stage, $event)"
        >
          <template #item="{ element }">
            <div
              class="flex items-start gap-2 p-2.5 rounded-lg cursor-grab bg-n-solid-1 outline outline-1 outline-n-weak hover:outline-n-strong group"
              @click="openContact(element)"
            >
              <Avatar
                :src="element.thumbnail"
                :name="element.name || element.phone_number || ''"
                :size="28"
                rounded-full
              />
              <div class="flex flex-col flex-1 min-w-0">
                <span class="text-sm font-medium truncate text-n-slate-12">
                  {{ element.name || element.phone_number }}
                </span>
                <span
                  v-if="element.phone_number && element.name"
                  class="text-xs truncate text-n-slate-11"
                >
                  {{ element.phone_number }}
                </span>
                <span
                  v-if="element.last_activity_at"
                  class="text-xs text-n-slate-10"
                >
                  {{ dynamicTime(element.last_activity_at) }}
                </span>
                <div
                  v-if="
                    element.additional_attributes?.pic_user_id ||
                    followUp(element)
                  "
                  class="flex flex-wrap items-center gap-1.5 mt-1.5"
                >
                  <span
                    v-if="element.additional_attributes?.pic_user_id"
                    class="inline-flex items-center gap-1 px-1.5 rounded text-xs bg-n-alpha-2 text-n-slate-11"
                  >
                    <span class="i-lucide-user-round size-3" />
                    {{ agentName(element.additional_attributes.pic_user_id) }}
                  </span>
                  <span
                    v-if="followUp(element)"
                    class="inline-flex items-center gap-1 px-1.5 rounded text-xs"
                    :class="
                      followUp(element).overdue
                        ? 'bg-n-ruby-3 text-n-ruby-11'
                        : 'bg-n-alpha-2 text-n-slate-11'
                    "
                    :title="element.additional_attributes.follow_up_note"
                  >
                    <span class="i-lucide-calendar-clock size-3" />
                    {{ followUp(element).label }}
                  </span>
                </div>
              </div>
              <button
                class="invisible p-0.5 rounded text-n-slate-10 hover:text-n-ruby-11 group-hover:visible"
                :title="t('PIPELINE.REMOVE')"
                @click.stop="removeContact(stage, element)"
              >
                <span class="i-lucide-x size-3.5" />
              </button>
            </div>
          </template>
        </Draggable>
        <p
          v-if="stage.count > stage.contacts.length"
          class="px-3 pb-2 text-xs text-n-slate-10"
        >
          {{
            t('PIPELINE.MORE', { count: stage.count - stage.contacts.length })
          }}
        </p>
      </div>
    </main>
  </section>
</template>
