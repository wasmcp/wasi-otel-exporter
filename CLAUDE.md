# WebAssembly Component Model & WIT Understanding

## Overview
This document distills the key concepts of the WebAssembly Component Model (WASM-CM) and WIT (WebAssembly Interface Types), focusing on ownership semantics, resource management, and their influence on component design patterns.

## Core Technologies & Ownership Model

### WebAssembly Component Model Fundamentals

#### WIT Variants
**Ownership & Memory Semantics:**
- Variants in WIT are value types following Rust-like ownership semantics
- When variants cross component boundaries, ownership is transferred (moved, not copied)
- Each variant instance owned by exactly one component at a time
- Enforces compile-time type checking with exhaustive case handling
- More robust than C-style tagged unions - WIT manages both tag and data shape

**Example:**
```wit
variant otel-provider {
    grafana(grafana-config),    // Case with associated data
    jaeger(jaeger-config),      // Another case with data
    disabled,                   // Simple case, no data
}
```

#### WIT Resources & Handles
**Handle Ownership Model:**
- Resources are **opaque handles** to entities existing outside components
- Handles represent **ownership relationships** - owner controls resource lifetime
- `borrow<resource>` creates temporary, non-owning references for function calls
- Owned resources automatically destroyed when owner drops them
- Handle tables manage resource identity mapping between components

**Cross-Component Safety:**
- Enables safe resource sharing without exposing internal representation
- Component boundaries enforced - no raw memory access across components
- Lifetime management explicit through ownership transfer
- Prevents use-after-free and double-free bugs

#### Rust Ownership Influence
**Three Core Rules:**
1. Each value has exactly one owner
2. Only one owner at a time
3. When owner goes out of scope, value is dropped

**Memory Safety Benefits:**
- Single owner principle prevents memory bugs
- Scope-based cleanup ensures deterministic resource deallocation
- Move semantics prevent accidental copying of expensive resources
- Zero-cost abstraction - compile-time ownership checking

## WIT Resources & Handles

### Resources
A resource is a handle to some entity that exists outside of the component. Resources describe entities that can't or shouldn't be copied: entities that should be passed by reference rather than by value. Components can pass resources to each other via a handle. They can pass ownership of resources, or pass non-owned references to resources.

Unlike other WIT types, which are simply plain data, resources only expose behavior through methods. Resources can be thought of as objects that implement an interface. ("Interface" here is used in the object-oriented programming sense, not in the sense of a WIT interface.)

For example, we could model a blob (binary large object) as a resource. The following WIT defines the blob resource type, which contains a constructor, two methods, and a static function:

```wit
resource blob {
    constructor(init: list<u8>);
    write: func(bytes: list<u8>);
    read: func(n: u32) -> list<u8>;
    merge: static func(lhs: blob, rhs: blob) -> blob;
}
```

As shown in the blob example, a resource can contain:

- **methods**: functions that implicitly take a self (AKA this) parameter that is a handle. (Some programming languages use the this keyword instead of self.) read and write are methods.
- **static functions**: functions which do not have an implicit self parameter but are meant to be nested in the scope of the resource type, similarly to static functions in C++ or Java. merge is a static function.
- **at most one constructor**: a function that is syntactic sugar for a function returning a handle of the containing resource type. The constructor is declared with constructor.

A method can be rewritten to be a function with a borrowed self parameter, and a constructor can be rewritten to a function that returns a value owned by the caller. For example, the blob resource above could be approximated as:

```wit
resource blob;
blob-constructor: func(bytes: list<u8>) -> blob;
blob-write: func(self: borrow<blob>, bytes: list<u8>);
blob-read: func(self: borrow<blob>, n: u32) -> list<u8>;
blob-merge: static func(lhs: blob, rhs: blob) -> blob;
```

When a resource type name is wrapped with borrow<...>, it stands for a "borrowed" resource. A borrowed resource represents a temporary loan of a resource from the caller to the callee for the duration of the call. In contrast, when the owner of an owned resource drops that resource, the resource is destroyed.

### Handles
There are two types of handles in WIT: "owned" handles and "borrowed" handles. Owned handles represent the passing of unique ownership of a resource between two components. When the owner of an owned handle drops that handle, the resource is destroyed. In contrast, a borrowed handle represents a temporary loan of a handle from the caller to the callee for the duration of the call.

The syntax for handles is:
```wit
handle ::= id
         | 'borrow' '<' id '>'
```

