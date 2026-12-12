require 'rails_helper'

RSpec.describe 'Pipeline API', type: :request do
  let(:account) { create(:account) }
  let(:agent) { create(:user, account: account, role: :agent) }
  let(:headers) { agent.create_new_auth_token }

  def board
    get "/api/v1/accounts/#{account.id}/pipeline", headers: headers, as: :json
    response.parsed_body['stages'].to_h { |s| [s['key'], s['contacts'].pluck('id')] }
  end

  describe 'GET /pipeline' do
    it 'needs a login' do
      get "/api/v1/accounts/#{account.id}/pipeline", as: :json
      expect(response).to have_http_status(:unauthorized)
    end

    it 'groups contacts by stage and treats recent unstaged contacts as new leads' do
      recent = create(:contact, account: account, last_activity_at: 2.days.ago)
      old = create(:contact, account: account, last_activity_at: 60.days.ago)
      closing = create(:contact, account: account, additional_attributes: { 'pipeline_stage' => 'closing' })
      removed = create(:contact, account: account, last_activity_at: 1.day.ago, additional_attributes: { 'pipeline_stage' => 'removed' })
      create(:conversation, account: account, contact: closing)

      result = board

      expect(result.keys).to eq(ContactPipeline::STAGES)
      expect(result['new_lead']).to include(recent.id)
      expect(result.values.flatten).not_to include(old.id, removed.id)
      expect(result['closing']).to eq([closing.id])
      card = response.parsed_body['stages'].find { |s| s['key'] == 'closing' }['contacts'].first
      expect(card['last_conversation']['display_id']).to be_present
    end
  end

  describe 'GET /pipeline?pic=' do
    it 'shows only the customers a person follows up' do
      mine = create(:contact, account: account, additional_attributes: { 'pipeline_stage' => 'closing', 'pic_user_id' => agent.id })
      create(:contact, account: account, additional_attributes: { 'pipeline_stage' => 'closing', 'pic_user_id' => agent.id + 1 })

      get "/api/v1/accounts/#{account.id}/pipeline", params: { pic: 'me' }, headers: headers
      closing = response.parsed_body['stages'].find { |s| s['key'] == 'closing' }
      expect(closing['contacts'].pluck('id')).to eq([mine.id])
      expect(closing['count']).to eq(1)
    end
  end

  describe 'PATCH /pipeline/contacts/:id' do
    let(:contact) { create(:contact, account: account, additional_attributes: { 'city' => 'KL' }) }

    def move(stage)
      patch "/api/v1/accounts/#{account.id}/pipeline/contacts/#{contact.id}", params: { stage: stage }, headers: headers, as: :json
    end

    it 'sets the stage and keeps other attributes' do
      move('potential')
      expect(response).to have_http_status(:success)
      expect(contact.reload.additional_attributes).to include('pipeline_stage' => 'potential', 'city' => 'KL')
      expect(board['potential']).to eq([contact.id])
    end

    it 'rejects an unknown stage' do
      move('lunch')
      expect(response).to have_http_status(:unprocessable_entity)
      expect(contact.reload.additional_attributes['pipeline_stage']).to be_nil
    end

    it 'does not touch another account' do
      other = create(:contact)
      patch "/api/v1/accounts/#{account.id}/pipeline/contacts/#{other.id}", params: { stage: 'sent' }, headers: headers, as: :json
      expect(response).to have_http_status(:not_found)
    end
  end
end
