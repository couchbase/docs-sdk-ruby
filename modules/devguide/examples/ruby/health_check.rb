# tag::imports[]
require "couchbase"
include Couchbase # to avoid repeating module name
# end::imports[]

options = Options::Cluster.new
options.authenticate("Administrator", "password")
cluster = Cluster.connect("couchbase://localhost", options)

# tag::ping-basic[]
result = cluster.ping
result.services.each do |service, endpoints|
  endpoints.each do |endpoint|
    puts "#{service} #{endpoint.remote} #{endpoint.state} #{endpoint.latency}us"
  end
end
# end::ping-basic[]

# tag::ping-options[]
options = Options::Ping.new(
  service_types: [:kv, :query],
  timeout: 5_000, # milliseconds
  report_id: "web-1"
)
result = cluster.ping(options)
puts result.to_json
# end::ping-options[]

# tag::ping-bucket[]
bucket = cluster.bucket("travel-sample")
result = bucket.ping(Options::Ping.new(service_types: [:kv]))
puts result.to_json
# end::ping-bucket[]

# tag::ping-check[]
def healthy?(result, expected_nodes)
  expected_nodes.all? do |service, count|
    endpoints = result.services.fetch(service, [])
    endpoints.size >= count && endpoints.all? { |endpoint| endpoint.state == :ok }
  end
end

# The number of nodes that run each service
expected_nodes = { kv: 1, query: 1 }

bucket = cluster.bucket("travel-sample")
result = bucket.ping(Options::Ping.new(service_types: expected_nodes.keys, timeout: 5_000))
puts healthy?(result, expected_nodes) ? "healthy" : "unhealthy"
# end::ping-check[]

# tag::diagnostics-basic[]
report = cluster.diagnostics
report.services.each do |service, endpoints|
  endpoints.each do |endpoint|
    puts "#{service} #{endpoint.remote} #{endpoint.state}"
  end
end
# end::diagnostics-basic[]

# tag::diagnostics-json[]
report = cluster.diagnostics(Options::Diagnostics.new(report_id: "web-1"))
puts report.to_json
# end::diagnostics-json[]

cluster.disconnect
