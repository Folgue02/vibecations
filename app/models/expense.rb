# A free-form planned expense line for a vacation's budget (e.g. "Food",
# "Gifts") with an expected amount.
class Expense < ApplicationRecord
  belongs_to :vacation

  validates :name, presence: true
  validates :amount, numericality: { greater_than_or_equal_to: 0 }
end
