module CbrainOpenapiMetadata
  Users = {
    ["index", "get"] => {"summary" => "List users visible to a site manager or administrator",
     "tags" => ["Users"],
     "parameters" =>
      [{"name" => "page",
        "in" => "query",
        "description" => "Page number when paginating. See also the per_page parameter",
        "required" => false,
        "schema" => {"type" => "integer"}},
       {"name" => "per_page",
        "in" => "query",
        "description" => "Size of each page when paginating. See also the page parameter",
        "required" => false,
        "schema" => {"type" => "integer"}}],
     "responses" =>
      {"200" =>
        {"description" => "A list of all the users in CBRAIN.",
         "content" =>
          {"application/json" =>
            {"schema" => {"type" => "array", "items" => {"$ref" => "#/components/schemas/User"}}},
           "application/xml" =>
            {"schema" => {"type" => "array", "items" => {"$ref" => "#/components/schemas/User"}}}}},
       "401" => {"description" => "An active session with a manager role is required"}},
     "operationId" => "get_users"},
    ["create", "post"] => {"summary" => "Create a new user in CBRAIN. Only available to admins.",
     "tags" => ["Users"],
     "requestBody" =>
      {"required" => true,
       "content" =>
        {"application/json" => {"schema" => {"$ref" => "#/components/schemas/UserModReq"}},
         "multipart/form-data" => {"schema" => {"$ref" => "#/components/schemas/UserModReq"}}},
       "description" => "An object representing a request for a new User"},
     "responses" =>
      {"200" =>
        {"description" => "User created successfully",
         "content" =>
          {"application/json" => {"schema" => {"$ref" => "#/components/schemas/User"}},
           "application/xml" => {"schema" => {"$ref" => "#/components/schemas/User"}}}},
       "422" =>
        {"description" => "Attributes are invalid, or user already exists",
         "content" =>
          {"application/json" => {"schema" => {"type" => "object"}},
           "application/xml" => {"schema" => {"type" => "object"}}}},
       "401" => {"description" => "No active session"}},
     "operationId" => "post_users"},
    ["show", "get"] => {"summary" => "Returns information about a user",
     "tags" => ["Users"],
     "parameters" =>
      [{"name" => "id",
        "in" => "path",
        "description" => "ID of the user",
        "required" => true,
        "schema" => {"type" => "integer"}}],
     "responses" =>
      {"200" =>
        {"description" => "An object with the CBRAIN user information",
         "content" =>
          {"application/json" => {"schema" => {"$ref" => "#/components/schemas/UserWithPublicKey"}},
           "application/xml" => {"schema" => {"$ref" => "#/components/schemas/User"}}}},
       "404" => {"description" => "User not found with the specified ID"},
       "401" => {"description" => "No active session"}},
     "operationId" => "get_users_id"},
    ["update", "patch"] => {"summary" => "Update information about a user",
     "tags" => ["Users"],
     "parameters" =>
      [{"name" => "id",
        "in" => "path",
        "description" => "ID of user to update",
        "required" => true,
        "schema" => {"type" => "integer"}}],
     "requestBody" =>
      {"required" => true,
       "content" =>
        {"application/json" => {"schema" => {"$ref" => "#/components/schemas/UserModReq"}},
         "application/x-www-form-urlencoded" => {"schema" => {"$ref" => "#/components/schemas/UserModReq"}},
         "multipart/form-data" => {"schema" => {"$ref" => "#/components/schemas/UserModReq"}}},
       "description" => "An object representing a request for a new User"},
     "responses" =>
      {"200" =>
        {"description" => "An object with the CBRAIN user information",
         "content" =>
          {"application/json" => {"schema" => {"$ref" => "#/components/schemas/User"}},
           "application/xml" => {"schema" => {"$ref" => "#/components/schemas/User"}}}},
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
       "401" => {"description" => "No active session"}},
     "operationId" => "patch_users_id"},
    ["destroy", "delete"] => {"summary" => "Deletes a CBRAIN user",
     "tags" => ["Users"],
     "parameters" =>
      [{"name" => "id",
        "in" => "path",
        "description" => "ID of user to update",
        "required" => true,
        "schema" => {"type" => "integer"}}],
     "responses" =>
      {"200" => {"description" => "User successfully deleted"},
       "401" => {"description" => "Not authorized to delete this user."},
       "404" => {"description" => "User not found with the specified ID"},
       "409" => {"description" => "User cannot be deleted, as it has resources allocated to them."}},
     "operationId" => "delete_users_id"},
  }.freeze
end
