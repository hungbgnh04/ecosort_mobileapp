package com.ecosort.server.repository;

import com.ecosort.server.domain.WasteCategory;
import com.ecosort.server.domain.WasteGuide;
import org.springframework.data.jpa.repository.JpaRepository;

import java.util.Optional;

public interface WasteGuideRepo extends JpaRepository<WasteGuide, Long> {
    Optional<WasteGuide> findByCategoryAndActiveTrue(WasteCategory category);
}
