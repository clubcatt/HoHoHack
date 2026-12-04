# Ho Ho Hack 2026 — Web Application Specification

## 1. Overview & Core Concept
Ho Ho Hack is a collaborative, communal hackathon running from **December 1st through December 25th (ending Christmas morning)**. Participants submit up to **6 atomic wishes** into a shared wishlist (open until the final 2 weeks) and act as "worker elves" creating gifts (games, music, art, shaders, etc.) that fulfill one or more wishes.

Unlike traditional 1-to-1 secret santa game jams, the collective goals are:
1. **Maximize Total Gifts**: Produce lightweight, frequent gifts.
2. **Minimize Dispersion**: Keep fulfillment evenly distributed across all wishes on the leaderboard (standard deviation approaching `0.00`).
3. **Ensure 100% Wish Coverage**: Make sure every wish on the communal list gets fulfilled at least once.

---

## 2. Technology Stack & Deployment Infrastructure
- **Application Framework**: Ruby on Rails 8.1 (`ruby 4.0.10`, SQLite3, ActiveStorage, Minitest).
- **Google Cloud Project**: Dedicated `hohohack` GCP project (`projectNumber: 999524448394`, region `us-central1`).
- **Compute Hosting**: **Google Cloud Run** (`Gen2` execution environment, containerized via `Dockerfile`).
  - **Active Event Scaling**: Deployed with `--min-instances=1 --max-instances=1` during the active hackathon window (Dec 1 – Dec 25) to guarantee zero cold-start latency (~15–30 ms response times) and single-writer consistency for SQLite, and `--min-instances=0` post-event.
- **Database & File Persistence (`gs://hohohack-storage`)**:
  - Single multi-year Google Cloud Storage bucket (`gs://hohohack-storage`) partitioned by event year (`/${EVENT_YEAR}/...`, e.g., `/2026/`).
  - **Database Replication (Litestream)**: SQLite runs on the container's local filesystem (`/rails/storage/production.sqlite3`) and is continuously replicated (`sync-interval: 1s`) to `gs://hohohack-storage/2026/db/production.sqlite3` via `litestream replicate` in `bin/docker-entrypoint` (auto-restoring on container startup via `litestream restore -if-db-not-exists -if-replica-exists`).
  - **Uploaded Screenshots (Cloud Run GCS Volume Mount)**: `gs://hohohack-storage` is mounted into the container at `/mnt/gcs`, with `ACTIVE_STORAGE_ROOT=/mnt/gcs/2026/uploads` persisting all uploaded gift screenshots across container revisions.
- **Domain, DNS, & Edge CDN (`hohohack.com`)**:
  - Registered on **Namecheap**, delegated to **Cloudflare** nameservers (`asa.ns.cloudflare.com`, `mustafa.ns.cloudflare.com`).
  - Custom domain `hohohack.com` mapped directly to the Cloud Run service via `gcloud beta run domain-mappings` (`A` records `216.239.32.21 / 34.21 / 36.21 / 38.21` and `AAAA` records `2001:4860:4802:32::15 / 34::15 / 36::15 / 38::15` proxied through Cloudflare with Full SSL).
  - Cloudflare Single Redirect rule (`301`) redirects `https://www.hohohack.com/*` -> `https://hohohack.com/*`.
  - Dynamic HTML pages are served with `Cache-Control: max-age=0, private, must-revalidate` + `ETag` to prevent stale views, while fingerprinted static assets are cached for 1 year and `/social-banner.png` uses a 15-minute `s-maxage=900` TTL.
- **Social Link Preview Banner (`/social-banner.png`)**:
  - Served directly from `public/social-banner.png` (`1920x1080`, 15-minute cache TTL) with clean OpenGraph (`og:image`, `og:image:secure_url`, `og:image:type="image/png"`, `og:image:width="1920"`, `og:image:height="1080"`), Twitter (`twitter:card="summary_large_image"`), and Apple Messages (`<link rel="image_src">`, `<link rel="apple-touch-icon">`, and no `allow_browser` User-Agent blocking) compatibility.
