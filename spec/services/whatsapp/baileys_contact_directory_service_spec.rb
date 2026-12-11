require 'rails_helper'

describe Whatsapp::BaileysContactDirectoryService do
  let(:account) { create(:account) }
  let(:channel) { create(:channel_whatsapp, account: account, sync_templates: false, validate_provider_config: false) }
  let(:inbox) { channel.inbox }
  let(:phone) { '60123456789' }
  let(:lid) { 'LI.233388539641870' }

  let(:phone_contact) { create(:contact, account: account, name: 'Shazana', phone_number: "+#{phone}") }
  let(:phone_contact_inbox) { create(:contact_inbox, inbox: inbox, contact: phone_contact, source_id: phone) }
  let(:lid_contact) { create(:contact, account: account, name: lid) }
  let(:lid_contact_inbox) { create(:contact_inbox, inbox: inbox, contact: lid_contact, source_id: lid) }

  let!(:phone_conversation) do
    create(:conversation, account: account, inbox: inbox, contact: phone_contact, contact_inbox: phone_contact_inbox, status: :resolved)
  end
  let!(:lid_conversation) do
    create(:conversation, account: account, inbox: inbox, contact: lid_contact, contact_inbox: lid_contact_inbox, status: :open)
  end

  before do
    create(:message, conversation: phone_conversation, content: 'our reply')
    create(:message, conversation: lid_conversation, content: 'Hi Boss Nak tanya')
  end

  def perform
    described_class.new(inbox: inbox, entries: [{ phone: phone, lid: lid }]).perform
  end

  context 'when the inbox is locked to a single conversation' do
    before { inbox.update!(lock_to_single_conversation: true) }

    it 'merges the hidden-id contact into the phone contact and folds both threads into one' do
      perform

      expect(Contact.exists?(lid_contact.id)).to be(false)
      expect(inbox.conversations.where(contact_id: phone_contact.id)).to contain_exactly(phone_conversation)
      expect(phone_conversation.reload.messages.pluck(:content)).to contain_exactly('our reply', 'Hi Boss Nak tanya')
      expect(phone_conversation).to be_open
      expect(Conversation.exists?(lid_conversation.id)).to be(false)
    end

    it 'folds the threads of a contact that was already merged' do
      lid_conversation.update!(contact: phone_contact)
      lid_contact_inbox.update!(contact: phone_contact)

      perform

      expect(inbox.conversations.where(contact_id: phone_contact.id)).to contain_exactly(phone_conversation)
      expect(phone_conversation.reload.messages.count).to eq(2)
    end
  end

  context 'when the inbox allows several conversations' do
    it 'merges the contacts but keeps both conversations' do
      perform

      expect(Contact.exists?(lid_contact.id)).to be(false)
      expect(inbox.conversations.where(contact_id: phone_contact.id)).to contain_exactly(phone_conversation, lid_conversation)
    end
  end
end
