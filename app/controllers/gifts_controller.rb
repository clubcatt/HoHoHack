class GiftsController < ApplicationController
  before_action :require_login!, except: [:index, :show]
  before_action :set_own_gift, only: [:edit, :update, :destroy]

  def index
    scope = Gift.includes(:user, :gift_likes, gift_wishes: { wish: :user }, screenshots_attachments: :blob)
    @sort = params[:sort].presence || "newest"

    if @sort == "my-gifts" && logged_in?
      scope = scope.where(user_id: current_user.id)
    else
      scope = scope.published
    end

    if params[:wish_id].present?
      @filtered_wish = Wish.find_by(id: params[:wish_id])
      scope = scope.joins(:gift_wishes).where(gift_wishes: { wish_id: params[:wish_id] }).distinct
    end

    if params[:user].present?
      scope = scope.joins(:user).where(users: { handle: params[:user] })
    end

    @gifts = case @sort
             when "popular"
               scope.order(likes_count: :desc, created_at: :desc)
             else
               scope.order(created_at: :desc)
             end

    @liked_gift_ids = logged_in? ? current_user.gift_likes.pluck(:gift_id).to_set : Set.new
  end

  def show
    @gift = Gift.includes(:user, gift_wishes: { wish: :user }, screenshots_attachments: :blob).find(params[:id])
    if @gift.draft? && (!logged_in? || @gift.user_id != current_user.id)
      redirect_to gifts_path, alert: "That gift is currently a draft."
      return
    end
    @is_liked = logged_in? && current_user.gift_likes.exists?(gift_id: @gift.id)
  end

  def new
    @gift = Gift.new
    @preselected_wish_ids = Array(params[:wish_ids]).map(&:to_i).to_set
    load_selectable_wishes
  end

  def create
    @gift = current_user.gifts.build(gift_params)
    @gift.status = params[:commit_action] == "draft" ? "draft" : "published"
    selected_ids = Array(params[:wish_ids]).map(&:to_i).uniq
    wish_notes = params[:wish_notes] || {}

    if @gift.published? && selected_ids.empty?
      @gift.errors.add(:base, "Please select at least one wish that this gift fulfills.")
      @preselected_wish_ids = Set.new
      load_selectable_wishes
      render :new, status: :unprocessable_entity
      return
    end

    min_count_before = Wish.active.minimum(:fulfillments_count) || 0
    min_wish_ids_before = Wish.active.where(fulfillments_count: min_count_before).pluck(:id)
    dispersion_before = Wish.dispersion

    if @gift.save
      selected_ids.each do |wid|
        wish = Wish.find_by(id: wid)
        next unless wish

        GiftWish.create!(
          gift: @gift,
          wish: wish,
          notes: wish_notes[wid.to_s].presence
        )
      end

      if @gift.published?
        dispersion_after = Wish.dispersion
        targeted_min = (selected_ids & min_wish_ids_before).any?
        dispersion_reduced = dispersion_after < dispersion_before || (dispersion_after == 0.0 && targeted_min)

        AchievementEvaluator.evaluate_after_gift!(
          @gift,
          targeted_min_wish: targeted_min,
          dispersion_reduced: dispersion_reduced
        )
        DiscordRoleSyncService.sync_user!(current_user)
        redirect_to gift_path(@gift), notice: "Gift submitted! Thank you for spreading holiday cheer."
      else
        redirect_to gift_path(@gift), notice: "Gift saved as a draft."
      end
    else
      @preselected_wish_ids = selected_ids.to_set
      load_selectable_wishes
      render :new, status: :unprocessable_entity
    end
  end

  def edit
    @preselected_wish_ids = @gift.gift_wishes.pluck(:wish_id).to_set
    @existing_wish_notes = @gift.gift_wishes.each_with_object({}) { |gw, h| h[gw.wish_id] = gw.notes }
    load_selectable_wishes
  end

  def update
    target_status = params[:commit_action] == "draft" ? "draft" : "published"
    selected_ids = Array(params[:wish_ids]).map(&:to_i).uniq
    wish_notes = params[:wish_notes] || {}

    if target_status == "published" && selected_ids.empty?
      @gift.errors.add(:base, "Please select at least one wish that this gift fulfills.")
      @preselected_wish_ids = Set.new
      @existing_wish_notes = {}
      load_selectable_wishes
      render :edit, status: :unprocessable_entity
      return
    end

    @gift.assign_attributes(gift_params)
    @gift.status = target_status

    if @gift.save
      @gift.gift_wishes.where.not(wish_id: selected_ids).destroy_all
      selected_ids.each do |wid|
        gw = @gift.gift_wishes.find_or_initialize_by(wish_id: wid)
        gw.notes = wish_notes[wid.to_s].presence
        gw.save!
      end
      @gift.wishes.reload.find_each(&:recalculate_fulfillments!)

      if @gift.published?
        AchievementEvaluator.evaluate_after_gift!(@gift)
        DiscordRoleSyncService.sync_user!(current_user)
        redirect_to gift_path(@gift), notice: "Gift published and updated!"
      else
        redirect_to gift_path(@gift), notice: "Draft updated!"
      end
    else
      @preselected_wish_ids = selected_ids.to_set
      @existing_wish_notes = wish_notes.transform_keys(&:to_i)
      load_selectable_wishes
      render :edit, status: :unprocessable_entity
    end
  end

  def destroy
    wishes = @gift.wishes.to_a
    @gift.destroy!
    wishes.each(&:recalculate_fulfillments!)
    redirect_back fallback_location: gifts_path, notice: "Gift deleted."
  end

  def toggle_like
    gift = Gift.find(params[:id])
    existing = current_user.gift_likes.find_by(gift: gift)
    if existing
      existing.destroy!
    else
      current_user.gift_likes.create!(gift: gift)
    end
    redirect_back fallback_location: gifts_path
  end

  private

  def set_own_gift
    @gift = current_user.gifts.find(params[:id])
  end

  def load_selectable_wishes
    @wishes = Wish.active.includes(:user).order(fulfillments_count: :asc, id: :asc)
    @favorited_wish_ids = current_user.wish_favorites.pluck(:wish_id).to_set
    @min_fulfillment = @wishes.minimum(:fulfillments_count) || 0
  end

  def gift_params
    permitted = params.require(:gift).permit(:title, :external_url, :notes, :is_game, :wrap_color, :ribbon_color, :primary_screenshot_index, screenshots: [])
    permitted.delete(:screenshots) if permitted[:screenshots].blank? || permitted[:screenshots].all?(&:blank?)
    permitted
  end
end
