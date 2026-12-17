module CbrainOpenapiMetadata
  Tools = {
    ["index", "get"] => {"summary" => "Get the list of Tools.",
     "tags" => ["Tools"],
     "parameters" => pagination,
     "responses" =>
      {"200" => response("List of Tools.", schema: "Tool", formats: JSON_XML, array: true),
       "401" => response("No Session created yet.")},
     "operationId" => "get_tools"},
  }.freeze
end
