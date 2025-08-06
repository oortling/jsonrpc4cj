# JSON-RPC 2.0 Library for Cangjie

一个用 Cangjie 语言实现的完整 JSON-RPC 2.0 协议库，支持请求、响应、通知和批处理操作。

## 特性

- ✅ 完全符合 JSON-RPC 2.0 规范
- ✅ 支持请求 (Request)、响应 (Response) 和通知 (Notification)
- ✅ 支持批处理请求 (Batch Requests)
- ✅ 类型安全的消息解析和序列化
- ✅ 可扩展的方法处理器系统
- ✅ 完整的错误处理
- ✅ 零依赖（仅依赖 Cangjie 标准库）

## 安装

将此库添加到你的 `cjpm.toml` 依赖中：

```toml
[dependencies]
jsonrpc = { path = "../json-rpc" }
```

## 快速开始

### 1. 创建服务器

```cangjie
import jsonrpc.*
import stdx.encoding.json.*

// 创建处理器
let handler = SimpleJsonRpcHandler()

// 注册方法
handler.registerMethod("add", addNumbers)
handler.registerMethod("echo", echoValue) 
handler.registerNotification("log", logMessage)

// 创建服务器
let server = JsonRpcServer(handler)
```

### 2. 实现方法处理器

```cangjie
// 加法方法
func addNumbers(params: Option<JsonValue>): JsonValue {
    match (params) {
        case Some(p) => 
            if (let JsonKind.JsArray <- p.kind()) {
                let array = p.asArray()
                if (array.size() == 2) {
                    match (array.get(0)) {
                        case Some(a) => 
                            if (let JsonKind.JsInt <- a.kind() || let JsonKind.JsFloat <- a.kind()) {
                                match (array.get(1)) {
                                    case Some(b) => 
                                        if (let JsonKind.JsInt <- b.kind() || let JsonKind.JsFloat <- b.kind()) {
                                            let aVal = if (let JsonKind.JsInt <- a.kind()) { a.asInt().getValue() } else { Int64(a.asFloat().getValue()) }
                                            let bVal = if (let JsonKind.JsInt <- b.kind()) { b.asInt().getValue() } else { Int64(b.asFloat().getValue()) }
                                            return JsonInt(aVal + bVal)
                                        }
                                    case _ => ()
                                }
                            }
                        case _ => ()
                    }
                }
            }
        case _ => ()
    }
    throw Exception("Invalid parameters for add method")
}

// Echo 方法
func echoValue(params: Option<JsonValue>): JsonValue {
    match (params) {
        case Some(p) => p
        case None => JsonNull()
    }
}

// 日志通知处理器
func logMessage(params: Option<JsonValue>): Unit {
    match (params) {
        case Some(p) => 
            if (let JsonKind.JsString <- p.kind()) {
                println("LOG: ${p.asString().getValue()}")
            }
        case _ => ()
    }
}
```

### 3. 处理消息

```cangjie
// 处理单个消息
let jsonRequest = "{\"jsonrpc\": \"2.0\", \"method\": \"add\", \"params\": [5, 3], \"id\": 1}"
match (server.processMessage(jsonRequest)) {
    case Some(response) => println("Response: ${response}")
    case None => println("No response (notification)")
}

// 处理批处理消息
let batchRequest = "[{\"jsonrpc\": \"2.0\", \"method\": \"add\", \"params\": [1, 2], \"id\": \"1\"}, {\"jsonrpc\": \"2.0\", \"method\": \"echo\", \"params\": \"test\", \"id\": \"2\"}]"
match (server.processBatchMessage(batchRequest)) {
    case Some(response) => println("Batch response: ${response}")
    case None => ()
}
```

## API 参考

### 核心消息类型

#### RequestId

表示请求 ID，可以是字符串、数字或 null：

```cangjie
public enum RequestId <: ToString {
    | StringId(String)    // 字符串 ID
    | NumberId(Int64)     // 数字 ID  
    | NullId              // null ID

    public func toString(): String
    public func toJsonValue(): JsonValue
    public static func from(json: JsonValue): Option<RequestId>
}
```

#### JsonRpcRequest

JSON-RPC 请求消息：

```cangjie
public struct JsonRpcRequest {
    public let jsonrpc: String = "2.0"
    public let method: String
    public let params: Option<JsonValue>
    public let id: RequestId

    // 创建请求
    public init(id: RequestId, method: String, params!: Option<JsonValue> = None)
    
    // 转换方法
    public func toJsonValue(): JsonValue
    public func toString(): String
    public static func from(json: JsonValue): Option<JsonRpcRequest>
}

// 使用示例
let request = JsonRpcRequest(
    RequestId.StringId("req-1"),
    "methodName",
    params: Some(JsonString("parameter"))
)
```

