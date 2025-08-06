package jsonrpc

import stdx.encoding.json.*

// Represents any JSON-RPC 2.0 message
public enum JsonRpcMessage {
    | Request(JsonRpcRequest)
    | Response(JsonRpcResponse) 
    | Notification(JsonRpcNotification)

    public func toString(): String {
        match (this) {
            case Request(req) => req.toString()
            case Response(resp) => resp.toString()
            case Notification(notif) => notif.toString()
        }
    }

    public func toJsonValue(): JsonValue {
        match (this) {
            case Request(req) => req.toJsonValue()
            case Response(resp) => resp.toJsonValue()
            case Notification(notif) => notif.toJsonValue()
        }
    }
}

// Result of parsing a JSON-RPC message
public enum ParseResult {
    | Success(JsonRpcMessage)
    | ParseError(String)
    | InvalidMessage(String)

    public func isSuccess(): Bool {
        match (this) {
            case Success(_) => true
            case _ => false
        }
    }

    public func getMessage(): Option<JsonRpcMessage> {
        match (this) {
            case Success(msg) => Some(msg)
            case _ => None
        }
    }

    public func getError(): Option<String> {
        match (this) {
            case ParseError(err) => Some(err)
            case InvalidMessage(err) => Some(err)
            case _ => None
        }
    }
}

// JSON-RPC protocol parser and handler
public class JsonRpcParser {
    public init() {}

    // Parse a JSON-RPC message from string
    public func parse(jsonStr: String): ParseResult {
        let jsonValue = try {
            JsonValue.fromStr(jsonStr)
        } catch (e: Exception) {
            return ParseError("Invalid JSON: ${e}")
        }

        return parseFromJsonValue(jsonValue)
    }

    // Parse a JSON-RPC message from JsonValue
    public func parseFromJsonValue(json: JsonValue): ParseResult {
        match (json.kind()) {
            case JsonKind.JsObject => ()
            case _ => return InvalidMessage("JSON-RPC message must be an object")
        }

        let obj = json.asObject()
        let fields = obj.getFields()

        // Check for jsonrpc field
        match (fields.get("jsonrpc")) {
            case Some(versionJson) => 
                match (versionJson.kind()) {
                    case JsonKind.JsString =>
                        if (versionJson.asString().getValue() != "2.0") {
                            return InvalidMessage("Invalid jsonrpc version, must be '2.0'")
                        }
                    case _ => return InvalidMessage("Invalid jsonrpc version, must be '2.0'")
                }
            case None => return InvalidMessage("Missing 'jsonrpc' field")
        }

        // Check for method field (indicates request or notification)
        match (fields.get("method")) {
            case Some(methodJson) => 
                match (methodJson.kind()) {
                    case JsonKind.JsString => ()
                    case _ => return InvalidMessage("Method field must be a string")
                }

                // Check if this is a request (has id) or notification (no id)
                if (fields.contains("id")) {
                    // This is a request
                    match (JsonRpcRequest.from(json)) {
                        case Some(req) => Success(JsonRpcMessage.Request(req))
                        case None => InvalidMessage("Invalid request format")
                    }
                } else {
                    // This is a notification
                    match (JsonRpcNotification.from(json)) {
                        case Some(notif) => Success(JsonRpcMessage.Notification(notif))
                        case None => InvalidMessage("Invalid notification format")
                    }
                }
            case None => 
                // This should be a response (has result or error, and id)
                if (!fields.contains("id")) {
                    return InvalidMessage("Response must have an id field")
                }

                let hasResult = fields.contains("result")
                let hasError = fields.contains("error")

                if (!hasResult && !hasError) {
                    return InvalidMessage("Response must have either result or error field")
                }

                if (hasResult && hasError) {
                    return InvalidMessage("Response cannot have both result and error fields")
                }

                match (JsonRpcResponse.from(json)) {
                    case Some(resp) => Success(JsonRpcMessage.Response(resp))
                    case None => InvalidMessage("Invalid response format")
                }
        }
    }

    // Create a success response
    public static func createSuccessResponse(result: JsonValue, id: RequestId): JsonRpcResponse {
        JsonRpcResponse(id, result: Some(result), error: None)
    }

    // Create an error response
    public static func createErrorResponse(error: JsonRpcError, id: RequestId): JsonRpcResponse {
        JsonRpcResponse(id, result: None, error: Some(error))
    }

    // Create a method not found error response
    public static func createMethodNotFoundResponse(id: RequestId): JsonRpcResponse {
        let error = JsonRpcError(-32601, "Method not found")
        createErrorResponse(error, id)
    }

    // Create an invalid params error response
    public static func createInvalidParamsResponse(id: RequestId): JsonRpcResponse {
        let error = JsonRpcError(-32602, "Invalid params")
        createErrorResponse(error, id)
    }

    // Create an internal error response
    public static func createInternalErrorResponse(id: RequestId, message!: String = "Internal error"): JsonRpcResponse {
        let error = JsonRpcError(-32603, message)
        createErrorResponse(error, id)
    }

    // Create a parse error response
    public static func createParseErrorResponse(): JsonRpcResponse {
        let error = JsonRpcError(-32700, "Parse error")
        JsonRpcResponse(RequestId.NullId, result: None, error: Some(error))
    }

    // Create an invalid request response
    public static func createInvalidRequestResponse(): JsonRpcResponse {
        let error = JsonRpcError(-32600, "Invalid Request")
        JsonRpcResponse(RequestId.NullId, result: None, error: Some(error))
    }
}