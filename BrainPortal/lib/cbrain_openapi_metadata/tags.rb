module CbrainOpenapiMetadata
  update_tag = ->(operation_id) {
    {"operationId" => operation_id,
     "summary" => "Update a tag",
     "parameters" => [path_id(format: "int64")],
     "requestBody" =>
      {"required" => true,
       "content" =>
        {"application/json" =>
          {"schema" =>
            {"type" => "object",
             "required" => ["tag"],
             "properties" =>
              {"tag" =>
                {"type" => "object",
                 "properties" =>
                  {"name" => {"type" => "string"},
                   "user_id" => {"type" => "integer", "format" => "int64"},
                   "group_id" => {"type" => "integer", "format" => "int64"}}}}}}}},
     "responses" =>
      {"200" => response("The tag was updated. The response body is empty."),
       "401" => response("No active session"),
       "404" => response("No tag with this ID was found among the current user's tags"),
       "422" => response("Tag validation failed")},
     "tags" => ["Tags"]}
  }

  Tags = {
    ["index", "get"] => {"operationId" => "listTags",
     "summary" => "List tags",
     "responses" =>
      {"200" => response("An array of tags", schema: "Tag", formats: JSON_XML, array: true),
       "401" => response("No active session")},
     "tags" => ["Tags"]},
    ["create", "post"] => {"operationId" => "createTag",
     "summary" => "Create a tag",
     "requestBody" =>
      {"required" => true,
       "content" =>
        {"application/json" =>
          {"schema" =>
            {"type" => "object",
             "required" => ["tag"],
             "properties" =>
              {"tag" =>
                {"type" => "object",
                 "required" => ["name"],
                 "properties" =>
                  {"name" => {"type" => "string"},
                   "user_id" => {"type" => "integer", "format" => "int64"},
                   "group_id" => {"type" => "integer", "format" => "int64"}}}}}}}},
     "responses" =>
      {"201" =>
        {"description" => "The created tag",
         "headers" => {"Location" => {"schema" => {"type" => "string", "format" => "uri"}}},
         "content" =>
          {"application/json" => {"schema" => {"$ref" => "#/components/schemas/Tag"}},
           "application/xml" => {"schema" => {"$ref" => "#/components/schemas/Tag"}}}},
       "401" => response("No active session"),
       "422" => response("Tag validation failed")},
     "tags" => ["Tags"]},
    ["show", "get"] => {"operationId" => "getTag",
     "summary" => "Get a tag by ID",
     "parameters" => [path_id(format: "int64")],
     "responses" =>
      {"200" => response("The requested tag", schema: "Tag", formats: JSON_XML),
       "401" => response("No active session"),
       "404" => response("No tag with this ID was found among the current user's tags")},
     "tags" => ["Tags"]},
    ["update", "patch"] => update_tag.call("updateTagPatch"),
    ["update", "put"] => update_tag.call("updateTagPut"),
    ["destroy", "delete"] => {"operationId" => "deleteTag",
     "summary" => "Delete a tag",
     "parameters" => [path_id(format: "int64")],
     "responses" =>
      {"200" => response("The tag was deleted. The response body is empty."),
       "401" => response("No active session"),
       "404" => response("No tag with this ID was found among the current user's tags")},
     "tags" => ["Tags"]},
  }.freeze
end
