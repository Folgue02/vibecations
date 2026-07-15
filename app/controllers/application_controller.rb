class ApplicationController < ActionController::Base
  # Only allow modern browsers supporting webp images, web push, badges, import maps, CSS nesting, and CSS :has.
  allow_browser versions: :modern

  # Changes to the importmap will invalidate the etag for HTML responses
  stale_when_importmap_changes

  # Every controller requires a signed-in user unless it opts out (e.g. the
  # public landing page and Devise's own controllers).
  before_action :authenticate_user!
end
