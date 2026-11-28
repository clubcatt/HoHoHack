class UserAchievement < ApplicationRecord
  DEFINITIONS = [
    {
      key: "early_giver",
      name: "Early giver",
      description: "First 10 people to submit an early gift."
    },
    {
      key: "grand_giver",
      name: "Grand Giver",
      description: "Created a gift that resulted in all wishes on the communal wishlist being fulfilled."
    },
    {
      key: "gift_giver",
      name: "Gift giver",
      description: "Submitted at least one gift."
    },
    {
      key: "gift_manufacturer",
      name: "Gift Manufacturer",
      description: "Submitted at least 10 gifts."
    },
    {
      key: "joy_spreader",
      name: "Joy spreader",
      description: "Fulfilled every wish on the leaderboard at least once."
    },
    {
      key: "popular_kid",
      name: "Popular kid",
      description: "One of your wishes has received more than 10 gifts."
    },
    {
      key: "balancer",
      name: "Balancer",
      description: "Your gift maximally reduced the dispersion."
    },
    {
      key: "i_made_a_game",
      name: "I made a game",
      description: "Created a gift that is a video game or interactive experience."
    }
  ].freeze

  VALID_KEYS = DEFINITIONS.map { |d| d[:key] }.freeze

  belongs_to :user

  validates :achievement_key, inclusion: { in: VALID_KEYS }, uniqueness: { scope: :user_id }

  def self.award!(user, key)
    find_or_create_by!(user: user, achievement_key: key) do |ua|
      ua.awarded_at = Time.current
    end
  end
end
