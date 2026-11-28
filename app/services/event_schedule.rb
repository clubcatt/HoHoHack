class EventSchedule
  # Default milestones in EST (UTC-05:00) for Ho Ho Hack 2026:
  # - Event Start (Gift submissions open): Dec 1, 2026 00:00:00 EST
  # - Event End (Christmas morning): Dec 25, 2026 09:00:00 EST
  # - Wish Cutoff (2 weeks before Event End): Dec 11, 2026 09:00:00 EST
  # - Wish Warning Start (3 days before Wish Cutoff): Dec 8, 2026 09:00:00 EST
  EVENT_START = Time.new(2026, 12, 1, 0, 0, 0, "-05:00").freeze
  EVENT_END = Time.new(2026, 12, 25, 9, 0, 0, "-05:00").freeze
  WISH_CUTOFF = (EVENT_END - 14.days).freeze
  WISH_WARNING_START = (WISH_CUTOFF - 3.days).freeze

  def self.banner_state(now = Time.current)
    if now < EVENT_START
      {
        phase: "pre_event",
        lead: "Gift submissions open in",
        target_time: EVENT_START,
        subtext: "Add your wishes now!"
      }
    elsif now >= WISH_WARNING_START && now < WISH_CUTOFF
      {
        phase: "wish_cutoff_warning",
        lead: "Wish submissions will be cutoff in",
        target_time: WISH_CUTOFF,
        subtext: "Get your final wishes in before then!"
      }
    elsif now < EVENT_END
      {
        phase: "active_event",
        lead: "Event ends in",
        target_time: EVENT_END,
        subtext: nil
      }
    else
      {
        phase: "ended",
        lead: "Event has ended",
        target_time: EVENT_END,
        subtext: "Merry Christmas and thank you for participating!"
      }
    end
  end

  def self.format_countdown(now = Time.current, target = banner_state(now)[:target_time])
    remaining = [(target - now).to_i, 0].max
    days = remaining / 86_400
    hours = (remaining % 86_400) / 3_600
    minutes = (remaining % 3_600) / 60
    seconds = remaining % 60

    format("%02dd %02dh %02dm %02ds", days, hours, minutes, seconds)
  end
end
