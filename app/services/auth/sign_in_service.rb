module Auth
  class SignInService
    def self.call!(provider:, uid:, handle:, avatar_url: nil)
      provider = provider.to_s
      uid = uid.to_s
      handle = handle.to_s.strip

      ActiveRecord::Base.transaction do
        identity = UserIdentity.find_by(provider: provider, uid: uid)
        if identity
          identity.update!(handle: handle, avatar_url: avatar_url)
          user = identity.user
          user.update!(avatar_url: avatar_url) if avatar_url.present? && user.avatar_url != avatar_url
          return user
        end

        if provider == "discord"
          legacy_user = User.find_by(discord_id: uid)
          if legacy_user
            legacy_user.user_identities.create!(
              provider: "discord",
              uid: uid,
              handle: handle,
              avatar_url: avatar_url
            )
            legacy_user.update!(avatar_url: avatar_url) if avatar_url.present? && legacy_user.avatar_url != avatar_url
            return legacy_user
          end
        end

        unique_handle = User.unique_handle_for(handle, fallback: "#{provider}user")
        user = User.create!(
          discord_id: (provider == "discord" ? uid : nil),
          handle: unique_handle,
          avatar_url: avatar_url,
          discord_roles_opt_in: (provider == "discord")
        )
        user.user_identities.create!(
          provider: provider,
          uid: uid,
          handle: handle,
          avatar_url: avatar_url
        )
        user
      end
    end
  end
end
