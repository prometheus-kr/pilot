package com.example.ex1.controller;

import lombok.RequiredArgsConstructor;
import lombok.extern.slf4j.Slf4j;
import org.springframework.beans.factory.annotation.Value;
import org.springframework.http.ResponseEntity;
import org.springframework.web.bind.annotation.GetMapping;
import org.springframework.web.bind.annotation.PathVariable;
import org.springframework.web.bind.annotation.RequestMapping;
import org.springframework.web.bind.annotation.RestController;
import org.springframework.web.client.RestTemplate;

import java.time.LocalDateTime;
import java.util.LinkedHashMap;
import java.util.Map;

@Slf4j
@RestController
@RequestMapping("/api")
@RequiredArgsConstructor
public class ChainController {

    private final RestTemplate restTemplate;

    @Value("${spring.application.name}")
    private String serviceName;

    @Value("${server.port}")
    private int serverPort;

    @Value("${app.next-service-url:}")
    private String nextServiceUrl;

    /**
     * 서비스 정보 반환
     */
    @GetMapping("/info")
    public ResponseEntity<Map<String, Object>> info() {
        Map<String, Object> result = new LinkedHashMap<>();
        result.put("service", serviceName);
        result.put("port", serverPort);
        result.put("timestamp", LocalDateTime.now().toString());
        return ResponseEntity.ok(result);
    }

    /**
     * 체인 호출: ex1 → ex2 → ex3
     */
    @GetMapping("/chain")
    @SuppressWarnings("unchecked")
    public ResponseEntity<Map<String, Object>> chain() {
        Map<String, Object> result = new LinkedHashMap<>();
        result.put("service", serviceName);
        result.put("port", serverPort);
        result.put("timestamp", LocalDateTime.now().toString());

        if (nextServiceUrl != null && !nextServiceUrl.isBlank()) {
            try {
                log.info("Calling next service: {}/api/chain", nextServiceUrl);
                Map<String, Object> nextResponse = restTemplate.getForObject(
                        nextServiceUrl + "/api/chain", Map.class);
                result.put("next", nextResponse);
            } catch (Exception e) {
                log.error("Failed to call next service: {}", e.getMessage());
                result.put("next", Map.of("error", e.getMessage()));
            }
        }

        return ResponseEntity.ok(result);
    }

    /**
     * 특정 서비스 직접 호출: /api/call/ex2, /api/call/ex3
     */
    @GetMapping("/call/{target}")
    @SuppressWarnings("unchecked")
    public ResponseEntity<Map<String, Object>> callService(@PathVariable String target) {
        Map<String, Object> result = new LinkedHashMap<>();
        result.put("caller", serviceName);
        result.put("target", target);

        String targetUrl = resolveServiceUrl(target);
        if (targetUrl == null) {
            result.put("error", "Unknown service: " + target);
            return ResponseEntity.badRequest().body(result);
        }

        try {
            log.info("Calling service: {}/api/info", targetUrl);
            Map<String, Object> response = restTemplate.getForObject(
                    targetUrl + "/api/info", Map.class);
            result.put("response", response);
        } catch (Exception e) {
            log.error("Failed to call {}: {}", target, e.getMessage());
            result.put("error", e.getMessage());
        }

        return ResponseEntity.ok(result);
    }

    private String resolveServiceUrl(String service) {
        return switch (service) {
            case "ex1" -> "http://ex1:8081";
            case "ex2" -> "http://ex2:8082";
            case "ex3" -> "http://ex3:8083";
            default -> null;
        };
    }
}
