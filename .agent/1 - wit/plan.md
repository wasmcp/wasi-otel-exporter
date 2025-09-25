# WIT Interface Definition & Data Models - Detailed Implementation Plan

## Overview
Define comprehensive WIT interfaces and data models for OpenTelemetry telemetry in WebAssembly Component Model environments, optimized for edge computing with direct component communication.

## File Organization Structure

### Core WIT Files
```
wit/
├── types.wit          # Core telemetry data types
├── api.wit            # Main API interfaces
├── config.wit         # Configuration types
├── export.wit         # Export interfaces and batching
├── context.wit        # Context propagation for direct calls
├── world.wit          # World definitions for composition
└── deps.toml          # Package dependencies
```

### Package Structure
Following Component Model package naming conventions:
- **Package name**: `wasi:otel-sdk@1.0.0` (differentiated from existing `wasi:otel` Phase 0)
- **Interface namespace**: `wasi:otel-sdk/types@1.0.0`, `wasi:otel-sdk/api@1.0.0`, etc.
- **Transitive import handling**: All shared types explicitly namespaced

**Note**: The existing `wasi:otel` specification is in Phase 0 with very limited functionality. Our `wasi:otel-sdk` package provides a comprehensive SDK implementation for edge WASM environments with full OpenTelemetry compatibility.

## 1. Core Data Types (types.wit)

### Tracing Data Structures
**span-context record**
- `trace-id: list<u8>` (16 bytes - W3C TraceContext compliant)
- `span-id: list<u8>` (8 bytes - unique span identifier)
- `trace-flags: u8` (sampling and debug flags)
- `trace-state: string` (W3C TraceState key-value pairs)
- `is-remote: bool` (context origin indicator)

**span-data record**
- `name: string` (operation name, low-cardinality)
- `context: span-context` (identity and propagation info)
- `parent-span-id: option<list<u8>>` (parent relationship)
- `kind: span-kind` (operation type classification)
- `start-time: u64` (Unix epoch nanoseconds)
- `end-time: option<u64>` (completion timestamp)
- `attributes: list<attribute>` (key-value metadata)
- `events: list<span-event>` (timestamped log entries)
- `links: list<span-link>` (references to other spans)
- `status: span-status` (completion status)

**span-kind variant**
- `internal` (default internal operation)
- `server` (incoming request handler)
- `client` (outgoing request caller)
- `producer` (async operation initiator)
- `consumer` (async operation processor)

**span-status variant**
- `unset` (default/unknown status)
- `ok` (successful completion)
- `error(string)` (error with description)

**span-event record**
- `name: string` (event type identifier)
- `timestamp: u64` (event occurrence time)
- `attributes: list<attribute>` (event metadata)

**span-link record**
- `context: span-context` (linked span identity)
- `attributes: list<attribute>` (link metadata)

### Logging Data Structures
**log-record record**
- `timestamp: option<u64>` (event occurrence time)
- `observed-timestamp: option<u64>` (observation time)
- `severity-number: option<u8>` (1-24 severity scale)
- `severity-text: option<string>` (original level text)
- `body: option<any-value>` (log message content)
- `attributes: list<attribute>` (additional context)
- `trace-id: option<list<u8>>` (trace correlation)
- `span-id: option<list<u8>>` (span correlation)
- `trace-flags: option<u8>` (trace correlation flags)

**any-value variant** (flexible content type)
- `string(string)`
- `bool(bool)`
- `int64(s64)`
- `float64(f64)`
- `array(list<any-value>)`
- `kvlist(list<key-value>)` (map representation)
- `bytes(list<u8>)`

### Metrics Data Structures
**measurement record**
- `instrument-name: string` (metric identifier)
- `value: metric-value` (measurement data)
- `attributes: list<attribute>` (dimensional metadata)
- `timestamp: u64` (measurement time)

**metric-value variant**
- `int64(s64)` (integer measurements)
- `uint64(u64)` (unsigned integer measurements)
- `float64(f64)` (floating point measurements)

**instrument-kind variant**
- `counter` (monotonically increasing)
- `up-down-counter` (can increase/decrease)
- `histogram` (statistical distribution)
- `gauge` (point-in-time value)

### Common Data Structures
**attribute record**
- `key: string` (attribute name)
- `value: attribute-value` (typed value)

**attribute-value variant**
- `string(string)`
- `bool(bool)`
- `int64(s64)`
- `float64(f64)`
- `array-string(list<string>)`
- `array-bool(list<bool>)`
- `array-int64(list<s64>)`
- `array-float64(list<f64>)`

