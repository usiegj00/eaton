# frozen_string_literal: true

RSpec.describe Eaton::Power do
  # A bare double of the surface Power leans on, so these stay unit tests.
  let(:client) do
    Class.new do
      include Eaton::Power

      attr_reader :get_calls, :post_calls

      def initialize(payload = {})
        @payload = payload
        @get_calls = []
        @post_calls = []
      end

      def get(path)
        @get_calls << path
        @payload
      end

      def post(path, data = {})
        @post_calls << [path, data]
        ""
      end
    end
  end

  # Trimmed from a live GET of /powerDistributions/1/outlets/1 on a Rack PDU G4.
  def outlet(switchable: true)
    {
      "id" => "1",
      "settings" => { "rebootPeriod" => 10 },
      "status" => { "switchedOn" => true, "delayBeforeSwitchOff" => -1, "delayBeforeSwitchOn" => -1 },
      "specifications" => { "switchable" => switchable }
    }
  end

  describe "#outlet_state" do
    it "reads the switch state of one outlet" do
      pdu = client.new(outlet)

      expect(pdu.outlet_state(1)).to eq(id: "1", switched_on: true, switchable: true, reboot_period: 10)
      expect(pdu.get_calls).to eq(["/powerDistributions/1/outlets/1"])
    end

    it "refuses an id that is not a number, so it cannot reach another path" do
      expect { client.new(outlet).outlet_state("1/../2") }.to raise_error(ArgumentError)
    end
  end

  {
    outlet_switch_on: "switchOn",
    outlet_switch_off: "switchOff",
    outlet_reboot: "reboot"
  }.each do |method, action|
    describe "##{method}" do
      it "posts the #{action} action of the outlet" do
        pdu = client.new(outlet)
        pdu.public_send(method, "7")

        expect(pdu.post_calls).to eq([["/powerDistributions/1/outlets/7/actions/#{action}", {}]])
      end

      [false, nil].each do |switchable|
        it "refuses when the outlet reports switchable: #{switchable.inspect}" do
          pdu = client.new(outlet(switchable: switchable))

          expect { pdu.public_send(method, 7) }.to raise_error(ArgumentError, /not switchable/)
          expect(pdu.post_calls).to be_empty
        end
      end
    end
  end
end
