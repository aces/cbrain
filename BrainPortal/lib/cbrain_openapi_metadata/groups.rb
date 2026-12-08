module CbrainOpenapiMetadata
  Groups = {
    ["index", "get"] => {"summary" => "Get a list of the Groups (projects) available to the current user.",
     "tags" => ["Groups"],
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
        {"description" => "A list of Group objects.\n",
         "content" =>
          {"application/json" =>
            {"schema" => {"type" => "array", "items" => {"$ref" => "#/components/schemas/Group"}}},
           "application/xml" =>
            {"schema" => {"type" => "array", "items" => {"$ref" => "#/components/schemas/Group"}}}}},
       "401" => {"description" => "No session created yet."}},
     "operationId" => "get_groups"},
    ["create", "post"] => {"summary" => "Creates a new Group.",
     "tags" => ["Groups"],
     "requestBody" =>
      {"required" => true,
       "content" =>
        {"application/json" => {"schema" => {"$ref" => "#/components/schemas/GroupModReq"}},
         "application/x-www-form-urlencoded" => {"schema" => {"$ref" => "#/components/schemas/GroupModReq"}},
         "multipart/form-data" => {"schema" => {"$ref" => "#/components/schemas/GroupModReq"}}},
       "description" => "An object describing the group to create"},
     "responses" =>
      {"201" =>
        {"description" => "Successfully created Group.",
         "content" =>
          {"application/json" => {"schema" => {"$ref" => "#/components/schemas/Group"}},
           "application/xml" => {"schema" => {"$ref" => "#/components/schemas/Group"}}}},
       "401" => {"description" => "No session created yet."}},
     "operationId" => "post_groups"},
    ["show", "get"] => {"summary" => "Get information on a Group (project).",
     "tags" => ["Groups"],
     "parameters" =>
      [{"name" => "id",
        "in" => "path",
        "description" => "ID of the Group to get information on.",
        "required" => true,
        "schema" => {"type" => "integer"}}],
     "responses" =>
      {"200" =>
        {"description" => "Successfully retrieved information on the Group.\n",
         "content" =>
          {"application/json" => {"schema" => {"$ref" => "#/components/schemas/Group"}},
           "application/xml" => {"schema" => {"$ref" => "#/components/schemas/Group"}}}},
       "401" => {"description" => "No Session created yet."}},
     "operationId" => "get_groups_id"},
    ["update", "put"] => {"summary" => "Update the properties of a Group (project).",
     "tags" => ["Groups"],
     "parameters" =>
      [{"name" => "id",
        "in" => "path",
        "description" => "ID of the Group",
        "required" => true,
        "schema" => {"type" => "integer"}}],
     "requestBody" =>
      {"required" => true,
       "content" =>
        {"application/x-www-form-urlencoded" => {"schema" => {"$ref" => "#/components/schemas/GroupModReq"}}},
       "description" => "An object with the group information to update"},
     "responses" =>
      {"200" => {"description" => "Group updated successfully."},
       "401" => {"description" => "No session created yet."},
       "403" => {"description" => "Current user is forbidden from editing this group."}},
     "operationId" => "put_groups_id"},
    ["destroy", "delete"] => {"summary" => "Deletes a Group (project).",
     "tags" => ["Groups"],
     "parameters" =>
      [{"name" => "id",
        "in" => "path",
        "description" => "ID of the Group to delete.",
        "required" => true,
        "schema" => {"type" => "integer"}}],
     "responses" =>
      {"200" => {"description" => "Successfully deleted the Group (project)."},
       "401" => {"description" => "No Session created yet."}},
     "operationId" => "delete_groups_id"},
  }.freeze
end
