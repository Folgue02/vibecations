require "test_helper"

class TravelPlanTest < ActiveSupport::TestCase
  setup do
    @beach = vacations(:beach)
    @bob = users(:bob)
  end

  test "one travel plan per user per vacation" do
    @beach.travel_plans.create!(user: @bob, arrival_on: Date.new(2026, 8, 1))
    dup = @beach.travel_plans.build(user: @bob)
    assert_not dup.valid?
    assert_includes dup.errors[:user_id], "has already been taken"
  end

  test "leg predicates reflect which legs are set" do
    plan = @beach.travel_plans.build(user: @bob)
    assert_not plan.answered?

    plan.arrival_on = Date.new(2026, 8, 1)
    assert plan.arrival?
    assert_not plan.departure?
    assert plan.answered?
  end

  test "a date with no state given means scheduled" do
    plan = @beach.travel_plans.create!(user: @bob, arrival_on: Date.new(2026, 8, 1))
    assert plan.arrival_scheduled?
    assert plan.departure_unset?
  end

  test "not travelling is an answer, and is not the same as silence" do
    plan = @beach.travel_plans.create!(user: @bob, arrival_state: "not_travelling")

    assert plan.arrival_answered?, "living there is something the person told us"
    assert_not plan.arrival?, "but it is not a journey"
    assert plan.answered?
    assert_not plan.departure_answered?, "the other leg is untouched"
  end

  test "a leg with no journey keeps no journey data" do
    plan = @beach.travel_plans.create!(user: @bob, arrival_on: Date.new(2026, 8, 1),
                                       arrival_time: "10:00", arrival_place: "LIS",
                                       arrival_reference: "TP1234",
                                       arrival_latitude: 38.7, arrival_longitude: -9.1)
    plan.update!(arrival_state: "not_travelling")

    # Otherwise the old date resurfaces the day they switch back, and #arrival?
    # disagrees with arrival_on.
    assert_nil plan.reload.arrival_on
    assert_nil plan.arrival_time
    assert_nil plan.arrival_place
    assert_nil plan.arrival_reference
    assert_nil plan.arrival_latitude
  end

  test "switching a dated leg to not travelling clears the date it had" do
    plan = @beach.travel_plans.create!(user: @bob, arrival_on: Date.new(2026, 8, 1))
    plan.update!(arrival_state: "not_travelling")

    # Otherwise the toggle appears to do nothing: the leftover date would put the
    # leg straight back to scheduled.
    assert_nil plan.reload.arrival_on
    assert plan.arrival_not_travelling?
  end

  test "flipping the switch wins even when a date was typed first" do
    # The form only hides the journey inputs, so a date typed earlier in the same
    # sitting is still submitted. On a new record every value looks changed, which
    # once made the switch impossible to use on a first save — the leg saved as a
    # journey and the note was thrown away without a word.
    plan = @beach.travel_plans.create!(user: @bob, arrival_on: Date.new(2026, 8, 3),
                                       arrival_state: "not_travelling",
                                       arrival_note: "I live here")
    assert plan.arrival_not_travelling?
    assert_nil plan.reload.arrival_on
    assert_equal "I live here", plan.arrival_note
  end

  test "flipping the switch wins over a date changed in the same save" do
    plan = @beach.travel_plans.create!(user: @bob, arrival_on: Date.new(2026, 8, 1),
                                       arrival_place: "Barajas")
    plan.update!(arrival_on: Date.new(2026, 8, 3), arrival_state: "not_travelling")

    assert plan.arrival_not_travelling?
    assert_nil plan.reload.arrival_on
    assert_nil plan.arrival_place
  end

  test "typing a date on a not-travelling leg is itself the decision to travel" do
    plan = @beach.travel_plans.create!(user: @bob, arrival_state: "not_travelling")
    plan.update!(arrival_on: Date.new(2026, 8, 1))

    assert plan.arrival_scheduled?
    assert_equal Date.new(2026, 8, 1), plan.reload.arrival_on
  end

  test "over-long free text is a form error, not a 500" do
    # These columns are varchar(255); without a cap MariaDB raises ValueTooLong.
    plan = @beach.travel_plans.build(user: @bob, arrival_state: "not_travelling",
                                     arrival_note: "Q" * 300)
    assert_not plan.valid?
    assert_includes plan.errors[:arrival_note], "is too long (maximum is 140 characters)"

    long = @beach.travel_plans.build(user: @bob, arrival_on: Date.new(2026, 8, 1),
                                     arrival_mode: "plane", arrival_reference: "Q" * 300,
                                     arrival_place: "Q" * 300)
    assert_not long.valid?
    assert_predicate long.errors[:arrival_reference], :any?
    assert_predicate long.errors[:arrival_place], :any?
  end

  test "an unknown mode is rejected, and no mode is fine" do
    assert @beach.travel_plans.build(user: @bob, arrival_on: Date.new(2026, 8, 1)).valid?
    assert_not @beach.travel_plans.build(user: @bob, arrival_on: Date.new(2026, 8, 1),
                                         arrival_mode: "teleport").valid?
  end

  test "a note belongs to a leg with no journey, and leaves with it" do
    plan = @beach.travel_plans.create!(user: @bob, departure_state: "not_travelling",
                                       departure_note: "Staying two extra weeks")
    assert_equal "Staying two extra weeks", plan.departure_note

    plan.update!(departure_on: Date.new(2026, 8, 8))
    assert_nil plan.reload.departure_note
  end

  test "the legs are independent — already there, but leaving on a date" do
    plan = @beach.travel_plans.create!(user: @bob, arrival_state: "not_travelling",
                                       departure_on: Date.new(2026, 8, 8))
    assert plan.arrival_answered?
    assert_not plan.arrival?
    assert plan.departure?
    assert_equal Date.new(2026, 8, 8), plan.departure_on
  end

  test "an unknown state is normalized away rather than stored" do
    plan = @beach.travel_plans.create!(user: @bob, arrival_state: "teleported")
    assert plan.arrival_unset?, "no date and not 'already there' means nobody knows"
  end

  test "a reference needs a mode to hang on" do
    # Nothing renders a bare number — the chip is mode-and-number together — so a
    # reference with no mode is data the app can never show.
    plan = @beach.travel_plans.create!(user: @bob, arrival_on: Date.new(2026, 8, 1),
                                       arrival_reference: "TP1234")
    assert_nil plan.reload.arrival_reference

    plan.update!(arrival_mode: "plane", arrival_reference: "TP1234")
    assert_equal "TP1234", plan.reload.arrival_reference
  end

  # You cannot leave before you got there — the one impossible combination.
  test "a departure before the arrival is refused" do
    plan = @beach.travel_plans.build(user: @bob, arrival_on: Date.new(2026, 9, 1),
                                        departure_on: Date.new(2026, 8, 28))
    assert_not plan.valid?
    assert_match(/before you arrive/, plan.errors[:departure_on].to_sentence)
  end

  test "arriving and leaving on one day is fine, backwards on that day is not" do
    same = @beach.travel_plans.build(user: @bob, arrival_on: Date.new(2026, 8, 2),
                                        departure_on: Date.new(2026, 8, 2))
    assert same.valid?, same.errors.full_messages.to_sentence

    same.arrival_time = Time.zone.parse("14:00")
    same.departure_time = Time.zone.parse("09:00")
    assert_not same.valid?
    assert_match(/before you arrive/, same.errors[:departure_time].to_sentence)

    same.departure_time = Time.zone.parse("18:00")
    assert same.valid?
  end

  # The legs are independent: "already there, flying home on the 8th" has nothing
  # to compare and must stay legal.
  test "a departure with no arrival is left alone" do
    plan = @beach.travel_plans.build(user: @bob, arrival_state: "not_travelling",
                                        departure_on: Date.new(2026, 8, 8))
    assert plan.valid?, plan.errors.full_messages.to_sentence
  end
end
