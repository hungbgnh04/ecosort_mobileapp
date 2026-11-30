package com.ecosort.server.repository;

import com.ecosort.server.domain.WasteCategory;
import org.springframework.data.jpa.repository.JpaRepository;

import java.util.Optional;

public interface WasteCategoryRepo extends JpaRepository<WasteCategory, Long> {
    Optional<WasteCategory> findByKey(String key);
}
