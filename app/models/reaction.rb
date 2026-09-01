# A single reaction a user leaves on a reactable (an event or a stay). Each type
# draws from its own fixed catalog (see the model's REACTIONS constant), grouped
# into positive/negative polarities. A user holds at most one reaction per item.
class Reaction < ApplicationRecord
  include BroadcastsTripRefresh
  belongs_to :reactable, polymorphic: true
  belongs_to :user

  validates :reaction, inclusion: { in: ->(record) { record.reactable&.class&.reaction_keys || [] } }
  validates :user_id, uniqueness: { scope: [ :reactable_type, :reactable_id ] }
  private

  # Reactions hang off an event or a stay, and both know their trip.
  def broadcast_trip
    reactable.try(:vacation)
  end
end
