class LeaderboardController < ApplicationController
  def index
    @sort_mode = params[:sort].presence || "most-fulfilled"
    base_wishes = Wish.active.includes(:user).to_a

    if @sort_mode == "favorites" && logged_in?
      favorited_ids = current_user.wish_favorites.pluck(:wish_id)
      base_wishes.select! { |w| favorited_ids.include?(w.id) }
    end

    user_totals = Wish.active.group(:user_id).sum(:fulfillments_count)

    @wishes = case @sort_mode
              when "least-fulfilled"
                base_wishes.sort_by { |w| [w.fulfillments_count, w.id] }
              when "recently-fulfilled"
                base_wishes.sort_by { |w| [-(w.last_fulfilled_at&.to_i || 0), -w.fulfillments_count, w.id] }
              when "most-fulfilled-user"
                base_wishes.sort_by { |w| [-user_totals.fetch(w.user_id, 0), w.user.handle, -w.fulfillments_count] }
              when "least-fulfilled-user"
                base_wishes.sort_by { |w| [user_totals.fetch(w.user_id, 0), w.user.handle, w.fulfillments_count] }
              else # "most-fulfilled" or "favorites"
                base_wishes.sort_by { |w| [-w.fulfillments_count, w.id] }
              end

    @total_gifts = GiftWish.joins(:wish, :gift).where(wishes: { status: "active" }, gifts: { status: "published" }).count
    @total_active_wishes = Wish.active.count
    @total_gift_givers = Gift.published.distinct.count(:user_id)
    @dispersion = Wish.dispersion

    @favorited_wish_ids = logged_in? ? current_user.wish_favorites.pluck(:wish_id).to_set : Set.new
  end

  def about
    AchievementEvaluator.evaluate_dreamers!
    achievements_by_key = UserAchievement.includes(:user).order(:awarded_at).group_by(&:achievement_key)
    @achievements = UserAchievement::DEFINITIONS.map do |defn|
      holders = (achievements_by_key[defn[:key]] || []).map { |ua| "@#{ua.user.handle}" }.uniq
      defn.merge(holders: holders)
    end
  end

  def social_banner
    banner_path = Rails.root.join("app/assets/images/social-banner.png")
    response.headers["Cache-Control"] = "public, max-age=900, s-maxage=900, must-revalidate"
    send_file banner_path, type: "image/png", disposition: "inline"
  end
end
