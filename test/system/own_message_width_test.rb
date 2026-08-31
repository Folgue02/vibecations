require "application_system_test_case"
# Your own messages have no avatar — you know who you are — but they must not
# come out wider than everyone else's for it. The row keeps the column's width as
# padding on the far side.
class OwnMessageWidthTest < ApplicationSystemTestCase
  test "an own bubble reaches the edge, and matches a received one's width" do
    alice = users(:alice); bob = users(:bob)
    alice.update!(theme: "light")
    Friendship.create!(user: alice, friend: bob, status: :accepted)
    c = Conversation.find_or_create_direct(alice, bob)
    long = "Did you book the flights yet? I found something cheaper on Tuesday"
    c.messages.create!(user: bob, body: long)
    c.messages.create!(user: alice, body: long)
    sign_in_as alice
    page.driver.browser.manage.window.resize_to(1200, 900)
    visit conversation_path(c)
    sleep 0.8
    measured = page.evaluate_script(<<~JS)
      (() => {
        const rows = [...document.querySelectorAll(".msg")]
        const own = rows.find((r) => r.classList.contains("is-own"))
        const other = rows.find((r) => !r.classList.contains("is-own"))
        const b = (r) => r.querySelector(".bubble").getBoundingClientRect()
        const list = own.closest(".msg-list") || own.parentElement
        const lr = list.getBoundingClientRect()
        return JSON.stringify({
          ownRightGap: Math.round(lr.right - b(own).right),
          otherLeftGap: Math.round(b(other).left - lr.left),
          ownWidth: Math.round(b(own).width),
          otherWidth: Math.round(b(other).width)
        })
      })()
    JS
    measured = JSON.parse(measured)

    # Flush to the right: only the list's own padding, not a reserved avatar slot.
    assert_operator measured["ownRightGap"], :<, 24
    # ...while a received message still clears its avatar column.
    assert_operator measured["otherLeftGap"], :>, 40
    # And the cap is the same for both, which is what the padding preserves.
    assert_equal measured["otherWidth"], measured["ownWidth"]
  end
end
