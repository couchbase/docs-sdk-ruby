require "couchbase"
include Couchbase # rubocop:disable Style/MixinUsage for brevity

def main
  # tag::creating-index-mgr[]
  options = Options::Cluster.new
  options.authenticate("Administrator", "password")
  cluster = Cluster.connect("couchbase://localhost", options)

  collection = cluster.bucket("travel-sample").scope("tenant_agent_01").collection("users")
  index_manager = collection.query_indexes
  # end::creating-index-mgr[]

  puts "primary"
  # tag::primary[]
  options = Management::Options::Query::CreatePrimaryIndex.new
  # Set this if you wish to use a custom name
  # options.index_name = "custom_name"
  options.ignore_if_exists = true

  index_manager.create_primary_index(options)
  # end::primary[]

  puts "secondary"
  # tag::secondary[]
  begin
    index_manager.create_index("tenant_agent_01_users_email", ["preferred_email"])
  rescue Error::IndexExists
    puts "Index already exists"
  end
  # end::secondary[]

  puts "defer-indexes"
  # tag::defer-indexes[]
  begin
    # Create a deferred index
    options = Management::Options::Query::CreateIndex.new
    options.deferred = true
    index_manager.create_index("tenant_agent_01_users_phone", ["preferred_phone"], options)

    # Build any deferred indexes within `travel-sample`.tenant_agent_01.users
    index_manager.build_deferred_indexes

    # Wait up to 30 seconds for the index to come online
    index_manager.watch_indexes(["tenant_agent_01_users_phone"], 30_000)
  rescue Error::IndexExists
    puts "Index already exists"
  end
  # end::defer-indexes[]

  puts "drop-primary-or-secondary-index"
  # tag::drop-primary-or-secondary-index[]
  # Drop a primary index
  index_manager.drop_primary_index

  # Drop a secondary index
  index_manager.drop_index("tenant_agent_01_users_email")
  # end::drop-primary-or-secondary-index[]
end

main
