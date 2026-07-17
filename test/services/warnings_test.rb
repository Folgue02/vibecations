require "test_helper"

class WarningsTest < ActiveSupport::TestCase
  # A throwaway subclass to exercise the generic base over a plain hash subject.
  class WidgetWarnings < Warnings
    check(:size) { |w| "Too small." if w[:size] < 10 }
    check(:name) { |w| "No name." if w[:name].blank? }
  end

  test "collects categorized warnings from the checks that fire" do
    warnings = WidgetWarnings.new(size: 5, name: "")
    assert warnings.any?
    assert_equal 2, warnings.count
    assert_equal [ :size, :name ], warnings.by_category.keys
    assert_equal "Too small.", warnings.all.first.message
  end

  test "no warnings when every check passes" do
    warnings = WidgetWarnings.new(size: 20, name: "Ok")
    assert_not warnings.any?
    assert_equal 0, warnings.count
  end

  test "checks are per-subclass, not shared with the base" do
    assert_empty Warnings.checks
    assert_equal 2, WidgetWarnings.checks.size
  end
end
