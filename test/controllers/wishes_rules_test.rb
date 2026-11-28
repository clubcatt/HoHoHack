require "test_helper"
require "base64"
require "stringio"

class WishesRulesTest < ActionDispatch::IntegrationTest
  setup do
    @user = User.create!(discord_id: "wish_tester_1", handle: "wisher")
    post dev_login_path(user_id: @user.id)
  end

  test "enforces maximum of 5 wishes per user and renders dotted empty state" do
    5.times do |i|
      assert_difference("Wish.count", 1) do
        post wishes_path, params: { wish: { text: "Atomic wish ##{i + 1}" } }
      end
    end

    get new_wish_path
    assert_response :success
    assert_select ".wish-limit-empty-state", text: /You have submitted your maximum 5 wishes\./

    assert_no_difference("Wish.count") do
      post wishes_path, params: { wish: { text: "A 6th wish over the limit" } }
    end
  end

  test "allows deleting a wish with 0 gifts within 24 hours" do
    wish = Wish.create!(user: @user, text: "Fresh unfulfilled wish")

    travel 23.hours do
      assert_difference("Wish.count", -1) do
        delete wish_path(wish)
      end
    end
  end

  test "blocks deleting a wish after 24 hours have passed" do
    wish = Wish.create!(user: @user, text: "Older unfulfilled wish")

    travel 25.hours do
      assert_no_difference("Wish.count") do
        delete wish_path(wish)
      end
      assert_redirected_to new_wish_path
      assert_match(/less than 24 hours/, flash[:alert])
    end
  end

  test "blocks deleting a wish that already has a gift even within 24 hours" do
    wish = Wish.create!(user: @user, text: "Soon-to-be fulfilled wish")
    giver = User.create!(discord_id: "giver_1", handle: "giver")

    png = Base64.decode64("iVBORw0KGgoAAAANSUhEUgAAAAEAAAABCAYAAAAfFcSJAAAADUlEQVR42mNk+M9QDwADhgGAWjR9awAAAABJRU5ErkJggg==")
    gift = Gift.new(user: giver, title: "Quick Gift")
    gift.screenshots.attach(io: StringIO.new(png), filename: "shot.png", content_type: "image/png")
    gift.save!
    GiftWish.create!(gift: gift, wish: wish)

    travel 1.hour do
      assert_no_difference("Wish.count") do
        delete wish_path(wish)
      end
      assert_redirected_to new_wish_path
      assert_match(/no gifts/, flash[:alert])
    end
  end

  test "allows updating description after creation while keeping wish text immutable" do
    wish = Wish.create!(user: @user, text: "Original immutable wish")

    patch wish_path(wish), params: { wish: { text: "Attempted change", description: "Extra helpful details for elves" } }
    assert_redirected_to new_wish_path

    wish.reload
    assert_equal "Original immutable wish", wish.text
    assert_equal "Extra helpful details for elves", wish.description
  end
end
