class ConversationsController < ApplicationController
  before_action :set_vacation, only: :create
  before_action :require_vacation_participant, only: :create
  before_action :set_conversation, only: [ :show, :read ]
  before_action :require_participant, only: [ :show, :read ]

  # The direct-message inbox, each row previewing its latest message.
  def index
    @conversations = current_user.direct_conversations.to_a
    @last_messages = last_messages_for(@conversations)
    @unread = ConversationRead.unread_counts(current_user, @conversations.map(&:id))
  end

  def show
    @vacation = @conversation.vacation
    @messages = @conversation.recent_messages
    @older_exist = @conversation.older_than?(@messages.first)
    @message = @conversation.messages.build
    ConversationRead.mark_read(current_user, @conversation, @messages.last&.id)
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
      redirect_to conversation_path(@conversation)
    else
      redirect_to vacation_path(@vacation, anchor: "chat"),
                  alert: @conversation.errors.full_messages.to_sentence
    end
  end

  # Mark the conversation read up to its latest message. Pinged by the client as
  # messages arrive while the user is viewing (so live-seen messages don't linger
  # as unread). Idempotent and monotonic — see ConversationRead.mark_read.
  def read
    ConversationRead.mark_read(current_user, @conversation, @conversation.messages.maximum(:id))
    head :no_content
  end

  # Open (or start) a direct message with another user.
  def direct
    other = User.find(params[:with_user_id])

    unless current_user.can_dm_with?(other)
      return redirect_back fallback_location: conversations_path,
                           alert: "You can only message friends or people you share a trip with."
    end

    conversation = Conversation.find_or_create_direct(current_user, other)
    redirect_to conversation_path(conversation)
  end

  private

  def set_vacation
    @vacation = Vacation.find(params[:vacation_id])
  end

  def set_conversation
    @conversation = Conversation.find(params[:id])
  end

  def require_participant
    head :forbidden unless @conversation.participant?(current_user)
  end

  def require_vacation_participant
    head :forbidden unless @vacation.participant?(current_user)
  end

  def conversation_params
    params.require(:conversation).permit(:title)
  end

  # The latest message for each conversation, keyed by conversation_id, in two
  # queries (newest id per conversation, then those messages) — no N+1.
  def last_messages_for(conversations)
    latest_ids = Message.where(conversation_id: conversations.map(&:id))
                        .group(:conversation_id).maximum(:id).values
    Message.where(id: latest_ids)
           .includes(:user, message_references: :referenceable)
           .index_by(&:conversation_id)
  end
end
