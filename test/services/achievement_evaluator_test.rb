require "test_helper"

class AchievementEvaluatorTest < ActiveSupport::TestCase
  setup do
    @alice = User.create!(discord_id: "u_alice", handle: "alice")
    @bob = User.create!(discord_id: "u_bob", handle: "bob")
    @wish1 = Wish.create!(user: @alice, text: "A winter chiptune")
    @wish2 = Wish.create!(user: @bob, text: "A pixel snowflake")
  end

  test "awards gift_giver and early_giver on first gift" do
    gift = create_gift_for(@alice, [@wish1])

    AchievementEvaluator.evaluate_after_gift!(gift)

    keys = @alice.user_achievements.pluck(:achievement_key)
    assert_includes keys, "gift_giver"
    assert_includes keys, "early_giver"
  end

  test "caps early_giver at first 32 participants" do
    32.times do |i|
      u = User.create!(discord_id: "early_#{i}", handle: "early_#{i}")
      gift = create_gift_for(u, [@wish1])
      AchievementEvaluator.evaluate_after_gift!(gift)
    end

    assert_equal 32, UserAchievement.where(achievement_key: "early_giver").count

    thirty_third = User.create!(discord_id: "early_33", handle: "early_33")
    gift33 = create_gift_for(thirty_third, [@wish1])
    AchievementEvaluator.evaluate_after_gift!(gift33)

    keys = thirty_third.user_achievements.pluck(:achievement_key)
    assert_includes keys, "gift_giver"
    assert_not_includes keys, "early_giver"
  end

  test "awards gift_manufacturer on 10th gift by the same user" do
    9.times do |i|
      gift = create_gift_for(@alice, [@wish1], title: "Gift #{i}")
      AchievementEvaluator.evaluate_after_gift!(gift)
    end
    assert_not_includes @alice.user_achievements.pluck(:achievement_key), "gift_manufacturer"

    tenth_gift = create_gift_for(@alice, [@wish1], title: "Gift 10")
    AchievementEvaluator.evaluate_after_gift!(tenth_gift)

    assert_includes @alice.user_achievements.reload.pluck(:achievement_key), "gift_manufacturer"
  end

  test "awards grand_giver when a gift results in all active wishes being fulfilled" do
    gift1 = create_gift_for(@alice, [@wish1])
    AchievementEvaluator.evaluate_after_gift!(gift1)
    assert_not_includes @alice.user_achievements.pluck(:achievement_key), "grand_giver"

    gift2 = create_gift_for(@bob, [@wish2])
    AchievementEvaluator.evaluate_after_gift!(gift2)
    assert_includes @bob.user_achievements.pluck(:achievement_key), "grand_giver"
  end

  test "awards joy_spreader when a single participant fulfills every active wish at least once" do
    gift1 = create_gift_for(@alice, [@wish1])
    AchievementEvaluator.evaluate_after_gift!(gift1)
    assert_not_includes @alice.user_achievements.pluck(:achievement_key), "joy_spreader"

    gift2 = create_gift_for(@alice, [@wish2])
    AchievementEvaluator.evaluate_after_gift!(gift2)
    assert_includes @alice.user_achievements.reload.pluck(:achievement_key), "joy_spreader"
  end

  test "awards popular_kid to the wish author when their wish receives more than 10 gifts" do
    10.times do |i|
      gift = create_gift_for(@bob, [@wish1], title: "For Alice #{i}")
      AchievementEvaluator.evaluate_after_gift!(gift)
    end
    assert_not_includes @alice.user_achievements.pluck(:achievement_key), "popular_kid"

    gift11 = create_gift_for(@bob, [@wish1], title: "For Alice 11")
    AchievementEvaluator.evaluate_after_gift!(gift11)
    assert_includes @alice.user_achievements.reload.pluck(:achievement_key), "popular_kid"
  end

  test "awards balancer when gift targets a least-fulfilled wish and reduces dispersion" do
    gift = create_gift_for(@bob, [@wish2])
    AchievementEvaluator.evaluate_after_gift!(gift, targeted_min_wish: true, dispersion_reduced: true)

    assert_includes @bob.user_achievements.pluck(:achievement_key), "balancer"
  end

  test "awards i_made_a_game when gift has is_game checked" do
    gift = create_gift_for(@alice, [@wish1], is_game: true)

    AchievementEvaluator.evaluate_after_gift!(gift)

    assert_includes @alice.user_achievements.pluck(:achievement_key), "i_made_a_game"
  end

  test "awards dreamer when a wish becomes locked either via gift fulfillment or after 24 hours" do
    charlie = User.create!(discord_id: "u_charlie", handle: "charlie")
    fresh_wish = Wish.create!(user: charlie, text: "A fresh unlocked wish")

    AchievementEvaluator.evaluate_dreamers!(charlie.wishes)
    assert_not_includes charlie.user_achievements.pluck(:achievement_key), "dreamer"

    # After 24 hours pass, wish is locked and awards Dreamer
    travel 25.hours do
      AchievementEvaluator.evaluate_dreamers!(charlie.wishes)
      assert_includes charlie.user_achievements.reload.pluck(:achievement_key), "dreamer"
    end

    # Or if fulfilled by a gift within 24 hours, wish is immediately locked and awards Dreamer
    dana = User.create!(discord_id: "u_dana", handle: "dana")
    fulfilled_wish = Wish.create!(user: dana, text: "Wish fulfilled right away")
    gift = create_gift_for(@alice, [fulfilled_wish])
    AchievementEvaluator.evaluate_after_gift!(gift)

    assert_includes dana.user_achievements.reload.pluck(:achievement_key), "dreamer"
  end

  private

  def create_gift_for(user, wishes, title: "Sample Gift", is_game: false)
    require "base64"
    require "stringio"
    png = Base64.decode64("iVBORw0KGgoAAAANSUhEUgAAAAEAAAABCAYAAAAfFcSJAAAADUlEQVR42mNk+M9QDwADhgGAWjR9awAAAABJRU5ErkJggg==")

    gift = Gift.new(user: user, title: title, is_game: is_game)
    gift.screenshots.attach(io: StringIO.new(png), filename: "test.png", content_type: "image/png")
    gift.save!
    wishes.each do |w|
      GiftWish.create!(gift: gift, wish: w)
    end
    gift
  end
end
