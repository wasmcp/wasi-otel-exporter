# WASI OpenTelemetry SDK

A WebAssembly Component Model implementation of the OpenTelemetry SDK optimized for edge computing environments.

### Current Phase

Phase 1 - Implementation and Specification Development

### Champions

- [To be determined based on project adoption]

### Portability Criteria

TODO before entering Phase 2.

## Table of Contents [if the explainer is longer than one printed page]

- [Introduction](#introduction)
- [Goals [or Motivating Use Cases, or Scenarios]](#goals-or-motivating-use-cases-or-scenarios)
- [Non-goals](#non-goals)
- [API walk-through](#api-walk-through)
  - [Use case 1](#use-case-1)
  - [Use case 2](#use-case-2)
- [Detailed design discussion](#detailed-design-discussion)
  - [[Tricky design choice 1]](#tricky-design-choice-1)
  - [[Tricky design choice 2]](#tricky-design-choice-2)
- [Considered alternatives](#considered-alternatives)
  - [[Alternative 1]](#alternative-1)
  - [[Alternative 2]](#alternative-2)
- [Stakeholder Interest & Feedback](#stakeholder-interest--feedback)
- [References & acknowledgements](#references--acknowledgements)

### Introduction

The WASI OpenTelemetry SDK provides a complete observability solution for WebAssembly components running in edge computing environments. This implementation follows the OpenTelemetry specification while optimizing for the unique constraints of WebAssembly's component model: per-invocation lifecycles, stateless execution, and deterministic resource cleanup.

The SDK supports all three core observability signals (traces, logs, metrics) with OTLP-compliant export capabilities, enabling seamless integration with existing OpenTelemetry infrastructure while leveraging the security, portability, and efficiency benefits of WebAssembly components.

### Goals

#### Primary Goals
- **Edge Computing Observability**: Enable comprehensive telemetry collection in edge computing environments where traditional OpenTelemetry SDKs don't fit due to resource constraints and execution model differences
- **WASM Component Integration**: Provide native WebAssembly Component Model interfaces that leverage WIT resources, handle ownership, and proper lifecycle management
- **OTLP Compliance**: Maintain full compatibility with OpenTelemetry Protocol (OTLP) to integrate seamlessly with existing observability infrastructure (Jaeger, Grafana, DataDog, etc.) with comprehensive authentication support (Basic Auth, OAuth2, OIDC)
- **Per-Invocation Efficiency**: Optimize for stateless, per-invocation telemetry collection and export patterns typical in serverless and edge computing

#### Motivating Use Cases

**Edge Function Observability**
- Serverless functions running on CDN edge nodes need lightweight telemetry
- Request tracing in distributed edge infrastructure

**Component Mesh Observability**
- Inter-service communication monitoring in WASM-based infrastructure
- Security and performance monitoring for component-to-component calls

### Non-goals

- **Long-running Application SDKs**: This implementation is not intended to replace traditional OpenTelemetry SDKs in long-running applications where persistent background processes, complex sampling strategies, and cross-request state management are beneficial

- **Full OpenTelemetry Feature Parity**: While maintaining OTLP compliance, certain OpenTelemetry specification features like asynchronous instruments and persistent callbacks are intentionally omitted due to edge computing constraints (see [omitted features documentation](.agent/1%20-%20wit/5%20-%20omitted-features.md))

- **Native WASI API Proposal**: This is an SDK implementation using existing WebAssembly Component Model patterns, not a proposal for new WASI APIs. It leverages WIT interfaces for component-to-component communication rather than system-level APIs

- **Multi-Runtime Compatibility**: Optimized specifically for WebAssembly Component Model environments; not designed for compatibility with traditional language runtimes or non-WASM execution environments

### API walk-through

API documentation and usage examples will be provided once the implementation is complete. See the [wit/](wit/) directory for current WIT interface specifications.

### Detailed design discussion

The WIT interface specifications can be found in the [wit/](wit/) directory. Key design decisions that shaped the API:

#### Component-Managed Context vs Parameter Passing

Traditional OpenTelemetry SDKs require explicit context parameter passing for distributed tracing. Our implementation leverages WebAssembly Component Model's instance-scoped execution to manage context automatically within component boundaries.

```wit
// Component-managed context (our approach)
start-span: func(tracer: tracer, name: string, kind: span-kind, ...) -> span;

// vs. Traditional explicit context passing (not used)
start-span-with-context: func(tracer: tracer, context: span-context, name: string, ...) -> span;
```

This design choice optimizes for edge computing's per-invocation model where context naturally exists within component instance scope, eliminating the need for explicit context threading through function calls.

#### Resource-Based Lifecycle Management

All telemetry resources follow WASI's resource ownership patterns with explicit `finish` methods for deterministic cleanup:

```wit
resource trace-exporter {
  export-spans: func(spans: list<span-data>, service-resource: otel-resource) -> export-result;
  finish: static func(this: trace-exporter) -> bool;  // Required - consumes handle
}
```

This ensures proper resource cleanup before component termination and aligns with WebAssembly's deterministic execution model.

#### Signal-Specific Export Architecture

Each observability signal (traces, logs, metrics) handles its own export independently, avoiding cross-signal dependencies:

- `trace.wit` exports to OTLP `/v1/traces`
- `logs.wit` exports to OTLP `/v1/logs`
- `metrics.wit` exports to OTLP `/v1/metrics`

This enables components to import only the signals they need, minimizing resource footprint while maintaining full OTLP compliance.

#### Comprehensive Authentication Support

The SDK provides type-safe authentication configuration through WIT variants, supporting all major authentication mechanisms used in production observability infrastructure:

```wit
variant auth-config {
  none,                           // No authentication
  basic(basic-auth-config),       // HTTP Basic Auth
  bearer(bearer-token-config),    // Bearer tokens
  oauth2(oauth2-config),          // OAuth2 client credentials
  oidc(oidc-config),             // OpenID Connect
  headers(list<header-pair>),     // Custom headers
}
```

This variant-based approach enables compile-time authentication validation while supporting diverse production deployment scenarios including cloud observability platforms, enterprise SIEM systems, and custom telemetry infrastructure.

### Considered alternatives

#### Existing WASI OpenTelemetry Implementation

**Alternative**: Build upon the existing [wasi-otel](https://github.com/calebschoepp/wasi-otel) implementation.

**Decision**: The existing implementation provides only basic tracing functionality without comprehensive signal support, export capabilities, or adherence to OpenTelemetry specification patterns. It lacks the architectural foundation needed for a complete observability solution.

**Current Approach**: Build a comprehensive implementation from scratch following OpenTelemetry specifications, WebAssembly Component Model best practices, and edge computing optimization patterns.

### Stakeholder Interest & Feedback

This project is currently in early development. Stakeholder feedback and implementation interest is welcome.

**Potential Implementation Areas:**
- WebAssembly runtime environments supporting Component Model
- Edge computing platforms utilizing WASM for serverless functions
- Service mesh implementations using WebAssembly components
- Observability tooling providers seeking edge computing integration

Please open issues or discussions in this repository to express interest or provide feedback.

### References & acknowledgements

**Technical References:**
- [OpenTelemetry Specification](https://opentelemetry.io/docs/specs/otel/)
- [WebAssembly Component Model](https://component-model.bytecodealliance.org/)
- [WIT (WebAssembly Interface Types)](https://component-model.bytecodealliance.org/design/wit.html)
- [OTLP Protocol Specification](https://opentelemetry.io/docs/specs/otlp/)

**Related Projects:**
- [wasi-otel](https://github.com/calebschoepp/wasi-otel) - Initial WASI OpenTelemetry exploration

This implementation builds upon the foundational work of the OpenTelemetry and WebAssembly communities.
