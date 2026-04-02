package com.example.ex1.controller;

import com.example.ex1.dto.SampleDto;
import com.example.ex1.service.SampleService;
import lombok.RequiredArgsConstructor;
import org.springframework.http.HttpStatus;
import org.springframework.http.ResponseEntity;
import org.springframework.web.bind.annotation.DeleteMapping;
import org.springframework.web.bind.annotation.GetMapping;
import org.springframework.web.bind.annotation.PathVariable;
import org.springframework.web.bind.annotation.PostMapping;
import org.springframework.web.bind.annotation.RequestBody;
import org.springframework.web.bind.annotation.RequestMapping;
import org.springframework.web.bind.annotation.RestController;

import java.util.List;
import java.util.Map;

@RestController
@RequestMapping("/api")
@RequiredArgsConstructor
public class HealthController {

    private final SampleService sampleService;

    @GetMapping("/health")
    public ResponseEntity<Map<String, String>> health() {
        return ResponseEntity.ok(Map.of("status", "UP", "service", "ex1"));
    }

    @GetMapping("/samples")
    public ResponseEntity<List<SampleDto>> getAllSamples() {
        return ResponseEntity.ok(sampleService.findAll());
    }

    @GetMapping("/samples/{id}")
    public ResponseEntity<SampleDto> getSample(@PathVariable Long id) {
        return ResponseEntity.ok(sampleService.findById(id));
    }

    @PostMapping("/samples")
    public ResponseEntity<SampleDto> createSample(@RequestBody Map<String, String> request) {
        String name = request.get("name");
        SampleDto created = sampleService.create(name);
        return ResponseEntity.status(HttpStatus.CREATED).body(created);
    }

    @DeleteMapping("/samples/{id}")
    public ResponseEntity<Void> deleteSample(@PathVariable Long id) {
        sampleService.deleteById(id);
        return ResponseEntity.noContent().build();
    }
}
