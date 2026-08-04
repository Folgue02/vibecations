# A single reaction a user leaves on an event. Reactions are drawn from a fixed
# catalog and grouped into positive/negative polarities. Each user holds at most
# one reaction per event (positive or negative, not both).
class EventReaction < ApplicationRecord
  belongs_to :event
  belongs_to :user

  REACTIONS = {
    "fun"          => { label: "Fun",          emoji: "🎉", polarity: :positive },
    "relaxing"     => { label: "Relaxing",     emoji: "😌", polarity: :positive },
    "entertaining" => { label: "Entertaining", emoji: "🤩", polarity: :positive },
    "worth_it"     => { label: "Worth it",     emoji: "👍", polarity: :positive },
    "beautiful"    => { label: "Beautiful",    emoji: "😍", polarity: :positive },
    "boring"       => { label: "Boring",       emoji: "😴", polarity: :negative },
    "tiring"       => { label: "Tiring",       emoji: "🥵", polarity: :negative },
    "repetitive"   => { label: "Repetitive",   emoji: "🔁", polarity: :negative },
    "overrated"    => { label: "Overrated",    emoji: "👎", polarity: :negative },
    "pricey"       => { label: "Pricey",       emoji: "💸", polarity: :negative }
  }.freeze

  validates :reaction, inclusion: { in: REACTIONS.keys }
  validates :user_id, uniqueness: { scope: :event_id }

  scope :positive, -> { where(reaction: keys_for(:positive)) }
  scope :negative, -> { where(reaction: keys_for(:negative)) }

  # Reaction keys belonging to a polarity, in catalog order.
  def self.keys_for(polarity)
    REACTIONS.select { |_, meta| meta[:polarity] == polarity }.keys
  end

  def self.meta(key)
    REACTIONS[key]
  end
end
