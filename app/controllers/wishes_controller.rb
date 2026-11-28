class WishesController < ApplicationController
  before_action :require_login!
  before_action :set_own_wish, only: [:destroy]
  before_action :require_admin_for_status!, only: [:update_status]

  def new
    @wish = Wish.new
    @my_wishes = current_user.wishes.order(created_at: :desc)
  end

  def create
    @wish = current_user.wishes.build(wish_params)
    if @wish.save
      redirect_to new_wish_path, notice: "Wish added to the communal wishlist!"
    else
      @my_wishes = current_user.wishes.order(created_at: :desc)
      render :new, status: :unprocessable_entity
    end
  end

  def update_status
    @wish = Wish.find(params[:id])
    new_status = params[:status]
    if Wish::STATUSES.include?(new_status)
      @wish.update!(status: new_status)
      redirect_back fallback_location: new_wish_path, notice: "Wish marked as #{new_status}."
    else
      redirect_back fallback_location: new_wish_path, alert: "Invalid status."
    end
  end

  def destroy
    if @wish.deletable_by_owner?
      @wish.destroy!
      redirect_back fallback_location: new_wish_path, notice: "Wish deleted."
    else
      redirect_back fallback_location: new_wish_path, alert: "Wishes can only be deleted if they have no gifts and have been up for less than 24 hours."
    end
  end

  def toggle_bookmark
    wish = Wish.find(params[:id])
    bookmark = current_user.wish_bookmarks.find_by(wish: wish)
    if bookmark
      bookmark.destroy!
      msg = "Removed wish from your saved bookmarks."
    else
      current_user.wish_bookmarks.create!(wish: wish)
      msg = "Bookmarked wish to your personal wishlist!"
    end
    redirect_back fallback_location: root_path, notice: msg
  end

  private

  def set_own_wish
    @wish = current_user.wishes.find(params[:id])
  end

  def require_admin_for_status!
    return if current_user&.is_admin?

    redirect_back fallback_location: new_wish_path, alert: "Only admins can hide or disable wishes."
  end

  def wish_params
    params.require(:wish).permit(:text)
  end
end
