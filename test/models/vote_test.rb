require "test_helper"

class VoteTest < ActiveSupport::TestCase
  setup do
    @beach = vacations(:beach)
    @alice = users(:alice)
    @bob = users(:bob)
    @d1 = @beach.date_proposals.create!(proposed_by: @alice, start_date: Date.new(2026, 9, 1), end_date: Date.new(2026, 9, 5))
    @d2 = @beach.date_proposals.create!(proposed_by: @bob, start_date: Date.new(2026, 10, 1), end_date: Date.new(2026, 10, 3))
  end

  test "voting is single-choice: a second vote moves the first" do
    @d1.toggle_vote(@alice)
    assert @d1.reload.voted_by?(@alice)

    @d2.toggle_vote(@alice)
    assert_not @d1.reload.voted_by?(@alice), "the earlier vote moved"
    assert @d2.reload.voted_by?(@alice)
    assert_equal 1, Vote.where(user: @alice, vacation: @beach, votable_type: "DateProposal").count
  end

  test "clicking your current pick again removes it" do
    @d1.toggle_vote(@alice)
    @d1.toggle_vote(@alice)
    assert_not @d1.reload.voted_by?(@alice)
    assert_equal 0, @d1.votes.count
  end

  test "date votes and vision votes are independent choices" do
    vision = @beach.visions.create!(proposed_by: @alice, body: "A chill beach week")
    @d1.toggle_vote(@alice)
    vision.toggle_vote(@alice)
    assert @d1.reload.voted_by?(@alice)
    assert vision.reload.voted_by?(@alice)
  end

  test "a date proposal reports its inclusive day count" do
    assert_equal 5, @d1.days
  end

  test "a proposal splits its span into weekdays and weekend days" do
    # Any 7 consecutive days contain exactly 5 weekdays and 2 weekend days.
    week = @beach.date_proposals.create!(proposed_by: users(:carol),
                                         start_date: Date.new(2026, 9, 7), end_date: Date.new(2026, 9, 13))
    assert_equal 7, week.days
    assert_equal 5, week.weekdays
    assert_equal 2, week.weekend_days
  end
end
