package com.example.ex3.config;

import org.apache.kafka.clients.admin.NewTopic;
import org.springframework.context.annotation.Bean;
import org.springframework.context.annotation.Configuration;
import org.springframework.kafka.config.TopicBuilder;

@Configuration
public class KafkaConfig {

    public static final String SAMPLE_TOPIC = "ex3-events";

    @Bean
    public NewTopic sampleEventsTopic() {
        return TopicBuilder.name(SAMPLE_TOPIC)
                .partitions(3)
                .replicas(1)
                .build();
    }
}
