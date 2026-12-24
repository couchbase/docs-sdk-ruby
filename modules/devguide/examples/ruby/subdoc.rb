# tag::imports[]
require "couchbase"
include Couchbase # to avoid repeating module name
# end::imports[]

options = Cluster::ClusterOptions.new
options.authenticate("Administrator", "password")
cluster = Cluster.connect("couchbase://localhost", options)

bucket = cluster.bucket("default")
collection = bucket.default_collection

document = {
    "title" => "Ayr (Scotland)",
    "name" => "Enterkine House Hotel",
    "address" => "by Annbank. Ayrshire",
    "directions" => "5 miles off A77, follow B742 to Mossblown then Annbank",
    "phone" => "+44 1292 520580",
    "tollfree" => nil,
    "email" => nil,
    "fax" => nil,
    "url" => "http://www.enterkine.com",
    "checkin" => "2.00pm",
    "checkout" => "11am",
    "price" => "from £100",
    "geo" => {
        "lat" => 55.48034590743372,
        "lon" => -4.51612114906311,
        "accuracy" => "ROOFTOP"
    },
    "type" => "hotel",
    "id" => 1368,
    "country" => "United Kingdom",
    "city" => "South Ayrshire",
    "state" => nil,
    "reviews" => [],
    "public_likes" => [
        "Georgette Rutherford V",
        "Ms. Devante Bruen",
        "Anderson Schmidt",
        "Mr. Kareem Harvey",
        "Tessie Shields",
        "Floyd Bradtke III",
        "Maurice McDermott",
        "Michel Franecki",
        "Laila Ernser"
    ],
    "vacancy" => true,
    "description" => "four star country house hotel situated in 350 acres of woodland estate yet only 10 mins from Prestwick ,Ayr and Troon. Award winning food by Paul Moffat and team",
    "alias" => nil,
    "pets_ok" => false,
    "free_breakfast" => true,
    "free_internet" => false,
    "free_parking" => false
}
collection.upsert("hotel_1368", document)

# tag::get[]
result = collection.lookup_in("hotel_1368", [
    LookupInSpec.get("country")
])
country = result.content(0)
puts "Country = #{country}"
#=> Country = United Kingdom
# end::get[]

# tag::exists[]
result = collection.lookup_in("hotel_1368", [
    LookupInSpec.exists("geo.does_not_exist")
])
puts "exists: #{result.exists?(0)}"
#=> exists: false
# end::exists[]

# tag::combine[]
result = collection.lookup_in("hotel_1368", [
    LookupInSpec.get("country"),
    LookupInSpec.exists("geo.does_not_exist")
])
puts "Country = #{result.content(0)}"
#=> Country = United Kingdom
puts "exists: #{result.exists?(1)}"
#=> exists: false
# end::combine[]

# tag::lookupin-any-replica[]
result = collection.lookup_in_any_replica("hotel_1368", [
  LookupInSpec.get("country")
])
puts "Country = #{result.content(0)}"
#=> Country = United Kingdom
puts "is replica?: #{result.replica?}"
#=> is replica?: false|true
# end::lookupin-any-replica[]

# tag::lookupin-all-replicas[]
results = collection.lookup_in_all_replicas("hotel_1368", [
  LookupInSpec.get("country")
])
results.each do |res|
  puts "Country = #{res.content(0)}"
  #=> Country = United Kingdom
  puts "is replica?: #{res.replica?}"
  #=> is replica?: false|true
end
# end::lookupin-all-replicas[]

# tag::upsert[]
result = collection.mutate_in("hotel_1368", [
    MutateInSpec.upsert("email", "hotel1368@example.com")
])
puts "CAS: #{result.cas}"
#=> CAS: 3769293415702
# end::upsert[]

# tag::insert[]
begin
  collection.mutate_in("hotel_1368", [
      MutateInSpec.insert("email", "hotel1368@example.com")
  ])
rescue Error::PathExists
  puts "Error, path already exists"
end
# end::insert[]

# tag::multi[]
result = collection.mutate_in("hotel_1368", [
    MutateInSpec.remove("fax"),
    MutateInSpec.replace("email", "hotel1368@example.com")
])
puts "success: #{result.success?}, CAS: #{result.cas}"
#=> success: true, CAS: 149588684383510
# end::multi[]

# tag::array-append[]
collection.mutate_in("hotel_1368", [
    MutateInSpec.array_append("public_likes", ["Mike Rutherford"])
])
public_likes = collection.get("hotel_1368").content["public_likes"]
puts "public_likes: #{public_likes}"
#=> public_likes: ["Georgette Rutherford V", ..., "Laila Ernser", "Mike Rutherford"]
# end::array-append[]

