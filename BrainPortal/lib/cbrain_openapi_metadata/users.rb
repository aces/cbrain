module CbrainOpenapiMetadata
  Users = {
    ["index", "get"] => {"summary" => "List users visible to a site manager or administrator",
     "tags" => ["Users"],
     "parameters" => pagination,
     "responses" =>
      {"200" =>
        response("A list of all the users in CBRAIN.", schema: "User", formats: JSON_XML, array: true),
       "401" => response("An active session with a manager role is required")},
     "operationId" => "get_users"},
    ["create", "post"] => {"summary" => "Create a new user in CBRAIN. Only available to admins.",
     "tags" => ["Users"],
     "requestBody" =>
      request_body("UserModReq", formats: ["application/json", "multipart/form-data"], required: true, description: "An object representing a request for a new User"),
     "responses" =>
      {"200" => response("User created successfully", schema: "User", formats: JSON_XML),
       "422" =>
        {"description" => "Attributes are invalid, or user already exists",
         "content" =>
          {"application/json" => {"schema" => {"type" => "object"}},
           "application/xml" => {"schema" => {"type" => "object"}}}},
       "401" => response("No active session")},
     "operationId" => "post_users"},
    ["show", "get"] => {"summary" => "Returns information about a user",
     "tags" => ["Users"],
     "parameters" => [path_id(description: "ID of the user")],
     "responses" =>
      {"200" =>
        {"description" => "An object with the CBRAIN user information",
         "content" =>
          {"application/json" => {"schema" => {"$ref" => "#/components/schemas/UserWithPublicKey"}},
           "application/xml" => {"schema" => {"$ref" => "#/components/schemas/User"}}}},
       "404" => response("User not found with the specified ID"),
       "401" => response("No active session")},
     "operationId" => "get_users_id"},
    ["update", "patch"] => {"summary" => "Update information about a user",
     "tags" => ["Users"],
     "parameters" => [path_id(description: "ID of user to update")],
     "requestBody" =>
      request_body("UserModReq", formats: JSON_FORM_MULTIPART, required: true, description: "An object representing a request for a new User"),
     "responses" =>
      {"200" =>
        response("An object with the CBRAIN user information", schema: "User", formats: JSON_XML),
       "400" =>
        {"description" => "User does not exist",
         "content" =>
          {"application/json" => {"schema" => {"type" => "object"}},
           "application/xml" => {"schema" => {"type" => "object"}}}},
       "422" =>
        {"description" => "Attributes are invalid",
         "content" =>
          {"application/json" => {"schema" => {"type" => "object"}},
           "application/xml" => {"schema" => {"type" => "object"}}}},
       "401" => response("No active session")},
     "operationId" => "patch_users_id"},
    ["destroy", "delete"] => {"summary" => "Deletes a CBRAIN user",
     "tags" => ["Users"],
     "parameters" => [path_id(description: "ID of user to update")],
     "responses" =>
      {"200" => response("User successfully deleted"),
       "401" => response("Not authorized to delete this user."),
       "404" => response("User not found with the specified ID"),
       "409" => response("User cannot be deleted, as it has resources allocated to them.")},
     "operationId" => "delete_users_id"},
  }.freeze
end