**key-value record** (for any-value kvlist)
- `key: string`
- `value: any-value`

**resource record**
- `attributes: list<attribute>` (entity identification)
- `schema-url: option<string>` (semantic conventions version)

## 2. API Interfaces (api.wit)

### Provider Interfaces
**tracer-provider interface**
- `get-tracer: func(name: string, version: option<string>, schema-url: option<string>, attributes: list<attribute>) -> tracer`

**logger-provider interface**
- `get-logger: func(name: string, version: option<string>, schema-url: option<string>, attributes: list<attribute>) -> logger`

**meter-provider interface**
- `get-meter: func(name: string, version: option<string>, schema-url: option<string>, attributes: list<attribute>) -> meter`

### Telemetry API Interfaces
**tracer interface**
- `start-span: func(name: string, context: option<span-context>, kind: span-kind, attributes: list<attribute>, links: list<span-link>, start-time: option<u64>) -> span`
- `enabled: func() -> bool` (optimization check)

**span resource** (WIT resource with methods)
- `get-context: func() -> span-context`
- `is-recording: func() -> bool`
- `set-attribute: func(key: string, value: attribute-value)`
- `add-event: func(name: string, attributes: list<attribute>, timestamp: option<u64>)`
- `set-status: func(status: span-status)`
- `update-name: func(name: string)`
- `record-exception: func(exception-type: string, message: string, stacktrace: option<string>)`
- `finish: static func(this: span, end-time: option<u64>) -> span-data` (consumes span, returns data)

**logger interface**
- `emit: func(timestamp: option<u64>, observed-timestamp: option<u64>, severity-number: option<u8>, severity-text: option<string>, body: option<any-value>, attributes: list<attribute>, context: option<span-context>)`
- `enabled: func(severity-number: option<u8>, context: option<span-context>) -> bool`

**meter interface**
- `create-counter: func(name: string, unit: option<string>, description: option<string>) -> counter`
- `create-histogram: func(name: string, unit: option<string>, description: option<string>, boundaries: option<list<f64>>) -> histogram`
- `create-up-down-counter: func(name: string, unit: option<string>, description: option<string>) -> up-down-counter`
- `create-gauge: func(name: string, unit: option<string>, description: option<string>) -> gauge`

### Instrument Interfaces
**counter resource**
- `add: func(value: u64, attributes: list<attribute>)`
- `finish: static func(this: counter) -> list<measurement>` (consumes counter, returns measurements)

**histogram resource**
- `record: func(value: f64, attributes: list<attribute>)`
- `finish: static func(this: histogram) -> list<measurement>` (consumes histogram, returns measurements)

**up-down-counter resource**
- `add: func(value: s64, attributes: list<attribute>)`
- `finish: static func(this: up-down-counter) -> list<measurement>` (consumes counter, returns measurements)

**gauge resource**
- `record: func(value: f64, attributes: list<attribute>)`
- `finish: static func(this: gauge) -> list<measurement>` (consumes gauge, returns measurements)

## 3. Configuration Types (config.wit)

### SDK Configuration
**telemetry-config record**
- `resource: resource` (service/component identification)
- `trace-sampler: sampler-config` (sampling strategy)
- `exporters: list<exporter-config>` (export destinations)
- `limits: limits-config` (data limits)

**sampler-config variant**
- `always-on` (sample all traces)
- `always-off` (sample no traces)
- `trace-id-ratio(f64)` (0.0-1.0 sampling ratio)
- `parent-based(sampler-config)` (delegate to parent)

**limits-config record**
- `max-attributes-per-span: u32`
- `max-events-per-span: u32`
- `max-links-per-span: u32`
- `attribute-value-length-limit: u32`
- `span-attribute-count-limit: u32`

### Instrumentation Scope
**instrumentation-scope record**
- `name: string` (library/component name)
- `version: option<string>` (version identifier)
- `schema-url: option<string>` (conventions version)
- `attributes: list<attribute>` (scope metadata)

## 4. Export Types (export.wit)

### Export Configuration
**exporter-config record**
- `name: string` (exporter type identifier)
- `endpoint: string` (destination URL)
- `headers: list<header-pair>` (authentication/metadata)
- `timeout-ms: u32` (export timeout)
- `format: export-format` (serialization format)

**export-format variant**
- `otlp-proto` (OTLP protobuf)
- `otlp-json` (OTLP JSON)

**header-pair record**
- `key: string`
- `value: string`

