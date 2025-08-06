package jsonrpc

import stdx.encoding.json.*
import std.collection.*
import std.unittest.*
import std.unittest.testmacro.*

// Simple addition function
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

// Simple echo function
func echoValue(params: Option<JsonValue>): JsonValue {
    match (params) {
        case Some(p) => p
        case None => JsonNull()
    }
}

// Log notification handler (for testing purposes, we'll capture output)
var logOutput = ""
func logMessage(params: Option<JsonValue>): Unit {
    match (params) {
        case Some(p) => 
            if (let JsonKind.JsString <- p.kind()) {
                logOutput = "LOG: ${p.asString().getValue()}"
            }
        case _ => ()
    }
}

// Test class for JSON-RPC helper functions
@Test
class JsonRpcHelperTests {
    @BeforeEach
    func resetLogOutput() {
        logOutput = ""
    }

    @TestCase
    func testAddNumbers() {
        let paramsArray = JsonArray()
        paramsArray.add(JsonInt(5))
        paramsArray.add(JsonInt(3))
        
        let result = addNumbers(Some(paramsArray))
        match (result.kind()) {
            case JsonKind.JsInt => ()
            case _ => @Fail("Expected JsonKind.JsInt")
        }
        @Expect(result.asInt().getValue(), 8)
    }

    @TestCase  
    func testAddNumbersWithFloat() {
        let paramsArray = JsonArray()
        paramsArray.add(JsonFloat(5.5))
        paramsArray.add(JsonInt(2))
        
        let result = addNumbers(Some(paramsArray))
        match (result.kind()) {
            case JsonKind.JsInt => ()
            case _ => @Fail("Expected JsonKind.JsInt")
        }
        @Expect(result.asInt().getValue(), 7)
    }

    @TestCase
    func testAddNumbersInvalidParams() {
        @AssertThrows[Exception](addNumbers(None))
        
        let invalidParams = JsonString("invalid")
        @AssertThrows[Exception](addNumbers(Some(invalidParams)))
    }

    @TestCase
    func testEchoValue() {
        let testValue = JsonString("Hello World")
        let result = echoValue(Some(testValue))
        @Expect(result.toString(), testValue.toString())
    }

    @TestCase
    func testEchoValueNone() {
        let result = echoValue(None)
        match (result.kind()) {
            case JsonKind.JsNull => ()
            case _ => @Fail("Expected JsonKind.JsNull")
        }
    }

    @TestCase
    func testLogMessage() {
        let logParam = JsonString("Test message")
        logMessage(Some(logParam))
        @Expect(logOutput, "LOG: Test message")
    }

    @TestCase
    func testLogMessageInvalidParam() {
        let invalidParam = JsonInt(123)
        logMessage(Some(invalidParam))
        @Expect(logOutput, "")
    }
}

// Test class for JSON-RPC server functionality
@Test
class JsonRpcServerTests {
    let handler = SimpleJsonRpcHandler()
    var server = JsonRpcServer(SimpleJsonRpcHandler())

    @BeforeAll
    static func setupServer() {}

    @BeforeEach
    func setupHandlerAndServer() {
        logOutput = ""
        handler.registerMethod("add", addNumbers)
        handler.registerMethod("echo", echoValue)
        handler.registerNotification("log", logMessage)
        server = JsonRpcServer(handler)
    }

    @TestCase
    func testSimpleAddRequest() {
        let addRequest = "{\"jsonrpc\": \"2.0\", \"method\": \"add\", \"params\": [5, 3], \"id\": 1}"
        match (server.processMessage(addRequest)) {
            case Some(response) => 
                @Expect(response.contains("\"result\":8"), true)
                @Expect(response.contains("\"id\":1"), true)
            case None => @Fail("Expected response but got None")
        }
    }

    @TestCase
    func testEchoRequest() {
        let echoRequest = "{\"jsonrpc\": \"2.0\", \"method\": \"echo\", \"params\": \"Hello World\", \"id\": \"echo-1\"}"
        match (server.processMessage(echoRequest)) {
            case Some(response) => 
                @Expect(response.contains("\"result\":\"Hello World\""), true)
                @Expect(response.contains("\"id\":\"echo-1\""), true)
            case None => @Fail("Expected response but got None")
        }
    }

    @TestCase
    func testNotification() {
        let logNotification = "{\"jsonrpc\": \"2.0\", \"method\": \"log\", \"params\": \"This is a log message\"}"
        let result = server.processMessage(logNotification)
        @Expect(result.isSome(), false)
        @Expect(logOutput, "LOG: This is a log message")
    }

