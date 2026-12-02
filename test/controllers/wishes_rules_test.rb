require "test_helper"
require "base64"
require "stringio"

class WishesRulesTest < ActionDispatch::IntegrationTest
  setup do
    @user = User.create!(discord_id: "wish_tester_1", handle: "wisher")
    post dev_login_path(user_id: @user.id)
  end

  test "enforces maximum of 6 wishes per user and renders dotted empty state" do
    6.times do |i|
      assert_difference("Wish.count", 1) do
        post wishes_path, params: { wish: { text: "Atomic wish ##{i + 1}" } }
      end
    end

    get new_wish_path
    assert_response :success
    assert_select ".wish-limit-empty-state", text: /You have submitted your maximum 6 wishes\./

    assert_no_difference("Wish.count") do
      post wishes_path, params: { wish: { text: "A 7th wish over the limit" } }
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

  test "edit wish modal provides a valid per-form CSRF token when forgery protection is enabled" do
    wish = Wish.create!(user: @user, text: "Wish needing extra details")
    previous_forgery_protection = ActionController::Base.allow_forgery_protection

    begin
      ActionController::Base.allow_forgery_protection = true

      get new_wish_path
      assert_response :success

      edit_btn = css_select(".js-edit-wish-btn[data-wish-url='#{wish_path(wish)}']").first
      assert_not_nil edit_btn, "Expected an Edit button for the wish"

      initial_form_token = css_select("#edit-wish-form input[name='authenticity_token']").first&.[]("value")
      assert_not_nil initial_form_token, "Expected #edit-wish-form to include an authenticity_token input"

      # Sanity check: submitting the placeholder '#' token to /wishes/:id is rejected with 422
      patch wish_path(wish), params: {
        authenticity_token: initial_form_token,
        wish: { description: "Should be rejected by per-form CSRF" }
      }
      assert_response :unprocessable_entity

      # Simulate what the modal JS submits after clicking Edit on this wish
      submitted_token = edit_btn["data-wish-csrf-token"].presence || initial_form_token
      patch edit_btn["data-wish-url"], params: {
        authenticity_token: submitted_token,
        wish: { description: "Additional details from edit modal" }
      }
      assert_redirected_to new_wish_path
      assert_equal "Additional details from edit modal", wish.reload.description
    ensure
      ActionController::Base.allow_forgery_protection = previous_forgery_protection
    end
  end

  test "wish show page renders certificate details and gifts ranked by most popular excluding drafts" do
    wish = Wish.create!(
      user: @user,
      text: "A cozy snowglobe shader",
      description: "Ideally GLSL with gentle parallax flakes."
    )
    giver_a = User.create!(discord_id: "giver_pop_a", handle: "elf_alpha")
    giver_b = User.create!(discord_id: "giver_pop_b", handle: "elf_beta")
    liker_1 = User.create!(discord_id: "liker_1", handle: "fan1")
    liker_2 = User.create!(discord_id: "liker_2", handle: "fan2")

    png = Base64.decode64("iVBORw0KGgoAAAANSUhEUgAAAAEAAAABCAYAAAAfFcSJAAAADUlEQVR42mNk+M9QDwADhgGAWjR9awAAAABJRU5ErkJggg==")

    less_popular = Gift.new(user: giver_a, title: "Gentle Flakes", status: "published")
    less_popular.screenshots.attach(io: StringIO.new(png), filename: "a.png", content_type: "image/png")
    less_popular.save!
    GiftWish.create!(gift: less_popular, wish: wish)

    more_popular = Gift.new(user: giver_b, title: "Blizzard Deluxe", status: "published")
    more_popular.screenshots.attach(io: StringIO.new(png), filename: "b.png", content_type: "image/png")
    more_popular.save!
    GiftWish.create!(gift: more_popular, wish: wish)
    GiftLike.create!(gift: more_popular, user: liker_1)
    GiftLike.create!(gift: more_popular, user: liker_2)

    draft_gift = Gift.new(user: giver_a, title: "Secret Unfinished Draft", status: "draft")
    draft_gift.screenshots.attach(io: StringIO.new(png), filename: "c.png", content_type: "image/png")
    draft_gift.save!
    GiftWish.create!(gift: draft_gift, wish: wish)

    delete logout_path
    get wish_path(wish)
    assert_response :success
    assert_select ".wish-certificate .cert-title", "Certificate of Wish Authenticity"
    assert_select ".wish-certificate .cert-wish-text", /A cozy snowglobe shader/
    assert_select ".wish-certificate .cert-signature-caption", "Wish ID"
    assert_select ".wish-certificate .cert-date-label", "Inscribed On"
    assert_select ".wish-certificate .cert-date-label", "Locked On"
    assert_select ".wish-certificate .cert-date-value", { text: /\d{1,2}:\d{2} [AP]M/, count: 2 }
    assert_select ".wish-cert-details .cert-description-body", /Ideally GLSL with gentle parallax flakes\./
    assert_select ".wish-gifts-section .gift-tile", count: 2

    rendered_titles = css_select(".wish-gifts-section .gift-tile-title").map(&:text)
    assert_equal ["Blizzard Deluxe", "Gentle Flakes"], rendered_titles
    assert_no_match(/Secret Unfinished Draft/, response.body)
    assert_no_match(/\belf\b|\belves\b/i, response.body)
    assert_select ".wish-certificate .progress-wrap", count: 0
    assert_select ".wish-live-board .progress-wrap .count", "2"
    assert_select ".wish-live-board .bars .tick.filled", count: 2
  end

  test "wish show page omits additional details section on locked certificate when description is blank" do
    wish = Wish.create!(user: @user, text: "A simple crisp winter icon", description: nil, created_at: 25.hours.ago)

    get wish_path(wish)
    assert_response :success
    assert_select ".wish-certificate .cert-wish-text", /A simple crisp winter icon/
    assert_select ".wish-cert-details", count: 0
    assert_select ".cert-details-legend", count: 0
  end

  test "wish show page renders awaiting authentication empty state before wish is locked" do
    wish = Wish.create!(
      user: @user,
      text: "Brand new unauthenticated wish",
      description: "Extra specs before authentication"
    )

    get wish_path(wish)
    assert_response :success
    assert_select ".wish-certificate", count: 0
    assert_select ".wish-pending-state .wish-pending-heading", "Awaiting authentication"
    assert_select ".wish-pending-state .wish-pending-text", /Brand new unauthenticated wish/
    labels = css_select(".wish-pending-state .wish-pending-date-label").map(&:text)
    assert_equal ["Additional Details", "Inscribed On"], labels
    assert_select ".wish-pending-state .wish-pending-details-value", "Extra specs before authentication"
    assert_select ".wish-pending-state .wish-pending-date-value", /\d{1,2}:\d{2} [AP]M/
    assert_select ".wish-pending-state .wish-pending-legal", /twenty-four \(24\) hours.*whichever occurs first/i
  end

  test "wish locked_at uses 24-hour expiry or earliest gift fulfillment, whichever came first" do
    wish = Wish.create!(user: @user, text: "Time-sensitive wish")
    assert_nil wish.locked_at

    travel 25.hours do
      assert_in_delta (wish.created_at + 24.hours).to_f, wish.locked_at.to_f, 1.0
    end

    early_wish = Wish.create!(user: @user, text: "Quickly fulfilled wish")
    giver = User.create!(discord_id: "early_lock_giver", handle: "quick_giver")
    png = Base64.decode64("iVBORw0KGgoAAAANSUhEUgAAAAEAAAABCAYAAAAfFcSJAAAADUlEQVR42mNk+M9QDwADhgGAWjR9awAAAABJRU5ErkJggg==")
    gift = Gift.new(user: giver, title: "Fast Gift")
    gift.screenshots.attach(io: StringIO.new(png), filename: "fast.png", content_type: "image/png")
    gift.save!

    travel 2.hours do
      gw = GiftWish.create!(gift: gift, wish: early_wish)
      assert_in_delta gw.created_at.to_f, early_wish.reload.locked_at.to_f, 1.0
    end
  end

  test "wish owner can edit details directly from the wish show page" do
    wish = Wish.create!(user: @user, text: "A snowy parallax skyline")

    get wish_path(wish)
    assert_response :success
    assert_select "button#open-edit-wish-details", "Edit Details"
    assert_select "form#edit-wish-form[action='#{wish_path(wish)}']"

    patch wish_path(wish),
          params: { wish: { description: "Think crisp pixel art at dusk." } },
          headers: { "HTTP_REFERER" => wish_url(wish) }
    assert_redirected_to wish_url(wish)
    assert_equal "Think crisp pixel art at dusk.", wish.reload.description
  end

  test "hidden wish redirects non-owner visitors away from wish show page" do
    hidden_wish = Wish.create!(user: @user, text: "Hidden wish", status: "hidden")
    other_user = User.create!(discord_id: "viewer_99", handle: "viewer")
    post dev_login_path(user_id: other_user.id)

    get wish_path(hidden_wish)
    assert_redirected_to root_path
  end
end
