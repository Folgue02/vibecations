require "application_system_test_case"

class ChatTest < ApplicationSystemTestCase
  setup do
    @bob = users(:bob) # accepted guide of the beach trip
    @beach = vacations(:beach)
    @general = @beach.general_conversation
    sign_in_as @bob
  end

  # How far the list is from the bottom, in px.
  def gap_to_bottom
    page.evaluate_script(
      "(() => { const el = document.getElementById('messages'); " \
      "return el.scrollHeight - (el.scrollTop + el.clientHeight); })()"
    )
  end

  # The re-pin lands on an animation frame, so give it a few.
  def at_bottom?
    10.times do
      return true if gap_to_bottom < 5
      sleep 0.1
    end
    false
  end

  test "posting a message shows it live in the channel" do
    visit conversation_path(@general)
    assert_text "No messages yet"

    fill_in "message[body]", with: "Hello from the beach"
    click_button "Send"

    # Arrives via the Turbo Stream broadcast (async cable in test), no reload.
    assert_selector "#messages", text: "Hello from the beach"
    assert_no_text "No messages yet" # placeholder hides once a message follows it
    assert_equal "Hello from the beach", @general.messages.last.body
  end

  test "typing @ suggests a participant and inserts a code-bearing token" do
    alice = users(:alice)
    alice.update!(nickname: "Alice")
    visit conversation_path(@general)

    fill_in "message[body]", with: "hey @Al"
    # The suggestion shows the name alongside the disambiguating friend code.
    assert_selector "[data-mention-picker-target='menu'] li", text: "Alice"
    assert_selector "[data-mention-picker-target='menu'] li", text: "##{alice.friend_code}"
    find("[data-mention-picker-target='menu'] li", text: "Alice").click

    assert_equal "hey <@Alice!#{alice.friend_code}> ", find("textarea[name='message[body]']").value
    click_button "Send"
    assert_selector "#messages .mention", text: "@Alice" # posted as a clean chip
  end

  test "typing # suggests an event and posts a deep-linked chip" do
    visit conversation_path(@general)

    fill_in "message[body]", with: "let's do #Sn"
    assert_selector "[data-mention-picker-target='menu'] li", text: "Snorkeling"
    find("[data-mention-picker-target='menu'] li", text: "Snorkeling").click

    assert_equal "let's do #Snorkeling ", find("textarea[name='message[body]']").value
    click_button "Send"

    chip = find("#messages a.mention", text: "#Snorkeling")
    assert_match %r{/events/#{events(:snorkeling).id}\z}, chip[:href]
  end

  test "an event mention opens the detail sheet from the trip page's chat" do
    # Messages render inside the trip page's #chat frame; without an explicit
    # frame target the link would load into that frame and render "Content
    # missing" (see UI_PATTERNS Gotchas).
    event = events(:snorkeling)
    @general.messages.create!(user: users(:alice), body: "let's do ##{event.name}")

    visit vacation_path(@beach)
    click_button "Chat"
    within("[data-tab-name='chat'][data-tabs-target='panel']") { click_link "General" }

    find("#messages a.mention", text: "##{event.name}").click

    assert_selector "dialog[open]", text: event.name   # the detail sheet, not a broken frame
    assert_no_text "Content missing"
    assert_selector ".trip-block", text: @beach.name    # still on the trip page
  end

  test "Enter selects the suggestion instead of submitting when the menu is open" do
    users(:alice).update!(nickname: "Alice")
    visit conversation_path(@general)

    field = find("textarea[name='message[body]']")
    field.send_keys("hi @Al")
    assert_selector "[data-mention-picker-target='menu'] li", text: "Alice"

    assert_no_difference -> { @general.messages.count } do
      field.send_keys(:enter) # picks the suggestion, does NOT send
      assert_equal "hi <@Alice!#{users(:alice).friend_code}> ", field.value
    end

    field.send_keys(:enter) # menu closed now → this one sends
    assert_selector "#messages .mention", text: "@Alice"
  end

  test "the Chat tab lists the General channel and opens it inside the trip shell" do
    visit vacation_path(@beach)
    click_button "Chat"
    within "[data-tab-name='chat'][data-tabs-target='panel']" do
      click_link "General"
    end
    assert_selector "h1", text: "General"

    # The channel renders inside the trip page's #chat frame, so the shell stays.
    assert_selector "turbo-frame#chat h1", text: "General"
    assert_selector ".trip-block", text: @beach.name               # trip identity still there
    assert_selector "nav .section-link", text: "Chat"              # sidebar still there

    # Posting works while embedded, and the message lands in the frame.
    fill_in "message[body]", with: "Embedded hello"
    click_button "Send"
    assert_selector "turbo-frame#chat", text: "Embedded hello"

    # "Threads" steps back to the channel list without leaving the trip page.
    click_link "Threads"
    assert_selector "turbo-frame#chat", text: "General"
    assert_no_selector "turbo-frame#chat h1", text: "General"
    assert_selector ".trip-block", text: @beach.name
  end

  test "a message seen live while viewing is marked read" do
    visit conversation_path(@general)

    # Alice posts while Bob is looking — it arrives via broadcast...
    @general.messages.create!(user: users(:alice), body: "seen it live")
    assert_selector "#messages", text: "seen it live"

    # ...and the read ping should clear Bob's unread for this channel.
    ok = false
    30.times do
      break ok = true if ConversationRead.unread_counts(@bob, [ @general.id ]).empty?
      sleep 0.1
    end
    assert ok, "a live-seen message should be marked read"
  end

  test "a conversation opens scrolled to the newest message" do
    30.times { |i| @general.messages.create!(user: @bob, body: "line #{i}") }
    visit conversation_path(@general)
    assert_text "line 29"

    at_bottom = page.evaluate_script(
      "(() => { const el = document.getElementById('messages'); " \
      "return el.scrollHeight - (el.scrollTop + el.clientHeight) < 5; })()"
    )
    assert at_bottom, "the message list should open scrolled to the bottom"
  end

  test "load earlier reveals older messages without a reload" do
    (Message::PAGE_SIZE + 2).times { |i| @general.messages.create!(user: @bob, body: "msg-#{i}") }

    visit conversation_path(@general)
    assert_no_text "msg-0"                       # paged out of the initial load
    assert_text "msg-#{Message::PAGE_SIZE + 1}"  # newest is shown

    click_link "Load earlier messages"
    assert_text "msg-0"                          # now revealed, no navigation
  end

  test "a live-broadcast message joins the block above it" do
    alice = users(:alice)
    @general.messages.create!(user: alice, body: "first of the block")
    visit conversation_path(@general)

    # A lone message is both ends of its own block.
    row = "##{ActionView::RecordIdentifier.dom_id(@general.messages.last)}"
    assert_selector "#{row}.msg.is-first.is-last"

    # Alice posts again — it arrives over the cable, and the row above it loses
    # its closing state without anything being re-rendered.
    @general.messages.create!(user: alice, body: "second of the block")
    later = "##{ActionView::RecordIdentifier.dom_id(@general.messages.last)}"
    assert_selector "#{later}.msg.is-last"
    assert_no_selector "#{later}.msg.is-first"    # joined the block above
    assert_no_selector "#{row}.msg.is-last"       # predecessor gave up the closing state
    assert_selector "#{row}.msg.is-first"

    # A different sender starts a fresh block instead of joining.
    @general.messages.create!(user: @bob, body: "mine")
    mine = "##{ActionView::RecordIdentifier.dom_id(@general.messages.last)}"
    assert_selector "#{mine}.msg.is-first.is-last"
    assert_selector "#{later}.msg.is-last"
  end

  test "a system line and a day change both break a block" do
    alice = users(:alice)
    @general.messages.create!(user: alice, body: "two days back", created_at: 2.days.ago)
    before = @general.messages.create!(user: alice, body: "before the log line")
    SystemMessage.post(@beach, alice, "joined the trip")
    after = @general.messages.create!(user: alice, body: "after the log line")

    visit conversation_path(@general)
    assert_text "after the log line"

    # One above the first message, plus one wherever the calendar day changes.
    assert_selector ".chat-day", count: 2
    # The list opens under the oldest day, and the change to today is marked.
    assert_equal 2.days.ago.to_date.strftime("%A, %b %-d").upcase, all(".chat-day").first.text
    assert_selector ".chat-day", text: "TODAY"   # small-caps: assert the rendered text

    # Same sender either side of the system line, but never one block.
    assert_selector "##{ActionView::RecordIdentifier.dom_id(before)}.msg.is-last"
    assert_selector "##{ActionView::RecordIdentifier.dom_id(after)}.msg.is-first"
  end

  test "a message that starts a new day still arrives at the bottom" do
    # The arriving row brings a day divider with it, so the list grows twice in
    # one tick. Pinning only on the first mutation leaves the new message a
    # divider's height (~65px) below the fold — the reader sees the date rule and
    # the top of the author name, and nothing else.
    30.times { |i| @general.messages.create!(user: @bob, body: "old line #{i}", created_at: 1.day.ago) }
    visit conversation_path(@general)
    assert_text "old line 29"

    @general.messages.create!(user: users(:alice), body: "first thing today")
    assert_selector "#messages", text: "first thing today"
    assert_selector ".chat-day", text: "TODAY"

    assert at_bottom?, "a day-crossing arrival should leave the list pinned to the bottom, " \
                       "was #{gap_to_bottom}px short"
  end

  test "the oldest visible message sits under a day divider from the start" do
    (Message::PAGE_SIZE + 2).times { |i| @general.messages.create!(user: @bob, body: "msg-#{i}") }
    visit conversation_path(@general)
    assert_text "msg-#{Message::PAGE_SIZE + 1}"

    # Every message on screen is under a date, including the first one — so no
    # divider can appear retroactively above a row that was already there.
    assert_selector ".chat-day", count: 1
    assert_equal "chat-day", page.evaluate_script(
      "document.querySelector('#messages .msg').previousElementSibling.className"
    )

    click_link "Load earlier messages"
    assert_text "msg-0"
    assert_selector ".chat-day", count: 1   # rebuilt, never stacked
  end

  test "creating a thread from the Chat tab opens it" do
    visit vacation_path(@beach)
    click_button "Chat"
    within "[data-tab-name='chat'][data-tabs-target='panel']" do
      click_button "New thread"
    end
    within "dialog[open]" do
      fill_in "conversation[title]", with: "Restaurants to try"
      click_button "Create thread"
    end
    assert_selector "h1", text: "Restaurants to try"
  end

  test "a reader who scrolled up is not dragged back when a message arrives" do
    # The other half of the pinning contract. Held by onMutations, which doesn't
    # call pinToBottom at all unless the reader was following along — so this
    # passes with or without the re-pin's own `pinned` check. It pins the
    # behaviour, not that one line.
    40.times { |i| @general.messages.create!(user: @bob, body: "history #{i}") }
    visit conversation_path(@general)
    assert_selector "#messages .msg", minimum: 30 # the page renders the newest 30
    page.execute_script("document.querySelector('#messages').scrollTop = 0")
    sleep 0.3

    @general.messages.create!(user: users(:alice), body: "arriving while you read history")
    assert_selector "#messages", text: "arriving while you read history"

    assert_equal 0, page.evaluate_script("document.querySelector('#messages').scrollTop"),
                 "a reader who scrolled away was dragged back to the bottom"
  end
end
