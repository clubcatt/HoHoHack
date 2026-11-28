require "test_helper"

class EventScheduleTest < ActionDispatch::IntegrationTest
  test "pre-event banner shows 'Gift submissions open in' and 'Add your wishes now!'" do
    travel_to Time.new(2026, 11, 29, 12, 0, 0, "-05:00") do
      state = EventSchedule.banner_state
      assert_equal "pre_event", state[:phase]
      assert_equal "Gift submissions open in", state[:lead]
      assert_equal "Add your wishes now!", state[:subtext]
      assert_equal "01d 12h 00m 00s", EventSchedule.format_countdown

      get root_path
      assert_response :success
      assert_select "#countdown-lead", "Gift submissions open in"
      assert_select "#countdown-clock", "01d 12h 00m 00s"
      assert_select "#countdown-subtext", "Add your wishes now!"
    end
  end

  test "active event banner (before 3-day wish cutoff warning) shows 'Event ends in'" do
    travel_to Time.new(2026, 12, 3, 9, 0, 0, "-05:00") do
      state = EventSchedule.banner_state
      assert_equal "active_event", state[:phase]
      assert_equal "Event ends in", state[:lead]
      assert_nil state[:subtext]
      assert_equal "22d 00h 00m 00s", EventSchedule.format_countdown

      get root_path
      assert_response :success
      assert_select "#countdown-lead", "Event ends in"
      assert_select "#countdown-clock", "22d 00h 00m 00s"
      assert_select "#countdown-subtext", ""
    end
  end

  test "3 days before the 2-week wish cutoff shows 'Wish submissions will be cutoff in' and 'Get your final wishes in before then!'" do
    travel_to Time.new(2026, 12, 9, 9, 0, 0, "-05:00") do
      state = EventSchedule.banner_state
      assert_equal "wish_cutoff_warning", state[:phase]
      assert_equal "Wish submissions will be cutoff in", state[:lead]
      assert_equal "Get your final wishes in before then!", state[:subtext]
      assert_equal "02d 00h 00m 00s", EventSchedule.format_countdown

      get root_path
      assert_response :success
      assert_select "#countdown-lead", "Wish submissions will be cutoff in"
      assert_select "#countdown-clock", "02d 00h 00m 00s"
      assert_select "#countdown-subtext", "Get your final wishes in before then!"
    end
  end

  test "after wish cutoff (final 2 weeks of event) banner returns to 'Event ends in'" do
    travel_to Time.new(2026, 12, 15, 9, 0, 0, "-05:00") do
      state = EventSchedule.banner_state
      assert_equal "active_event", state[:phase]
      assert_equal "Event ends in", state[:lead]
      assert_nil state[:subtext]
      assert_equal "10d 00h 00m 00s", EventSchedule.format_countdown

      get root_path
      assert_response :success
      assert_select "#countdown-lead", "Event ends in"
      assert_select "#countdown-clock", "10d 00h 00m 00s"
      assert_select "#countdown-subtext", ""
    end
  end
end
