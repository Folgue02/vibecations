# Tells everyone looking at a trip that it changed.
#
# What goes out is a Turbo **refresh**, not rendered HTML: every list on the trip
# page reads differently per person — author/guide/tourist permissions, your own
# row versus someone else's, the suggestion filter, unread state — so one render
# cannot serve five readers. A refresh is only the signal; each browser re-fetches
# the page *it* is on and morphs the answer in, so everyone gets their own view,
# their own open tab, and their scroll position back.
#
# Turbo drops a refresh caused by the reader's own request, so saving something
# yourself still renders once, not twice.
#
# Include this in anything a trip page displays, and give it a `vacation`.
module BroadcastsTripRefresh
  extend ActiveSupport::Concern

  included do
    after_commit :broadcast_trip_refresh
  end

  private

  def broadcast_trip_refresh
    trip = broadcast_trip
    return if trip.nil?

    # Through TripRefresh rather than straight at the stream: a request that
    # touches twenty rows must not become twenty page renders in every open
    # browser.
    TripRefresh.announce(trip)
  end

  # The trip this record belongs to. Records that hang off another one (a cost
  # line, a reaction) override this to follow their owner.
  def broadcast_trip
    vacation
  end
end
