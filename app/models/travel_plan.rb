# A member's arrival and/or departure for a trip — when, how, and optionally where
# a person shows up and heads home. One per user per trip; only the owner edits it.
#
# Each leg carries a *state*, not just a date, because "no date" was ambiguous:
# someone who lives in the destination and someone who simply hasn't replied both
# left the field blank, and every surface read them the same way. The two states
# stored are
#
#   unset          — hasn't answered, or is travelling without a date yet. The
#                    only state the guidance list still nags.
#   not_travelling — answered: no journey. "I'm already there" / "I'm staying on",
#                    with an optional note saying why.
#
# plus the third the data implies: a leg with a *day* on it is **scheduled** — a
# real journey, with an optional time, mode, reference and geocoded place.
#
# "Travelling, but I don't know when" is deliberately not a fourth state. Every
# surface asks the same question — do we know when to expect this person — and the
# answer there is no, exactly as if they hadn't replied. The mode and reference
# they may have typed are kept as a draft.
#
# The two legs are independent, so "already there, but flying home on the 8th" is
# just one of the combinations rather than a special case.
class TravelPlan < ApplicationRecord
  include BroadcastsTripRefresh
  STATES = { unset: "unset", not_travelling: "not_travelling", scheduled: "scheduled" }.freeze

  # How someone travels. Nullable on purpose — "hasn't said" is a real answer, and
  # a default would have the card claim everyone flies. +reference+ is the flight
  # or service number; a car has nothing to give, so the field is never offered.
  MODES = %w[plane train bus ferry car].freeze
  MODES_WITHOUT_REFERENCE = %w[car].freeze

  belongs_to :vacation
  belongs_to :user

  enum :arrival_state, STATES, prefix: :arrival, validate: true
  enum :departure_state, STATES, prefix: :departure, validate: true

  validates :user_id, uniqueness: { scope: :vacation_id }
  validates :arrival_mode, :departure_mode, inclusion: { in: MODES }, allow_nil: true
  # These are varchar(255); without a cap an over-long value is a 500 rather than
  # a form error. The note is an invitation to write prose, so it gets the most.
  validates :arrival_note, :departure_note, length: { maximum: 140 }, allow_blank: true
  validates :arrival_reference, :departure_reference, length: { maximum: 40 }, allow_blank: true
  validates :arrival_place, :departure_place, length: { maximum: 120 }, allow_blank: true

  before_validation :normalize_legs
  validate :departure_after_arrival

  # A leg with a journey on it — one we can place in time. Read off the date
  # rather than the state so the answer doesn't depend on whether validation has
  # run yet: #normalize_legs keeps the two in step on any saved record, but a date
  # assigned a moment ago is still sitting next to a stale +unset+.
  def arrival? = arrival_on.present?
  def departure? = departure_on.present?

  # "Do we know what this person is doing?" — the question the members rail, the
  # guidance list and the day counts are all really asking. Distinct from
  # #arrival?: someone who lives there has answered without having a journey.
  def arrival_answered? = arrival_not_travelling? || arrival?
  def departure_answered? = departure_not_travelling? || departure?
  def answered? = arrival_answered? || departure_answered?

  # The card is a boarding pass while either leg is a real journey. With none, the
  # metaphor has nothing to carry and the pass collapses to a single row.
  def pass? = arrival? || departure?

  def arrival_located? = arrival_latitude.present? && arrival_longitude.present?
  def departure_located? = departure_latitude.present? && departure_longitude.present?

  # Whether this leg's mode is one you can quote a number for. A car isn't.
  def arrival_referenceable? = arrival_mode.present? && MODES_WITHOUT_REFERENCE.exclude?(arrival_mode)
  def departure_referenceable? = departure_mode.present? && MODES_WITHOUT_REFERENCE.exclude?(departure_mode)

  private

  # You cannot leave before you got there. Only checked when *both* legs are real
  # journeys: the two are independent, so "already there, flying home on the 8th"
  # has nothing to compare and must stay legal.
  #
  # Same day is fine — people do arrive and leave on one day — but not same day
  # backwards, when both times are given.
  def departure_after_arrival
    return unless arrival? && departure?

    if departure_on < arrival_on
      errors.add(:departure_on, "can't be before you arrive (#{arrival_on.strftime('%b %-d')})")
    elsif departure_on == arrival_on && arrival_time.present? && departure_time.present? &&
          departure_time.strftime("%H:%M") < arrival_time.strftime("%H:%M")
      errors.add(:departure_time, "can't be before you arrive that day")
    end
  end

  # Keeps state and payload from drifting apart, in three directions:
  #
  # * A date means scheduled, whatever the state field said. Callers that predate
  #   the state column, and a plain +arrival_on+ post, keep working.
  # * A leg with no journey carries no journey data. Otherwise a date left behind
  #   by someone switching to "already there" resurfaces the day they switch back,
  #   and #arrival? disagrees with +arrival_on+.
  # * A mode with no number drops the number. Switching Flight → Driving must not
  #   leave a flight code sitting on a car.
  def normalize_legs
    %i[arrival departure].each do |leg|
      on = public_send(:"#{leg}_on")
      mode = public_send(:"#{leg}_mode")

      # Which wins when a leg arrives carrying both a date and "not travelling":
      # whichever control the user actually touched.
      #
      # Flipping the switch wins outright. The form only *hides* the journey
      # inputs, so a date typed earlier in the same sitting is still submitted —
      # and on a brand-new record every value looks changed, which would have made
      # the switch impossible to use on a first save. Failing that, a date that
      # changed this save is itself the decision to travel, which is what lets a
      # bare `arrival_on:` post overrule a stored "already there".
      switched = public_send(:"will_save_change_to_#{leg}_state?")
      redated = on.present? && public_send(:"will_save_change_to_#{leg}_on?")
      picked_none = public_send(:"#{leg}_not_travelling?") && (switched || !redated)

      if picked_none
        public_send(:"#{leg}_on=", nil)
        %i[time place latitude longitude mode reference].each { |part| public_send(:"#{leg}_#{part}=", nil) }
      elsif on.present?
        public_send(:"#{leg}_state=", "scheduled")
        public_send(:"#{leg}_note=", nil)                        # notes belong to a leg with no journey
        public_send(:"#{leg}_reference=", nil) if mode.blank? || MODES_WITHOUT_REFERENCE.include?(mode)
      else
        # Undated and not "already there" — nobody knows when to expect them. The
        # half-typed mode and reference stay as a draft for when they come back.
        public_send(:"#{leg}_state=", "unset")
        public_send(:"#{leg}_note=", nil)
        public_send(:"#{leg}_reference=", nil) if mode.present? && MODES_WITHOUT_REFERENCE.include?(mode)
      end
    end
  end
end
