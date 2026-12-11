require 'rails_helper'

# A contact's own AI reply setting (additional_attributes['captain_reply_mode']) overrides the assistant's mode.
RSpec.describe 'Captain reply mode per contact' do # rubocop:disable RSpec/DescribeClass
  let(:account) { create(:account) }
  let(:inbox) { create(:inbox, account: account) }
  let(:assistant) { create(:captain_assistant, account: account, config: { 'reply_mode' => assistant_mode }) }
  let(:contact) { create(:contact, account: account, additional_attributes: contact_mode ? { 'captain_reply_mode' => contact_mode } : {}) }
  let(:assistant_mode) { 'draft' }
  let(:contact_mode) { nil }

  before { create(:captain_inbox, captain_assistant: assistant, inbox: inbox) }

  def new_conversation
    create(:conversation, account: account, inbox: inbox, contact: contact)
  end

  describe 'Captain::Assistant#draft_mode_for?' do
    it 'follows the assistant without a contact setting' do
      expect(assistant.draft_mode_for?(contact)).to be(true)
    end

    context 'when the contact turned auto-reply on' do
      let(:contact_mode) { 'auto' }

      it { expect(assistant.draft_mode_for?(contact)).to be(false) }
    end

    context 'when the contact turned auto-reply off under an auto assistant' do
      let(:assistant_mode) { 'auto' }
      let(:contact_mode) { 'draft' }

      it { expect(assistant.draft_mode_for?(contact)).to be(true) }
    end
  end

  describe 'status of a new conversation' do
    it 'starts open for humans under a draft assistant' do
      expect(new_conversation).to be_open
    end

    context 'when the contact turned auto-reply on' do
      let(:contact_mode) { 'auto' }

      it 'starts pending for Captain' do
        expect(new_conversation).to be_pending
      end
    end

    context 'when the contact turned auto-reply off under an auto assistant' do
      let(:assistant_mode) { 'auto' }
      let(:contact_mode) { 'draft' }

      it 'starts open for humans' do
        expect(new_conversation).to be_open
      end
    end

    context 'when the assistant is in auto mode and the contact has no setting' do
      let(:assistant_mode) { 'auto' }

      it 'starts pending for Captain' do
        expect(new_conversation).to be_pending
      end
    end
  end

  describe 'changing the setting' do
    it 'hands an ongoing conversation to Captain when switched on' do
      conversation = new_conversation

      contact.update!(additional_attributes: { 'captain_reply_mode' => 'auto' })

      expect(conversation.reload).to be_pending
    end

    context 'when the contact had auto-reply on' do
      let(:contact_mode) { 'auto' }

      it 'hands an ongoing conversation back to humans when switched off' do
        conversation = new_conversation

        contact.update!(additional_attributes: { 'captain_reply_mode' => 'draft' })

        expect(conversation.reload).to be_open
      end

      it 'goes back to the assistant mode when reset to default' do
        conversation = new_conversation

        contact.update!(additional_attributes: { 'captain_reply_mode' => nil })

        expect(conversation.reload).to be_open
      end
    end

    it 'leaves resolved conversations alone' do
      conversation = new_conversation
      conversation.resolved!

      contact.update!(additional_attributes: { 'captain_reply_mode' => 'auto' })

      expect(conversation.reload).to be_resolved
    end

    it 'rejects an unknown value' do
      contact.additional_attributes = { 'captain_reply_mode' => 'sometimes' }

      expect(contact).not_to be_valid
    end
  end

  describe Captain::Conversation::ResponseSchedulerService do
    let(:contact_mode) { 'auto' }

    it 'schedules a sent reply for a contact with auto-reply on' do
      conversation = new_conversation
      message = create(:message, conversation: conversation, message_type: :incoming)

      expect { described_class.new(message: message).perform }
        .to have_enqueued_job(Captain::Conversation::ResponseBuilderJob)
    end
  end
end
