<script setup>
import { computed, onMounted, ref, watch } from 'vue';
import { useI18n } from 'vue-i18n';
import { useStore, useMapGetter } from 'dashboard/composables/store';
import { useAlert } from 'dashboard/composables';

const props = defineProps({
  contact: { type: Object, default: () => ({}) },
});

const STAGES = [
  'new_lead',
  'replied',
  'potential',
  'closing',
  'payment_made',
  'sent',
];
const TIERS = ['Regular', 'Silver', 'Gold', 'VIP'];

const { t } = useI18n();
const store = useStore();
const agents = useMapGetter('agents/getAgents');

const attrs = computed(() => props.contact.additional_attributes || {});

// Free-text fields are edited locally and saved on blur.
const followUpNote = ref('');
const memberName = ref('');
const address = ref('');
watch(
  () => props.contact.id,
  () => {
    followUpNote.value = attrs.value.follow_up_note || '';
    memberName.value = attrs.value.member_name || '';
    address.value = attrs.value.address || '';
  },
  { immediate: true }
);

// Purchase records: [{ date: 'YYYY-MM-DD', item, amount }], newest first, in additional_attributes.purchases.
const today = () => new Date().toISOString().slice(0, 10);
const purchases = computed(() =>
  Array.isArray(attrs.value.purchases) ? attrs.value.purchases : []
);
const purchaseTotal = computed(() =>
  purchases.value.reduce((sum, p) => sum + (Number(p.amount) || 0), 0)
);
const formatRM = value =>
  `RM ${Number(value || 0).toLocaleString('en-MY', {
    minimumFractionDigits: 2,
    maximumFractionDigits: 2,
  })}`;
const newPurchase = ref({ date: today(), item: '', amount: '' });
const showPurchaseForm = ref(false);

// <input type="datetime-local"> works in local time without a zone.
const toLocalInput = iso => {
  if (!iso) return '';
  const date = new Date(iso);
  const offset = date.getTimezoneOffset() * 60000;
  return new Date(date - offset).toISOString().slice(0, 16);
};
const followUpLocal = computed(() => toLocalInput(attrs.value.follow_up_at));
const isOverdue = computed(
  () =>
    attrs.value.follow_up_at && new Date(attrs.value.follow_up_at) < new Date()
);

const save = async changes => {
  try {
    await store.dispatch('contacts/update', {
      id: props.contact.id,
      additional_attributes: changes,
    });
    useAlert(t('CONTACT_PANEL.CLIENT_INFO.SAVED'));
  } catch {
    useAlert(t('CONTACT_PANEL.CLIENT_INFO.SAVE_ERROR'));
  }
};

const saveIfChanged = (key, value) => {
  const next = value.trim() || null;
  if (next !== (attrs.value[key] || null)) save({ [key]: next });
};

const onStage = e =>
  save({
    pipeline_stage: e.target.value || null,
    pipeline_stage_at: new Date().toISOString(),
  });
const onPic = e => save({ pic_user_id: Number(e.target.value) || null });
const onFollowUp = e =>
  save({
    follow_up_at: e.target.value
      ? new Date(e.target.value).toISOString()
      : null,
  });
const onTier = e => save({ member_tier: e.target.value || null });
const onBirthday = e => save({ birthday: e.target.value || null });

const addPurchase = async () => {
  const { date, item, amount } = newPurchase.value;
  if (!item.trim()) return;
  const entry = {
    date: date || today(),
    item: item.trim(),
    amount: Number(amount) || 0,
  };
  const next = [entry, ...purchases.value].sort((a, b) =>
    b.date.localeCompare(a.date)
  );
  await save({ purchases: next });
  newPurchase.value = { date: today(), item: '', amount: '' };
  showPurchaseForm.value = false;
};
const removePurchase = index =>
  save({ purchases: purchases.value.filter((_, i) => i !== index) });

onMounted(() => {
  if (!agents.value.length) store.dispatch('agents/get');
});
</script>

