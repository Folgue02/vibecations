class ApplicationController < ActionController::Base
  # Only allow modern browsers supporting webp images, web push, badges, import maps, CSS nesting, and CSS :has.
  allow_browser versions: :modern

  # Changes to the importmap will invalidate the etag for HTML responses
  stale_when_importmap_changes

  # Every controller requires a signed-in user unless it opts out (e.g. the
  # public landing page and Devise's own controllers).
  before_action :authenticate_user!

  # Let sign-up carry a :theme so a new account can default to the visitor's OS
  # colour-scheme (see the prefers-theme Stimulus controller). Any value is
  # validated against User::THEMES by the model.
  before_action :configure_permitted_parameters, if: :devise_controller?

  protected

  def configure_permitted_parameters
    devise_parameter_sanitizer.permit(:sign_up, keys: [ :theme ])
  end
end
