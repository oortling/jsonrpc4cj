package jsonrpc

import stdx.encoding.json.*
import std.collection.*

// Handler interface for processing JSON-RPC requests
public interface JsonRpcHandler {
    // Handle a JSON-RPC request and return a response
    func handleRequest(request: JsonRpcRequest): JsonRpcResponse

    // Handle a JSON-RPC notification (no response expected)
    func handleNotification(notification: JsonRpcNotification): Unit
}

// Simple method-based JSON-RPC handler
public class SimpleJsonRpcHandler <: JsonRpcHandler {
    let methodHandlers = HashMap<String, (Option<JsonValue>) -> JsonValue>()
    let notificationHandlers = HashMap<String, (Option<JsonValue>) -> Unit>()

    public init() {}

    // Register a method handler
    public func registerMethod(method: String, handler: (Option<JsonValue>) -> JsonValue): Unit {
        methodHandlers[method] = handler
    }

    // Register a notification handler
    public func registerNotification(method: String, handler: (Option<JsonValue>) -> Unit): Unit {
        notificationHandlers[method] = handler
    }

    public func handleRequest(request: JsonRpcRequest): JsonRpcResponse {
        match (methodHandlers.get(request.method)) {
            case Some(handler) => (try {
                let result = handler(request.params)
                JsonRpcParser.createSuccessResponse(result, request.id)
            } catch (e: Exception) {
                JsonRpcParser.createInternalErrorResponse(request.id, message: "Handler error: ${e}")
            })
            case None => JsonRpcParser.createMethodNotFoundResponse(request.id)
        }
    }

    public func handleNotification(notification: JsonRpcNotification): Unit {
        match (notificationHandlers.get(notification.method)) {
            case Some(handler) => (try {
                handler(notification.params)
            } catch (e: Exception) {
                // Notifications don't send error responses, just log or ignore
                println("Error handling notification '${notification.method}': ${e}")
            })
            case None => 
                // Method not found for notification - just ignore silently
                ()
        }
    }
}

// JSON-RPC server for processing messages
public class JsonRpcServer {
    let handler: JsonRpcHandler
    let parser = JsonRpcParser()

    public init(handler: JsonRpcHandler) {
        this.handler = handler
    }

    // Process a JSON-RPC message string and return response string (if any)
    public func processMessage(jsonStr: String): Option<String> {
        match (parser.parse(jsonStr)) {
            case Success(JsonRpcMessage.Request(req)) => 
                let response = handler.handleRequest(req)
                Some(response.toString())
            case Success(JsonRpcMessage.Notification(notif)) => 
                handler.handleNotification(notif)
                None // Notifications don't return responses
            case Success(JsonRpcMessage.Response(_)) => 
                // This is a response message, not something to process
                None
            case ParseError(_) => 
                let errorResponse = JsonRpcParser.createParseErrorResponse()
                Some(errorResponse.toString())
            case InvalidMessage(_) => 
                let errorResponse = JsonRpcParser.createInvalidRequestResponse()
                Some(errorResponse.toString())
        }
    }

    // Process multiple messages (batch request)
    public func processBatchMessage(jsonStr: String): Option<String> {
        let jsonValue = try {
            JsonValue.fromStr(jsonStr)
        } catch (e: Exception) {
            let errorResponse = JsonRpcParser.createParseErrorResponse()
            return Some(errorResponse.toString())
        }

        match (jsonValue.kind()) {
            case JsonKind.JsArray => ()
            case _ => 
                // Single message
                return processMessage(jsonStr)
        }

        let batch = jsonValue.asArray()
        if (batch.size() == 0) {
            let errorResponse = JsonRpcParser.createInvalidRequestResponse()
            return Some(errorResponse.toString())
        }

        var responses = ArrayList<JsonRpcResponse>()
        
        for (i in 0..batch.size()) {
            match (batch.get(i)) {
                case Some(item) => 
                    match (parser.parseFromJsonValue(item)) {
                        case Success(JsonRpcMessage.Request(req)) => 
                            responses.add(handler.handleRequest(req))
                        case Success(JsonRpcMessage.Notification(notif)) => 
                            handler.handleNotification(notif)
                            // Don't add to responses for notifications
                        case Success(JsonRpcMessage.Response(_)) => 
                            // Response in batch is invalid
                            responses.add(JsonRpcParser.createInvalidRequestResponse())
                        case ParseError(_) => 
                            responses.add(JsonRpcParser.createParseErrorResponse())
                        case InvalidMessage(_) => 
                            responses.add(JsonRpcParser.createInvalidRequestResponse())
                    }
                case None => 
                    responses.add(JsonRpcParser.createInvalidRequestResponse())
            }
        }

        if (responses.size == 0) {
            // All were notifications
            return None
        }

        // Build batch response
        var responseArray = JsonArray()
        for (resp in responses) {
            responseArray.add(resp.toJsonValue())
        }
        return Some(responseArray.toString())
    }
}