module CbrainOpenapiMetadata
  ToolConfigs = {
    ["index", "get"] => {"summary" => "Get a list of tool versions installed.",
     "tags" => ["ToolConfigs"],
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
          "An array of ToolConfig objects describing for each tool\n" +
          "and execution server the available version numbers and the\n" +
          "information about their local configuration.\n",
         "content" =>
          {"application/json" =>
            {"schema" => {"type" => "array", "items" => {"$ref" => "#/components/schemas/ToolConfig"}}},
           "application/xml" =>
            {"schema" => {"type" => "array", "items" => {"$ref" => "#/components/schemas/ToolConfig"}}}}},
       "401" => {"description" => "No session created yet."}},
     "operationId" => "get_tool_configs"},
    ["show", "get"] => {"summary" => "Get information about a particular tool configuration",
     "tags" => ["ToolConfigs"],
     "parameters" =>
      [{"name" => "id",
        "in" => "path",
        "description" => "the ID of the configuration",
        "required" => true,
        "schema" => {"type" => "integer"}}],
     "responses" =>
      {"200" =>
        {"description" => "A single ToolConfig object describing the configuration.\n",
         "content" =>
          {"application/json" => {"schema" => {"$ref" => "#/components/schemas/ToolConfig"}},
           "application/xml" => {"schema" => {"$ref" => "#/components/schemas/ToolConfig"}}}},
       "401" => {"description" => "No active session"}},
     "operationId" => "get_tool_configs_id"},
  }.freeze
end
