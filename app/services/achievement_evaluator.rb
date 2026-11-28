class AchievementEvaluator
  def self.evaluate_after_gift!(gift, targeted_min_wish: false, dispersion_reduced: false)
    giver = gift.user

    # 1. Gift giver: Submitted at least one gift
    if giver.gifts.exists?
      UserAchievement.award!(giver, "gift_giver")
    end

    # 2. Early giver: First 10 people to submit an early gift
    early_giver_count = UserAchievement.where(achievement_key: "early_giver").count
    if early_giver_count < 10 && giver.gifts.exists?
      UserAchievement.award!(giver, "early_giver")
    end

    # 3. Gift Manufacturer: Submitted at least 10 gifts
    if giver.gifts.count >= 10
      UserAchievement.award!(giver, "gift_manufacturer")
    end

    # 4. Grand Giver: Created a gift that resulted in all wishes on the communal wishlist being fulfilled
    active_wishes = Wish.active
    if active_wishes.exists? && active_wishes.where(fulfillments_count: 0).none?
      UserAchievement.award!(giver, "grand_giver")
    end

    # 5. Joy spreader: Fulfilled every wish on the leaderboard at least once
    if active_wishes.exists?
      fulfilled_wish_ids = GiftWish.joins(:gift).where(gifts: { user_id: giver.id }).distinct.pluck(:wish_id)
      all_active_ids = active_wishes.pluck(:id)
      if (all_active_ids - fulfilled_wish_ids).empty?
        UserAchievement.award!(giver, "joy_spreader")
      end
    end

    # 6. Popular kid: One of your wishes has received more than 10 gifts
    gift.wishes.includes(:user).find_each do |wish|
      if wish.fulfillments_count > 10
        UserAchievement.award!(wish.user, "popular_kid")
      end
    end

    # 7. Balancer: Gift targeted a least-fulfilled wish and reduced overall dispersion
    if targeted_min_wish && dispersion_reduced
      UserAchievement.award!(giver, "balancer")
    end

    # 8. I made a game: At least one of the user's gifts is a video game or interactive experience
    if giver.gifts.where(is_game: true).exists?
      UserAchievement.award!(giver, "i_made_a_game")
    end
  end
end
