# Sales pipeline stage of a contact, kept in additional_attributes['pipeline_stage'].
# A contact with no stage who chatted in the last NEW_LEAD_WINDOW shows up as a new lead on its own;
# 'removed' takes a contact off the board. additional_attributes['pic_user_id'] is the person in charge of following up.
module ContactPipeline
  STAGES = %w[new_lead replied potential closing payment_made sent].freeze
  REMOVED = 'removed'.freeze
  ALLOWED = (STAGES + [REMOVED]).freeze
  NEW_LEAD_WINDOW = 30.days
  PER_STAGE = 50

  def self.scope_for(account, stage, pic_id = nil)
    contacts = account.contacts.where(blocked: false)
    contacts = contacts.where("contacts.additional_attributes->>'pic_user_id' = ?", pic_id.to_s) if pic_id.present?
    explicit = contacts.where("contacts.additional_attributes->>'pipeline_stage' = ?", stage)
    return explicit unless stage == 'new_lead'

    explicit.or(
      contacts.where("contacts.additional_attributes->>'pipeline_stage' IS NULL")
              .where(last_activity_at: NEW_LEAD_WINDOW.ago..)
    )
  end

  def self.board(account, pic_id = nil)
    STAGES.map do |stage|
      scope = scope_for(account, stage, pic_id)
      { key: stage, count: scope.count,
        contacts: scope.order(Arel.sql('contacts.last_activity_at DESC NULLS LAST')).limit(PER_STAGE).to_a }
    end
  end

  # contact_id => [display_id, inbox_id] of the contact's latest conversation, for click-through.
  def self.latest_conversations(account, contact_ids)
    account.conversations.where(contact_id: contact_ids).order(:id)
           .pluck(:contact_id, :display_id, :inbox_id)
           .each_with_object({}) { |(contact_id, display_id, inbox_id), map| map[contact_id] = { display_id: display_id, inbox_id: inbox_id } }
  end
end
