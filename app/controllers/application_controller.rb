class ApplicationController < ActionController::Base
  # Only allow modern browsers supporting webp images, web push, badges, import maps, CSS nesting, and CSS :has.
  # Named browsers only. `:modern` also blocks anything it cannot identify, which
  # includes Samsung Internet — the default browser on Samsung phones, Chromium
  # under the skin and perfectly capable — and the reply is a bare 406 that reads
  # as "your device is unsupported". Listing versions explicitly blocks the old
  # ones we actually care about and lets unrecognised browsers through.
  allow_browser versions: { safari: 16.4, chrome: 108, firefox: 108, opera: 94, ie: false }

  # Changes to the importmap will invalidate the etag for HTML responses
  stale_when_importmap_changes

  # Every controller requires a signed-in user unless it opts out (e.g. the
  # public landing page and Devise's own controllers).
  before_action :authenticate_user!

  # Let sign-up carry a :theme so a new account can default to the visitor's OS
  # colour-scheme (see the prefers-theme Stimulus controller). Any value is
  # validated against User::THEMES by the model.
  before_action :configure_permitted_parameters, if: :devise_controller?

  # True when the request targets a Turbo <turbo-frame> (i.e. a modal/sheet load
  # or a form submitted from inside one). Lets new/edit render a modal for the
  # click-through flow but a full page on direct navigation, and lets create/
  # update close+refresh the modal instead of a plain redirect.
  def turbo_frame_request?
    turbo_frame_request_id.present?
  end
  helper_method :turbo_frame_request?

  # After a successful modal-form save: if it came from the Turbo modal, close it
  # (empty the #modal frame) and morph-refresh the page so the change appears in
  # place (the flash renders as a toast on the refresh); otherwise fall back to a
  # normal redirect (direct navigation, non-Turbo clients, request specs).
  def respond_saved(to:, notice:)
    if turbo_frame_request?
      flash[:notice] = notice
      # request_id: nil — otherwise Turbo tags the refresh with this submission's
      # request id and skips it (its own-request de-dup guard), so the page never
      # actually refreshes.
      render turbo_stream: [ turbo_stream.update("modal", ""), turbo_stream.refresh(request_id: nil) ]
    else
      redirect_to to, notice: notice
    end
  end

  protected

  def configure_permitted_parameters
    devise_parameter_sanitizer.permit(:sign_up, keys: [ :theme ])
  end
end
