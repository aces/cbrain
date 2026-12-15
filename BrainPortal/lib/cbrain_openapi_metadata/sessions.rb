module CbrainOpenapiMetadata
  SESSION_TOKEN_USAGE = <<~'MARKDOWN'.strip.freeze
    ### Use the session token

    Save the `cbrain_api_token` returned in the JSON response to `POST /session.json`
    as `CBRAIN_API_TOKEN`. Send it with each authenticated request. For example,
    list tags over HTTPS using Rails HTTP token authentication:

    ```sh
    curl -H "Authorization: Token token=\"$CBRAIN_API_TOKEN\"" \
      'https://portal.example.org/tags.json'
    ```

    Clients configured for the OpenAPI query parameter can send the same token
    as `cbrain_api_token`:

    ```sh
    curl --get --data-urlencode "cbrain_api_token=$CBRAIN_API_TOKEN" \
      'https://portal.example.org/tags.json'
    ```

    Treat the token like a password. Prefer the header in manual requests to
    keep the token out of URLs.
  MARKDOWN

  Sessions = {
    ["create", "post"] => {"summary" => "Create a new session",
     "description" => SESSION_TOKEN_USAGE,
     "security" => [],
     "tags" => ["Sessions"],
     "requestBody" =>
      {"required" => true,
       "content" =>
        {"application/x-www-form-urlencoded" =>
          {"schema" =>
            {"type" => "object",
             "properties" =>
              {"login" =>
                {"type" => "string", "description" => "The username of the user trying to connect."},
               "password" =>
                {"type" => "string",
                 "format" => "password",
                 "description" => "The password of the user"}},
             "required" => ["login", "password"]}}}},
     "responses" =>
      {"200" =>
        response("An object with the API token and the CBRAIN user ID", schema: "SessionInfo", formats: JSON_XML),
       "401" => response("Password authentication failed.")},
     "operationId" => "post_session"},
    ["show", "get"] => {"summary" => "Get session information",
     "tags" => ["Sessions"],
     "responses" =>
      {"200" =>
        response("An object with the API token and the CBRAIN user ID", schema: "SessionInfo", formats: JSON_XML),
       "401" => response("No session created yet.")},
     "operationId" => "get_session",
     "route" => "/session"},
    ["destroy", "delete"] => {"summary" => "Destroy the current session",
     "tags" => ["Sessions"],
     "responses" =>
      {"200" => response("Session terminated"), "401" => response("No session created yet.")},
     "operationId" => "delete_session"},
  }.freeze
end
