require_relative './spec_helper.rb'

RSpec.describe "payment-element integration" do
  it "fetches the index route" do
    # Get the index html page
    response = get("/")
    expect(response).not_to be_nil
  end

  it "served config as expected" do
    resp = get_json("/config")
    expect(resp).to have_key("publishableKey")
    expect(resp['publishableKey']).to start_with("pk_test")
  end

  describe '/create-payment-intent' do
    it "Creates a payment intent" do
      resp = get_json('/create-payment-intent')
      expect(resp).to have_key('clientSecret')
      pi_id = resp['clientSecret'].split('_secret').first
      payment_intent = Stripe::PaymentIntent.retrieve(pi_id)
      expect(payment_intent.payment_method_types.length).to be > 0
    end
  end
end

# Other server implementations run this file too. Opt in by configuration.
RSpec.configure do |config|
  config.filter_run_excluding(:node_webhook) unless config.inclusion_filter[:node_webhook]
end

RSpec.describe 'Node Payment Element webhook' do
  let(:body) { JSON.pretty_generate(type: 'payment_intent.succeeded', data: {object: {}}) }

  def deliver(payload, signature = nil)
    headers = {content_type: :json}
    headers['Stripe-Signature'] = signature if signature
    RestClient.post(server_url('/webhook'), payload, headers) { |response| response.code }
  end

  context 'without a signing secret', node_webhook: :unconfigured do
    it 'rejects the event' do
      expect(deliver(body)).to eq(400)
    end
  end

  context 'with a signing secret', node_webhook: :configured do
    let(:signature) do
      timestamp = Time.now
      signer = Stripe::Webhook::Signature
      digest = signer.compute_signature(timestamp, body, ENV.fetch('STRIPE_WEBHOOK_SECRET'))
      signer.generate_header(timestamp, digest)
    end

    it 'rejects missing and invalid signatures' do
      expect(deliver(body)).to eq(400)
      expect(deliver(body, 'invalid')).to eq(400)
    end

    it 'rejects a change to the signed bytes' do
      expect(deliver(body + "\n", signature)).to eq(400)
    end

    it 'accepts the original signed bytes' do
      expect(deliver(body, signature)).to eq(200)
    end
  end
end
