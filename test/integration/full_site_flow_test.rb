require "test_helper"

class FullSiteFlowTest < ActionDispatch::IntegrationTest
  setup do
    @user = User.create!(discord_id: "111", handle: "mark")
    @wish = Wish.create!(user: @user, text: "A chiptune in 7/8 time")
  end

  test "homepage renders metrics, wishlist, and achievements" do
    get root_path
    assert_response :success
    assert_select "a.site-title", "Ho Ho Hack 2026"
    assert_select ".metric-label", "Total Gifts"
    assert_select ".metric-label", "Total Gift Givers"
    assert_select ".metric-label", "Dispersion"
    assert_select ".wish-title", "A chiptune in 7/8 time"
  end

  test "gifts gallery and gift show page render" do
    require "base64"
    require "stringio"
    png = Base64.decode64("iVBORw0KGgoAAAANSUhEUgAAAAEAAAABCAYAAAAfFcSJAAAADUlEQVR42mNk+M9QDwADhgGAWjR9awAAAABJRU5ErkJggg==")

    gift = Gift.new(user: @user, title: "Winter Synth", notes: "Fun loop")
    gift.screenshots.attach(io: StringIO.new(png), filename: "test.png", content_type: "image/png")
    gift.save!
    GiftWish.create!(gift: gift, wish: @wish, notes: "Used 7/8 meter")

    get gifts_path
    assert_response :success
    assert_select ".gift-tile-title", "Winter Synth"

    get gift_path(gift)
    assert_response :success
    assert_select ".gift-title", "Winter Synth"
    assert_select ".discord-reaction-btn", /Ho Ho!/
  end
end
