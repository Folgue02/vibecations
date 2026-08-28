require "test_helper"
# Rails' `allow_browser versions: :modern` also refuses browsers it cannot
# identify, and answers with a bare 406 that reads as "unsupported device". That
# caught Samsung Internet — the default browser on Samsung phones — so real users
# were locked out of the whole site.
class BrowserSupportTest < ActionDispatch::IntegrationTest
  UA = "Mozilla/5.0 (Linux; Android 14; SAMSUNG SM-A546B) AppleWebKit/537.36 (KHTML, like Gecko) " \
       "SamsungBrowser/23.0 Chrome/115.0.0.0 Mobile Safari/537.36"
  test "Samsung Internet is let in" do
    get root_path, headers: { "HTTP_USER_AGENT" => UA }
    assert_response :success
  end

  test "genuinely old browsers are still turned away" do
    get root_path, headers: { "HTTP_USER_AGENT" =>
      "Mozilla/5.0 (Windows NT 10.0) AppleWebKit/537.36 (KHTML, like Gecko) Chrome/90.0 Safari/537.36" }
    assert_response :not_acceptable
  end
end