- **Authentication & Community Integration**:
  - **Email-Free Multi-Provider OAuth2** via `/login` (zero new auth gems; stdlib `Net::HTTP` with OAuth `state` CSRF verification):
    - **Discord OAuth2** (`identify` scope): `/auth/discord` -> `/auth/discord/callback`
    - **GitHub OAuth2** (no `scope` — public profile only: numeric `id`, `login`, `avatar_url`; auto-hidden in production unless `GITHUB_CLIENT_ID` is set): `POST /auth/github` -> `/auth/github/callback`
  - **Provider Privacy & Handle Disambiguation**: A user's sign-in provider is never shown publicly (visible only to the signed-in user on `/account`). Cross-provider handle collisions are resolved on initial creation with a plain numeric suffix (e.g., `mark2`, `mark3`).
  - **Discord Role Sync** targeting the `#allegro` server (Guild ID: `993415281244393504`) with role prefix `HHH <Achievement Name>` (available for Discord-authenticated accounts; safely skipped for GitHub-only accounts).
  - Discord users can opt out of Discord badge/role syncing in Account Settings, and admins can revoke roles at any time.
- **Secrets & Environment Isolation**:
  - Local credentials reside strictly outside the Git repository, preventing accidental commits or Docker build context leakage.
  - The `test` environment (`RAILS_ENV=test`) never loads external environment files and never receives sample seed data.
  - Live Discord role mutations in `DiscordRoleSyncService` are disabled by default (`DiscordRoleSyncService.live_sync_enabled?` requires `DISCORD_SYNC_ENABLED=true`).

---

## 3. Gifts & Upload Policy ("Link-Only + Screenshots")
To keep hosting costs at ~$0.00/month and eliminate large binary bandwidth overhead:
- **External Links for Deliverables**: All game binaries, source code, audio tracks, videos, or interactive builds are hosted externally (e.g., itch.io, GitHub Releases, YouTube, SoundCloud, Shadertoy, Google Drive, or `#allegro` Discord threads) and linked via URL on the gift.
- **Screenshots Hosted on Platform**: Participants can upload 1–3 image screenshots/thumbnails (e.g., `.png`, `.jpg`, `.gif`, `.webp`, capped at ~5 MB per image) directly to the platform via ActiveStorage to visually showcase their gift.

---

## 4. Front-End Interface & Leaderboard

### Theme & Visual Style
- Clean, minimal layout without visual bloat.
- **Dark Mode by default**: Deep pine green palette (`#0b1d14` background, `#12291e` card/table surfaces).
- **Theme Switcher**: Minimal macOS-style pill toggle switch in the header with an embedded sun/moon icon inside the sliding thumb.

### Top Summary Metrics (3-Column Grid)
1. **Total Gifts** (Left): Count of all gifts fulfilled across wishes.
2. **Total Gift Givers** (Middle): Count of unique participants who have provided at least one gift.
3. **Dispersion** (Right): Standard deviation of fulfillment counts across all wishes (closer to `0.00` is better).

### Communal Wishlist Leaderboard
- **Two-Column Table**:
  - **Left Column (`WISH`)**: The wish text and the author's `@handle`.
  - **Right Column (`FULFILLMENT`)**: Header left-aligned to the left edge of the tick bars. Displays a horizontal row of narrow vertical tick bars (`6px × 22px`, GitHub status style) followed by the numeric fulfillment count.
- **Ordering / Filter Options**:
  1. *Most fulfilled wishes* (default)
  2. *Least fulfilled wishes*
  3. *Most recently fulfilled wishes* (ordered by latest gift timestamp, then fulfillment count)
  4. *Most fulfilled user (by their wishes)*
  5. *Least fulfilled user (by their wishes)*

---

## 5. Achievements & Discord Badges
Displayed in a 3-column card grid below the leaderboard. Each card shows a Font Awesome trophy icon (`fa-solid fa-trophy`), bold title, description paragraph, and the list of `@handles` who have earned it.

