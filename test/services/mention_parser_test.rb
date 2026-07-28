require "test_helper"

class MentionParserTest < ActiveSupport::TestCase
  setup do
    @alice = users(:alice)
    @bob = users(:bob)
    @alice.update!(nickname: "Alice")
    @bob.update!(nickname: "Bob the Builder")
    @parser = MentionParser.new([ @alice, @bob ])
  end

  test "rewrites a simple mention to a marker" do
    body, ids = @parser.rewrite("hey @Alice!")
    assert_equal "hey @[user:#{@alice.id}]!", body
    assert_equal [ @alice.id ], ids
  end

  test "longest-matches multi-word names" do
    body, ids = @parser.rewrite("ping @Bob the Builder please")
    assert_equal "ping @[user:#{@bob.id}] please", body
    assert_equal [ @bob.id ], ids
  end

  test "case-insensitive, multiple and repeated mentions" do
    body, ids = @parser.rewrite("@alice and @Alice and @Bob the Builder")
    assert_equal "@[user:#{@alice.id}] and @[user:#{@alice.id}] and @[user:#{@bob.id}]", body
    assert_equal [ @alice.id, @bob.id ], ids
  end

  test "leaves unknown names and email @ untouched" do
    body, ids = @parser.rewrite("hi @Nobody, mail me at bob@example.com")
    assert_equal "hi @Nobody, mail me at bob@example.com", body
    assert_empty ids
  end
end
