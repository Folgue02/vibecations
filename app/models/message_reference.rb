# A reference embedded in a message: an @user, #event, or $stay mention. The
# target is polymorphic and has no foreign key, so a deleted target simply
# becomes a broken reference (see MessagesHelper).
#
# +label+ is the target's name *at the time the reference was made* — a snapshot,
# never a mirror. It exists only so a broken chip can still say what it pointed
# at; a live target always renders its own, current name. Rows written before the
# column existed have none, and fall back to "unknown".
class MessageReference < ApplicationRecord
  # The column's width. Belt-and-braces: every name that can reach here is
  # already capped shorter by its own column (events and stays are varchar(255),
  # a nickname is 40), so this cannot fire today — it's here so that widening one
  # of those columns can't turn an insert into a swallowed system-log failure.
  LABEL_LIMIT = 255

  belongs_to :message
  belongs_to :referenceable, polymorphic: true, optional: true

  validates :referenceable_type, inclusion: { in: %w[User Event Stay] }

  before_validation :truncate_label

  private

  def truncate_label
    self.label = label.truncate(LABEL_LIMIT) if label.is_a?(String) && label.length > LABEL_LIMIT
  end
end
