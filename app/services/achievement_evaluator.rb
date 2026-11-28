class AchievementEvaluator
  def self.evaluate_after_gift!(gift, targeted_min_wish: false, dispersion_reduced: false)
    return if gift.draft?

    giver = gift.user
    published_gifts = giver.gifts.published

    # 1. Gift Giver: Submitted at least one gift
    if published_gifts.exists?
      UserAchievement.award!(giver, "gift_giver")
    end

    # 2. Early Giver: First 32 people to submit an early gift
    early_giver_count = UserAchievement.where(achievement_key: "early_giver").count
    if early_giver_count < 32 && published_gifts.exists?
      UserAchievement.award!(giver, "early_giver")
    end

    # 3. Gift Manufacturer: Submitted at least 10 gifts
    if published_gifts.count >= 10
      UserAchievement.award!(giver, "gift_manufacturer")
    end

    # 4. Grand Giver: Created a gift that resulted in all wishes on the communal wishlist being fulfilled
    active_wishes = Wish.active
    if active_wishes.exists? && active_wishes.where(fulfillments_count: 0).none?
      UserAchievement.award!(giver, "grand_giver")
    end

    # 5. Joy Spreader: Fulfilled every wish on the leaderboard at least once
    if active_wishes.exists?
      fulfilled_wish_ids = GiftWish.joins(:gift).where(gifts: { user_id: giver.id, status: "published" }).distinct.pluck(:wish_id)
      all_active_ids = active_wishes.pluck(:id)
      if (all_active_ids - fulfilled_wish_ids).empty?
        UserAchievement.award!(giver, "joy_spreader")
      end
    end

    # 6. Popular Kid: One of your wishes has received more than 10 gifts
    gift.wishes.includes(:user).find_each do |wish|
      if wish.fulfillments_count > 10
        UserAchievement.award!(wish.user, "popular_kid")
      end
    end

    # 7. Balancer: Gift targeted a least-fulfilled wish and reduced overall dispersion
    if targeted_min_wish && dispersion_reduced
      UserAchievement.award!(giver, "balancer")
    end

    # 8. Game Giver: At least one of the user's published gifts is a video game or interactive experience
    if published_gifts.where(is_game: true).exists?
      UserAchievement.award!(giver, "i_made_a_game")
    end

    # 9. Dreamer: Wish author gets Dreamer when their wish gets locked in (either via gift fulfillment or after 24 hours)
    evaluate_dreamers!
  end

  def self.evaluate_dreamers!(scope = Wish.includes(:user))
    scope.find_each do |wish|
      next if wish.deletable_by_owner?

      UserAchievement.award!(wish.user, "dreamer")
    end
  end
end
