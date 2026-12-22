namespace :cbrain do
  task :openapi_environment do
    # Keep Rails boot messages off stdout so the output can be saved as a document.
    original_stdout = $stdout
    begin
      $stdout = $stderr
      Rake::Task["environment"].invoke
      require Rails.root.join("lib/cbrain_openapi").to_s
    ensure
      $stdout = original_stdout
    end
  end

  desc "Generate the CBRAIN 8 OpenAPI document as JSON"
  task :openapi => :openapi_environment do
    require "json"

    puts JSON.pretty_generate(CbrainOpenapi.document)
  end

  namespace :openapi do
    desc "Generate the CBRAIN 8 OpenAPI document as YAML"
    task :yaml => "cbrain:openapi_environment" do
      require "yaml"

      puts YAML.safe_dump(CbrainOpenapi.document, aliases: false)
    end

    desc "Print the RDoc Markdown guide for the CBRAIN 8 HTTP API"
    task :guide => "cbrain:openapi_environment" do
      puts CbrainOpenapi.guide(CbrainOpenapi.document)
    end
  end
end
