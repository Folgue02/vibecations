require "application_system_test_case"

# Forms must not scroll sideways on a phone.
#
# The cause is always the same and never obvious: a flex/grid item's default
# `min-width: auto` refuses to shrink below its content's min-content width. A
# native <input type="date">, a <select> whose longest option is "Transport" — any
# of them can force a whole form wider than the screen, and the sheet body then
# scrolls horizontally because `overflow-y: auto` computes the x axis to `auto`
# too.
#
# It is engine-dependent, which is why it reached a user first: Firefox with a
# mobile user agent renders native date/time controls far wider than headless
# Chrome does. So this asserts the *shape* — nothing may exceed the sheet — rather
# than any particular pixel width.
class FormWidthsTest < ApplicationSystemTestCase
  WIDTHS = [ 402, 375, 320 ].freeze # iPhone 17, iPhone SE-era, the narrowest we support

  setup do
    @vacation = vacations(:beach)
    sign_in_as users(:alice)
  end

  def overflowing_at(width, path)
    page.driver.browser.execute_cdp("Emulation.setDeviceMetricsOverride",
                                    width: width, height: 874, deviceScaleFactor: 3, mobile: true)
    visit path
    assert_selector "dialog[open]"
    assert_selector ".form-sheet-body"

    page.evaluate_script(<<~JS)
      (() => {
        const body = document.querySelector(".form-sheet-body")
        const edge = body.getBoundingClientRect().right
        const out = []
        body.querySelectorAll("*").forEach((el) => {
          const r = el.getBoundingClientRect()
          // Shallowest offenders only: a wide parent explains its children.
          if (r.width > 0 && r.right > edge + 1 && !out.some((e) => e.contains(el))) out.push(el)
        })
        return JSON.stringify({
          scrolls: body.scrollWidth > body.clientWidth + 1,
          blame: out.slice(0, 3).map((el) => (el.tagName + "." + (el.className || "")).slice(0, 60))
        })
      })()
    JS
  end

  { "an activity" => nil, "a stay" => nil, "travel" => nil }.each_key do |label|
    test "#{label} fits every phone width" do
      path =
        case label
        when "an activity" then new_vacation_event_path(@vacation, kind: "activity")
        when "a stay" then new_vacation_stay_path(@vacation)
        else new_vacation_travel_plan_path(@vacation)
        end

      WIDTHS.each do |width|
        result = JSON.parse(overflowing_at(width, path))
        assert_not result["scrolls"],
                   "#{label} scrolls sideways at #{width}px — blame: #{result['blame'].join(', ')}"
        assert_empty result["blame"], "something sticks out of the sheet at #{width}px"
      end
    end
  end
end
