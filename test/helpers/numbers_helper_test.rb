require "test_helper"

class NumbersHelperTest < ActionView::TestCase
  test "groups numbers in lakhs" do
    I18n.with_locale(:en) do
      assert_equal "999", local_number(999)
      assert_equal "12,500", local_number(12_500)
      assert_equal "1,25,000", local_number(125_000)
      assert_equal "1,20,00,000", local_number(12_000_000)
    end
  end

  test "uses Devanagari digits and रु on Nepali pages" do
    I18n.with_locale(:ne) do
      assert_equal "रु १,२५,०००", npr(125_000)
    end
    I18n.with_locale(:en) do
      assert_equal "Rs 1,25,000", npr(125_000)
    end
  end

  test "formats distances" do
    I18n.with_locale(:en) do
      assert_equal "350 m", distance(347)
      assert_equal "2.4 km", distance(2_412)
    end
    I18n.with_locale(:ne) do
      assert_equal "२.४ कि.मि.", distance(2_412)
    end
  end
end
