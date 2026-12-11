module Enterprise::Concerns::Contact
  extend ActiveSupport::Concern

  # A person's own AI reply setting (additional_attributes['captain_reply_mode']): 'auto' lets Captain reply
  # to them by itself, 'draft' only drafts for a human. Blank follows the assistant's reply mode.
  CAPTAIN_REPLY_MODES = %w[auto draft].freeze

  included do
    has_many :campaign_recipients, dependent: :destroy_async

    validate :validate_captain_reply_mode
    after_update_commit :apply_captain_reply_mode, if: :captain_reply_mode_changed?
  end

  def captain_reply_mode
    additional_attributes.is_a?(Hash) ? additional_attributes['captain_reply_mode'].presence : nil
  end

  private

  def validate_captain_reply_mode
    return if captain_reply_mode.nil? || CAPTAIN_REPLY_MODES.include?(captain_reply_mode)

    errors.add(:additional_attributes, "captain_reply_mode must be one of #{CAPTAIN_REPLY_MODES.join(', ')}")
  end

  def captain_reply_mode_changed?
    return false unless saved_change_to_additional_attributes?

    before, after = saved_change_to_additional_attributes.map do |attributes|
      attributes.is_a?(Hash) ? attributes['captain_reply_mode'].presence : nil
    end
    before != after
  end

  # Ongoing conversations follow the new setting right away: switching the AI on hands them to Captain
  # (pending), switching it off hands them back to humans (open). Resolved ones follow it when they reopen.
  def apply_captain_reply_mode
    conversations.where(inbox_id: ::CaptainInbox.select(:inbox_id), status: %i[open pending]).find_each do |conversation|
      if conversation.bot_handles?
        conversation.pending! if conversation.open?
      elsif conversation.pending?
        conversation.open!
      end
    end
  end
end