The id case denotes an owned handle, where id is the name of a preceding resource item. Thus, the "default" way that resources are passed between components is via transfer of unique ownership.

The resource method syntax defined above is syntactic sugar that expands into separate function items that take a first parameter named self of type borrow. For example, the compound definition:

```wit
resource file {
    read: func(n: u32) -> list<u8>;
}
```

is expanded into:

```wit
resource file
%[method]file.read: func(self: borrow<file>, n: u32) -> list<u8>;
```

where `%[method]file.read` is the desugared name of a method according to the Component Model's definition of name.

## Transitive Imports and Worlds

A `use` statement is not implemented by copying type information around but instead retains that it's a reference to a type defined elsewhere. This representation is plumbed all the way through to the final component, meaning that used types have an impact on the structure of the final generated component.

For example this document:

```wit
package local:demo;

interface shared {
    record metadata {
      // ...
    }
}

world my-world {
    import host: interface {
      use shared.{metadata};

      get: func() -> metadata;
    }
}
```

would generate this component:

```wasm
(component
  (import "local:demo/shared" (instance $shared
    (type $metadata (record (; ... ;)))
    (export "metadata" (type (eq $metadata)))
  ))
  (alias export $shared "metadata" (type $metadata_from_shared))
  (import "host" (instance $host
    (export $metadata_in_host "metadata" (type (eq $metadata_from_shared)))
    (export "get" (func (result $metadata_in_host)))
  ))
)
```

Here it can be seen that despite the world only listing `host` as an import the component additionally imports a `local:demo/shared` interface. This is due to the fact that the `use shared.{ ... }` implicitly requires that `shared` is imported into the component as well.

Note that the name "local:demo/shared" here is derived from the name of the interface plus the package name `local:demo`.

For exported interfaces, any transitively used interface is assumed to be an import unless it's explicitly listed as an export. For example, here `w1` is equivalent to `w2`:

```wit
interface a {
    resource r;
}
interface b {
    use a.{r};
    foo: func() -> r;
}

world w1 {
    export b;
}
world w2 {
    import a;
    export b;
}
```

## WIT Design Patterns

### Variant-Based Type-Safe Configuration
```wit
// Variants enable compile-time type safety and dead code elimination
variant provider-type {
    grafana(grafana-config),    // Case with associated data
    jaeger(jaeger-config),      // Another case with data
    disabled,                   // Simple case, no data
}

record grafana-config {
    endpoint: string,
    api-key: string,
    // All external configuration passed in via variant
}
```

### Resource Ownership Patterns
```wit
// Resources represent owned entities with explicit lifecycle
resource managed-entity {
    constructor(name: string, config: option<entity-config>);

    // Mutating methods require ownership
    add-data: func(data: string);

    // Read-only access via borrowing
    get-info: func() -> entity-info;

    // Explicit cleanup with ownership transfer
    finish: func();  // Consumes self
}

// Clear ownership transfer semantics
interface entity-manager {
    create-entity: func(name: string) -> managed-entity;    // Returns ownership

    // Borrow for temporary access (doesn't transfer ownership)
    set-current: func(entity: borrow<managed-entity>);

    // Transfer ownership to caller
    get-current: func() -> option<managed-entity>;
}
```

## Critical Component Model Rules

