require "test_helper"

class EventTest < ActiveSupport::TestCase
  setup do
    @vacation = vacations(:beach)
  end

  test "requires a name" do
    event = @vacation.events.build(kind: :activity)
    assert_not event.valid?
    assert_includes event.errors[:name], "can't be blank"
  end

  test "cost_lines_total sums the event's cost lines" do
    event = @vacation.events.create!(name: "Museum", kind: :activity)
    event.cost_lines.create!(category: :tickets, amount: 20)
    event.cost_lines.create!(category: :food, amount: 12.50)
    assert_equal 32.50, event.cost_lines_total
  end

  test "a blank-amount cost line is dropped, a filled one is kept" do
    event = @vacation.events.create!(name: "Walk", kind: :activity, cost_lines_attributes: {
      "0" => { category: "misc", amount: "" },
      "1" => { category: "transport", amount: "8" }
    })
    assert_equal 1, event.cost_lines.count
    assert_equal 8, event.cost_lines_total
  end

  test "a timed event computes its end from a duration in hours" do
    event = @vacation.events.create!(
      name: "Snorkeling", start_at_local: "2026-08-02T10:00",
      end_mode: "duration", duration_amount: "2.5"
    )
    assert_equal Time.zone.local(2026, 8, 2, 12, 30), event.ends_at
    assert_not event.all_day?
    assert_equal 2.5 * 3600, event.duration
  end

  test "an all-day event computes an inclusive end-date from a duration in days" do
    event = @vacation.events.create!(
      name: "Festival", all_day: true, start_on: "2026-08-02",
      end_mode: "duration", duration_amount: "3"
    )
    assert event.all_day?
    assert_equal Date.new(2026, 8, 4), event.ends_at.to_date
    assert_equal 3, event.day_span
  end

  test "accepts an explicit end time" do
    event = @vacation.events.create!(
      name: "Dinner", start_at_local: "2026-08-02T20:00",
      end_mode: "end", end_at_local: "2026-08-02T22:00"
    )
    assert_equal Time.zone.local(2026, 8, 2, 22, 0), event.ends_at
  end

  test "rejects an end before the start" do
    event = @vacation.events.build(
      name: "Backwards", start_at_local: "2026-08-02T20:00",
      end_mode: "end", end_at_local: "2026-08-02T18:00"
    )
    assert_not event.valid?
    assert_includes event.errors[:base], "The end must be after the start."
  end

  # @vacation (beach) runs 2026-08-01 .. 2026-08-08.
  test "rejects an event that starts before the vacation begins" do
    event = @vacation.events.build(name: "Too early", starts_at: Time.zone.local(2026, 7, 30, 10))
    assert_not event.valid?
    assert(event.errors[:base].any? { |m| m.include?("before the vacation begins") })
  end

  test "rejects an event that runs past the vacation's end" do
    event = @vacation.events.build(
      name: "Too late", starts_at: Time.zone.local(2026, 8, 8, 20), ends_at: Time.zone.local(2026, 8, 9, 1)
    )
    assert_not event.valid?
    assert(event.errors[:base].any? { |m| m.include?("past the vacation's end") })
  end

  test "accepts an event within the vacation range, boundaries inclusive" do
    event = @vacation.events.build(
      name: "On the last day", all_day: true, starts_at: Time.zone.local(2026, 8, 8)
    )
    assert event.valid?, event.errors.full_messages.to_sentence
  end

  test "an open-ended vacation only enforces the start boundary" do
    open_vacation = vacations(:mountains) # starts 2026-09-10, no end date
    assert open_vacation.events.build(name: "Way later", starts_at: Time.zone.local(2027, 1, 1)).valid?
    assert_not open_vacation.events.build(name: "Before", starts_at: Time.zone.local(2026, 9, 9)).valid?
  end

  test "populate_schedule_form decomposes a timed event for the edit form" do
    event = @vacation.events.create!(
      name: "Dinner", starts_at: Time.zone.local(2026, 8, 2, 20), ends_at: Time.zone.local(2026, 8, 2, 22)
    )
    event.populate_schedule_form
    assert_equal "2026-08-02T20:00", event.start_at_local
    assert_equal "end", event.end_mode
    assert_equal "2026-08-02T22:00", event.end_at_local
  end

  test "populate_schedule_form decomposes an all-day event for the edit form" do
    event = @vacation.events.create!(
      name: "Beach", all_day: true, starts_at: Time.zone.local(2026, 8, 2), ends_at: Time.zone.local(2026, 8, 4)
    )
    event.populate_schedule_form
    assert_equal "2026-08-02", event.start_on
    assert_equal "2026-08-04", event.end_on
  end

  test "leaves a directly-assigned schedule untouched when no form fields are given" do
    event = @vacation.events.create!(
      name: "Direct", starts_at: Time.zone.local(2026, 8, 2, 9), ends_at: Time.zone.local(2026, 8, 2, 11)
    )
    assert_equal Time.zone.local(2026, 8, 2, 9), event.reload.starts_at
    assert_equal Time.zone.local(2026, 8, 2, 11), event.ends_at
  end

  test "on-course trips only accept new events scheduled in the future" do
    travel_to Time.zone.local(2026, 8, 3, 12, 0) do
      @vacation.update!(start_date: Date.new(2026, 8, 1), end_date: Date.new(2026, 8, 8), status: :on_course)

      past = @vacation.events.build(name: "Past", starts_at: Time.zone.local(2026, 8, 2, 10))
      assert_not past.valid?
      assert_includes past.errors[:base], "While the trip is on course, events can only be scheduled for the future."

      future = @vacation.events.build(name: "Future", starts_at: Time.zone.local(2026, 8, 4, 10))
      assert future.valid?, future.errors.full_messages.to_sentence

      unscheduled = @vacation.events.build(name: "Someday")
      assert unscheduled.valid?, unscheduled.errors.full_messages.to_sentence
    end
  end

  test "on-course trips allow edits to an already-past event" do
    travel_to Time.zone.local(2026, 8, 3, 12, 0) do
      @vacation.update!(start_date: Date.new(2026, 8, 1), end_date: Date.new(2026, 8, 8), status: :planning)
      event = @vacation.events.create!(name: "Snorkel", starts_at: Time.zone.local(2026, 8, 2, 10))
      @vacation.update!(status: :on_course)

      # The event is now in the past, but editing it mid-trip is fine — the
      # future-only rule only guards brand-new events.
      event.name = "Snorkeling at dawn"
      assert event.save, event.errors.full_messages.to_sentence
    end
  end

  test "planning trips still accept past-dated events" do
    travel_to Time.zone.local(2026, 8, 3, 12, 0) do
      @vacation.update!(start_date: Date.new(2026, 8, 1), end_date: Date.new(2026, 8, 8), status: :planning)
      past = @vacation.events.build(name: "Past", starts_at: Time.zone.local(2026, 8, 2, 10))
      assert past.valid?, past.errors.full_messages.to_sentence
    end
  end

  test "reaction counts and reactors group by polarity" do
    event = @vacation.events.create!(name: "Museum")
    event.reactions.create!(user: users(:alice), reaction: "fun")
    event.reactions.create!(user: users(:bob), reaction: "boring")
    event.reload

    assert_equal 1, event.reaction_count(:positive)
    assert_equal 1, event.reaction_count(:negative)
    assert_equal [ users(:alice) ], event.reaction_users(:positive)
    assert_equal [ users(:bob) ], event.reaction_users(:negative)
    assert event.reacted?(users(:alice), "fun")
    assert_not event.reacted?(users(:bob), "fun")
    assert_equal "fun", event.user_reaction(users(:alice))
    assert_nil event.user_reaction(users(:carol))
  end

  test "reactable? follows state and participation" do
    @vacation.update!(status: :planning)
    event = @vacation.events.create!(name: "X")
    assert event.reactable?(users(:alice)),      "author can react"
    assert event.reactable?(users(:bob)),        "member can react"
    assert_not event.reactable?(users(:carol)),  "a non-participant cannot"

    @vacation.update!(status: :finished)
    assert_not event.reactable?(users(:alice)), "finished trips are read-only"
  end

  test "on-course reactions are allowed only on events that haven't happened" do
    travel_to Time.zone.local(2026, 8, 5, 12) do
      @vacation.update!(start_date: Date.new(2026, 8, 1), end_date: Date.new(2026, 8, 8), status: :planning)
      past = @vacation.events.create!(name: "Past", starts_at: Time.zone.local(2026, 8, 3, 10))
      future = @vacation.events.create!(name: "Future", starts_at: Time.zone.local(2026, 8, 7, 10))
      unscheduled = @vacation.events.create!(name: "Someday")
      @vacation.update!(status: :on_course)

      assert_not past.reactable?(users(:alice))
      assert future.reactable?(users(:alice))
      assert unscheduled.reactable?(users(:alice))
    end
  end

  test "occurs_between? matches events overlapping the window" do
    from = Date.new(2026, 8, 10)
    to   = Date.new(2026, 8, 11)

    today = @vacation.events.build(name: "T", starts_at: Time.zone.local(2026, 8, 10, 15))
    assert today.occurs_between?(from, to)

    tomorrow = @vacation.events.build(name: "Tm", starts_at: Time.zone.local(2026, 8, 11, 10))
    assert tomorrow.occurs_between?(from, to)

    later = @vacation.events.build(name: "L", starts_at: Time.zone.local(2026, 8, 13, 10))
    assert_not later.occurs_between?(from, to)

    past = @vacation.events.build(name: "P", starts_at: Time.zone.local(2026, 8, 8, 10))
    assert_not past.occurs_between?(from, to)

    spanning = @vacation.events.build(name: "S", all_day: true,
      starts_at: Time.zone.local(2026, 8, 8), ends_at: Time.zone.local(2026, 8, 10))
    assert spanning.occurs_between?(from, to), "an event running into the window counts"

    unscheduled = @vacation.events.build(name: "U")
    assert_not unscheduled.occurs_between?(from, to)
  end

  # ---- Suggestions ------------------------------------------------------

  test "events default to confirmed" do
    assert @vacation.events.create!(name: "Museum").confirmed?
  end

  test "editable_by? — managers always, the proposer only while suggested" do
    guide = users(:bob) # already an accepted guide of the beach trip
    tourist = users(:carol)
    @vacation.memberships.create!(user: tourist, role: :tourist, status: :accepted)

    suggestion = @vacation.events.create!(name: "Idea", status: :suggested, suggested_by: tourist)
    assert suggestion.editable_by?(@vacation.author), "author manages content"
    assert suggestion.editable_by?(guide),  "guide manages content"
    assert suggestion.editable_by?(tourist), "the proposer may edit their suggestion"
    assert_not suggestion.editable_by?(nil)

    suggestion.update!(status: :confirmed)
    assert_not suggestion.editable_by?(tourist), "proposer loses edit once approved"
    assert suggestion.editable_by?(guide)
  end
  # ---- The emoji field ----------------------------------------------------

  test "any emoji is welcome, however many codepoints it takes" do
    trip = vacations(:beach)
    # The palette used to be the only way in, so these were unreachable: a
    # 7-codepoint family, a subdivision flag, skin tone + gender + ZWJ.
    [ "🦭", "👨‍👩‍👧‍👦", "🏴󠁧󠁢󠁳󠁣󠁴󠁿", "🧗🏽‍♀️", "🫠" ].each do |emoji|
      event = trip.events.new(name: "Thing", kind: :activity, emoji: emoji,
                              created_by: trip.author, starts_at: trip.start_date)
      assert_predicate event, :valid?, "#{emoji} should be allowed: #{event.errors[:emoji].join}"
    end
  end

  test "but only an emoji — the field is free text now" do
    trip = vacations(:beach)
    [ "hello", "🦭 hi", "a🦭" ].each do |text|
      event = trip.events.new(name: "Thing", kind: :activity, emoji: text,
                              created_by: trip.author, starts_at: trip.start_date)
      assert_not event.valid?, "#{text.inspect} should be refused"
      assert_includes event.errors[:emoji], "has to be an emoji"
    end
  end

  test "no emoji is still the normal case" do
    trip = vacations(:beach)
    assert_predicate trip.events.new(name: "Thing", kind: :activity, emoji: "",
                                     created_by: trip.author, starts_at: trip.start_date), :valid?
  end

  test "an activity's end time is a time of day, and rolls over when it isn't after the start" do
    event = @vacation.events.new(name: "Night ferry", kind: :activity,
                              start_on: "2026-08-03", start_time: "22:00", end_time: "01:00")
    assert event.save, event.errors.full_messages.to_sentence
    # 01:00 cannot mean earlier the same evening — an end before its start is
    # rejected anyway, so the next day is the only reading that isn't an error.
    assert_equal Time.zone.parse("2026-08-04 01:00"), event.ends_at

    same_day = @vacation.events.create!(name: "Snorkelling", kind: :activity,
                                     start_on: "2026-08-03", start_time: "10:00", end_time: "13:00")
    assert_equal Time.zone.parse("2026-08-03 13:00"), same_day.ends_at
  end

  test "a blank end time clears the end, but an absent one leaves it alone" do
    event = @vacation.events.create!(name: "Snorkelling", kind: :activity,
                                  start_on: "2026-08-03", start_time: "10:00", end_time: "13:00")

    # Posted blank — the form says "no end".
    event.update!(start_on: "2026-08-03", start_time: "10:00", end_time: "")
    assert_nil event.reload.ends_at

    # Not posted at all — a caller that never mentions an end must not wipe one.
    event.update!(start_on: "2026-08-03", start_time: "10:00", end_time: "13:00")
    event.update!(name: "Renamed")
    assert_equal Time.zone.parse("2026-08-03 13:00"), event.reload.ends_at
  end

  test "clearing the time makes it a whole day, and an all-day event keeps no end" do
    event = @vacation.events.create!(name: "Snorkelling", kind: :activity,
                                  start_on: "2026-08-03", start_time: "10:00", end_time: "13:00")

    event.update!(start_on: "2026-08-03", start_time: "", end_time: "13:00")
    event.reload
    assert_predicate event, :all_day?
    assert_nil event.ends_at, "a whole day has no end to state"
  end

  test "editing a timed place keeps its end date" do
    trip = vacations(:beach)
    place = trip.events.create!(name: "Frankfurt", kind: :place, status: :confirmed,
      created_by: trip.author,
      starts_at: Time.zone.parse("2026-08-03 09:00"),
      ends_at: Time.zone.parse("2026-08-04 18:00"))

    place.populate_schedule_form
    assert_equal "2026-08-04", place.end_on
    assert_equal "18:00", place.end_time

    # Round-trip the fields the form would post back untouched.
    place.update!(start_on: place.start_on, start_time: place.start_time,
                  end_on: place.end_on, end_time: place.end_time)
    assert_equal Time.zone.parse("2026-08-04 18:00"), place.reload.ends_at
  end

  # A place spans days, so it must never roll an end over into tomorrow the way a
  # night out does — that silently turned a backwards place into a longer one.
  test "a place cannot end before it starts, on the clock as well as the calendar" do
    trip = vacations(:beach)
    day = trip.start_date.iso8601

    backwards_same_day = new_place(trip, start_on: day, start_time: "18:00", end_on: day, end_time: "09:00")
    assert_not backwards_same_day.valid?
    assert_includes backwards_same_day.errors.full_messages, "The end must be after the start."

    # No To date: the end belongs to the start's day, and 09:00 is still before 18:00.
    no_end_date = new_place(trip, start_on: day, start_time: "18:00", end_time: "09:00")
    assert_not no_end_date.valid?

    backwards_date = new_place(trip, start_on: (trip.start_date + 1).iso8601, start_time: "09:00",
                               end_on: day, end_time: "10:00")
    assert_not backwards_date.valid?
  end

  test "a timed place whose end is only a date runs to the end of that day" do
    trip = vacations(:beach)
    day = trip.start_date.iso8601

    place = new_place(trip, start_on: day, start_time: "18:00", end_on: day)
    assert place.valid?, place.errors.full_messages.join(", ")
    assert_equal Time.zone.parse("#{day} 23:59"), place.ends_at
  end

  def new_place(trip, **fields)
    trip.events.new(name: "Frankfurt", kind: :place, status: :confirmed,
                    created_by: trip.author, **fields)
  end
end