### Export Data Structures
**telemetry-batch record**
- `resource: resource` (source identification)
- `instrumentation-scopes: list<instrumentation-scope-data>` (grouped telemetry)

**instrumentation-scope-data record**
- `scope: instrumentation-scope` (scope identification)
- `spans: list<span-data>` (trace data)
- `logs: list<log-record>` (log data)
- `metrics: list<measurement>` (metric data)

**export-result variant**
- `success` (all data exported)
- `failure(string)` (complete failure with reason)
- `partial-failure(export-error)` (some data failed)

**export-error record**
- `failed-count: u32` (number of failed items)
- `error-message: string` (failure description)

### Export Interfaces
**telemetry-exporter interface**
- `export-batch: func(batch: telemetry-batch) -> export-result`
- `shutdown: func() -> bool`
- `force-flush: func() -> bool`

## 5. Context Propagation (context.wit)

### Context Propagation for Direct Calls
**context-propagation interface**
- `extract-context: func(carriers: list<context-carrier>) -> option<span-context>`
- `inject-context: func(context: span-context, carriers: list<context-carrier>) -> list<context-carrier>`

**context-carrier record** (for component boundaries)
- `key: string` (context field name)
- `value: string` (serialized context value)

## 6. World Definitions & Component Composition (world.wit)

### Package Declaration
```wit
package wasi:otel-sdk@1.0.0;
```

### Interface Dependencies & Transitive Imports
Following Component Model transitive import rules:

#### Core Interface Structure
```wit
interface types {
  /// All core types defined here to avoid transitive dependencies
  record span-context {
    trace-id: list<u8>,
    span-id: list<u8>,
    trace-flags: u8,
    trace-state: string,
    is-remote: bool,
  }

  record span-data {
    name: string,
    context: span-context,
    /// Additional fields...
  }
}

interface api {
  use types.{span-context, span-data, attribute};
  /// API interfaces that depend on types
}

interface export {
  use types.{span-data, log-record, measurement};
  use api.{telemetry-batch, instrumentation-scope-data};
  /// Export interfaces with controlled dependencies
}
```

### World Definitions

#### Primary SDK Component World
```wit
world telemetry-sdk {
  /// Configuration imports (external)
  import config: interface {
    use types.{telemetry-config, resource};
    get-config: func() -> telemetry-config;
  }

  /// Export core providers (primary component exports)
  export tracer-provider: interface {
    use types.{span-context, span-data, attribute};
    get-tracer: func(name: string, version: option<string>) -> tracer;
  }

  export logger-provider: interface {
    use types.{log-record, any-value, attribute};
    get-logger: func(name: string, version: option<string>) -> logger;
  }

  export meter-provider: interface {
    use types.{measurement, metric-value, attribute};
    get-meter: func(name: string, version: option<string>) -> meter;
  }

  /// Export telemetry exporter
  export telemetry-exporter: interface {
    use export.{telemetry-batch, export-result};
    export-batch: func(batch: telemetry-batch) -> export-result;
    shutdown: func() -> bool;
  }
}
```

#### Instrumented Application World
```wit
world instrumented-app {
  /// Import telemetry providers (from SDK component)
  import wasi:otel-sdk/tracer-provider@1.0.0;
  import wasi:otel-sdk/logger-provider@1.0.0;
  import wasi:otel-sdk/meter-provider@1.0.0;

  /// Export application interfaces with context propagation
  export app-service: interface {
    use wasi:otel-sdk/types@1.0.0.{span-context};

    process-request: func(
      data: string,
      trace-context: option<span-context>
    ) -> result<string, string>;

    health-check: func() -> string;
  }
}
```

#### Composed Application World
```wit
world telemetry-enabled-app {
  /// Transitive imports - SDK requirements flow through
  import config: interface {
    use wasi:otel-sdk/types@1.0.0.{telemetry-config};
    get-config: func() -> telemetry-config;
  }

  /// Application exports (primary component exports only)
  export app-service: interface {
    use wasi:otel-sdk/types@1.0.0.{span-context};

    process-request: func(
      data: string,
      trace-context: option<span-context>
    ) -> result<string, string>;
  }
}
```

### Transitive Import Management

#### Critical Component Model Rules
1. **Primary Component Exports Only**: Composed components export only primary component interfaces
2. **Transitive Import Resolution**: `use` statements create transitive imports in final component
3. **Interface Aggregation**: Primary component must import AND re-export dependency interfaces
4. **Package Namespace Preservation**: Transitive imports maintain full package names

