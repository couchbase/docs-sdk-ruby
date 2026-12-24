# tag::imports[]
require "couchbase"
include Couchbase # to avoid repeating module name
# end::imports[]

options = Options::Cluster.new
options.authenticate("Administrator", "password")
cluster = Cluster.connect("couchbase://localhost", options)
collection = cluster.bucket("travel-sample").default_collection

# tag::default[]
collection.upsert("user-1", { "name" => "Ada", "age" => 36 })

user = collection.get("user-1").content
puts "#{user["name"]} is #{user["age"]}"
# end::default[]

# tag::raw-json[]
json = '{"name":"Ada","age":36}'
collection.upsert("raw-json", json, Options::Upsert.new(transcoder: RawJsonTranscoder.new))

result = collection.get("raw-json", Options::Get.new(transcoder: RawJsonTranscoder.new))
puts result.content
# end::raw-json[]

# tag::raw-string[]
transcoder = RawStringTranscoder.new
collection.upsert("raw-string", "Hello, World!", Options::Upsert.new(transcoder: transcoder))

result = collection.get("raw-string", Options::Get.new(transcoder: transcoder))
puts result.content
# end::raw-string[]

# tag::raw-binary[]
transcoder = RawBinaryTranscoder.new
bytes = [0xCA, 0xFE, 0xF0, 0x0D].pack("C*")
collection.upsert("raw-binary", bytes, Options::Upsert.new(transcoder: transcoder))

result = collection.get("raw-binary", Options::Get.new(transcoder: transcoder))
content = result.content.force_encoding(Encoding::BINARY)
puts "Read #{content.bytesize} bytes"
# end::raw-binary[]

# tag::errors[]
result = collection.get("raw-binary")
begin
  puts result.content
rescue Error::DecodingFailure => e
  puts "Unable to decode the document: #{e.message}"
end
# end::errors[]

# tag::csv-transcoder[]
LedgerEntry = Struct.new(:date, :account, :amount)

class CsvTranscoder
  HEADER = "Date,Account,Amount"
  BINARY_FORMAT = 3 # the common flags value for binary data

  def encode(entries)
    unless entries.is_a?(Array) && entries.all?(LedgerEntry)
      raise Couchbase::Error::EncodingFailure, "CsvTranscoder expects an array of LedgerEntry"
    end

    rows = entries.map { |entry| entry.to_a.join(",") }
    [[HEADER, *rows].join("\n"), BINARY_FORMAT << 24]
  end

  def decode(blob, flags)
    unless flags >> 24 == BINARY_FORMAT
      raise Couchbase::Error::DecodingFailure, "CsvTranscoder expects binary common flags"
    end

    header, *rows = blob.split("\n")
    raise Couchbase::Error::DecodingFailure, "CsvTranscoder expects a ledger header" unless header == HEADER

    rows.map do |row|
      date, account, amount = row.split(",")
      LedgerEntry.new(date, account, Integer(amount))
    rescue ArgumentError, TypeError
      raise Couchbase::Error::DecodingFailure, "CsvTranscoder expects a whole number"
    end
  end
end
# end::csv-transcoder[]

# tag::csv-use[]
transcoder = CsvTranscoder.new
entries = [
  LedgerEntry.new("2024-08-30", "Cash", 1500),
  LedgerEntry.new("2024-08-31", "Expenses", -1000),
]
collection.upsert("ledger", entries, Options::Upsert.new(transcoder: transcoder))

result = collection.get("ledger", Options::Get.new(transcoder: transcoder))
result.content.each do |entry|
  puts "#{entry.date}: #{entry.account} #{entry.amount}"
end
# end::csv-use[]

# tag::no-transcoder[]
result = collection.get("ledger", Options::Get.new(transcoder: nil))
puts result.content
# end::no-transcoder[]

cluster.disconnect
