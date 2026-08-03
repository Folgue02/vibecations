# A reference embedded in a message: an @user, #event, or $stay mention. The
# target is polymorphic and has no foreign key, so a deleted target simply
# becomes a broken reference (see MessagesHelper).
class MessageReference < ApplicationRecord
  belongs_to :message
  belongs_to :referenceable, polymorphic: true, optional: true

  validates :referenceable_type, inclusion: { in: %w[User Event Stay] }
end
