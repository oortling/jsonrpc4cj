# CLAUDE.md

This file provides guidance to Claude Code (claude.ai/code) when working with code in this repository.

## Project Overview

This is a JSON-RPC 2.0 library implementation written in the Cangjie programming language. It provides a complete, type-safe JSON-RPC protocol implementation supporting requests, responses, notifications, and batch operations.

## Build System and Commands

This project uses CJPM (Cangjie Package Manager) as its build system, configured in `cjpm.toml`:

### Essential Development Commands

- **Build the project**: `cjpm build`
- **Run tests**: `cjpm test`  
- **Run benchmarks**: `cjpm bench`
- **Run the executable**: `cjpm run`
- **Clean build artifacts**: `cjpm clean`

### Package Configuration

The project is configured as:
- Name: `jsonrpc`
- Version: `1.0.0`
- Output type: `static` (static library)
- CJC version: `1.0.0`
- Uses extended standard library (`stdx`) for JSON processing

## Architecture and Code Structure

### Core Components

The library follows a modular architecture with three main source files:

#### `src/message.cj` - Core Message Types
Contains the fundamental JSON-RPC 2.0 message structures:
- `RequestId` enum - handles string, number, or null IDs
- `JsonRpcRequest` struct - request messages with method, params, and id
- `JsonRpcResponse` struct - response messages with result or error
- `JsonRpcNotification` struct - notification messages (no id)
- `JsonRpcError` struct - standardized error objects

All message types provide:
- `toJsonValue()` and `toString()` for serialization
- `from(JsonValue)` static methods for deserialization
- Type-safe construction and validation

#### `src/parser.cj` - Message Parsing and Validation
Central parsing logic with:
- `JsonRpcParser` class - main parser with strict JSON-RPC 2.0 compliance
- `JsonRpcMessage` enum - discriminated union of all message types
- `ParseResult` enum - type-safe parsing results (Success/ParseError/InvalidMessage)
- Static factory methods for standard error responses (-32700 to -32603)

#### `src/server.cj` - Server Implementation
Server infrastructure providing:
- `JsonRpcHandler` interface - defines request/notification processing
- `SimpleJsonRpcHandler` class - HashMap-based method routing
- `JsonRpcServer` class - main server with single and batch message processing
- Support for method registration via function references
- Comprehensive error handling and response generation

### Key Design Patterns

1. **Type Safety**: Extensive use of Option types and pattern matching to eliminate null pointer errors
2. **Protocol Compliance**: Strict adherence to JSON-RPC 2.0 specification with proper validation
3. **Error Handling**: Complete error taxonomy with standard error codes and custom error support
4. **Extensibility**: Interface-based design allows custom handler implementations
5. **Batch Processing**: Full support for batch requests as specified in JSON-RPC 2.0

### Testing Architecture

Comprehensive test suite in `src/benchmark.cj` with three test categories:

1. **JsonRpcHelperTests** - Core function testing (7 test cases)
2. **JsonRpcServerTests** - Server functionality testing (6 test cases)  
3. **JsonRpcBatchTests** - Batch processing testing (3 test cases)
4. **Performance Benchmarks** - Extensive benchmarking across different scales

All tests use the Cangjie `unittest` framework with parametrized testing for scale analysis.

## Dependencies and Third-Party Integration

- **Core Dependency**: `stdx.encoding.json` for JSON processing
- **Collections**: `std.collection.HashMap` and `ArrayList` for data structures
- **Extended Library**: Uses Cangjie Extended Standard Library (stdx) located in `third_party/stdx/`

The extended library provides pre-compiled binaries and headers for:
- JSON encoding/decoding (`stdx.encoding.json`)
- HTTP networking (`stdx.net.http`)
- Cryptographic functions (`stdx.crypto`)
- Enhanced testing capabilities (`stdx.unittest`)

## Language-Specific Patterns

### Cangjie Language Features Used

1. **Pattern Matching**: Extensive use of `match` statements for type discrimination
2. **Option Types**: Safe null handling with `Option<T>` and `Some/None` patterns
3. **Enums with Data**: Rich enum types like `RequestId` and `JsonRpcMessage`
4. **Interfaces and Classes**: Clean separation of concerns with `JsonRpcHandler` interface
5. **Exception Handling**: `try/catch` blocks with proper error propagation
6. **Function Types**: First-class functions for method handlers `(Option<JsonValue>) -> JsonValue`

### Error Handling Strategy

The library implements a multi-layered error handling approach:
- **Parse Level**: `ParseResult` enum captures JSON and protocol errors
- **Protocol Level**: Standard JSON-RPC error codes with proper error objects
- **Application Level**: Exception handling in method handlers with error response generation
- **Batch Level**: Individual message error isolation within batch processing

## Development Workflow

When working on this codebase:

1. **Adding New Methods**: Register handlers via `SimpleJsonRpcHandler.registerMethod()`
2. **Custom Handlers**: Implement `JsonRpcHandler` interface for complex routing
3. **Testing Changes**: Always run `cjpm test` to ensure all 16 test cases pass
4. **Performance Impact**: Use `cjpm bench` to verify no performance regressions
5. **Protocol Compliance**: Ensure all changes maintain JSON-RPC 2.0 specification compliance

The library is designed for use as a dependency in larger Cangjie language server or RPC-based applications.