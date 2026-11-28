class AccountsController < ApplicationController
  before_action :require_login!

  def show
    @user = current_user
    AchievementEvaluator.evaluate_dreamers!(@user.wishes)
    @my_wishes = @user.wishes.order(created_at: :desc)
    @my_gifts = @user.gifts.includes(gift_wishes: :wish).order(created_at: :desc)
    @favorited_wishes = @user.favorited_wishes.includes(:user).order(fulfillments_count: :asc)
    @earned_keys = @user.user_achievements.pluck(:achievement_key).to_set
    @total_likes_received = @user.gifts.sum(:likes_count)
  end

  def update
    @user = current_user
    if @user.update(account_params)
      DiscordRoleSyncService.sync_user!(@user)
      redirect_to account_path, notice: "Account preferences updated."
    else
      redirect_to account_path, alert: "Could not update preferences."
    end
  end

  private

  def account_params
    params.require(:user).permit(:discord_roles_opt_in)
  end
end
