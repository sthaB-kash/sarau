require "test_helper"

class PhoneNumberTest < ActiveSupport::TestCase
  test "normalizes the ways people type a Nepali mobile number" do
    [ "9812345678", "+977 981-234-5678", "9779812345678", "09812345678", "९८१२३४५६७८" ].each do |input|
      assert_equal "+9779812345678", PhoneNumber.normalize(input), input
    end
  end

  test "rejects landlines, short numbers and foreign numbers" do
    [ "014412345", "98123", "+919812345678", "9512345678", "", nil ].each do |input|
      assert_nil PhoneNumber.normalize(input), input.inspect
    end
  end

  test "masks a number for display" do
    assert_equal "98XXXXX678", PhoneNumber.mask("+9779812345678")
  end
end
