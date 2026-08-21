require "test_helper"

class ApplicationSystemTestCase < ActionDispatch::SystemTestCase
  driven_by :selenium, using: :headless_chrome, screen_size: [ 1400, 1400 ]

  # System tests drive a real browser, so we can't use Devise's integration
  # `sign_in`. Warden's test mode injects the user into the session the booted
  # server shares with the test process.
  include Warden::Test::Helpers

  setup { Warden.test_mode! }

  # The browser is shared across a serial run, so a viewport a test changed and
  # didn't put back leaks into every later test — and the failures land somewhere
  # else entirely (a control scrolled off a short viewport, a desktop-only
  # element missing under a phone override). This has caused two rounds of
  # "flaky" failures; clearing it centrally means no individual test has to
  # remember.
  teardown do
    Warden.test_reset!
    page.driver.browser.execute_cdp("Emulation.clearDeviceMetricsOverride")
  rescue StandardError
    nil # no browser for this test, or already gone
  end

  def sign_in_as(user)
    login_as(user, scope: :user)
  end
end
