package com.example.ex3.controller;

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

    @GetMapping("/info")
    public ResponseEntity<Map<String, Object>> info() {
        Map<String, Object> result = new LinkedHashMap<>();
        result.put("service", serviceName);
        result.put("port", serverPort);
        result.put("timestamp", LocalDateTime.now().toString());
        return ResponseEntity.ok(result);
    }

    /**
     * 체인 종단점: ex3는 마지막이므로 자신의 정보만 반환
     */
    @GetMapping("/chain")
    public ResponseEntity<Map<String, Object>> chain() {
        Map<String, Object> result = new LinkedHashMap<>();
        result.put("service", serviceName);
        result.put("port", serverPort);
        result.put("timestamp", LocalDateTime.now().toString());
        result.put("message", "End of chain");
        return ResponseEntity.ok(result);
    }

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
