require "application_system_test_case"

class ChatTest < ApplicationSystemTestCase
  setup do
    @bob = users(:bob) # accepted guide of the beach trip
    @beach = vacations(:beach)
    @general = @beach.general_conversation
    sign_in_as @bob
  end

  test "posting a message shows it live in the channel" do
    visit vacation_conversation_path(@beach, @general)
    assert_text "No messages yet"

    fill_in "message[body]", with: "Hello from the beach"
    click_button "Send"

    # Arrives via the Turbo Stream broadcast (async cable in test), no reload.
    assert_selector "#messages", text: "Hello from the beach"
    assert_equal "Hello from the beach", @general.messages.last.body
  end

  test "the Chat tab lists the General channel and opens it" do
    visit vacation_path(@beach)
    click_button "Chat"
    within "[data-tab-name='chat'][data-tabs-target='panel']" do
      click_link "General"
    end
    assert_selector "h1", text: "General"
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
end
