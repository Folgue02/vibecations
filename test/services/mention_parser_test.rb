require "test_helper"

class MentionParserTest < ActiveSupport::TestCase
  setup do
    @alice = users(:alice)
    @bob = users(:bob)
    @alice.update!(nickname: "Alice")
    @bob.update!(nickname: "Bob the Builder")
    @parser = MentionParser.new([
      { sigil: "@", type: "User", id: @alice.id, label: "Alice" },
      { sigil: "@", type: "User", id: @bob.id, label: "Bob the Builder" }
    ])
  end

  test "rewrites a simple mention to a marker" do
    body, refs = @parser.rewrite("hey @Alice!")
    assert_equal "hey @[user:#{@alice.id}]!", body
    assert_equal [ { type: "User", id: @alice.id } ], refs
  end

  test "longest-matches multi-word names" do
    body, refs = @parser.rewrite("ping @Bob the Builder please")
    assert_equal "ping @[user:#{@bob.id}] please", body
    assert_equal [ { type: "User", id: @bob.id } ], refs
  end

  test "case-insensitive, multiple and repeated mentions" do
    body, refs = @parser.rewrite("@alice and @Alice and @Bob the Builder")
    assert_equal "@[user:#{@alice.id}] and @[user:#{@alice.id}] and @[user:#{@bob.id}]", body
    assert_equal [ { type: "User", id: @alice.id }, { type: "User", id: @bob.id } ], refs
  end

  test "leaves unknown names and email @ untouched" do
    body, refs = @parser.rewrite("hi @Nobody, mail me at bob@example.com")
    assert_equal "hi @Nobody, mail me at bob@example.com", body
    assert_empty refs
  end

  test "resolves # events and $ stays by their own sigils" do
    parser = MentionParser.new([
      { sigil: "@", type: "User", id: @alice.id, label: "Alice" },
      { sigil: "#", type: "Event", id: 7, label: "Snorkeling" },
      { sigil: "$", type: "Stay", id: 3, label: "Beach House" }
    ])
    body, refs = parser.rewrite("@Alice let's do #Snorkeling from $Beach House")
    assert_equal "@[user:#{@alice.id}] let's do #[event:7] from $[stay:3]", body
    assert_equal [
      { type: "User", id: @alice.id },
      { type: "Event", id: 7 },
      { type: "Stay", id: 3 }
    ], refs
  end

  test "a sigil only matches its own kind of candidate" do
    parser = MentionParser.new([ { sigil: "#", type: "Event", id: 7, label: "Alice" } ])
    body, refs = parser.rewrite("hi @Alice") # @ never matches an event named Alice
    assert_equal "hi @Alice", body
    assert_empty refs
  end
end
