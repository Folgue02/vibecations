require "test_helper"

# Capybara 3.40 (the latest) resets the browser between tests with
# `Storage.clearDataForOrigin(origin: "*")`. Chrome 158 rejects "*" as an
# invalid URL, which errored *every* system test in teardown. Clear the app
# server's own origin instead — the only one tests write storage to.
module ChromeOriginResetFix
  def execute_cdp(cmd, **params)
    if cmd == "Storage.clearDataForOrigin" && params[:origin] == "*"
      super("Network.clearBrowserCookies")
      origin = Capybara.current_session.server&.base_url
      params = params.merge(origin: origin)
      return unless origin
    end
    super
  end
end
Capybara::Selenium::Driver::ChromeDriver.prepend(ChromeOriginResetFix)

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
  SCREEN = [ 1400, 1400 ].freeze

  teardown do
    Warden.test_reset!
    page.driver.browser.execute_cdp("Emulation.clearDeviceMetricsOverride")
    # Window size leaks the same way a device override does, and the failure
    # lands in whichever test runs next — a submit button "not clickable"
    # because the viewport a previous test shrank is still in force. Put it back
    # centrally so no individual test has to remember.
    size = page.driver.browser.manage.window.size
    page.driver.browser.manage.window.resize_to(*SCREEN) unless [ size.width, size.height ] == SCREEN
  rescue StandardError
    nil # no browser for this test, or already gone
  end

  def sign_in_as(user)
    login_as(user, scope: :user)
  end
end
