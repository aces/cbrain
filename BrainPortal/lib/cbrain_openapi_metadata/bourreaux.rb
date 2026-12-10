module CbrainOpenapiMetadata
  Bourreaux = {
    ["index", "get"] => {"summary" => "Get a list of the Bourreaux available to be used by the current user.",
     "tags" => ["Bourreaux"],
     "parameters" => pagination,
     "responses" =>
      {"200" =>
        response("An array of Bourreau objects describing an execution\nserver available to be used by the current user.\n", schema: "Bourreau", formats: JSON_XML, array: true),
       "401" => response("No session created yet.")},
     "operationId" => "get_bourreaux"},
    ["show", "get"] => {"summary" => "Get information about a Bourreau.",
     "tags" => ["Bourreaux"],
     "parameters" => [path_id(description: "ID of the Bourreau to get information on.")],
     "responses" =>
      {"200" =>
        response("A Bourreau object with information about the status\nof the execution server.\n", schema: "Bourreau", formats: JSON_XML),
       "401" => response("No session created yet.")},
     "operationId" => "get_bourreaux_id"},
  }.freeze
end
