require "test_helper"

class MentionParserTest < ActiveSupport::TestCase
  setup do
    @alice = users(:alice)
    @bob = users(:bob)
    @alice.update!(nickname: "Alice")
    @bob.update!(nickname: "Bob the Builder")
    @parser = MentionParser.new([
      { sigil: "@", type: "User", id: @alice.id, label: "Alice", code: "11111" },
      { sigil: "@", type: "User", id: @bob.id, label: "Bob the Builder", code: "22222" }
    ])
  end

  test "rewrites a bare mention to a marker" do
    body, refs = @parser.rewrite("hey @Alice!")
    assert_equal "hey @[user:#{@alice.id}]!", body
    assert_equal [ { type: "User", id: @alice.id, label: "Alice" } ], refs
  end

  test "longest-matches multi-word names" do
    body, refs = @parser.rewrite("ping @Bob the Builder please")
    assert_equal "ping @[user:#{@bob.id}] please", body
    assert_equal [ { type: "User", id: @bob.id, label: "Bob the Builder" } ], refs
  end

  test "case-insensitive, multiple and repeated mentions" do
    body, refs = @parser.rewrite("@alice and @Alice and @Bob the Builder")
    assert_equal "@[user:#{@alice.id}] and @[user:#{@alice.id}] and @[user:#{@bob.id}]", body
    assert_equal [ { type: "User", id: @alice.id, label: "Alice" },
                   { type: "User", id: @bob.id, label: "Bob the Builder" } ], refs
  end

  test "leaves unknown names and email @ untouched" do
    body, refs = @parser.rewrite("hi @Nobody, mail me at bob@example.com")
    assert_equal "hi @Nobody, mail me at bob@example.com", body
    assert_empty refs
  end

  test "resolves an explicit <@name!code> token by its friend code" do
    body, refs = @parser.rewrite("hey <@Alice!11111> and <@Bob the Builder!22222>")
    assert_equal "hey @[user:#{@alice.id}] and @[user:#{@bob.id}]", body
    assert_equal [ { type: "User", id: @alice.id, label: "Alice" },
                   { type: "User", id: @bob.id, label: "Bob the Builder" } ], refs
  end

  test "an explicit token resolves by code even when the label is wrong" do
    # The code is the source of truth; a stale/typo'd name still resolves.
    body, refs = @parser.rewrite("<@Whoever!11111>")
    assert_equal "@[user:#{@alice.id}]", body
    # The label remembered is the candidate's real name, not the typed one.
    assert_equal [ { type: "User", id: @alice.id, label: "Alice" } ], refs
  end

  test "an explicit token with an unknown code is left verbatim" do
    body, refs = @parser.rewrite("<@Ghost!99999> hi")
    assert_equal "<@Ghost!99999> hi", body
    assert_empty refs
  end

  test "a bare name shared by two people resolves to nobody" do
    parser = MentionParser.new([
      { sigil: "@", type: "User", id: 1, label: "Alex", code: "10001" },
      { sigil: "@", type: "User", id: 2, label: "Alex", code: "10002" }
    ])
    body, refs = parser.rewrite("hey @Alex")
    assert_equal "hey @Alex", body, "ambiguous bare name is left as plain text"
    assert_empty refs
  end

  test "the explicit token disambiguates two people who share a name" do
    parser = MentionParser.new([
      { sigil: "@", type: "User", id: 1, label: "Alex", code: "10001" },
      { sigil: "@", type: "User", id: 2, label: "Alex", code: "10002" }
    ])
    body, refs = parser.rewrite("hey <@Alex!10002>")
    assert_equal "hey @[user:2]", body
    assert_equal [ { type: "User", id: 2, label: "Alex" } ], refs
  end

  test "resolves # events and $ stays by their own sigils" do
    parser = MentionParser.new([
      { sigil: "@", type: "User", id: @alice.id, label: "Alice", code: "11111" },
      { sigil: "#", type: "Event", id: 7, label: "Snorkeling" },
      { sigil: "$", type: "Stay", id: 3, label: "Beach House" }
    ])
    body, refs = parser.rewrite("@Alice let's do #Snorkeling from $Beach House")
    assert_equal "@[user:#{@alice.id}] let's do #[event:7] from $[stay:3]", body
    assert_equal [
      { type: "User", id: @alice.id, label: "Alice" },
      { type: "Event", id: 7, label: "Snorkeling" },
      { type: "Stay", id: 3, label: "Beach House" }
    ], refs
  end

  test "a sigil only matches its own kind of candidate" do
    parser = MentionParser.new([ { sigil: "#", type: "Event", id: 7, label: "Alice" } ])
    body, refs = parser.rewrite("hi @Alice") # @ never matches an event named Alice
    assert_equal "hi @Alice", body
    assert_empty refs
  end
end
