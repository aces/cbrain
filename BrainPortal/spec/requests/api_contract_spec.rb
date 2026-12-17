require "rails_helper"
require "securerandom"
require "yaml"
# Remove this prerequisite check once #1722 lands on dev.
unless Rails.root.join("lib/cbrain_openapi.rb").file? || Rails.root.join("public/swagger/cbrain-8.0.0-openapi.yaml").file?
  RSpec.describe File.basename(__FILE__) do
    it("requires the v8 OpenAPI generator") { skip "Waiting for aces/cbrain#1722" }
  end
  return
end
require Rails.root.join("lib/cbrain_openapi").to_s

RSpec.describe "Published CBRAIN API", type: :request do
  let(:document) { CbrainOpenapi.document }
  let(:user) { create(:normal_user) }
  let(:token) { token_for(user) }
  let(:admin_token) { token_for(create(:admin_user)) }

  def token_for(account)
    LargeSessionInfo.create!(
      session_id: SecureRandom.hex(16), active: true, user: account, data: {}
    ).session_id
  end

  def expect_response_properties(payload, properties)
    expect(payload.keys).to match_array(properties.keys)
    properties.each do |name, schema|
      value = payload.fetch(name)
      if value.nil?
        expect(schema.fetch("nullable", false)).to eq(true), "#{name} returned null"
      elsif schema.fetch("type") == "boolean"
        expect(value).to be(true).or be(false)
      else
        expect(value).to be_a({ "string" => String, "integer" => Integer }.fetch(schema.fetch("type")))
      end
    end
  end

  def model_properties(name)
    document.fetch("components").fetch("schemas").fetch(name).fetch("properties")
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

    get "/users.json", params: { cbrain_api_token: admin_token }
    expect(response).to have_http_status(:ok)
    expect(document.dig("paths", "/users", "get", "responses", "200", "content")).to have_key(response.media_type)
    expect(JSON.parse(response.body)).to be_an(Array)
  end

  it "returns the authenticated user's fields and SSH public key" do
    get "/users/#{user.id}.json", params: { cbrain_api_token: token }

    expect(response).to have_http_status(:ok)
    payload = JSON.parse(response.body)
    expect(payload).to include("id" => user.id, "login" => user.login, "account_locked" => false)
    reference = document.dig("paths", "/users/{id}", "get", "responses", "200",
                             "content", response.media_type, "schema", "$ref")
    expect(reference).to eq("#/components/schemas/UserWithPublicKey")
    extra = document.dig("components", "schemas", "UserWithPublicKey", "allOf", 1, "properties")
    expect_response_properties(payload, model_properties("User").merge(extra))
  end

  it "returns the documented fields for a project group" do
    group = create(:work_group, creator_id: user.id, user_ids: [user.id])
    get "/groups/#{group.id}.json", params: { cbrain_api_token: token }

    expect(response).to have_http_status(:ok)
    expect_response_properties(JSON.parse(response.body), model_properties("Group"))
  end

  it "returns the documented fields for an execution server" do
    bourreau = create(:bourreau, user: user, group: user.own_group)
    get "/bourreaux/#{bourreau.id}.json", params: { cbrain_api_token: token }

    expect(response).to have_http_status(:ok)
    expect_response_properties(JSON.parse(response.body), model_properties("Bourreau"))
  end

  it "returns the documented fields for a tool configuration" do
    tool_config = create(:tool_config, ncpus: 2)
    get "/tool_configs/#{tool_config.id}.json", params: { cbrain_api_token: admin_token }

    expect(response).to have_http_status(:ok)
    expect_response_properties(JSON.parse(response.body), model_properties("ToolConfig"))
  end

  it "returns the documented fields for tools" do
    tool = create(:tool, user: user, group: user.own_group)
    get "/tools.json", params: { cbrain_api_token: token }

    expect(response).to have_http_status(:ok)
    payload = JSON.parse(response.body).find { |entry| entry["id"] == tool.id }
    expect(payload).to be_present
    expect_response_properties(payload, model_properties("Tool"))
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
