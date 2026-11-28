# Ho Ho Hack!

**Ho Ho Hack** ([https://hohohack.com](https://hohohack.com)) is the web application for the annual collaborative holiday hackathon running from **December 1st through December 25th**.

Instead of a traditional 1-to-1 secret santa pairing, participants submit up to **6 atomic wishes** into a shared communal wishlist and work together like elves in Santa's workshop to create gifts (games, music, pixel art, shaders, and more) that fulfill one or many wishes.

The collective goals are:
1. **Maximize Total Gifts**: Create frequent, bite-sized gifts.
2. **Minimize Dispersion**: Keep wish fulfillment evenly distributed across the leaderboard (standard deviation approaching `0.00`).
3. **Fulfill Every Wish**: Ensure 100% of wishes on the communal board get fulfilled.

---

## Features

- **Communal Wishlist Leaderboard**: Live tracking of **Total Gifts**, **Total Gift Givers**, and **Dispersion** (standard deviation across wishes), with 25-bar GitHub uptime-style fulfillment meters, sorting filters, and wish favoriting.
- **Interactive Gift-Wrap & Gallery**: 3-column `5:4` gift cards with custom wrapping paper and ribbon color combinations. When a gift fulfills one of your wishes, it appears gift-wrapped with twinkling sparkles (`"a gift for you from @handle"`) and unwraps on click.
- **Golden Ticket Wish Creator**: Submit up to 6 wishes in a Willy Wonka-inspired Golden Ticket box with caret-tracking typing sparkles. Wishes are immutable once created (with an expandable description editable via modal) and can be deleted within 24 hours if unfulfilled.
- **Assembly-Line Gift Submission**: Industrial steel plate form supporting screenshot drag-and-drop with live wrapped/unwrapped card previews, draft saving, unified wish selection with auto-pinning, per-wish notes, and a `"Ho Ho! 👍"` Discord-style reaction counter.
- **Achievements & Discord Badge Sync**: 9 unlockable achievements (*Early Giver*, *Dreamer*, *Gift Giver*, *Gift Manufacturer*, *Game Giver*, *Joy Spreader*, *Popular Kid*, *Balancer*, *Grand Giver*) that can optionally sync to participants' profiles on the `#allegro` Discord server.

---

## Tech Stack & Architecture

- **Framework**: Ruby on Rails 8.1 (`ruby 4.0.10`)
- **Database**: SQLite3 with continuous **Litestream** replication to Google Cloud Storage (`gs://hohohack-storage/<YEAR>/db/production.sqlite3`)
- **File Storage**: Rails ActiveStorage backed by a Google Cloud Run Gen2 GCS volume mount (`gs://hohohack-storage/<YEAR>/uploads`)
- **Hosting & Edge**: Google Cloud Run (`us-central1`) behind Cloudflare DNS & CDN (`https://hohohack.com`)
- **Authentication**: Discord OAuth2 (`identify` scope)
- **Test Suite**: Minitest

See [SPEC.md](SPEC.md) for the complete specification and data schema.

---

## Local Development

### Prerequisites
- Ruby `4.0+` (or `3.3+`)
- SQLite3

### Setup
```bash
bundle install
bin/rails db:prepare
bin/rails db:seed
bin/rails server -p 3000
```

Open [http://localhost:3000](http://localhost:3000). In `development` mode, a **Dev Mode User Switcher** bar appears at the bottom of the page so you can switch between sample participants with one click without requiring Discord OAuth credentials.

### Running Tests
```bash
bin/rails test
```

---

## License

&copy; Copyright 2026 [CLUBCATT](https://clubcatt.com).
