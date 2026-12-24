# frozen_string_literal: true

# tag::metrics-otel-imports[]
require "couchbase"
require "couchbase/opentelemetry"
require "opentelemetry-metrics-sdk"
require "opentelemetry-exporter-otlp-metrics"
# end::metrics-otel-imports[]

# tag::tracing-otel-imports[]
require "couchbase"
require "couchbase/opentelemetry"
require "opentelemetry-sdk"
require "opentelemetry-exporter-otlp"
# end::tracing-otel-imports[]

def run_operations(cluster)
  collection = cluster.bucket("travel-sample").scope("inventory").collection("hotel")
  100.times { collection.get("hotel_10025") }
  cluster.query("SELECT 1 AS one")
end

def tracing_logging
  # tag::tracing-configure[]
  options = Couchbase::Options::Cluster.new(
    authenticator: Couchbase::PasswordAuthenticator.new("Administrator", "password"),
    threshold_emit_interval: 60_000, # milliseconds
    key_value_threshold: 2_000, # milliseconds
  )
  cluster = Couchbase::Cluster.connect("couchbase://localhost", options)
  # end::tracing-configure[]

  run_operations(cluster)
  sleep(61)
  cluster.disconnect
end

def metrics_otel
  # tag::metrics-otel-provider[]
  resource = OpenTelemetry::SDK::Resources::Resource.create("service.name" => "inventory-service")
  meter_provider = OpenTelemetry::SDK::Metrics::MeterProvider.new(resource: resource)
  # end::metrics-otel-provider[]

  # tag::metrics-otel-view[]
  # Boundaries in seconds, from 100 microseconds to 10 seconds.
  meter_provider.add_view(
    "db.client.operation.duration",
    aggregation: OpenTelemetry::SDK::Metrics::Aggregation::ExplicitBucketHistogram.new(
      boundaries: [0.0001, 0.00025, 0.0005, 0.001, 0.0025, 0.005, 0.01, 0.1, 1.0, 10.0],
    ),
  )
  # end::metrics-otel-view[]

  # tag::metrics-otel-exporter[]
  exporter = OpenTelemetry::Exporter::OTLP::Metrics::MetricsExporter.new(
    endpoint: "http://localhost:4318/v1/metrics",
  )
  meter_provider.add_metric_reader(
    OpenTelemetry::SDK::Metrics::Export::PeriodicMetricReader.new(
      exporter: exporter,
      export_interval_millis: 5_000,
      export_timeout_millis: 1_000,
    ),
  )
  # end::metrics-otel-exporter[]

  # tag::metrics-otel-connect[]
  options = Couchbase::Options::Cluster.new(
    authenticator: Couchbase::PasswordAuthenticator.new("Administrator", "password"),
    meter: Couchbase::OpenTelemetry::Meter.new(meter_provider),
  )
  cluster = Couchbase::Cluster.connect("couchbase://localhost", options)
  # end::metrics-otel-connect[]

  # tag::metrics-otel-operations[]
  collection = cluster.bucket("travel-sample").scope("inventory").collection("hotel")
  100.times { collection.get("hotel_10025") }
  # end::metrics-otel-operations[]

  # tag::metrics-otel-flush[]
  cluster.disconnect
  meter_provider.shutdown
  # end::metrics-otel-flush[]
end

def tracing_otel
  # tag::tracing-otel-provider[]
  exporter = OpenTelemetry::Exporter::OTLP::Exporter.new(endpoint: "http://localhost:4318/v1/traces")

  tracer_provider = OpenTelemetry::SDK::Trace::TracerProvider.new(
    sampler: OpenTelemetry::SDK::Trace::Samplers::ALWAYS_ON,
    resource: OpenTelemetry::SDK::Resources::Resource.create("service.name" => "inventory-service"),
  )
  tracer_provider.add_span_processor(
    OpenTelemetry::SDK::Trace::Export::BatchSpanProcessor.new(exporter),
  )
  # end::tracing-otel-provider[]

  # tag::tracing-otel-connect[]
  options = Couchbase::Options::Cluster.new(
    authenticator: Couchbase::PasswordAuthenticator.new("Administrator", "password"),
    tracer: Couchbase::OpenTelemetry::RequestTracer.new(tracer_provider),
  )
  cluster = Couchbase::Cluster.connect("couchbase://localhost", options)
  # end::tracing-otel-connect[]

  # tag::tracing-otel-parent[]
  collection = cluster.bucket("travel-sample").scope("inventory").collection("hotel")
  tracer = tracer_provider.tracer("inventory-service")

  span = tracer.start_span("read-hotel")
  parent = Couchbase::OpenTelemetry::RequestSpan.new(span)

  collection.get("hotel_10025", Couchbase::Options::Get.new(parent_span: parent))

  span.finish
  # end::tracing-otel-parent[]

  # tag::tracing-otel-flush[]
  cluster.disconnect
  tracer_provider.shutdown
  # end::tracing-otel-flush[]
end

tracing_logging
metrics_otel
tracing_otel
