require "rails_helper"
require "securerandom"
require "yaml"
require Rails.root.join("lib/cbrain_openapi").to_s

RSpec.describe "Published CBRAIN API", type: :request do
  let(:document) { CbrainOpenapi.document }
  let(:user) { create(:normal_user) }
  let(:token) do
    LargeSessionInfo.create!(
      session_id: SecureRandom.hex(16), active: true, user: user, data: {}
    ).session_id
  end

  # Drive one unauthenticated request per operation in the checked-in contract.
  # The tags request suite also covers the PATCH route added by its metadata.
  CbrainOpenapi.document.fetch("paths").each do |path, methods|
    next if path == "/tags" || path == "/tags/{id}"

    methods.each_key do |verb|
      it "documents and rejects an unauthorized #{verb.upcase} #{path}" do
        request_path = path.gsub("{id}", "1") + ".json"
        public_send(verb, request_path)
        expect(response).to have_http_status(:unauthorized)
        expect(document.dig("paths", path, verb, "responses")).to have_key("401")
      end
    end
  end

  it "covers the published 7.0 operations in the v8 document" do
    legacy_path = Rails.root.join("public/swagger/cbrain-7.0.0-swagger.yaml")
    legacy = YAML.safe_load(legacy_path.read)
    expect(document.dig("info", "version")).to eq("8.0.0")
    legacy.fetch("paths").each do |path, methods|
      expect(document.fetch("paths").fetch(path)).to include(*methods.keys)
    end
  end

  %w[/tool_configs /bourreaux /data_providers /groups /userfiles /tasks /tools].each do |path|
    it "returns the authenticated collection at #{path}" do
      get "#{path}.json", params: { cbrain_api_token: token }

      expect(response).to have_http_status(:ok)
      expect(document.dig("paths", path, "get", "responses", "200", "content")).to have_key(response.media_type)
      expect(JSON.parse(response.body)).to be_an(Array)
    end
  end

  it "requires a manager role to list users" do
    get "/users.json", params: { cbrain_api_token: token }
    expect(response).to have_http_status(:unauthorized)

    admin = create(:admin_user)
    session = LargeSessionInfo.create!(
      session_id: SecureRandom.hex(16), active: true, user: admin, data: {}
    )
    get "/users.json", params: { cbrain_api_token: session.session_id }
    expect(response).to have_http_status(:ok)
    expect(document.dig("paths", "/users", "get", "responses", "200", "content")).to have_key(response.media_type)
    expect(JSON.parse(response.body)).to be_an(Array)
  end

  it "returns the authenticated user's record" do
    get "/users/#{user.id}.json", params: { cbrain_api_token: token }

    expect(response).to have_http_status(:ok)
    expect(JSON.parse(response.body)).to include(
      "id" => user.id, "login" => user.login, "account_locked" => false
    )
    expect(document.dig("components", "schemas", "User", "properties", "account_locked", "type")).to eq("boolean")
  end

  it "returns a userfile owned by the authenticated user" do
    file = create(:single_file, user: user, group: user.own_group)
    get "/userfiles/#{file.id}.json", params: { cbrain_api_token: token }

    expect(response).to have_http_status(:ok)
    expect(JSON.parse(response.body)).to include("id" => file.id, "name" => file.name)
  end

  it "creates, reads, and destroys a session using the documented token" do
    account = create(:normal_user, :encrypted_password)
    post "/session.json", params: { login: account.login, password: account.password }

    expect(response).to have_http_status(:ok)
    session_info = JSON.parse(response.body)
    expect(session_info).to include("user_id" => account.id)
    api_token = session_info.fetch("cbrain_api_token")
    expect(api_token).to be_present

    get "/session.json", params: { cbrain_api_token: api_token }
    expect(response).to have_http_status(:ok)
    expect(JSON.parse(response.body)).to include("user_id" => account.id)

    delete "/session.json", params: { cbrain_api_token: api_token }
    expect(response).to have_http_status(:ok)
    get "/session.json", params: { cbrain_api_token: api_token }
    expect(response).to have_http_status(:unauthorized)
  end
end
