package com.example.ex2.kafka;

import lombok.extern.slf4j.Slf4j;
import org.springframework.kafka.annotation.KafkaListener;
import org.springframework.stereotype.Component;

import static com.example.ex2.config.KafkaConfig.SAMPLE_TOPIC;

@Slf4j
@Component
public class SampleEventConsumer {

    @KafkaListener(topics = SAMPLE_TOPIC, groupId = "ex2-group")
    public void consume(String message) {
        log.info("[ex2] Received Kafka event: {}", message);
    }
}
