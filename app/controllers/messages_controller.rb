class MessagesController < ApplicationController
  before_action :set_conversation
  before_action :require_participant

  # Fetch the page of messages older than params[:before] (for "load earlier").
  def index
    @messages = @conversation.messages_before(params[:before])
    @older_exist = @conversation.older_than?(@messages.first)
    respond_to :turbo_stream
  end

  def create
    return head :forbidden if @conversation.locked?

    @message = @conversation.messages.build(message_params.merge(user: current_user))

    if @message.save
      # The message reaches everyone (including the sender) via the broadcast on
      # create; the response just resets the composer.
      respond_to do |format|
        format.turbo_stream
        format.html { redirect_to vacation_conversation_path(@vacation, @conversation) }
      end
    else
      respond_to do |format|
        format.turbo_stream do
          render turbo_stream: turbo_stream.replace("composer",
            partial: "conversations/composer",
            locals: { vacation: @vacation, conversation: @conversation, message: @message })
        end
        format.html { redirect_to vacation_conversation_path(@vacation, @conversation), alert: "Your message couldn't be sent." }
      end
    end
  end

  private

  def set_conversation
    @vacation = Vacation.find(params[:vacation_id])
    @conversation = @vacation.conversations.find(params[:conversation_id])
  end

  def require_participant
    head :forbidden unless @conversation.participant?(current_user)
  end

  def message_params
    params.require(:message).permit(:body)
  end
end
