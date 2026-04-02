package com.example.ex1.service;

import com.example.ex1.config.KafkaConfig;
import com.example.ex1.dto.SampleDto;
import com.example.ex1.model.SampleEntity;
import com.example.ex1.repository.SampleRepository;
import lombok.RequiredArgsConstructor;
import lombok.extern.slf4j.Slf4j;
import org.springframework.data.redis.core.RedisTemplate;
import org.springframework.kafka.core.KafkaTemplate;
import org.springframework.stereotype.Service;
import org.springframework.transaction.annotation.Transactional;

import java.time.Duration;
import java.util.List;

@Slf4j
@Service
@RequiredArgsConstructor
public class SampleService {

    private final SampleRepository sampleRepository;
    private final RedisTemplate<String, Object> redisTemplate;
    private final KafkaTemplate<String, String> kafkaTemplate;

    private static final String CACHE_PREFIX = "ex1:sample:";

    @Transactional(readOnly = true)
    public List<SampleDto> findAll() {
        return sampleRepository.findAll().stream()
                .map(SampleDto::from)
                .toList();
    }

    @Transactional(readOnly = true)
    public SampleDto findById(Long id) {
        String cacheKey = CACHE_PREFIX + id;
        Object cached = redisTemplate.opsForValue().get(cacheKey);
        if (cached instanceof SampleDto dto) {
            log.debug("Cache hit for key: {}", cacheKey);
            return dto;
        }

        SampleEntity entity = sampleRepository.findById(id)
                .orElseThrow(() -> new IllegalArgumentException("Sample not found: " + id));
        SampleDto dto = SampleDto.from(entity);
        redisTemplate.opsForValue().set(cacheKey, dto, Duration.ofMinutes(10));
        return dto;
    }

    @Transactional
    public SampleDto create(String name) {
        SampleEntity entity = SampleEntity.builder()
                .name(name)
                .build();
        SampleEntity saved = sampleRepository.save(entity);
        SampleDto dto = SampleDto.from(saved);

        kafkaTemplate.send(KafkaConfig.SAMPLE_TOPIC, String.valueOf(saved.getId()),
                "CREATED:" + saved.getName());
        log.info("[ex1] Kafka event sent: CREATED:{}", saved.getName());

        return dto;
    }

    @Transactional
    public void deleteById(Long id) {
        sampleRepository.deleteById(id);
        redisTemplate.delete(CACHE_PREFIX + id);

        kafkaTemplate.send(KafkaConfig.SAMPLE_TOPIC, String.valueOf(id), "DELETED:" + id);
        log.info("[ex1] Kafka event sent: DELETED:{}", id);
    }
}
