module CbrainOpenapiMetadata
  Tools = {
    ["index", "get"] => {"summary" => "Get the list of Tools.",
     "tags" => ["Tools"],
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
        {"description" => "List of Tools.",
         "content" =>
          {"application/json" =>
            {"schema" => {"type" => "array", "items" => {"$ref" => "#/components/schemas/Tool"}}},
           "application/xml" =>
            {"schema" => {"type" => "array", "items" => {"$ref" => "#/components/schemas/Tool"}}}}},
       "401" => {"description" => "No Session created yet."}},
     "operationId" => "get_tools"},
  }.freeze
end
