# Shared reaction behaviour for things people can react to (events, stays). The
# including model must define a `REACTIONS` catalog constant:
#
#   REACTIONS = { "key" => { label:, emoji:, polarity: :positive|:negative }, ... }
#
# and its own `reactable?(user)` rule (the timing differs per type). Reaction
# rows are polymorphic (see the Reaction model); the query helpers here work off
# the loaded association, so preload `reactions: :user` to avoid N+1.
module Reactable
  extend ActiveSupport::Concern

  included do
    has_many :reactions, as: :reactable, dependent: :destroy
  end

  class_methods do
    def reaction_catalog = self::REACTIONS
    def reaction_meta(key) = self::REACTIONS[key]
    def reaction_keys = self::REACTIONS.keys

    # Reaction keys of a polarity, in catalog order.
    def reaction_keys_for(polarity)
      self::REACTIONS.select { |_, meta| meta[:polarity] == polarity }.keys
    end
  end

  # Distinct users who left a reaction of the given polarity.
  def reaction_users(polarity)
    keys = self.class.reaction_keys_for(polarity)
    reactions.select { |r| keys.include?(r.reaction) }.map(&:user).uniq
  end

  # How many reactions of the given polarity this thing has.
  def reaction_count(polarity)
    keys = self.class.reaction_keys_for(polarity)
    reactions.count { |r| keys.include?(r.reaction) }
  end

  def reacted?(user, key)
    return false if user.nil?

    reactions.any? { |r| r.user_id == user.id && r.reaction == key }
  end

  # The reaction key the user currently holds, or nil.
  def user_reaction(user)
    return nil if user.nil?

    reactions.find { |r| r.user_id == user.id }&.reaction
  end
end
