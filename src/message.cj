package jsonrpc

import stdx.encoding.json.*

// JSON-RPC 2.0 Request ID - can be string, number, or null
public enum RequestId <: ToString {
    | StringId(String)
    | NumberId(Int64) 
    | NullId

    public func toString(): String {
        match (this) {
            case StringId(s) => "\"${s}\""
            case NumberId(n) => "${n}"
            case NullId => "null"
        }
    }

    public func toJsonValue(): JsonValue {
        match (this) {
            case StringId(s) => JsonString(s)
            case NumberId(n) => JsonInt(n)
            case NullId => JsonNull()
        }
    }

    public static func from(json: JsonValue): Option<RequestId> {
        match (json.kind()) {
            case JsonKind.JsString => Some(StringId(json.asString().getValue()))
            case JsonKind.JsInt => Some(NumberId(json.asInt().getValue()))
            case JsonKind.JsFloat => Some(NumberId(Int64(json.asFloat().getValue())))
            case JsonKind.JsNull => Some(NullId)
            case _ => None
        }
    }
}

// JSON-RPC 2.0 Error object
public struct JsonRpcError {
    public let code: Int64
    public let message: String
    public let data: Option<JsonValue>

    public init(code: Int64, message: String, data!: Option<JsonValue> = None) {
        this.code = code
        this.message = message
        this.data = data
    }

    public func toJsonValue(): JsonValue {
        var obj = JsonObject()
        obj.put("code", JsonInt(code))
        obj.put("message", JsonString(message))
        if (let Some(d) <- data) {
            obj.put("data", d)
        }
        return obj
    }

    public static func from(json: JsonValue): Option<JsonRpcError> {
        match (json.kind()) {
            case JsonKind.JsObject => ()
            case _ => return None
        }
        let obj = json.asObject()
        let fields = obj.getFields()
        
        match (fields.get("code")) {
            case Some(codeJson) => 
                match (fields.get("message")) {
                    case Some(messageJson) => 
                        match (codeJson.kind()) {
                            case JsonKind.JsInt => ()
                            case JsonKind.JsFloat => ()
                            case _ => return None
                        }
                        match (messageJson.kind()) {
                            case JsonKind.JsString => ()
                            case _ => return None
                        }
                        
                        let code = if (let JsonKind.JsInt <- codeJson.kind()) {
                            codeJson.asInt().getValue()
                        } else {
                            Int64(codeJson.asFloat().getValue())
                        }
                        let message = messageJson.asString().getValue()
                        let data = fields.get("data")
                        
                        return Some(JsonRpcError(code, message, data: data))
                    
                    case None => None
                }
            
            case None => None
        }
    }
}

// JSON-RPC 2.0 Request message
public struct JsonRpcRequest {
    public let jsonrpc: String = "2.0"
    public let method: String
    public let params: Option<JsonValue>
    public let id: RequestId

    public init(id: RequestId, method: String, params!: Option<JsonValue> = None) {
        this.method = method
        this.params = params
        this.id = id
    }

    public func toJsonValue(): JsonValue {
        var obj = JsonObject()
        obj.put("jsonrpc", JsonString("2.0"))
        obj.put("method", JsonString(method))
        if (let Some(p) <- params) {
            obj.put("params", p)
        }
        obj.put("id", id.toJsonValue())
        return obj
    }

    public func toString(): String {
        return toJsonValue().toString()
    }

    public static func from(json: JsonValue): Option<JsonRpcRequest> {
        match (json.kind()) {
            case JsonKind.JsObject => ()
            case _ => return None
        }
        let obj = json.asObject()
        let fields = obj.getFields()

        // Check jsonrpc version
        match (fields.get("jsonrpc")) {
            case Some(versionJson) => 
                match (versionJson.kind()) {
                    case JsonKind.JsString =>
                        if (versionJson.asString().getValue() != "2.0") {
                            return None
                        }
                    case _ => return None
                }
            
            case None => return None
        }

        // Check method
        match (fields.get("method")) {
            case Some(methodJson) => 
                match (methodJson.kind()) {
                    case JsonKind.JsString => ()
                    case _ => return None
                }

                // Check id
                match (fields.get("id")) {
                    case Some(idJson) => 
                        match (RequestId.from(idJson)) {
                            case Some(id) => 
                                let method = methodJson.asString().getValue()
                                let params = fields.get("params")
                                return Some(JsonRpcRequest(id, method, params: params))
                            
                            case None => None
                        }
                    
                    case None => None
                }
            
            case None => None
        }
    }
}

