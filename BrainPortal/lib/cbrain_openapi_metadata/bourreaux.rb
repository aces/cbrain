module CbrainOpenapiMetadata
  Bourreaux = {
    ["index", "get"] => {"summary" => "Get a list of the Bourreaux available to be used by the current user.",
     "tags" => ["Bourreaux"],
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
        {"description" =>
          "An array of Bourreau objects describing an execution\n" +
          "server available to be used by the current user.\n",
         "content" =>
          {"application/json" =>
            {"schema" => {"type" => "array", "items" => {"$ref" => "#/components/schemas/Bourreau"}}},
           "application/xml" =>
            {"schema" => {"type" => "array", "items" => {"$ref" => "#/components/schemas/Bourreau"}}}}},
       "401" => {"description" => "No session created yet."}},
     "operationId" => "get_bourreaux"},
    ["show", "get"] => {"summary" => "Get information about a Bourreau.",
     "tags" => ["Bourreaux"],
     "parameters" =>
      [{"name" => "id",
        "in" => "path",
        "description" => "ID of the Bourreau to get information on.",
        "required" => true,
        "schema" => {"type" => "integer"}}],
     "responses" =>
      {"200" =>
        {"description" =>
          "A Bourreau object with information about the status\n" + "of the execution server.\n",
         "content" =>
          {"application/json" => {"schema" => {"$ref" => "#/components/schemas/Bourreau"}},
           "application/xml" => {"schema" => {"$ref" => "#/components/schemas/Bourreau"}}}},
       "401" => {"description" => "No session created yet."}},
     "operationId" => "get_bourreaux_id"},
  }.freeze
end
