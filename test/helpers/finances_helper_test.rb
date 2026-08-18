require "test_helper"

class FinancesHelperTest < ActionView::TestCase
  include FinancesHelper
  include ApplicationHelper # for `money`, which money_figure builds on

  setup do
    @vacation = vacations(:beach)
  end

  # The split between the big major units and the small muted minor units is
  # keyed off the currency's precision. Off the string's shape it isn't: a
  # thousands separator sits exactly where a decimal point would.
  test "money_figure splits only currencies that have a minor unit" do
    Currency::SUPPORTED.each do |code, spec|
      @vacation.currency = code
      html = money_figure(154_300.5)
      minor = Nokogiri::HTML5.fragment(html).css(".money-figure-minor").text

      if spec[:precision].zero?
        assert_empty minor, "#{code} has no minor unit, so it must render one span"
        assert_includes html, "154,301", "#{code} must keep its whole amount together"
      else
        assert_equal ".50", minor, "#{code} must split off the cents, not the grouping"
        assert_includes html, "154,300", "#{code}'s major units must stay whole"
      end
    end
  end

  test "money_figure keeps a negative amount whole" do
    @vacation.currency = "JPY"
    html = money_figure(-1000)
    assert_empty Nokogiri::HTML5.fragment(html).css(".money-figure-minor").text
    assert_includes html, "1,000"
  end

  test "the meter clamps at 100 but the stated percentage does not" do
    assert_equal 100.0, finance_meter_pct(900, 500)
    assert_equal 180.0, finance_pct(900, 500)
    assert_equal 0, finance_pct(100, nil)
  end

  test "a preset equal to the current amount is not offered" do
    @vacation.update!(budget: 1000)
    pledge = @vacation.pledges.create!(user: users(:bob), amount: 1000)

    labels = finance_presets(@vacation, :pledge, pledge).map { |p| p[:label] }
    assert_not_includes labels, "Match the target", "it would set 1000 over 1000"
  end

  test "the gap presets disappear once the trip is funded" do
    @vacation.update!(budget: 1000)
    @vacation.pledges.create!(user: @vacation.author, amount: 1500)
    pledge = Pledge.new(vacation: @vacation, user: users(:bob))

    labels = finance_presets(@vacation, :pledge, pledge).map { |p| p[:label] }
    assert_not_includes labels, "Match the target"
    assert_not_includes labels, "Cover the rest"
  end

  test "the amount step follows the currency's precision" do
    # A JPY trip accepting 100.5 stores a value no view can state: the card's
    # total and its own rows then disagree by the rounding.
    assert_equal 0.01, amount_step(Vacation.new(currency: "EUR"))
    assert_equal 1, amount_step(Vacation.new(currency: "JPY"))
    assert_equal 0.01, amount_step(nil)
  end

  test "money_figure survives a nil amount" do
    assert_nothing_raised { money_figure(nil, vacation: Vacation.new(currency: "EUR")) }
  end
end
