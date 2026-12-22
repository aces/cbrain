require "rails_helper"

RSpec.describe "Session authentication", type: :request do
  it "returns 401 when credentials are rejected" do
    allow(Kernel).to receive(:sleep)
    post "/session.json", params: { login: "unknown-user", password: "invalid" }
    expect(response).to have_http_status(:unauthorized)
  end

  %w[json xml].each do |format|
    it "returns 401 for reading or deleting a session without a token (#{format})" do
      get "/session.#{format}"
      expect(response).to have_http_status(:unauthorized)
      expect(response.body).to be_empty

      delete "/session.#{format}"
      expect(response).to have_http_status(:unauthorized)
      expect(response.body).to be_empty
    end
  end

  it "creates, reads, and deletes a session using both token transports" do
    user = create(:normal_user, :encrypted_password)
    post "/session.json", params: { login: user.login, password: user.password }
    expect(response).to have_http_status(:ok)
    session_info = JSON.parse(response.body)
    expect(session_info.fetch("user_id")).to eq(user.id)
    token = session_info.fetch("cbrain_api_token")
    expect(token).to be_present
    headers = { "Authorization" => %(Token token="#{token}") }

    get "/session.json", headers: headers
    expect(response).to have_http_status(:ok)
    expect(JSON.parse(response.body)).to eq(session_info)

    delete "/session.json", params: { cbrain_api_token: token }
    expect(response).to have_http_status(:ok)
    expect(response.body).to be_empty

    get "/session.json", headers: headers
    expect(response).to have_http_status(:unauthorized)
  end
end
