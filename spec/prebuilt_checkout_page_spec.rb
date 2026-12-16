require_relative './spec_helper.rb'

RSpec.describe "prebuilt-checkout-page integration" do
  it "fetches the index route" do
    # Get the index html page
    response = get("/")
    expect(response).not_to be_nil
  end

  describe '/create-checkout-session' do
    it 'creates a checkout session' do
      response = RestClient.post(
        server_url("/create-checkout-session"),
        {quantity: 7},
        {max_redirects: 0}
      )
      # RestClient will follow the redirect, but we can get the first response
      # from the server from the `history`.
      redirect_response = response.history.first

      # Asserts the right HTTP status code for the redirect
      expect(redirect_response.code).to eq(303)

      # Pull's the Checkout session ID out of the Location header
      # to assert the right configuration on the created session.
      redirect_url = URI(redirect_response.headers.fetch(:location))
      expect(redirect_url.scheme).to eq("https")
      expect(redirect_url.host).to eq("checkout.stripe.com")
      session_id = redirect_url.path.split('/').last
      expect(session_id).to start_with('cs_test_')
      session = Stripe::Checkout::Session.retrieve({
        id: session_id,
        expand: ['line_items'],
      })
      expect(session.payment_method_types).to include('card')
    end
  end
end