| Achievement Title | Criteria / Description |
| :--- | :--- |
| **Early Giver** | First 10 people to submit an early gift. |
| **Dreamer** | Submitted a wish to the communal wishlist that became locked in. |
| **Gift Giver** | Submitted at least one gift. |
| **Gift Manufacturer** | Submitted at least 10 gifts. |
| **Game Giver** | Created a gift that is a video game or interactive experience. |
| **Joy Spreader** | Fulfilled every wish on the leaderboard at least once. |
| **Popular Kid** | One of your wishes has received more than 10 gifts. |
| **Balancer** | Your gift maximally reduced the dispersion. |
| **Grand Giver** | Created a gift that resulted in all wishes on the communal wishlist being fulfilled. |

---

## 6. Application Views & Page Map

### 6.1 Communal Wishlist (`GET /`) — Homepage
- **Header & Navigation**: Links to *Communal Wishlist*, *Wishes & Gifts*, *Submit Wishes*, *Submit a Gift*, *Account / Login with Discord*, plus the dark/light pill switch.
- **Top Metrics Grid**: *Total Gifts*, *Total Gift Givers*, and *Dispersion*.
- **Wishlist Table**:
  - Ordering dropdown (*Most fulfilled*, *Least fulfilled*, *Most recently fulfilled*, *Most fulfilled user*, *Least fulfilled user*, plus a filter for *"Bookmarked / My Saved Wishes"*).
  - **Bookmark / Favorite Action**: Logged-in users can click a subtle bookmark/star toggle next to any wish to add it to their personal **"To-Make / Saved Wishes"** list for when they are ready to create a gift.
  - Clicking a wish jumps to (or filters) the *Wishes & Gifts* view showing all gifts that fulfilled that wish.
- **Achievements Grid**: 3-column trophy cards at the bottom.

### 6.2 Wishes & Gifts Gallery (`GET /gifts`)
- Visual feed / gallery of all submitted gifts alongside the wishes they fulfilled.
- **Each Gift Card Displays**:
  - Thumbnail screenshot(s) (click to view full size), gift title, creator `@handle`, and timestamp.
  - Optional external link button (itch.io, GitHub, YouTube, SoundCloud, etc.) and general gift notes.
  - **Fulfilled Wishes Breakdown**: List of the tagged wishes this gift fulfilled, plus any specific per-wish notes the creator wrote showing *how* they incorporated that wish.
  - **Discord-Style Reaction Pill**: A `"Ho Ho! 👍 14"` reaction button styled like a Discord message reaction pill (rounded border, subtle active highlight when the current user has clicked it, live counter).
- **Filtering**: Filter gifts by a specific wish, by creator `@handle`, or sort by newest / most `"Ho Ho! 👍"` reactions.

### 6.3 My Wishes (`GET /wishes/new`, `POST /wishes`, `DELETE /wishes/:id`)
- **Hard Cap of 6 Wishes per Participant**:
  - When a participant has fewer than 6 wishes, displays the centered `2/3`-width **Golden Ticket** wish creation box (*Grenze Gotisch* header & button, auto-expanding *Tangerine* script input with typing sparkles, and italic notice *"Wishes cannot be modified after submission."*).
  - Once a participant reaches 6 wishes, the Golden Ticket form is replaced by an empty state container (thick dotted light outline, no background fill, centered text: `"You have submitted your maximum 6 wishes."`).
- **User's Submitted Wishes List & Deletion Rules**:
  - Below the box, displays the user's submitted wishes and their gift fulfillment counts.
  - **Deletion Policy**: A participant can delete one of their wishes (allowing them to create a replacement wish) **only if**:
    1. There are currently **0 gifts** fulfilling that wish (`fulfillments_count == 0`), AND
    2. The wish has been posted for **less than 24 hours** (`created_at > 24.hours.ago`).
  - **Hide / Disable**: Restricted strictly to admins (`is_admin == true`).

### 6.4 Submit a Gift (`GET /gifts/new`, `POST /gifts`, `GET /gifts/:id/edit`, `PATCH /gifts/:id`)
- Unlike wishes, **Gifts can be edited at any time** by their creator.
- **Gift Details**:
  - Title, general notes/description, optional `external_url`, and 1–3 screenshot image uploads.