<template>
  <div class="flex flex-col gap-3 px-2 pb-2 text-sm">
    <label class="flex flex-col gap-1">
      <span class="text-xs text-n-slate-11">
        {{ t('CONTACT_PANEL.CLIENT_INFO.STAGE') }}
      </span>
      <select
        :value="attrs.pipeline_stage || ''"
        class="!mb-0 !h-8 !py-0"
        @change="onStage"
      >
        <option value="">{{ t('CONTACT_PANEL.CLIENT_INFO.NO_STAGE') }}</option>
        <option v-for="stage in STAGES" :key="stage" :value="stage">
          {{ t(`PIPELINE.STAGES.${stage.toUpperCase()}`) }}
        </option>
      </select>
    </label>
    <label class="flex flex-col gap-1">
      <span class="text-xs text-n-slate-11">
        {{ t('CONTACT_PANEL.CLIENT_INFO.PIC') }}
      </span>
      <select
        :value="attrs.pic_user_id || ''"
        class="!mb-0 !h-8 !py-0"
        @change="onPic"
      >
        <option value="">{{ t('CONTACT_PANEL.CLIENT_INFO.NO_PIC') }}</option>
        <option v-for="agent in agents" :key="agent.id" :value="agent.id">
          {{ agent.available_name || agent.name }}
        </option>
      </select>
    </label>
    <div class="flex flex-col gap-1">
      <span class="flex items-center gap-2 text-xs text-n-slate-11">
        {{ t('CONTACT_PANEL.CLIENT_INFO.FOLLOW_UP') }}
        <span
          v-if="isOverdue"
          class="px-1.5 rounded bg-n-ruby-3 text-n-ruby-11 font-medium"
        >
          {{ t('CONTACT_PANEL.CLIENT_INFO.OVERDUE') }}
        </span>
      </span>
      <input
        type="datetime-local"
        :value="followUpLocal"
        class="!mb-0 !h-8 !py-0"
        @change="onFollowUp"
      />
      <input
        v-model="followUpNote"
        type="text"
        class="!mb-0 !h-8 !py-0"
        :placeholder="t('CONTACT_PANEL.CLIENT_INFO.FOLLOW_UP_NOTE')"
        @blur="saveIfChanged('follow_up_note', followUpNote)"
        @keyup.enter="$event.target.blur()"
      />
    </div>
    <label class="flex flex-col gap-1">
      <span class="text-xs text-n-slate-11">
        {{ t('CONTACT_PANEL.CLIENT_INFO.MEMBER_NAME') }}
      </span>
      <input
        v-model="memberName"
        type="text"
        class="!mb-0 !h-8 !py-0"
        @blur="saveIfChanged('member_name', memberName)"
        @keyup.enter="$event.target.blur()"
      />
    </label>
    <label class="flex flex-col gap-1">
      <span class="text-xs text-n-slate-11">
        {{ t('CONTACT_PANEL.CLIENT_INFO.ADDRESS') }}
      </span>
      <textarea
        v-model="address"
        rows="2"
        class="!mb-0 !py-1.5 text-sm resize-none"
        :placeholder="t('CONTACT_PANEL.CLIENT_INFO.ADDRESS_PLACEHOLDER')"
        @blur="saveIfChanged('address', address)"
      />
    </label>
    <div class="grid grid-cols-2 gap-2">
      <label class="flex flex-col gap-1">
        <span class="text-xs text-n-slate-11">
          {{ t('CONTACT_PANEL.CLIENT_INFO.MEMBER_TIER') }}
        </span>
        <select
          :value="attrs.member_tier || ''"
          class="!mb-0 !h-8 !py-0"
          @change="onTier"
        >
          <option value="">—</option>
          <option v-for="tier in TIERS" :key="tier" :value="tier">
            {{ tier }}
          </option>
        </select>
      </label>
      <label class="flex flex-col gap-1">
        <span class="text-xs text-n-slate-11">
          {{ t('CONTACT_PANEL.CLIENT_INFO.BIRTHDAY') }}
        </span>
        <input
          type="date"
          :value="attrs.birthday || ''"
          class="!mb-0 !h-8 !py-0"
          @change="onBirthday"
        />
      </label>
    </div>
    <div class="flex flex-col gap-1.5">
      <div class="flex items-center justify-between">
        <span class="text-xs text-n-slate-11">
          {{ t('CONTACT_PANEL.CLIENT_INFO.PURCHASES') }}
        </span>
        <button
          class="text-xs text-n-brand hover:underline"
          @click="showPurchaseForm = !showPurchaseForm"
        >
          {{ t('CONTACT_PANEL.CLIENT_INFO.ADD_PURCHASE') }}
        </button>
      </div>
      <p v-if="purchases.length" class="text-xs text-n-slate-12">
        {{
          t(
            'CONTACT_PANEL.CLIENT_INFO.PURCHASE_SUMMARY',
            { count: purchases.length, total: formatRM(purchaseTotal) },
            purchases.length
          )
        }}
      </p>
      <p v-else-if="!showPurchaseForm" class="text-xs text-n-slate-10">
        {{ t('CONTACT_PANEL.CLIENT_INFO.NO_PURCHASES') }}
      </p>
      <div
        v-if="showPurchaseForm"
        class="flex flex-col gap-1.5 p-2 rounded-lg bg-n-alpha-1"
      >
        <input
          v-model="newPurchase.item"
          type="text"
          class="!mb-0 !h-8 !py-0"
          :placeholder="t('CONTACT_PANEL.CLIENT_INFO.PURCHASE_ITEM')"
          @keyup.enter="addPurchase"
        />
        <div class="grid grid-cols-2 gap-1.5">
          <input
            v-model="newPurchase.date"
            type="date"
            class="!mb-0 !h-8 !py-0"
          />
          <input
            v-model="newPurchase.amount"
            type="number"
            min="0"
            step="0.01"
            class="!mb-0 !h-8 !py-0"
            :placeholder="t('CONTACT_PANEL.CLIENT_INFO.PURCHASE_AMOUNT')"
            @keyup.enter="addPurchase"
          />
        </div>
        <button
          class="h-7 text-xs font-medium rounded-md bg-n-brand text-white disabled:opacity-50"
          :disabled="!newPurchase.item.trim()"
          @click="addPurchase"
        >
          {{ t('CONTACT_PANEL.CLIENT_INFO.SAVE_PURCHASE') }}
        </button>
      </div>
      <ul v-if="purchases.length" class="flex flex-col gap-1">
        <li
          v-for="(purchase, index) in purchases"
          :key="`${purchase.date}-${index}`"
          class="flex items-center gap-2 text-xs group"
        >
          <span class="text-n-slate-10 tabular-nums shrink-0">
            {{ purchase.date }}
          </span>
          <span class="flex-1 truncate text-n-slate-12">
            {{ purchase.item }}
          </span>
          <span class="tabular-nums text-n-slate-12">
            {{ formatRM(purchase.amount) }}
          </span>
          <button
            class="invisible text-n-slate-10 hover:text-n-ruby-11 group-hover:visible"
            :title="t('CONTACT_PANEL.CLIENT_INFO.REMOVE_PURCHASE')"
            @click="removePurchase(index)"
          >
            <span class="i-lucide-x size-3" />
          </button>
        </li>
      </ul>
    </div>
  </div>
</template>
