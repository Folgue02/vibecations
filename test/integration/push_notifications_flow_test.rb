require "test_helper"

class PushNotificationsFlowTest < ActionDispatch::IntegrationTest
  SUB = { endpoint: "https://push.example.com/abc123", p256dh: "key", auth: "secret" }.freeze

  setup do
    @alice = users(:alice)
    @bob = users(:bob)
    @beach = vacations(:beach)
  end

  test "a browser subscribes, re-subscribes to the same row, then unsubscribes" do
    sign_in @bob
    assert_difference -> { @bob.push_subscriptions.count }, 1 do
      post push_subscriptions_path, params: SUB
    end
    assert_response :created

    # Browsers hand back the same endpoint; a second row would buzz twice.
    assert_no_difference -> { PushSubscription.count } do
      post push_subscriptions_path, params: SUB.merge(p256dh: "rotated")
    end
    assert_equal "rotated", @bob.push_subscriptions.sole.p256dh

    assert_difference -> { @bob.push_subscriptions.count }, -1 do
      delete push_subscriptions_path, params: { endpoint: SUB[:endpoint] }
    end
    assert_response :no_content
  end

  # The shape a real browser sends: PushSubscription#toJSON nests the keys. This
  # is what shipped broken — the browser subscribed, the toggle looked on, and
  # the server rejected every POST silently.
  test "the browser's own nested shape is accepted" do
    sign_in @bob
    assert_difference -> { @bob.push_subscriptions.count }, 1 do
      post push_subscriptions_path, params: {
        endpoint: "https://push.example.com/real", expirationTime: nil,
        keys: { p256dh: "browser-key", auth: "browser-auth" }
      }
    end
    assert_response :created
    assert_equal "browser-key", @bob.push_subscriptions.sole.p256dh
  end

  test "a subscription with no keys at all is refused" do
    sign_in @bob
    post push_subscriptions_path, params: { endpoint: "https://push.example.com/x" }
    assert_response :unprocessable_entity
  end

  test "unsubscribing something that is already gone is not an error" do
    sign_in @bob
    delete push_subscriptions_path, params: { endpoint: "https://push.example.com/nope" }
    assert_response :no_content
  end

  test "one person cannot unsubscribe another's device" do
    hers = @alice.push_subscriptions.create!(**SUB)
    sign_in @bob
    delete push_subscriptions_path, params: { endpoint: SUB[:endpoint] }
    assert PushSubscription.exists?(hers.id), "Bob deleted Alice's subscription"
  end

  test "a mention enqueues a push, and the preference turns it off" do
    conversation = @beach.general_conversation
    assert_enqueued_with(job: PushNotificationJob) do
      conversation.messages.create!(user: @alice, body: "hey @#{@bob.display_name}")
    end

    @bob.update!(push_on_mention: false)
    assert_no_enqueued_jobs(only: PushNotificationJob) do
      conversation.messages.create!(user: @alice, body: "again @#{@bob.display_name}")
    end
  end

  # What shipped wrong: the push said "@[user:4]". The stored body keeps
  # canonical markers so a chip survives a rename; anywhere plain needs the name.
  test "a pushed mention reads as a name, not a marker" do
    message = @beach.general_conversation.messages.create!(
      user: @alice, body: "dinner with @#{@bob.display_name} tonight"
    )
    assert_match(/@\[user:\d+\]/, message.body, "the stored body should keep the marker")
    assert_equal "dinner with @#{@bob.display_name} tonight", message.plain_body
  end

  test "marker-shaped text nobody mentioned is left alone" do
    message = @beach.general_conversation.messages.create!(user: @alice, body: "see @[user:999]")
    assert_equal "see @[user:999]", message.plain_body
  end

  test "a direct message buzzes the other person, with no mention needed" do
    dm = Conversation.find_or_create_direct(@alice, @bob)

    assert_enqueued_with(job: PushNotificationJob, args: ->(args) { args.first == @bob.id }) do
      dm.messages.create!(user: @alice, body: "are you coming?")
    end

    # The other way round buzzes Alice — and never the person who typed it.
    assert_enqueued_with(job: PushNotificationJob, args: ->(args) { args.first == @alice.id }) do
      dm.messages.create!(user: @bob, body: "yes")
    end

    @bob.update!(push_on_direct_message: false)
    assert_no_enqueued_jobs(only: PushNotificationJob) do
      dm.messages.create!(user: @alice, body: "still there?")
    end
  end

  test "a trip's chat still waits for a mention" do
    assert_no_enqueued_jobs(only: PushNotificationJob) do
      @beach.general_conversation.messages.create!(user: @alice, body: "morning all")
    end
  end

  test "mentioning yourself buzzes nobody" do
    assert_no_enqueued_jobs(only: PushNotificationJob) do
      @beach.general_conversation.messages.create!(user: @alice, body: "note to self @#{@alice.display_name}")
    end
  end

  test "the settings page saves what you want to be interrupted for" do
    sign_in @bob
    get notifications_settings_path
    assert_response :success

    patch notifications_settings_path,
          params: { user: { push_on_mention: "0", push_on_invitation: "1", push_on_friend_request: "0" } }
    @bob.reload
    assert_not @bob.push_on_mention?
    assert @bob.push_on_invitation?
    assert_not @bob.push_on_friend_request?
  end

  test "delivery is a no-op with no VAPID keys configured, and never raises" do
    @bob.push_subscriptions.create!(**SUB)
    assert_nothing_raised do
      WebPushDelivery.deliver(to: @bob, title: "hi", body: "there")
    end
  end
end