- **Interactive Wish Selector**:
  - Searchable, filterable list of all active communal wishes.
  - Quick-filter tabs right inside the picker:
    - *All Wishes*
    - *Bookmarked / My Saved Wishes* (from the user's favorites!)
    - *Least Fulfilled (Needs Love)*
    - *By Author (`@handle`)*
  - When a user checks/selects a wish to include in their gift, an optional inline note field expands beneath that selected wish (*"How did you incorporate this wish? (optional)"*).

### 6.5 Account & Settings (`GET /account`)
- **Profile Overview**: Discord avatar, `@handle`, earned achievements, and stats (gifts created, wishes submitted, total `"Ho Ho! 👍"` reactions received).
- **Discord Settings**:
  - Toggle switch: *"Sync earned achievement badges/roles to my #allegro Discord profile"* (opt-in / opt-out, immediately adds or removes roles via Discord API).
- **My Bookmarked Wishes**: Quick view of wishes the user starred/favorited to work on next, with a 1-click *"Create Gift for Selected"* shortcut.
- **My Wishes & My Gifts Management**:
  - Manage own wishes (hide/disable/delete).
  - Manage own gifts (link to edit gift title, URL, screenshots, or tagged wishes).

---

## 7. Core Data Schema

### `users`
- `id` (PK)
- `discord_id` (string, nullable, unique, indexed — populated for Discord-authenticated accounts)
- `handle` (string)
- `avatar_url` (string)
- `discord_roles_opt_in` (boolean, default: `true` for Discord accounts, `false` for non-Discord accounts)
- `is_admin` (boolean, default: `false`)
- `created_at`, `updated_at`

### `user_identities`
- `id` (PK)
- `user_id` (FK -> `users.id`)
- `provider` (string: `"discord"`, `"github"`)
- `uid` (string — immutable provider user ID)
- `handle` (string — provider username paired with the login method)
- `avatar_url` (string, nullable)
- `created_at`, `updated_at`
- *(Unique indexes on `[provider, uid]` and `[user_id, provider]`)*

### `wishes`
- `id` (PK)
- `user_id` (FK -> `users.id`)
- `text` (string / text — immutable after creation)
- `description` (text, nullable — editable after creation to provide additional details)
- `status` (string / enum: `active`, `hidden`, `disabled`, default: `active`)
- `fulfillments_count` (integer counter cache, default: `0`)
- `last_fulfilled_at` (datetime, nullable)
- `created_at`, `updated_at`

### `wish_favorites` (User's Favorite Wishes to Work On)
- `id` (PK)
- `user_id` (FK -> `users.id`)
- `wish_id` (FK -> `wishes.id`)
- `created_at`
- *(Unique index on `[user_id, wish_id]`)*

### `gifts` (Editable by Creator)
- `id` (PK)
- `user_id` (FK -> `users.id`)
- `title` (string)
- `external_url` (string, nullable — optional if a screenshot or notes already represent the gift, e.g., visual art)
- `notes` (text, nullable)
- `is_game` (boolean, default: `false` — checked when the gift is a video game or interactive experience)
- `likes_count` (integer counter cache for `"Ho Ho! 👍"`, default: `0`)
- `screenshots` (ActiveStorage attachment: 1–3 images, max 5 MB each)
- `created_at`, `updated_at`

### `gift_wishes` (Join Table)
- `id` (PK)
- `gift_id` (FK -> `gifts.id`)
- `wish_id` (FK -> `wishes.id`)
- `notes` (text, nullable — specific note on how this wish was fulfilled in the gift)
- `created_at`

### `gift_likes` (`"Ho Ho! 👍"` Reactions)
- `id` (PK)
- `gift_id` (FK -> `gifts.id`)
- `user_id` (FK -> `users.id`)
- `created_at`
- *(Unique index on `[gift_id, user_id]`)*

### `user_achievements`
- `id` (PK)
- `user_id` (FK -> `users.id`)
- `achievement_key` (string, e.g., `early_giver`, `grand_giver`, `gift_giver`, `gift_manufacturer`, `joy_spreader`, `popular_kid`, `balancer`)
- `discord_role_synced` (boolean, default: `false`)
- `awarded_at` (datetime)
