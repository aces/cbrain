module CbrainOpenapiMetadata
  Groups = {
    ["index", "get"] => {"summary" => "Get a list of the Groups (projects) available to the current user.",
     "tags" => ["Groups"],
     "parameters" => pagination,
     "responses" =>
      {"200" => response("A list of Group objects.\n", schema: "Group", formats: JSON_XML, array: true),
       "401" => response("No session created yet.")},
     "operationId" => "get_groups"},
    ["create", "post"] => {"summary" => "Creates a new Group.",
     "tags" => ["Groups"],
     "requestBody" =>
      request_body("GroupModReq", formats: JSON_FORM_MULTIPART, required: true, description: "An object describing the group to create"),
     "responses" =>
      {"201" => response("Successfully created Group.", schema: "Group", formats: JSON_XML),
       "401" => response("No session created yet.")},
     "operationId" => "post_groups"},
    ["show", "get"] => {"summary" => "Get information on a Group (project).",
     "tags" => ["Groups"],
     "parameters" => [path_id(description: "ID of the Group to get information on.")],
     "responses" =>
      {"200" =>
        response("Successfully retrieved information on the Group.\n", schema: "Group", formats: JSON_XML),
       "401" => response("No Session created yet.")},
     "operationId" => "get_groups_id"},
    ["update", "put"] => {"summary" => "Update the properties of a Group (project).",
     "tags" => ["Groups"],
     "parameters" => [path_id(description: "ID of the Group")],
     "requestBody" =>
      request_body("GroupModReq", formats: ["application/x-www-form-urlencoded"], required: true, description: "An object with the group information to update"),
     "responses" =>
      {"200" => response("Group updated successfully."),
       "401" => response("No session created yet."),
       "403" => response("Current user is forbidden from editing this group.")},
     "operationId" => "put_groups_id"},
    ["destroy", "delete"] => {"summary" => "Deletes a Group (project).",
     "tags" => ["Groups"],
     "parameters" => [path_id(description: "ID of the Group to delete.")],
     "responses" =>
      {"200" => response("Successfully deleted the Group (project)."),
       "401" => response("No Session created yet.")},
     "operationId" => "delete_groups_id"},
  }.freeze
end
