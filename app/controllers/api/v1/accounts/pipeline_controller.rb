class Api::V1::Accounts::PipelineController < Api::V1::Accounts::BaseController
  def show
    authorize Contact, :index?
    @stages = ContactPipeline.board(Current.account, pic_filter)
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

  private

  # ?pic=me or ?pic=<user id>: only customers that person follows up.
  def pic_filter
    return Current.user.id if params[:pic] == 'me'

    params[:pic].presence
  end
end
