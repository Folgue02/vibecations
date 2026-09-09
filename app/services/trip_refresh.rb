# Tells everyone watching a trip to catch up — at a pace a person can read.
#
# A refresh costs one page render *per person watching*, so a burst of changes
# (someone pasting in ten activities, a member accepting an invite that touches
# several rows) must not become ten renders in every open browser. Inside a
# window, the first change goes out immediately — the page must feel live — and
# the rest collapse into one final refresh at the end of it.
#
# The trailing refresh is the part that matters: throttling by dropping is how a
# page ends up permanently showing the second-to-last state.
class TripRefresh
  WINDOW = 3.seconds

  def self.announce(trip)
    new(trip).announce
  end

  def initialize(trip)
    @trip = trip
  end

  def announce
    return broadcast if claim(:window)   # nothing recently — go now
    return if claimed?(:trailing)        # a catch-up is already scheduled

    TripRefreshJob.set(wait: WINDOW).perform_later(@trip)
  end

  def broadcast
    Turbo::StreamsChannel.broadcast_refresh_later_to(@trip)
  end

  # Called by the trailing job: it releases its own claim so the next burst can
  # schedule one, and refreshes whatever the trip looks like by then.
  def catch_up
    Rails.cache.delete(key(:trailing))
    broadcast
  end

  private

  # `unless_exist` is the atomic bit: two requests landing together must not both
  # decide they are the first. A null cache store (the test environment) never
  # holds a claim, so everything is announced immediately there — which is what a
  # test wants to see.
  def claim(name)
    Rails.cache.write(key(name), true, expires_in: WINDOW, unless_exist: true)
  end

  def claimed?(name)
    !claim(name)
  end

  def key(name) = "trip-refresh/#{name}/#{@trip.id}"
end
