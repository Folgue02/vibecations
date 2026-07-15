# An item planned for a vacation: either a place to visit or an activity, with
# an informational expected price.
class Event < ApplicationRecord
  belongs_to :vacation

  enum :kind, { activity: 0, place: 1 }

  validates :name, presence: true
  validates :expected_price, numericality: { greater_than_or_equal_to: 0 }, allow_nil: true
end