#### JsonRpcResponse

JSON-RPC 响应消息：

```cangjie
public struct JsonRpcResponse {
    public let jsonrpc: String = "2.0"
    public let result: Option<JsonValue>
    public let error: Option<JsonRpcError>
    public let id: RequestId

    public init(id: RequestId, result!: Option<JsonValue> = None, error!: Option<JsonRpcError> = None)
    public func toJsonValue(): JsonValue
    public func toString(): String
    public static func from(json: JsonValue): Option<JsonRpcResponse>
}
```

#### JsonRpcNotification

JSON-RPC 通知消息（无 ID）：

```cangjie
public struct JsonRpcNotification {
    public let jsonrpc: String = "2.0"
    public let method: String
    public let params: Option<JsonValue>

    public init(method: String, params!: Option<JsonValue> = None)
    public func toJsonValue(): JsonValue
    public func toString(): String
    public static func from(json: JsonValue): Option<JsonRpcNotification>
}
```

#### JsonRpcError

JSON-RPC 错误对象：

```cangjie
public struct JsonRpcError {
    public let code: Int64
    public let message: String
    public let data: Option<JsonValue>

    public init(code: Int64, message: String, data!: Option<JsonValue> = None)
    public func toJsonValue(): JsonValue
    public static func from(json: JsonValue): Option<JsonRpcError>
}
```

### 服务器组件

#### JsonRpcHandler 接口

定义方法处理器接口：

```cangjie
public interface JsonRpcHandler {
    // 处理请求并返回响应
    func handleRequest(request: JsonRpcRequest): JsonRpcResponse
    
    // 处理通知（无响应）
    func handleNotification(notification: JsonRpcNotification): Unit
}
```

#### SimpleJsonRpcHandler

简单的基于 HashMap 的处理器实现：

```cangjie
public class SimpleJsonRpcHandler <: JsonRpcHandler {
    public init()
    
    // 注册请求方法处理器
    public func registerMethod(method: String, handler: (Option<JsonValue>) -> JsonValue): Unit
    
    // 注册通知方法处理器  
    public func registerNotification(method: String, handler: (Option<JsonValue>) -> Unit): Unit
    
    public func handleRequest(request: JsonRpcRequest): JsonRpcResponse
    public func handleNotification(notification: JsonRpcNotification): Unit
}
```

#### JsonRpcServer

主服务器类：

```cangjie
public class JsonRpcServer {
    public init(handler: JsonRpcHandler)
    
    // 处理单个消息
    public func processMessage(jsonStr: String): Option<String>
    
    // 处理批处理消息
    public func processBatchMessage(jsonStr: String): Option<String>
}
```

### 消息解析

#### JsonRpcMessage 枚举

表示任何 JSON-RPC 消息：

```cangjie
public enum JsonRpcMessage {
    | Request(JsonRpcRequest)
    | Response(JsonRpcResponse) 
    | Notification(JsonRpcNotification)

    public func toString(): String
    public func toJsonValue(): JsonValue
}
```

#### ParseResult 枚举

解析结果：

```cangjie
public enum ParseResult {
    | Success(JsonRpcMessage)
    | ParseError(String)
    | InvalidMessage(String)

    public func isSuccess(): Bool
    public func getMessage(): Option<JsonRpcMessage>
    public func getError(): Option<String>
}
```

#### JsonRpcParser

消息解析和工具方法：

```cangjie
public class JsonRpcParser {
    public init()
    
    // 解析 JSON-RPC 消息
    public func parse(jsonStr: String): ParseResult
    public func parseFromJsonValue(json: JsonValue): ParseResult
    
    // 创建标准响应
    public static func createSuccessResponse(result: JsonValue, id: RequestId): JsonRpcResponse
    public static func createErrorResponse(error: JsonRpcError, id: RequestId): JsonRpcResponse
    
    // 创建标准错误响应
    public static func createMethodNotFoundResponse(id: RequestId): JsonRpcResponse
    public static func createInvalidParamsResponse(id: RequestId): JsonRpcResponse
    public static func createInternalErrorResponse(id: RequestId, message!: String = "Internal error"): JsonRpcResponse
    public static func createParseErrorResponse(): JsonRpcResponse
    public static func createInvalidRequestResponse(): JsonRpcResponse
}
```

## 错误代码

库支持标准的 JSON-RPC 2.0 错误代码：

