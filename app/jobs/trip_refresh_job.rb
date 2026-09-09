# The catch-up refresh at the end of a burst — see TripRefresh.
class TripRefreshJob < ApplicationJob
  queue_as :default

  def perform(vacation)
    TripRefresh.new(vacation).catch_up
  end
end
