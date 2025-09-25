# WASM OpenTelemetry SDK Development Plan

## Project Overview
Create a WebAssembly Component Model SDK for OpenTelemetry focused on edge computing environments, supporting direct component communication with per-invocation telemetry collection and export.

## High-Level Work Areas

### 1. WIT Interface Definition & Data Models
**Scope:**
- Define core OpenTelemetry data types as WIT records/variants (SpanContext, Span, LogRecord, Measurement)
- Create API interfaces following Component Model patterns (Tracer, Logger, Meter, Exporters)
- Design attribute and metadata structures optimized for WASM

**Constraints:**
- Must align with OpenTelemetry semantic conventions
- Follow WIT ownership and resource management patterns
- Support direct component call patterns (no HTTP-based propagation)

**Boundaries:**
- Focus on core telemetry signals (traces, logs, metrics)
- Defer advanced features like complex sampling or resource detection
- Prioritize essential OpenTelemetry compatibility over full specification coverage

### 2. Component Architecture & Composition
**Scope:**
- Define primary/dependency component relationships for telemetry functionality
- Design per-invocation lifecycle management patterns
- Establish component composition and interface aggregation strategies

**Constraints:**
- Must follow WebAssembly Component Model composition rules
- No long-running state or background processes
- All telemetry must be collected and exported within single invocation scope

**Boundaries:**
- Edge-focused architecture patterns only
- Defer traditional server-side or long-running application patterns
- Focus on stateless, ephemeral execution environments

### 3. Context Propagation for Direct Calls
**Scope:**
- Design W3C TraceContext flow through component function parameters
- Implement parent-child span relationship management
- Create context extraction and injection for component boundaries

**Constraints:**
- Direct memory calls between components (no HTTP header parsing)
- Must maintain W3C TraceContext compatibility
- Context must flow seamlessly through component call chains

**Boundaries:**
- Focus on trace context propagation initially
- Defer baggage propagation and other OpenTelemetry context types
- Prioritize tracing use cases over metrics-only scenarios

### 4. Core Telemetry Implementation
**Scope:**
- Implement span lifecycle management (start, instrument, end)
- Create log-trace correlation mechanisms
- Build metrics collection and attribute handling
- Develop event timestamping and status management

**Constraints:**
- Memory efficient for resource-constrained edge environments
- Stateless operation per component invocation
- Must handle telemetry data validation and limits

**Boundaries:**
- Essential functionality only - defer advanced features
- No complex sampling algorithms initially
- Focus on correctness over performance optimization

### 5. Per-Invocation Export & Batching
**Scope:**
- Design telemetry accumulation during component invocation
- Implement synchronous export before component termination
- Create OTLP serialization and transport mechanisms
- Handle export failures and retry logic within invocation scope

**Constraints:**
- Synchronous export only - no background processes
- Must complete export before component instance terminates
- Batching limited to single invocation scope

**Boundaries:**
- OTLP protocol focus initially
- Defer other export formats (Jaeger, Zipkin, etc.)
- Simple export patterns - no complex buffering strategies

### 6. Integration & Validation
**Scope:**
- WASM toolchain integration with wac and wasm-tools
- End-to-end testing with real telemetry backends
- Example components demonstrating SDK usage
- Documentation and developer experience

**Constraints:**
- Must work within existing WebAssembly Component Model ecosystem
- Integration with standard WASM build and composition tools
- Validation against real OpenTelemetry collectors/backends

**Boundaries:**
- Core functionality validation focus
- Defer performance benchmarking and optimization
- Basic examples and documentation - not comprehensive tutorials

## Success Criteria
- WIT interfaces compile and compose correctly
- Components can propagate trace context through direct calls
- Telemetry exports successfully to OTLP-compatible backends
- SDK integrates with standard WASM toolchain (wac, wasm-tools)
- Example applications demonstrate real-world usage patterns