require "rails_helper"
require "securerandom"
# Remove this prerequisite check once #1722 lands on dev.
unless Rails.root.join("lib/cbrain_openapi.rb").file? || Rails.root.join("public/swagger/cbrain-8.0.0-openapi.yaml").file?
  RSpec.describe File.basename(__FILE__) do
    it("requires the v8 OpenAPI generator") { skip "Waiting for aces/cbrain#1722" }
  end
  return
end
require Rails.root.join("lib/cbrain_openapi").to_s

RSpec.describe "Tags API", :type => :request do
  let(:user) { create(:normal_user) }
  let(:tag) { create(:tag, :user => user) }
  let(:other_tag) { create(:tag) }
  let(:document) { CbrainOpenapi.document }
  let(:token) do
    LargeSessionInfo.create!(
      :session_id => SecureRandom.hex(16), :active => true, :user => user, :data => {}
    ).session_id
  end

  def expect_tag_payload(payload, record)
    expect(payload.keys).to match_array(document.dig("components", "schemas", "Tag", "properties").keys)
    expect(payload).to include(
      "id" => record.id, "name" => record.name, "user_id" => record.user_id, "group_id" => record.group_id
    )
  end

  def expect_documented_status(status)
    expect(response).to have_http_status(status)
    expect(operation.fetch("responses")).to have_key(response.status.to_s)
  end

  shared_examples "a token-protected tag operation" do
    it "returns 401 without an API token" do
      public_send(verb, request_path)
      expect_documented_status(:unauthorized)
    end
  end

  describe "GET /tags" do
    let(:verb) { :get }
    let(:request_path) { tags_path(:format => :json) }
    let(:operation) { document.dig("paths", "/tags", "get") }

    include_examples "a token-protected tag operation"

    it "returns only the authenticated user's tags" do
      tag
      other_tag
      get request_path, :params => { :cbrain_api_token => token }

      expect_documented_status(:ok)
      schema = operation.dig("responses", "200", "content", response.media_type, "schema")
      expect(schema).to eq("type" => "array", "items" => { "$ref" => "#/components/schemas/Tag" })
      body = JSON.parse(response.body)
      expect(body.size).to eq(1)
      expect_tag_payload(body.first, tag)
    end
  end

  describe "GET /tags/{id}" do
    let(:verb) { :get }
    let(:request_path) { tag_path(tag, :format => :json) }
    let(:operation) { document.dig("paths", "/tags/{id}", "get") }

    include_examples "a token-protected tag operation"

    it "returns the authenticated user's tag as JSON" do
      get request_path, :params => { :cbrain_api_token => token }

      expect_documented_status(:ok)
      schema = operation.dig("responses", "200", "content", response.media_type, "schema")
      expect(schema).to eq("$ref" => "#/components/schemas/Tag")
      expect_tag_payload(JSON.parse(response.body), tag)
    end

    it "returns 404 for a tag belonging to a different user" do
      get tag_path(other_tag, :format => :json), :params => { :cbrain_api_token => token }

      expect_documented_status(:not_found)
      expect(response.media_type).to eq("application/json")
      expect(JSON.parse(response.body)).to include("model" => "Tag", "type" => "object not found")
    end
  end

  describe "POST /tags" do
    let(:verb) { :post }
    let(:request_path) { tags_path(:format => :json) }
    let(:operation) { document.dig("paths", "/tags", "post") }

    include_examples "a token-protected tag operation"

    it "creates a tag and returns its representation and location" do
      payload = { :tag => { :name => "new_tag" } }
      post tags_path(:format => :json, :cbrain_api_token => token), :params => payload, :as => :json

      expect_documented_status(:created)
      schema = operation.dig("responses", "201", "content", response.media_type, "schema")
      expect(schema).to eq("$ref" => "#/components/schemas/Tag")
      expect(operation.dig("responses", "201", "headers")).to have_key("Location")
      created = user.tags.find_by!(:name => "new_tag")
      expect(response.location).to end_with(tag_path(created))
      expect_tag_payload(JSON.parse(response.body), created)
    end

    it "returns 422 for an invalid tag name" do
      payload = { :tag => { :name => "#" } }
      post tags_path(:format => :json, :cbrain_api_token => token), :params => payload, :as => :json

      expect_documented_status(422)
      expect(JSON.parse(response.body)).to have_key("name")
      expect(user.tags).to be_empty
    end
  end

  [:patch, :put].each do |method|
    describe "#{method.upcase} /tags/{id}" do
      let(:verb) { method }
      let(:request_path) { tag_path(tag, :format => :json) }
      let(:operation) { document.dig("paths", "/tags/{id}", method.to_s) }

      include_examples "a token-protected tag operation"

      it "updates the authenticated user's tag and returns an empty response" do
        payload = { :tag => { :name => "renamed" } }
        public_send(method, tag_path(tag, :format => :json, :cbrain_api_token => token),
                    :params => payload, :as => :json)

        expect_documented_status(:ok)
        expect(response.body).to be_empty
        expect(tag.reload.name).to eq("renamed")
      end

      it "returns 422 when the update fails validation" do
        original_name = tag.name
        payload = { :tag => { :name => "#" } }
        public_send(method, tag_path(tag, :format => :json, :cbrain_api_token => token),
                    :params => payload, :as => :json)

        expect_documented_status(422)
        expect(JSON.parse(response.body)).to have_key("name")
        expect(tag.reload.name).to eq(original_name)
      end

      it "returns 404 for a tag belonging to a different user" do
        payload = { :tag => { :name => "renamed" } }
        public_send(method, tag_path(other_tag, :format => :json, :cbrain_api_token => token),
                    :params => payload, :as => :json)

        expect_documented_status(:not_found)
      end
    end
  end

  describe "DELETE /tags/{id}" do
    let(:verb) { :delete }
    let(:request_path) { tag_path(tag, :format => :json) }
    let(:operation) { document.dig("paths", "/tags/{id}", "delete") }

    include_examples "a token-protected tag operation"

    it "deletes the authenticated user's tag and returns an empty response" do
      delete request_path, :params => { :cbrain_api_token => token }

      expect_documented_status(:ok)
      expect(response.body).to be_empty
      expect(Tag.exists?(tag.id)).to eq(false)
    end

    it "returns 404 for a tag belonging to a different user" do
      delete tag_path(other_tag, :format => :json), :params => { :cbrain_api_token => token }

      expect_documented_status(:not_found)
      expect(Tag.exists?(other_tag.id)).to eq(true)
    end
  end
end
