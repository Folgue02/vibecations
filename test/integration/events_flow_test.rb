require "test_helper"

class EventsFlowTest < ActionDispatch::IntegrationTest
  setup do
    @alice = users(:alice)
    @bob = users(:bob)
    @carol = users(:carol)
    @beach = vacations(:beach) # author: alice, member: bob
  end

  test "a located event's page offers external directions links" do
    event = @beach.events.create!(name: "Colosseum", kind: :activity,
                                  location: "Rome", latitude: 41.89, longitude: 12.49)
    sign_in @bob
    get event_path(event)
    assert_response :success
    assert_select "a[target=?][href=?]", "_blank",
      "https://www.google.com/maps/dir/?api=1&destination=41.89,12.49"
    assert_select "a[title=?]", "Directions in Waze"
    # The mini-map marker also carries the directions HTML for its popup.
    assert_select "[data-map-markers-value*=?]", "www.google.com/maps/dir"
  end

  test "the new event page renders for a participant" do
    sign_in @bob
    get new_vacation_event_path(@beach)
    assert_response :success
    assert_select "form"
  end

  test "an event outside the trip's dates is flagged with a warning badge" do
    event = @beach.events.create!(name: "Early bird", kind: :activity, starts_at: Time.zone.local(2026, 8, 2, 9))
    event.update_columns(starts_at: Time.zone.local(2026, 7, 20, 9)) # before the trip begins
    sign_in @bob

    get event_path(event)
    assert_response :success
    assert_select "span", text: /Outside trip dates/
    assert_match "Move it back in range", response.body # the explanatory hover

    get vacation_path(@beach) # and on its timeline card
    assert_select "span", text: /Outside trip dates/
  end

  test "a created event records its creator and shows an Added-by line once confirmed" do
    sign_in @bob # guide → confirmed outright
    post vacation_events_path(@beach), params: {
      event: { name: "Kayaking", kind: "activity", start_at_local: "2026-08-02T09:00" }
    }
    event = @beach.events.order(:created_at).last
    assert_equal @bob, event.created_by

    get event_path(event)
    assert_select "dialog p", text: /Added by/
    assert_match @bob.display_name, response.body
  end

  test "a suggested event shows its proposer but no Added-by line until approved" do
    @beach.memberships.create!(user: @carol, role: :tourist, status: :accepted)
    sign_in @carol # tourist → arrives as a suggestion
    post vacation_events_path(@beach), params: {
      event: { name: "Museum", kind: "activity", start_at_local: "2026-08-02T09:00" }
    }
    event = @beach.events.order(:created_at).last
    assert_equal @carol, event.created_by
    assert event.suggested?

    get event_path(event)
    assert_select "dialog p", text: /Added by/, count: 0 # proposer chip stands in for it

    event.update!(status: :confirmed)
    get event_path(event)
    assert_select "dialog p", text: /Added by/
  end

  test "approving a suggested event logs a system line in the general channel" do
    event = @beach.events.create!(name: "Museum", kind: :activity, status: :suggested,
                                  suggested_by: @carol, starts_at: Time.zone.local(2026, 8, 3, 10))
    sign_in @bob # guide
    assert_difference -> { @beach.general_conversation.messages.where(system: true).count }, 1 do
      patch approve_event_path(event)
    end
    line = @beach.general_conversation.messages.where(system: true).order(:id).last
    assert_equal "approved the activity #[event:#{event.id}]", line.body
    assert_equal event, line.message_references.sole.referenceable

    get conversation_path(@beach.general_conversation)
    assert_select ".system-line a.mention[href=?]", event_path(event), text: "#Museum"
  end

  test "a suggested event's log line links it too, and a removal's does not" do
    @beach.memberships.create!(user: @carol, role: :tourist, status: :accepted)
    sign_in @carol # tourist → the event arrives as a suggestion
    post vacation_events_path(@beach), params: {
      event: { name: "Museum", kind: "activity", start_at_local: "2026-08-02T09:00" }
    }
    event = @beach.events.order(:created_at).last
    line = @beach.general_conversation.messages.where(system: true).order(:id).last
    assert_equal "suggested the activity #[event:#{event.id}]", line.body
    assert_equal event, line.message_references.sole.referenceable

    delete event_path(event)
    removal = @beach.general_conversation.messages.where(system: true).order(:id).last
    assert_equal "removed the suggested activity “Museum”", removal.body
    assert_empty removal.message_references
  end

  test "an in-range event shows no out-of-trip badge" do
    @beach.events.create!(name: "On time", kind: :activity, starts_at: Time.zone.local(2026, 8, 2, 9))
    sign_in @bob
    get vacation_path(@beach)
    assert_select "span", text: /Outside trip dates/, count: 0
  end

  test "the place form limits its date pickers to the trip's range" do
    sign_in @bob
    get new_vacation_event_path(@beach, kind: "place")
    assert_response :success
    assert_select "input[name='event[start_on]'][min='2026-08-01'][max='2026-08-08']"
    assert_select "input[name='event[end_on]'][min='2026-08-01'][max='2026-08-08']"
  end

  test "a stranger cannot open the new event page" do
    sign_in @carol
    get new_vacation_event_path(@beach)
    assert_response :forbidden
  end

  # The detail URL is never a standalone page: it answers with the trip page and
  # the event's sheet already open (see TripPage#render_overlay).
  test "a tourist who cannot edit can still view an event's detail sheet" do
    @beach.memberships.create!(user: @carol, role: :tourist, status: :accepted)
    event = events(:snorkeling)
    sign_in @carol
    get event_path(event)
    assert_response :success
    assert_select "dialog h2", text: event.name
    assert_select "h1", text: @beach.name # the trip page is still there behind it
    # No edit affordance for a non-editor.
    assert_select "a[href=?]", edit_event_path(event), count: 0
  end

  # The sheet collapses reactions to one row — the picked reactions with their
  # tallies, naming the reactors in each chip's tooltip — over an in-place picker.
  test "the detail sheet breaks down reactions by specific type and reactor" do
    event = events(:snorkeling)
    event.reactions.create!(user: @alice, reaction: "fun")
    event.reactions.create!(user: @bob, reaction: "boring")
    sign_in @bob
    get event_path(event)
    assert_response :success
    assert_select "dialog .reaction-chip[title=?]", "Fun: #{@alice.display_name}"
    assert_select "dialog .reaction-chip[title=?]", "Boring: #{@bob.display_name}"
    # The picker keeps positives and negatives under separate headings.
    assert_select "dialog p", text: /Positive/
    assert_select "dialog p", text: /Negative/
  end

  test "a stranger cannot view an event's detail page" do
    event = events(:snorkeling)
    sign_in @carol # not on this trip
    get event_path(event)
    assert_response :forbidden
  end

  test "an editor sees edit and remove on the detail page" do
    event = events(:snorkeling)
    sign_in @bob # guide
    get event_path(event)
    assert_response :success
    assert_select "a[href=?]", edit_event_path(event)
  end

  test "the Add place and Add activity forms are distinct" do
    @beach.events.create!(name: "Rome", kind: :place, all_day: true,
                          starts_at: Date.new(2026, 8, 2), ends_at: Date.new(2026, 8, 4))
    sign_in @bob

    get new_vacation_event_path(@beach, kind: "place")
    assert_response :success
    assert_select "dialog h2", text: "Add a place"
    assert_select "input[name=?]", "event[start_on]"                # date range
    assert_select ".place-select", count: 0                          # a place can't be nested

    get new_vacation_event_path(@beach, kind: "activity")
    assert_response :success
    assert_select "dialog h2", text: "Add an activity"
    assert_select ".place-select"                                    # can be grouped under a place
  end

  test "a place is created from a date range" do
    sign_in @bob
    assert_difference -> { @beach.events.count }, 1 do
      post vacation_events_path(@beach), params: {
        event: { name: "Rome", kind: "place", all_day: "1", end_mode: "end",
                 start_on: "2026-08-02", end_on: "2026-08-04" }
      }
    end
    place = @beach.events.order(:created_at).last
    assert place.place?
    assert place.all_day?
    assert_equal Date.new(2026, 8, 2), place.starts_at.to_date
    assert_equal Date.new(2026, 8, 4), place.ends_at.to_date
  end

  test "an activity can be created grouped under a place" do
    place = @beach.events.create!(name: "Rome", kind: :place, all_day: true,
                                  starts_at: Date.new(2026, 8, 2), ends_at: Date.new(2026, 8, 4))
    sign_in @bob
    assert_difference -> { @beach.events.count }, 1 do
      post vacation_events_path(@beach), params: {
        event: { name: "Colosseum", kind: "activity", parent_id: place.id, start_at_local: "2026-08-02T10:00" }
      }
    end
    assert_equal place, @beach.events.order(:created_at).last.parent
  end

  test "the new-activity form can be pre-grouped under a place" do
    place = @beach.events.create!(name: "Rome", kind: :place, all_day: true,
                                  starts_at: Date.new(2026, 8, 2), ends_at: Date.new(2026, 8, 4))
    sign_in @bob
    get new_vacation_event_path(@beach, parent_id: place.id)
    assert_response :success
    # The place is offered and pre-selected in the "part of a place" selector: the
    # field shows it, and its row is the selected option.
    assert_select "input[name=?][value=?]", "event[parent_id]", place.id.to_s
    assert_select ".place-select .place-select-name", text: place.name
    assert_select ".place-select-option[aria-selected=true][data-value=?]", place.id.to_s
  end

  test "an activity cannot be grouped under a place from another trip" do
    other = vacations(:mountains)
    foreign = other.events.create!(name: "Peak", kind: :place, all_day: true,
                                   starts_at: other.start_date, ends_at: other.start_date)
    sign_in @bob
    assert_no_difference -> { @beach.events.count } do
      post vacation_events_path(@beach), params: {
        event: { name: "Sneaky", kind: "activity", parent_id: foreign.id, start_at_local: "2026-08-02T10:00" }
      }
    end
    assert_response :unprocessable_entity
  end

  test "removing a place also removes the activities inside it" do
    place = @beach.events.create!(name: "Rome", kind: :place, all_day: true,
                                  starts_at: Date.new(2026, 8, 2), ends_at: Date.new(2026, 8, 4))
    place.children.create!(name: "Colosseum", kind: :activity, vacation: @beach,
                           starts_at: Time.zone.local(2026, 8, 2, 10))
    sign_in @bob
    assert_difference -> { Event.count }, -2 do
      delete event_path(place)
    end
  end

  test "a member can add an event" do
    sign_in @bob
    assert_difference -> { @beach.events.count }, 1 do
      post vacation_events_path(@beach), params: {
        event: { name: "Kayaking", kind: "activity",
                 cost_lines_attributes: { "0" => { category: "tickets", amount: "30" } } }
      }
    end
    assert_redirected_to vacation_path(@beach, tab: "events")
  end

  test "a member can add a timed event with a duration and an emoji" do
    sign_in @bob
    post vacation_events_path(@beach), params: {
      event: {
        name: "Kayaking", kind: "activity", location: "Coral Bay", emoji: "🏊",
        start_at_local: "2026-08-02T09:00", end_mode: "duration", duration_amount: "3"
      }
    }
    assert_redirected_to vacation_path(@beach, tab: "events")
    event = @beach.events.order(:created_at).last
    assert_equal "Coral Bay", event.location
    assert_equal "🏊", event.emoji
    assert_equal Time.zone.local(2026, 8, 2, 12, 0), event.ends_at
  end

  test "a guide can edit an event" do
    event = events(:snorkeling) # on @beach; @bob is a guide there
    sign_in @bob
    get edit_event_path(event)
    assert_response :success

    patch event_path(event), params: {
      event: { name: "Deep snorkeling", start_at_local: "2026-08-02T09:00",
               end_mode: "duration", duration_amount: "2" }
    }
    assert_redirected_to vacation_path(@beach, tab: "events")
    assert_equal "Deep snorkeling", event.reload.name
    assert_equal Time.zone.local(2026, 8, 2, 11, 0), event.ends_at
  end

  test "a tourist cannot edit an event" do
    @beach.memberships.create!(user: @carol, role: :tourist, status: :accepted)
    event = events(:snorkeling)
    sign_in @carol
    get edit_event_path(event)
    assert_response :forbidden
    assert_no_changes -> { event.reload.name } do
      patch event_path(event), params: { event: { name: "Hacked" } }
    end
    assert_response :forbidden
  end

  test "a tourist's event comes in as a suggestion" do
    @beach.memberships.create!(user: @carol, role: :tourist, status: :accepted)
    sign_in @carol
    get new_vacation_event_path(@beach)
    assert_response :success # tourists may propose

    assert_difference -> { @beach.events.count }, 1 do
      post vacation_events_path(@beach), params: { event: { name: "Sunset walk", kind: "activity" } }
    end
    event = @beach.events.order(:created_at).last
    assert event.suggested?, "a tourist's event should be a suggestion"
    assert_equal @carol, event.suggested_by
  end

  test "a guide approves a tourist's suggestion" do
    suggestion = @beach.events.create!(name: "Idea", status: :suggested, suggested_by: @carol)
    sign_in @bob # guide
    patch approve_event_path(suggestion)
    assert suggestion.reload.confirmed?
  end

  test "a guide rejects a suggestion by removing it" do
    suggestion = @beach.events.create!(name: "Idea", status: :suggested, suggested_by: @carol)
    sign_in @bob
    assert_difference -> { Event.count }, -1 do
      delete event_path(suggestion)
    end
  end

  test "the proposer can edit and withdraw their own suggestion" do
    @beach.memberships.create!(user: @carol, role: :tourist, status: :accepted)
    suggestion = @beach.events.create!(name: "Idea", status: :suggested, suggested_by: @carol)
    sign_in @carol

    patch event_path(suggestion), params: { event: { name: "Better idea" } }
    assert_equal "Better idea", suggestion.reload.name

    assert_difference -> { Event.count }, -1 do
      delete event_path(suggestion)
    end
  end

  test "a tourist cannot approve suggestions or edit ones they didn't propose" do
    @beach.memberships.create!(user: @carol, role: :tourist, status: :accepted)
    suggestion = @beach.events.create!(name: "Idea", status: :suggested, suggested_by: @alice)
    sign_in @carol

    patch approve_event_path(suggestion)
    assert_response :forbidden
    assert suggestion.reload.suggested?

    patch event_path(suggestion), params: { event: { name: "Hacked" } }
    assert_response :forbidden
    assert_equal "Idea", suggestion.reload.name
  end

  test "a stranger cannot add an event" do
    sign_in @carol
    assert_no_difference -> { @beach.events.count } do
      post vacation_events_path(@beach), params: {
        event: { name: "Sneaky", kind: "place" }
      }
    end
    assert_response :forbidden
  end

  test "an invalid event re-renders the new event form" do
    sign_in @alice
    post vacation_events_path(@beach), params: { event: { name: "", kind: "activity" } }
    assert_response :unprocessable_entity
    assert_select "form"
  end

  test "a participant can remove an event" do
    event = events(:snorkeling)
    sign_in @alice
    assert_difference -> { Event.count }, -1 do
      delete event_path(event)
    end
    assert_redirected_to vacation_path(@beach, tab: "events")
  end

  # ---- Adding activities under a suggested place -------------------------

  def suggested_place
    @beach.events.create!(kind: :place, name: "Rome", all_day: true,
                          starts_at: "2026-08-04 00:00:00",
                          status: :suggested, suggested_by: @carol)
  end

  test "a guide adding an activity under a suggested place approves that place" do
    place = suggested_place
    sign_in @bob # guide (manager)
    post vacation_events_path(@beach),
         params: { event: { kind: "activity", name: "Colosseum", parent_id: place.id } }
    assert_redirected_to vacation_path(@beach, tab: "events")

    activity = @beach.events.find_by!(name: "Colosseum")
    assert activity.confirmed?, "a manager's activity is confirmed"
    assert_equal place.id, activity.parent_id
    assert place.reload.confirmed?, "the suggested parent place is approved along with it"
  end

  test "a guide can suggest an activity to leave the place unapproved" do
    place = suggested_place
    sign_in @bob
    post vacation_events_path(@beach),
         params: { suggest: "1", event: { kind: "activity", name: "Colosseum", parent_id: place.id } }
    assert_redirected_to vacation_path(@beach, tab: "events")

    activity = @beach.events.find_by!(name: "Colosseum")
    assert activity.suggested?, "an explicitly-suggested activity stays a suggestion"
    assert_equal @bob.id, activity.suggested_by_id
    assert place.reload.suggested?, "the place stays suggested"
  end

  test "adding an activity under an already-confirmed place leaves the place confirmed" do
    place = @beach.events.create!(kind: :place, name: "Rome", all_day: true,
                                  starts_at: "2026-08-04 00:00:00", status: :confirmed)
    sign_in @bob
    post vacation_events_path(@beach),
         params: { event: { kind: "activity", name: "Colosseum", parent_id: place.id } }

    assert @beach.events.find_by!(name: "Colosseum").confirmed?
    assert place.reload.confirmed?
  end

  test "the new activity form warns when the parent place is only suggested, unless suggesting" do
    place = suggested_place
    sign_in @bob

    get new_vacation_event_path(@beach, kind: "activity", parent_id: place.id)
    assert_response :success
    assert_match(/only a suggestion/i, response.body)

    get new_vacation_event_path(@beach, kind: "activity", parent_id: place.id, suggest: 1)
    assert_response :success
    assert_no_match(/only a suggestion/i, response.body)
  end
end