# tag::array-prepend[]
collection.mutate_in("hotel_1368", [
    MutateInSpec.array_prepend("public_likes", ["John Smith"])
])
public_likes = collection.get("hotel_1368").content["public_likes"]
puts "public_likes: #{public_likes}"
#=> public_likes: ["John Smith", "Georgette Rutherford V", ...]
# end::array-prepend[]

# tag::array-create[]
collection.upsert("my_array", [])

collection.mutate_in("my_array", [
    MutateInSpec.array_append("", ["some element"])
])
puts "my_array: #{collection.get("my_array").content}"
#=> my_array: ["some element"]
# end::array-create[]

# tag::array-upsert[]
collection.upsert("some_doc", {})

collection.mutate_in("some_doc", [
    MutateInSpec.array_append("some.array", ["hello world"]).create_path
])
puts "some_doc: #{collection.get("some_doc").content}"
#=> some_doc: {"some"=>{"array"=>["hello world"]}}
# end::array-upsert[]

# tag::array-unique[]
collection.mutate_in("hotel_1368", [
    MutateInSpec.array_add_unique("public_likes", "Terry Smith")
])

begin
  collection.mutate_in("hotel_1368", [
      MutateInSpec.array_add_unique("public_likes", "Terry Smith")
  ])
rescue Error::PathExists
  puts "Error, value already exists in the path"
end
# end::array-unique[]

# tag::array-insert[]
collection.upsert("some_doc", {
    "foo" => {
        "bar" => ["hello", "world"]
    }
})

collection.mutate_in("some_doc", [
    MutateInSpec.array_insert("foo.bar[1]", ["cruel"])
])
puts "foo.bar: #{collection.get("some_doc").content["foo"]["bar"]}"
#=> foo.bar: ["hello", "cruel", "world"]
# end::array-insert[]

# tag::array-replace[]
collection.mutate_in("hotel_1368", [
    MutateInSpec.replace("public_likes[0]", "Mike Rutherford")
])
# end::array-replace[]

# tag::counter-inc[]
result = collection.mutate_in("hotel_1368", [
    MutateInSpec.increment("logins", 1)
])

# Counter operations return the updated count
puts "current logins: #{result.content(0)}"
#=> current logins: 1
# end::counter-inc[]

# tag::counter-dec[]
collection.upsert("player432", {"gold" => 1000})

result = collection.mutate_in("player432", [
    MutateInSpec.decrement("gold", 150)
])

# Counter operations return the updated count
puts "player432 has #{result.content(0)} gold coins"
#=> player432 has 850 gold coins
# end::counter-dec[]

# tag::create-path[]
collection.upsert("some_doc", {})

collection.mutate_in("some_doc", [
    MutateInSpec
        .upsert("level_0.level_1.foo.bar.phone",
                {"num" => "311-555-0101"})
        .create_path
])

puts "some_doc: #{collection.get("some_doc").content}"
#=> some_doc: {"level_0"=>{"level_1"=>{"foo"=>{"bar"=>{"phone"=>{"num"=>"311-555-0101"}}}}}}
# end::create-path[]

# tag::concurrent[]
threads = [
    Thread.new do
      collection.mutate_in("hotel_1368", [
          MutateInSpec.array_append("public_likes", ["Ann Smith"])
      ])
    end,
    Thread.new do
      collection.mutate_in("hotel_1368", [
          MutateInSpec.array_append("reviews", [{"author" => "Nedra Cronin", "content" => "Very nice hotel"}])
      ])
    end
]
threads.each(&:join)
# end::concurrent[]

# tag::cas[]
get_result = collection.get("player432")

options = Collection::MutateInOptions.new
options.cas = get_result.cas
collection.mutate_in("player432", [
    MutateInSpec.decrement("gold", 150)
], options)
# end::cas[]

# tag::durability[]
options = Collection::MutateInOptions.new
options.durability_level = :majority
collection.mutate_in("some_doc", [
    MutateInSpec.insert("foo", "bar")
])
# end::durability[]

# tag::xattr-write[]
collection.mutate_in("hotel_1368", [
    MutateInSpec.upsert("audit.reviewed_by", "jsmith").xattr.create_path
])
# end::xattr-write[]

# tag::xattr-read[]
result = collection.lookup_in("hotel_1368", [
    LookupInSpec.get("audit.reviewed_by").xattr
])
puts "Reviewed by: #{result.content(0)}"
#=> Reviewed by: jsmith
# end::xattr-read[]
