class Api::V1::Accounts::PipelineController < Api::V1::Accounts::BaseController
  def show
    authorize Contact, :index?
    @stages = ContactPipeline.board(Current.account)
    @conversations = ContactPipeline.latest_conversations(Current.account, @stages.flat_map { |s| s[:contacts].map(&:id) })
  end

  def update
    @contact = Current.account.contacts.find(params[:contact_id])
    authorize @contact, :update?
    stage = params[:stage].presence
    return render json: { error: 'Invalid stage' }, status: :unprocessable_entity if stage && ContactPipeline::ALLOWED.exclude?(stage)

    @contact.update!(additional_attributes: (@contact.additional_attributes || {}).merge(
      'pipeline_stage' => stage, 'pipeline_stage_at' => Time.current.iso8601
    ))
  end
end
