require "test_helper"
require "base64"
require "stringio"

class GiftDraftsTest < ActionDispatch::IntegrationTest
  setup do
    @author = User.create!(discord_id: "author_1", handle: "wisher")
    @giver = User.create!(discord_id: "giver_1", handle: "maker")
    @wish = Wish.create!(user: @author, text: "A procedural icicle shader")
    post dev_login_path(user_id: @giver.id)
  end

  test "saving a gift as a draft does not increment wish fulfillment count, award achievements, or appear in public gifts" do
    assert_difference("Gift.count", 1) do
      post gifts_path, params: {
        commit_action: "draft",
        gift: {
          title: "WIP Icicle Shader",
          notes: "Still tuning the refraction",
          is_game: true
        },
        wish_ids: [@wish.id]
      }
    end

    gift = Gift.last
    assert gift.draft?
    assert_equal 0, @wish.reload.fulfillments_count
    assert_empty @giver.user_achievements

    # Public gifts index does not show drafts
    get gifts_path
    assert_response :success
    assert_select ".gift-tile-title", { text: "WIP Icicle Shader", count: 0 }

    # "My gifts" filter in Gifts tab shows the user's draft
    get gifts_path(sort: "my-gifts")
    assert_response :success
    assert_select ".gift-tile-title", { text: "WIP Icicle Shader", count: 1 }
    assert_select ".draft-badge-overlay", "Draft"
  end

  test "submitting a gift (not as a draft) increments wish fulfillment count, awards achievements, and appears in public gifts" do
    png_file = Rack::Test::UploadedFile.new(
      Rails.root.join("db/seed_images/artwork_1.png"),
      "image/png"
    )

    assert_difference("Gift.count", 1) do
      post gifts_path, params: {
        commit_action: "publish",
        gift: {
          title: "Finished Icicle Shader",
          notes: "Ready for Christmas!",
          is_game: true,
          screenshots: [png_file]
        },
        wish_ids: [@wish.id]
      }
    end

    gift = Gift.last
    assert gift.published?
    assert_equal 1, @wish.reload.fulfillments_count
    assert_includes @giver.user_achievements.pluck(:achievement_key), "gift_giver"
    assert_includes @giver.user_achievements.pluck(:achievement_key), "i_made_a_game"

    get gifts_path
    assert_response :success
    assert_select ".gift-tile-title", { text: "Finished Icicle Shader", count: 1 }
    assert_select ".game-badge-overlay", { text: "Game", count: 1 }
  end

  test "submit a gift view renders cleanly with hidden giftwrap row before screenshots, rectangular wrap/ribbon swatches, and dropzone handler" do
    get new_gift_path
    assert_response :success

    assert_select "h1.metal-plate-title", "Submit a Gift"
    # Giftwrap row is hidden by default until screenshots are added
    assert_select "#giftwrap-row[style*='display: none']"
    # Rectangular wrap and ribbon swatches are present below the preview cards
    assert_select ".giftwrap-controls-below .wrap-swatch-btn", count: Gift::WRAP_COLORS.size
    assert_select ".giftwrap-controls-below .ribbon-swatch-btn", count: Gift::RIBBON_COLORS.size
    # Dropzone script prevents default on drop and assigns dataTransfer.files
    assert_match(/fileInput\.files = dt\.files/, response.body)
  end

  test "edit gift view renders with giftwrap row visible when screenshots are already attached" do
    png_file = Rack::Test::UploadedFile.new(
      Rails.root.join("db/seed_images/artwork_1.png"),
      "image/png"
    )
    post gifts_path, params: {
      commit_action: "publish",
      gift: {
        title: "Snowy Adventure",
        is_game: true,
        wrap_color: "forest",
        ribbon_color: "silver",
        screenshots: [png_file]
      },
      wish_ids: [@wish.id]
    }
    gift = Gift.last
    assert_equal "forest", gift.wrap_color
    assert_equal "silver", gift.ribbon_color

    get edit_gift_path(gift)
    assert_response :success
    assert_select "h1.metal-plate-title", "Edit Gift"
    assert_select "#giftwrap-row"
  end
end