### Composition Fundamentals
**Source**: [WebAssembly Component Model Documentation](https://component-model.bytecodealliance.org/composing-and-distributing/composing.html)

1. **Primary vs Dependency Components**:
   - Composition is **asymmetrical** - not just "gluing components together"
   - Takes a **primary component** with imports and satisfies them using **dependency components**
   - The composed component exports **only the primary component's exports**
   - Dependency component exports become **internal implementation details**

2. **Export Rules**:
   - The composed component exports the same exports as the PRIMARY component
   - The composed component does NOT export the exports of the dependency components
   - **Critical**: Cannot export interfaces directly from dependency components

3. **Interface Requirements**:
   - Composition happens at the level of interfaces
   - All imports/exports must be defined by interfaces, not direct functions
   - Version matching is critical between imports and exports

### Interface Aggregation Pattern
When a composed component needs to export interfaces from multiple components:

1. **Primary component** must import AND export all required interfaces
2. **Primary component** acts as a "pass-through" or "aggregator"
3. **Implementation**: Primary component implements Guest traits that delegate to imported implementations

## Memory Safety & Performance Benefits

### Type Safety
- Cannot accidentally pass Grafana config to Jaeger provider
- Compilation fails for unsupported provider/protocol combinations
- Variant matching ensures all cases are handled exhaustively

### Memory Efficiency
- Only selected provider's code is linked into final binary
- Configuration data sized exactly for chosen provider
- No runtime polymorphism overhead
- Zero-cost abstraction through compile-time provider selection

### Resource Safety
- Handle-based resource management prevents resource leaks
- Clear ownership chains prevent use-after-free bugs
- Component boundaries enforce memory isolation
- Deterministic cleanup through scope-based resource management

## Practical Design Implications

### Configuration Ownership Patterns
**Clean ownership flow for component configuration:**
1. **User Component** reads external config, creates variant data
2. **Consumer Component** calls config function → **moves** ownership
3. **Consumer** passes config to **Implementation** → **moves** ownership again
4. **Implementation** owns config for entire lifecycle
5. No shared mutable state - each component owns its data

### Component Composition Benefits
**WAC Dead Code Elimination:**
- WAC analyzes variant usage and eliminates unused code paths
- If user doesn't export optional interfaces, entire subsystems dropped
- Compile-time optimization based on actual component usage
- Zero runtime overhead for unused functionality

### Generic Implementation Pattern
```rust
// Component routing based on variants
impl Guest for Component {
    fn process_data(data: &DataImpl) {
        let config = user_config::get_config();

        // Route to appropriate implementation based on variant
        match (&config.provider, &config.protocol) {
            (Provider::TypeA(cfg), Protocol::FormatX(fmt)) => {
                let serialized = protocols::format_x::serialize(data, fmt);
                providers::type_a::send(serialized, cfg);
            },
            (Provider::TypeB(cfg), Protocol::FormatY(fmt)) => {
                let serialized = protocols::format_y::serialize(data, fmt);
                providers::type_b::send(serialized, cfg);
            },
            // Compiler ensures all cases handled
        }
    }
}
```

## Debug Commands & Tools

### Component Analysis
```bash
# Inspect component WIT interfaces
wasm-tools component wit component.wasm

# Validate composition
wac compose composition.wac --dry-run
```

## Source Documentation References

### Core WebAssembly Component Model Documentation
- **WIT Variants**: https://component-model.bytecodealliance.org/design/wit.html#variants
- **WIT Resources**: https://component-model.bytecodealliance.org/design/wit.html#resources
- **Component Model Design**: https://component-model.bytecodealliance.org/design/component-model-concepts.html
- **Component Composition**: https://component-model.bytecodealliance.org/composing-and-distributing/composing.html
- **WIT MVP Specification**: https://github.com/WebAssembly/component-model/blob/main/design/mvp/WIT.md
- **WIT Handles Documentation**: https://github.com/WebAssembly/component-model/blob/main/design/mvp/WIT.md#handles

### Rust Ownership System
- **Rust Ownership Fundamentals**: https://doc.rust-lang.org/book/ch04-01-what-is-ownership.html
- **Borrowing and References**: https://doc.rust-lang.org/book/ch04-02-references-and-borrowing.html
- **The Slice Type**: https://doc.rust-lang.org/book/ch04-03-slices.html

### WebAssembly Component Model Tools
- **WAC (WebAssembly Compositions)**: https://github.com/bytecodealliance/wac
- **WAC Language Guide**: https://github.com/bytecodealliance/wac/blob/main/LANGUAGE.md
- **wasm-tools**: https://github.com/bytecodealliance/wasm-tools

### Additional Resources
- **Component Model Repository**: https://github.com/WebAssembly/component-model
- **Bytecode Alliance Component Model**: https://component-model.bytecodealliance.org/
- **WASI Preview 2**: https://github.com/WebAssembly/WASI/tree/main/preview2

## Key Design Principles

1. **Variant-Based Type Safety**: Use variants for compile-time configuration validation
2. **Resource Ownership**: Clear ownership chains prevent memory bugs and resource leaks
3. **Borrowing for Temporary Access**: Use `borrow<resource>` for non-owning references
4. **External Configuration**: Variants accept all needed data from outside sources
5. **WAC Dead Code Elimination**: Unused code paths dropped during composition
6. **Zero-Cost Abstraction**: Compile-time optimization without runtime overhead
7. **Component Boundary Safety**: Handle-based resource management across boundaries

These patterns enable building type-safe, memory-efficient, and completely pluggable systems through the WebAssembly Component Model's ownership and composition semantics.