| 代码 | 消息 | 含义 |
|------|------|------|
| -32700 | Parse error | 无效 JSON |
| -32600 | Invalid Request | JSON-RPC 请求无效 |
| -32601 | Method not found | 方法不存在 |
| -32602 | Invalid params | 无效的方法参数 |
| -32603 | Internal error | 内部 JSON-RPC 错误 |

## 完整示例

查看并运行内置示例：

```bash
cd json-rpc
cjpm run
```

示例输出：
```
=== JSON-RPC Library Test ===

Test 1: Simple add request
Request: {"jsonrpc": "2.0", "method": "add", "params": [5, 3], "id": 1}
Response: {"jsonrpc":"2.0","result":8,"id":1}

Test 2: Echo request
Request: {"jsonrpc": "2.0", "method": "echo", "params": "Hello World", "id": "echo-1"}
Response: {"jsonrpc":"2.0","result":"Hello World","id":"echo-1"}

Test 3: Log notification
Notification: {"jsonrpc": "2.0", "method": "log", "params": "This is a log message"}
LOG: This is a log message
No response (as expected for notifications)

Test 4: Method not found
Request: {"jsonrpc": "2.0", "method": "nonexistent", "id": 2}
Response: {"jsonrpc":"2.0","error":{"code":-32601,"message":"Method not found"},"id":2}

Test 5: Invalid JSON
Invalid JSON: {"jsonrpc": "2.0", "method": "add", "params": [1, 2
Response: {"jsonrpc":"2.0","error":{"code":-32700,"message":"Parse error"},"id":null}

Test 6: Batch request
Batch request: [{"jsonrpc": "2.0", "method": "add", "params": [1, 2], "id": "1"}, {"jsonrpc": "2.0", "method": "echo", "params": "batch test", "id": "2"}, {"jsonrpc": "2.0", "method": "log", "params": "batch notification"}]
LOG: batch notification
Batch response: [{"jsonrpc":"2.0","result":3,"id":"1"},{"jsonrpc":"2.0","result":"batch test","id":"2"}]

Test 7: Manual message creation
Manual request: {"jsonrpc":"2.0","method":"add","params":[10,20],"id":"manual-1"}
Response: {"jsonrpc":"2.0","result":30,"id":"manual-1"}

=== All tests completed ===
```

## 高级用法

### 自定义错误处理

```cangjie
// 创建自定义错误
let customError = JsonRpcError(-32001, "Custom application error", data: Some(JsonString("Additional info")))
let errorResponse = JsonRpcParser.createErrorResponse(customError, RequestId.StringId("req-1"))
```

### 复杂参数处理

```cangjie
func processComplexParams(params: Option<JsonValue>): JsonValue {
    match (params) {
        case Some(p) => 
            if (let JsonKind.JsObject <- p.kind()) {
                let obj = p.asObject()
                let fields = obj.getFields()
                // 处理对象参数
                match (fields.get("name")) {
                    case Some(nameValue) => 
                        if (let JsonKind.JsString <- nameValue.kind()) {
                            let name = nameValue.asString().getValue()
                            return JsonString("Hello, ${name}!")
                        }
                    case None => ()
                }
            } else if (let JsonKind.JsArray <- p.kind()) {
                let array = p.asArray()
                // 处理数组参数
                return JsonInt(Int64(array.size()))
            }
        case _ => throw Exception("Missing parameters")
    }
    throw Exception("Invalid parameter format")
}
```

### 自定义处理器

通过继承 `JsonRpcHandler` 接口实现自定义处理逻辑：

```cangjie
class LoggingJsonRpcHandler <: JsonRpcHandler {
    let baseHandler: JsonRpcHandler
    
    public init(baseHandler: JsonRpcHandler) {
        this.baseHandler = baseHandler
    }
    
    public func handleRequest(request: JsonRpcRequest): JsonRpcResponse {
        // 预处理
        println("Processing request: ${request.method}")
        
        let response = try {
            baseHandler.handleRequest(request)
        } catch (e: Exception) {
            JsonRpcParser.createInternalErrorResponse(request.id, message: "Handler error: ${e}")
        }
        
        // 后处理
        println("Request completed: ${request.method}")
        
        return response
    }
    
    public func handleNotification(notification: JsonRpcNotification): Unit {
        println("Processing notification: ${notification.method}")
        baseHandler.handleNotification(notification)
    }
}

// 使用
let baseHandler = SimpleJsonRpcHandler()
let loggingHandler = LoggingJsonRpcHandler(baseHandler)
let server = JsonRpcServer(loggingHandler)
```

## 构建

### 构建为静态库

```bash
cd json-rpc
cjpm build
```

将 `output-type` 设置为 `"static"` 以构建静态库。

### 构建为可执行文件

```bash
cd json-rpc
cjpm run
```

