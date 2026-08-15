require "test_helper"

# The layout's #modal slot: a controller can pre-open a dialog server-side by
# setting @modal = { partial:, locals:, title: }, and gets a plain empty frame
# when it doesn't. Exercised through a probe controller + route that exist only
# for this test, so no real page has to opt in yet.
class ModalSlotProbesController < ApplicationController
  prepend_view_path Rails.root.join("test/support/views")

  def show
    if params[:with_modal]
      @modal = { partial: "modal_slot_probes/probe_body",
                 locals: { text: "Probe body" },
                 title: "Probe title" }
    end
    render html: "<p id=\"probe-page\">page</p>".html_safe, layout: "application"
  end
end

# This is the only place in the suite that touches the global route set, so:
# `with_routing` *replaces* the route set, and the layout's navbar then dies on
# root_path; `routes.draw` with disable_clear_and_finalize appends but skips
# finalize, which leaves the named url helpers undefined for the first request
# (same navbar crash, only on the first test to run). append + reload_routes!
# redraws and finalizes the whole set, which is the only form that works. It
# costs ~0.03s and adds exactly one route, reordering nothing.
Rails.application.routes.append do
  get "modal_slot_probe", to: "modal_slot_probes#show"
end
Rails.application.reload_routes!

class ModalSlotTest < ActionDispatch::IntegrationTest
  setup { sign_in users(:alice) }

  test "renders an empty modal frame when @modal is unset" do
    get "/modal_slot_probe"

    assert_response :success
    assert_select "turbo-frame#modal", 1
    assert_select "turbo-frame#modal dialog", 0
    assert_select "#probe-page"
  end

  test "renders the dialog from @modal through shared/_modal" do
    get "/modal_slot_probe", params: { with_modal: "1" }

    assert_response :success
    assert_select "turbo-frame#modal dialog.form-modal[aria-label=?]", "Probe title"
    assert_select "turbo-frame#modal dialog h2", "Probe title"
    assert_select "turbo-frame#modal dialog #probe-body", "Probe body"
    # The page itself still renders around the pre-opened sheet.
    assert_select "#probe-page"
  end
end
