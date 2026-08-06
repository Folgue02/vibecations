require "test_helper"

class ApplicationHelperTest < ActionView::TestCase
  test "avatar_initials takes first and last word" do
    assert_equal "BB", avatar_initials("Bob the Builder")
    assert_equal "AA", avatar_initials("Alice Anderson")
  end

  test "avatar_initials falls back to two letters for a single word or handle" do
    assert_equal "AL", avatar_initials("Alice")
    assert_equal "CA", avatar_initials("carol@example.com")
  end

  test "avatar_color is stable for the same name and varies by name" do
    assert_equal avatar_color("Alice"), avatar_color("Alice"), "same name → same colour"
    assert_match(/\Ahsl\(\d{1,3} 55% 45%\)\z/, avatar_color("Alice"))
    refute_equal avatar_color("Alice"), avatar_color("Bob"), "different names → different colours"
  end
end
