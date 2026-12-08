module CbrainOpenapiMetadata
  Sessions = {
    ["create", "post"] => {"summary" => "Create a new session",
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
                {"type" => "string", "format" => "password", "description" => "The password of the user"}},
             "required" => ["login", "password"]}}}},
     "responses" =>
      {"200" =>
        {"description" => "An object with the API token and the CBRAIN user ID",
         "content" =>
          {"application/json" => {"schema" => {"$ref" => "#/components/schemas/SessionInfo"}},
           "application/xml" => {"schema" => {"$ref" => "#/components/schemas/SessionInfo"}}}},
       "401" => {"description" => "Password authentication failed."}},
     "operationId" => "post_session"},
    ["show", "get"] => {"summary" => "Get session information",
     "tags" => ["Sessions"],
     "responses" =>
      {"200" =>
        {"description" => "An object with the API token and the CBRAIN user ID",
         "content" =>
          {"application/json" => {"schema" => {"$ref" => "#/components/schemas/SessionInfo"}},
           "application/xml" => {"schema" => {"$ref" => "#/components/schemas/SessionInfo"}}}},
       "401" => {"description" => "No session created yet."}},
     "operationId" => "get_session",
     "route" => "/session"},
    ["destroy", "delete"] => {"summary" => "Destroy the current session",
     "tags" => ["Sessions"],
     "responses" =>
      {"200" => {"description" => "Session terminated"},
       "401" => {"description" => "No session created yet."}},
     "operationId" => "delete_session"},
  }.freeze
end