// JSON-RPC 2.0 Response message
public struct JsonRpcResponse {
    public let jsonrpc: String = "2.0"
    public let result: Option<JsonValue>
    public let error: Option<JsonRpcError>
    public let id: RequestId

    public init(id: RequestId, result!: Option<JsonValue> = None, error!: Option<JsonRpcError> = None) {
        this.result = result
        this.error = error
        this.id = id
    }

    public func toJsonValue(): JsonValue {
        var obj = JsonObject()
        obj.put("jsonrpc", JsonString("2.0"))
        if (let Some(r) <- result) {
            obj.put("result", r)
        }
        if (let Some(e) <- error) {
            obj.put("error", e.toJsonValue())
        }
        obj.put("id", id.toJsonValue())
        return obj
    }

    public func toString(): String {
        return toJsonValue().toString()
    }

    public static func from(json: JsonValue): Option<JsonRpcResponse> {
        match (json.kind()) {
            case JsonKind.JsObject => ()
            case _ => return None
        }
        let obj = json.asObject()
        let fields = obj.getFields()

        // Check jsonrpc version
        match (fields.get("jsonrpc")) {
            case Some(versionJson) =>
                match (versionJson.kind()) {
                    case JsonKind.JsString =>
                        if (versionJson.asString().getValue() != "2.0") {
                            return None
                        }
                    case _ => return None
                }
            case None => return None
        }

        // Check id
        match (fields.get("id")) {
            case Some(idJson) => 
                match (RequestId.from(idJson)) {
                    case Some(id) => 
                        let result = fields.get("result")
                        let errorJson = fields.get("error")
                        let error = match (errorJson) {
                            case Some(e) => JsonRpcError.from(e)
                            case None => return None
                        }

                        return Some(JsonRpcResponse(id, result: result, error: error))
                    
                    case None => return None
                }
            
            case None => None
        }
    }
}

// JSON-RPC 2.0 Notification message (no id)
public struct JsonRpcNotification {
    public let jsonrpc: String = "2.0"
    public let method: String
    public let params: Option<JsonValue>

    public init(method: String, params!: Option<JsonValue> = None) {
        this.method = method
        this.params = params
    }

    public func toJsonValue(): JsonValue {
        var obj = JsonObject()
        obj.put("jsonrpc", JsonString("2.0"))
        obj.put("method", JsonString(method))
        if (let Some(p) <- params) {
            obj.put("params", p)
        }
        return obj
    }

    public func toString(): String {
        return toJsonValue().toString()
    }

    public static func from(json: JsonValue): Option<JsonRpcNotification> {
        match (json.kind()) {
            case JsonKind.JsObject => ()
            case _ => return None
        }
        let obj = json.asObject()
        let fields = obj.getFields()

        // Check jsonrpc version
        match (fields.get("jsonrpc")) {
            case Some(versionJson) => 
                match (versionJson.kind()) {
                    case JsonKind.JsString =>
                        if (versionJson.asString().getValue() != "2.0") {
                            return None
                        }
                    case _ => return None
                }
            case None => return None
        }

        // Check method
        match (fields.get("method")) {
            case Some(methodJson) => 
                match (methodJson.kind()) {
                    case JsonKind.JsString => ()
                    case _ => return None
                }

                // Notification should NOT have id field
                if (fields.contains("id")) {
                    return None
                }

                let method = methodJson.asString().getValue()
                let params = fields.get("params")

                return Some(JsonRpcNotification(method, params: params))
            
            case None => None
        }
    }
}