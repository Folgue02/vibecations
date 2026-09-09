require "test_helper"

# A refresh costs a page render per person watching, so a burst has to collapse —
# but it must collapse *forwards*: the last state is the one everyone has to end
# up looking at.
class TripRefreshTest < ActiveSupport::TestCase
  include ActiveJob::TestHelper

  setup do
    @beach = vacations(:beach)
    # The test environment has a null cache, which can hold no claim and so can
    # throttle nothing. A real store is the point of this test.
    @previous_cache = Rails.cache
    Rails.cache = ActiveSupport::Cache::MemoryStore.new
  end

  teardown { Rails.cache = @previous_cache }

  test "a burst goes out once immediately and once at the end" do
    10.times { TripRefresh.announce(@beach) }

    assert_equal 1, broadcasts, "the first change must be immediate — the page has to feel live"
    # Exactly one catch-up for the other nine, not nine.
    assert_equal 1, catch_ups, "a burst must collapse into a single catch-up"
    assert_enqueued_with job: TripRefreshJob, args: [ @beach ]
  end

  test "the catch-up carries the last state, and lets the next burst through" do
    TripRefresh.announce(@beach)
    TripRefresh.announce(@beach)
    assert_equal 1, broadcasts

    perform_enqueued_jobs(only: TripRefreshJob)
    assert_equal 2, broadcasts, "the last state must still reach everyone"
    assert_equal 0, catch_ups, "the catch-up has been spent"

    # A later change schedules a fresh one rather than being swallowed by the
    # spent claim — which is how a page ends up stuck on an old state.
    TripRefresh.announce(@beach)
    assert_equal 1, catch_ups
  end

  private

  def broadcasts
    enqueued_jobs.count { |job| job[:job] == Turbo::Streams::BroadcastStreamJob }
  end

  def catch_ups
    enqueued_jobs.count { |job| job[:job] == TripRefreshJob }
  end
end
