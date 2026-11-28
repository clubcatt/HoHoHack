require "test_helper"

class FullSiteFlowTest < ActionDispatch::IntegrationTest
  setup do
    @user = User.create!(discord_id: "111", handle: "mark")
    @wish = Wish.create!(user: @user, text: "A chiptune in 7/8 time")
  end

  test "homepage renders metrics, wishlist, and achievements" do
    get root_path
    assert_response :success
    assert_select "a.site-title", "Ho Ho Hack!"
    assert_select "meta[property='og:image'][content*='/social-banner.png']"
    assert_select "meta[name='twitter:card'][content='summary_large_image']"
    assert_select ".metric-label", "Total Gifts"
    assert_select ".metric-label", "Total Gift Givers"
    assert_select ".metric-label", "Dispersion"
    assert_select ".wish-title", "A chiptune in 7/8 time"

    get social_banner_path
    assert_response :success
    assert_equal "image/png", response.media_type
    assert_match(/max-age=900/, response.headers["Cache-Control"])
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

  test "all views render safely when database is completely empty on initial production launch" do
    GiftLike.destroy_all
    GiftWish.destroy_all
    Gift.destroy_all
    WishFavorite.destroy_all
    Wish.destroy_all
    UserAchievement.destroy_all

    get root_path
    assert_response :success
    assert_select ".metric-value", "0.00"

    get gifts_path
    assert_response :success

    get about_path
    assert_response :success

    post dev_login_path(user_id: @user.id)

    get new_wish_path
    assert_response :success

    get new_gift_path
    assert_response :success

    get account_path
    assert_response :success
  end
end
