class ConversationsController < ApplicationController
  before_action :set_vacation
  before_action :require_participant
  before_action :set_conversation, only: :show

  def show
    @messages = @conversation.messages
                             .includes(user: { avatar_attachment: :blob })
                             .order(:created_at)
    @message = @conversation.messages.build
  end

  # Any participant can open a topic thread — but not once the trip is finished
  # (it would be born read-only).
  def create
    if @vacation.finished?
      return redirect_to vacation_path(@vacation, anchor: "chat"),
                         alert: "This trip is finished — no new threads."
    end

    @conversation = @vacation.conversations.build(
      kind: :thread, created_by: current_user, title: conversation_params[:title]
    )

    if @conversation.save
      redirect_to vacation_conversation_path(@vacation, @conversation)
    else
      redirect_to vacation_path(@vacation, anchor: "chat"),
                  alert: @conversation.errors.full_messages.to_sentence
    end
  end

  private

  def set_vacation
    @vacation = Vacation.find(params[:vacation_id])
  end

  def set_conversation
    @conversation = @vacation.conversations.find(params[:id])
  end

  # Channels are visible to the vacation's current participants. Rendering the
  # page is also what hands the client the signed stream name, so this check
  # gates real-time access too.
  def require_participant
    head :forbidden unless @vacation.participant?(current_user)
  end

  def conversation_params
    params.require(:conversation).permit(:title)
  end
end