#### Interface Aggregation Pattern
For SDK component to export interfaces from multiple internal components:

```wit
/// In telemetry-sdk world
export tracer-provider: interface {
  use wasi:otel-sdk/types@1.0.0.{span-context, attribute};

  /// Re-export from internal tracer implementation
  get-tracer: func(name: string) -> tracer;
}

/// Internal implementation delegates to dependency components
```

#### Dependency Chain Example
```
instrumented-app world imports:
├── wasi:otel-sdk/tracer-provider@1.0.0
├── wasi:otel-sdk/logger-provider@1.0.0
└── wasi:otel-sdk/meter-provider@1.0.0

Each provider interface uses:
├── wasi:otel-sdk/types@1.0.0 (transitive import)
├── wasi:otel-sdk/api@1.0.0 (transitive import)
└── wasi:otel-sdk/export@1.0.0 (transitive import)

Final component automatically imports:
├── wasi:otel-sdk/types@1.0.0
├── wasi:otel-sdk/api@1.0.0
├── wasi:otel-sdk/export@1.0.0
├── wasi:otel-sdk/tracer-provider@1.0.0
├── wasi:otel-sdk/logger-provider@1.0.0
└── wasi:otel-sdk/meter-provider@1.0.0
```

### Composition Strategy

#### Development Approach
1. **Interface-First Design**: Define all interfaces before implementation
2. **Dependency Minimization**: Reduce transitive import surface area
3. **Type Centralization**: Common types in single `types` interface
4. **Namespace Consistency**: Use full package names in `use` statements

#### Testing Composition
```bash
# Validate individual interfaces
wasm-tools component wit wit/package/otel-wasm/types.wit

# Test world composition
wasm-tools component wit wit/package/otel-wasm/world.wit

# Validate transitive imports in composed component
wac compose telemetry-app.wac --dry-run
```

## Design Principles & Constraints

### WIT Ownership Patterns
- Use **resources** for stateful telemetry objects (spans, instruments)
- Use **records** for data transfer (span-data, log-record, measurement)
- Use **variants** for type-safe configuration and error handling
- Follow **borrow** patterns for temporary access to resources

### WASI-Inspired Resource Lifecycle Management
Following patterns established in `wasi:http` and `wasi:keyvalue`:

**Static Finish Methods**
- All telemetry resources have `finish: static func(this: resource) -> data` methods
- `finish` methods consume the resource (transfer ownership) and return collected data
- Resources dropped without calling `finish` are treated as errors/incomplete telemetry

**Per-Invocation Collection Pattern**
- Spans accumulate events/attributes until `finish` is called
- Instruments accumulate measurements until `finish` is called
- `finish` methods return complete telemetry data for export
- Enables efficient per-invocation batching

**Resource Consumption Rules**
- Telemetry resources can only be `finish`ed once (similar to HTTP body consumption)
- Child resources (events, measurements) must be finalized before parent components terminate
- Proper resource lifecycle ensures telemetry integrity and prevents data loss

### Memory Optimization
- Minimize allocations through efficient data structures
- Use option types to avoid unnecessary memory usage
- Compact attribute storage for common cases
- Lazy evaluation patterns where appropriate

### Edge Computing Constraints
- No long-running background processes
- Synchronous export before component termination
- Direct function call context propagation
- Per-invocation batching and state management

### OpenTelemetry Compliance
- Align data structures with OpenTelemetry semantic conventions
- Support W3C TraceContext standard (without HTTP headers)
- Maintain compatibility with OTLP protocol requirements
- Follow OpenTelemetry API patterns where applicable

## Validation Requirements

### Compilation Validation
- All WIT files must compile with `wasm-tools component wit`
- Interfaces must be composable using `wac compose`
- Resource ownership must follow Component Model patterns
- Type definitions must be consistent across files

### Functional Validation
- Span context propagation through direct calls
- Trace correlation between spans and logs
- Proper attribute type handling and validation
- Export batch formation and serialization

### Compatibility Validation
- Data structures align with OpenTelemetry specification
- OTLP export compatibility with standard backends
- Component composition with existing WASM toolchain
- Performance characteristics suitable for edge environments

## Implementation Dependencies

### Prerequisites
- WebAssembly Component Model toolchain (wasm-tools, wac)
- Understanding of OpenTelemetry semantic conventions
- OTLP protocol specification for export compatibility
- WIT language specification and best practices

### External Dependencies
- No external WIT dependencies initially
- Self-contained interface definitions
- Extensible for future protocol support
- Compatible with standard Component Model patterns