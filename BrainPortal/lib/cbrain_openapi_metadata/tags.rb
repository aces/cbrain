module CbrainOpenapiMetadata
  Tags = {
    ["index", "get"] => {"operationId" => "listTags",
     "summary" => "List tags",
     "responses" =>
      {"200" =>
        {"description" => "An array of tags",
         "content" =>
          {"application/json" =>
            {"schema" => {"type" => "array", "items" => {"$ref" => "#/components/schemas/Tag"}}},
           "application/xml" =>
            {"schema" => {"type" => "array", "items" => {"$ref" => "#/components/schemas/Tag"}}}}},
       "401" => {"description" => "No active session"}},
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
       "401" => {"description" => "No active session"},
       "422" => {"description" => "Tag validation failed"}},
     "tags" => ["Tags"]},
    ["show", "get"] => {"operationId" => "getTag",
     "summary" => "Get a tag by ID",
     "parameters" =>
      [{"name" => "id",
        "in" => "path",
        "required" => true,
        "schema" => {"type" => "integer", "format" => "int64"}}],
     "responses" =>
      {"200" =>
        {"description" => "The requested tag",
         "content" =>
          {"application/json" => {"schema" => {"$ref" => "#/components/schemas/Tag"}},
           "application/xml" => {"schema" => {"$ref" => "#/components/schemas/Tag"}}}},
       "401" => {"description" => "No active session"},
       "404" => {"description" => "No tag with this ID was found among the current user's tags"}},
     "tags" => ["Tags"]},
    ["update", "patch"] => {"operationId" => "updateTagPatch",
     "summary" => "Update a tag",
     "parameters" =>
      [{"name" => "id",
        "in" => "path",
        "required" => true,
        "schema" => {"type" => "integer", "format" => "int64"}}],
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
      {"200" => {"description" => "The tag was updated. The response body is empty."},
       "401" => {"description" => "No active session"},
       "404" => {"description" => "No tag with this ID was found among the current user's tags"},
       "422" => {"description" => "Tag validation failed"}},
     "tags" => ["Tags"]},
    ["update", "put"] => {"operationId" => "updateTagPut",
     "summary" => "Update a tag",
     "parameters" =>
      [{"name" => "id",
        "in" => "path",
        "required" => true,
        "schema" => {"type" => "integer", "format" => "int64"}}],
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
      {"200" => {"description" => "The tag was updated. The response body is empty."},
       "401" => {"description" => "No active session"},
       "404" => {"description" => "No tag with this ID was found among the current user's tags"},
       "422" => {"description" => "Tag validation failed"}},
     "tags" => ["Tags"]},
    ["destroy", "delete"] => {"operationId" => "deleteTag",
     "summary" => "Delete a tag",
     "parameters" =>
      [{"name" => "id",
        "in" => "path",
        "required" => true,
        "schema" => {"type" => "integer", "format" => "int64"}}],
     "responses" =>
      {"200" => {"description" => "The tag was deleted. The response body is empty."},
       "401" => {"description" => "No active session"},
       "404" => {"description" => "No tag with this ID was found among the current user's tags"}},
     "tags" => ["Tags"]},
  }.freeze
end