    @TestCase
    func testMethodNotFound() {
        let invalidRequest = "{\"jsonrpc\": \"2.0\", \"method\": \"nonexistent\", \"id\": 2}"
        match (server.processMessage(invalidRequest)) {
            case Some(response) => 
                @Expect(response.contains("\"error\""), true)
                @Expect(response.contains("-32601"), true)
                @Expect(response.contains("Method not found"), true)
            case None => @Fail("Expected error response but got None")
        }
    }

    @TestCase
    func testInvalidJson() {
        let invalidJson = "{\"jsonrpc\": \"2.0\", \"method\": \"add\", \"params\": [1, 2"
        match (server.processMessage(invalidJson)) {
            case Some(response) => 
                @Expect(response.contains("\"error\""), true)
                @Expect(response.contains("-32700"), true)
                @Expect(response.contains("Parse error"), true)
            case None => @Fail("Expected parse error response but got None")
        }
    }

    @TestCase
    func testManualMessageCreation() {
        let paramsArray = JsonArray()
        paramsArray.add(JsonInt(10))
        paramsArray.add(JsonInt(20))
        let manualRequest = JsonRpcRequest(
            RequestId.StringId("manual-1"),
            "add",
            params: Some(paramsArray)
        )
        match (server.processMessage(manualRequest.toString())) {
            case Some(response) => 
                @Expect(response.contains("\"result\":30"), true)
                @Expect(response.contains("\"id\":\"manual-1\""), true)
            case None => @Fail("Expected response but got None")
        }
    }
}

// Test class for batch requests
@Test
class JsonRpcBatchTests {
    let handler = SimpleJsonRpcHandler()
    var server = JsonRpcServer(SimpleJsonRpcHandler())

    @BeforeEach
    func setupServer() {
        logOutput = ""
        handler.registerMethod("add", addNumbers)
        handler.registerMethod("echo", echoValue)
        handler.registerNotification("log", logMessage)
        server = JsonRpcServer(handler)
    }

    @TestCase
    func testBatchRequest() {
        let batchRequest = "[{\"jsonrpc\": \"2.0\", \"method\": \"add\", \"params\": [1, 2], \"id\": \"1\"}, {\"jsonrpc\": \"2.0\", \"method\": \"echo\", \"params\": \"batch test\", \"id\": \"2\"}, {\"jsonrpc\": \"2.0\", \"method\": \"log\", \"params\": \"batch notification\"}]"
        match (server.processBatchMessage(batchRequest)) {
            case Some(response) => 
                @Expect(response.contains("\"result\":3"), true)
                @Expect(response.contains("\"result\":\"batch test\""), true)
                @Expect(response.contains("\"id\":\"1\""), true)
                @Expect(response.contains("\"id\":\"2\""), true)
            case None => @Fail("Expected batch response but got None")
        }
        @Expect(logOutput, "LOG: batch notification")
    }

    @TestCase
    func testEmptyBatchRequest() {
        let emptyBatch = "[]"
        match (server.processBatchMessage(emptyBatch)) {
            case Some(response) =>
                @Expect(response.contains("\"error\""), true)
                @Expect(response.contains("-32600"), true)
            case None => @Fail("Expected error response for empty batch")
        }
    }

    @TestCase
    func testBatchWithOnlyNotifications() {
        let notificationBatch = "[{\"jsonrpc\": \"2.0\", \"method\": \"log\", \"params\": \"notification 1\"}, {\"jsonrpc\": \"2.0\", \"method\": \"log\", \"params\": \"notification 2\"}]"
        let result = server.processBatchMessage(notificationBatch)
        @Expect(result.isSome(), false)
    }
}

// Benchmark tests for performance measurement
@Test
class JsonRpcBenchmarks {
    let handler = SimpleJsonRpcHandler()
    var server = JsonRpcServer(SimpleJsonRpcHandler())
    var result: Option<String> = None
    
    @BeforeAll
    static func setupBenchmarks() {}
    
    @BeforeEach
    func setupServerForBench() {
        logOutput = ""
        handler.registerMethod("add", addNumbers)
        handler.registerMethod("echo", echoValue)
        handler.registerNotification("log", logMessage)
        server = JsonRpcServer(handler)
    }

    @Strategy[size in [10, 100, 1000]]
    func generateJsonRequests(size: Int64): Array<String> {
        var requests = Array<String>(size, repeat: "")
        for (i in 0..size) {
            requests[i] = "{\"jsonrpc\": \"2.0\", \"method\": \"add\", \"params\": [${i}, ${i + 1}], \"id\": ${i}}"
        }
        return requests
    }

    @Strategy[size in [5, 10, 50]]
    func generateBatchRequests(size: Int64): Array<String> {
        var batches = Array<String>(size, repeat: "")
        for (i in 0..size) {
            var batchJson = "["
            for (j in 0..10) {  // Each batch contains 10 requests
                if (j > 0) {
                    batchJson += ", "
                }
                batchJson += "{\"jsonrpc\": \"2.0\", \"method\": \"add\", \"params\": [${j}, ${j + 1}], \"id\": \"${i}-${j}\"}"
            }
            batchJson += "]"
            batches[i] = batchJson
        }
        return batches
    }

