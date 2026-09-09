require "test_helper"

# A trip page can only keep itself up to date if the records on it say when they
# changed. This is the list of what counts as "the trip changed".
class BroadcastsTripRefreshTest < ActiveSupport::TestCase
  include ActiveJob::TestHelper

  setup { @beach = vacations(:beach) }

  test "everything a trip page shows announces itself" do
    assert_broadcasts_refresh { @beach.events.create!(name: "Museum", kind: :activity, created_by: @beach.author, starts_at: Time.zone.parse("2026-08-03 10:00")) }
    assert_broadcasts_refresh { @beach.stays.create!(name: "Villa", start_date: @beach.start_date, end_date: @beach.start_date + 1) }
    assert_broadcasts_refresh { @beach.update!(name: "Beach trip, renamed") }
    # A thread someone starts belongs on everyone's Chat tab, not just their own.
    assert_broadcasts_refresh { @beach.conversations.create!(kind: :thread, title: "Food", created_by: @beach.author) }

    event = @beach.events.create!(name: "Dinner", kind: :activity, created_by: @beach.author, starts_at: Time.zone.parse("2026-08-03 20:00"))
    # A cost and a reaction hang off the event, and have to follow it to the trip.
    assert_broadcasts_refresh { event.cost_lines.create!(amount: 20, category: :food) }
    assert_broadcasts_refresh { event.reactions.create!(user: @beach.author, reaction: Event::REACTIONS.keys.first) }
    assert_broadcasts_refresh { event.destroy! }
  end

  test "a deleted trip tells nobody to come and look at it" do
    trip = Vacation.create!(name: "Doomed", author: users(:alice), start_date: Date.new(2026, 9, 1))
    assert_no_broadcasts_refresh { trip.destroy! }
  end

  test "a direct message touches no trip" do
    dm = Conversation.create!(kind: :direct)
    dm.conversation_participants.create!(user: users(:alice))
    dm.conversation_participants.create!(user: users(:bob))

    assert_no_broadcasts_refresh { dm.messages.create!(user: users(:alice), body: "hey") }
  end

  private

  def refresh_jobs(&block)
    before = enqueued_jobs.count { |job| job[:job] == Turbo::Streams::BroadcastStreamJob }
    block.call
    enqueued_jobs.count { |job| job[:job] == Turbo::Streams::BroadcastStreamJob } - before
  end

  def assert_broadcasts_refresh(&block)
    assert_operator refresh_jobs(&block), :>=, 1, "expected the trip to be told it changed"
  end

  def assert_no_broadcasts_refresh(&block)
    assert_equal 0, refresh_jobs(&block), "expected no trip refresh"
  end
end
