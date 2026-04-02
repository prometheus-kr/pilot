package com.example.ex2.dto;

import com.example.ex2.model.SampleEntity;
import lombok.AllArgsConstructor;
import lombok.Builder;
import lombok.Getter;
import lombok.NoArgsConstructor;

import java.time.LocalDateTime;

@Getter
@Builder
@NoArgsConstructor
@AllArgsConstructor
public class SampleDto {

    private Long id;
    private String name;
    private LocalDateTime createdAt;

    public static SampleDto from(SampleEntity entity) {
        return SampleDto.builder()
                .id(entity.getId())
                .name(entity.getName())
                .createdAt(entity.getCreatedAt())
                .build();
    }
}
