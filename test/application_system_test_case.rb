require "test_helper"

class ApplicationSystemTestCase < ActionDispatch::SystemTestCase
  driven_by :selenium, using: :headless_chrome, screen_size: [ 1400, 1400 ]

  # System tests drive a real browser, so we can't use Devise's integration
  # `sign_in`. Warden's test mode injects the user into the session the booted
  # server shares with the test process.
  include Warden::Test::Helpers

  setup { Warden.test_mode! }
  teardown { Warden.test_reset! }

  def sign_in_as(user)
    login_as(user, scope: :user)
  end
end
