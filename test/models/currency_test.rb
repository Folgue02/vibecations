require "test_helper"

class CurrencyTest < ActiveSupport::TestCase
  test "formats an amount with the currency's symbol and precision" do
    assert_equal "€1,000.00", Currency.format(1000, "EUR")
    assert_equal "$1,000.00", Currency.format(1000, "USD")
    assert_equal "¥1,000", Currency.format(1000, "JPY") # no minor unit
  end

  test "falls back to the default for an unknown code" do
    assert_equal Currency.format(5, Currency::DEFAULT), Currency.format(5, "ZZZ")
  end

  test "a vacation defaults to EUR and rejects an unsupported currency" do
    vacation = vacations(:beach)
    assert_equal "EUR", vacation.currency

    vacation.currency = "ZZZ"
    assert_not vacation.valid?
    assert_includes vacation.errors[:currency], "is not included in the list"
  end
end
