package com.example.ratelimitingdemo.controller;

import org.springframework.http.ResponseEntity;
import org.springframework.web.bind.annotation.*;

import jakarta.servlet.http.HttpServletRequest;
import java.time.LocalDateTime;
import java.util.HashMap;
import java.util.Map;

@RestController
@RequestMapping("/api")
public class ApiController {

    @GetMapping("/hello")
    public ResponseEntity<Map<String, Object>> hello(
            @RequestHeader(value = "X-API-Key", required = false) String apiKey,
            @RequestHeader(value = "X-Plan-Type", defaultValue = "basic") String planType,
            HttpServletRequest request) {
        
        String clientId = getClientId(request, apiKey);
        
        Map<String, Object> response = new HashMap<>();
        response.put("message", "Hello from Rate Limited API!");
        response.put("timestamp", LocalDateTime.now());
        response.put("clientId", clientId);
        response.put("planType", planType);
        response.put("availableTokens", "Rate limiting handled by Bucket4j");
        
        return ResponseEntity.ok(response);
    }
    
    private String getClientId(HttpServletRequest request, String apiKey) {
        if (apiKey != null && !apiKey.isEmpty()) {
            return apiKey;
        }
        
        String remoteAddr = request.getHeader("X-Forwarded-For");
        if (remoteAddr == null || remoteAddr.isEmpty()) {
            remoteAddr = request.getRemoteAddr();
        }
        return remoteAddr;
    }

    @GetMapping("/data")
    public ResponseEntity<Map<String, Object>> getData(
            @RequestHeader(value = "X-API-Key", defaultValue = "anonymous") String apiKey,
            @RequestHeader(value = "X-Plan-Type", defaultValue = "basic") String planType) {
        
        Map<String, Object> response = new HashMap<>();
        response.put("data", "Some important data from the API");
        response.put("timestamp", LocalDateTime.now());
        response.put("clientId", apiKey);
        response.put("planType", planType);
        
        return ResponseEntity.ok(response);
    }

    @PostMapping("/process")
    public ResponseEntity<Map<String, Object>> processData(
            @RequestBody(required = false) Map<String, Object> payload,
            @RequestHeader(value = "X-API-Key", defaultValue = "anonymous") String apiKey,
            @RequestHeader(value = "X-Plan-Type", defaultValue = "basic") String planType) {
        
        Map<String, Object> response = new HashMap<>();
        response.put("message", "Data processed successfully");
        response.put("processedData", payload != null ? payload : "No data provided");
        response.put("timestamp", LocalDateTime.now());
        response.put("clientId", apiKey);
        response.put("planType", planType);
        
        return ResponseEntity.ok(response);
    }

    @GetMapping("/heavy")
    public ResponseEntity<Map<String, Object>> heavyOperation(
            @RequestHeader(value = "X-API-Key", defaultValue = "anonymous") String apiKey,
            @RequestHeader(value = "X-Plan-Type", defaultValue = "basic") String planType) {
        
        try {
            Thread.sleep(1000);
        } catch (InterruptedException e) {
            Thread.currentThread().interrupt();
        }
        
        Map<String, Object> response = new HashMap<>();
        response.put("message", "Heavy operation completed");
        response.put("timestamp", LocalDateTime.now());
        response.put("clientId", apiKey);
        response.put("planType", planType);
        response.put("processingTime", "1000ms");
        
        return ResponseEntity.ok(response);
    }

    @GetMapping("/status")
    public ResponseEntity<Map<String, Object>> getStatus(
            @RequestHeader(value = "X-API-Key", required = false) String apiKey,
            @RequestHeader(value = "X-Plan-Type", defaultValue = "basic") String planType,
            HttpServletRequest request) {
        
        String clientId = getClientId(request, apiKey);
        
        Map<String, Object> response = new HashMap<>();
        response.put("status", "API is running");
        response.put("timestamp", LocalDateTime.now());
        response.put("clientId", clientId);
        response.put("availableTokens", "Rate limiting handled by Bucket4j");
        response.put("planType", planType);
        
        return ResponseEntity.ok(response);
    }
}