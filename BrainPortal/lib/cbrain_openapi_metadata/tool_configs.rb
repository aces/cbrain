module CbrainOpenapiMetadata
  ToolConfigs = {
    ["index", "get"] => {"summary" => "Get a list of tool versions installed.",
     "tags" => ["ToolConfigs"],
     "parameters" => pagination,
     "responses" =>
      {"200" =>
        response("An array of ToolConfig objects describing for each tool\nand execution server the available version numbers and the\ninformation about their local configuration.\n", schema: "ToolConfig", formats: JSON_XML, array: true),
       "401" => response("No session created yet.")},
     "operationId" => "get_tool_configs"},
    ["show", "get"] => {"summary" => "Get information about a particular tool configuration",
     "tags" => ["ToolConfigs"],
     "parameters" => [path_id(description: "the ID of the configuration")],
     "responses" =>
      {"200" =>
        response("A single ToolConfig object describing the configuration.\n", schema: "ToolConfig", formats: JSON_XML),
       "401" => response("No active session")},
     "operationId" => "get_tool_configs_id"},
  }.freeze
end
