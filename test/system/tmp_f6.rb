require "application_system_test_case"
class TmpF6 < ApplicationSystemTestCase
  test "tab switch fades and lands" do
    sign_in_as users(:alice)
    page.driver.browser.manage.window.resize_to(1250, 950)
    visit vacation_path(vacations(:beach))
    assert_selector "[data-tab-name='home'][data-tabs-target='panel']", visible: true
    puts "VT=#{page.evaluate_script('!!document.startViewTransition')}"
    first("[data-tabs-target='tab'][data-tab-name='stays']").click
    assert_selector "[data-tab-name='stays'][data-tabs-target='panel']", visible: true
    puts "AFTER url=#{URI.parse(page.current_url).request_uri} attr_left=#{page.evaluate_script("document.documentElement.hasAttribute('data-tab-switch')")}"
    first("[data-tabs-target='tab'][data-tab-name='chat']").click
    assert_selector "[data-tab-name='chat'][data-tabs-target='panel']", visible: true
    puts "SECOND url=#{URI.parse(page.current_url).request_uri}"
  end
end
