require 'rails_helper'

RSpec.describe ActRecLog do
  describe "#addlog" do
    {
      ""                        => "\n",
      "one\n\n"                 => "one\n",
      "one \t\r\n  \n  two"     => "one\n  two\n",
      "\n  one\n  "             => "\n  one\n  \n",
      "one  two\t"              => "one  two\t\n"
    }.each do |input, expected|
      it "normalizes #{input.inspect} without changing the original" do
        record = User.new
        record.addlog(input.freeze)
        expect(record.getlog).to end_with("] " + expected)
      end
    end

    it "preserves a long run of spaces within a line" do
      record = User.new
      message = "one" + (" " * 20_000) + "two"
      record.addlog(message)
      expect(record.getlog).to end_with(message + "\n")
    end
  end
end