    @Bench
    func benchSimpleAddition() {
        let params = JsonArray()
        params.add(JsonInt(42))
        params.add(JsonInt(58))
        let temp = addNumbers(Some(params))
        result = Some(temp.toString())
    }

    @Bench
    func benchEchoOperation() {
        let echoParam = JsonString("benchmark test string for echo operation")
        let temp = echoValue(Some(echoParam))
        result = Some(temp.toString())
    }

    @Bench
    func benchJsonParsing() {
        let jsonStr = "{\"jsonrpc\": \"2.0\", \"method\": \"add\", \"params\": [123, 456], \"id\": 999}"
        result = server.processMessage(jsonStr)
    }

    @Bench[requests in generateJsonRequests]
    func benchMultipleRequests(requests: Array<String>) {
        for (request in requests) {
            result = server.processMessage(request)
        }
    }

    @Bench[batches in generateBatchRequests]
    func benchBatchProcessing(batches: Array<String>) {
        for (batch in batches) {
            result = server.processBatchMessage(batch)
        }
    }

    @Bench
    func benchMessageCreation() {
        let paramsArray = JsonArray()
        paramsArray.add(JsonInt(100))
        paramsArray.add(JsonInt(200))
        let request = JsonRpcRequest(
            RequestId.NumberId(12345),
            "add",
            params: Some(paramsArray)
        )
        result = Some(request.toString())
    }

    @Bench
    func benchErrorResponse() {
        let invalidRequest = "{\"jsonrpc\": \"2.0\", \"method\": \"nonexistent\", \"id\": 999}"
        result = server.processMessage(invalidRequest)
    }

    @Bench
    func benchNotificationProcessing() {
        let notification = "{\"jsonrpc\": \"2.0\", \"method\": \"log\", \"params\": \"benchmark log message\"}"
        result = server.processMessage(notification)
    }

    @Bench
    func benchLargeParameterProcessing() {
        // Create a large array parameter
        let largeArray = JsonArray()
        for (i in 0..1000) {
            largeArray.add(JsonInt(i))
        }
        
        // Create a custom method that processes large arrays
        let customHandler = SimpleJsonRpcHandler()
        customHandler.registerMethod("process_array") { params =>
            match (params) {
                case Some(p) =>
                    if (let JsonKind.JsArray <- p.kind()) {
                        let array = p.asArray()
                        var sum: Int64 = 0
                        for (i in 0..array.size()) {
                            match (array.get(i)) {
                                case Some(item) =>
                                    if (let JsonKind.JsInt <- item.kind()) {
                                        sum += item.asInt().getValue()
                                    }
                                case _ => ()
                            }
                        }
                        JsonInt(sum)
                    } else {
                        throw Exception("Expected array parameter")
                    }
                case None => throw Exception("Missing parameters")
            }
        }
        
        let customServer = JsonRpcServer(customHandler)
        let request = JsonRpcRequest(
            RequestId.NumberId(1),
            "process_array", 
            params: Some(largeArray)
        )
        result = customServer.processMessage(request.toString())
    }
}

// Benchmark tests with different strategies and configurations
@Test
class JsonRpcAdvancedBenchmarks {
    let handler = SimpleJsonRpcHandler()
    var server = JsonRpcServer(SimpleJsonRpcHandler())
    var result: Option<String> = None
    
    @BeforeEach
    func setupAdvancedServer() {
        handler.registerMethod("add", addNumbers)
        handler.registerMethod("echo", echoValue)
        server = JsonRpcServer(handler)
    }

    @Strategy[complexity in [1, 10, 100]]
    func generateComplexRequests(complexity: Int64): GenerateEachInputProvider<String> {
        GenerateEachInputProvider { =>
            // Create nested JSON structures based on complexity
            var paramsJson = "["
            for (i in 0..complexity) {
                if (i > 0) { paramsJson += ", " }
                paramsJson += "${i}"
            }
            paramsJson += "]"
            "{\"jsonrpc\": \"2.0\", \"method\": \"add\", \"params\": ${paramsJson}, \"id\": ${complexity}}"
        }
    }

    @Bench[request in generateComplexRequests]
    func benchComplexRequestGeneration(request: String) {
        result = server.processMessage(request)
    }

    @Bench
    func benchWarmupComparison() {
        let simpleRequest = "{\"jsonrpc\": \"2.0\", \"method\": \"add\", \"params\": [1, 2], \"id\": 1}"
        result = server.processMessage(simpleRequest)
    }
}