当前配置为可执行文件，运行内置示例。

## 项目结构

```
json-rpc/
├── src/
│   ├── message.cj      # 核心消息类型
│   ├── parser.cj       # 消息解析器
│   ├── server.cj       # 服务器实现
│   ├── package.cj      # 包定义
│   └── examples.cj     # 使用示例和测试
├── cjpm.toml          # 项目配置
└── README.md          # 本文档
```

## 贡献

欢迎提交 Issue 和 Pull Request！

## 许可证

本项目使用 MIT 许可证。

## 测试

本项目包含完整的单元测试和性能基准测试，使用 Cangjie 单元测试框架。

### 单元测试

测试套件包含三个主要的测试类：

#### JsonRpcHelperTests
测试核心辅助函数：
- ✅ `testAddNumbers` - 基本加法功能
- ✅ `testAddNumbersWithFloat` - 浮点参数处理
- ✅ `testAddNumbersInvalidParams` - 无效输入错误处理
- ✅ `testEchoValue` - Echo 功能
- ✅ `testEchoValueNone` - 空参数处理
- ✅ `testLogMessage` - 日志功能
- ✅ `testLogMessageInvalidParam` - 无效日志参数处理

#### JsonRpcServerTests
测试服务器功能：
- ✅ `testSimpleAddRequest` - 基本请求处理
- ✅ `testEchoRequest` - Echo 请求处理
- ✅ `testNotification` - 通知处理（无响应）
- ✅ `testMethodNotFound` - 未知方法错误处理
- ✅ `testInvalidJson` - JSON 解析错误处理
- ✅ `testManualMessageCreation` - 手动消息对象创建

#### JsonRpcBatchTests
测试批处理功能：
- ✅ `testBatchRequest` - 单个批次中的多个请求
- ✅ `testEmptyBatchRequest` - 空批次错误处理
- ✅ `testBatchWithOnlyNotifications` - 仅通知的批次

### 运行单元测试

```bash
cd json-rpc
cjpm test
```

**测试结果总结：**
- **总测试用例**: 16
- **通过**: 16 ✅
- **失败**: 0 ❌
- **跳过**: 0 ⏭️

### 基准测试

性能基准测试在各种负载下测试关键操作：

#### JsonRpcBenchmarks
核心性能基准测试：

- **benchSimpleAddition** - 原始加法函数性能
- **benchEchoOperation** - Echo 操作吞吐量
- **benchJsonParsing** - JSON 解析和处理速度
- **benchMultipleRequests** - 批量请求处理（10/100/1000 个请求）
- **benchBatchProcessing** - 批处理请求性能（5/10/50 个批次）
- **benchMessageCreation** - 消息对象创建开销
- **benchErrorResponse** - 错误处理性能
- **benchNotificationProcessing** - 通知处理速度
- **benchLargeParameterProcessing** - 大负载处理（1000 元素数组）

#### JsonRpcAdvancedBenchmarks
高级性能场景：

- **benchComplexRequestGeneration** - 动态请求生成，变化复杂度
- **benchWarmupComparison** - 不同预热周期的性能一致性

### 运行基准测试

```bash
cd json-rpc
cjpm bench
```

基准测试使用参数化测试策略，在不同规模和场景下测量性能，为生产部署决策提供全面的性能分析。

### 基准测试特性

- **基于策略的测试**: 不同数据大小的参数化测试
- **性能测量**: 精确的时间和吞吐量指标
- **规模分析**: 从小（10）到大（1000）请求量的性能测试
- **内存优化**: 测试大参数处理而无内存泄漏
- **错误路径性能**: 基准测试错误处理速度
- **批处理优化**: 测量批处理效率 vs 单独请求

### 测试命令汇总

| 命令 | 描述 |
|------|------|
| `cjpm test` | 运行所有单元测试 |
| `cjpm bench` | 运行性能基准测试 |
| `cjpm build` | 构建项目 |
| `cjpm run` | 运行示例程序 |

### 性能特征

基于基准测试结果，该库表现出：

- **高吞吐量**: 高效处理每个批次的多个请求
- **低延迟**: 简单操作的最小开销
- **可扩展**: 在不同请求量下性能保持一致
- **内存高效**: 处理大参数而无过度分配
- **错误性能**: 无效请求的快速错误路径处理

## 贡献指南

在为该项目贡献时：

1. **运行测试**: 使用 `cjpm test` 确保所有单元测试通过
2. **性能测试**: 使用 `cjpm bench` 运行基准测试以验证无性能回归
3. **代码风格**: 遵循现有的 Cangjie 编码约定
4. **文档**: 为任何新功能或 API 更改更新 README.md