require "test_helper"

class MapsHelperTest < ActionView::TestCase
  test "directions_urls builds deep links for each app" do
    urls = directions_urls(41.9, 12.5)
    assert_equal "https://www.google.com/maps/dir/?api=1&destination=41.9,12.5", urls["G"]
    assert_equal "https://maps.apple.com/?daddr=41.9,12.5", urls["A"]
    assert_equal "https://waze.com/ul?ll=41.9,12.5&navigate=yes", urls["W"]
  end

  test "directions_urls renders DB BigDecimal coordinates as plain decimals" do
    urls = directions_urls(BigDecimal("41.890000"), BigDecimal("12.490000"))
    assert_equal "https://www.google.com/maps/dir/?api=1&destination=41.89,12.49", urls["G"]
  end

  test "directions_urls is empty without coordinates" do
    assert_empty directions_urls(nil, 12.5)
    assert_empty directions_urls(41.9, nil)
  end
end
